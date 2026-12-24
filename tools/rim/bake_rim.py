#!/usr/bin/env python3
"""The shape of the world: a rough circle on the tip of one huge mountain (Noah, Dec 23 2026).

  python3 tools/rim/bake_rim.py <folder>     (made by tools/rim/dump_land.gd)

Writes scripts/beyond/beyond_rim.bin: everything outside the two hand-filled squares of
BeyondWorldGen, and the strip along their edges where they pass into it. BeyondRim (beyond_rim.gd)
reads it. Needs numpy, scipy and pillow; about 20 s.

All positions are world metres (x, z; north is -z). To change the outline, edit:
  west, east   the shores of the old land's sides, south to north; the capes run on to the rim
  isl          islands [x, z, radius]
  rs           metres inside the rim (its circle: middle 0, -2048, radius 4790, torn by noise)
  wr           how wide the land along the rim is before the lakes begin
  falls        rivers that leave a lake and go over the rim [from x, z, to x, z]
  the spines   mountain ranges; volc is the Cinder Horn
To join another square of land on later: put it in BeyondWorldGen as the north was, open the outline
towards it here (rs is any distance field, it need not be a circle), widen the window below if it
does not fit, bake. The window travels in the file, so nothing else knows its size.
The pictures Noah approved: project files world-borders/new-map-shape-2.jpg.
"""
import struct, sys, zlib
import numpy as np
from scipy import ndimage as nd
from PIL import Image, ImageDraw
S=5.0; X0,X1,Z0,Z1=-5700,5700,-7800,3500
W=int((X1-X0)/S); H=int((Z1-Z0)/S)
x=(np.arange(W)+.5)*S+X0; z=(np.arange(H)+.5)*S+Z0
X,Z=np.meshgrid(x,z); X=X.astype('f4');Z=Z.astype('f4')
rng=np.random.default_rng(7)
def noise(scale,oct=4,seed=0):
    r=np.random.default_rng(seed); out=np.zeros((H,W),'f4'); a=1.;t=0
    for o in range(oct):
        s=scale/2**o/S; g=r.standard_normal((int(H/s)+5,int(W/s)+5)).astype('f4')
        yy=np.arange(H)/s+1; xx=np.arange(W)/s+1
        g=nd.map_coordinates(g,np.meshgrid(yy,xx,indexing='ij'),order=2,mode='nearest').astype('f4')
        out+=a*g; t+=a*a; a*=.5
    return out/np.sqrt(t)
ss=lambda a,b,v:(lambda t:t*t*(3-2*t))(np.clip((v-a)/(b-a),0,1))
west=[(-4700,2300),(-4250,1900),(-3600,1500),(-2800,1330),(-2150,1130),(-1830,820),(-1800,420),(-2080,130),(-2700,130),(-3300,330),(-4000,150),(-4650,-250),(-4550,-700),(-3900,-960),(-3350,-820),(-2700,-1010),(-2150,-1080),(-1820,-1330),(-1850,-1680),(-2300,-1880),(-3000,-1930),(-3900,-2000),(-4900,-1950),(-4950,-2600),(-3900,-2560),(-3300,-2660),(-2500,-2560),(-1900,-2800),(-1810,-3150),(-2050,-3480),(-2650,-3700),(-2850,-4080),(-2380,-4260),(-2500,-4620),(-1980,-4830),(-1850,-5180),(-1500,-5500)]
east=[(1500,-5600),(1870,-5380),(2350,-5200),(3050,-5000),(3700,-4560),(3520,-4130),(2850,-3960),(2300,-3650),(1880,-3420),(1810,-2980),(2050,-2620),(2650,-2480),(3700,-2560),(4900,-2560),(4900,-2020),(3700,-2080),(2700,-1960),(2050,-1860),(1810,-1500),(1790,-950),(2080,-560),(2650,-420),(3400,-480),(4150,-60),(4250,560),(3600,980),(2850,900),(2200,960),(1830,1180),(1900,1480),(2500,1560),(3300,1500),(4000,1780),(4600,2300)]
def cat(p,n=24):
    p=np.array(p,float); q=np.vstack([p[0],p,p[-1]]); o=[]
    for i in range(1,len(q)-2):
        a,b,c,d=q[i-1:i+3]
        for t in np.linspace(0,1,n,endpoint=False):
            o.append(.5*(2*b+(c-a)*t+(2*a-5*b+4*c-d)*t*t+(3*b-a-3*c+d)*t**3))
    return o
