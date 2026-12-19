# Packs bark (Poly Haven, CC0) and generated leaf textures into the nature arrays.
# Usage: python pack_nature.py <polyhaven dl dir> <generated dir> <out dir>
import sys, os
from PIL import Image, ImageChops
dl, gen, out = sys.argv[1:4]
N = 1024
alb = Image.new("RGBA", (N, N * 4)); nrm = Image.new("RGBA", (N, N * 4))
def stretch(h):
    lo, hi = h.getextrema()
    return h.point(lambda v: int((v - lo) * 255 / max(hi - lo, 1)))
for i, d in enumerate(["bark_brown_02", "pine_bark"]):
    f = lambda m: [os.path.join(dl, d, m + e) for e in (".jpg", ".png") if os.path.exists(os.path.join(dl, d, m + e))][0]
    a = Image.open(f("Diffuse")).convert("RGB").resize((N, N), Image.LANCZOS)
    h = stretch(Image.open(f("Displacement")).convert("L").resize((N, N), Image.LANCZOS))
    n = Image.open(f("nor_gl")).convert("RGB").resize((N, N), Image.LANCZOS)
    r = Image.open(f("Rough")).convert("L").resize((N, N), Image.LANCZOS)
    alb.paste(Image.merge("RGBA", (*a.split(), h)), (0, i * N))
    nr, ng, _ = n.split()
    nrm.paste(Image.merge("RGBA", (nr, ng, r, Image.new("L", (N, N), 255))), (0, i * N))
for i, name in enumerate(["broadleaf", "needles"], start=2):
    a = Image.open(f"{gen}/{name}_albedo.png").convert("RGB")
    h = Image.open(f"{gen}/{name}_height.png").convert("L")
    ao = h.point(lambda v: int(255 * (0.45 + 0.55 * v / 255)))
    a = Image.merge("RGB", [ImageChops.multiply(c, ao) for c in a.split()])
    n = Image.open(f"{gen}/{name}_normal.png").convert("RGB")
    r = Image.open(f"{gen}/{name}_rough.png").convert("L")
    alb.paste(Image.merge("RGBA", (*a.split(), h)), (0, i * N))
    nr, ng, _ = n.split()
    nrm.paste(Image.merge("RGBA", (nr, ng, r, Image.new("L", (N, N), 255))), (0, i * N))
os.makedirs(out, exist_ok=True)
alb.save(os.path.join(out, "nature_albedo_height.webp"), quality=94, method=4, exact=True)
nrm.save(os.path.join(out, "nature_normal_rough.webp"), quality=94, method=4, exact=True)
print("ok")
