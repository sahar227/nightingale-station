import os,glob
from PIL import Image
os.makedirs('../game/assets/tex',exist_ok=True)
for d in sorted(os.listdir('raw/tex')):
    if not os.path.isdir('raw/tex/'+d): continue
    for k,s in (('Color','c'),('NormalGL','n'),('Roughness','r')):
        f=glob.glob(f'raw/tex/{d}/*_{k}.jpg')
        if f: Image.open(f[0]).convert('RGB' if s!='r' else 'L').save(f'../game/assets/tex/{d}_{s}.jpg',quality=92)
