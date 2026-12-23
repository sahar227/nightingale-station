"""The score. One tune, the Listener's lullaby (G minor: G Bb C Bb G F G), in every piece.
python music.py [name...]   names: title yard inside court search alert finale fix"""
import sys
src=open('sfx.py').read(); exec(src.split('# ambience')[0]+"\n"+src[src.index('# Listener'):src.index("mel=[(98")]); _W=W
rng=np.random.default_rng(5); PICK=set(sys.argv[1:])
m=lambda n:440*2**((n-69)/12)
def ping(fs,k,d): return sum(np.sin(2*np.pi*f*T(d))*np.exp(-T(d)*k*(1+j*.35))/(1+j*.6) for j,f in enumerate(fs))
class Mix:
    "a stereo loop; whatever rings past the end wraps round to the start"
    def __init__(s,d): s.d=d; s.n=int(d*SR); s.y=np.zeros((s.n,2)); s.w=np.zeros((s.n,2))
    def add(s,x,t,g=1,p=0,wet=.0):
        i=(int(t*SR)+np.arange(len(x)))%s.n; l=g*np.sqrt((1-p)/2)*1.41; r=g*np.sqrt((1+p)/2)*1.41
        np.add.at(s.y[:,0],i,x*l); np.add.at(s.y[:,1],i,x*r)
        if wet: np.add.at(s.w[:,0],i,x*l*wet); np.add.at(s.w[:,1],i,x*r*wet)
    def out(s,name,g,room=3.2,lp=5200,sat=1.0):
        z=s.y.copy()
        for c in(0,1):   # circular reverb, so the loop has no seam
            k=int(min(room*1.2,s.d)*SR); ir=np.zeros(s.n); t=np.arange(k)/SR; ir[:k]=F(rng.normal(size=k),'low',lp)*np.exp(-t*5/room)*np.minimum(1,t/.012); ir/=np.sqrt((ir**2).sum())
            z[:,c]+=np.fft.irfft(np.fft.rfft(s.w[:,c])*np.fft.rfft(ir),s.n)
        z-=z.mean(0); z=np.tanh(z/np.abs(z).max()*1.25*sat); _W(name,z,g); print(name,round(s.d,1),'s  rms',round(20*np.log10(np.sqrt((z**2).mean())/np.abs(z).max()*g),1),'dB  mid share',round(share(z.mean(1)),2))
def share(x): X=np.abs(np.fft.rfft(x))**2; f=np.fft.rfftfreq(len(x),1/SR); return X[(f>300)&(f<4000)].sum()/X.sum()
def box(f,d=3.2): return ping([f,f*2.0,f*3.01,f*5.43],2.0,d)*np.minimum(1,T(d)/.002)+F(N(d),'high',4000)*np.exp(-T(d)*160)*.06
def felt(f,d=3.): t=T(d); return sum(np.sin(2*np.pi*f*k*(1+.00025*k*k)*t)*np.exp(-t*(1.1+.5*k))/k**1.5 for k in range(1,9))*np.minimum(1,t/.006)
def strings(f,d,a=1.2,r=1.4,lp=2200,vib=.0035):
    t=T(d); x=np.zeros(len(t))
    for q in range(5): v=np.cumsum(f*(1+(q-2)*.0021)*(1+vib*np.sin(2*np.pi*(4.6+q*.23)*t+q)))/SR+q*.37; x+=(v%1)*2-1
    return F(x,'low',lp)*np.minimum(1,t/a)*np.clip((d-t)/r,0,1)*.2
