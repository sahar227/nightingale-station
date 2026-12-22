import sys,numpy as np
from scipy.spatial.transform import Rotation as R
from gltfio import *
import cloth as C, os
# joints: glTF space (Y up, facing +Z, character left = +X)
J=[('Hips',None,(0,.98,0)),('Spine','Hips',(0,1.08,0)),('Chest','Spine',(0,1.25,0)),('Neck','Chest',(0,1.50,0)),('Head','Neck',(0,1.58,.01)),
('LeftShoulder','Chest',(.04,1.45,0)),('LeftArm','LeftShoulder',(.185,1.42,0)),('LeftForeArm','LeftArm',(.383,1.242,0)),('LeftHand','LeftForeArm',(.567,1.058,0)),
('RightShoulder','Chest',(-.04,1.45,0)),('RightArm','RightShoulder',(-.185,1.42,0)),('RightForeArm','RightArm',(-.383,1.242,0)),('RightHand','RightForeArm',(-.567,1.058,0)),
('LeftUpLeg','Hips',(.095,.94,0)),('LeftLeg','LeftUpLeg',(.105,.51,.005)),('LeftFoot','LeftLeg',(.115,.09,-.01)),('LeftToe','LeftFoot',(.12,.03,.11)),
('RightUpLeg','Hips',(-.095,.94,0)),('RightLeg','RightUpLeg',(-.105,.51,.005)),('RightFoot','RightLeg',(-.115,.09,-.01)),('RightToe','RightFoot',(-.12,.03,.11)),
('Reel1','Chest',(.045,1.338,-.246)),('Reel2','Chest',(-.045,1.262,-.246))]
NM=len(J)-2   # bones driven by mocap
for _s,_x in(('Left',1),('Right',-1)): J+=[(_s+'F1',_s+'Hand',(.6202*_x,.9981,0)),(_s+'F2',_s+'F1',(.6372*_x,.9674,0)),(_s+'Thumb',_s+'Hand',(.5804*_x,1.0238,.032))]
for _n,_p in(('CoatFL',(.10,1.0,.09)),('CoatFR',(-.10,1.0,.09)),('CoatBL',(.10,1.0,-.10)),('CoatBR',(-.10,1.0,-.10))): J.append((_n,'Hips',_p))
N=[j[0] for j in J]; I={n:i for i,n in enumerate(N)}; P=np.array([j[2] for j in J],float); PAR=[I[j[1]] if j[1] else -1 for j in J]
SEG={'Hips':((0,.90,0),(0,1.0,0)),'Spine':((0,1.08,0),(0,1.2,0)),'Chest':((0,1.27,0),(0,1.42,0)),'Neck':((0,1.5,0),(0,1.57,0)),'Head':((0,1.62,0),(0,1.8,0))}
for s,x in (('Left',1),('Right',-1)):
    SEG.update({s+'Shoulder':((.06*x,1.44,0),(.15*x,1.43,0)),s+'Arm':(P[I[s+'Arm']],P[I[s+'ForeArm']]),s+'ForeArm':(P[I[s+'ForeArm']],P[I[s+'Hand']]),s+'Hand':(P[I[s+'Hand']],(.68*x,.94,0)),
     s+'UpLeg':(P[I[s+'UpLeg']]-[0,.05,0],P[I[s+'Leg']]),s+'Leg':(P[I[s+'Leg']],P[I[s+'Foot']]),s+'Foot':((.115*x,.08,-.04),(.118*x,.04,.09)),s+'Toe':((.12*x,.03,.12),(.12*x,.03,.2))})
def segd(v,a,b):
    a=np.array(a,float);b=np.array(b,float);d=b-a;t=np.clip((v-a)@d/(d@d),0,1); return np.linalg.norm(v-(a+t[:,None]*d),axis=1)
COAT=('coat','pockets','pocketsnaps','hem')
def weights(v,mat,part):
    W=np.zeros((len(v),len(N)))
    for n,(a,b) in SEG.items(): W[:,I[n]]=1/(segd(v,a,b)+.004)**7
    # torso capsules are wide: bias
    for n in ('Hips','Spine','Chest'): W[:,I[n]]*=6
    x=v[:,0]
    for s,g in (('Left',1),('Right',-1)):
        wrong=np.clip(-x*g/.02+.5,0,1)
        for b in ('Shoulder','Arm','ForeArm','Hand'): W[:,I[s+b]]*=(1-wrong)
        if part not in COAT:
            for b in ('UpLeg','Leg','Foot','Toe'): W[:,I[s+b]]*=(1-wrong)
    if part in ('mantle','cape'):
        for b in ('Head','Neck','Hips'): W[:,I[b]]*=.05
        for s in ('Left','Right'): W[:,I[s+'ForeArm']]=W[:,I[s+'Hand']]=0
    if part in COAT:
        for s in ('Left','Right'):
            low=v[:,1]<1.0
            for b in ('Hand','ForeArm','Arm'): W[low&(np.abs(x)<.36),I[s+b]]=0
    W/=W.sum(1,keepdims=True)
    if part in('mantle','cape'):
        for s in ('Left','Right'):
            a=W[:,I[s+'Arm']]; e=np.maximum(a-.55,0); W[:,I[s+'Arm']]-=e; W[:,I['Chest']]+=e
    if part in COAT:
        k=np.clip((1.0-v[:,1])/.09,0,1); k=k*k*(3-2*k)*(np.abs(x)<.36); W*=(1-k)[:,None]; f=np.clip(v[:,2]/.12+.5,0,1); l=np.clip(x/.10+.5,0,1)
        for b,q in(('CoatFL',f*l),('CoatFR',f*(1-l)),('CoatBL',(1-f)*l),('CoatBR',(1-f)*(1-l))): W[:,I[b]]+=k*q
    return W
