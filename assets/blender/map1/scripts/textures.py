from pathlib import Path
from PIL import Image, ImageDraw, ImageChops
import math, random
R=Path(__file__).resolve().parents[1]
red,cream,navy,gold,leaf='#ad3440','#ffe2a1','#264f78','#e6a242','#5b8469'
im=Image.new('RGB',(1024,768),red)
d=ImageDraw.Draw(im)
def rect(k,c): d.rectangle((k,k,1023-k,767-k),fill=c)
def star(x,y,r,n,c,ratio=.67,angle=0):
    pts=[]
    for i in range(2*n):
        a=angle+i*math.pi/n
        s=r*(ratio if i%2 else 1)
        pts.append((x+s*math.cos(a),y+s*math.sin(a)))
    d.polygon(pts,fill=c)
def flower(x,y,r,c):
    star(x,y,r,8,c,.64)
    star(x,y,r*.54,4,cream,.60)
    d.ellipse((x-r*.14,y-r*.14,x+r*.14,y+r*.14),fill=gold)
for k,c in [(4,gold),(8,navy),(13,cream),(71,gold),(77,navy),(83,cream),(88,red)]:rect(k,c)
for y in [42,725]:
    for j,x in enumerate(range(42,1000,47)):
        flower(x,y,22 if j%2==0 else 13,red if j%4==0 else navy)
for x in [42,981]:
    for j,y in enumerate(range(91,710,49)):flower(x,y,19 if j%2 else 12,navy if j%2 else leaf)
for sx in [-1,1]:
 for sy in [-1,1]:
    def p(x,y):return (512+sx*x,384+sy*y)
    for dx,dy,col in [(0,0,gold),(9,9,navy),(26,26,cream)]:
        d.polygon([p(423,295),p(423,113+dy),p(394,139+dy),p(391,164+dy),p(355+dx,166+dy),p(338+dx,202+dy),p(307+dx,202+dy),p(299+dx,235+dy),p(258+dx,244+dy),p(219+dx,295)],fill=col)
    flower(*p(377,254),28,red)
    for x,y in [(96,203),(196,155),(248,73),(331,81),(195,255),(43,255)]:
        X,Y=p(x,y)
        d.line([p(x-24,y-36),p(x-12,y-11),p(x,y),p(x+15,y+25)],fill=gold,width=3)
        star(*p(x-17,y-18),9,4,leaf,.35)
        flower(X,Y,16,cream)
for x in [177,847]:flower(x,384,32,gold)
for r,c in [(169,gold),(159,navy),(127,cream),(107,gold),(96,navy),(76,cream)]:star(512,384,r,8,c,.68)
flower(512,384,52,red)
for j in range(8):
 a=j*math.pi/4
 flower(512+113*math.cos(a),384+113*math.sin(a),12,gold)
im.save(R/'rug_clean.png')
rng=random.Random(925)
def noise(w,h):
 return Image.frombytes('L',(w,h),bytes(rng.randrange(256) for _ in range(w*h))).resize(im.size,Image.Resampling.BICUBIC)
n=Image.blend(noise(13,10),noise(81,62),.40)
n=Image.blend(n,noise(512,384),.18)
from PIL import ImageOps
mud=ImageOps.colorize(n,'#302820','#887562')
mud.putalpha(n.point(lambda v: 246-int(v*.055)))
mud.save(R/'rug_dirt.png')
