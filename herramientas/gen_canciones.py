# Canciones de las primeras puertas: melodías sin derechos (clásicas y tradicionales), arregladas en pop.
import numpy as np, json, subprocess, wave
from scipy.signal import lfilter, butter
SR=44100
rng=np.random.default_rng(7)
def env(n,a,d,s=0.):
    e=np.ones(n);A=max(1,int(a*SR));D=max(1,int(d*SR));A=min(A,n)
    e[:A]=np.linspace(0,1,A);k=np.arange(n-A);e[A:]=s+(1-s)*np.exp(-k/D);return e
def hz(m):return 440*2**((m-69)/12)
t_=lambda d:np.arange(int(d*SR))/SR
def kick():t=t_(.35);f=50+120*np.exp(-t*30);return np.sin(2*np.pi*np.cumsum(f)/SR)*np.exp(-t*9)
def snare():t=t_(.25);n=rng.standard_normal(len(t));b,a=butter(2,[1500/(SR/2),9000/(SR/2)],'band');return lfilter(b,a,n)*np.exp(-t*18)*.7+np.sin(2*np.pi*190*t)*np.exp(-t*25)*.4
def clap():
    t=t_(.3);n=rng.standard_normal(len(t));b,a=butter(2,[1000/(SR/2),5000/(SR/2)],'band');n=lfilter(b,a,n);e=np.exp(-t*20)
    for d in(.01,.02):e+=np.exp(-np.maximum(t-d,0)*40)*(t>d)*.6
    return n*e*.5
def hat(o=False):t=t_(.12 if not o else .3);n=rng.standard_normal(len(t));b,a=butter(2,7000/(SR/2),'high');return lfilter(b,a,n)*np.exp(-t*(60 if not o else 12))*.25
def knock():t=t_(.18);return np.sin(2*np.pi*520*t)*np.exp(-t*40)*.6+np.sin(2*np.pi*190*t)*np.exp(-t*30)*.8+rng.standard_normal(len(t))*np.exp(-t*80)*.3
def saw(f,t):return 2*((f*t)%1)-1
def bass(m,d):t=t_(d);f=hz(m);s=np.sign(np.sin(2*np.pi*f*t))*.3+np.sin(2*np.pi*f*t)*.7;b,a=butter(2,900/(SR/2));return lfilter(b,a,s)*env(len(t),.005,d*.6,.55)*.55
def pad(ms,d):
    t=t_(d);s=np.zeros(len(t))
    for m in ms:
        for dt in(-.12,0,.12):s+=saw(hz(m)*2**(dt/12),t)
    b,a=butter(2,2400/(SR/2));return lfilter(b,a,s)/(len(ms)*3)*env(len(t),.02,.25,.35)*.5
def lead(m,d,kind):
    t=t_(d+.35);f=hz(m)
    if kind=='campana':s=np.sin(2*np.pi*f*t+1.5*np.sin(2*np.pi*f*3.5*t)*np.exp(-t*4))*np.exp(-t*2.5)*.4
    elif kind=='sierra':
        s=sum(saw(f*2**(dt/12),t) for dt in(-.08,.08))*.5;b,a=butter(2,3500/(SR/2));s=lfilter(b,a,s)*env(len(t),.01,d*.9+.05,.6)*.35
        s[int(d*SR):]*=np.exp(-np.arange(len(s)-int(d*SR))/SR*25)
    else:s=(np.sin(2*np.pi*f*t)+.5*np.sin(2*np.pi*2*f*t)*np.exp(-t*6)+.25*saw(f,t)*np.exp(-t*10))*np.exp(-t*3.5)*.5
    return s
def acordes(tonica,menor):
    if not menor:G=[(0,[0,4,7]),(5,[5,9,12]),(7,[7,11,14]),(9,[9,12,16]),(2,[2,5,9])]
    else:G=[(0,[0,3,7]),(5,[5,8,12]),(7,[7,11,14]),(8,[8,12,15]),(3,[3,7,10])]
    return [(tonica+r,[tonica+x for x in c]) for r,c in G]
def armonia(notas,tonica,menor):
    C=acordes(tonica,menor);best=None
    for raiz,ch in C:
        pcs={x%12 for x in ch};sc=sum(d for m,d in notas if m is not None and m%12 in pcs)+(.3 if raiz==tonica else 0)
        if best is None or sc>best[0]:best=(sc,raiz,ch)
    return best[1],best[2]
