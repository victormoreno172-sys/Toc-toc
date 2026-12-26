# Baldosas planas en pixel (vistas desde arriba) para la carretera: limpias y nítidas.
from PIL import Image, ImageDraw
import os
P = os.path.join(os.path.dirname(__file__), "..", "pixel") + "/"
COL = {"rosa": (255, 95, 168), "cian": (52, 224, 208), "amarilla": (255, 210, 63), "lila": (169, 139, 255)}
TINTA = (27, 13, 58)
def mezcla(a, b, t): return tuple(int(a[i] * (1 - t) + b[i] * t) for i in range(3))
PIE = ["..XXX..", ".XXXXX.", ".XXXXX.", "..XXXX.", "..XXX..", "..XXX..", "...XX.."]
DEDOS = [".X.X.X.", ".X.X.X.", "XXXXXXX", "XXXXXXX", ".XXXXX.", "..XXX..", "..XXX.."]
for nom, c in COL.items():
    N = 32
    im = Image.new("RGBA", (N, N), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    oscuro = mezcla(c, TINTA, 0.55); claro = mezcla(c, (255, 255, 255), 0.45)
    d.rounded_rectangle([0, 0, N - 1, N - 1], radius=4, fill=TINTA)
    d.rounded_rectangle([2, 2, N - 3, N - 3], radius=3, fill=oscuro)
    d.rounded_rectangle([2, 2, N - 3, N - 5], radius=3, fill=c)
    d.line([(5, 4), (N - 6, 4)], fill=claro, width=2); d.line([(4, 5), (4, N - 9)], fill=claro, width=1)
    d.rectangle([6, 7, 9, 8], fill=(255, 255, 255))
    d.rounded_rectangle([9, 9, N - 10, N - 12], radius=2, outline=claro, width=1)
    im.resize((256, 256), Image.NEAREST).save(P + "losa_%s.png" % nom)
print("ok")
