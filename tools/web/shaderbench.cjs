// node shaderbench.cjs  -> D3D compile time of single shaders with candidate source edits
const g=require('child_process').execSync('npm root -g').toString().trim(); const pw=require(g+'/playwright/node_modules/playwright-core'); const fs=require('fs');
const L=i=>{const d=JSON.parse(fs.readFileSync('build/shaders/'+String(i).padStart(3,'0')+'.json')); return {v:d.f,f:d.v}};
const add=(o,d)=>({v:o.v.replace(/\n/,'\n'+d+'\n'),f:o.f.replace(/\n/,'\n'+d+'\n')}); const off='#define DISABLE_LIGHT_AREA\n#define DISABLE_LIGHT_OMNI\n#define DISABLE_LIGHT_SPOT\n#define DISABLE_LIGHT_DIRECTIONAL\n';
const lights=(o,n)=>({v:o.v,f:o.f.replace(/#define MAX_FORWARD_LIGHTS \d+u/,'#define MAX_FORWARD_LIGHTS '+n+'u')});
const jobs=[['default 47',L(47)],['default 47 no area',add(L(47),'#define DISABLE_LIGHT_AREA')],['default 47 all off',add(L(47),off)],['real 74 dir+all',L(74)],['real 74 lights 4',lights(L(74),4)],['real 76 add spot',L(76)],['real 86',L(86)],['real 87',L(87)],['shadow 51',L(51)]];
(async()=>{const b=await pw.chromium.launch({channel:'msedge',headless:false}); const p=await b.newPage(); await p.goto('about:blank');
 const run=(set)=>p.evaluate(async set=>{const gl=window.gl||(window.gl=document.createElement('canvas').getContext('webgl2')); const E=gl.getExtension('KHR_parallel_shader_compile'); const t=performance.now(); const ps=set.map(o=>{const p=gl.createProgram(); p.s=[]; for(const [k,s] of [[gl.VERTEX_SHADER,o.v],[gl.FRAGMENT_SHADER,o.f]]){const x=gl.createShader(k); gl.shaderSource(x,s); gl.compileShader(x); gl.attachShader(p,x); p.s.push(x)} gl.linkProgram(p); return p}); const at=[];
   while(at.length<ps.length){for(const p of ps) if(!p.d&&gl.getProgramParameter(p,E.COMPLETION_STATUS_KHR)){p.d=1; at.push(Math.round(performance.now()-t)+(gl.getProgramParameter(p,gl.LINK_STATUS)?'':' FAIL '+gl.getProgramInfoLog(p).slice(0,80)+p.s.map(x=>gl.getShaderInfoLog(x)).join('|').slice(0,300)))} await new Promise(r=>setTimeout(r,20))} return at},set);
 console.log('MAX_FORWARD_LIGHTS',(L(47).f.match(/#define MAX_FORWARD_LIGHTS \d+/)||[])[0]);
 for(const [n,o] of jobs) console.log(n.padEnd(22),(await run([o])).join(' '));
 console.log('6 in parallel',(await run([70,78,82,88,90,96].map(L))).join(' ')); console.log('same 6 again',(await run([70,78,82,88,90,96].map(L))).join(' '));
 await b.close()})();
