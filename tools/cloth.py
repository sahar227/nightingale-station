"""Garment detail by simulation: cloth is grown slightly longer than the body under it and relaxed, so it buckles into real folds."""
import numpy as np
from scipy.spatial import cKDTree
from scipy.sparse import coo_matrix
def weld(v,t,eps=2e-4):
    _,ix,inv=np.unique(np.round(v/eps).astype(np.int64),axis=0,return_index=True,return_inverse=True); t=inv.reshape(-1)[t]
    t=t[(t[:,0]!=t[:,1])&(t[:,1]!=t[:,2])&(t[:,0]!=t[:,2])]; return v[ix],t
def vnorm(v,t):
    f=np.cross(v[t[:,1]]-v[t[:,0]],v[t[:,2]]-v[t[:,0]]); n=np.zeros_like(v)
    for k in range(3): np.add.at(n,t[:,k],f)
    return n/np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1e-12)
def refine(v,t,L,maxit=6):
    """split every edge longer than L"""
    for _ in range(maxit):
        e=np.sort(np.concatenate([t[:,[0,1]],t[:,[1,2]],t[:,[2,0]]]),1); u,inv=np.unique(e,axis=0,return_inverse=True); inv=inv.reshape(-1)
        s=np.linalg.norm(v[u[:,0]]-v[u[:,1]],axis=1)>L
        if not s.any(): break
        mid=np.full(len(u),-1); mid[s]=np.arange(s.sum())+len(v); v=np.concatenate([v,(v[u[s,0]]+v[u[s,1]])/2]); F=len(t); M=np.stack([mid[inv[:F]],mid[inv[F:2*F]],mid[inv[2*F:]]],1); c=(M>=0).sum(1); out=[t[c==0]]
        for r in range(3):
            T=np.roll(t,-r,1); K=np.roll(M,-r,1); a=(c==1)&(K[:,0]>=0); T1,K1=T[a],K[a]; out+= [np.stack([T1[:,0],K1[:,0],T1[:,2]],1),np.stack([K1[:,0],T1[:,1],T1[:,2]],1)]
            a=(c==2)&(K[:,2]<0); T1,K1=T[a],K[a]; out+=[np.stack([K1[:,0],T1[:,1],K1[:,1]],1),np.stack([T1[:,0],K1[:,0],K1[:,1]],1),np.stack([T1[:,0],K1[:,1],T1[:,2]],1)]
        a=c==3; T1,K1=t[a],M[a]; out+=[np.stack([T1[:,0],K1[:,0],K1[:,2]],1),np.stack([K1[:,0],T1[:,1],K1[:,1]],1),np.stack([K1[:,2],K1[:,1],T1[:,2]],1),K1]
        t=np.concatenate(out)
    return v,t
def edges(t): return np.unique(np.sort(np.concatenate([t[:,[0,1]],t[:,[1,2]],t[:,[2,0]]]),1),axis=0)
def noise3(p,seed,octs=3):
    r=np.random.RandomState(seed); s=np.zeros(len(p))
    for o in range(octs):
        for _ in range(5): d=r.normal(size=3); d/=np.linalg.norm(d); s+=np.sin(p@d*(2**o)+r.rand()*6.28)/2**o
    return s/4
