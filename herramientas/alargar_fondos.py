# Alarga los fondos de horizonte hacia arriba (cielo en pixel con degradado en escalones y estrellas)
# para que cubran toda la pantalla, sin corte ni banda de otro color.
import cv2, numpy as np, json, os
P = os.path.join(os.path.dirname(__file__), "..", "pixel") + "/"
SRC = os.path.join(os.path.dirname(__file__), "nano_banana") + "/"
# nombre: (imagen original, color de arriba del todo BGR, estrellas)
FONDOS = {
    "fondo_ciudad": ("fondo_ciudad", (40, 10, 22), True),
    "fondo_nieve": ("fondo_nieve", (40, 12, 22), True),
    "fondo_playa": ("fondo_playa", (95, 22, 48), True),
    "fondo_espacio": ("fondo_espacio", (30, 8, 18), True),
    "fondo_aurora": ("fondo_aurora", (36, 10, 20), True),
    "fondo_mar": ("fondo_mar", (240, 235, 180), False),
}
BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0

def alargar(im, arriba, estrellas, alto_total=1.55):
    h, w = im.shape[:2]
    ph = 4                                   # tamaño del pixel del cielo nuevo
    W = w // ph
    H = int(w * alto_total) // ph - h // ph
    borde = cv2.resize(im[:8].astype(np.float32), (W, 1), interpolation=cv2.INTER_AREA)[0]
    borde = cv2.GaussianBlur(borde[None], (0, 0), sigmaX=W / 10)[0]
    pasos = 7
    cielo = np.zeros((H, W, 3), np.float32)
    for y in range(H):
        f = 1 - y / (H - 1)                  # 1 arriba, 0 junto a la imagen
        f = f ** 0.8
        q = f * pasos
        base = np.floor(q)
        resto = q - base
        umbral = BAYER[y % 4, np.arange(W) % 4]
        k = (base + (resto > umbral)) / pasos
        cielo[y] = borde * (1 - k[:, None]) + np.array(arriba, np.float32) * k[:, None]
    cielo = cielo.astype(np.uint8)
    if estrellas:
        r = np.random.default_rng(7)
        for _ in range(int(W * H / 140)):
            x, y = r.integers(0, W), r.integers(0, int(H * 0.95))
            c = [(255, 255, 255), (255, 240, 200), (230, 200, 255), (200, 255, 255)][r.integers(0, 4)]
            cielo[y, x] = c
            if r.random() < 0.12 and 0 < x < W - 1 and 0 < y < H - 1:
                for dx, dy in [(1, 0), (-1, 0), (0, 1), (0, -1)]:
                    cielo[y + dy, x + dx] = (np.array(c) * 0.6).astype(np.uint8)
    cielo = cv2.resize(cielo, (w, H * ph), interpolation=cv2.INTER_NEAREST)
    # costura suave con la imagen
    out = np.vstack([cielo, im])
    y0 = cielo.shape[0]; fund = 28
    for i in range(fund):
        a = i / fund
        out[y0 + i] = (im[i] * a + cielo[-1] * (1 - a)).astype(np.uint8)
    return out, y0

meta = {}
for nombre, (orig, arriba, est) in FONDOS.items():
    src = SRC + orig + ".png"
    im = cv2.imread(src)
    if im.shape[1] < 1024:
        im = cv2.resize(im, (1024, round(im.shape[0] * 1024 / im.shape[1])), interpolation=cv2.INTER_NEAREST)
    out, y0 = alargar(im, arriba, est)
    cv2.imwrite(P + nombre + ".png", out)
    meta[nombre] = y0 / out.shape[0]
print(json.dumps(meta))
