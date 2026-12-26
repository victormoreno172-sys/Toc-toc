# Prepara las canciones CC0 de Toc Toc a partir del audio original y del MIDI de su propio autor.
# El MIDI y el audio salen del mismo proyecto, así que cada nota del mapa cae donde suena de verdad.
#   uso: gen_canciones_libres.py CARPETA_CON_LOS_MP3 [SALIDA]
# Necesita mido, numpy, ffmpeg y fluidsynth con el banco FluidR3 (para los 4 «toc» de la cuenta atrás).
import json, os, subprocess, sys, tempfile
import mido
import numpy as np

AQUI = os.path.dirname(os.path.abspath(__file__))
AUDIO = sys.argv[1]
SALIDA = sys.argv[2] if len(sys.argv) > 2 else os.path.join(AQUI, '..', 'musica')
SF2 = '/usr/share/sounds/sf2/FluidR3_GM.sf2'
SR = 44100

# secciones: (nombre, compás en el que empieza). extra: contratiempos que caben como mucho en cada compás.
# quita: compases del principio que se saltan (cuando solo hay batería y no habría nada que tocar).
# El audio va tal cual lo hizo su autor, sin instrumentos añadidos ni filtros: Bictor quiere las notas originales.
CANCIONES = [
    ('puerta1', 'pop_city', 2, 0, [('intro', 0), ('calle', 4), ('estribillo', 20), ('final', 28)]),
    ('puerta2', 'cliff_road', 2, 0, [('intro', 0), ('calle', 4), ('estribillo', 16), ('puente', 20), ('final', 24)]),
    ('puerta3', 'captain_glouglou', 3, 4, [('intro', 0), ('calle', 4), ('estribillo', 16), ('puente', 24), ('final', 32)]),
    ('puerta4', 'road4_fight', 3, 0, [('intro', 0), ('calle', 4), ('estribillo', 20), ('puente', 28), ('final', 36)]),
]

def leer(ruta):
    b = subprocess.run(['ffmpeg', '-v', 'error', '-i', ruta, '-ac', '2', '-ar', str(SR), '-f', 'f32le', '-'],
                       check=True, capture_output=True).stdout
    return np.frombuffer(b, np.float32).reshape(-1, 2)

def tocar(notas, programa, B, tmp):
    """Toca notas (pulso, altura, duración en pulsos) con FluidR3. programa None = percusión."""
    mf = mido.MidiFile(ticks_per_beat=480)
    p = mido.MidiTrack(); mf.tracks.append(p)
    ch = 9 if programa is None else 0
    p.append(mido.MetaMessage('set_tempo', tempo=int(round(B * 1e6))))
    if programa is not None:
        p.append(mido.Message('program_change', channel=0, program=programa))
    ev = [(round(b * 480), 1, n) for b, n, _ in notas] + [(round((b + d) * 480), 0, n) for b, n, d in notas]
    antes = 0
    for t, on, n in sorted(ev):
        p.append(mido.Message('note_on' if on else 'note_off', channel=ch, note=n, velocity=115 if on else 0, time=t - antes))
        antes = t
    mf.save(tmp + '/c.mid')
    subprocess.run(['fluidsynth', '-ni', '-g', '0.6', '-r', str(SR), '-F', tmp + '/c.wav', SF2, tmp + '/c.mid'],
                   check=True, capture_output=True)
    return leer(tmp + '/c.wav')

# ---- qué notas se oyen de verdad. El MIDI dice qué notas hay; la grabación, cuáles se distinguen entre el resto.
N = 4096
FREC = np.fft.rfftfreq(N, 1 / SR)
ALTAVOZ = (FREC / 350) ** 2 / np.sqrt(1 + (FREC / 350) ** 4)     # un móvil casi no suena por debajo de 350 Hz
VENTANA = np.hanning(N)

def espectro(x, i):
    return (np.abs(np.fft.rfft(x[max(0, i):max(0, i) + N] * VENTANA)) * ALTAVOZ) ** 2

def armonicos(nota):
    f = 440 * 2 ** ((nota - 69) / 12)
    return sorted({int(round(f * h * N / SR)) + e for h in range(1, 7) for e in (-1, 0, 1) if f * h < 8000})

def notas_claras(mf, x, B):
    """{pulso: (pista, nota, claridad, segundos que se oye)} con la nota original que mejor se distingue."""
    x = np.concatenate([np.zeros(N, np.float32), x.mean(1), np.zeros(2 * SR, np.float32)])
    todas = {}
    for t in mf.tracks:
        if t.name in ('drum', 'onettbass'):               # ni batería ni bajo
            continue
        a = 0
        for m in t:
            a += m.time
            b = a / mf.ticks_per_beat
            if m.type == 'note_on' and m.velocity and abs(b * 2 - round(b * 2)) < .01:
                k = (round(b * 2) / 2, t.name)
                todas[k] = max(todas.get(k, 0), m.note)
    normal = np.median([espectro(x, N + int(b * B * SR)).sum() for b, _ in todas])
    claras, antes = {}, None
    for b, v in sorted(todas):
        nota, k, i = todas[b, v], armonicos(todas[b, v]), N + int(b * B * SR)
        ahora, previo = espectro(x, i + 100), espectro(x, i - N)
        e, piso = ahora[k].sum(), normal * 1e-4
        presencia = 10 * np.log10(e / ahora.sum() + 1e-9)            # cuánto de lo que suena es esa nota
        ataque = 10 * np.log10((e + piso) / (previo[k].sum() + piso))  # cuánto sube al empezar
        nivel = 10 * np.log10(e / normal + 1e-9)                      # cuánto suena frente al resto de la canción
        if presencia > -7 and ataque > 4 and nivel > -9:
            gana = presencia + (2 if v == antes else 0)                # mejor seguir con el mismo instrumento
            if b not in claras or gana > claras[b][2]:
                dura = 0.0
                while dura < 4 and i + int((dura + .1) * SR) + N < len(x) and espectro(x, i + int((dura + .1) * SR))[k].sum() > e / 16:
                    dura += .05
                claras[b] = (v, nota, gana, round(dura, 2))
        if b in claras:
            antes = claras[b][0]
    return claras

