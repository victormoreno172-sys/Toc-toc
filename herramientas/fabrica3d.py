# Fábrica 3D: convierte una imagen recortada (PNG con transparencia) en un modelo 3D texturizado (.glb).
#
# Cómo funciona (la técnica de Monster Mash / Teddy / Repoussé, más IA de profundidad):
#  1. Silueta -> contorno -> malla de triángulos 2D (Delaunay con el borde y puntos interiores).
#  2. Inflado: se resuelve la ecuación de Poisson  Δh = -1  con h = 0 en el borde (Laplaciano de cotangentes)
#     y se pasa por la raíz:  z = sqrt(4h). En un círculo da exactamente una esfera: secciones redondas.
#  3. Relieve: una IA de profundidad (Depth Anything V2 small, Apache-2.0, en CPU) dice qué sale y qué entra
#     (tejados, narices, ventanas) y se suma como detalle encima del inflado.
#  4. Cara de atrás: la misma malla hacia el otro lado, cosida por el borde: el modelo queda cerrado.
#  5. Textura: la imagen original, proyectada de frente, con filtro de píxel. Normales suaves para la luz.
#
# Uso: python3 fabrica3d.py entrada.png salida.glb [grosor=1.0] [relieve=1.0] [detras=0.8]
#   grosor: 1 = secciones redondas; menos = más plano.  relieve: cuánto detalle de la IA.  detras: grosor de la espalda.
import sys, os, json, struct, io
import numpy as np, cv2
from scipy.spatial import Delaunay
from scipy.sparse import coo_matrix
from scipy.sparse.linalg import spsolve
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

def silueta(rgba, lado):
    a = rgba[:, :, 3]
    ys, xs = np.where(a > 127)
    y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
    pad = 2
    rgba = rgba[max(0, y0 - pad):y1 + pad, max(0, x0 - pad):x1 + pad]
    h, w = rgba.shape[:2]
    s = lado / max(h, w)
    m = cv2.resize(rgba[:, :, 3], (max(4, round(w * s)), max(4, round(h * s))), interpolation=cv2.INTER_AREA) > 110
    m = cv2.morphologyEx(m.astype(np.uint8), cv2.MORPH_CLOSE, np.ones((3, 3), np.uint8))
    n, lab, st, _ = cv2.connectedComponentsWithStats(m)
    keep = np.zeros_like(m)
    big = st[1:, cv2.CC_STAT_AREA].max() if n > 1 else 0
    for k in range(1, n):
        if st[k, cv2.CC_STAT_AREA] >= max(12, big * 0.01):
            keep[lab == k] = 1
    return rgba, keep.astype(bool)

def malla2d(mask, paso):
    H, W = mask.shape
    cs, _ = cv2.findContours(mask.astype(np.uint8), cv2.RETR_CCOMP, cv2.CHAIN_APPROX_NONE)
    borde = []
    for c in cs:
        c = c[:, 0, :].astype(np.float32)
        if len(c) < 6:
            continue
        # remuestrear el contorno cada 'paso*0.6' píxeles
        d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(np.vstack([c, c[:1]]), axis=0), axis=1))]
        L = d[-1]; n = max(6, int(L / (paso * 0.6)))
        t = np.linspace(0, L, n, endpoint=False)
        cc = np.vstack([c, c[:1]])
        borde.append(np.c_[np.interp(t, d, cc[:, 0]), np.interp(t, d, cc[:, 1])] + 0.5)
    borde = np.vstack(borde)
    gy, gx = np.mgrid[paso / 2:H:paso, paso / 2:W:paso]
    gy = gy + (np.arange(gy.shape[1]) % 2)[None, :] * 0   # rejilla
    pts = np.c_[gx.ravel(), gy.ravel()]
    dist = cv2.distanceTransform(mask.astype(np.uint8), cv2.DIST_L2, 3)
    pi = pts.astype(int)
    dentro = mask[np.clip(pi[:, 1], 0, H - 1), np.clip(pi[:, 0], 0, W - 1)] & (dist[np.clip(pi[:, 1], 0, H - 1), np.clip(pi[:, 0], 0, W - 1)] > paso * 0.45)
    pts = pts[dentro]
    V = np.vstack([borde, pts]).astype(np.float64)
    nb = len(borde)
    tri = Delaunay(V).simplices
    cen = V[tri].mean(1)
    ci = cen.astype(int)
    ok = mask[np.clip(ci[:, 1], 0, H - 1), np.clip(ci[:, 0], 0, W - 1)]
    # también descartar triángulos muy largos que cruzan huecos
    e = np.max(np.linalg.norm(V[tri] - V[np.roll(tri, 1, 1)], axis=2), axis=1)
    tri = tri[ok & (e < paso * 2.6)]
    # quitar vértices sueltos
    usados = np.unique(tri)
    mapa = -np.ones(len(V), int); mapa[usados] = np.arange(len(usados))
    V = V[usados]; tri = mapa[tri]
    es_borde = usados < nb
    # el borde real es el de la malla: aristas que solo tienen un triángulo
    ar = np.sort(np.vstack([tri[:, [0, 1]], tri[:, [1, 2]], tri[:, [2, 0]]]), axis=1)
    u, cnt = np.unique(ar, axis=0, return_counts=True)
    es_borde = np.zeros(len(V), bool); es_borde[u[cnt == 1].ravel()] = True
    return V, tri, es_borde

