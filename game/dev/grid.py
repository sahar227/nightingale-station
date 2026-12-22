import sys
from PIL import Image
I=[Image.open(f'dev/s_{f}.png').convert('RGB') for f in sys.argv[1:]]; w=960; h=540; S=Image.new('RGB',(w*2,h*((len(I)+1)//2)))
for i,m in enumerate(I): S.paste(m.resize((w,h)),((i%2)*w,(i//2)*h))
S.save('dev/g.jpg',quality=90)
