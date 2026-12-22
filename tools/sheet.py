import glob,os
from PIL import Image,ImageDraw
d=sorted(x for x in os.listdir('raw/tex') if os.path.isdir('raw/tex/'+x))
W=7;im=Image.new('RGB',(W*200,(len(d)+W-1)//W*215))
dr=ImageDraw.Draw(im)
for i,n in enumerate(d):
    f=glob.glob(f'raw/tex/{n}/*_Color.jpg')
    if f: im.paste(Image.open(f[0]).convert('RGB').resize((200,200)),(i%W*200,i//W*215))
    dr.text((i%W*200+3,i//W*215+201),n,fill='white')
im.save('raw/sheet.jpg')
print(os.listdir('raw/tex/'+d[0]))
