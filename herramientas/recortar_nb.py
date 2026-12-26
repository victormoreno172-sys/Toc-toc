# Recorta las hojas de Nano Banana: quita el blanco del fondo, separa cada pieza y la guarda en pixel/.
import cv2, numpy as np, sys, os
U = "/mnt/user-data/uploads/"
OUT = "/home/claude/toc-toc/pixel/"
OUT_ARTE = "/home/claude/toc-toc/arte/"

def fondo_blanco(im):
    mn = im.min(axis=2).astype(int); mx = im.max(axis=2).astype(int)
    return ((mn > 236) & (mx - mn < 20)).astype(np.uint8)

def quitar_fondo(im):
    """Quita el fondo blanco, las sombras grises dibujadas y los halos claros que tocan el fondo, y limpia
    el borde (como un croma con blanco): devuelve el color sin mezcla de blanco y la transparencia."""
    imf = im.astype(np.float32)
    mn = imf.min(axis=2); mx = imf.max(axis=2)
    claro = ((mn > 175) & (mx - mn < 34)).astype(np.uint8)      # blanco, gris claro de sombras, halos
    n, lab = cv2.connectedComponents(claro, connectivity=4)
    borde = np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))
    fuera = np.isin(lab, [k for k in borde if k != 0]) & claro.astype(bool)
    a = np.where(fuera, 0.0, 1.0).astype(np.float32)
    # borde suave: cerca del fondo, la transparencia sale de lo blanco que es cada píxel
    cerca = cv2.dilate(fuera.astype(np.uint8), np.ones((5, 5), np.uint8)).astype(bool) & ~fuera
    blanco = np.clip((mn - 120) / (255 - 120), 0, 1) * np.clip(1 - (mx - mn) / 60, 0, 1)
    a[cerca] = np.clip(1 - blanco[cerca], 0, 1)
    a[a < 0.12] = 0
    # quitar el blanco mezclado del color del borde
    aa = np.maximum(a, 1e-3)[:, :, None]
    limpio = np.clip((imf - (1 - aa) * 255) / aa, 0, 255)
    rgb = np.where(cerca[:, :, None], limpio, imf).astype(np.uint8)
    return rgb, (a * 255).astype(np.uint8)

def bandas(proj, n, thr):
    on = proj > thr
    runs = []; i = 0
    while i < len(on):
        if on[i]:
            j = i
            while j < len(on) and on[j]: j += 1
            runs.append([i, j]); i = j
        else: i += 1
    while len(runs) > n:   # unir por el hueco más pequeño
        gaps = [runs[k + 1][0] - runs[k][1] for k in range(len(runs) - 1)]
        k = int(np.argmin(gaps)); runs[k] = [runs[k][0], runs[k + 1][1]]; del runs[k + 1]
    if len(runs) != n:
        raise SystemExit("bandas: %d en vez de %d" % (len(runs), n))
    return runs

def guardar(rgba, nombre, lado, carpeta=OUT):
    h, w = rgba.shape[:2]
    s = lado / max(h, w)
    if s < 1:
        a = rgba[:, :, 3:4].astype(np.float32) / 255
        pre = (rgba[:, :, :3].astype(np.float32) * a)
        pre = cv2.resize(pre, (max(1, round(w * s)), max(1, round(h * s))), interpolation=cv2.INTER_AREA)
        aa = cv2.resize(rgba[:, :, 3].astype(np.float32), (pre.shape[1], pre.shape[0]), interpolation=cv2.INTER_AREA)
        rgb = np.clip(pre / np.maximum(aa[:, :, None] / 255, 1e-3), 0, 255)
        rgba = np.dstack([rgb, aa]).astype(np.uint8)
    cv2.imwrite(carpeta + nombre + ".png", rgba)

def hoja(f, filas, nombres, lado, thr=6):
    im = cv2.imread(U + f + "-image.jpg")
    im, a = quitar_fondo(im)
    fg = (a > 0).astype(np.uint8)
    rb = bandas(fg.sum(1), len(filas), thr)
    k = 0
    for (y0, y1), nc in zip(rb, filas):
        cb = bandas(fg[y0:y1].sum(0), nc, thr)
        for x0, x1 in cb:
            sub = fg[y0:y1, x0:x1]; ys = np.where(sub.sum(1) > 0)[0]
            yy0, yy1 = y0 + ys[0], y0 + ys[-1] + 1
            pieza = np.dstack([im[yy0:yy1, x0:x1], a[yy0:yy1, x0:x1]])
            if nombres[k]:
                guardar(pieza, nombres[k], lado)
            k += 1

