import numpy as np,os,soundfile as sf
from scipy.signal import butter,sosfilt
SR=44100; O='../game/audio/sfx'; os.makedirs(O,exist_ok=True); rng=np.random.default_rng(7)
def F(x,t,f,o=2): return sosfilt(butter(o,f,t,fs=SR,output='sos'),x)
def N(d): return rng.normal(size=int(d*SR))
def T(d): return np.arange(int(d*SR))/SR
def E(d,a,k): t=T(d); return np.minimum(1,t/a)*np.exp(-t*k)
def W(n,x,g=.8,norm=True):
    if norm: x=x/max(np.abs(x).max(),1e-6)*g
    x=np.asarray(x,np.float32)
    with sf.SoundFile(f'{O}/{n}.ogg','w',SR,1 if x.ndim==1 else x.shape[1],format='OGG',subtype='VORBIS') as fh:
        for i in range(0,len(x),8192): fh.write(x[i:i+8192])
def loop(x,f=1.0):
    k=int(f*SR); w=np.linspace(0,1,k)
    if x.ndim>1: w=w[:,None]
    y=x[:-k].copy(); y[:k]=y[:k]*np.sqrt(w)+x[-k:]*np.sqrt(1-w); return y
def rev(x,d=2.0,g=.35,lp=4000):
    ir=F(N(d),'low',lp)*np.exp(-T(d)*4/d); ir/=np.sqrt((ir**2).sum()); n=len(x)+len(ir); return np.fft.irfft(np.fft.rfft(x,n)*np.fft.rfft(ir,n),n)*g+np.pad(x,(0,n-len(x)))
def st(a,b): n=min(len(a),len(b)); return np.stack([a[:n],b[:n]],1)
# ambience
def rain(d,lp,hp): 
    x=F(F(N(d),'low',lp),'high',hp)*.5; dr=np.zeros(len(x)); 
    for p in rng.integers(0,len(x)-900,int(d*260)): k=rng.integers(150,800); dr[p:p+k]+=rng.normal(size=k)*np.exp(-np.arange(k)/k*7)*rng.random()**2*2.2
    return x+F(dr,'band',[900,7000])*.6
W('rain',loop(st(rain(13,9000,350),rain(13,9000,350))),.6); W('rain_in',loop(st(F(rain(11,1400,90),'low',900),F(rain(11,1400,90),'low',900))),.6)
t=T(17); wn=lambda: F(N(17),'band',[180,520])*(.35+.65*(np.sin(2*np.pi*t/8+rng.random()*6)*.5+.5)**2)+F(N(17),'band',[650,800])*.35*(np.sin(2*np.pi*t/5.3+rng.random()*6)*.5+.5)**3
W('wind',loop(st(wn(),wn())),.6); 
sea=lambda: F(N(17),'low',700)*(.25+.75*(np.sin(2*np.pi*t/6.4+rng.random())*.5+.5)**2); W('sea',loop(st(sea(),sea())),.6)
for i in range(3):
    d=6; t=T(d); r=F(N(d),'low',170,3)*np.exp(-t*.75)*(1+.8*np.sin(t*rng.uniform(5,9)+np.sin(t*3.1)*2)); c=F(N(d),'band',[200,2600])*np.exp(-t*7)*.6; x=np.minimum(1,t/.02)*(r/np.abs(r).max()+c*.5+F(N(d),'low',70)*np.exp(-t*.6)*2.0); W(f'thunder{i}',np.tanh(rev(x,3,.4,900)*1.4),.95)
for i in range(4):
    d=.32; h=lambda f1,f2,k,dl,g: np.pad(F(N(d-dl),'band',[f1,f2])*E(d-dl,.002,k),(int(d*SR)-int((d-dl)*SR),0))*g
    p=rng.uniform(.9,1.1); W(f'step_c{i}',h(90*p,420*p,38,0,1)+h(1400*p,4800*p,60,.012,.35)+h(300,1500,45,.055,.35),.6)
    t=T(.6); m=sum(np.sin(2*np.pi*f*p*t)*np.exp(-t*k)*g for f,k,g in((212,14,.6),(487,18,.4),(913,24,.25),(1530,30,.14))); W(f'step_m{i}',m+np.pad(h(120,900,40,0,1),(0,len(t)-int(d*SR)))*.6,.6)
    t=T(.5); w=F(N(.5),'band',[350*p,2300*p])*np.minimum(1,t/.02)*np.exp(-t*11); 
    for q in range(5): a=rng.uniform(.05,.3); f=rng.uniform(500,1500); s=t-a; w+=np.where(s>0,np.sin(2*np.pi*(f+f*4*np.maximum(s,0))*s)*np.exp(-np.maximum(s,0)*45),0)*.12
    W(f'step_w{i}',w,.7)