def laplaciano(V, tri):
    n = len(V)
    I, J, X = [], [], []
    area = np.zeros(n)
    for k in range(3):
        i, j, o = tri[:, k], tri[:, (k + 1) % 3], tri[:, (k + 2) % 3]
        a = V[i] - V[o]; b = V[j] - V[o]
        cross = np.abs(a[:, 0] * b[:, 1] - a[:, 1] * b[:, 0])
        cot = (a * b).sum(1) / np.maximum(cross, 1e-9)
        w = 0.5 * cot
        I += [i, j, i, j]; J += [j, i, i, j]; X += [w, w, -w, -w]
    a = V[tri[:, 1]] - V[tri[:, 0]]; b = V[tri[:, 2]] - V[tri[:, 0]]
    A = 0.5 * np.abs(a[:, 0] * b[:, 1] - a[:, 1] * b[:, 0])
    for k in range(3):
        np.add.at(area, tri[:, k], A / 3)
    Lm = coo_matrix((np.concatenate(X), (np.concatenate(I), np.concatenate(J))), shape=(n, n)).tocsr()
    return Lm, area

def inflar(V, tri, borde):
    Lm, area = laplaciano(V, tri)
    libre = ~borde
    idx = np.where(libre)[0]
    A = Lm[idx][:, idx]
    h = np.zeros(len(V))
    h[idx] = spsolve(-A.tocsc(), area[idx])      # Δh = -1  (h = 0 en el borde)
    return np.sqrt(np.maximum(4 * h, 0))         # perfil semielíptico (esfera en un círculo)

def normales(P, T):
    n = np.zeros_like(P)
    f = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]])
    for k in range(3):
        np.add.at(n, T[:, k], f)
    return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)

def png_bytes(rgba, maximo=512):
    h, w = rgba.shape[:2]
    s = min(1.0, maximo / max(h, w))
    if s < 1:
        rgba = cv2.resize(rgba, (round(w * s), round(h * s)), interpolation=cv2.INTER_AREA)
    ok, b = cv2.imencode(".png", rgba)
    return b.tobytes()

def guardar_glb(ruta, P, N, UV, T, img):
    bufs = [P.astype(np.float32).tobytes(), N.astype(np.float32).tobytes(), UV.astype(np.float32).tobytes(),
            T.astype(np.uint32).ravel().tobytes(), img]
    offs, b = [], b""
    for x in bufs:
        offs.append(len(b)); b += x
        while len(b) % 4: b += b"\0"
    g = {
        "asset": {"version": "2.0", "generator": "Fabrica3D Bictorious Games"},
        "scene": 0, "scenes": [{"nodes": [0]}], "nodes": [{"mesh": 0, "name": "modelo"}],
        "images": [{"bufferView": 4, "mimeType": "image/png"}],
        "samplers": [{"magFilter": 9728, "minFilter": 9728}],
        "textures": [{"source": 0, "sampler": 0}],
        "materials": [{"pbrMetallicRoughness": {"baseColorTexture": {"index": 0}, "metallicFactor": 0, "roughnessFactor": 1},
                       "alphaMode": "MASK", "alphaCutoff": 0.5, "doubleSided": False}],
        "meshes": [{"primitives": [{"attributes": {"POSITION": 0, "NORMAL": 1, "TEXCOORD_0": 2}, "indices": 3, "material": 0}]}],
        "buffers": [{"byteLength": len(b)}],
        "bufferViews": [
            {"buffer": 0, "byteOffset": offs[0], "byteLength": len(bufs[0]), "target": 34962},
            {"buffer": 0, "byteOffset": offs[1], "byteLength": len(bufs[1]), "target": 34962},
            {"buffer": 0, "byteOffset": offs[2], "byteLength": len(bufs[2]), "target": 34962},
            {"buffer": 0, "byteOffset": offs[3], "byteLength": len(bufs[3]), "target": 34963},
            {"buffer": 0, "byteOffset": offs[4], "byteLength": len(bufs[4])}],
        "accessors": [
            {"bufferView": 0, "componentType": 5126, "count": len(P), "type": "VEC3", "min": P.min(0).tolist(), "max": P.max(0).tolist()},
            {"bufferView": 1, "componentType": 5126, "count": len(N), "type": "VEC3"},
            {"bufferView": 2, "componentType": 5126, "count": len(UV), "type": "VEC2"},
            {"bufferView": 3, "componentType": 5125, "count": T.size, "type": "SCALAR"}],
    }
    j = json.dumps(g).encode()
    while len(j) % 4: j += b" "
    with open(ruta, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, 12 + 8 + len(j) + 8 + len(b)))
        f.write(struct.pack("<II", len(j), 0x4E4F534A)); f.write(j)
        f.write(struct.pack("<II", len(b), 0x004E4942)); f.write(b)

