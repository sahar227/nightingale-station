from gltfio import *
W=Writer(); G={}
for f in('raw/props1.glb','raw/props2.glb','raw/props3.glb'):
    for name,v,n,t in load(f):
        a=name.split('__'); a[0]=a[0].replace('container2','container').replace('crate2','crate'); G.setdefault(a[0],{}).setdefault(a[1],[]).append((v,n,t))
for p,ms in G.items():
    pr=[]
    for m,L in ms.items():
        A=[boxuv(*x)[:4] for x in L]; o=np.cumsum([0]+[len(a[0]) for a in A])
        pr.append(W.prim(*[np.concatenate([a[k] for a in A]) for k in range(3)],np.concatenate([a[3]+o[k] for k,a in enumerate(A)]),m,c=np.tile([1,1,1,.5],(o[-1],1))))
    W.g['meshes'].append({'name':p,'primitives':pr}); W.g['scenes'][0]['nodes'].append(W.node(name=p,mesh=len(W.g['meshes'])-1))
    v=np.concatenate([x[0] for L in ms.values() for x in L])
W.save('../game/assets/models/props.glb')
