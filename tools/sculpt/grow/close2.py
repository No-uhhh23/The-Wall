"""close2.py in.npz out.npz [x0 solid from here, level behind it, level before it]: a bust that came out as a thin shell, looking along +x, made even, closed and filled. Writes the field G and the skin out_c.npz."""
import numpy as np,scipy.ndimage as nd,itertools,sys
from skimage import measure
F=np.load(sys.argv[1])["F"].astype('f4'); x0=float(sys.argv[3]) if len(sys.argv)>3 else .55; n=F.shape[0]-1; F=np.minimum(F,F[:,:,::-1]); print("out",np.percentile(F[F>0],[1,5,50,95]),"in",np.percentile(F[F<0],[5,50]))
F=nd.gaussian_filter(F,.55); xx=np.arange(n+1)/n*2.01-1.005; top=float(sys.argv[4]) if len(sys.argv)>4 else 5.; low=float(sys.argv[5]) if len(sys.argv)>5 else .8; dl=top-(top-low)*np.clip((xx-x0)/.12,0,1); F=F-dl[:,None,None]; S=F<0
Sc=nd.distance_transform_edt(~S[::2,::2,::2])<=3.2; m=Sc.shape[0]; votes=np.zeros(Sc.shape,'f4')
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
G=np.where(nd.binary_erosion(T,iterations=2),-8.,F); G=np.where(~T,np.maximum(G,.5),G); G=nd.gaussian_filter(G.clip(-6,6),.7)
V,I,_,_=measure.marching_cubes(G,0); np.savez(sys.argv[2],G=G.astype('f2')); np.savez(sys.argv[2].replace(".npz","_m.npz"),V=(V/n*2.01-1.005).astype('f4'),I=I); print(len(V))
