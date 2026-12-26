# Acabado de las figuras de la IA (el paso de "remesh" de Meshy y compañía):
#  - las pone de pie (TripoSR deja la altura en Z; glTF y Godot usan Y) y mirando al frente,
#  - las apoya en el suelo, centradas y con 1 de alto,
#  - reduce triángulos para el móvil (agrupando vértices en una rejilla y promediando posición y color),
#  - calcula normales suaves y guarda un .glb con colores por vértice.
# Uso: python3 pulir_glb.py entrada.glb salida.glb [rejilla=72]
import sys, json, struct
import numpy as np

TIPOS = {5126: np.float32, 5125: np.uint32, 5123: np.uint16, 5121: np.uint8}
NC = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}

def leer(ruta):
    b = open(ruta, "rb").read()
    lj = struct.unpack("<I", b[12:16])[0]
    g = json.loads(b[20:20 + lj])
    off = 20 + lj
    lb = struct.unpack("<I", b[off:off + 4])[0]
    bin_ = b[off + 8:off + 8 + lb]
    def acc(i):
        a = g["accessors"][i]; v = g["bufferViews"][a["bufferView"]]
        dt = TIPOS[a["componentType"]]; n = NC[a["type"]]
        o = v.get("byteOffset", 0) + a.get("byteOffset", 0)
        arr = np.frombuffer(bin_, dt, a["count"] * n, o).reshape(a["count"], n) if n > 1 else np.frombuffer(bin_, dt, a["count"], o)
        if a.get("normalized") and dt != np.float32:
            arr = arr.astype(np.float32) / np.iinfo(dt).max
        return arr.astype(np.float32) if n > 1 else arr
    P, C, T = [], [], []
    base = 0
    for m in g["meshes"]:
        for p in m["primitives"]:
            pos = acc(p["attributes"]["POSITION"])
            col = acc(p["attributes"]["COLOR_0"])[:, :3] if "COLOR_0" in p["attributes"] else np.ones_like(pos) * 0.8
            idx = acc(p["indices"]).astype(np.int64).reshape(-1, 3)
            P.append(pos); C.append(col); T.append(idx + base); base += len(pos)
    return np.vstack(P), np.vstack(C), np.vstack(T)

def reducir(P, C, T, rejilla):
    lo, hi = P.min(0), P.max(0)
    paso = (hi - lo).max() / rejilla
    celda = np.floor((P - lo) / paso).astype(np.int64)
    clave = (celda[:, 0] * 100003 + celda[:, 1]) * 100003 + celda[:, 2]
    u, inv = np.unique(clave, return_inverse=True)
    n = len(u)
    cnt = np.bincount(inv, minlength=n)[:, None]
    P2 = np.zeros((n, 3)); C2 = np.zeros((n, 3))
    np.add.at(P2, inv, P); np.add.at(C2, inv, C)
    P2 /= cnt; C2 /= cnt
    T2 = inv[T]
    ok = (T2[:, 0] != T2[:, 1]) & (T2[:, 1] != T2[:, 2]) & (T2[:, 0] != T2[:, 2])
    T2 = T2[ok]
    unicos = np.unique(np.sort(T2, axis=1), axis=0, return_index=True)[1]
    T2 = T2[np.sort(unicos)]
    return P2.astype(np.float32), C2.astype(np.float32), T2

def normales(P, T):
    n = np.zeros_like(P)
    f = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]])
    for k in range(3):
        np.add.at(n, T[:, k], f)
    return (n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)).astype(np.float32)

def guardar(ruta, P, N, C, T):
    C4 = np.hstack([C, np.ones((len(C), 1), np.float32)]).astype(np.float32)
    bufs = [P.tobytes(), N.tobytes(), C4.tobytes(), T.astype(np.uint32).ravel().tobytes()]
    offs, b = [], b""
    for x in bufs:
        offs.append(len(b)); b += x
        while len(b) % 4: b += b"\0"
    g = {"asset": {"version": "2.0", "generator": "Fabrica3D pulir"}, "scene": 0, "scenes": [{"nodes": [0]}],
         "nodes": [{"mesh": 0, "name": "modelo"}],
         "materials": [{"name": "ia", "pbrMetallicRoughness": {"baseColorFactor": [1, 1, 1, 1], "metallicFactor": 0, "roughnessFactor": 1}}],
         "meshes": [{"primitives": [{"attributes": {"POSITION": 0, "NORMAL": 1, "COLOR_0": 2}, "indices": 3, "material": 0}]}],
         "buffers": [{"byteLength": len(b)}],
         "bufferViews": [{"buffer": 0, "byteOffset": offs[i], "byteLength": len(bufs[i]), "target": 34963 if i == 3 else 34962} for i in range(4)],
         "accessors": [
             {"bufferView": 0, "componentType": 5126, "count": len(P), "type": "VEC3", "min": P.min(0).tolist(), "max": P.max(0).tolist()},
             {"bufferView": 1, "componentType": 5126, "count": len(N), "type": "VEC3"},
             {"bufferView": 2, "componentType": 5126, "count": len(C4), "type": "VEC4"},
             {"bufferView": 3, "componentType": 5125, "count": T.size, "type": "SCALAR"}]}
    j = json.dumps(g).encode()
    while len(j) % 4: j += b" "
    with open(ruta, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, 12 + 8 + len(j) + 8 + len(b)))
        f.write(struct.pack("<II", len(j), 0x4E4F534A)); f.write(j)
        f.write(struct.pack("<II", len(b), 0x004E4942)); f.write(b)

def grosor_relativo(entrada):
    """Fondo de la figura comparado con su ancho (si es muy bajo, la IA la ha dejado plana)."""
    P = leer(entrada)[0][:, [1, 2, 0]]
    e = P.max(0) - P.min(0)
    # grosor típico: en una rejilla vista de frente, cuánto fondo tiene cada casilla, comparado con el ancho
    g = 24
    ij = np.floor((P[:, :2] - P[:, :2].min(0)) / (e[:2].max() / g)).astype(int)
    k = ij[:, 0] * 1000 + ij[:, 1]
    orden = np.argsort(k); k = k[orden]; z = P[orden, 2]
    cortes = np.flatnonzero(np.diff(k)) + 1
    fondos = np.array([seg.max() - seg.min() for seg in np.split(z, cortes) if len(seg) > 2])
    return float(np.median(fondos)) / max(e[0], 1e-6)

def pulir(entrada, salida, rejilla=72):
    P, C, T = leer(entrada)
    P = P[:, [1, 2, 0]]                        # (x, y, z) de TripoSR -> (y, z, x): de pie y mirando a +Z
    P, C, T = reducir(P, C, T, rejilla)
    lo, hi = P.min(0), P.max(0)
    P = (P - [(lo[0] + hi[0]) / 2, lo[1], (lo[2] + hi[2]) / 2]) / (hi[1] - lo[1])
    P = P.astype(np.float32)
    guardar(salida, P, normales(P, T), C, T)
    return len(T)

if __name__ == "__main__":
    a = sys.argv
    print(a[2], pulir(a[1], a[2], int(a[3]) if len(a) > 3 else 72), "triángulos")
