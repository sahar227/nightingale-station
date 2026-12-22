// node slim.mjs in.glb out.glb <target tris> [keep,clips]   fewer triangles, same rig, normals and wear colours
import {NodeIO} from '@gltf-transform/core'; import {ALL_EXTENSIONS} from '@gltf-transform/extensions'; import {weld,prune,dedup,resample} from '@gltf-transform/functions'; import {MeshoptSimplifier as S} from 'meshoptimizer';
await S.ready; const [,,src,dst,target,keep]=process.argv; const io=new NodeIO().registerExtensions(ALL_EXTENSIONS); const d=await io.read(src); await d.transform(weld());
if(keep) for(const a of d.getRoot().listAnimations()) if(!keep.split(',').includes(a.getName())) a.dispose();
let before=0,after=0; const P=[]; for(const m of d.getRoot().listMeshes()) for(const p of m.listPrimitives()){P.push(p);before+=p.getIndices().getCount()/3}
const ratio=Math.min(1,+target/before);
for(const p of P){
  const ix=new Uint32Array(p.getIndices().getArray()), pos=new Float32Array(p.getAttribute('POSITION').getArray()), n=pos.length/3, nr=p.getAttribute('NORMAL').getArray(), col=p.getAttribute('COLOR_0'); const k=col?col.getElementSize():0, ca=col&&col.getArray(), cs=col?(ca instanceof Float32Array?1:ca instanceof Uint16Array?1/65535:1/255):0;
  const at=new Float32Array(n*6); for(let i=0;i<n;i++){at[i*6]=nr[i*3];at[i*6+1]=nr[i*3+1];at[i*6+2]=nr[i*3+2];for(let c=0;c<3;c++)at[i*6+3+c]=k?ca[i*k+c]*cs:0}
  const goal=Math.max(36,Math.floor(ix.length/3*ratio*(ix.length<6000?2.2:1)))*3; let [r]=S.simplifyWithAttributes(ix,pos,3,at,6,[.35,.35,.35,.08,.08,.08],null,Math.min(goal,ix.length),.05,['LockBorder'].filter(()=>false));
  after+=r.length/3; p.getIndices().setArray(r);
}
await d.transform(prune({keepLeaves:true}),dedup({propertyTypes:['Accessor']}),resample()); 
for(const p of P){ // drop unused vertices
  const ix=p.getIndices().getArray(), n=p.getAttribute('POSITION').getCount(), map=new Int32Array(n).fill(-1); let c=0; for(const i of ix) if(map[i]<0) map[i]=c++;
  for(const s of p.listSemantics()){const a=p.getAttribute(s),e=a.getElementSize(),o=a.getArray(),q=new o.constructor(c*e); for(let i=0;i<n;i++) if(map[i]>=0) for(let j=0;j<e;j++) q[map[i]*e+j]=o[i*e+j]; const b=a.clone().setArray(q); p.setAttribute(s,b)}
  p.setIndices(p.getIndices().clone().setArray(c>65535?new Uint32Array(ix.map(i=>map[i])):new Uint16Array(ix.map(i=>map[i]))));
}
await d.transform(prune()); await io.write(dst,d); console.log(dst.split('/').pop(),before,'->',Math.round(after),'tris');