px=lambda p:((p[0]-X0)/S,(p[1]-Z0)/S)
m=Image.new('L',(W,H)); d=ImageDraw.Draw(m); d.polygon([px(p) for p in cat(west)+cat(east)],fill=255)
isl=[(-2650,560,150),(-2330,760,70),(-3300,900,95),(-2400,-1450,85),(-3500,-1420,120),(-2750,-3150,120),(-3500,-3700,130),(-3150,-4550,80),(-2450,-5450,110),(-2150,-5900,60),(2350,-1300,120),(2750,-1000,75),(3500,-1450,140),(2500,-3000,130),(2950,-3250,70),(3600,-3150,90),(2400,-5750,110),(2450,1230,85),(500,-6400,110),(-900,-6420,80)]
for a,b,r in isl:
    n=11; an=np.arange(n)/n*2*np.pi; rr=r*rng.uniform(.65,1.3,n)
    d.polygon([px((a+c*1.2*k,b+s*k)) for c,s,k in zip(np.cos(an),np.sin(an),rr)],fill=255)
M=np.array(m)>0
sd=(nd.distance_transform_edt(M)-nd.distance_transform_edt(~M))*S
sd=nd.gaussian_filter(sd,7)
fj=1-np.abs(noise(520,4,41)); sd+=noise(620,6,1)*118+noise(150,4,2)*26-np.clip(fj-.72,0,1)*430*ss(0,-1,-np.abs(X)/1e4+.17)
rr0=np.hypot(X,(Z+2048)); rs=4790-rr0+noise(1100,3,51)*150+noise(330,5,52)*75-np.clip(1-np.abs(noise(420,4,53))-.8,0,1)*650*ss(1900,1500,Z)
wr=np.clip(400+noise(900,3,54)*190+noise(200,3,55)*45,170,900)
falls=[(-2450,640,-4700,1050),(-3300,-1500,-5100,-1300),(-3300,-3300,-4950,-3800),(-1500,-6000,-2300,-6950),(1300,-6050,1650,-7100),(3300,-3100,5100,-3350),(3300,-1200,5200,-950),(3000,1230,4300,1560)]
im_=Image.new('L',(W,H),255); d_=ImageDraw.Draw(im_)
for a,b,c,e in falls:
    q=[(a+(c-a)*t+130*np.sin(t*7+a),b+(e-b)*t+110*np.sin(t*6+b)) for t in np.linspace(0,1,30)]
    d_.line([px(p) for p in q],fill=0,width=2)
fd=nd.distance_transform_edt(np.array(im_)>0)*S; river=46-fd
ringland=wr-rs
sd=np.maximum(sd,ringland); sd=np.where((Z<1960),np.minimum(sd,np.where(rs<wr+60,-river,1e9)),sd)
n1=noise(700,5,3); n2=noise(220,5,4); rid=1-np.abs(noise(520,5,5)); rid=np.clip(rid,0,1)
def spine(pts,wd):
    im=Image.new('L',(W,H),255); ImageDraw.Draw(im).line([px(p) for p in cat(pts,8)],fill=0,width=2)
    return np.exp(-(nd.distance_transform_edt(np.array(im)>0)*S/wd)**2)
