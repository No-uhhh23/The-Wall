# Growing an animal's body from a picture

Everything runs on a plain processor, free: SDXL-Lightning paints (openrail++), TripoSG shapes (MIT, code and weights). Not used, on purpose: RMBG-1.4
(non-commercial) and TripoSG's "flash" decoder (its own licence). Paths point to /tmp: models in /tmp/sdxl, /tmp/sdl, /tmp/sdvae, /tmp/tsgw (VAST-AI/TripoSG),
code in /tmp/tsg, diffusers 0.33.1 in /tmp/d33 (newer ones lack what TripoSG imports). Downloads need HF_HUB_DISABLE_XET=1 in the cloud.

1. `paint.py`: one animal, side on, legs apart, plain grey ground (6 minutes). Cut it out onto pure white, also between the legs; fill 90% of the square.
2. `shape.py picture out seed 30 2048` (20 minutes, 8 GB): run nothing else beside it.
3. `decode.py out.pt out 256` (5 minutes). `view.py out_m.npz picture.png` shows it.
4. The head again from a portrait with antlers and neck left ON (a picture cut off at the neck gives a hollow shell). Busts come out as thin shells anyway:
   `close_head.py` closes them, `pack_head.py` takes antlers and ears off as meshes of their own.
5. `../grown.py` puts the skin on our joints (`Bones`: our joint beside the grown one), `starfire()` in `../steeds.py` is the pattern.
6. Beasts on all fours: `cut2.py` clears backdrop left between legs (give it seed points), `look.py` cleans a decoded mesh and draws it on a grid to read joints from,
   `close2.py` closes a thin-shelled bust, `svq.py beast` draws a quick picture of the sculpt without the game.