ping=lambda fs,k,d: sum(np.sin(2*np.pi*f*T(d))*np.exp(-T(d)*k*(1+j*.35))/(1+j*.6) for j,f in enumerate(fs))
x=np.zeros(int(1.3*SR)); 
for a,g in((0,1),(.17,.6),(.29,.4),(.37,.27),(.43,.18),(.47,.12)): y=ping([3150,5230,7410,9120],16,.35)*g; k=int(a*SR); x[k:k+len(y)]+=y
W('coin',x,.7); W('coin_get',ping([2637,3951,5274],9,.5),.5)
t=T(.35); W('dart',F(N(.35),'band',[700,5000])*E(.35,.001,42)+np.sin(2*np.pi*(150-200*t)*t)*E(.35,.001,28)*.8,.7); W('dart_hit',F(N(.15),'band',[300,2200])*E(.15,.001,50),.6)
t=T(1.0); W('rifle',np.tanh(rev(F(N(1.),'low',5500)*E(1.,.0005,26)*2+np.sin(2*np.pi*70*t)*E(1.,.001,20)*1.5,1.4,.3)*1.5),.9)
W('glass',sum(np.roll(np.pad(ping([rng.uniform(2500,9000) for _ in range(3)],rng.uniform(20,50),.3),(0,int(.5*SR))),int(rng.uniform(0,.3)*SR)) for _ in range(14))+np.pad(F(N(.2),'high',2500)*E(.2,.001,25)*3,(0,int(.6*SR))),.7)
t=T(1.6); W('door',F(N(1.6),'band',[250,1400])*np.minimum(1,t/.1)*np.exp(-np.maximum(0,t-.7)*9)*.5+np.sin(2*np.pi*(85+55*t)*t)*.45*np.exp(-np.maximum(0,t-.75)*12)+np.pad(ping([190,410,820],22,.5),(int(.8*SR),int(.3*SR)))[:len(t)]*.8,.6)
W('lever',np.pad(ping([160,345,790,1500],18,.7),(0,0))+F(N(.7),'low',1800)*E(.7,.001,35)*2,.8)
t=T(1.8); W('powerdown',np.sin(2*np.pi*np.cumsum(190*np.exp(-t*1.7)+18)/SR)*np.exp(-t*1.1)+.4*np.sin(4*np.pi*np.cumsum(190*np.exp(-t*1.7)+18)/SR)*np.exp(-t*1.6)+F(N(1.8),'band',[1500,6000])*E(1.8,.001,16)*1.4,.8); W('powerup',np.sin(2*np.pi*np.cumsum(20+170*(1-np.exp(-t*2.6)))/SR)*np.minimum(1,t/.2)*np.exp(-np.maximum(0,t-1)*4),.6)
t=T(4); W('hum',loop(sum(np.sin(2*np.pi*50*k*t+k)*g for k,g in((1,.5),(2,1),(3,.3),(4,.5),(6,.25),(9,.1)))+F(N(4),'band',[300,1600])*.1,.5),.5)
t=T(4); W('generator',loop(np.tanh(sum(np.sin(2*np.pi*27.5*k*t+k*k)*g for k,g in((1,1),(2,.9),(3,.6),(4,.5),(5,.4),(7,.3)))*(1+.4*np.sin(2*np.pi*13.75*t)))+F(N(4),'band',[200,2400])*.35*(1+.7*np.sin(2*np.pi*27.5*t)),.5),.8)
x=np.pad(ping([240,520,1100],20,.5),(0,int(1.0*SR))); 
for a in(.35,.62,.70,.76): k=int(a*SR); y=F(N(.2),'band',[180,1900])*E(.2,.001,30)*(2 if a==.62 else 1); x[k:k+len(y)]+=y
W('vend',x,.8); t=T(.7); W('unfold',sum(np.pad(ping([rng.uniform(300,900),rng.uniform(1000,2600)],34,.3),(int(a*SR),int((.4-a)*SR)))[:len(t)-9] for a in(0,.08,.15,.21,.30,.38)),.6)
W('tape_on',np.pad(F(N(.06),'band',[600,4000])*E(.06,.001,70),(0,int(.1*SR)))+np.pad(ping([310,900],50,.1),(int(.05*SR),int(.01*SR)))[:int(.16*SR)],.6); t=T(1.3); W('rewind',F(N(1.3),'band',[900,3200])*(.5+.5*np.sign(np.sin(2*np.pi*(18+30*t)*t)))*np.minimum(1,t/.1)*.5+np.sin(2*np.pi*(600+1700*t)*t)*.25*np.minimum(1,(1.3-t)/.1),.6)
t=T(1.0); f=np.where(t<.35,1500+1400*t/.35,np.where(t<.45,0,2900-1500*np.clip((t-.45)/.4,0,1))); W('whistle',(np.sin(2*np.pi*np.cumsum(f)/SR)*(f>0)+F(N(1.),'band',[1500,3500])*.12*(f>0))*np.clip((.88-t)/.05,0,1)*np.minimum(1,t/.03),.6)
t=T(.45); W('lure',np.sin(2*np.pi*np.cumsum(1700+500*np.sin(t*7))/SR)*np.minimum(1,t/.04)*np.clip((.42-t)/.08,0,1),.35)
def bark(p): t=T(.24); c=np.sin(2*np.pi*np.cumsum((520*np.exp(-t*7)+190)*p)/SR); return np.tanh((c+.6*np.sign(c)+F(N(.24),'band',[500,2500])*.5)*2)*E(.24,.004,13)
W('bark',np.concatenate([bark(1),np.zeros(3500),bark(1.1)]),.7); t=T(.6); W('dog_happy',np.sin(2*np.pi*np.cumsum(700+500*np.floor(t*9)/5+80*np.sin(2*np.pi*30*t))/SR)*np.clip((.6-t)/.1,0,1)*(np.sin(2*np.pi*9*t)>-.6),.4)
t=T(.09); W('servo',np.sin(2*np.pi*(800+4000*t)*t)*np.hanning(len(t))*.3+F(N(.09),'band',[1500,5000])*E(.09,.001,60)*.6,.25)
t=T(3.4); br=np.where(t<1.5,np.sin(np.pi*np.clip(t/1.5,0,1)),.55*np.sin(np.pi*np.clip((t-1.9)/1.2,0,1))); W('snore',(F(N(3.4),'band',[120,800])*(t<1.5)*(.5+.5*np.sign(np.sin(2*np.pi*31*t)))+F(N(3.4),'band',[700,2400])*(t>1.7)*.35)*br,.6)
# Listener
def voice(f,d,vow=((420,1),(900,.45),(2500,.12)),vib=5.2,vd=.007,ph=0):
    t=T(d); p=np.cumsum(f*(1+vd*np.sin(2*np.pi*vib*t+ph)))/SR+ph; x=np.zeros(len(t))
    for k in range(1,28):
        if f*k>9000: break
        g=sum(a*np.exp(-((f*k-c)/(120+c*.09))**2) for c,a in vow)+.012; x+=np.sin(2*np.pi*k*p+k*ph)*g/k**.35
    return x
