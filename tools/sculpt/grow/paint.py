import sys, time, torch, os
from diffusers import StableDiffusionXLPipeline, UNet2DConditionModel, AutoencoderKL, EulerDiscreteScheduler
from safetensors.torch import load_file
S={
"pony":"vast emerald green rolling hills at golden sunrise, wildflower meadow, ancient mossy standing stones, a silver river winding through the valley, gigantic blue mountains, sunbeams through clouds",
"courser":"colossal vertical rock wall towering miles high into the clouds, narrow switchback paths carved into it, tiny lanterns, thin waterfalls falling, pink and gold sunset light, flocks of birds, misty abyss",
"ram":"majestic jagged highland peaks above a sea of clouds, natural stone arches, dramatic storm clearing, shafts of sunlight, alpine grass and heather, distant snowy summits",
"destrier":"ruined black iron fortress on a burning battlefield at dusk, torn crimson war banners, glowing embers in the air, smoke, giant spiked gates, blood orange sky, dramatic",
"swiftfang":"ancient snowy pine forest at night under a huge full moon, green aurora borealis, frozen river, mist between giant trees, silver blue light",
"cragback":"immense frozen canyon of blue glacier ice, towering ice cliffs, gigantic frozen waterfalls, turquoise crevasses, sharp frost peaks, cold sunlight glittering",
"starfire":"mirror still lake at night reflecting the brilliant milky way, shooting stars, violet and blue nebula, silhouettes of pale luminous trees, glowing starlight on water",
"griffin":"enormous floating islands in the sky with waterfalls pouring into endless clouds, ancient white stone ruins, brilliant sun rays, towering cumulus clouds, blue sky",
"drake":"erupting volcano at night, rivers of glowing molten lava, black basalt spires, lightning in the ash cloud, sparks, fiery orange glow, apocalyptic",
"tideray":"ghostly drowned city in a deep teal sky ocean, giant glowing jellyfish lanterns floating, coral towers, shafts of light from the surface above, luminous plankton",
"umbrel":"ring of huge black monoliths under a total solar eclipse, indigo and purple night sky full of stars, violet mist, glowing corona, mysterious and dark",
"hoarking":"frozen mountaintop court, colossal pillars of ice and ancient snow covered throne ruins, pale pink sunrise, glittering snow in the air, endless white peaks below",
"azkar":"red desert canyon at blood red sunset, colossal sandstone mesas and arches, gigantic ancient skeleton half buried in dunes, blowing sand, huge setting sun",
"aldervane":"enormous autumn valley of giant golden and crimson maple trees, thundering waterfalls, mist, god rays, red leaves drifting in the wind, warm golden light",
}
TAIL=", empty flat rocky ledge in the foreground, epic fantasy matte painting, highly detailed, cinematic lighting, sweeping vista, masterpiece"
NEG="people, animal, creature, character, text, watermark, frame, blurry, lowres, signature"
if __name__=="__main__":
    out,seeds=sys.argv[1],[int(x) for x in sys.argv[2].split(",")]; ids=sys.argv[3].split(",") if len(sys.argv)>3 else list(S)
    steps=8; W,H=1344,768; dt=torch.float32; os.makedirs(out,exist_ok=True)
    p=StableDiffusionXLPipeline.from_pretrained("/tmp/sdxl",unet=None,vae=None,torch_dtype=torch.float32,variant="fp16")
    with torch.no_grad(): E={k:p.encode_prompt(S[k]+TAIL,do_classifier_free_guidance=False,device="cpu",num_images_per_prompt=1) for k in ids}
    del p; import gc; gc.collect()
    from accelerate import init_empty_weights; from safetensors import safe_open
    with init_empty_weights(): u=UNet2DConditionModel.from_config(UNet2DConditionModel.load_config("/tmp/sdxl/unet"))
    with safe_open("/tmp/sdl/sdxl_lightning_8step_unet.safetensors","pt") as sf:
        for n in sf.keys():
            m,a=n.rsplit(".",1); setattr(u.get_submodule(m),a,torch.nn.Parameter(sf.get_tensor(n).to(dt if 'norm' in n or n.startswith(('conv_out','time_','add_')) or 'time_emb' in n else torch.float16),requires_grad=False))
    def pre(m,a):
        m._w=(m.weight.data, None if m.bias is None else m.bias.data); m.weight.data=m._w[0].float()
        if m.bias is not None: m.bias.data=m._w[1].float()
    def post(m,a,o): m.weight.data=m._w[0]; m.bias is not None and setattr(m.bias,'data',m._w[1])
    for m in u.modules():
        if isinstance(m,(torch.nn.Linear,torch.nn.Conv2d)) and m.weight.dtype==torch.float16: m.register_forward_pre_hook(pre); m.register_forward_hook(post)
    u.eval(); print("unet in",flush=True)
    v=AutoencoderKL.from_pretrained("/tmp/sdvae",torch_dtype=torch.float32); v.enable_slicing(); v.enable_tiling()
    sch=EulerDiscreteScheduler.from_pretrained("/tmp/sdxl/scheduler",timestep_spacing="trailing")
    ids_t=torch.tensor([[H,W,0,0,H,W]],dtype=dt)
    for sd in seeds:
        for k in ids:
            f=f"{out}/{k}_{sd}.png"
            if os.path.exists(f): continue
            t0=time.time(); sch.set_timesteps(steps); g=torch.Generator().manual_seed(sd); x=torch.randn(1,4,H//8,W//8,generator=g)*sch.init_noise_sigma; pe,_,pp,_=E[k]
            with torch.no_grad():
                for t in sch.timesteps:
                    n=u(sch.scale_model_input(x,t),t,encoder_hidden_states=pe,added_cond_kwargs={"text_embeds":pp,"time_ids":ids_t}).sample; x=sch.step(n,t,x).prev_sample
                im=v.decode(x/v.config.scaling_factor).sample[0]
            from PIL import Image; import numpy as np
            Image.fromarray(((im.clamp(-1,1)+1)*127.5).byte().permute(1,2,0).numpy()).save(f); print(k,sd,round(time.time()-t0),"s",flush=True)
