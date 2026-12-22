from PIL import Image,ImageDraw
import sys
out=sys.argv[1]; fs=sys.argv[2:]
for p in range(0,len(fs),4):
    im=Image.new('RGB',(2000,1126))
    for i,f in enumerate(fs[p:p+4]):
        a=Image.open(f'clear_{f}.png').convert('RGB').resize((1000,563)); ImageDraw.Draw(a).text((380,5),f,fill='yellow'); im.paste(a,(i%2*1000,i//2*563))
    im.save(f'clear_{out}{p//4}.jpg',quality=88)
