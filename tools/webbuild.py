"""python webbuild.py [stage] [export] [--dev]  ->  build/web (playable folder)
Makes a lighter copy of the project (same scripts, slimmer models, smaller textures) and exports it for browsers."""
import sys,os,shutil,subprocess,re,glob,json
from concurrent.futures import ThreadPoolExecutor
from PIL import Image
H=os.path.dirname(os.path.abspath(__file__)); R=os.path.dirname(H); G=R+'/game'; S=R+'/build/web_src'; O=R+'/build/web'; GD='D:/Programs/Godot/Godot_v4.8-stable_win64_console.exe'
DEV='--dev' in sys.argv; do=[a for a in sys.argv[1:] if a[0]!='-'] or ['stage','bake','export']
TRIS={'wren':62000,'guard':30000,'tallow':26000}; BIG=('Asphalt031','PaintedMetal012','Fabric061','Concrete042A','Tiles138')
def newer(a,b): return not os.path.exists(b) or os.path.getmtime(a)>os.path.getmtime(b)
def stage():
    os.makedirs(S,exist_ok=True); src=''.join(open(f,encoding='utf8').read() for f in glob.glob(G+'/scripts/*.gd'))
    for d in ('scripts','shaders','audio')+(('dev',) if DEV else ()):
        shutil.copytree(f'{G}/{d}',f'{S}/{d}',dirs_exist_ok=True,ignore=shutil.ignore_patterns('*.png','*.jpg','*.gif','*.txt','film','web','*.import','*.log'))
    if not DEV: shutil.rmtree(S+'/dev',ignore_errors=True)
    for f in ('main.tscn','bus.tres'): shutil.copy(f'{G}/{f}',f'{S}/{f}')
    os.makedirs(S+'/assets/models',exist_ok=True); os.makedirs(S+'/assets/tex',exist_ok=True)
    clips=sorted(set(re.findall(r'"([a-z]+2?)"',src)))
    def glb(n):
        a,b=f'{G}/assets/models/{n}.glb',f'{S}/assets/models/{n}.glb'
        if not newer(a,b): return
        if n in TRIS: subprocess.run(['node',H+'/web/slim.mjs',a,b,str(TRIS[n]),','.join(clips)],check=True,stdout=subprocess.DEVNULL)
        else: shutil.copy(a,b)
    def tex(f):
        n=os.path.basename(f); s=n.rsplit('_',1)[0]
        if not re.search(r'"%s"'%s,src) or f.endswith('.import'): return
        b=f'{S}/assets/tex/{n}'
        if newer(f,b):
            m=Image.open(f); k=(1024 if s in BIG else 512)*(1 if not n.endswith('_r.jpg') else .5)/max(m.size)
            if k<1: m=m.resize((int(m.width*k),int(m.height*k)),Image.LANCZOS)
            m.save(b,quality=93)
    with ThreadPoolExecutor(4) as ex: list(ex.map(glb,[os.path.basename(f)[:-4] for f in glob.glob(G+'/assets/models/*.glb')])); list(ex.map(tex,glob.glob(G+'/assets/tex/*')))
    for d in os.listdir(G+'/assets'):
        if d not in('models','tex'): (shutil.copytree if os.path.isdir(f'{G}/assets/{d}') else shutil.copy)(f'{G}/assets/{d}',f'{S}/assets/{d}',**({'dirs_exist_ok':True} if os.path.isdir(f'{G}/assets/{d}') else {}))
    p=open(G+'/project.godot',encoding='utf8').read()
    p=p.replace('renderer/rendering_method="forward_plus"','renderer/rendering_method="gl_compatibility"\nrenderer/rendering_method.web="gl_compatibility"\nlimits/opengl/max_lights_per_object=12\ntextures/vram_compression/import_s3tc_bptc=true\ntextures/vram_compression/import_etc2_astc=false').replace('"Forward Plus"','"GL Compatibility"')
    p=p.replace('positional_shadow/atlas_size=4096','positional_shadow/atlas_size=2048\nlights_and_shadows/positional_shadow/atlas_size.mobile=2048').replace('window/size/mode=3','window/size/mode=0').replace('window/size/viewport_width=1920','window/size/viewport_width=1920').replace("\"compress/mode\": 2","\"compress/mode\": 1,\n\"compress/lossy_quality\": 0.86").replace('anisotropic_filtering_level=3','anisotropic_filtering_level=2')
    open(S+'/project.godot','w',encoding='utf8').write(p)
    open(S+'/export_presets.cfg','w').write(open(H+'/web/export_presets.cfg').read().replace('@OUT@',O+'/index.html'))
    shutil.copy(H+'/web/shell.html',S+'/shell.html')
    subprocess.run([GD,'--headless','--path',S,'--import'],stdout=open(R+'/build/import.log','w'),stderr=subprocess.STDOUT)