def simulate(v,t,axis,growL,growC,iters=160,bend=.16,lo=-.003,hi=.02,seed=1,sag=0.0):
    """axis: per-vertex limb direction; growL along it, growC around it (per-vertex fractions)."""
    n0=vnorm(v,t); E=edges(t); a,b=E.T; d=v[b]-v[a]; L0=np.linalg.norm(d,axis=1); ok=L0>1e-6; E=E[ok];a,b=E.T;d=d[ok];L0=L0[ok]
    ax=axis[a]+axis[b]; ax/=np.maximum(np.linalg.norm(ax,axis=1,keepdims=True),1e-9); c=((d*ax).sum(1)/L0)**2; gl=(growL[a]+growL[b])/2; gc=(growC[a]+growC[b])/2
    L=L0*(1+gl*c+gc*(1-c)); N=len(v); m=len(E); one=np.ones(m)
    deg=np.maximum(np.bincount(np.concatenate([a,b]),minlength=N),1); S=coo_matrix((np.concatenate([one,-one]),(np.concatenate([a,b]),np.concatenate([np.arange(m)]*2))),shape=(N,m)).tocsr()
    A=coo_matrix((np.concatenate([one,one]),(np.concatenate([a,b]),np.concatenate([b,a]))),shape=(N,N)).tocsr()
    move=np.clip((growL+growC)*30,0,1)[:,None]
    x=v+n0*(noise3(v*55,seed)*.0022+noise3(v*18,seed+9)*.0022)[:,None]*move; pv=np.zeros_like(x)
    for i in range(iters):
        y=x+pv*.86; y[:,1]-=sag*move[:,0]
        for _ in range(3):
            q=y[b]-y[a]; l=np.linalg.norm(q,axis=1); k=((l-L)/np.maximum(l,1e-9)*.5)[:,None]*q; y=y+(S@k)/deg[:,None]*1.5*move
        lap=(A@y)/deg[:,None]-y; lap2=(A@lap)/deg[:,None]-lap; y=y-lap2*bend*move*2+lap*.012*move
        off=y-v; h=(off*n0).sum(1); tan=off-h[:,None]*n0; h2=np.clip(h,lo,hi*(.6+.4*np.clip(move[:,0],0,1))); tl=np.linalg.norm(tan,axis=1,keepdims=True); tan*=np.minimum(1,.022/np.maximum(tl,1e-9))
        y=v+h2[:,None]*n0+tan; pv=y-x; x=y
    return x,n0
def band(bv,bt,c,axis,w,th=.004,R=.16,lift=.0015,n=72,tilt=None,lo=0.0):
    """flat strap hugging the actual surface"""
    a=np.array(axis,float); a/=np.linalg.norm(a); c=np.array(c,float); u=np.cross(a,[0,0,1.]); u/=np.linalg.norm(u); k=np.cross(a,u); d=bv-c; h=d@a; rr=d-h[:,None]*a; r=np.linalg.norm(rr,axis=1); an=np.arctan2(rr@k,rr@u)
    prof=[]; H=np.linspace(-w/2,w/2,4)
    for hh in H:
        s=(np.abs(h-hh)<.007)&(r<R)&(r>lo); b=((an[s]+np.pi)/(2*np.pi)*n).astype(int)%n; m=np.zeros(n); np.maximum.at(m,b,r[s])
        ok=m>0; xs=np.arange(n); m=np.interp(xs,xs[ok],m[ok],period=n); P=np.stack([np.cos((xs+.5)/n*2*np.pi-np.pi),np.sin((xs+.5)/n*2*np.pi-np.pi)],1)
        # taut strap: bridge the hollows
        for _ in range(25): m=np.maximum(m,(np.roll(m,1)+np.roll(m,-1))/2*.9995)
        for _ in range(3): m=(m*2+np.roll(m,1)+np.roll(m,-1))/4
        prof.append(m+lift)
    prof=np.array(prof); prof=(prof+prof.mean(0))/2; ring=[(H[0],prof[0]-.004),(H[0],prof[0]+th*.6),(H[0]+w*.08,prof[0]+th),(H[1],prof[1]+th),(H[2],prof[2]+th),(H[3]-w*.08,prof[3]+th),(H[3],prof[3]+th*.6),(H[3],prof[3]-.004)]
    ang=(np.arange(n)+.5)/n*2*np.pi-np.pi; V=np.concatenate([c+a*hh+np.cos(ang)[:,None]*m[:,None]*u+np.sin(ang)[:,None]*m[:,None]*k for hh,m in ring]); T=[]
    for j in range(len(ring)-1):
        i=np.arange(n); i2=(i+1)%n; T+=[np.stack([j*n+i,j*n+i2,(j+1)*n+i],1),np.stack([j*n+i2,(j+1)*n+i2,(j+1)*n+i],1)]
    T=np.concatenate(T); 
    f=np.cross(V[T[:,1]]-V[T[:,0]],V[T[:,2]]-V[T[:,0]]); cc=V[T].mean(1)-c; cc-=(cc@a)[:,None]*a
    if (f*cc).sum()<0: T=T[:,::-1]
    return V,T