def note(f,d,a=.12,r=.25,**k): x=voice(f,d,**k); t=T(d); return x*np.minimum(1,t/a)*np.minimum(1,(d-t)/r)
mel=[(98,.9),(116.5,.45),(130.8,.9),(116.5,.45),(98,1.3),(87.3,.45),(98,1.6)]
W('listener_hum',rev(F(np.concatenate([note(f,d,vow=((300,1),(620,.25)),vd=.012) for f,d in mel]),'low',900),1.6,.4,1200),.8)
t=T(2.6); W('listener_roar',np.tanh(rev(sum(np.sign(np.sin(2*np.pi*np.cumsum(f*(1+.05*np.exp(-t*3)-.12*np.clip(t-1.6,0,1)))/SR))*.4 for f in(58,58.9,87,117))*np.minimum(1,t/.06)*np.clip((2.5-t)/.5,0,1)+F(N(2.6),'low',400)*np.exp(-t*2),2,.4,2500)*1.3),.95)
t=T(3); W('listener_scan',sum(np.sin(2*np.pi*f*t+3*np.sin(2*np.pi*.33*t))*.3 for f in(41,61.5,82.4))*np.sin(np.pi*t/3)+np.sin(2*np.pi*np.cumsum(220+500*(t/3)**2)/SR)*.12*np.sin(np.pi*t/3),.8)
t=T(.8); W('listener_step',rev(np.sin(2*np.pi*np.cumsum(65*np.exp(-t*6)+28)/SR)*np.exp(-t*8)+F(N(.8),'band',[300,1600])*np.exp(-t*9)*np.minimum(1,t/.03)*.5+np.pad(ping([140,333,610],25,.4),(0,int(.4*SR)))*.2,.8,.2),.8)
W('crash',np.tanh(rev(F(N(1.5),'low',2400)*E(1.5,.001,9)*2+np.pad(ping([72,131,207,388,560,910],5,1.5),(0,0))*.9,2.5,.45)*1.5),.95)
# UI / stings (original)
x=np.zeros(int(2.4*SR)); t=T(2.4)
for f,g in((92.5,1),(98,.9),(554.4,.5),(587.3,.55),(830.6,.45),(1174.7,.35)): x+=np.sign(np.sin(2*np.pi*f*t))*g*np.exp(-t*(2.2 if f<200 else 4.5))
W('sting_alert',np.tanh(rev(F(x,'low',4200)*.35+F(N(2.4),'high',1500)*E(2.4,.001,12)*.5,1.8,.35)),.9)
W('sting_huh',rev(ping([466.2,493.9,987.8],5,.9)+np.sin(2*np.pi*116.5*T(.9))*np.exp(-T(.9)*4)*.8,1.2,.3),.6); W('ui',ping([880,1320],35,.15),.35); W('ui_ok',np.concatenate([ping([660,990],25,.09),ping([990,1485],12,.4)]),.4)
t=T(1.); hb=lambda a: np.where(t>a,np.sin(2*np.pi*48*(t-a))*np.exp(-np.maximum(0,t-a)*16),0); W('heart',hb(0)+hb(.24)*.7,.8); W('hurt',np.tanh(F(N(.3),'low',900)*E(.3,.001,18)*4),.7); W('takedown',np.concatenate([F(N(.35),'band',[200,1400])*np.hanning(int(.35*SR))*.7,F(N(.3),'low',300)*E(.3,.002,14)*3]),.6); W('grab',F(N(.3),'band',[300,2500])*np.hanning(int(.3*SR)),.4)
# music: 96 bpm-ish pieces
def pad(fs,d,lp=900): 
    t=T(d); mk=lambda s: sum(((np.cumsum(np.full(len(t),f*(1+s*q)))/SR+q*.37)%1*2-1) for f in fs for q in(-1,0,1)); return st(F(mk(.0021),'low',lp),F(mk(.0033),'low',lp))
