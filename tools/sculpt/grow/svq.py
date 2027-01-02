"""svq.py umbrel: the sculpted skin only, as a quick picture /tmp/work/sk.png (side, front, head side, head front)."""
import sys,time,numpy as np; sys.path[:0]=["/home/user/the-wall/tools/sculpt","/tmp/work"]
import beasts_mount as B,beast,view
from PIL import Image
n=sys.argv[1]; old=beast.Beast.sculpt; A=np.array
def sc(s,*a):
    t=time.time(); old(s,*a); print("sculpt",round(time.time()-t),len(s.P),len(s.I)); P,N,I=s.P,s.N,s.I; np.savez("/tmp/work/sk.npz",V=P,N=N,I=I,o=s.open)
    r=np.random.default_rng(0); w=r.dirichlet((1,1,1),(14,len(I))); Q=np.concatenate([P]+[np.einsum('ij,ijk->ik',k,P[I]) for k in w]); M=np.concatenate([N]+[np.einsum('ij,ijk->ik',k,N[I]) for k in w]); W=Image.new("L",(1800,1800))
    W.paste(view.splat(Q,M,2,1,near=1,box=(A([0,-.05,-.95]),A([0,1.6,1.25]))),(0,0)); W.paste(view.splat(Q,M,0,1,near=1),(900,0)); h=A(s.H(.05,0)); b=(h-.27,h+.27); W.paste(view.splat(Q,M,2,1,near=1,box=b),(0,900)); c=(A([-.27,h[1]-.27,0]),A([.27,h[1]+.27,0])); W.paste(view.splat(Q,M,0,1,near=1,box=c),(900,900)); W.save("/tmp/work/sk.png"); raise SystemExit
beast.Beast.sculpt=sc; B.RECIPES[n](beast.catalog()[n])