def tube(pts,r,seg=6):
    P=np.array(pts,float); d=np.gradient(P,axis=0); d/=np.maximum(np.linalg.norm(d,axis=1,keepdims=True),1e-9); up=np.array([0,0,1.]); V=[];T=[]
    for i in range(len(P)):
        u=np.cross(d[i],up); 
        if np.linalg.norm(u)<.2: u=np.cross(d[i],[1.,0,0])
        u/=np.linalg.norm(u); w=np.cross(u,d[i]); a=np.arange(seg)/seg*2*np.pi; V.append(P[i]+r*(np.cos(a)[:,None]*u+np.sin(a)[:,None]*w))
    for i in range(len(P)-1):
        for k in range(seg): a,b=i*seg+k,i*seg+(k+1)%seg; T+=[(a,b,a+seg),(b,b+seg,a+seg)]
    V=np.concatenate(V); T=np.array(T); f=np.cross(V[T[:,1]]-V[T[:,0]],V[T[:,2]]-V[T[:,0]]); 
    if (f*(V[T].mean(1)-P[np.minimum(np.arange(len(T))//(2*seg),len(P)-1)])).sum()<0: T=T[:,::-1]
    return V,T
def seam(bv,bn,pts,r=.0017):
    P=np.array(pts,float); L=np.concatenate([[0],np.cumsum(np.linalg.norm(np.diff(P,axis=0),axis=1))]); s=np.linspace(0,L[-1],max(4,int(L[-1]/.010))); Q=np.stack([np.interp(s,L,P[:,k]) for k in range(3)],1); T=cKDTree(bv)
    d,i=T.query(Q,6); S=bv[i].mean(1)+bn[i].mean(1)*r*.35
    for _ in range(2): S[1:-1]=(S[:-2]+2*S[1:-1]+S[2:])/4
    return tube(S,r)
# ---- gloves from a signed distance field, with separate finger bones
def hand(side):
    """returns v,t,(bone weights fn data). Hand hangs from wrist along the A-pose arm."""
    from skimage.measure import marching_cubes
    x=1 if side=='Left' else -1; W=np.array([.567,1.058,0.]); D=np.array([.113,-.118,0]); D/=np.linalg.norm(D); F=np.array([0,0,1.]); N=np.cross(F,D)  # N: palm faces the body
    if N[0]>0: N=-N
    pt=lambda a,f,n: W+D*a+F*f+N*n
    caps=[]; bones={}  # (A,B,ra,rb,bone)
    caps.append((pt(-.045,0,0),pt(.012,0,0),.036,.030,'H',(1,1.0)))
    for f,r in((-.024,.0145),(-.008,.0155),(.009,.0155),(.025,.0145)): caps.append((pt(.012,f*.8,0),pt(.082,f,.003),r+.001,r-.0015,'H',None))
    caps.append((pt(.02,.024,.008),pt(.05,.034,.016),.017,.014,'H',None))
    for f,l,r in((-.0285,.80,.0088),(-.0095,.95,.0098),(.0095,1.0,.0101),(.0285,.92,.0097)):
        a=pt(.080,f,.003); b=pt(.080+.036*l,f*1.05,.012); c=pt(.080+.058*l,f*1.05,.026); d=pt(.080+.071*l,f*1.03,.043); caps+=[(a,b,r+.0008,r,'F1',None),(b,c,r,r-.0006,'F2',None),(c,d,r-.0006,r-.0017,'F2',None)]
    a=pt(.034,.032,.014); b=pt(.066,.052,.028); c=pt(.092,.054,.040); caps+=[(a,b,.0128,.0112,'T',None),(b,c,.0112,.0092,'T',None)]
    bones={'F1':pt(.080,0,.003),'F2':pt(.114,0,.012),'T':pt(.034,.032,.014)}
    A=np.array([k[0] for k in caps]);B=np.array([k[1] for k in caps]); lo=np.minimum(A,B).min(0)-.045; hi=np.maximum(A,B).max(0)+.045; s=.0023; dim=np.ceil((hi-lo)/s).astype(int); G=np.stack(np.meshgrid(*[np.arange(q) for q in dim],indexing='ij'),-1).reshape(-1,3)*s+lo
    def sd(P,k):
        a,b,ra,rb=caps[k][:4]; d=b-a; t=np.clip((P-a)@d/(d@d),0,1); return np.linalg.norm(P-a-t[:,None]*d,axis=1)-(ra+(rb-ra)*t)
    def smin(a,b,k): h=np.maximum(k-np.abs(a-b),0)/k; return np.minimum(a,b)-h*h*k/4
    f=np.full(len(G),1.)
    palm=None; fing=None
    for k,c in enumerate(caps):
        q=sd(G,k)
        if k<=5: palm=q if palm is None else smin(palm,q,.012)
    chains=[[6+3*i+j for j in range(3)] for i in range(4)]+[[18,19]]
    for ch in chains:
        q=None
        for k in ch: z=sd(G,k); q=z if q is None else smin(q,z,.004)
        palm=smin(palm,q,.007 if ch is not chains[-1] else .012)
    # gauntlet cuff + seams + knuckle guard
    d=(G-W)@D; rr=np.linalg.norm((G-W)-d[:,None]*D,axis=1); cuff=np.maximum(np.abs(d+.028)-.034,rr-(.0455-.16*(d+.03))); cuff=np.maximum(cuff,-(rr-.036)); palm=smin(palm,cuff,.005)
    pn=(G-W)@N; pf=(G-W)@F; kn=np.maximum.reduce([np.abs(d-.074)-.011,np.abs(pf)-.036,np.abs(pn+.0165)-.0045])-.002; palm=smin(palm,kn,.003)
    palm=palm+np.where((d>-.01)&(d<.015),.0009*np.sin(d*900),0)
    vv,tt,_,_=marching_cubes(palm.reshape(dim),0,spacing=(s,)*3); vv=vv+lo; tt=tt[:,::-1] if x>0 else tt
    vv=vv.astype(float); vv2=vv.copy()
    E=edges(tt); deg=np.maximum(np.bincount(E.reshape(-1),minlength=len(vv)),1)
    for _ in range(3):
        a=np.zeros_like(vv2); np.add.at(a,E[:,0],vv2[E[:,1]]); np.add.at(a,E[:,1],vv2[E[:,0]]); vv2=vv2*.5+a/deg[:,None]*.5
    ds=np.stack([sd(vv2,k) for k in range(len(caps))],1); w={'H':0.,'F1':0.,'F2':0.,'T':0.}; e=1/np.maximum(ds+.004,.0012)**3
    W4={b:np.zeros(len(vv2)) for b in w}
    for k,c in enumerate(caps): W4[c[4]]+=e[:,k]
    tot=sum(W4.values()); W4={b:q/tot for b,q in W4.items()}
    dd=(vv2-W)@D; m=dd<.055
    for b in('F1','F2'): W4['H'][m]+=W4[b][m]; W4[b][m]=0
    wrist=np.clip((-dd-.005)/.03,0,1)
    if x<0:
        vv2=vv2*[-1,1,1]; bones={b:p*[-1,1,1] for b,p in bones.items()}
    f=np.cross(vv2[tt[:,1]]-vv2[tt[:,0]],vv2[tt[:,2]]-vv2[tt[:,0]]); 
    if (f*vv2[tt].mean(1)).sum()<0: tt=tt[:,::-1]
    return vv2,tt,W4,wrist,bones
if __name__=='__main__':
    import time; t0=time.time(); v,t,w,wr,b=hand('Left'); print(len(v),len(t),v.min(0),v.max(0),b,time.time()-t0)
