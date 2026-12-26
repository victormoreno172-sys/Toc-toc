import json,subprocess,mido,numpy as np
sr=44100;N=2048;H=256
exec(open('herramientas/gen_canciones_libres.py').read().split('SR = 44100')[0].split('import numpy as np')[0]) if 0 else None
def L(f):return np.frombuffer(subprocess.run(['ffmpeg','-v','error','-i',f,'-ac','2','-ar',str(sr),'-f','f32le','-'],capture_output=True).stdout,np.float32).reshape(-1,2)
ar=['pop_city','penguin','captain_glouglou','road4_fight']
V=[['marimba','synthlead2','synthlead','mellowpiano','acoustic','onettbass'],['trumpet','mellowpiano','overdriveguitar','sawtooth','onettbass'],['synthlead2','overdriveguitar','sawtooth','strings2','strings3','onettbass'],['synthlead','overdriveguitar','mellowpiano','strings3','strings1','onettbass']]
W=np.hanning(N+1)[:-1]
for p in range(1,5):
    x=L(f'musica/puerta{p}.ogg');j=json.load(open(f'musica/puerta{p}.json'));B=60/j['bpm']
    m=mido.MidiFile(f'herramientas/canciones_cc0/{ar[p-1]}.mid');P={}
    for t in m.tracks:
        a=0
        for z in t:
            a+=z.time
            if z.type=='note_on' and z.velocity:
                k=(t.name,round(a/m.ticks_per_beat*8));P[k]=max(P.get(k,0),z.note)
    nf=len(x)//H+1;M=np.zeros((nf+8,N//2+1),np.float32);hz=sr/N
    ts=[n['t'] for n in j['dedos']]
    for i,t in enumerate(ts):
        q=round((t/B-4)*8);c=q//32
        v=next((v for v in V[p-1] if (v,q) in P),None)
        if not v:continue
        f0=440*2**((P[(v,q)]-69)/12);d=min((ts[i+1] if i+1<len(ts) else t+1)-t,.45)
        a=int(t*sr/H);b=min(nf,int((t+d)*sr/H))
        for h in range(1,13):
            f=f0*h
            if f>9000:break
            c0=f/hz;w=1.6+.01*c0;k=np.arange(max(1,int(c0-w)),int(c0+w)+2)
            M[a:b,k]=1
    M[1:]=np.maximum(M[1:],0);pad=np.pad(x,((N//2,N),(0,0)))
    y=np.zeros_like(pad)
    for s in range(2):
        fr=np.lib.stride_tricks.sliding_window_view(pad[:,s],N)[::H][:nf]
        Z=np.fft.irfft(np.fft.rfft(fr*W)*M[:len(fr)],axis=1)*W/1.5/(sr and 1)
        for o in range(N//H):
            q=Z[o::N//H];q=q[:(len(pad)-o*H)//N];y[o*H:o*H+q.size,s]+=q.reshape(-1)
    y=y[N//2:N//2+len(x)]/(N/H/4)
    out=x*.55+y*1.6;out*=min(1,.95/np.abs(out).max())
    subprocess.run(['ffmpeg','-v','error','-y','-f','f32le','-ar',str(sr),'-ac','2','-i','-','-q:a','5',f'/tmp/s/op/r{p}.ogg'],input=out.astype(np.float32).tobytes())
    r=[]
    for t in ts:
        i=int(t*sr);s=slice(i,i+8820);r.append(20*np.log10((np.std(x[s]*.55+y[s]*1.6)+1e-6)/(np.std(x[s]*.55)+1e-6)))
    print(p,'realce mediano dB %.1f'%np.median(r),'pico',round(float(np.abs(x*.55+y*1.6).max()),2))
