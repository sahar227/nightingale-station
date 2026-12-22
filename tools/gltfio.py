import json,struct,numpy as np
CT={5120:np.int8,5121:np.uint8,5122:np.int16,5123:np.uint16,5125:np.uint32,5126:np.float32}
NC={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}
def qmat(q):
    x,y,z,w=q
    return np.array([[1-2*(y*y+z*z),2*(x*y-z*w),2*(x*z+y*w)],[2*(x*y+z*w),1-2*(x*x+z*z),2*(y*z-x*w)],[2*(x*z-y*w),2*(y*z+x*w),1-2*(x*x+y*y)]])
def load(path):
    """returns list of (name, verts, normals, tris) in world space"""
    b=open(path,'rb').read(); jl=struct.unpack('<I',b[12:16])[0]
    g=json.loads(b[20:20+jl]); bn=b[20+jl+8:]
    def acc(i):
        a=g['accessors'][i]; v=g['bufferViews'][a['bufferView']]; t=CT[a['componentType']]; n=NC[a['type']]
        off=v.get('byteOffset',0)+a.get('byteOffset',0); st=v.get('byteStride',0); sz=np.dtype(t).itemsize*n
        if st and st!=sz:
            return np.stack([np.frombuffer(bn,t,n,off+k*st) for k in range(a['count'])])
        r=np.frombuffer(bn,t,a['count']*n,off); return r.reshape(-1,n) if n>1 else r
    out=[]
    def walk(i,M):
        n=g['nodes'][i]; L=np.eye(4)
        if 'matrix' in n: L=np.array(n['matrix']).reshape(4,4).T
        else:
            R=qmat(n.get('rotation',[0,0,0,1]))*np.array(n.get('scale',[1,1,1])); L[:3,:3]=R; L[:3,3]=n.get('translation',[0,0,0])
        W=M@L
        if 'mesh' in n:
            for p in g['meshes'][n['mesh']]['primitives']:
                v=acc(p['attributes']['POSITION']).astype(np.float64)
                nr=acc(p['attributes']['NORMAL']).astype(np.float64) if 'NORMAL' in p['attributes'] else np.zeros_like(v)
                t=acc(p['indices']).reshape(-1,3).astype(np.int64) if 'indices' in p else np.arange(len(v)).reshape(-1,3)
                v=v@W[:3,:3].T+W[:3,3]; nr=nr@np.linalg.inv(W[:3,:3]); nr/=np.maximum(np.linalg.norm(nr,axis=1,keepdims=True),1e-9)
                if np.linalg.det(W[:3,:3])<0: t=t[:,::-1]
                out.append((n.get('name') or g['meshes'][n['mesh']].get('name'),v,nr,t))
        for c in n.get('children',[]): walk(c,W)
    for r in g['scenes'][g.get('scene',0)]['nodes']: walk(r,np.eye(4))
    return out
class Writer:
    def __init__(s):
        s.g={'asset':{'version':'2.0'},'scene':0,'scenes':[{'nodes':[]}],'nodes':[],'meshes':[],'accessors':[],'bufferViews':[],'materials':[],'skins':[],'animations':[]}; s.b=bytearray(); s.m={}
    def acc(s,a,typ,target=None,mm=False):
        a=np.ascontiguousarray(a); 
        while len(s.b)%4: s.b.append(0)
        v={'buffer':0,'byteOffset':len(s.b),'byteLength':a.nbytes}
        if target: v['target']=target
        s.b+=a.tobytes(); s.g['bufferViews'].append(v)
        ct={np.dtype(np.float32):5126,np.dtype(np.uint32):5125,np.dtype(np.uint16):5123}[a.dtype]
        d={'bufferView':len(s.g['bufferViews'])-1,'componentType':ct,'count':len(a),'type':typ}
        if mm: d['min']=np.atleast_1d(a.min(0)).astype(float).tolist(); d['max']=np.atleast_1d(a.max(0)).astype(float).tolist()
        s.g['accessors'].append(d); return len(s.g['accessors'])-1
    def mat(s,n):
        if n not in s.m: s.m[n]=len(s.g['materials']); s.g['materials'].append({'name':n,'pbrMetallicRoughness':{}})
        return s.m[n]
    def node(s,**k): s.g['nodes'].append(k); return len(s.g['nodes'])-1
    def prim(s,v,n,uv,t,mat,j=None,w=None,c=None):
        at={'POSITION':s.acc(v.astype(np.float32),'VEC3',34962,True),'NORMAL':s.acc(n.astype(np.float32),'VEC3',34962),'TEXCOORD_0':s.acc(uv.astype(np.float32),'VEC2',34962)}
        if c is not None: at['COLOR_0']=s.acc(c.astype(np.float32),'VEC4',34962)
        if j is not None: at['JOINTS_0']=s.acc(j.astype(np.uint16),'VEC4',34962); at['WEIGHTS_0']=s.acc(w.astype(np.float32),'VEC4',34962)
        return {'attributes':at,'indices':s.acc(t.astype(np.uint32).reshape(-1),'SCALAR',34963),'material':s.mat(mat)}
    def save(s,path):
        g={k:v for k,v in s.g.items() if v!=[]}; g['buffers']=[{'byteLength':len(s.b)}]
        while len(s.b)%4: s.b.append(0)
        j=json.dumps(g).encode(); j+=b' '*(-len(j)%4)
        open(path,'wb').write(struct.pack('<4sII',b'glTF',2,28+len(j)+len(s.b))+struct.pack('<I4s',len(j),b'JSON')+j+struct.pack('<I4s',len(s.b),b'BIN\0')+bytes(s.b))
def boxuv(v,n,t,sc=1.0):
    """split verts by dominant face axis; metre-scaled UVs"""
    fn=np.cross(v[t[:,1]]-v[t[:,0]],v[t[:,2]]-v[t[:,0]]); ax=np.abs(fn).argmax(1)
    key=t*3+ax[:,None]; u,inv=np.unique(key.reshape(-1),return_inverse=True); o=u//3; a=u%3
    V=v[o]; uv=np.where((a==0)[:,None],np.stack([V[:,2],-V[:,1]],1),np.where((a==1)[:,None],np.stack([V[:,0],V[:,2]],1),np.stack([V[:,0],-V[:,1]],1)))
    return V,n[o],uv*sc,inv.reshape(-1,3),o