def pluck(f,d=.5,b=1500): t=T(d); return F(np.sign(np.sin(2*np.pi*f*t))+np.sin(2*np.pi*f*t),'low',b)*np.exp(-t*9)*np.minimum(1,t/.003)
def bass(f,d,k=2.5): t=T(d); return np.tanh((np.sin(2*np.pi*f*t)+.5*np.sin(4*np.pi*f*t)+.25*np.sin(6*np.pi*f*t))*1.4)*np.minimum(1,t/.01)*np.exp(-t*k)
def kick(g=1): t=T(.35); return np.sin(2*np.pi*np.cumsum(120*np.exp(-t*22)+43)/SR)*np.exp(-t*10)*g
def tick(f=6000,k=90): return F(N(.06),'high',f)*np.exp(-T(.06)*k)
def tom(f): t=T(.5); return np.sin(2*np.pi*np.cumsum(f*(1+.8*np.exp(-t*18)))/SR)*np.exp(-t*7)+F(N(.5),'band',[200,1200])*np.exp(-t*30)*.4
def ahh(f,d,**k): return note(f,d,.5,.9,vow=((620,1),(1080,.6),(2700,.2)),**k)
TUNE=[(67,2),(70,1),(72,2),(70,1),(67,3),(65,1),(67,4)]; TUNE2=[(67,2),(70,1),(74,2),(72,1),(70,2),(67,1),(65,2),(67,4)]   # note, beats
CH=[[43,58,62,67],[39,58,63,67],[36,60,63,67],[38,57,62,66]]   # Gm Eb/G Cm D
def melody(mx,tune,t,beat,ins,g,p=0,wet=.8,up=0):
    for n,b in tune: mx.add(ins(m(n+up),b*beat),t,g,p,wet); t+=b*beat
    return t
def title():   # a music box in an empty room, then strings underneath
    b=.62; mx=Mix(b*48); t=0
    for i in range(4):
        for j,n in enumerate(CH[i][1:]): mx.add(strings(m(n),b*12+2,3,2.5,1500),i*b*12,.16,(j-1)*.5,.8)
        mx.add(strings(m(CH[i][0]),b*12+2,2,2,700),i*b*12,.30,0,.4)
    melody(mx,TUNE,0,b,lambda f,d:box(f),.34,-.15,1,12); melody(mx,TUNE2,b*16,b,lambda f,d:box(f),.34,-.15,1,12); melody(mx,TUNE,b*32,b,lambda f,d:box(f),.30,.15,1,12)
    melody(mx,TUNE,b*32.5,b,lambda f,d:felt(f),.20,-.3,.8,0)
    mx.out('mus_title',.7,4.5)