def bake():
    if os.path.exists(S+'/bake.res'): os.remove(S+'/bake.res')
    r=subprocess.run([GD,'--path',S,'--resolution','320x180','--','--bake'],capture_output=True,text=True,timeout=80); print([l for l in r.stdout.split('\n') if 'BAKED' in l or 'proxy ' in l],os.path.getsize(S+'/bake.res')//1000,'KB')
def export():
    shutil.rmtree(O,ignore_errors=True); os.makedirs(O)
    r=subprocess.run([GD,'--headless','--path',S,'--export-'+('debug' if '--debug' in sys.argv else 'release'),'Web',O+'/index.html'],capture_output=True,text=True); print('\n'.join(l for l in (r.stdout+r.stderr).split('\n') if 'ERROR' in l or 'rror:' in l)[:1500])
    shutil.copy(R+'/build/shaders.json.gz',O) if os.path.exists(R+'/build/shaders.json.gz') else print('no shader list: run  webbuild.py shaders')
    import gzip; open(O+'/index.wasm.gz','wb').write(gzip.compress(open(O+'/index.wasm','rb').read(),9)); os.remove(O+'/index.wasm')
    t=0
    for f in sorted(os.listdir(O)): s=os.path.getsize(O+'/'+f); t+=s; print(f'{s/1e6:8.2f} MB {f}')
    print(f'{t/1e6:8.2f} MB total')
def shaders():
    """pack the shader dumps in build/dump* (made with DUMP=... browser.cjs) into the warm-up list"""
    import gzip; lines={}; progs=[]; seen=set()
    for f in sorted(glob.glob(R+'/build/dump*/*.json')):
        d=json.load(open(f)); k=(d.get('v'),d.get('f'))
        if None in k or k in seen: continue
        seen.add(k); progs.append([[lines.setdefault(l,len(lines)) for l in t.split('\n')] for t in k])
    first=0; af=R+'/build/adopt.json'
    if os.path.exists(af) and os.path.exists(R+'/build/shaders.json.gz'):   # what each page really used, in order (tools/web/browser.cjs with ADOPT=1)
        o=json.loads(gzip.open(R+'/build/shaders.json.gz').read()); key=lambda m,q:tuple('\n'.join(m['lines'][i] for i in t) for t in q); L2=list(lines); cur={tuple('\n'.join(L2[i] for i in t) for t in q):q for q in progs}
        order=[key(o,o['programs'][i]) for i in json.load(open(af))]; first=len(order); progs=[cur[k] for k in order if k in cur]+[q for k,q in cur.items() if k not in set(order)]; os.remove(af)
    elif os.path.exists(R+'/build/shaders.json.gz'): first=json.loads(gzip.open(R+'/build/shaders.json.gz').read()).get('first',0)
    b=gzip.compress(json.dumps({'first':first,'lines':list(lines),'programs':progs},separators=(',',':')).encode(),9); open(R+'/build/shaders.json.gz','wb').write(b); print(len(progs),'programs, wait for',first,len(b)//1000,'KB')
    if os.path.isdir(O): open(O+'/shaders.json.gz','wb').write(b)
if __name__=='__main__':
    for k in do: globals()[k]()
