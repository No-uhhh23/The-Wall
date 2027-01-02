import numpy as np,scipy.ndimage as nd
from skimage import measure
import view
from PIL import Image
F=np.load("hb.npz")["F"].astype('f4'); n=256; F=np.minimum(F,F[::-1]); print(np.percentile(F[(F<0)],[5,50,95]),np.percentile(F[(F>0)&(F<11)],[5,50,95])); F=nd.gaussian_filter(F,.55); zz=np.arange(n+1)/n*2.01-1.005; dl=5-4.2*np.clip((zz-.52)/.14,0,1); F=F-dl[None,None]+5.; S=F<5.
Sc=nd.distance_transform_edt(~S[::2,::2,::2])<=3.2; m=Sc.shape[0]; votes=np.zeros(Sc.shape,'f4')
import itertools
for d in itertools.product((-1,0,1),repeat=3):
    if d==(0,0,0): continue
    ax=[k for k in range(3) if d[k]]; a=ax[0]; H=np.zeros_like(Sc); order=range(m) if d[a]>0 else range(m-1,-1,-1); prev=None
    for t in order:
        cur=np.take(Sc,t,axis=a)
        if prev is not None:
            q=prev
            for k in ax[1:]:
                kk=k-(k>a); q=np.roll(q,d[k],axis=kk); sl=[slice(None)]*2; sl[kk]=0 if d[k]>0 else -1; q=q.copy(); q[tuple(sl)]=False
            cur=cur|q
        ix=[slice(None)]*3; ix[a]=t; H[tuple(ix)]=cur; prev=cur
    votes+=H
In=votes>=20; In=nd.binary_opening(In,iterations=2)|Sc; er=nd.distance_transform_edt(np.pad(nd.binary_fill_holes(In),4))[4:-4,4:-4,4:-4]>3.6
T=nd.zoom(er.astype('f4'),[a/b for a,b in zip(S.shape,er.shape)],order=1)>.5; T=T|S; T=nd.binary_closing(T,iterations=3)|T
l,k=nd.label(T); T=l==1+np.bincount(l.ravel())[1:].argmax()
G=np.where(nd.binary_erosion(T,iterations=1)&~nd.binary_dilation(~T&True,iterations=1),-8.,F-5.); G=nd.gaussian_filter(G.clip(-6,6),.7)
V,I,N,_=measure.marching_cubes(G,0); N=view.normals(V,I); c=V/n*2.01-1.005
if (N*(c-c.mean(0))).sum()<0: N=-N
np.savez("hbf.npz",V=c.astype('f4'),N=N.astype('f4'),I=I); print(len(c))
f=np.array([0,0,1.]); f/=np.linalg.norm(f); s=np.array([f[2],0,-f[0]]); R=np.stack([s,[0,1,0],f]); Q=c@R.T; M=N@R.T
w=np.random.default_rng(0).dirichlet((1,1,1),(5,len(I))); q=np.concatenate([Q]+[np.einsum('ij,ijk->ik',k,Q[I]) for k in w]); m=np.concatenate([M]+[np.einsum('ij,ijk->ik',k,M[I]) for k in w])
W=Image.new("L",(1800,900)); lo,hi=np.array([-.3,-.75,.2]),np.array([.3,.05,1.]); W.paste(view.splat(q,m,2,1,near=1,box=(lo,hi)),(0,0)); W.paste(view.splat(q,m,0,1,near=1,box=(lo,hi)),(900,0)); np.savez_compressed('hbG.npz',G=G.astype('f2'));W.save("vf.png")