def smoothn(v,t):
    q=np.round(v*20000).astype(np.int64); _,inv=np.unique(q,axis=0,return_inverse=True); inv=inv.reshape(-1)
    f=np.cross(v[t[:,1]]-v[t[:,0]],v[t[:,2]]-v[t[:,0]]); n=np.zeros((inv.max()+1,3))
    for k in range(3): np.add.at(n,inv[t[:,k]],f)
    n/=np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1e-12); return n[inv]
def wrinkle(v,n,amp):
    j=np.zeros(len(v))
    for b in ('LeftForeArm','RightForeArm','LeftLeg','RightLeg','LeftUpLeg','RightUpLeg','LeftArm','RightArm','Spine'): j=np.maximum(j,np.exp(-(np.linalg.norm(v-P[I[b]],axis=1)/.13)**2))
    x,y,z=v.T; w=x*17+np.sin(y*23+z*11)*1.3+np.sin(z*31)*.6; u=y*62+np.sin(x*27+1.7)*1.6+np.sin(z*24-y*9)*1.8
    f=np.sin(u+w)*.5+np.sin(u*1.9-w*1.4+2)*.3+np.sin(y*21+x*35*np.sign(x)+z*30)*.45
    f=np.sign(f)*np.abs(f)**.8
    return v+n*(f*(amp*(.35+.65*j)))[:,None]
def bake(v,n):
    from scipy.spatial import cKDTree
    q,ix=np.unique(np.round(v/.004).astype(np.int64),axis=0,return_index=True); P0=v[ix]; T=cKDTree(P0); _,nb=T.query(v,40,distance_upper_bound=.075,workers=4)
    ok=nb<len(P0); d=P0[np.where(ok,nb,0)]-v[:,None]; L=np.linalg.norm(d,axis=2); ok&=L>.003; c=np.einsum('ijk,ik->ij',d,n)/np.maximum(L,1e-6); w=np.where(ok,1-L/.08,0)+1e-9
    conc=(w*np.clip(c-.06,0,1)).sum(1)/w.sum(1); conv=(w*np.clip(-c-.10,0,1)).sum(1)/w.sum(1)
    return np.stack([1-np.clip(conc*2.3,0,.85),1-np.clip(conv*2.6,0,1),1-np.clip(conc*3,0,1),np.clip(v[:,1]/2,0,1)],1)
AMP={'slicker':.0050,'suit':.0028,'trouser':.0050,'cloak':.0045,'divesuit':.0085,'leather':.0012}
# ---------- mocap
MAP={'Hips':'Hips','Spine':'LowerBack','Chest':'Spine1','Neck':'Neck1','Head':'Head'}
for s in('Left','Right'):
    for b in('Shoulder','Arm','ForeArm','Hand','UpLeg','Leg','Foot'): MAP[s+b]=s+b
    MAP[s+'Toe']=s+'ToeBase'
def bvh(path):
    L=open(path).read().split('\n'); names=[];par=[];off=[];ch=[];st=[];i=0;end=False
    while True:
        w=L[i].split(); i+=1
        if not w: continue
        if w[0] in('ROOT','JOINT'): names.append(w[1]);par.append(st[-1] if st else -1);off.append(None);ch.append(0);cur=len(names)-1
        elif w[0]=='End': end=True
        elif w[0]=='{': st.append(-9 if end else cur)
        elif w[0]=='}':
            if st.pop()==-9: end=False
        elif w[0]=='OFFSET' and not end: off[cur]=[float(x) for x in w[1:]]
        elif w[0]=='CHANNELS': ch[cur]=int(w[1])
        elif w[0]=='MOTION': break
    nf=int(L[i].split()[1]); dt=float(L[i+1].split()[2]); D=np.array([[float(x) for x in l.split()] for l in L[i+2:i+2+nf] if l.strip()])
    off=np.array(off); G=[];pos=[];c=0
    for k in range(len(names)):
        if ch[k]==6: root=D[:,c:c+3]; e=D[:,c+3:c+6]
        else: e=D[:,c:c+3]
        c+=ch[k]; r=R.from_euler('ZYX',e,degrees=True)
        if par[k]<0: G.append(r);pos.append(root)
        else: G.append(G[par[k]]*r); pos.append(pos[par[k]]+G[par[k]].apply(off[k]))
    ix={n:k for k,n in enumerate(names)}; return dict(n=len(D),dt=dt,G=G,pos=pos,ix=ix,off=off)
def align(a,b):
    a=a/np.linalg.norm(a);b=b/np.linalg.norm(b);c=np.cross(a,b);s=np.linalg.norm(c)
    return R.identity() if s<1e-6 else R.from_rotvec(c/s*np.arctan2(s,a@b))
CH={}
for s in('Left','Right'): CH.update({s+'Arm':(s+'ForeArm',s+'ForeArm'),s+'ForeArm':(s+'Hand',s+'Hand'),s+'UpLeg':(s+'Leg',s+'Leg'),s+'Leg':(s+'Foot',s+'Foot'),s+'Foot':(s+'Toe',s+'ToeBase')})
def retarget(m,fps=30):
    """global quats [F,B,4], root pos [F,3] (scaled metres)"""
    ix=m['ix'];off=m['off'];F=m['n'];sel=np.unique(np.round(np.arange(0,F,1/(fps*m['dt']))).astype(int));sel=sel[sel<F]
    leg=np.linalg.norm(off[ix['LeftLeg']])+np.linalg.norm(off[ix['LeftFoot']]); sc=.85/leg; Q=np.zeros((len(sel),len(N),4)); Q[...,3]=1
    for b,src in MAP.items():
        C=R.identity()
        if b in CH: C=align(P[I[CH[b][0]]]-P[I[b]],off[ix[CH[b][1]]])
        if b.endswith('Hand'): C=align(P[I[b]]-P[I[b.replace('Hand','ForeArm')]],off[ix[src]])
        Q[:,I[b]]=(m['G'][ix[src]][sel]*C).as_quat()
    pos=m['pos'][0][sel]*sc; return Q,pos
