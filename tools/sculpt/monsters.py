"""python tools/sculpt/monsters.py OUTDIR [id ...]   sculpts monsters, several at once."""
import sys, time, traceback, importlib
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path
sys.path.insert(0, str(Path(__file__).parent))
RECIPES = {}
for m in ("beasts_quad", "beasts_bug", "beasts_fly", "beasts_biped", "beasts_soft", "beasts_boss", "beasts_mount", "beasts_rim", "beasts_moon"):
    if (Path(__file__).parent / (m + ".py")).exists(): RECIPES.update(importlib.import_module(m).RECIPES)


def one(a):
    from beast import catalog
    t = time.time(); name, out = a
    try: RECIPES[name](catalog()[name]).done("%s/%s.bin" % (out, name))
    except Exception: return name + " FAILED\n" + traceback.format_exc()
    return "%s %.1fs" % (name, time.time() - t)


if __name__ == "__main__":
    out = sys.argv[1]; Path(out).mkdir(parents=True, exist_ok=True)
    with ProcessPoolExecutor(4) as ex:
        for r in ex.map(one, [(n, out) for n in sys.argv[2:] or RECIPES]): print(r, flush=True)
