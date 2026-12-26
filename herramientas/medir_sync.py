# Mide en una grabación de la partida (modo pies) cuánto se separa el destello de cada casilla de su nota en el audio.
import subprocess, numpy as np, json, sys
vid, cancion, partitura = sys.argv[1], sys.argv[2], sys.argv[3]
sr = 8000
def dec(args): return np.frombuffer(subprocess.run(['ffmpeg','-v','error']+args+['-f','f32le','-ac','1','-ar',str(sr),'-'],capture_output=True).stdout,np.float32)
grab = dec(['-i', vid]); song = dec(['-i', cancion])
seg = grab[sr*2:sr*5]; best = None
for k0 in range(0, len(song)-len(seg), 4):
    s = song[k0:k0+len(seg)]
    c = np.dot(seg, s)/(np.linalg.norm(seg)*np.linalg.norm(s)+1e-9)
    if best is None or c > best[0]: best = (c, k0)
off = (best[1]-2*sr)/sr
r = subprocess.run(['ffmpeg','-v','error','-i',vid,'-vf','crop=720:140:0:1110,scale=90:18','-f','rawvideo','-pix_fmt','gray','-'],capture_output=True).stdout
fr = np.frombuffer(r,np.uint8).reshape(-1,18,90).astype(float)
d = json.load(open(partitura)); res = []
for lane, (x0, x1) in enumerate([(8,42),(48,82)]):
    b = fr[:,:,x0:x1].mean((1,2)); db = np.diff(b, prepend=b[0])
    for i in range(1, len(db)):
        if db[i] > 8 and db[i-1] <= 8:
            ts = i/60 + off
            cand = [p['t'] for p in d['pies'] if p['l']==lane and abs(p['t']-ts) < 0.3]
            if cand: res.append((ts-min(cand, key=lambda x: abs(x-ts)))*1000)
res = np.array(res)
print('correlación %.3f · destellos %d · destello menos nota: mediana %.0f ms (p25 %.0f, p75 %.0f)' % (best[0], len(res), np.median(res), *np.percentile(res,[25,75])))
