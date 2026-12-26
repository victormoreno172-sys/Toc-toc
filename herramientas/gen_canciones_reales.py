# Canciones de Toc Toc con instrumentos reales grabados (banco FluidR3 GM, licencia MIT).
# Escribe un MIDI con el arreglo y lo toca con fluidsynth; además saca la partitura de pies y dedos.
import json, subprocess, sys, os
import numpy as np
import mido
SF2 = '/usr/share/sounds/sf2/FluidR3_GM.sf2'
SALIDA = sys.argv[1] if len(sys.argv) > 1 else '/home/claude/toc-toc/musica/'
TPB = 480

import wave
def leer_wav(ruta):
    with wave.open(ruta) as w:
        ch, n = w.getnchannels(), w.getnframes()
        x = np.frombuffer(w.readframes(n), np.int16).astype(np.float32) / 32768
    return x.reshape(-1, ch)

def escribir_wav(ruta, x):
    with wave.open(ruta, 'wb') as w:
        w.setnchannels(x.shape[1]); w.setsampwidth(2); w.setframerate(44100)
        w.writeframes((x * 32767).astype(np.int16).tobytes())

def acordes(tonica, menor):
    if not menor:
        G = [(0, [0, 4, 7]), (5, [5, 9, 12]), (7, [7, 11, 14]), (9, [9, 12, 16]), (2, [2, 5, 9])]
    else:
        G = [(0, [0, 3, 7]), (5, [5, 8, 12]), (7, [7, 11, 14]), (8, [8, 12, 15]), (3, [3, 7, 10])]
    return [(tonica + r, [tonica + x for x in c]) for r, c in G]

def armonia(notas, tonica, menor):
    best = None
    for raiz, ch in acordes(tonica, menor):
        pcs = {x % 12 for x in ch}
        sc = sum(d for m, d in notas if m is not None and m % 12 in pcs) + (.3 if raiz == tonica else 0)
        if best is None or sc > best[0]:
            best = (sc, raiz, ch)
    return best[1], best[2]

