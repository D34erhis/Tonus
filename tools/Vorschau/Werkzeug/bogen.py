import sys,glob
from PIL import Image
files=sorted(glob.glob('out/*.png')); want=sys.argv[2:] 
if want: files=[f for f in files if any(w in f for w in want)]
ims=[Image.open(f).convert('RGB') for f in files]
H=max(i.height for i in ims); g=24
W=Image.new('RGB',(sum(i.width+g for i in ims)+g,H+2*g),(128,134,140)); x=g
for i in ims: W.paste(i,(x,g)); x+=i.width+g
W.save(sys.argv[1]); print(W.size)