mt=np.zeros((H,W),'f4')
for p,wd,a in [([(-4800,2150),(-3700,1850),(-2300,1750)],380,1),([(4700,2150),(3600,1880),(2300,1860)],330,1),
 ([(-1700,-2250),(-2500,-2230),(-3700,-2300),(-4600,-2280)],330,1),([(1750,-2250),(2300,-2220),(3000,-2280),(4600,-2290)],250,.85),
 ([(-1900,-3800),(-2600,-3900)],190,.45),([(-2100,-4500),(-2350,-4500)],150,.4),
 ([(-3500,-550),(-2300,-350),(-1800,-480)],240,.5)]: mt=np.maximum(mt,spine(p,wd)*a)
rv=np.hypot(X-3250,Z-230); volc=430*np.exp(-(rv/430)**1.25)-190*np.exp(-(rv/115)**4)
out=np.where(sd>0,np.minimum(1+sd*.09,24)+(n1*7+n2*5)*ss(0,250,sd),sd*.075)
out=out+ss(-10,170,sd)*(mt*(250+330*rid+60*n2)+volc*(1+.12*n2))
out=np.where((sd>0)&(out<1),1+sd*.01,out)
hi=ss(-.35,.9,noise(1300,2,56)); crest=np.exp(-((rs-190)/170)**2)
out=out+ss(0,120,sd)*crest*(30+hi*(190+230*rid))*ss(0,220,fd)*ss(700,1500,np.hypot(X,Z-2400))

