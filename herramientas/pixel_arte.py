# Todo el arte pixel de Toc Toc, dibujado por código (mismo estilo y misma paleta en todo).
import random, math
from PIL import Image, ImageDraw
O = 'pixel/'
R = random.Random(7)

# paleta común
NEGRO = (20, 8, 40)
MORADO = (27, 13, 58)
MORADO2 = (45, 22, 94)
MORADO3 = (74, 37, 128)
ROSA = (255, 95, 168)
ROSA_C = (255, 170, 210)
CIAN = (52, 224, 208)
CIAN_C = (170, 250, 240)
AMARILLO = (255, 210, 63)
NARANJA = (255, 159, 69)
BLANCO = (255, 255, 255)
PIEL = (238, 156, 120)
PIEL_S = (205, 118, 92)
PIEL_C = (250, 190, 160)
CONTORNO = (58, 20, 40)
MEJILLA = (255, 120, 140)
LILA = (169, 139, 255)

def nuevo(w, h, c=(0, 0, 0, 0)):
    return Image.new('RGBA', (w, h), c)

def contorno(im, c=CONTORNO):
    """Pone un borde de 1 píxel alrededor de lo que no es transparente."""
    w, h = im.size
    px = im.load()
    out = im.copy()
    po = out.load()
    for y in range(h):
        for x in range(w):
            if px[x, y][3] == 0:
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < w and 0 <= ny < h and px[nx, ny][3] > 0:
                        po[x, y] = c + (255,)
                        break
    return out

