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
# Instrumento (General MIDI) que marca las notas de cada pista: el que suena en ese momento de la canción. Todos
# arrancan en menos de 15 ms; por eso las cuerdas van en pizzicato y no con arco, que tarda más de 90 ms en oírse.
MARCA = {
    'marimba': 12, 'acoustic': 25, 'mellowpiano': 0, 'overdriveguitar': 27, 'synthlead': 80, 'synthlead2': 62,
    'sawtooth': 84, 'trumpet': 56, 'strings1': 45, 'strings2': 45, 'strings3': 45,
    'onettbass': 24,   # no hay melodía en ese trozo: guitarra española con las notas del bajo, más agudas
}

# secciones: (nombre, compás en el que empieza). voces: qué pista se toca, por orden de preferencia: primero la
# melodía y luego los acordes. Nunca la batería. El bajo solo si en ese compás no hay nada más, y entonces lo que
# se oye al tocar es la nota marcada, no el bajo.
# extra: cuántas notas a contratiempo caben como mucho en cada compás. Cada nota
# que se toca suena además marcada por delante de la música, con el instrumento de esa pista (MARCA).
CANCIONES = [
    ('puerta1', 'pop_city', 1, [('intro', 0), ('calle', 4), ('estribillo', 20), ('final', 28)],
     ['marimba', 'synthlead2', 'synthlead', 'mellowpiano', 'acoustic', 'onettbass']),
    ('puerta2', 'penguin', 1, [('intro', 0), ('calle', 2), ('estribillo', 10), ('puente', 22), ('final', 30)],
     ['trumpet', 'mellowpiano', 'overdriveguitar', 'sawtooth', 'onettbass']),
    ('puerta3', 'captain_glouglou', 2, [('intro', 0), ('calle', 4), ('estribillo', 20), ('puente', 28), ('final', 36)],
     ['synthlead2', 'overdriveguitar', 'sawtooth', 'strings2', 'strings3', 'onettbass']),
    ('puerta4', 'road4_fight', 2, [('intro', 0), ('calle', 4), ('estribillo', 20), ('puente', 28), ('final', 36)],
     ['synthlead', 'overdriveguitar', 'mellowpiano', 'strings3', 'strings1', 'onettbass']),
]

def leer(ruta):
    b = subprocess.run(['ffmpeg', '-v', 'error', '-i', ruta, '-ac', '2', '-ar', str(SR), '-f', 'f32le', '-'],
                       check=True, capture_output=True).stdout
    return np.frombuffer(b, np.float32).reshape(-1, 2)

def tocar(notas, programa, B, tmp, estira=1):
    """Toca notas (pulso, altura, duración en pulsos) con FluidR3. programa None = percusión."""
    mf = mido.MidiFile(ticks_per_beat=480)
    p = mido.MidiTrack(); mf.tracks.append(p)
    ch = 9 if programa is None else 0
    p.append(mido.MetaMessage('set_tempo', tempo=int(round(B * 1e6))))
    if programa is not None:
        p.append(mido.Message('program_change', channel=0, program=programa))
    ev = [(round(b * 480), 1, n) for b, n, _ in notas] + [(round((b + d * estira) * 480), 0, n) for b, n, d in notas]
    antes = 0
    for t, on, n in sorted(ev):
        p.append(mido.Message('note_on' if on else 'note_off', channel=ch, note=n, velocity=115 if on else 0, time=t - antes))
        antes = t
    mf.save(tmp + '/c.mid')
    subprocess.run(['fluidsynth', '-ni', '-g', '0.6', '-r', str(SR), '-F', tmp + '/c.wav', SF2, tmp + '/c.mid'],
                   check=True, capture_output=True)
    return leer(tmp + '/c.wav')

def fuerza(x):
    return np.sqrt(np.mean(x ** 2))