def fuerza(x):
    return np.sqrt(np.mean(x ** 2))

def hacer(nombre, archivo, extra, quita, partes, tmp):
    mf = mido.MidiFile(os.path.join(AQUI, 'canciones_cc0', archivo + '.mid'))
    tempo = [m.tempo for t in mf.tracks for m in t if m.type == 'set_tempo'][0]
    B = round(tempo / 1e6, 6)
    original = leer(os.path.join(AUDIO, archivo + '.mp3'))
    claras = {b - quita * 4: x for b, x in notas_claras(mf, original, B).items() if b >= quita * 4}
    original = original[int(round(quita * 4 * B * SR)):].copy()
    if quita:
        original[:220] *= np.linspace(0, 1, 220)[:, None]
    compases = int(round(len(original) / SR / (4 * B)))

    # ---- qué notas se tocan: solo las claras
    elegidas, dura = [], {}
    for c in range(compases):
        cand = {b: x for b, x in claras.items() if c * 4 <= b < c * 4 + 4}
        fuertes = [b for b in cand if b == int(b)]
        flojas = sorted((b for b in cand if b != int(b)), key=lambda b: -cand[b][2])
        for b in fuertes + flojas[:max(extra, 4 - len(fuertes))]:
            elegidas.append((b, cand[b][0], cand[b][1]))
            dura[b] = cand[b][3]
    elegidas.sort()
    alturas = {v: sorted({n for _, w, n in elegidas if w == v}) for v in {w for _, w, _ in elegidas}}
    dedos, antes, seguidas = [], None, 0
    for b, v, n in elegidas:
        l = min(3, alturas[v].index(n) * 4 // len(alturas[v]))
        if antes and antes[0] == v:
            if n == antes[1] and seguidas < 3:
                l = antes[2]
            elif l == antes[2]:
                l += 1 if (n > antes[1] or l == 0) and l < 3 else -1
        elif antes and l == antes[2]:
            l = (l + 1) % 4
        seguidas = seguidas + 1 if antes and l == antes[2] else 1
        antes = (v, n, l)
        dedos.append({'t': round((b + 4) * B, 4), 'l': l, 'd': dura[b]})    # d: segundos que se oye la nota

    # ---- pies: mismo reparto que siempre (dos pies por pulso; en intro y puente, menos)
    secciones = [{'nombre': 'cuenta', 't': 0.0}] + [{'nombre': p, 't': round((i * 4 + 4) * B, 3)} for p, i in partes]
    pies, i = [], 0
    for c in range(compases):
        parte, ini = [(p, k) for p, k in partes if k <= c][-1]
        ultimo = c == compases - 1
        for k in range(8):
            if (parte == 'intro' and k % 4) or (parte == 'puente' and k % 2) or (ultimo and k):
                continue
            t = round((c * 4 + 4 + k / 2) * B, 4)
            n = {'t': t, 'l': i % 2, 'o': k % 2}
            i += 1
            pies.append(n)
            if parte in ('estribillo', 'final') and k == 0 and (c - ini) % 4 == 0:
                n['par'] = 1
                pies.append({'t': t, 'l': 1 - n['l'], 'par': 1, 'o': 0})
    pies.sort(key=lambda n: (n['t'], n['l']))

    # ---- audio: cuenta atrás + canción original entera; la misma para pies y dedos
    antes_n = int(round(4 * B * SR))
    largo = antes_n + len(original) + SR // 2
    total = np.zeros((largo, 2), np.float32)
    g = min(10 ** (-15 / 20) / fuerza(original), .95 / np.abs(original).max())
    total[antes_n:antes_n + len(original)] = original * g
    toc = tocar([(k, 76 if k < 3 else 77, .4) for k in range(4)], None, B, tmp)[:antes_n]
    toc = toc * (.5 / np.abs(toc).max())

    total[:len(toc)] += toc
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'f32le', '-ar', str(SR), '-ac', '2', '-i', '-',
                    '-c:a', 'libvorbis', '-q:a', '6', os.path.join(SALIDA, nombre + '.ogg')],
                   input=total.tobytes(), check=True)
    json.dump({'bpm': round(60 / B, 3), 'duracion': round((compases * 4 + 4) * B, 3), 'secciones': secciones,
               'pies': pies, 'dedos': dedos}, open(os.path.join(SALIDA, nombre + '.json'), 'w'), ensure_ascii=False)
    print('por compás:', [sum(c * 4 <= b < c * 4 + 4 for b, _, _ in elegidas) for c in range(compases)], {v: sum(w == v for _, w, _ in elegidas) for v in alturas})
    print(nombre, archivo, round(60 / B), 'ppm', compases, 'compases', round(largo / SR, 1), 's', len(pies), 'pasos', len(dedos), 'notas')

with tempfile.TemporaryDirectory() as tmp:
    for c in CANCIONES:
        hacer(*c, tmp)
