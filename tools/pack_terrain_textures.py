import sys, os
# Packs downloaded CC0 texture sets into the two terrain texture arrays.
# Usage: python tools/pack_terrain_textures.py <download dir> art/textures/terrain
# Each set is <dir>/<name>/{Diffuse,nor_gl,Rough,Displacement}.(jpg|png) (Poly Haven 1k);
# Grass004 is the ambientCG 1K-JPG zip unpacked. Saves PNG; convert to WebP (quality 94,
# exact alpha) to keep the repo small.
from PIL import Image
src, out = sys.argv[1], sys.argv[2]
LAYERS = ["Grass004","forest_leaves_02","snow_02","gravelly_sand","brown_mud_leaves_01","burned_ground_01",
          "dry_ground_01","rocky_terrain_02","coast_sand_01","forrest_ground_01",
          "rock_face_03","cliff_side","rock_wall_02","dark_rock","marble_cliff_05"]
N = 1024
def find(d, m):
    if d == "Grass004":
        p = {"Diffuse":"Color","nor_gl":"NormalGL","Rough":"Roughness","Displacement":"Displacement"}[m]
        return os.path.join(src, d, "Grass004_1K-JPG_%s.jpg" % p)
    for ext in ("jpg","png"):
        p = os.path.join(src, d, "%s.%s" % (m, ext))
        if os.path.exists(p): return p
    raise FileNotFoundError(d+m)
alb = Image.new("RGBA", (N, N*len(LAYERS)))
nrm = Image.new("RGBA", (N, N*len(LAYERS)))
for i, d in enumerate(LAYERS):
    a = Image.open(find(d,"Diffuse")).convert("RGB").resize((N,N), Image.LANCZOS)
    h = Image.open(find(d,"Displacement")).convert("L").resize((N,N), Image.LANCZOS)
    # stretch height to full 0..1 range per layer for height blending
    lo, hi = h.getextrema(); 
    if hi > lo: h = h.point(lambda v: int((v-lo)*255/(hi-lo)))
    n = Image.open(find(d,"nor_gl")).convert("RGB").resize((N,N), Image.LANCZOS)
    r = Image.open(find(d,"Rough")).convert("L").resize((N,N), Image.LANCZOS)
    nr, ng, _ = n.split()
    alb.paste(Image.merge("RGBA", (*a.split(), h)), (0, i*N))
    nrm.paste(Image.merge("RGBA", (nr, ng, r, Image.new("L",(N,N),255))), (0, i*N))
    print(i, d)
os.makedirs(out, exist_ok=True)
alb.save(os.path.join(out, "terrain_albedo_height.png"), optimize=True)
nrm.save(os.path.join(out, "terrain_normal_rough.png"), optimize=True)
