import sys,time,torch,numpy as np,math
sys.path[:0]=["/tmp/tsg/TripoSG-main","/tmp/d33"]
from PIL import Image
W="/tmp/tsgw"; img,out,seed,steps,tok=sys.argv[1],sys.argv[2],int(sys.argv[3]),int(sys.argv[4]),int(sys.argv[5])
torch.set_num_threads(4)
from transformers import Dinov2Model
mean,std=torch.tensor([.485,.456,.406]).view(3,1,1),torch.tensor([.229,.224,.225]).view(3,1,1)
im=Image.open(img).convert("RGB").resize((256,256),Image.BICUBIC).crop((16,16,240,240)); x=((torch.from_numpy(np.array(im)).permute(2,0,1).float()/255-mean)/std)[None]
import json; print(json.load(open(W+"/feature_extractor_dinov2/preprocessor_config.json")))
with torch.no_grad():
    e=Dinov2Model.from_pretrained(W+"/image_encoder_dinov2").eval()(x).last_hidden_state; print("img",e.shape,flush=True)
    from triposg.models.transformers import TripoSGDiTModel
    from triposg.schedulers import RectifiedFlowScheduler
    d=TripoSGDiTModel.from_pretrained(W+"/transformer",torch_dtype=torch.float32).eval(); sch=RectifiedFlowScheduler.from_pretrained(W+"/scheduler"); sch.set_timesteps(steps)
    c=torch.cat([torch.zeros_like(e),e]); z=torch.randn(1,tok,d.config.in_channels,generator=torch.Generator().manual_seed(seed))
    for i,t in enumerate(sch.timesteps):
        t0=time.time(); n=d(torch.cat([z]*2),t.expand(2),encoder_hidden_states=c,return_dict=False)[0]; u,g=n.chunk(2); z=sch.step(u+7.*(g-u),t,z,return_dict=False)[0]; print(i,round(time.time()-t0,1),flush=True)
        torch.save(z,out+".pt")