def textura_continua(t):
    h, w = t.shape[:2]
    sh = np.roll(np.roll(t, h // 2, 0), w // 2, 1).astype(np.float32)
    yy, xx = np.mgrid[0:h, 0:w]
    d = np.minimum(np.minimum(yy, h - 1 - yy) / (h / 2), np.minimum(xx, w - 1 - xx) / (w / 2))
    wgt = np.clip(d * 2.2, 0, 1)[:, :, None]
    return (t.astype(np.float32) * wgt + sh * (1 - wgt)).astype(np.uint8)

def texturas(f, nombres):
    im = cv2.imread(U + f + "-image.jpg")
    fg = (fondo_blanco(im) == 0).astype(np.uint8)
    rb = bandas(fg.sum(1), 2, 200)
    k = 0
    for y0, y1 in rb:
        for x0, x1 in bandas(fg[y0:y1].sum(0), 3, 200):
            t = im[y0 + 6:y1 - 6, x0 + 6:x1 - 6]
            s = min(t.shape[:2]); t = t[:s, :s]
            t = cv2.resize(textura_continua(t), (256, 256), interpolation=cv2.INTER_AREA)
            cv2.imwrite(OUT + nombres[k] + ".png", t); k += 1

def fondo(f, nombre):
    im = cv2.imread(U + f + "-image.jpg")
    h, w = im.shape[:2]
    cv2.imwrite(OUT + nombre + ".png", cv2.resize(im, (1024, round(h * 1024 / w)), interpolation=cv2.INTER_AREA))

hoja("f27e2d3d", [6], ["pie_izq_normal", "pie_izq_pisa", "pie_izq_feliz", "pie_der_normal", "pie_der_pisa", "pie_der_feliz"], 256)
hoja("ab7c8b46", [8], ["edificio%d" % i for i in range(8)], 512, thr=20)
hoja("7c7ae815", [4] * 4, ["farola_neon", "maquina", "cono", "hidrante", "banco", "palmera_maceta", "papelera", "patinete", "flecha", "cabina", "bici", "charco", "gato", "buzon", "carrito", "altavoz"], 256)
hoja("91f79b01", [4] * 4, ["casa_nieve0", "casa_nieve1", "arbol_navidad", "abeto", "muneco", "farola_nieve", "pinguino", "iglu", "trineo", "regalos", "baston", "hielo", "banco_nieve", "reno", "valla_nieve", "farolillo"], 256)
hoja("7eadd57a", [4] * 4, ["palmera", "palmera_baja", "caseta", "sombrilla", "tumbona", "tabla", "socorrista", "castillo", "pelota", "cangrejo", "estrella_mar", "caracola", "cubo", "carrito_helado", "antorcha", "coco"], 256)
hoja("4cd90cb1", [4], ["baldosa_rosa", "baldosa_cian", "baldosa_amarilla", "baldosa_lila"], 256)
hoja("6bc8605f", [5] * 4, ["ic_moneda", "ic_diamante", "ic_estrella", "ic_estrella_vacia", "ic_candado", "ic_engranaje", "ic_casa", "ic_trofeo", "ic_tienda", "ic_amigos", "ic_corona", "ic_jugar", "ic_pie", "ic_piano", "ic_cofre", "ic_reloj", "ic_entrada", "ic_regalo", "ic_corazon", "ic_nota"], 128)
hoja("9c15917b", [3] * 3, ["pr_cofre", "pr_cofre_abierto", "pr_monedas", "pr_diamantes", "pr_pase", "pr_regalo", "pr_llave", "pr_corona", "pr_trofeo"], 256)
hoja("6dc3ed14", [5, 5], ["liga_trofeo%d" % i for i in range(5)] + ["liga_medalla%d" % i for i in range(5)], 192)
hoja("cd224fd1", [6, 6], ["cerrojo", "cerrojo_enfadado", "cerrojo_dolor", "cerrojo_risa", "cerrojo_mareo", "cerrojo_ko", "at_ladrillo", "at_candado", "at_llave", "at_cadena", "at_hielo", "at_yunque"], 256)
hoja("9c98b83a", [4] * 4, ["ef_brillo", "ef_estallido", "ef_onda", "ef_confeti", "copo", "gota", "burbuja", "ef_notas", "ef_corazon", "ef_humo", "ef_luz", "ef_petalos", "ef_rayo", "ef_moneda", "ef_velocidad", "ef_estrellas"], 128, thr=2)
hoja("95784f19", [4] * 4, ["cristal_rosa", "cristal_cian", "cupula", "roca", "cohete", "parabolica", "alien", "bandera", "rover", "torre", "astronauta", "crater", "asteroide", "ovni", "farola_luna", "robot"], 256)
hoja("7d0e0fca", [4] * 4, ["coral_rosa", "coral_naranja", "alga", "pez_amarillo", "pez_rosa", "medusa", "tortuga", "pulpo", "cofre_hundido", "ancla", "concha", "estrella_roja", "erizo", "pez_globo", "cangrejo_rojo", "burbujas"], 256)
texturas("82e33081", ["asfalto", "acera", "suelo_nieve", "suelo_arena", "suelo_luna", "suelo_mar"])
fondo("5d6706a2", "fondo_espacio"); fondo("b22c848e", "fondo_aurora"); fondo("8edceeee", "fondo_mar")
print("ok")
