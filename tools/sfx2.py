"""Second pass of sounds: feedback for the held breath, takedowns, throws, hits. Uses the helpers at the top of sfx.py.
python sfx2.py [name...]"""
import sys
exec(open('sfx.py').read().split('# ambience')[0]); rng=np.random.default_rng(11); ONLY=set(sys.argv[1:]); _W=W
def W(n,x,g=.8,norm=True):
    if not ONLY or n in ONLY: _W(n,x,g,norm)
def ping(fs,k,d): return sum(np.sin(2*np.pi*f*T(d))*np.exp(-T(d)*k*(1+j*.35))/(1+j*.6) for j,f in enumerate(fs))
def at(x,d,s): y=np.zeros(int(d*SR)); k=int(s*SR); n=min(len(x),len(y)-k); y[k:k+n]=x[:n]; return y
def sub(f0,f1,k,d,q): t=T(d); return np.sin(2*np.pi*np.cumsum(f1+(f0-f1)*np.exp(-t*q))/SR)*np.exp(-t*k)
# spotted: one hard brass-like stab with a rising edge, nothing like the softer "huh"
d=1.5; t=T(d); x=np.zeros(len(t))
for f,g in((185,1),(261.6,.8),(277.2,.8),(554.4,.55),(784,.4)):
    for det in(-.004,.003): x+=(((f*(1+det)*t+.03*np.exp(-t*30))%1)*2-1)*g
x=F(x,'low',5200)*np.minimum(1,t/.003)*(np.exp(-t*5.5)+.12*np.exp(-t*1.6)); W('spotted',np.tanh(rev(x*.33+F(N(d),'high',2600)*E(d,.001,30)*.9+sub(150,46,5,d,22)*1.2,1.3,.3)),.95)
# held breath: the world is sucked away, then a slow heart
d=2.0; t=T(d); w=F(N(d),'band',[120,900])*np.minimum(1,t/.02)*np.exp(-t*3.2); x=w*.7+sub(120,34,1.6,d,7)*1.1
for a in(.42,.66,1.22,1.46): x+=at(sub(70,42,15,.4,18),d,a)*.9
W('reflex',rev(x,1.4,.25,900),.85)
W('hitmark',ping([1900,2850,4200],55,.12)+F(N(.12),'high',3500)*E(.12,.0005,120)*.6,.4)
t=T(.3); W('throw',F(N(.3),'band',[500,3200])*np.hanning(len(t))**2,.35)
# struggle: cloth, a muffled voice, boots scuffing, then breath out
d=1.35; t=T(d); f=165+38*np.sin(t*21)+22*np.sin(t*9); v=np.tanh(np.sin(2*np.pi*np.cumsum(f)/SR)*2+.5*np.sin(4*np.pi*np.cumsum(f)/SR)); v=F(v,'band',[160,760])*(np.maximum(0,np.sin(t*15))**.7)*np.clip((1.02-t)/.25,0,1)*np.minimum(1,t/.05)
x=v*.55; 
for a in rng.uniform(0,.95,9): x+=at(F(N(.13),'band',[350,2600])*np.hanning(int(.13*SR)),d,a)*rng.uniform(.25,.6)
for a in(.18,.44,.71): x+=at(F(N(.16),'band',[120,1300])*E(.16,.004,28),d,a)*.9
x+=at(F(N(.3),'band',[400,1700])*np.hanning(int(.3*SR)),d,1.02)*.35; W('struggle',x,.7)
# body falls: weight, webbing, helmet
d=.9; W('bodyfall',sub(105,40,11,d,20)*1.2+F(N(d),'low',700)*E(d,.002,17)*1.6+at(F(N(.3),'band',[300,1800])*E(.3,.004,20),d,.11)*.8+at(ping([610,1340,2210],26,.4),d,.16)*.16,.85)
# tape reward: reel snap, chirp up, tiny echo of tape hiss
d=.9; x=at(F(N(.05),'band',[900,6000])*E(.05,.0005,90),d,0)*1.4+at(ping([740,1110],16,.4),d,.06)*.5+at(ping([988,1480,2960],9,.7),d,.17)*.6+F(N(d),'band',[2500,8000])*E(d,.05,6)*.05; W('stolen',rev(x,.8,.18),.6)
W('mark',rev(ping([440,660],10,.6)*.6+at(ping([880,1320],8,.6),.8,.10)[:int(.6*SR)]*.6,1.2,.25),.45)
