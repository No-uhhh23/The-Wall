#!/usr/bin/env python3
"""Makes art/loading/sunscar_mesas_mask.png from the painting (run from the repo root:
python3 tools/loading_masks.py). r: sky, g: sky blurred wide, b: on the four big
mesas, the row their foot stands on. Needs numpy and Pillow."""
import os
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
src=ROOT+'/art/loading/sunscar_mesas.jpg'
im=Image.open(src).convert('RGB')
W,H=1360,765
small=im.resize((W,H))
a=np.asarray(small.filter(ImageFilter.GaussianBlur(1.2))).astype(np.float32)/255
lum=a.mean(2)
g=np.abs(np.diff(lum,axis=0,prepend=lum[:1]))+np.abs(np.diff(lum,axis=1,prepend=lum[:,:1]))
top=np.zeros(W,int)
for x in range(W):
    ys=np.where(g[int(H*0.45):,x]>0.012)[0]
    top[x]=int(H*0.45)+ys[0] if len(ys) else H
p=np.pad(top,3,mode='edge'); top=np.array([int(np.median(p[i:i+7])) for i in range(W)])
yy=np.arange(H)[:,None]
sky=(yy<top[None,:]).astype(np.float32)
# hand-placed rock bodies standing on the plain: (top-left, top-right, bottom-right, bottom-left), base row
bodies=[   # the four big mesas standing on the plain (they throw the shadows)
 [(38,574),(214,574),(250,690),(24,690)],
 [(414,569),(602,569),(636,690),(384,690)],
 [(692,546),(820,546),(856,700),(660,700)],
 [(1064,544),(1204,544),(1240,690),(1030,690)],
]
body=np.zeros((H,W),np.float32); nx=np.full((H,W),0.5,np.float32); base=np.zeros((H,W),np.float32)
for poly in bodies:
    m=Image.new('L',(W,H),0); ImageDraw.Draw(m).polygon(poly,fill=255)
    mm=(np.asarray(m)>127)&(sky<0.5)
    by=max(p[1] for p in poly)
    for y in np.where(mm.any(1))[0]:
        xs=np.where(mm[y])[0]
        x0,x1=xs.min(),xs.max()
        c=(x0+x1)/2; hw=max((x1-x0)/2,1)
        v=np.clip((xs-c)/hw,-1,1)
        nx[y,xs]=0.5+0.5*np.sign(v)*np.abs(v)**0.6
    body[mm]=1; base[mm]=by/H
from PIL import ImageFilter as F
def blur(arr,r):
    return np.asarray(Image.fromarray((arr*255).astype(np.uint8)).filter(F.GaussianBlur(r))).astype(np.float32)/255
skyd=np.asarray(Image.fromarray((sky*255).astype(np.uint8)).filter(F.MaxFilter(5))).astype(np.float32)/255
skyR=blur(skyd,0.8)
skyG=blur(sky,7)
img=np.stack([skyR,skyG,base*body,np.ones_like(base)],-1)
out=Image.fromarray((np.clip(img,0,1)*255).astype(np.uint8),'RGBA').convert('RGB')
out.save(ROOT+'/art/loading/sunscar_mesas_mask.png')