def hacer(nombre, bpm, tonica, menor, mel, pasadas, inst):
    B = 60 / bpm
    BAR = 4 * B
    melb = sum(d for _, d in mel)
    nbm = int(np.ceil(melb / 4))
    plan = [('cuenta', 1, None), ('intro', 2, None)] + [(sec, nbm, (tp, lead)) for sec, tp, lead in pasadas]
    eventos = []  # (tiempo en pulsos, canal, nota, velocidad, duración en pulsos)
    def nota(beat, ch, n, v, dur):
        eventos.append((beat, ch, n, v, dur))
        return len(eventos) - 1
    mel_t = []
    t = 0
    for m, d in mel:
        mel_t.append((t, m, d))
        t += d
    secciones = []
    pies = []
    dedos = []
    b0 = 0  # pulso de inicio de cada parte
    for sec, nb, info in plan:
        secciones.append({'nombre': sec, 't': round(b0 * B, 3)})
        for b in range(nb):
            tb = b0 + b * 4
            if sec == 'cuenta':
                for k in range(4):
                    nota(tb + k, 9, 76 if k < 3 else 77, 120, 0.4)   # bloque de madera: toc toc toc toc
                continue
            notasbar = [(m, d) for (tt, m, d) in mel_t if b * 4 <= tt < (b + 1) * 4] if info else []
            raiz, ch = armonia(notasbar or [(tonica, 1)], tonica, menor)
            full = sec in ('estribillo', 'final')
            light = sec in ('intro', 'puente')
            # batería
            for k in range(4):
                nota(tb + k, 9, 36, 115 if not light else 90, 0.25)              # bombo
                if k in (1, 3) and sec != 'intro':
                    nota(tb + k, 9, 38, 105, 0.25)                                 # caja
                    if full:
                        nota(tb + k, 9, 39, 90, 0.25)                              # palmas
            for k in range(8):
                nota(tb + k / 2, 9, 42 if not (full and k % 2) else 46, 70 if k % 2 else 55, 0.2)  # charles
            if b == 0 and sec in ('estribillo', 'final', 'calle'):
                nota(tb, 9, 49, 110, 1)                                            # platillo
            if inst.get('pandereta') and sec != 'intro':
                for k in range(8):
                    nota(tb + k / 2, 9, 54, 60 if k % 2 else 75, 0.2)
            # bajo
            bajo = raiz - 12 if raiz - 12 >= 36 else raiz
            while bajo > 47:
                bajo -= 12
            for k in range(8):
                if sec != 'intro' or k % 2 == 0:
                    nota(tb + k / 2, 2, bajo + (7 if k in (3, 7) and full else 0), 100, 0.45)
            # acordes
            for c in ch:
                cc = c + 12 if c < 60 else c
                if inst['acorde_ritmo']:
                    for k in (0, 1.5, 2.5, 3.5) if full else (0, 2):
                        nota(tb + k, 1, cc, 70, 0.4 if full else 1.8)
                else:
                    nota(tb, 1, cc, 60 if not full else 72, 3.9)
            # pies: un paso cada medio pulso (o=1 en los medios), menos en intro y puente
            ult = (b == nb - 1) and sec in ('calle', 'estribillo', 'final')
            for k in range(8):
                if sec == 'intro' and k % 4:
                    continue
                if sec == 'puente' and k % 2:
                    continue
                if ult and k >= 2:
                    continue
                pies.append((round((tb + k / 2) * B, 4), k % 2, sec))
            if ult:
                pies.append((round((tb + 1) * B, 4), 'mantener', sec))
            if sec == 'intro':
                for k in (0, 2):
                    dedos.append({'t': round((tb + k) * B, 4), 'l': [1, 2][k // 2], 'son': ((0, tonica + 12 + (7 if k else 0), 100, 1.0),)})
        if info:
            tp, lead = info
            for (tt, m, d) in mel_t:
                if m is None:
                    continue
                evs = [nota(b0 + tt, 0 if lead == 1 else 3, m + tp, 112, d * 0.92)]
                if sec == 'final':
                    evs.append(nota(b0 + tt, 3 if lead == 1 else 0, m + tp + 12, 80, d * 0.9))   # doblada una octava arriba en el final
                dedos.append({'t': round((b0 + tt) * B, 4), 'm': m + tp, 'ev': evs})
        b0 += nb * 4
    total_beats = b0
    # ---- partituras
    alturas = sorted({n['m'] for n in dedos if 'm' in n})
    dedos.sort(key=lambda n: n['t'])
    pm, pl = None, 1
    for n in dedos:
        if 'm' in n:
            m = n.pop('m')
            r = alturas.index(m)
            l = min(3, r * 4 // len(alturas))
            if pm is not None and m != pm and l == pl:
                l = max(0, min(3, pl + (1 if m > pm else -1)))
            if pm is not None and m == pm:
                l = pl
            n['l'] = l
            pm, pl = m, l
    limpio = []
    ult = [-9] * 4
    for n in dedos:
        if n['t'] - ult[n['l']] < B * 0.45 or any(abs(n['t'] - o['t']) < .01 for o in limpio):
            continue
        limpio.append(n)
        ult[n['l']] = n['t']
    pies_l = []
    i = 0
    for t, o, sec in pies:
        if o == 'mantener':
            for l in (0, 1):
                pies_l.append({'t': t, 'l': l, 'par': 1, 'h': round(2 * B, 3)})
            continue
        pies_l.append({'t': t, 'l': i % 2, 'o': o})
        i += 1
    ini = {x['nombre']: x['t'] for x in secciones}
    extra = []
    for n in pies_l:
        if n.get('par') or n.get('o') != 0:
            continue
        for sname in ('estribillo', 'final'):
            if sname in ini and n['t'] >= ini[sname] - 1e-6:
                fin = [x['t'] for x in secciones if x['t'] > ini[sname] + 1e-6]
                lim = min(fin) if fin else 1e9
                if n['t'] < lim and abs(((n['t'] - ini[sname]) / BAR) % 4) < 1e-3:
                    n['par'] = 1
                    extra.append({'t': n['t'], 'l': 1 - n['l'], 'par': 1, 'o': 0})
    pies_l += extra
    pies_l.sort(key=lambda n: (n['t'], n['l']))
    # ---- audio: canción entera (pies), acompañamiento sin las notas que se tocan (dedos) y una muestra por nota
    tocadas = {e for n in limpio for e in n.get('ev', [])}
    largo = total_beats * B + 2.5
    def midi(evs, ruta):
        mf = mido.MidiFile(ticks_per_beat=TPB)
        pista = mido.MidiTrack(); mf.tracks.append(pista)
        pista.append(mido.MetaMessage('set_tempo', tempo=mido.bpm2tempo(bpm)))
        for ch, prog in ((0, inst['melodia']), (1, inst['acordes']), (2, inst['bajo']), (3, inst['melodia2'])):
            pista.append(mido.Message('program_change', channel=ch, program=prog))
        for ch, vol, rev in ((0, 110, 50), (1, 70, 70), (2, 105, 20), (3, 90, 60), (9, 100, 30)):
            pista.append(mido.Message('control_change', channel=ch, control=7, value=vol))
            pista.append(mido.Message('control_change', channel=ch, control=91, value=rev))
        msgs = []
        for beat, ch, n, v, dur in evs:
            msgs.append((int(round(beat * TPB)), 1, mido.Message('note_on', channel=ch, note=int(n), velocity=int(v))))
            msgs.append((int(round((beat + dur) * TPB)), 0, mido.Message('note_off', channel=ch, note=int(n), velocity=0)))
        msgs.sort(key=lambda x: (x[0], x[1]))
        ahora = 0
        for tk, _, m in msgs:
            m.time = tk - ahora; ahora = tk; pista.append(m)
        mf.save(ruta + '.mid')
        subprocess.run(['fluidsynth', '-ni', '-g', '0.7', '-r', '44100', '-F', ruta + '.wav', SF2, ruta + '.mid'], check=True, capture_output=True)
        return leer_wav(ruta + '.wav')
    def ogg(x, ruta, seg=None):
        if seg: x = x[:int(seg * 44100)]
        escribir_wav('/tmp/_t.wav', np.clip(x * g, -1, 1))
        subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', '/tmp/_t.wav', '-c:a', 'libvorbis', '-q:a', '6', ruta], check=True)
    entera = midi(eventos, f'/tmp/{nombre}')
    rms = np.sqrt(np.mean(entera ** 2))
    g = min(10 ** (-15 / 20) / rms, 0.95 / np.abs(entera).max())
    ogg(entera, SALIDA + nombre + '.ogg', largo)
    base = midi([e for k, e in enumerate(eventos) if k not in tocadas], f'/tmp/{nombre}_base')
    ogg(base, SALIDA + nombre + '_base.ogg', largo)
    os.makedirs(SALIDA + 'notas', exist_ok=True)
    claves = []
    for n in limpio:
        if 'ev' in n:
            evs = [eventos[e] for e in n.pop('ev')]
            t0 = evs[0][0]
            clave = tuple((ch, nn, v, round(dur, 3)) for _, ch, nn, v, dur in evs)
        else:
            clave = n.pop('son')
        if clave not in claves:
            claves.append(clave)
        n['s'] = claves.index(clave)
    for k, clave in enumerate(claves):
        x = midi([(0.05, ch, nn, v, dur) for ch, nn, v, dur in clave], f'/tmp/{nombre}_n{k}')
        dur = max(c[3] for c in clave) * B + 0.9
        ogg(x[int(0.05 * B * 44100):], SALIDA + f'notas/{nombre}_n{k}.ogg', dur)
    json.dump({'bpm': bpm, 'duracion': round(total_beats * B, 3), 'secciones': secciones, 'pies': pies_l, 'dedos': limpio},
              open(SALIDA + nombre + '.json', 'w'), ensure_ascii=False)
    print(nombre, len(pies_l), 'pasos', len(limpio), 'notas', len(claves), 'sonidos', round(total_beats * B, 1), 's')

# ---------------------------------------------------------------- melodías sin derechos
C4, D, E, F, G, A, Bn, C5, G3 = 60, 62, 64, 65, 67, 69, 71, 72, 55
oda = [(E,1),(E,1),(F,1),(G,1),(G,1),(F,1),(E,1),(D,1),(C4,1),(C4,1),(D,1),(E,1),(E,1.5),(D,.5),(D,2),
       (E,1),(E,1),(F,1),(G,1),(G,1),(F,1),(E,1),(D,1),(C4,1),(C4,1),(D,1),(E,1),(D,1.5),(C4,.5),(C4,2),
       (D,1),(D,1),(E,1),(C4,1),(D,1),(E,.5),(F,.5),(E,1),(C4,1),(D,1),(E,.5),(F,.5),(E,1),(D,1),(C4,1),(D,1),(G3,2),
       (E,1),(E,1),(F,1),(G,1),(G,1),(F,1),(E,1),(D,1),(C4,1),(C4,1),(D,1),(E,1),(D,1.5),(C4,.5),(C4,2)]
jb = [(E,1),(E,1),(E,2),(E,1),(E,1),(E,2),(E,1),(G,1),(C4,1.5),(D,.5),(E,4),
      (F,1),(F,1),(F,1.5),(F,.5),(F,1),(E,1),(E,1),(E,.5),(E,.5),(E,1),(D,1),(D,1),(E,1),(D,2),(G,2),
      (E,1),(E,1),(E,2),(E,1),(E,1),(E,2),(E,1),(G,1),(C4,1.5),(D,.5),(E,4),
      (F,1),(F,1),(F,1.5),(F,.5),(F,1),(E,1),(E,1),(E,.5),(E,.5),(G,1),(G,1),(F,1),(D,1),(C4,4)]
fe = [(76,.5),(75,.5),(76,.5),(75,.5),(76,.5),(71,.5),(74,.5),(72,.5),(69,1),(60,.5),(64,.5),(69,.5),(71,1),(64,.5),(68,.5),(71,.5),(72,1),(64,.5),(76,.5),(75,.5),
      (76,.5),(75,.5),(76,.5),(71,.5),(74,.5),(72,.5),(69,1),(60,.5),(64,.5),(69,.5),(71,1),(64,.5),(72,.5),(71,.5),(69,3.5),(None,.5)]
rm = [(57,.5),(59,.5),(60,.5),(62,.5),(64,.5),(60,.5),(64,1),(63,.5),(59,.5),(63,1),(62,.5),(58,.5),(62,1),
      (57,.5),(59,.5),(60,.5),(62,.5),(64,.5),(60,.5),(64,.5),(69,.5),(67,.5),(64,.5),(60,.5),(64,.5),(67,2)]
rm2 = rm + [(m + 7 if m else None, d) for m, d in rm]

# programas General MIDI: 0 piano, 4 piano eléctrico, 9 glockenspiel, 11 vibráfono, 33 bajo eléctrico,
# 38 bajo sintetizador, 48 cuerdas, 61 metales, 80/81 sintetizador, 89 pad cálido
hacer('puerta1', 120, 48, False, oda, [('calle', 12, 1), ('final', 24, 1)],
      {'melodia': 0, 'melodia2': 48, 'acordes': 4, 'bajo': 33, 'acorde_ritmo': True})
hacer('puerta2', 126, 48, False, jb, [('calle', 12, 1), ('final', 24, 1)],
      {'melodia': 9, 'melodia2': 61, 'acordes': 0, 'bajo': 33, 'acorde_ritmo': True, 'pandereta': True})
hacer('puerta3', 112, 45, True, fe, [('calle', 0, 1), ('estribillo', 0, 1), ('puente', 0, 1), ('final', 12, 1)],
      {'melodia': 0, 'melodia2': 81, 'acordes': 89, 'bajo': 38, 'acorde_ritmo': False})
hacer('puerta4', 128, 45, True, rm2, [('calle', 12, 1), ('estribillo', 12, 1), ('puente', 12, 1), ('final', 24, 1)],
      {'melodia': 48, 'melodia2': 61, 'acordes': 48, 'bajo': 38, 'acorde_ritmo': True})