def env(x,a,r): n=len(x); t=np.arange(n)/SR; e=np.minimum(1,t/a)*np.minimum(1,(n/SR-t)/r); return x*e[:,None]
def seq(parts,over): 
    n=int(sum(d for _,d in parts)*SR+over*SR); y=np.zeros((n,2)); p=0
    for x,d in parts: y[p:p+len(x)]+=x[:n-p]; p+=int(d*SR)
    k=int(over*SR); y[:k]+=y[-k:]; return y[:-k]
D=8.; ch=[[55,82.4,130.8,196],[51.9,82.4,123.5,207.7],[43.7,87.3,130.8,164.8],[49,73.4,116.5,174.6]]; y=seq([(env(pad(c,D+3,520),3,3),D) for c in ch],3)*.1
t=np.arange(len(y))/SR; pl=np.zeros(len(y))
for k,f in((3,659.3),(7,622.3),(12,523.3),(17,493.9),(22,587.3),(27,466.2)): p=int(k*1.*SR+.5*SR); q=ping([f,f*2.01,f*3.02],1.6,3.5); q=q[:len(y)-p]; pl[p:p+len(q)]+=q*.12
y+=np.stack([pl,np.roll(pl,int(.31*SR))*.7],1); W('mus_calm',y,.6)
def drum(d,b,pat):
    x=np.zeros(int(d*SR)); 
    for i in range(int(d/b)):
        c=pat[i%len(pat)]; p=int(i*b*SR)
        def put(s,g):
            m=min(len(s),len(x)-p); x[p:p+m]+=s[:m]*g
        if 'k' in c: tt=T(.3); put(np.sin(2*np.pi*np.cumsum(110*np.exp(-tt*22)+42)/SR)*np.exp(-tt*11),1.1)
        if 's' in c: put(F(N(.2),'band',[700,5500])*E(.2,.001,20),.5)
        if 'h' in c: put(F(N(.05),'high',7000)*E(.05,.001,80),.25)
        if 't' in c: tt=T(.3); put(np.sin(2*np.pi*np.cumsum(170*np.exp(-tt*9)+80)/SR)*np.exp(-tt*10),.6)
    return x