def fk(Q,pos):
    X=np.zeros((len(Q),len(N),3)); X[:,0]=pos
    for i in range(1,len(N)):
        if PAR[i]>=0: X[:,i]=X[:,PAR[i]]+R.from_quat(Q[:,PAR[i]]).apply(P[i]-P[PAR[i]])
    return X
def yaw(Q): f=R.from_quat(Q[:,0]).apply([0,0,1]); return np.unwrap(np.arctan2(f[:,0],f[:,2]))
def slerpb(a,b,w):
    s=np.sign((a*b).sum(-1,keepdims=True)); s[s==0]=1; q=a*(1-w)+b*s*w; return q/np.linalg.norm(q,axis=-1,keepdims=True)
def clip(f,loco,tmin,tmax,t0=0,t1=1e9,loop=True):
    m=bvh(f'raw/mocap/{f}.bvh'); Q,pos=retarget(m); a=int(t0*30);b=min(len(Q),int(t1*30)); 
    if f[:2]!='xx' and a==0: a=1
    Q=Q[a:b];pos=pos[a:b]; X=fk(Q,pos)
    g=np.percentile(np.minimum(np.minimum(X[:,I['LeftToe'],1],X[:,I['RightToe'],1])-.03,np.minimum(X[:,I['LeftFoot'],1],X[:,I['RightFoot'],1])-.09),4); pos=pos-[0,g,0]
    if loco:
        d=pos[-1]-pos[0]; h=np.arctan2(d[0],d[2]); 
        # local heading from smoothed travel direction
        k=min(15,len(pos)//4); v=np.gradient(pos,axis=0); ker=np.ones(2*k+1); den=np.convolve(np.ones(len(v)),ker,'same'); vs=np.stack([np.convolve(v[:,c],ker,'same')/den for c in (0,2)],1); H=np.unwrap(np.arctan2(vs[:,0],vs[:,1]))
    else: y=yaw(Q); H=np.full(len(Q),np.median(y))
    ry=R.from_rotvec(np.stack([0*H,-H,0*H],1))
    for i in range(NM): Q[:,i]=(ry*R.from_quat(Q[:,i])).as_quat()
    Q[:,NM:]=[0,0,0,1]
    sp=0
    if loco:
        step=np.linalg.norm(np.diff(pos[:,[0,2]],axis=0),axis=1); cum=np.concatenate([[0],np.cumsum(np.linalg.norm(vs,axis=1)[:-1])]); 
        pos=np.stack([np.zeros(len(pos)),pos[:,1],np.zeros(len(pos))],1)
    else: pos=ry.apply(pos-np.median(pos,0)*[1,0,1])
    if not loop: return Q,pos,0,0
    X=fk(Q,pos); feat=X.reshape(len(X),-1); vel=np.gradient(feat,axis=0)*4; ft=np.concatenate([feat,vel],1); best=(1e9,0,0); bl=6 if loco else 12
    for i in range(bl,len(Q)-int(tmin*30)):
        js=np.arange(i+int(tmin*30),min(len(Q),i+int(tmax*30)+1))
        if len(js)==0: continue
        d=np.linalg.norm(ft[js]-ft[i],axis=1); k=d.argmin()
        if d[k]<best[0]: best=(d[k],i,js[k])
    e,i,j=best; q=Q[i:j+1].copy(); p=pos[i:j+1].copy(); n=j-i
    for k in range(bl+1):  # blend tail into the lead-in of start so frame n == frame 0
        w=k/bl; w=w*w*(3-2*w); q[n-bl+k]=slerpb(q[n-bl+k],Q[i-bl+k],w); p[n-bl+k]=p[n-bl+k]*(1-w)+pos[i-bl+k]*w
    if loco:
        sp=(cum[j]-cum[i])/((j-i)/30); xx=fk(q,p); k=int((xx[:-1,I['LeftToe'],2]-xx[:-1,I['RightToe'],2]).argmax())   # every cycle starts on the left heel strike
        q=np.concatenate([q[k:-1],q[:k],q[k:k+1]]); p=np.concatenate([p[k:-1],p[:k],p[k:k+1]])
    return q,p,sp,e
def tolocal(Q):
    L=np.zeros_like(Q)
    for i in range(len(N)): L[:,i]=Q[:,i] if PAR[i]<0 else (R.from_quat(Q[:,PAR[i]]).inv()*R.from_quat(Q[:,i])).as_quat()
    for k in range(1,len(L)): s=np.sign((L[k]*L[k-1]).sum(-1,keepdims=True)); s[s==0]=1; L[k]*=s
    return L
CLIPS={'walk':('35_01',True,.85,1.5),'walk2':('02_01',True,.85,1.5),'stride':('07_12',True,.85,1.3),'run':('16_35',True,.5,1.0),'run2':('02_03',True,.5,1.0),
'sneak':('136_09',True,.8,2.2),'creep':('77_30',True,.8,2.6),'creep2':('77_14',True,.8,2.6),'stealth':('17_03',True,.8,2.4),
'idle':('77_02',False,3,8),'look':('77_04',False,4,9),'torch':('77_05',False,3,8),'search':('77_06',False,4,9),
'drink':('13_09',False,0,0),'limp':('77_19',True,.8,2.4),'idle2':('40_10',False,4,9),
'duck':('77_09',False,0,0),'fall':('90_16',False,0,0),'getup':('77_16',False,0,0)}
def crawl_clip(T=.90,speed=.95,n=27):
    """hands-and-knees gait, solved from ground contacts"""
    Q=np.zeros((n+1,len(N),4)); Q[...,3]=1; pos=np.zeros((n+1,3)); st=speed*T*.62
    def two(a,t,la,lb,pole):
        v=t-a; d=np.clip(np.linalg.norm(v),.05,la+lb-.004); u=v/np.linalg.norm(v); pole=pole-u*(pole@u); pole/=np.linalg.norm(pole); c=np.clip((la*la+d*d-lb*lb)/(2*la*d),-1,1); return a+u*la*c+pole*la*np.sqrt(1-c*c),a+u*d
    def aim(r0,b,c,dst):  # orient bone b so its child c points to dst from its joint
        rest=P[I[c]]-P[I[b]]; return align(r0.apply(rest),dst)*r0
    for f in range(n+1):
        ph=f/n; s=np.sin(2*np.pi*ph); c2=np.sin(4*np.pi*ph)
        pos[f]=[.018*s,.455+.012*c2,-.10]; hip=R.from_euler('YXZ',[.10*s,1.42,.05*s]); sp_=R.from_euler('YXZ',[.02*s,1.36,.0]); ch=R.from_euler('YXZ',[-.10*s,1.30,-.06*s]); nk=R.from_euler('YXZ',[-.05*s,.75,0]); hd=R.from_euler('YXZ',[-.06*s,.12,0])
        g={'Hips':hip,'Spine':sp_,'Chest':ch,'Neck':nk,'Head':hd}; X={'Hips':pos[f]}
        for b,p_ in(('Spine','Hips'),('Chest','Spine'),('Neck','Chest'),('Head','Neck')): X[b]=X[p_]+g[p_].apply(P[I[b]]-P[I[p_]])
        for sd,x,hp,kp in(('Left',1,0.,.5),('Right',-1,.5,0.)):
            def path(p0):
                q=(ph+p0)%1.
                if q<.62: k=q/.62; return st*(.5-k),0.
                k=(q-.62)/.38; e=k*k*(3-2*k); return st*(-.5+e),np.sin(np.pi*k)
            dz,h=path(hp); sh=X['Chest']+ch.apply(P[I[sd+'Shoulder']]-P[I['Chest']]); g[sd+'Shoulder']=ch; X[sd+'Arm']=sh+ch.apply(P[I[sd+'Arm']]-P[I[sd+'Shoulder']]); a=X[sd+'Arm']; tgt=np.array([.17*x,.075+.07*h,a[2]+.06+dz])
            la=np.linalg.norm(P[I[sd+'ForeArm']]-P[I[sd+'Arm']]); lb=np.linalg.norm(P[I[sd+'Hand']]-P[I[sd+'ForeArm']]); el,wr=two(a,tgt,la,lb,np.array([.55*x,.1,-.8]))
            base=R.from_euler('YXZ',[0,1.3,0]); g[sd+'Arm']=aim(ch,sd+'Arm',sd+'ForeArm',el-a); g[sd+'ForeArm']=aim(g[sd+'Arm'],sd+'ForeArm',sd+'Hand',wr-el)
            # palm on the ground, fingers forward
            f0=np.array([.113*x,-.118,0]); f0/=np.linalg.norm(f0); pn=np.array([-.72*x,-.69,0]); A0=np.stack([f0,pn-f0*(pn@f0),np.zeros(3)],1); A0[:,1]/=np.linalg.norm(A0[:,1]); A0[:,2]=np.cross(A0[:,0],A0[:,1]); f1=np.array([.12*x,-.10-.5*h,1.]); f1/=np.linalg.norm(f1); p1=np.array([0,-1.,0]); p1=p1-f1*(p1@f1); p1/=np.linalg.norm(p1); A1=np.stack([f1,p1,np.cross(f1,p1)],1); g[sd+'Hand']=R.from_matrix(A1@A0.T)
            dz,h=path(kp); th=X['Hips']+hip.apply(P[I[sd+'UpLeg']]-P[I['Hips']]); lt=np.linalg.norm(P[I[sd+'Leg']]-P[I[sd+'UpLeg']]); kz=th[2]+.02+dz*.92; ky=.075+.05*h; kx=.115*x; d=np.array([kx,ky,kz])-th; d=d/np.linalg.norm(d)*lt; kn=th+d
            g[sd+'UpLeg']=aim(R.identity(),sd+'UpLeg',sd+'Leg',d); ls=np.linalg.norm(P[I[sd+'Foot']]-P[I[sd+'Leg']]); ft=np.array([kn[0]*1.02,.085+.03*h,0]); dy=ft[1]-kn[1]; ft[2]=kn[2]-np.sqrt(ls*ls-dy*dy); g[sd+'Leg']=aim(R.identity(),sd+'Leg',sd+'Foot',ft-kn); g[sd+'Foot']=R.from_euler('YXZ',[0,1.25,0]); g[sd+'Toe']=R.from_euler('YXZ',[0,.55,0])
        for b,q in g.items(): Q[f,I[b]]=q.as_quat()
    return Q,pos,speed
def crouch_clips(src):
    """low walk (from a captured walk), one-knee idle, and the two halves of a body drag; legs solved from ground contacts"""
    def two(a,t,la,lb,pole):
        v=t-a; d=np.clip(np.linalg.norm(v),.05,la+lb-.004); u=v/np.linalg.norm(v); pole=pole-u*(pole@u); pole/=np.linalg.norm(pole); c=np.clip((la*la+d*d-lb*lb)/(2*la*d),-1,1); return a+u*la*c+pole*la*np.sqrt(1-c*c),a+u*d
    def aim(r0,b,c,dst): return align(r0.apply(P[I[c]]-P[I[b]]),dst)*r0
    ln=lambda a,b: np.linalg.norm(P[I[b]]-P[I[a]])
    fh=P[I['LeftFoot']][1]; ball=np.array([0,.02-fh,P[I['LeftToe']][2]-P[I['LeftFoot']][2]]); 
    ss=lambda k: k*k*(3-2*k)
    def pose(hp,rot,feet,hands,kp=lambda x:[.16*x,.15,1.]):
        g=dict(rot); X={'Hips':hp}
        for b,p_ in(('Spine','Hips'),('Chest','Spine'),('Neck','Chest'),('Head','Neck')): X[b]=X[p_]+g[p_].apply(P[I[b]]-P[I[p_]])
        for sd,x in(('Left',1),('Right',-1)):
            a=hp+g['Hips'].apply(P[I[sd+'UpLeg']]-P[I['Hips']]); an,pitch,toe=feet[sd]; kn,_=two(a,an,ln(sd+'UpLeg',sd+'Leg'),ln(sd+'Leg',sd+'Foot'),np.array(kp(x)))
            g[sd+'UpLeg']=aim(R.identity(),sd+'UpLeg',sd+'Leg',kn-a); g[sd+'Leg']=aim(R.identity(),sd+'Leg',sd+'Foot',an-kn); fr=lambda a: a if isinstance(a,R) else R.from_euler('YXZ',[.10*x,a,0]); g[sd+'Foot']=fr(pitch); g[sd+'Toe']=fr(toe)
            ch=g['Chest']; g[sd+'Shoulder']=ch; sh=X['Chest']+ch.apply(P[I[sd+'Arm']]-P[I['Chest']]); t=hands[sd](sh); el,wr=two(sh,t,ln(sd+'Arm',sd+'ForeArm'),ln(sd+'ForeArm',sd+'Hand'),np.array([.45*x,-.35,-1.]))
            g[sd+'Arm']=aim(ch,sd+'Arm',sd+'ForeArm',el-sh); g[sd+'ForeArm']=aim(g[sd+'Arm'],sd+'ForeArm',sd+'Hand',wr-el); g[sd+'Hand']=g[sd+'ForeArm']
        return g
    def pack(fr):
        Q=np.zeros((len(fr),len(N),4)); Q[...,3]=1; pos=np.zeros((len(fr),3))
        for f,(hp,g) in enumerate(fr):
            pos[f]=hp
            for b,q in g.items(): Q[f,I[b]]=q.as_quat()
        for f in range(1,len(fr)): fl=(Q[f]*Q[f-1]).sum(-1)<0; Q[f][fl]*=-1
        return Q,pos
    E=lambda y,x,z=0: R.from_euler('YXZ',[y,x,z])
    # crouch walk: the footwork and timing of a real brisk walk, hips lowered, torso folded over them, arms tucked
    q,p=src; X=fk(q,p); my=p[:,1].mean(); walk=[]
    for f in range(len(q)):
        g0=lambda b,f=f: R.from_quat(q[f,I[b]])
        hp=np.array([p[f,0],.695+(p[f,1]-my)*.5,-.10]); rot={b:R.from_euler('X',a)*g0(b) for b,a in(('Hips',.42),('Spine',.62),('Chest',.76),('Neck',.42),('Head',.06))}; feet={}; hands={}
        for sd,x in(('Left',1),('Right',-1)):
            an=X[f,I[sd+'Foot']].copy(); an[0]=an[0]*1.15+.018*x; an[2]*=.88; an[1]=.088+max(an[1]-.10,0)*.52; soft=lambda r,k: R.from_rotvec(r.as_rotvec()*k); feet[sd]=(an,soft(g0(sd+'Foot'),.58),soft(g0(sd+'Toe'),.58)); w=(X[f,I[sd+'Hand']]-X[f,I[sd+'Arm']])[2]
            hands[sd]=(lambda sh,x=x,w=w,o=(.05 if sd=='Left' else .0): sh+np.array([(.015-.05*max(w,0))*x,-.40+.10*max(w,0)+o,.03+.60*w+o]))
        walk.append((hp,pose(hp,rot,feet,hands)))
    idle=[]; m=120
    for f in range(m+1):
        ph=f/m; s=np.sin(2*np.pi*ph); b=np.sin(4*np.pi*ph); hp=np.array([.004*s-.012,.475+.003*b,-.06]); rot={'Hips':E(-.16,.10),'Spine':E(-.08,.17+.008*b),'Chest':E(.02+.015*s,.22+.014*b),'Neck':E(.04*s,.12),'Head':E(.09*s,.02)}
        a=hp+rot['Hips'].apply(P[I['RightUpLeg']]-P[I['Hips']]); lt=ln('RightUpLeg','RightLeg'); ls=ln('RightLeg','RightFoot'); kd=np.array([-.03,.085-a[1],0]); kd[2]=np.sqrt(max(lt*lt-kd[0]**2-kd[1]**2,1e-4)); kn=a+kd*np.array([1,1,1]); fy=.135; an=np.array([kn[0],fy,kn[2]-np.sqrt(ls*ls-(fy-kn[1])**2)])
        feet={'Left':(np.array([.13,fh,.25]),0.,0.),'Right':(an,1.05,.0)}
        kl=np.array([.13,.50,.27]); hands={'Left':lambda sh: np.array([.13,.50,.31]),'Right':lambda sh: sh+np.array([-.08,-.40,.14])}
        idle.append((hp,pose(hp,rot,feet,hands)))
    # dragging: backward steps, bent over the load. dragged: he lies back against the hands, heels on the ground
    T,v,duty=1.0,.80,.64; n=30; st=v*T*duty; drag=[]; load=[]
    def hauler(ph,still):
        c=np.cos(2*np.pi*(ph-.08)); m2=np.cos(4*np.pi*(ph-.05)); s=np.sin(2*np.pi*(ph+.05))
        if still: c=s=0; m2=0
        hp=np.array([.030*s,.755+.012*m2,-.20+.012*m2]); rot={'Hips':E(.09*c,.62+.02*m2,.035*s),'Spine':E(.03*c,.80),'Chest':E(-.05*c,.93+.03*m2,-.03*s),'Neck':E(-.03*c,.62),'Head':E(-.03*c,.34)}; feet={}
        for sd,x,p0 in(('Left',1,0.),('Right',-1,.5)):
            q=(ph+p0)%1.
            if still: q=duty*(.32 if x>0 else .68)
            if q<duty: k=q/duty; gz=-.20+st*(k-.5); h=0.; a=.42*(1-ss(np.clip(k/.30,0,1)))-.16*ss(np.clip((k-.80)/.20,0,1))   # toe lands first, heel sinks, leaves off the heel
            else: k=(q-duty)/(1-duty); gz=-.20+st*(.5-ss(k)); h=.075*np.sin(np.pi*k)**1.1; a=-.16+.58*ss(k)
            if still: a=0.
            base=np.array([.155*x,.02+h,gz+ball[2]]); rf=R.from_euler('YXZ',[.26*x,a,0]); feet[sd]=(base-rf.apply(ball),rf,R.from_euler('YXZ',[.26*x,min(a,0)*.5,0]))
        hands={sd:(lambda sh,x=x: np.array([.17*x,.60,.42])) for sd,x in(('Left',1),('Right',-1))}
        return hp,pose(hp,rot,feet,hands,lambda x:[.45*x,.15,1.])
    def limp(ph):
        s=np.sin(2*np.pi*(ph-.12)); m2=np.sin(4*np.pi*(ph-.10)); hp=np.array([.018*s,.300+.010*m2,0.])
        rot={'Hips':E(.05*s,-.62,.05*s),'Spine':E(.02*s,-.74+.02*m2,.02*s),'Chest':E(-.03*s,-.80+.02*m2,-.03*s),'Neck':E(.10,-.22+.05*m2,-.16+.06*s),'Head':E(.20+.05*s,.22+.07*m2,-.30+.10*s)}
        feet={'Left':(np.array([.13+.012*s,.085,.80]),R.from_euler('YXZ',[.55+.05*s,-.95,0]),R.from_euler('YXZ',[.55,-.80,0])),'Right':(np.array([-.17+.012*s,.085,.765]),R.from_euler('YXZ',[-.75+.05*s,-.90,0]),R.from_euler('YXZ',[-.75,-.75,0]))}
        hands={'Left':lambda sh: np.array([sh[0]+.15+.015*s,.21+.012*m2,sh[2]+.10+.02*s]),'Right':lambda sh: np.array([sh[0]-.17+.015*s,.20+.012*m2,sh[2]+.05-.02*s])}
        return hp,pose(hp,rot,feet,hands,lambda x:[(.25 if x>0 else .6)*x,1.,.1])
    for f in range(n+1): drag.append(hauler(f/n,False)); load.append(limp(f/n))
    return dict(crouch=pack(walk),kneel=pack(idle),drag=pack(drag),dragidle=pack([hauler(0,True)]*2),dragged=pack(load))
def garment(name,mat,part,v,t):
    """per-garment fold settings -> displaced verts"""
    G={'suit':(.011,.050,.17,.035,.012),'trouser':(.012,.12,.16,.05,.020),'slicker':(.0135,.05,.14,.03,.017),'cloak':(.011,.07,.05,.07,.014),'divesuit':(.015,.15,.16,.06,.028),'leather':(.012,.012,.07,.012,.005),'rubber':(.013,.01,.06,.01,.005)}
    L,g0,gj,gc,hi=G[mat]; v,t=C.weld(v,t); v,t=C.refine(v,t,L)
    names=list(SEG); D=np.stack([segd(v,*SEG[k]) for k in names],1); k=D.argmin(1); A=np.array([np.subtract(SEG[q][1],SEG[q][0]) for q in names],float); A/=np.linalg.norm(A,axis=1,keepdims=True); ax=A[k].copy()
    j=np.zeros(len(v))
    for b in('LeftForeArm','RightForeArm','LeftLeg','RightLeg','LeftUpLeg','RightUpLeg','LeftArm','RightArm','LeftFoot','RightFoot'): j=np.maximum(j,np.exp(-(np.linalg.norm(v-P[I[b]],axis=1)/(.11 if 'UpLeg' not in b else .09))**2))
    nz=np.clip(.75+C.noise3(v*13,5)*1.1,.15,1.5); gl=(g0+gj*j)*nz; gcv=np.full(len(v),gc)*nz; lo=-.003; bend=.16
    if mat=='slicker':
        sk=np.clip((1.02-v[:,1])/.40,0,1)*(np.abs(v[:,0])<.34); ax[sk>0]=[0,1,0]; gcv=gcv+sk*.10; gl=gl*(1-sk*.8)
        if part.startswith('mantle'): ax[:]=[0,1,0]; q=np.clip((1.46-v[:,1])/.2,0,1); gcv=.03+.10*q; gl[:]=.02
        bend=.22
    if part.startswith('cape'): ax[:]=[0,1,0]; q=np.clip((1.48-v[:,1])/.25,0,1); gcv=(.05+.09*q)*nz; gl=(.05+.03*q)*nz
    if mat=='suit':
        belt=np.exp(-((v[:,1]-1.02)/.05)**2)*(np.abs(v[:,0])<.2); gl*=1-.8*belt
    x,n0=C.simulate(v,t,ax,gl,gcv,iters=150,bend=bend,lo=lo,hi=hi,seed=len(part)+len(mat),sag=.00005 if mat in('trouser','divesuit','suit') else 0); return v,t,x,n0
def extras(kind,bv,bn):
    """fitted straps, seams, scarf: (mat, part, v, t)"""
    out=[]; arm=np.array([.113,-.118,0]); arm/=np.linalg.norm(arm); up=(0,1,0)
    def B(mat,c,ax,w,th,Rm,mask=None,lift=.0012):
        m=np.ones(len(bv),bool) if mask is None else mask(bv)
        try: out.append((mat,'band')+C.band(bv[m],None,c,ax,w,th,Rm,lift))
        except Exception as e: print('band failed',mat,c,e)
    if kind=='wren':
        for y in(.775,.848): B('leather',(-.104,y,0),up,.026,.0045,.115,lambda q:q[:,0]<-.004); 
        for s in(1,-1):
            for y in(.285,.205,.135): B('black',(.112*s,y,-.012),(0,1,.08),.017,.004,.10,lambda q,s=s:q[:,0]*s>.01)
            for y in(.60,.40): B('suit2',(.108*s,y,0),(0,1,.05*s),.012,.0022,.10,lambda q,s=s:q[:,0]*s>.008)
        for k in range(6): c=np.array([-.415,1.21,0])+np.array([-.7,-.72,0])*.018*k; B('canvas',c,np.array([-arm[0],arm[1],0])+np.array([0,0,.16*(-1)**k]),.022,.0028+.0004*k,.075,lambda q:q[:,0]<-.33)
        for s in(1,-1): out.append(('suit2','seam')+C.seam(bv,bn,[(.186*s,.93,-.004),(.180*s,.80,-.004),(.166*s,.68,-.003),(.150*s,.51,0),(.150*s,.33,-.01)])); out.append(('suit2','seam')+C.seam(bv,bn,[(.055*s,1.0,.12),(.07*s,1.12,.11),(.10*s,1.30,.11)])); out.append(('suit2','seam')+C.seam(bv,bn,[(.05*s,.98,-.12),(.075*s,1.12,-.12),(.11*s,1.32,-.12)])); out.append(('suit2','seam')+C.seam(bv,bn,[(.23*s,1.40,-.06),(.38*s,1.24,-.06),(.50*s,1.12,-.05)]))
        prof=[(1.452,.150,.128),(1.475,.140,.122),(1.505,.130,.120),(1.535,.122,.120),(1.560,.116,.116),(1.575,.106,.108),(1.566,.096,.098),(1.540,.092,.094)]
        pr=np.array(prof); s=np.linspace(0,len(pr)-1,26); pr=np.stack([np.interp(s,np.arange(len(pr)),pr[:,k]) for k in range(3)],1); m=72; a=np.arange(m)/m*2*np.pi; V=np.concatenate([np.stack([rx*np.cos(a),np.full(m,y),-.012+rz*np.sin(a)],1) for y,rx,rz in pr]); i=np.arange(m); T=np.concatenate([np.concatenate([np.stack([q*m+i,(q+1)*m+i,q*m+(i+1)%m],1),np.stack([q*m+(i+1)%m,(q+1)*m+i,(q+1)*m+(i+1)%m],1)]) for q in range(len(pr)-1)])
        g=np.full(len(V),1.)*np.clip(.8+C.noise3(V*20,3)*1.2,.2,1.6); V,_=C.simulate(V,T,np.tile([0,1.,0],(len(V),1)),.30*g,.07*g,iters=150,bend=.10,lo=-.006,hi=.022,seed=4,sag=.0001); out.append(('cloak','cowl',V,T))
    if kind=='guard':
        for s in(1,-1):
            a=np.array([arm[0]*s,arm[1],0]); c=np.array([.527*s,1.096,0]); far=lambda q,s=s:q[:,0]*s>.40
            B('slicker',c,a,.052,.006,.09,far); B('leather',c+a*.004,a,.020,.0095,.09,far)
            for y in(.300,.150): B('leather',(.118*s,y,-.015),(0,1,.06),.020,.0045,.115,lambda q,s=s:(q[:,0]*s>.01)&(q[:,1]<.40))
            out.append(('black','seam')+C.seam(bv,bn,[(.175*s,1.25,-.06),(.17*s,1.10,-.06),(.20*s,.85,-.05),(.225*s,.63,-.04)])); out.append(('black','seam')+C.seam(bv,bn,[(.21*s,1.44,-.04),(.38*s,1.25,-.08),(.50*s,1.13,-.06)]))
        out.append(('black','seam')+C.seam(bv,bn,[(0,1.02,-.2),(0,.85,-.22),(0,.62,-.22)]))
    if kind=='tallow':
        for s in(1,-1): B('leather',(.115*s,.60,0),up,.035,.006,.15,lambda q,s=s:q[:,0]*s>.01); B('leather',(.115*s,.22,0),up,.030,.006,.15,lambda q,s=s:q[:,0]*s>.01)
    return out
DROP=('seams','patch','knee','ribs','cowl','thighstraps','bootstraps','cuffstrap','cuffs','hem','bootbuckles','hands')
def build(src,dst,anims):
    W=Writer(); jn=[]
    for i,(n,p,_) in enumerate(J): jn.append(W.node(name=n,translation=(P[i]-(P[PAR[i]] if PAR[i]>=0 else 0)).tolist()))
    for i in range(len(J)):
        ch=[k for k in range(len(J)) if PAR[k]==i]
        if ch: W.g['nodes'][i]['children']=ch
    by={}
    import os
    X=src.replace('.glb','_x.glb'); allp=load(src)+(load(X) if os.path.exists(X) else [])
    from scipy.spatial import cKDTree
    kind=os.path.basename(src)[:-4]; parts=[]; big=[]
    def add(v,n,t,n0,w,mat):
        V,_,uv,T,o=boxuv(v if n0 is None else v,n if n0 is None else n0,t); j=np.argsort(-w[o],1)[:,:4]; ww=np.take_along_axis(w[o],j,1); ww/=ww.sum(1,keepdims=True); j=np.where(ww<1e-4,0,j); ww=np.where(ww<1e-4,0,ww); ww/=ww.sum(1,keepdims=True)
        by.setdefault(mat,[]).append((V,n[o],uv,T,j,ww))
    small=[]
    for name,v,n,t in allp:
        bone,mat,part=name.split('__')[:3]
        if (part.startswith(DROP) and not (kind=='tallow' and part.startswith(('hands','cuffs')))): continue
        if part.startswith('hood') and bone=='Head' or bone=='skin' and mat in AMP and len(v)>3000 or mat=='rubber' and len(v)>3000:
            if mat=='trouser':
                k=np.clip((.36-v[:,1])/.05,0,1)*.28; cx=np.sign(v[:,0])*.116; v=v.copy(); v[:,0]+=(cx-v[:,0])*k; v[:,2]+=(-.014-v[:,2])*k
            v0,t0,x,n0=garment(name,mat,part,v,t); n1=C.vnorm(x,t0)
            if bone=='skin': w=weights(v0,mat,part); big.append((x,n1,x-v0,v0))
            else: w=np.zeros((len(v0),len(N))); w[:,I[bone]]=1
            # UVs come from the unfolded cloth, so the weave follows the folds
            fn=np.cross(v0[t0[:,1]]-v0[t0[:,0]],v0[t0[:,2]]-v0[t0[:,0]]); V,_,uv,T,o=boxuv(v0,n0,t0); j=np.argsort(-w[o],1)[:,:4]; ww=np.take_along_axis(w[o],j,1); ww/=ww.sum(1,keepdims=True); j=np.where(ww<1e-4,0,j); ww=np.where(ww<1e-4,0,ww); ww/=ww.sum(1,keepdims=True); by.setdefault(mat,[]).append((x[o],n1[o],uv,T,j,ww))
        else: small.append((bone,mat,part,v,n,t))
    BV=np.concatenate([b[0] for b in big]); BN=np.concatenate([b[1] for b in big]); BD=np.concatenate([b[2] for b in big]); BT=cKDTree(np.concatenate([b[3] for b in big]))
    for bone,mat,part,v,n,t in small:
        if bone=='skin':
            w=weights(v,mat,part)
            if len(v)<3000:   # buttons, pockets, buckles ride on the folds
                d,i=BT.query(v,24); v=v+np.einsum('ijk->ik',BD[i])/24*(d.mean(1)<.04)[:,None]
        else: w=np.zeros((len(v),len(N))); w[:,I[bone]]=1
        if mat in('slicker','cloak') and bone!='skin': n=smoothn(v,t)
        add(v,n,t,None,w,mat)
    for mat,part,v,t in extras(kind,BV,BN):
        w=weights(v,mat,part)
        if part=='cowl': w[:]=0; k=np.clip((v[:,1]-1.46)/.09,0,1); w[:,I['Neck']]=k; w[:,I['Chest']]=1-k
        add(v,smoothn(v,t) if part!='band' else C.vnorm(v,t),t,None,w,mat)
    if kind!='tallow':
        for s_ in('Left','Right'):
            v,t,W4,wr,_=C.hand(s_); w=np.zeros((len(v),len(N))); w[:,I[s_+'Hand']]=W4['H']*(1-wr); w[:,I[s_+'ForeArm']]=W4['H']*wr
            for a_,b_ in(('F1','F1'),('F2','F2'),('T','Thumb')): w[:,I[s_+b_]]=W4[a_]
            add(v,C.vnorm(v,t),t,None,w,'glove')
    pr=[]
    allv=np.concatenate([x[0] for L in by.values() for x in L]); alln=np.concatenate([x[1] for L in by.values() for x in L]); col=bake(allv,alln); ci=0
    for m,L in by.items():
        nv=sum(len(x[0]) for x in L); cc=col[ci:ci+nv]; ci+=nv
        o=np.cumsum([0]+[len(x[0]) for x in L]); pr.append(W.prim(*[np.concatenate([x[k] for x in L]) for k in range(3)],np.concatenate([x[3]+o[k] for k,x in enumerate(L)]),m,np.concatenate([x[4] for x in L]),np.concatenate([x[5] for x in L]),cc))
    W.g['meshes'].append({'name':'Body','primitives':pr}); ib=np.tile(np.eye(4,dtype=np.float32),(len(N),1,1)); ib[:,3,:3]=-P
    W.g['skins'].append({'joints':jn,'inverseBindMatrices':W.acc(ib.reshape(-1,16),'MAT4'),'skeleton':0}); m=W.node(name='Mesh',mesh=0,skin=0); r=W.node(name='Rig',children=[0,m]); W.g['scenes'][0]['nodes']=[r]
    for k,(Q,p) in anims.items():
        L=tolocal(Q); ti=W.acc((np.arange(len(Q))/30).astype(np.float32),'SCALAR',None,True); S=[];CN=[]
        S.append({'input':ti,'output':W.acc(p.astype(np.float32),'VEC3')}); CN.append({'sampler':0,'target':{'node':0,'path':'translation'}})
        for i in range(NM): S.append({'input':ti,'output':W.acc(L[:,i].astype(np.float32),'VEC4')}); CN.append({'sampler':len(S)-1,'target':{'node':i,'path':'rotation'}})
        W.g['animations'].append({'name':k,'samplers':S,'channels':CN})
    W.save(dst); print(dst,sum(len(x[0]) for L in by.values() for x in L),'verts',list(by))
if __name__=='__main__':
    A={}
    for k,(f,lo,a,b) in CLIPS.items():
        q,p,sp,e=clip(f,lo,a,b,loop=b>0)
        if k not in('drink','fall','getup','look','search','duck'):   # level the performer's gaze
            f0=R.from_quat(q[:,I['Head']]).apply([0,0,1]).mean(0); pit=np.arctan2(-f0[1],f0[2]); fix=.08-pit
            for b,w in(('Neck',.5),('Head',1)): q[:,I[b]]=(R.from_rotvec([fix*w,0,0])*R.from_quat(q[:,I[b]])).as_quat()
            print(k,'head pitch',round(np.degrees(pit),1))
        A[k]=(q,p); X=fk(q,p)
        print(f'{k:12s} {f} len={len(q)/30:.2f}s speed={sp:.2f} err={e:.2f} hips={p[:,1].min():.2f}-{p[:,1].max():.2f} head={X[:,4,1].min():.2f}-{X[:,4,1].max():.2f}')
    q,p,sp=crawl_clip(); A['crawl']=(q,p); A.update(crouch_clips(A['stride']))
    import os,pickle; os.makedirs('../game/assets/models',exist_ok=True); pickle.dump(A,open('raw/anims.pkl','wb'))
    from multiprocessing import Process
    PP=[Process(target=build,args=(f'raw/{c}.glb',f'../game/assets/models/{c}.glb',A)) for c in('wren','guard','tallow')]; [p.start() for p in PP]; [p.join() for p in PP]
