import sys,json,os,numpy as np,soundfile as sf
from concurrent.futures import ProcessPoolExecutor
from scipy.signal import butter,sosfilt,resample
sys.path.insert(0,'.'); from lines import L,S
OUT='../game/audio/vo'
def bp(x,a,b,sr,o=4): return sosfilt(butter(o,[a,b],'band',fs=sr,output='sos'),x)
def fx(x,sr,f,rng):
    n=len(x); t=np.arange(n)/sr
    if f=='radio':
        x=np.concatenate([np.zeros(int(.12*sr)),x,np.zeros(int(.2*sr))]); x=bp(x,350,3400,sr); x=np.tanh(x*3.2)*.5; h=bp(rng.normal(size=len(x)),900,4000,sr)*.018; x+=h
        for p in(0,len(x)-int(.09*sr)): k=int(.05*sr); x[p:p+k]+=bp(rng.normal(size=k),1200,4500,sr)*.25*np.hanning(k)
    elif f=='mask': m=bp(x,180,2600,sr,2); d=int(.011*sr); y=m.copy(); y[d:]+=m[:-d]*.45; x=np.tanh(y*1.7)*.62
    elif f=='pa':
        x=np.concatenate([x,np.zeros(int(.7*sr))]); x=np.tanh(bp(x,400,3800,sr,2)*2.4)*.5; y=x.copy()
        for d,g in((.09,.45),(.19,.3),(.31,.18),(.46,.1)): k=int(d*sr); y[k:]+=x[:-k]*g
        x=y
    elif f=='tape': x=bp(x,140,5200,sr,2); wob=np.cumsum(1+.006*np.sin(2*np.pi*.9*t)+.003*np.sin(2*np.pi*6.1*t)); x=np.interp(wob*n/wob[-1],np.arange(n),x)+rng.normal(size=n)*.006
    elif f.startswith('choir'):
        x=np.concatenate([x,np.zeros(int(1.0*sr))]); n=len(x); y=x*.8; t=np.arange(n)/sr
        for d,c,g in((.013,.9965,.4),(.024,1.0045,.4),(.041,1.0015,.3)):
            q=np.interp(np.arange(n)*c-d*sr,np.arange(n),x,left=0,right=0); y+=q*g
        for d,g in((.11,.28),(.23,.2),(.37,.14),(.55,.08)): k=int(d*sr); y[k:]+=y[:-k]*g
        x=y
        if f=='choir_die':
            r=np.ones(n); a=int(n*.45); r[a:]=np.linspace(1,.18,n-a); p=np.cumsum(r); x=np.interp(p,np.arange(n),x)[:]; x*=np.minimum(1,np.linspace(6,0,n))
    return x
def work(ids):
    from piper import PiperVoice; from piper.config import SynthesisConfig
    import onnxruntime; v=PiperVoice.load('raw/voice/en_US-libritts_r-medium.onnx'); R={}
    for i in ids:
        l=L[i]; spk,ls,pit=S[l['s']]; c=SynthesisConfig(speaker_id=spk,length_scale=ls*pit,noise_scale=.6,noise_w_scale=.75)
        ch=list(v.synthesize(l['t'],syn_config=c)); sr=ch[0].sample_rate; x=np.concatenate([np.concatenate([k.audio_float_array,np.zeros(int(.16*sr))]) for k in ch])
        if pit!=1: x=resample(x,int(len(x)/pit))
        nz=np.flatnonzero(np.abs(x)>.01); x=x[max(0,nz[0]-200):nz[-1]+1500]; x=x/np.abs(x).max()*.8
        x=fx(x,sr,l['fx'],np.random.default_rng(len(i))); x=x/max(np.abs(x).max(),.01)*.85; sf.write(f'{OUT}/{i}.ogg',x.astype(np.float32),sr,format='OGG',subtype='VORBIS'); R[i]=round(len(x)/sr,2)
    return R
if __name__=='__main__':
    os.makedirs(OUT,exist_ok=True); ids=sys.argv[1:] or list(L); D={k:v["d"] for k,v in json.load(open(OUT+"/lines.json")).items()} if sys.argv[1:] else {}
    with ProcessPoolExecutor(3) as ex:
        for r in ex.map(work,[ids[k::3] for k in range(3)]): D.update(r)
    json.dump({i:dict(t=L[i]['t'],s=L[i]['s'],k=L[i]['k'],d=D[i]) for i in L},open(OUT+'/lines.json','w'),indent=0); print(len(D),'lines',round(sum(D.values())),'s total',{k:D[k] for k in list(D)[:6]})