def hacer(nombre, archivo, extra, partes, voces, tmp):
    mf = mido.MidiFile(os.path.join(AQUI, 'canciones_cc0', archivo + '.mid'))
    tempo = [m.tempo for t in mf.tracks for m in t if m.type == 'set_tempo'][0]
    B = round(tempo / 1e6, 6)
    pistas = {}
    for t in mf.tracks:
        a, d = 0, {}
        for m in t:
            a += m.time
            if m.type == 'note_on' and m.velocity:
                b = a / mf.ticks_per_beat
                d[b] = max(d.get(b, 0), m.note)          # si hay acorde, la nota de arriba
        if d:
            pistas[t.name] = d
    original = leer(os.path.join(AUDIO, archivo + '.mp3'))
    compases = int(round(len(original) / SR / (4 * B)))

    # ---- qué notas se tocan
    elegidas = []                                         # (pulso, altura relativa a su pista)
    for c in range(compases):
        def en(v):
            return {b: n for b, n in pistas.get(v, {}).items()
                    if c * 4 <= b < c * 4 + 4 and abs(b * 2 - round(b * 2)) < .01}
        voz = next((v for v in voces if len(en(v)) >= 2), None) or next((v for v in voces if en(v)), None)
        if not voz:
            continue
        cand = en(voz)
        parte = [p for p, i in partes if i <= c][-1]
        fuertes = [b for b in cand if abs(b - round(b)) < .01]
        if parte == 'intro':
            fuertes = [b for b in fuertes if abs(b % 2) < .01]
        flojas = [] if parte in ('intro', 'puente') else [b for b in cand if b not in fuertes and abs(b - round(b)) > .01]
        # contratiempos: primero los que no tienen vecina en el pulso (son la melodía de verdad)
        flojas.sort(key=lambda b: ((b - .5 in fuertes) + (b + .5 in fuertes), -(b % 4)))
        caben = max(extra + (parte == 'final'), 4 - len(fuertes))  # si la melodía va a contratiempo, se respeta
        for b in fuertes + flojas[:caben]:
            elegidas.append((b, voz, cand[b]))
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
        dedos.append({'t': round((b + 4) * B, 4), 'l': l})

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

    # ---- audio: cuenta atrás + canción original entera; en dedos, además, las notas que se tocan van marcadas
    antes_n = int(round(4 * B * SR))
    largo = antes_n + len(original) + SR // 2
    total = np.zeros((largo, 2), np.float32)
    g = min(10 ** (-15 / 20) / fuerza(original), .95 / np.abs(original).max())
    total[antes_n:antes_n + len(original)] = original * g
    toc = tocar([(k, 76 if k < 3 else 77, .4) for k in range(4)], None, B, tmp)[:antes_n]
    toc = toc * (.5 / np.abs(toc).max())

    # cada pista sube o baja octavas enteras para que la marca quede en la zona que mejor se oye
    sube = {v: 12 * round((77 + (5 if 'strings' in v else 0) - np.median([n for _, w, n in elegidas if w == v])) / 12) for v in alturas}
    def con_marca(notas):
        finales = [x[0] for x in notas[1:]] + [1e9]
        capa = np.zeros((largo, 2), np.float32)
        for w in {v for _, v, _ in notas}:
            ms = [(b + 4, int(n + sube[v]), min(1.0, sig - b) * .95) for (b, v, n), sig in zip(notas, finales) if v == w]
            # cada altura se toca suelta y se iguala de volumen, para que ninguna nota se quede floja
            clases = sorted({(n, round(d, 3)) for _, n, d in ms})
            x = tocar([(i * 4, n, d) for i, (n, d) in enumerate(clases)], MARCA[w], .5, tmp, B / .5)
            for b, n, d in ms:
                i = clases.index((n, round(d, 3))) * 2 * SR
                y = x[i:i + int((d * B + .35) * SR)]
                y = y / fuerza(y[:SR // 8]) * np.minimum(1, np.arange(len(y), 0, -1) / (.1 * SR))[:, None]
                k = int(round(b * B * SR))
                y = y[:largo - k]
                capa[k:k + len(y)] += y
        musica = total * .5                               # la canción baja 6 dB y la nota marcada queda por delante
        y = musica + capa * (2.2 * fuerza(musica[antes_n:]))
        return y * min(1, .95 / np.abs(y).max())
    def guardar(x, final):
        x = x.copy(); x[:len(toc)] += toc
        subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'f32le', '-ar', str(SR), '-ac', '2', '-i', '-',
                        '-c:a', 'libvorbis', '-q:a', '5', os.path.join(SALIDA, nombre + final + '.ogg')],
                       input=x.tobytes(), check=True)
    guardar(total, '')                                                        # pies
    guardar(con_marca(elegidas), '_dedos')                                     # dedos, Normal y Difícil
    guardar(con_marca([e for e in elegidas if abs(e[0] - round(e[0])) < .01]), '_facil')  # dedos, Fácil: solo el pulso
    json.dump({'bpm': round(60 / B, 3), 'duracion': round((compases * 4 + 4) * B, 3), 'secciones': secciones,
               'pies': pies, 'dedos': dedos}, open(os.path.join(SALIDA, nombre + '.json'), 'w'), ensure_ascii=False)
    vacios = [c for c in range(compases) if not any(c * 4 <= b < c * 4 + 4 and b == int(b) for b, _, _ in elegidas)]
    print('compases sin nota en Fácil:', vacios, '| voces:', {v: sum(w == v for _, w, _ in elegidas) for v in alturas})
    print(nombre, archivo, round(60 / B), 'ppm', compases, 'compases', round(largo / SR, 1), 's', len(pies), 'pasos', len(dedos), 'notas')

with tempfile.TemporaryDirectory() as tmp:
    for c in CANCIONES:
        hacer(*c, tmp)
