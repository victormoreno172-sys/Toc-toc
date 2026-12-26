# Imagen -> 3D: convierte un recorte PNG (fondo transparente) en un modelo 3D .glb hecho de bloques.
# Cada píxel es una columna de bloques; la pieza es más gruesa en el centro y más fina en los bordes
# (inflado por distancia al borde), así un objeto plano gana volumen real y se ve bien de lado.
# Uso: python3 a3d.py entrada.png salida.glb [alto_en_bloques=40] [modo=inflar|girar|caja] [fondo_caja=0.7]
#   girar: cosas redondas (árboles, muñecos, farolas). caja: casas y edificios. inflar: cosas planas o de perfil.
import sys, json, struct
import numpy as np, cv2

def cargar(ruta, alto):
    im = cv2.imread(ruta, cv2.IMREAD_UNCHANGED)
    if im.shape[2] == 3:
        im = np.dstack([im, np.full(im.shape[:2], 255, np.uint8)])
    a = im[:, :, 3]
    ys, xs = np.where(a > 127)
    im = im[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    h, w = im.shape[:2]
    H = alto; W = max(1, round(w * H / h))
    af = im[:, :, 3:4].astype(np.float32) / 255
    pre = cv2.resize(im[:, :, :3].astype(np.float32) * af, (W, H), interpolation=cv2.INTER_AREA)
    aa = cv2.resize(im[:, :, 3].astype(np.float32), (W, H), interpolation=cv2.INTER_AREA)
    rgb = np.clip(pre / np.maximum(aa[:, :, None] / 255, 1e-3), 0, 255)
    mask = aa > 110
    return rgb[:, :, ::-1] / 255.0, mask      # RGB 0..1, máscara

def volumen(mask, modo, fondo=0.7):
    """Ocupación 3D occ[y, z, x] a partir de la silueta, según el modo."""
    H, W = mask.shape
    if modo == "caja":
        D = max(2, int(round(W * fondo)))
        return np.repeat(mask[:, None, :], D, axis=1)
    if modo == "girar":
        D = W + (W % 2 == 0)
        zc = (D - 1) / 2
        occ = np.zeros((H, D, W), bool)
        zz = np.abs(np.arange(D) - zc)[:, None]
        for y in range(H):
            xs = np.where(mask[y])[0]
            if len(xs) == 0:
                continue
            # cada tramo seguido de la fila se redondea como una sección circular
            cortes = np.split(xs, np.where(np.diff(xs) > 1)[0] + 1)
            for tr in cortes:
                c = (tr[0] + tr[-1]) / 2; r = (tr[-1] - tr[0]) / 2 + 0.5
                prof = np.sqrt(np.maximum(r * r - (tr - c) ** 2, 0.25))
                occ[y, :, tr] = (zz <= prof[None, :]).T
        return occ
    # inflar: más gordo en el centro de la silueta
    d = cv2.distanceTransform(mask.astype(np.uint8), cv2.DIST_L2, 3)
    t = np.minimum(np.ceil(np.sqrt(d) * 1.4), max(2, int(H * 0.16)))
    t = np.where(mask, np.maximum(t, 1), 0).astype(int)
    D = int(t.max()) * 2 + 1
    zz = np.abs(np.arange(D) - (D - 1) / 2)
    return (zz[None, :, None] <= t[:, None, :] - 0.5) & mask[:, None, :]

LUZ = {(0, 1, 0): 1.0, (0, 0, 1): 0.95, (0, 0, -1): 0.8, (1, 0, 0): 0.82, (-1, 0, 0): 0.82, (0, -1, 0): 0.6}

def malla(rgb, occ):
    H, D, W = occ.shape
    s = 1.0 / H
    pos, nor, col, idx = [], [], [], []
    pad = np.pad(occ, 1)
    # ejes del array: y (hacia abajo en la imagen), z, x
    for n, (dy, dz, dx) in [((0, 1, 0), (-1, 0, 0)), ((0, -1, 0), (1, 0, 0)), ((0, 0, 1), (0, 1, 0)),
                            ((0, 0, -1), (0, -1, 0)), ((1, 0, 0), (0, 0, 1)), ((-1, 0, 0), (0, 0, -1))]:
        vec = pad[1 + dy:H + 1 + dy, 1 + dz:D + 1 + dz, 1 + dx:W + 1 + dx]
        ys, zs, xs = np.where(occ & ~vec)
        if len(ys) == 0:
            continue
        X = (xs - W / 2) * s; Y = (H - 1 - ys) * s; Z = (zs - (D - 1) / 2 - 0.5) * s
        o = np.stack([X, Y, Z], 1)
        # las 4 esquinas de la cara, en orden antihorario visto desde fuera
        if n == (0, 1, 0):   c = [(0, 1, 1), (1, 1, 1), (1, 1, 0), (0, 1, 0)]
        elif n == (0, -1, 0): c = [(0, 0, 0), (1, 0, 0), (1, 0, 1), (0, 0, 1)]
        elif n == (0, 0, 1):  c = [(0, 0, 1), (1, 0, 1), (1, 1, 1), (0, 1, 1)]
        elif n == (0, 0, -1): c = [(1, 0, 0), (0, 0, 0), (0, 1, 0), (1, 1, 0)]
        elif n == (1, 0, 0):  c = [(1, 0, 1), (1, 0, 0), (1, 1, 0), (1, 1, 1)]
        else:                 c = [(0, 0, 0), (0, 0, 1), (0, 1, 1), (0, 1, 0)]
        b = sum(len(p) for p in pos)
        v = np.concatenate([o + np.array(k, np.float32) * s for k in c], 1).reshape(-1, 3)
        pos.append(v)
        nor.append(np.repeat(np.array([n], np.float32), len(v), 0))
        cc = rgb[ys, xs] * LUZ[n]
        col.append(np.repeat(cc, 4, 0))
        q = b + np.arange(len(ys))[:, None] * 4
        idx.append(np.concatenate([q, q + 1, q + 2, q, q + 2, q + 3], 1).reshape(-1))
    pos = np.concatenate(pos).astype(np.float32); nor = np.concatenate(nor).astype(np.float32)
    col = np.concatenate(col).astype(np.float32)
    col = np.hstack([col, np.ones((len(col), 1), np.float32)])
    return pos, nor, col, np.concatenate(idx).astype(np.uint32)

def glb(ruta, pos, nor, col, idx):
    bufs = [pos.tobytes(), nor.tobytes(), col.tobytes(), idx.tobytes()]
    offs, b = [], b""
    for x in bufs:
        offs.append(len(b)); b += x
        while len(b) % 4: b += b"\0"
    g = {
        "asset": {"version": "2.0", "generator": "a3d Toc Toc"},
        "scene": 0, "scenes": [{"nodes": [0]}], "nodes": [{"mesh": 0, "name": "modelo"}],
        "materials": [{"pbrMetallicRoughness": {"baseColorFactor": [1, 1, 1, 1], "metallicFactor": 0, "roughnessFactor": 1}}],
        "meshes": [{"primitives": [{"attributes": {"POSITION": 0, "NORMAL": 1, "COLOR_0": 2}, "indices": 3, "material": 0}]}],
        "buffers": [{"byteLength": len(b)}],
        "bufferViews": [
            {"buffer": 0, "byteOffset": offs[0], "byteLength": len(bufs[0]), "target": 34962},
            {"buffer": 0, "byteOffset": offs[1], "byteLength": len(bufs[1]), "target": 34962},
            {"buffer": 0, "byteOffset": offs[2], "byteLength": len(bufs[2]), "target": 34962},
            {"buffer": 0, "byteOffset": offs[3], "byteLength": len(bufs[3]), "target": 34963}],
        "accessors": [
            {"bufferView": 0, "componentType": 5126, "count": len(pos), "type": "VEC3", "min": pos.min(0).tolist(), "max": pos.max(0).tolist()},
            {"bufferView": 1, "componentType": 5126, "count": len(nor), "type": "VEC3"},
            {"bufferView": 2, "componentType": 5126, "count": len(col), "type": "VEC4"},
            {"bufferView": 3, "componentType": 5125, "count": len(idx), "type": "SCALAR"}],
    }
    j = json.dumps(g).encode()
    while len(j) % 4: j += b" "
    with open(ruta, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, 12 + 8 + len(j) + 8 + len(b)))
        f.write(struct.pack("<II", len(j), 0x4E4F534A)); f.write(j)
        f.write(struct.pack("<II", len(b), 0x004E4942)); f.write(b)

def convertir(entrada, salida, alto=40, modo="inflar", fondo=0.7):
    rgb, mask = cargar(entrada, alto)
    lin = rgb  # el renderizador del móvil (Compatibility) trabaja en sRGB: colores tal cual
    pos, nor, col, idx = malla(lin, volumen(mask, modo, fondo))
    glb(salida, pos, nor, col, idx)
    return len(idx) // 3

if __name__ == "__main__":
    a = sys.argv
    n = convertir(a[1], a[2], int(a[3]) if len(a) > 3 else 40, a[4] if len(a) > 4 else "inflar", float(a[5]) if len(a) > 5 else 0.7)
    print(a[2], n, "triángulos")
