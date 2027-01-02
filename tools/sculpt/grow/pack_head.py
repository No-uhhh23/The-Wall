import numpy as np, scipy.ndimage as nd, scipy.sparse as sp, sys
from scipy.sparse.csgraph import connected_components as cc
from skimage import measure
G=np.load("/tmp/work/hbG.npz")["G"].astype('f4'); n=256; V,I,_,_=measure.marching_cubes(G,0)
g=[nd.sobel(nd.gaussian_filter(G,.5),i) for i in range(3)]; N=np.stack([nd.map_coordinates(q,V.T,order=1) for q in g],1); N/=np.linalg.norm(N,axis=1)[:,None]+1e-9; c=V/n*2.01-1.005
P,M=c[:,[2,1,0]],N[:,[2,1,0]]; x,y,z=c[:,0],c[:,1],c[:,2]
def part(e):
    l=I[e[I].all(1)]; k,lab=cc(sp.coo_matrix((np.ones(len(l)*2),(np.r_[l[:,0],l[:,1]],np.r_[l[:,1],l[:,2]])),shape=(len(c),)*2)); b=np.bincount(lab[l[:,0]]); l=l[lab[l[:,0]]==b.argmax()]; u,q=np.unique(l,return_inverse=True); return u,q.reshape(-1,3)
ear,EI=part((x>.185)&(y>-.20)&(y<.062+.19*(x-.19))&(z<.38)&(z>-.1)&((x>.25)|(z<.17))&~((x<.23)&(y<-.14)))
ant,AI=part((x>.03)&(y>.10)&((x<.21)|(y>.115+.30*(x-.19))|(x>.62)))
s=(x>-.03)&(z>-.35)&(y<.16)
AV=P[ant]-M[ant]*.007                                  # the shell was thickened to close it: antlers back to their own girth
for name,k,T in (("ear",ear,EI),("antler",ant,AI)): print(name,len(T),P[k].min(0).round(2),P[k].max(0).round(2))
np.savez_compressed("tools/sculpt/grown/stag_head.npz",V=P[s].astype('f2'),N=(M[s]*127).round().astype('i1'),AV=AV.astype('f2'),AI=AI.astype('i4'),EV=P[ear].astype('f2'),EI=EI.astype('i4'))
