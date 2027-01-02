import sys,types,time,torch,numpy as np
sys.path[:0]=["/tmp/tsg/TripoSG-main","/tmp/d33"]; m=types.ModuleType("torch_cluster"); m.fps=None; sys.modules["torch_cluster"]=m
from triposg.models.autoencoders import TripoSGVAEModel
import scipy.ndimage as nd
from skimage import measure
inp,out,top=sys.argv[1],sys.argv[2],int(sys.argv[3]); torch.set_num_threads(4); B=1.005
v=TripoSGVAEModel.from_pretrained("/tmp/tsgw/vae",torch_dtype=torch.float32).eval(); z=torch.load(inp).float()
@torch.no_grad()
def f(p): t=time.time(); o=v.decode(z,sampled_points=torch.from_numpy(p.astype('f4'))[None],num_chunks=20000).sample[0,:,0].numpy(); print(len(p),round(time.time()-t),"s",flush=True); return o
n=128; ax=np.linspace(-B,B,n+1); G=np.stack(np.meshgrid(ax,ax,ax,indexing="ij"),-1).reshape(-1,3); F=f(G).reshape(n+1,n+1,n+1)
while n<top:
    F=nd.zoom(F,(2*n+1)/(n+1),order=1,grid_mode=False); n*=2
    S=F>0; e=nd.binary_dilation(S,iterations=2 if n<300 else 1)&~nd.binary_erosion(S,iterations=2 if n<300 else 1); i=np.argwhere(e); ax=np.linspace(-B,B,n+1); F[e]=f(ax[i])
np.savez_compressed(out+".npz",F=F.astype('f2'))
V,I,N,_=measure.marching_cubes(F,0); V=V/n*2*B-B
np.savez(out+"_m.npz",V=V.astype('f4'),I=I.astype('i4')); print("mesh",len(V),len(I),V.min(0),V.max(0))
