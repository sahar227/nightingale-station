import sys
from PIL import Image
a,b=sys.argv[1:3]; N=sys.argv[3:]; w,h=800,450; S=Image.new('RGB',(w*2,h*len(N)))
for i,n in enumerate(N):
    for j,p in enumerate((a,b)): S.paste(Image.open(f'dev/web/{p}_{n}.png').convert('RGB').resize((w,h)),(j*w,i*h))
S.save('dev/web/cmp.jpg',quality=88)
