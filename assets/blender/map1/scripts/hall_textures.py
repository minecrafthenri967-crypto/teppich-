from PIL import Image,ImageDraw
from pathlib import Path
import math,random
R=Path(__file__).resolve().parents[1]
colors=['#cf4d50','#3897c5','#efb941','#55aa76','#976aba']
for idx,col in enumerate(colors):
 im=Image.new('RGB',(512,256),col);d=ImageDraw.Draw(im)
 for x in [9,20,73,82,173,182,235,246]:
  d.rectangle((x,0,x+3,255),fill='#ffe3a2')
 for y in range(-16,280,32):
  for x in [48,128,208]:
   w=14 if x==128 else 8
   d.polygon([(x-w,y),(x,y-12),(x+w,y),(x,y+12)],fill='#ffdc93')
   d.polygon([(x-4,y),(x,y-5),(x+4,y),(x,y+5)],fill='#725071')
 pts=[]
 for i in range(480):
  a=i*.04;r=7+5.9*a;pts.append((384+r*math.cos(a),128+r*math.sin(a)))
 d.line(pts,fill='#733f43',width=7);d.line([(x+3,y+3) for x,y in pts],fill='#ffd697',width=3)
 im.save(R/f'wool_{idx}.png')
 im=Image.new('RGB',(256,192),col);d=ImageDraw.Draw(im)
 for k in [5,10,19]:d.rectangle((k,k,255-k,191-k),outline='#ffe2ad',width=2)
 for x in range(32,240,24):
  for y in [15,176]:d.polygon([(x-4,y),(x,y-3),(x+4,y),(x,y+3)],fill='#ffe2ad')
 im.save(R/f'helper_{idx}.png') if idx<4 else None
rng=random.Random(44);im=Image.new('RGB',(512,512));d=ImageDraw.Draw(im)
for j in range(16):
 for x in range(-128+(j%3)*42,512,128):
  v=rng.randint(-15,16);c=(202+v,149+v,94+v);y=j*32
  d.rectangle((x,y,x+127,y+31),fill=c,outline='#b28255')
  for k in range(5):
   h=rng.randint(3,28);a=x+rng.randint(2,70)
   d.line([(a,y+h),(a+15,y+h+1),(a+rng.randint(22,52),y+h)],fill=tuple(t-7 for t in c))
im.save(R/'hall_planks.png')
