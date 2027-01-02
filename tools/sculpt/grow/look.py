"""look.py name_m.npz zmid out.png : cleaned, both halves and the front on a grid; writes name_c.npz"""
import sys; sys.path.insert(0,'/tmp/work')
import numpy as np, view
from scipy.sparse import coo_matrix; from scipy.sparse.csgraph import connected_components as cc
from PIL import Image, ImageDraw
d=np.load(sys.argv[1]); V,I=d["V"].astype(float),d["I"]; n,l=cc(coo_matrix((np.ones(len(I)*2),(np.r_[I[:,0],I[:,1]],np.r_[I[:,1],I[:,2]])),shape=(len(V),)*2)); k=np.bincount(l).argmax(); I=I[l[I[:,0]]==k]; u,J=np.unique(I,return_inverse=True); V,I=V[u],J.reshape(-1,3); N=view.normals(V,I)
a,b,c=V[I[:,0]],V[I[:,1]],V[I[:,2]]
if np.einsum('ij,ij->i',a,np.cross(b,c)).sum()<0: N=-N
np.savez(sys.argv[1].replace("_m","_c"),V=V,N=N,I=I); print(len(V),V.min(0),V.max(0)); z=float(sys.argv[2])
r=np.random.default_rng(0); w=r.dirichlet((1,1,1),(5,len(I))); Q=np.concatenate([V]+[np.einsum('ij,ijk->ik',q,V[I]) for q in w]); M=np.concatenate([N]+[np.einsum('ij,ijk->ik',q,N[I]) for q in w])
W=Image.new("L",(1900,1900)); lo,hi=V.min(0)-.02,V.max(0)+.02
def pic(m,a,b,near,at):
    px=950; im=view.splat(Q[m],M[m],a,b,near=near,px=px,box=(lo,hi)); g=ImageDraw.Draw(im); k=px/max(hi[a]-lo[a],hi[b]-lo[b])
    for t in np.arange(-1,1.01,.1):
        x=(t-lo[a])*k; y=(hi[b]-t)*k
        if 0<x<px: g.line((x,0,x,px),fill=90 if abs(t)>.01 else 200); g.text((x+2,px-14),"%.1f"%t,fill=255)
        if 0<y<px: g.line((0,y,px,y),fill=90 if abs(t)>.01 else 200); g.text((2,y),"%.1f"%t,fill=255)
    W.paste(im,at)
pic(Q[:,2]>z,0,1,1,(0,0)); pic(Q[:,2]<z,0,1,-1,(950,0)); pic(Q[:,0]>-9,2,1,1,(0,950)); pic(Q[:,2]>-9,0,2,1,(950,950)); W.save(sys.argv[3])
