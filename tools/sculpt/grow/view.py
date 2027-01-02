import sys,numpy as np
from PIL import Image
def splat(V,N,a,b,sa=1,sb=1,px=900,box=None,near=1):
    c=3-a-b; d=V[:,c]*near; lo=box[0] if box else V.min(0)-.02; hi=box[1] if box else V.max(0)+.02; k=px/max(hi[a]-lo[a],hi[b]-lo[b]); u=((V[:,a]-lo[a])*k).astype(int); v=((hi[b]-V[:,b])*k).astype(int)
    if sa<0: u=px-1-u
    im=np.zeros((px,px)); z=np.full((px,px),-9.); L=np.zeros(3); L[c]=near*.6; L[b]=.6; L[a]=.45; s=np.clip(N@(L/np.linalg.norm(L)),0,1)*.85+.15; m=(u>=0)&(v>=0)&(u<px-1)&(v<px-1)&((N[:,c]*near)>-.1); o=np.argsort(d)
    o=o[m[o]]
    for dx in (0,1):
        for dy in (0,1): 
            np.maximum.at(z,(v[o]+dy,u[o]+dx),d[o])
    for dx in (0,1):
        for dy in (0,1):
            q=o[d[o]>z[v[o]+dy,u[o]+dx]-.01]; im[v[q]+dy,u[q]+dx]=s[q]
    return Image.fromarray((im*255).astype('u1'))
def normals(V,I):
    n=np.cross(V[I[:,1]]-V[I[:,0]],V[I[:,2]]-V[I[:,0]]); N=np.zeros_like(V); 
    for j in range(3): np.add.at(N,I[:,j],n)
    return N/(np.linalg.norm(N,axis=1)[:,None]+1e-12)
if __name__=="__main__":
    d=np.load(sys.argv[1]); V,I=d["V"],d["I"]; N=normals(V,I); q=(V*50).round(); 
    # outward?
    if (N*(V-V.mean(0))).sum()<0: N=-N
    W=Image.new("L",(1800,1800))
    W.paste(splat(V,N,2,1,near=1),(0,0)); W.paste(splat(V,N,2,1,near=-1),(900,0)); W.paste(splat(V,N,0,1,near=1),(0,900)); W.paste(splat(V,N,0,2,near=1),(900,900)); W.save(sys.argv[2])