b=60/104/2; d=b*32; x=drum(d,b,['k','h','','h','t','','h','','k','','h','k','','t','h','']); bs=np.zeros(len(x)); 
for i in range(32): f=[55,55,58.3,55][i//8]; tt=T(b); p=int(i*b*SR); s=np.tanh(np.sin(2*np.pi*f*tt)*2)*np.exp(-tt*8)*(.5 if i%2==0 else .22); bs[p:p+len(s)]+=s[:len(bs)-p]
P=seq([(env(pad([110,116.5,164.8],d/2+1,700),1,1),d/2),(env(pad([103.8,116.5,155.6],d/2+1,700),1,1),d/2)],1)*.05; n=min(len(x),len(P)); W('mus_search',(x*.55+bs)[:n,None]+P[:n],.7)
b=60/148/2; d=b*64; x=drum(d,b,['kh','h','sh','h','kh','kh','sh','h','kh','h','sh','kh','h','kh','sh','sht']); bs=np.zeros(len(x))
for i in range(64): f=[55,55,65.4,49][i//16]*(2 if i%4==3 else 1); tt=T(b); p=int(i*b*SR); s=F(np.tanh((np.sign(np.sin(2*np.pi*f*tt))+np.sin(2*np.pi*f*tt))*1.5),'low',900)*np.exp(-tt*7)*.55; bs[p:p+len(s)]+=s[:len(bs)-p]
ld=np.zeros(len(x))
for i,f in enumerate([440,0,466,440,0,392,440,0]*8): 
    if f: tt=T(b*1.6); p=int(i*b*SR); s=F(np.sign(np.sin(2*np.pi*f*tt)),'low',2600)*np.exp(-tt*9)*.16; m=min(len(s),len(ld)-p); ld[p:p+m]+=s[:m]
P=seq([(env(pad(c,d/4+.5,1400),.1,.5),d/4) for c in([110,220,329.6],[110,233,349],[130.8,261.6,392],[98,196,293.7])],.5)*.05; n=min(len(x),len(P)); W('mus_alert',(x*.75+bs+ld)[:n,None]+P[:n],.85)
# choir: wordless original song, solo to 12 voices
prog=[[220,277.2,329.6,440],[185,277.2,370,440],[146.8,293.7,370,554.4],[164.8,246.9,329.6,493.9]]; top=[659.3,554.4,587.3,739.9,659.3,554.4,493.9,554.4]
def ch_song(n,bright):
    D=4.; y=np.zeros((int((D*4+3)*SR),2))
    for i,c in enumerate(prog):
        for j,f in enumerate(c[:n]):
            for s in range(2 if n>1 else 1): x=note(f*(1+(s-.5)*.004),D+1,.5,1.1,vow=((620,1),(1080,.6),(2700,.16*bright)),vib=5+j*.13+s*.4,ph=j*1.3+s); p=int((i*D+rng.random()*.05)*SR); g=.5+.4*np.sin(j*2.1+s*1.7); y[p:p+len(x),0]+=x*g; y[p:p+len(x),1]+=x*(1-g)
    for i,f in enumerate(top if n>1 else []): x=note(f,2.5,.25,.7,vow=((750,1),(1200,.6),(2900,.25)),vd=.009,ph=i); p=int(i*2*SR); y[p:p+len(x)]+=x[:,None]*.8
    l=rev(y[:,0],2.8,.5,3500); r=rev(y[:,1],2.8,.5,3500); y=st(l,r); n0=int(16*SR); k=len(y)-n0; z=y[:n0].copy(); z[:k]+=y[n0:]; return z
W('choir_low',ch_song(2,.4),.6); W('choir_full',ch_song(4,1),.85)
print(len(os.listdir(O)),'files')
# a body hitting the sea: slap, cavity thump, falling spray, bubbles
d=2.6; t=T(d); x=F(N(d),'band',[250,5200])*E(d,.004,9)*1.6+np.sin(2*np.pi*np.cumsum(95*np.exp(-t*3)+38)/SR)*E(d,.01,6)*1.1+F(N(d),'band',[700,6500])*np.minimum(1,np.maximum(t-.12,0)/.15)*np.exp(-np.maximum(t-.2,0)*3.2)*.45
for q in range(26): a=rng.uniform(.35,1.9); f=rng.uniform(260,900); s=t-a; x+=np.where(s>0,np.sin(2*np.pi*(f+f*3*np.maximum(s,0))*s)*np.exp(-np.maximum(s,0)*30),0)*rng.uniform(.04,.13)
W('splash',x,.85)