def hacer(nombre,bpm,tonica,menor,mel,pasadas,timbres,transp):
    B=60/bpm;BAR=4*B
    melb=sum(d for _,d in mel);nbm=int(np.ceil(melb/4))
    plan=[('cuenta',1,None),('intro',2,None)]
    for i,(sec,tp,tim) in enumerate(pasadas):plan.append((sec,nbm,(tp,tim)))
    NB=sum(n for _,n,_ in plan);N=int((NB*BAR+3)*SR);mix=np.zeros((N,2))
    def add(sig,t,pan=0.,g=1.):
        i=int(t*SR);j=min(N,i+len(sig))
        if i>=N:return
        s=sig[:j-i]*g;mix[i:j,0]+=s*(1-pan*.6);mix[i:j,1]+=s*(1+pan*.6)
    # melodía en el tiempo (por compases)
    eventos=[];t=0
    for m,d in mel:eventos.append((t,m,d));t+=d
    secciones=[];pies=[];dedos=[];t0=0.
    for sec,nb,info in plan:
        secciones.append({'nombre':sec,'t':round(t0,3)})
        for b in range(nb):
            tb=t0+b*BAR
            if sec=='cuenta':
                for k in range(4):add(knock(),tb+k*B,0,.9)
                continue
            notasbar=[(m,d) for (tt,m,d) in eventos if b*4<=tt<(b+1)*4] if info else []
            raiz,ch=armonia(notasbar or [(tonica,1)],tonica,menor)
            full=sec in('estribillo','final');light=sec in('intro','puente')
            for k in range(4):
                add(kick(),tb+k*B,0,.7 if light else 1.)
                if k in(1,3) and sec!='intro':
                    add(snare(),tb+k*B,0,.8)
                    if full:add(clap(),tb+k*B,0,.7)
            for k in range(8):add(hat(k%2==1 and full),tb+k*B/2,.3 if k%2 else -.3,.8 if k%2 else .5)
            for k in range(8):
                if sec!='intro' or k%2==0:add(bass(raiz-12-(12 if raiz-12>50 else 0)+(7 if k in(3,7) and full else 0),B/2*.9),tb+k*B/2,0,.9)
            add(pad([c+12 if c<60 else c for c in ch],BAR),tb,0,.9 if full else .6)
            # pies: en la intro un paso cada 2 pulsos; luego, en cada pulso y en cada medio pulso (o=1)
            ult=(b==nb-1) and sec in('calle','estribillo','final')
            for k in range(8):
                if sec=='intro' and k%4:continue
                if sec=='puente' and k%2:continue
                if ult and k>=2:continue
                pies.append((round(tb+k*B/2,4),k%2,sec))
            if ult:
                pies.append((round(tb+B,4),'mantener',sec))
            if sec=='intro':
                for k in(0,2):dedos.append({'t':round(tb+k*B,4),'l':[1,2][k//2]})
        if info:
            tp,tim=info
            for (tt,m,d) in eventos:
                if m is None:continue
                T=t0+tt*B
                add(lead(m+tp,d*B,tim),T,.15,.9)
                dedos.append({'t':round(T,4),'m':m+tp})
        t0+=nb*BAR
    # carriles de dedos según la altura de la nota
    alturas=sorted({n['m'] for n in dedos if 'm' in n})
    dedos.sort(key=lambda n:n['t'])
    pm=None;pl=1
    for n in dedos:
        if 'm' in n:
            m=n.pop('m');r=alturas.index(m);l=min(3,r*4//len(alturas))
            # sigue la forma de la melodía: si cambia la nota, cambia de tira
            if pm is not None and m!=pm and l==pl:l=max(0,min(3,pl+(1 if m>pm else -1)))
            if pm is not None and m==pm:l=pl
            n['l']=l;pm=m;pl=l
    limpio=[];ult=[-9]*4
    for n in dedos:
        if n['t']-ult[n['l']]<B*0.45:continue
        if any(abs(n['t']-o['t'])<.01 for o in limpio):continue
        limpio.append(n);ult[n['l']]=n['t']
    pies_l=[];i=0
    for t,o,sec in pies:
        if o=='mantener':
            # final de cada vuelta: los dos pies a la vez y mantener 2 pulsos
            pies_l.append({'t':t,'l':0,'par':1,'h':round(2*B,3)});pies_l.append({'t':t,'l':1,'par':1,'h':round(2*B,3)});continue
        n={'t':t,'l':i%2,'o':o}
        # los dos a la vez al empezar cada 4 compases del estribillo y del final
        if o==0 and sec in('estribillo','final') and abs(((t-secciones[-1]['t'])/BAR)%4)<1e-6 and False:pass
        pies_l.append(n);i+=1
    # pares: el primer pulso de cada 4 compases en estribillo y final
    ini={x['nombre']:x['t'] for x in secciones}
    extra=[]
    for n in pies_l:
        if n.get('par') or n.get('o')!=0:continue
        for sname in('estribillo','final'):
            if sname in ini and n['t']>=ini[sname]-1e-6:
                fin=[x['t'] for x in secciones if x['t']>ini[sname]+1e-6];lim=min(fin) if fin else 1e9
                if n['t']<lim and abs(((n['t']-ini[sname])/BAR)%4)<1e-3:
                    n['par']=1;extra.append({'t':n['t'],'l':1-n['l'],'par':1,'o':0})
    pies_l+=extra;pies_l.sort(key=lambda n:(n['t'],n['l']))
    mix/=np.max(np.abs(mix))*1.05
    for c in range(2):
        w=mix[:,c].copy();r=sum(lfilter([1],[1]+[0]*(int(SR*dl)-1)+[-.72],w) for dl in(.0297,.0371,.0411,.0437))*.06;mix[:,c]=w*.9+r
    mix/=np.max(np.abs(mix))*1.02
    with wave.open('/tmp/c.wav','wb') as f:f.setnchannels(2);f.setsampwidth(2);f.setframerate(SR);f.writeframes((mix*32767).astype('<i2').tobytes())
    subprocess.run(['ffmpeg','-v','error','-y','-i','/tmp/c.wav','-c:a','libvorbis','-q:a','5',f'/home/claude/toc-toc/musica/{nombre}.ogg'],check=True)
    json.dump({'bpm':bpm,'duracion':round(NB*BAR,3),'secciones':secciones,'pies':pies_l,'dedos':limpio},open(f'/home/claude/toc-toc/musica/{nombre}.json','w'),ensure_ascii=False)
    print(nombre,len(pies_l),len(limpio),round(NB*BAR,1),'s')
C4=60;D=62;E=64;F=65;G=67;A=69;Bn=71;C5=72;G3=55
# 1 · Himno de la Alegría (Beethoven) · Do mayor
oda=[(E,1),(E,1),(F,1),(G,1),(G,1),(F,1),(E,1),(D,1),(C4,1),(C4,1),(D,1),(E,1),(E,1.5),(D,.5),(D,2),
     (E,1),(E,1),(F,1),(G,1),(G,1),(F,1),(E,1),(D,1),(C4,1),(C4,1),(D,1),(E,1),(D,1.5),(C4,.5),(C4,2),
     (D,1),(D,1),(E,1),(C4,1),(D,1),(E,.5),(F,.5),(E,1),(C4,1),(D,1),(E,.5),(F,.5),(E,1),(D,1),(C4,1),(D,1),(G3,2),
     (E,1),(E,1),(F,1),(G,1),(G,1),(F,1),(E,1),(D,1),(C4,1),(C4,1),(D,1),(E,1),(D,1.5),(C4,.5),(C4,2)]
hacer('puerta1',120,48,False,oda,[('calle',12,'pluck'),('final',24,'campana')],None,0)
# 2 · Jingle Bells (tradicional) · Do mayor
jb=[(E,1),(E,1),(E,2),(E,1),(E,1),(E,2),(E,1),(G,1),(C4,1.5),(D,.5),(E,4),
    (F,1),(F,1),(F,1.5),(F,.5),(F,1),(E,1),(E,1),(E,.5),(E,.5),(E,1),(D,1),(D,1),(E,1),(D,2),(G,2),
    (E,1),(E,1),(E,2),(E,1),(E,1),(E,2),(E,1),(G,1),(C4,1.5),(D,.5),(E,4),
    (F,1),(F,1),(F,1.5),(F,.5),(F,1),(E,1),(E,1),(E,.5),(E,.5),(G,1),(G,1),(F,1),(D,1),(C4,4)]
hacer('puerta2',126,48,False,jb,[('calle',12,'campana'),('final',24,'sierra')],None,0)
# 3 · Für Elise (Beethoven) · La menor
fe=[(76,.5),(75,.5),(76,.5),(75,.5),(76,.5),(71,.5),(74,.5),(72,.5),(69,1),(60,.5),(64,.5),(69,.5),(71,1),(64,.5),(68,.5),(71,.5),(72,1),(64,.5),(76,.5),(75,.5),
    (76,.5),(75,.5),(76,.5),(71,.5),(74,.5),(72,.5),(69,1),(60,.5),(64,.5),(69,.5),(71,1),(64,.5),(72,.5),(71,.5),(69,3.5),(None,.5)]
hacer('puerta3',112,45,True,fe,[('calle',0,'pluck'),('estribillo',0,'campana'),('puente',0,'pluck'),('final',12,'campana')],None,0)
# 4 · En la gruta del rey de la montaña (Grieg) · La menor · JEFE
rm=[(57,.5),(59,.5),(60,.5),(62,.5),(64,.5),(60,.5),(64,1),(63,.5),(59,.5),(63,1),(62,.5),(58,.5),(62,1),
    (57,.5),(59,.5),(60,.5),(62,.5),(64,.5),(60,.5),(64,.5),(69,.5),(67,.5),(64,.5),(60,.5),(64,.5),(67,2)]
rm2=rm+[(m+7 if m else None,d) for m,d in rm]
hacer('puerta4',128,45,True,rm2,[('calle',12,'pluck'),('estribillo',12,'sierra'),('puente',12,'pluck'),('final',24,'sierra')],None,0)