def yard():   # sneaking: a clock of plucks, a walking bass, the tune in fragments
    b=60/88; mx=Mix(b*64)
    for bar in range(16):
        c=CH[(bar//2)%4]; t0=bar*4*b
        for q in range(8):
            n=[c[1],c[2],c[3],c[2],c[1]+12,c[3],c[2],c[3]][q]
            if rng.random()<.86: mx.add(pluck(m(n),.5,1900 if q%4==0 else 1200),t0+q*b/2+(q%2)*.02,.13*(1.25 if q%4==0 else .8),-.35+.1*q,.5)
        for q,g in((0,1),(1.5,.55),(3,.7)): mx.add(bass(m(c[0]),1.1),t0+q*b,.34*g)
        for q in range(8): mx.add(tick(7000,110),t0+q*b/2,.05*(1.6 if q%4==2 else .7),.4,.2)
        if bar%2==0:
            mx.add(kick(.5),t0,.5)
            for j,n in enumerate(c[1:]): mx.add(strings(m(n),b*8+1.5,2,1.6,1300),t0,.085,(j-1)*.6,.7)
        if bar%4==3: mx.add(tom(98),t0+3*b,.22,-.3,.6); mx.add(tom(82),t0+3.5*b,.26,.3,.6)
    melody(mx,TUNE[:4],b*8,b*1.0,lambda f,d:felt(f,3),.30,.2,1,0); melody(mx,TUNE[4:],b*24,b,lambda f,d:felt(f,3),.30,-.2,1,0); melody(mx,TUNE2,b*40,b,lambda f,d:box(f),.15,.3,1,12)
    mx.out('mus_calm',.72,2.6)
def inside():   # indoors: mains hum in tune, relays for drums, a muted Rhodes
    b=60/84; mx=Mix(b*48); t=T(b*48)
    h=sum(np.sin(2*np.pi*np.round(m(43)*k*b*48)/(b*48)*t)*g for k,g in((1,.5),(2,.6),(3,.18),(4,.22),(6,.09)))*(.75+.25*np.sin(2*np.pi*t/(b*8))); mx.add(h,0,.13)
    for bar in range(12):
        c=CH[(bar//3)%4]; t0=bar*4*b
        for q,g in((0,1),(.75,.5),(2.5,.7)): mx.add(bass(m(c[0]),.9,4),t0+q*b,.30*g)
        for q in range(16):
            if (q*5)%8<3: mx.add(ping([1800+400*(q%3),3300],80,.08),t0+q*b/4,.10*(.5+rng.random()*.5),.5*np.sin(q),.5)
            mx.add(tick(8500,140),t0+q*b/4,.028*(1.8 if q%4==2 else 1),-.4)
        mx.add(kick(.6),t0,.5); mx.add(kick(.4),t0+2.5*b,.4)
        if bar%3==0:
            for j,n in enumerate(c[1:]): mx.add(felt(m(n),5),t0+j*.06,.17,(j-1)*.5,.9); mx.add(strings(m(n+12),b*10,3,3,1700),t0,.035,(1-j)*.6,.8)
    melody(mx,TUNE,b*4,b*1.5,lambda f,d:felt(f,3.2),.16,.25,1,12)
    mx.out('mus_in',.68,1.9)
def court():   # the Listener's yard: almost nothing. Breath, a bowed glass, the lullaby far away
    D=44.; mx=Mix(D); t=T(D)
    br=F(N(D),'band',[260,1100])*(np.maximum(0,np.sin(2*np.pi*t/5.5))**2*.5+np.maximum(0,np.sin(2*np.pi*(t-2.4)/5.5))**3*.3); mx.add(br,0,.10,0,.5)
    for i,n in enumerate((79,86,82,81)): x=np.sin(2*np.pi*m(n)*T(9)+2*np.sin(2*np.pi*4*T(9))*.02)*np.sin(np.pi*T(9)/9)**2; mx.add(x,i*11+1,.09,(-1)**i*.6,1.4)
    for i in range(4): mx.add(strings(m([31,31,27,26][i]),12,4,4,420),i*11,.38,0,.3); mx.add(kick(1),i*11+.3,.5,0,.9); mx.add(kick(.6),i*11+.75,.5,0,.9)
    melody(mx,TUNE,8,.9,lambda f,d:F(note(f,d+.3,.15,.4,vow=((420,1),(900,.5))),'low',1800),.10,-.5,2.2,-12)
    melody(mx,TUNE[:4],30,1.0,lambda f,d:box(f),.07,.6,2,12)
    mx.out('mus_court',.6,5)
def search():   # they are looking: ticking, a stalking bass, stabs
    b=60/108; mx=Mix(b*48)
    for bar in range(12):
        t0=bar*4*b; r=[43,43,44,42][bar//3]
        for q in range(8): mx.add(bass(m(r+(12 if q in(3,6) else 0)),.42,8),t0+q*b/2,.34*(1 if q%2==0 else .55))
        for q in range(16): mx.add(tick(7500,130),t0+q*b/4,.06*(1.7 if q%4==0 else .7),.4*(-1)**q)
        for q in(0,2.5): mx.add(kick(),t0+q*b,.6)
        mx.add(tom(110),t0+3*b,.24,-.4,.4); mx.add(tom(92),t0+3.5*b,.24,.4,.4)
        for q in range(8): mx.add(pluck(m([67,70,73,70,67,66,67,73][q]),.35,2200),t0+q*b/2,.10,.5*np.sin(q*1.7),.5)
        if bar%2==0:
            for n in(r+12,r+18,r+24): mx.add(strings(m(n),b*8,2.5,.4,1800,.006),t0,.09,rng.uniform(-.6,.6),.6)
    mx.out('mus_search',.74,1.6)
def alert():   # caught: full kit, the tune bent into a siren
    b=60/150; mx=Mix(b*64); sn=lambda: F(N(.22),'band',[600,6500])*np.exp(-T(.22)*17)+np.sin(2*np.pi*190*T(.22))*np.exp(-T(.22)*24)*.6
    for bar in range(16):
        t0=bar*4*b; r=[43,43,46,42][(bar//2)%4]
        for q in range(8): mx.add(F(np.tanh((np.sign(np.sin(2*np.pi*m(r)*T(.3)))+np.sin(2*np.pi*m(r)*T(.3)))*1.6),'low',1500)*np.exp(-T(.3)*8),t0+q*b/2,.23*(1.2 if q%2==0 else .8))
        for q in(0,1.5,2.5): mx.add(kick(),t0+q*b,.8)
        for q in(1,3): mx.add(sn(),t0+q*b,.38,0,.25)
        for q in range(16): mx.add(tick(7000,100),t0+q*b/4,.10*(1.4 if q%4==0 else .7),.3)
        if bar%4==3:
            for q in range(6): mx.add(tom(150-q*12),t0+(2.5+q*.25)*b,.30,-.5+q*.2,.3)
        for j,n in enumerate((r+12,r+15,r+19,r+24)):
            if bar%2==0: mx.add(strings(m(n),b*1.1,.02,.25,3800),t0,.17,(j-1.5)*.4,.5); mx.add(strings(m(n+1),b*.8,.02,.2,3800),t0+b*4.5,.13,(j-1.5)*.4,.5)
    brass=lambda f,d: F(np.tanh(sum(((f*(1+x)*T(d+.1)+.2)%1)*2-1 for x in(-.004,0,.004))),'low',2800)*np.minimum(1,T(d+.1)/.03)*np.clip((d+.1-T(d+.1))/.1,0,1)
    melody(mx,TUNE,b*0,b*2,brass,.11,-.2,.5,0); melody(mx,TUNE2,b*32,b*2,brass,.12,.2,.5,0)
    mx.out('mus_alert',.85,1.3)
def choir(n,name,g,parts):   # the finale: the lullaby in words nobody wrote
    b=.95; mx=Mix(b*32)
    for i in range(4):
        c=CH[i]
        for j,x in enumerate(c[:parts]):
            for s in range(2): mx.add(ahh(m(x+(12 if j==0 else 0))*(1+(s-.5)*.004),b*8+1.2,vib=4.8+j*.17+s*.3,ph=j*1.3+s),i*b*8+rng.random()*.05,.10,(-1)**(j+s)*(.2+.2*j),.8)
        if parts>3: mx.add(strings(m(c[0]),b*8+1,1,1,900),i*b*8,.5,0,.5); mx.add(tom(m(c[0])),i*b*8,.5,0,1)
    v=lambda f,d: note(f,d+.25,.12,.35,vow=((750,1),(1200,.65),(2900,.3)),vd=.009)
    melody(mx,TUNE,b*1,b*1,v,.20 if parts>3 else .10,0,1.1,0 if parts<4 else 7-7); melody(mx,TUNE2,b*16,b,v,.20 if parts>3 else .10,0,1.1)
    if parts>3:
        melody(mx,TUNE,b*1,b,v,.12,.5,1.1,12); melody(mx,TUNE2,b*16,b,v,.14,-.5,1.1,12)
        for i in range(32): mx.add(box(m([67,70,74,79][i%4]+(12 if i%8>3 else 0))),i*b,.05,np.sin(i)*.7,1)
    mx.out(name,g,3.8)
def finale(): choir(2,'choir_low',.62,2); choir(4,'choir_full',.9,4)
def fix():   # these two were cut off at full scale
    t=T(2.6); _W('listener_roar',np.tanh(rev(sum(np.sign(np.sin(2*np.pi*np.cumsum(f*(1+.05*np.exp(-t*3)-.12*np.clip(t-1.6,0,1)))/SR))*.4 for f in(58,58.9,87,117))*np.minimum(1,t/.06)*np.clip((2.5-t)/.5,0,1)+F(N(2.6),'low',400)*np.exp(-t*2)+F(N(2.6),'band',[300,900])*np.exp(-t*1.4)*.5,2,.4,2500)*1.1),.7)
    _W('crash',np.tanh(rev(F(N(1.5),'low',2400)*E(1.5,.001,9)*2+ping([72,131,207,388,560,910],5,1.5)*.9,2.5,.45)*1.3),.72)
for f in(title,yard,inside,court,search,alert,finale,fix):
    if not PICK or f.__name__ in PICK: f()