# --- from the approved picture to the game ------------------------------------------------
# Outside the rim: sheer at first, then ribs and gullies going down into the cloud.
rib=1-np.abs(noise(300,5,57)); rib2=1-np.abs(noise(900,3,58)); dn=np.maximum(-rs,0)
steep=2.5-1.35*np.clip(rib*.6+rib2*.5,0,1.15)*ss(70,190,dn)
steep=np.where(fd<110,np.maximum(steep,2.6),steep)
h=np.where(rs>0,out,np.maximum(out,0)*ss(220,0,dn)-dn*steep-70*ss(0,30,dn))
h=np.where((rs>-40)&(fd<46),np.minimum(h,-3.),h)
# How much of it counts inside the squares: all of it at their edges, nothing 400 m in.
wob=n1*30; ax=np.abs(X)
w=np.where(Z>-5350,ss(1650,1800,ax+wob),ss(1700,2000,ax))
w=np.maximum(w,ss(-5950,-6100,Z)); w=np.maximum(w,ss(-5350,-5450,Z)*ss(wr+90,wr,rs))
w=nd.gaussian_filter(w,5); w=np.where((Z<-6124)|(ax>2028),1,w)
# Which region each spot belongs to: the nearest one of the old land, but for the new capes.
bi=np.fromfile(sys.argv[1]+'/biome.bin','u1').reshape(2049,1025)
xa=np.abs(X+n2*50); xa=np.where(xa>1660,np.clip(3320-xa,900,None),xa)
ci=np.clip((np.sign(X)*xa+2048)/4,0,1024); cj=np.clip((np.clip(Z+n2*56,-5700,1900)+6144)/4,0,2048)
B=bi[cj.astype(int),ci.astype(int)]
VALE,WOOD,FROST,BAD,MIRE,ASH,SHIM,HIGH,EVER,SALT,NIGHT,SHORE=range(12)
bz=Z+n2*70; W_=X<0; away=ax+n2*60>1900
B=np.where(W_&(bz>1000)&away,HIGH,B); B=np.where(~W_&(bz>1220)&away,HIGH,B)
B=np.where(W_&(bz<330)&(bz>-1050)&(ax+n2*40>1750),FROST,B)
B=np.where(W_&(bz<-1050)&(bz>-1900)&away,WOOD,B)
B=np.where((bz<-1900)&(bz>-2500)&away,FROST,B)
B=np.where(W_&(bz<-2500)&(bz>-3450)&away,EVER,B)
B=np.where(W_&(bz<-3450)&(bz>-4800)&away,NIGHT,B)
B=np.where(~W_&(bz<-3800)&(bz>-5080)&(ax>1650),BAD,B)
B=np.where(~W_&(bz<-2560)&(bz>-3800)&away,SALT,B)
B=np.where(~W_&(bz<-700)&(bz>-1900)&away,MIRE,B); B=np.where((B==MIRE)&(h>9)&away,VALE,B)
B=np.where(~W_&(bz<1050)&(bz>-640)&away,ASH,B)
B=np.where((bz<-5080)&(away|(Z<-5450)),SHORE,B); B=np.where((bz<-4800)&W_&away,SHORE,B)
print('land %.1f km2, water %.1f km2'%(((rs>0)&(h>0)).sum()*S*S/1e6,((rs>0)&(h<=0)).sum()*S*S/1e6))
# Samples 16 m apart. Godot enlarges them four times (cubic, native), which puts its first sample
# 6 m before the first one here: so these stand 6 m further on than the window's corner.
STEP=16; WX0,WZ0,WX1,WZ1=-5632,-7680,5632,2560
gx=np.arange(WX0,WX1,STEP)+6.; gz=np.arange(WZ0,WZ1,STEP)+6.
c=np.meshgrid((gz-Z0)/S-.5,(gx-X0)/S-.5,indexing='ij')
def at(a,blur=1.2): return nd.map_coordinates(nd.gaussian_filter(a.astype('f4'),blur),c,order=1,mode='nearest')
h16=at(h)
# Low ground gets the hills of its region; shores, mountains and the rim keep the drawn shape.
rel=np.fromfile(sys.argv[1]+'/relief.bin','<f4').reshape(len(gz),len(gx),12)
tundra=(gx[None,:]<-1500)&(gz[:,None]>-1300)&(gz[:,None]<600)      # the Pale Reach lies low and open, no second Frostpeaks
fade=ss(-1650,-2500,gx)[None,:]*tundra; f=rel[...,FROST]; rel[...,FROST]=f+fade*(np.where(f>26,26+(f-26)*.28,f)-f)
one=np.stack([at(B==k,7) for k in range(12)],-1); rel=(rel*one).sum(-1)/one.sum(-1)
rel=np.maximum(rel,3+.12*np.minimum(h16,30)); t=ss(3,15,h16)*ss(120,60,h16)*ss(60,260,at(rs))
h16=np.where((at(rs)>0)&(h16>3),h16+(rel-h16)*t,h16)
H16=np.clip((h16+1500)*24,0,65535).astype('<u2')
w8=np.clip(np.round(at(w,.5)*255),0,255).astype('u1')
r16=np.clip(at(rs)*4+32768,0,65535).astype('<u2')
b8=B[np.clip(np.round(c[0]).astype(int),0,H-1),np.clip(np.round(c[1]).astype(int),0,W-1)].astype('u1')
raw=H16.tobytes()+r16.tobytes()+w8.tobytes()+b8.tobytes()
lips=[]
for a,b,c_,e in falls:      # where each river goes over: [x, z, direction x, z]
    q=np.array([(a+(c_-a)*t+130*np.sin(t*7+a),b+(e-b)*t+110*np.sin(t*6+b)) for t in np.linspace(0,1,400)])
    v=nd.map_coordinates(rs,[(q[:,1]-Z0)/S-.5,(q[:,0]-X0)/S-.5],order=1,mode='nearest')
    k=int(np.argmax((v<0)&(np.arange(400)>60))); d=q[min(k+6,399)]-q[max(k-6,0)]; d=d/np.hypot(*d); lips+=[*q[k],*d]
open('scripts/beyond/beyond_rim.bin','wb').write(struct.pack('<6i',WX0,WZ0,len(gx),len(gz),STEP,len(raw))+struct.pack('<i',len(falls))+np.array(lips,'<f4').tobytes()+zlib.compress(raw,9))