# ------------------------------------------------------------------ pies con cara
def pie(una, cara='normal', pijama=None):
    """Pie visto de frente, dedos arriba con las uñas pintadas y cara abajo."""
    W, H = 31, 34
    im = nuevo(W, H)
    d = ImageDraw.Draw(im)
    # cuerpo
    d.rectangle([3, 12, 28, 32], fill=PIEL)
    d.rectangle([4, 31, 27, 32], fill=PIEL_S)
    d.rectangle([27, 13, 28, 31], fill=PIEL_S)
    d.rectangle([3, 13, 4, 30], fill=PIEL_C)
    # dedos separados (el gordo a la izquierda), con uñas pintadas
    d.rectangle([4, 9, 25, 12], fill=(0, 0, 0, 0))
    toes = [(3, 7, 9), (11, 4, 7), (16, 4, 7), (21, 4, 6), (26, 3, 5)]
    for x, a, h in toes:
        top = 12 - h
        d.rectangle([x, top + 1, x + a - 1, 13], fill=PIEL)
        d.rectangle([x + 1, top, x + a - 2, top], fill=PIEL)
        d.rectangle([x + 1, top + 1, x + a - 2, top + 2], fill=una)
        d.point((x + 1, top + 1), fill=BLANCO)
        d.rectangle([x + a - 1, top + 2, x + a - 1, 13], fill=PIEL_S)
    if pijama:
        # gorro de dormir a rayas
        for i, y in enumerate(range(0, 6)):
            c = pijama if (y // 2) % 2 == 0 else BLANCO
            d.rectangle([3, y, 26, y], fill=c)
        d.rectangle([24, 0, 28, 3], fill=pijama)
        d.rectangle([27, 3, 29, 5], fill=BLANCO)
    # cara
    ojos_y = 19
    if cara == 'normal':
        for ox in (9, 20):
            d.rectangle([ox, ojos_y, ox + 2, ojos_y + 3], fill=NEGRO)
            d.point((ox + 1, ojos_y), fill=BLANCO)
        d.rectangle([14, 26, 17, 27], fill=CONTORNO)
    elif cara == 'pisa':  # > <
        for ox, s in ((9, 1), (20, -1)):
            pts = [(ox, ojos_y), (ox + 2, ojos_y + 1), (ox, ojos_y + 3)] if s > 0 else [(ox + 2, ojos_y), (ox, ojos_y + 1), (ox + 2, ojos_y + 3)]
            d.line(pts, fill=NEGRO, width=1)
        d.rectangle([13, 25, 18, 28], fill=CONTORNO)
        d.rectangle([14, 27, 17, 28], fill=(230, 80, 100))
    elif cara == 'feliz':  # ^ ^
        for ox in (9, 20):
            d.line([(ox, ojos_y + 2), (ox + 1, ojos_y), (ox + 2, ojos_y + 2)], fill=NEGRO)
        d.rectangle([13, 25, 18, 27], fill=CONTORNO)
        d.rectangle([14, 26, 17, 27], fill=(230, 80, 100))
    # mejillas
    d.rectangle([5, 23, 7, 24], fill=MEJILLA)
    d.rectangle([23, 23, 25, 24], fill=MEJILLA)
    return contorno(im)

def guardar(im, nombre, escala=1):
    if escala != 1:
        im = im.resize((im.width * escala, im.height * escala), Image.NEAREST)
    im.save(O + nombre + '.png')

for lado, una, gorro in (('izq', ROSA, ROSA), ('der', (90, 200, 255), CIAN)):
    for cara in ('normal', 'pisa', 'feliz'):
        guardar(pie(una, cara), f'pie_{lado}_{cara}', 8)
        guardar(pie(una, cara, gorro), f'pie_{lado}_{cara}_pijama', 8)

# ------------------------------------------------------------------ baldosas (las notas)
def huella(d, x0, y0, c):
    d.rectangle([x0 + 2, y0 + 4, x0 + 6, y0 + 10], fill=c)
    d.rectangle([x0 + 3, y0 + 11, x0 + 5, y0 + 11], fill=c)
    for i, (dx, dy) in enumerate(((1, 1), (3, 0), (5, 1), (7, 2))):
        d.point((x0 + dx, y0 + dy + 1), fill=c)

def baldosa(c, cc, oscuro):
    im = nuevo(16, 16, c + (255,))
    d = ImageDraw.Draw(im)
    d.rectangle([0, 0, 15, 15], outline=oscuro)
    d.rectangle([1, 1, 14, 1], fill=cc)
    d.rectangle([1, 1, 1, 14], fill=cc)
    d.rectangle([3, 3, 12, 12], fill=cc)
    huella(d, 4, 2, oscuro)
    return im
guardar(baldosa(ROSA, ROSA_C, (150, 30, 90)), 'baldosa_rosa', 4)
guardar(baldosa(CIAN, CIAN_C, (20, 110, 130)), 'baldosa_cian', 4)
guardar(baldosa(AMARILLO, (255, 240, 170), (160, 110, 0)), 'baldosa_amarilla', 4)
guardar(baldosa(LILA, (220, 205, 255), (80, 50, 170)), 'baldosa_lila', 4)

# ------------------------------------------------------------------ cielo de ciudad (noche) con luna
def cielo_ciudad():
    W, H = 120, 260
    im = nuevo(W, H, MORADO + (255,))
    px = im.load()
    franjas = [(18, 6, 46), (27, 11, 66), (38, 15, 86), (54, 20, 108), (78, 28, 128), (110, 38, 140)]
    for y in range(H):
        f = min(len(franjas) - 1, y * len(franjas) // H)
        c = franjas[f]
        c2 = franjas[min(f + 1, len(franjas) - 1)]
        mezcla = (y * len(franjas) / H) % 1
        for x in range(W):
            # tramado para pasar de una franja a otra
            umbral = ((x % 2) * 2 + (y % 2)) / 4
            px[x, y] = (c2 if mezcla > 0.5 + umbral / 2 else c) + (255,)
    d = ImageDraw.Draw(im)
    for _ in range(70):
        x, y = R.randrange(W), R.randrange(int(H * 0.6))
        px[x, y] = (255, 255, 255, 255) if R.random() < .5 else (200, 180, 255, 255)
    for _ in range(6):
        x, y = R.randrange(3, W - 3), R.randrange(int(H * 0.5))
        for dx, dy in ((0, 0), (1, 0), (-1, 0), (0, 1), (0, -1)):
            px[x + dx, y + dy] = (255, 255, 230, 255)
    # luna
    cx, cy, r = 62, 70, 15
    for y in range(cy - r - 3, cy + r + 4):
        for x in range(cx - r - 3, cx + r + 4):
            dd = math.hypot(x - cx, y - cy)
            if dd <= r + 3 and dd > r:
                px[x, y] = (120, 70, 170, 255)
            if dd <= r:
                c = (245, 240, 255) if (x - cx) + (y - cy) < 6 else (215, 205, 240)
                px[x, y] = c + (255,)
    for (x, y, rr) in ((56, 64, 3), (68, 74, 2), (60, 78, 2), (70, 63, 1)):
        d.ellipse([x - rr, y - rr, x + rr, y + rr], fill=(190, 180, 225))
    return im
guardar(cielo_ciudad(), 'cielo_ciudad')

# ------------------------------------------------------------------ cielo del espacio con la Tierra
def cielo_espacio():
    W, H = 120, 260
    im = nuevo(W, H, (10, 6, 30, 255))
    px = im.load()
    for y in range(H):
        for x in range(W):
            t = y / H
            c = (int(12 + 40 * t), int(8 + 20 * t), int(40 + 80 * t))
            px[x, y] = c + (255,)
    for _ in range(120):
        x, y = R.randrange(W), R.randrange(H)
        px[x, y] = (255, 255, 255, 255)
    cx, cy, r = 60, 75, 26
    for y in range(cy - r, cy + r + 1):
        for x in range(cx - r, cx + r + 1):
            dd = math.hypot(x - cx, y - cy)
            if dd <= r:
                n = math.sin(x * 0.45) * math.cos(y * 0.38) + math.sin((x + y) * 0.2)
                c = (40, 150, 90) if n > 0.6 else ((60, 110, 230) if n > -0.9 else (40, 80, 200))
                if math.sin(x * 0.3 + y * 0.9) > 0.85:
                    c = (240, 245, 255)
                if (x - cx) - (y - cy) > r * 0.9:
                    c = tuple(int(v * 0.55) for v in c)
                px[x, y] = c + (255,)
            elif dd <= r + 2:
                px[x, y] = (120, 180, 255, 255)
    return im
guardar(cielo_espacio(), 'cielo_espacio')

# ------------------------------------------------------------------ fachadas de edificios con ventanas
def fachada(base, luces, semilla):
    r = random.Random(semilla)
    W, H = 24, 48
    im = nuevo(W, H, base + (255,))
    d = ImageDraw.Draw(im)
    d.rectangle([0, 0, W - 1, 1], fill=tuple(min(255, v + 30) for v in base))
    for y in range(4, H - 3, 4):
        for x in range(2, W - 2, 4):
            if r.random() < 0.55:
                c = r.choice(luces)
                d.rectangle([x, y, x + 1, y + 1], fill=c)
            else:
                d.rectangle([x, y, x + 1, y + 1], fill=tuple(max(0, v - 15) for v in base))
    return im
bases = [(40, 24, 80), (58, 30, 96), (34, 30, 70), (70, 36, 110), (48, 22, 70)]
luces = [ROSA, CIAN, AMARILLO, LILA, (255, 240, 200)]
for i in range(8):
    guardar(fachada(bases[i % len(bases)], R.sample(luces, 3), i), f'fachada{i}', 2)

# ------------------------------------------------------------------ letreros de neón
def letrero(color, icono):
    W, H = 12, 18
    im = nuevo(W, H, (20, 10, 40, 255))
    d = ImageDraw.Draw(im)
    d.rectangle([0, 0, W - 1, H - 1], outline=color)
    cx = W // 2
    if icono == 'corazon':
        d.rectangle([3, 6, 4, 7], fill=color); d.rectangle([7, 6, 8, 7], fill=color)
        d.rectangle([3, 8, 8, 9], fill=color); d.rectangle([4, 10, 7, 10], fill=color); d.rectangle([5, 11, 6, 11], fill=color)
    elif icono == 'nota':
        d.rectangle([6, 4, 7, 11], fill=color); d.rectangle([3, 10, 6, 12], fill=color); d.rectangle([7, 4, 9, 5], fill=color)
    elif icono == 'rombo':
        for i in range(4):
            d.rectangle([cx - i - 1, 5 + i, cx + i, 5 + i], fill=color)
            d.rectangle([cx - i - 1, 12 - i, cx + i, 12 - i], fill=color)
    elif icono == 'estrella':
        d.rectangle([5, 4, 6, 13], fill=color); d.rectangle([2, 7, 9, 8], fill=color); d.rectangle([3, 11, 4, 12], fill=color); d.rectangle([7, 11, 8, 12], fill=color)
    elif icono == 'pie':
        huella(d, 2, 3, color)
    elif icono == 'circulo':
        d.ellipse([2, 5, 9, 12], outline=color)
        d.rectangle([5, 8, 6, 9], fill=color)
    return im
iconos = ['corazon', 'nota', 'rombo', 'estrella', 'pie', 'circulo']
colores_neon = [ROSA, CIAN, AMARILLO, LILA]
k = 0
for ic in iconos:
    for c in colores_neon:
        guardar(letrero(c, ic), f'neon{k}', 4)
        k += 1

# ------------------------------------------------------------------ camino
def asfalto(base=(30, 16, 60)):
    im = nuevo(32, 32, base + (255,))
    px = im.load()
    for _ in range(90):
        x, y = R.randrange(32), R.randrange(32)
        v = R.choice([-8, 8, 14])
        px[x, y] = tuple(max(0, min(255, c + v)) for c in base) + (255,)
    return im
guardar(asfalto(), 'asfalto')
guardar(asfalto((150, 140, 175)), 'suelo_luna')
def acera():
    im = nuevo(16, 16, (60, 34, 100, 255))
    d = ImageDraw.Draw(im)
    d.rectangle([0, 0, 15, 0], fill=(90, 56, 140)); d.rectangle([0, 0, 0, 15], fill=(90, 56, 140))
    d.rectangle([8, 0, 8, 15], fill=(44, 24, 76)); d.rectangle([0, 8, 15, 8], fill=(44, 24, 76))
    return im
guardar(acera(), 'acera')

# ------------------------------------------------------------------ farola, cristales, cúpula
def farola():
    im = nuevo(10, 40)
    d = ImageDraw.Draw(im)
    d.rectangle([4, 6, 5, 39], fill=(70, 50, 110))
    d.rectangle([3, 38, 6, 39], fill=(50, 34, 80))
    d.rectangle([2, 1, 7, 5], fill=(255, 230, 150))
    d.rectangle([3, 2, 6, 4], fill=(255, 250, 220))
    d.rectangle([2, 0, 7, 0], fill=(70, 50, 110))
    return contorno(im, (15, 6, 30))
guardar(farola(), 'farola', 6)
def cristal(c, cc):
    im = nuevo(16, 26)
    d = ImageDraw.Draw(im)
    for (x, w, h) in ((2, 4, 16), (6, 5, 24), (11, 4, 18)):
        d.polygon([(x, 25), (x + w, 25), (x + w, 25 - h + 3), (x + w // 2, 25 - h), (x, 25 - h + 3)], fill=c)
        d.line([(x + 1, 24), (x + 1, 25 - h + 4)], fill=cc)
    return contorno(im, (30, 10, 50))
guardar(cristal(ROSA, ROSA_C), 'cristal_rosa', 6)
guardar(cristal(CIAN, CIAN_C), 'cristal_cian', 6)
guardar(cristal(LILA, (230, 220, 255)), 'cristal_lila', 6)
def cupula():
    im = nuevo(28, 16)
    d = ImageDraw.Draw(im)
    d.pieslice([0, 0, 27, 30], 180, 360, fill=(220, 220, 240))
    d.rectangle([0, 14, 27, 15], fill=(160, 160, 190))
    for x in (6, 13, 20):
        d.rectangle([x, 8, x + 2, 10], fill=(255, 220, 120))
    d.rectangle([12, 10, 15, 15], fill=(255, 140, 180))
    return contorno(im, (40, 30, 70))
guardar(cupula(), 'cupula', 6)
def roca():
    im = nuevo(16, 10)
    d = ImageDraw.Draw(im)
    d.ellipse([0, 2, 15, 13], fill=(130, 122, 160))
    d.ellipse([3, 3, 9, 7], fill=(160, 152, 190))
    return contorno(im, (50, 40, 80))
guardar(roca(), 'roca', 6)

# ------------------------------------------------------------------ el corredor de delante (de espaldas)
def corredor(f):
    im = nuevo(14, 26)
    d = ImageDraw.Draw(im)
    # pelo
    d.rectangle([4, 0, 9, 4], fill=(120, 70, 40)); d.rectangle([3, 2, 10, 4], fill=(120, 70, 40)); d.rectangle([5, 1, 7, 1], fill=(160, 100, 60))
    # sudadera
    d.rectangle([3, 5, 10, 14], fill=AMARILLO); d.rectangle([5, 7, 8, 12], fill=(230, 170, 30))
    d.rectangle([1 + f, 6, 2 + f, 12], fill=AMARILLO); d.rectangle([11 - f, 6, 12 - f, 12], fill=AMARILLO)
    # piernas
    d.rectangle([4, 15, 6, 22 - 2 * f], fill=(40, 40, 70)); d.rectangle([7, 15, 9, 20 + 2 * f], fill=(40, 40, 70))
    d.rectangle([4, 23 - 2 * f, 6, 24 - 2 * f], fill=CIAN); d.rectangle([7, 21 + 2 * f, 9, 22 + 2 * f], fill=CIAN)
    return contorno(im, (15, 6, 30))
guardar(corredor(0), 'corredor0', 8)
guardar(corredor(1), 'corredor1', 8)

# ------------------------------------------------------------------ chispa y confeti
def chispa():
    im = nuevo(7, 7)
    d = ImageDraw.Draw(im)
    d.rectangle([3, 0, 3, 6], fill=BLANCO); d.rectangle([0, 3, 6, 3], fill=BLANCO); d.rectangle([2, 2, 4, 4], fill=BLANCO)
    return im
guardar(chispa(), 'chispa', 4)
guardar(nuevo(2, 2, BLANCO + (255,)), 'cuadro', 4)
print('arte pixel listo')

# ------------------------------------------------------------------ el Gran Cerrojo (jefe)
def cerrojo(enfadado):
    im = nuevo(28, 34)
    d = ImageDraw.Draw(im)
    # arco dorado
    d.rectangle([7, 1, 20, 3], fill=AMARILLO); d.rectangle([7, 1, 9, 13], fill=AMARILLO); d.rectangle([18, 1, 20, 13], fill=AMARILLO)
    d.rectangle([8, 1, 19, 1], fill=(255, 240, 170))
    # cuerpo morado
    d.rectangle([2, 12, 25, 32], fill=(150, 110, 210)); d.rectangle([2, 12, 25, 13], fill=(190, 160, 240)); d.rectangle([2, 31, 25, 32], fill=(110, 75, 170))
    for x, y in ((4, 15), (23, 15), (4, 29), (23, 29)):
        d.point((x, y), fill=(90, 60, 140))
    # cejas y ojos
    if enfadado:
        d.line([(6, 16), (11, 18)], fill=NEGRO, width=2); d.line([(21, 16), (16, 18)], fill=NEGRO, width=2)
    else:
        d.line([(6, 17), (11, 18)], fill=NEGRO); d.line([(21, 17), (16, 18)], fill=NEGRO)
    for ox in (7, 17):
        d.rectangle([ox, 19, ox + 3, 22], fill=BLANCO); d.rectangle([ox + 1, 20, ox + 2, 22], fill=NEGRO)
    if enfadado:
        d.rectangle([5, 23, 7, 24], fill=(255, 80, 80)); d.rectangle([20, 23, 22, 24], fill=(255, 80, 80))
    # cerradura como boca
    d.rectangle([12, 24, 15, 26], fill=NEGRO); d.rectangle([13, 27, 14, 30], fill=NEGRO)
    return contorno(im, (40, 15, 60))
guardar(cerrojo(False), 'cerrojo', 8)
guardar(cerrojo(True), 'cerrojo_enfadado', 8)
print('cerrojo listo')