def convertir(entrada, salida, grosor=1.0, relieve=1.0, detras=0.8, lado=160, ia=True):
    rgba = cv2.imread(entrada, cv2.IMREAD_UNCHANGED)
    if rgba.shape[2] == 3:
        rgba = np.dstack([rgba, np.full(rgba.shape[:2], 255, np.uint8)])
    rgba, mask = silueta(rgba, lado)
    H, W = mask.shape
    paso = max(2.0, max(H, W) / 70)
    V, T, borde = malla2d(mask, paso)
    z = inflar(V, T, borde) * grosor
    if ia and relieve > 0:
        from profundidad import profundidad
        d = profundidad(cv2.resize(rgba, (W, H), interpolation=cv2.INTER_AREA))
        fondo = cv2.GaussianBlur(d, (0, 0), max(H, W) / 10)
        det = d - fondo                                  # solo el detalle: lo que sale y entra
        vi = np.clip(V.astype(int), 0, [W - 1, H - 1])
        dz = det[vi[:, 1], vi[:, 0]] * max(H, W) * 0.12 * relieve
        suave = np.clip(z / (max(z.max(), 1e-6) * 0.25), 0, 1)   # el borde no se mueve
        z = z + dz * suave
    zb = -inflar(V, T, borde) * grosor * detras
    n = len(V)
    s = 1.0 / H                                          # el modelo mide 1 de alto
    X = (V[:, 0] - W / 2) * s; Y = (H - V[:, 1]) * s
    # todos los triángulos en el mismo sentido (antihorario visto de frente)
    ar = (X[T[:, 1]] - X[T[:, 0]]) * (Y[T[:, 2]] - Y[T[:, 0]]) - (X[T[:, 2]] - X[T[:, 0]]) * (Y[T[:, 1]] - Y[T[:, 0]])
    T = np.where((ar < 0)[:, None], T[:, [0, 2, 1]], T)
    P = np.vstack([np.c_[X, Y, z * s], np.c_[X, Y, zb * s]])
    # coser: los vértices del borde de atrás son los mismos que los de delante
    idx_b = np.arange(n) + n
    idx_b[borde] = np.where(borde)[0]
    Tf = T                                               # delante, mirando a +Z
    Tb = idx_b[T[:, [0, 2, 1]]]                          # detrás, al revés
    TT = np.vstack([Tf, Tb])
    usados = np.unique(TT)
    mapa = -np.ones(len(P), int); mapa[usados] = np.arange(len(usados))
    P = P[usados]; TT = mapa[TT]
    N = normales(P, TT)
    # Laterales limpios: donde la superficie gira hacia el lado, la textura de frente se estiraría
    # (sobre todo el contorno negro). Esos puntos toman el color de un poco más hacia dentro.
    dist = cv2.distanceTransform(mask.astype(np.uint8), cv2.DIST_L2, 5)
    gx = cv2.Sobel(dist, cv2.CV_32F, 1, 0, ksize=5); gy = cv2.Sobel(dist, cv2.CV_32F, 0, 1, ksize=5)
    V2 = np.vstack([V, V])[usados]
    vi = np.clip(V2.astype(int), 0, [W - 1, H - 1])
    d = np.c_[gx[vi[:, 1], vi[:, 0]], gy[vi[:, 1], vi[:, 0]]]
    d /= np.maximum(np.linalg.norm(d, axis=1, keepdims=True), 1e-6)
    lado = np.clip(1 - np.abs(N[:, 2]), 0, 1) ** 1.3
    hueco = dist[vi[:, 1], vi[:, 0]]
    mov = np.minimum(lado * max(H, W) * 0.05, np.maximum(hueco + max(H, W) * 0.05 * lado, 0))
    V2 = V2 + d * mov[:, None]
    UV = np.c_[V2[:, 0] / W, V2[:, 1] / H]
    guardar_glb(salida, P, N, UV, TT, png_bytes(rgba))
    return len(TT)

if __name__ == "__main__":
    a = sys.argv
    t = convertir(a[1], a[2], *(float(x) for x in a[3:6]))
    print(a[2], t, "triángulos")
