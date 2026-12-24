#!/usr/bin/env python3
"""Works out the ways through the land beyond, so nobody is ever walled in.

  python3 tools/bake_beyond_passes.py [path to the Godot program]
  ... --trails  after baking the trails: eases the ground where one of them is
                still too steep to climb. Bake the trails again afterwards.
  ... --mend    keeps the ways there are and adds what a local change to the
                ground (a castle moved, say) needs. Bake the trails afterwards.
  ... --check   changes nothing, only reports whether the land is open

Run it after changing BeyondWorldGen's formulas, BeyondTravel.SPAWNS or
BeyondLandmarks.SITES (then bump BeyondWorldGen.VERSION and re-bake the trails).

 1. Joins every arrival point and landmark by the easiest ground; the first
    area gets a road to each of the next ones (FIRST_ROADS).
 2. Looks for traps (ground you can drop into but not walk out of) and heights
    with no way up. Each gets its own way, until none is left.
 3. Runs the game's own generator and repeats 2 on what it really made, since
    arrival points and landmarks shift a little with the ground.

A way is a line of [x, z, height] no steeper than GRADE. The game cuts them
into the heights itself (BeyondWorldGen.carved, mirrored by carve()).
Needs numpy and scipy."""
import json, os, struct, subprocess, sys, tempfile, zlib
import numpy as np
from scipy import ndimage
from scipy.sparse import coo_matrix, csr_matrix
from scipy.sparse.csgraph import dijkstra, breadth_first_order

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "scripts/beyond/beyond_passes.json")
TRAILS = os.path.join(ROOT, "scripts/beyond/beyond_trails_baked.json")
RIM = os.path.join(ROOT, "scripts/beyond/beyond_rim.bin")
SPACING, HALF, NORTH = 4.0, 2048.0, 6144.0   # as in beyond_world_gen.gd
with open(RIM, "rb") as _f: _b = _f.read()
WX, WZ, _w, _h, _st, _raw, _falls = struct.unpack("<7i", _b[:28])     # the window round the whole world (beyond_rim.gd)
SIZE, ROWS = _w * 4 + 1, _h * 4 + 1          # looked at every 4 m
_low = np.frombuffer(zlib.decompress(_b[28 + _falls * 16:]), "<u2", _w * _h, _w * _h * 2).reshape(_h, _w)
INSIDE = np.kron((_low.astype("f4") - 32768) / 4, np.ones((4, 4), "f4"))   # metres inside the rim, one a 4 m cell
BED, REACH = 6.0, 64.0
GRADE = 0.36                    # steepest a way runs (20 degrees)
WALK = np.tan(np.radians(40))   # ground counted as walkable (the real limit is 52)
TRAP = 640.0                    # smallest trap worth a way out (m2)
PLATEAU = 3000.0                # smallest height worth a way up (m2)
FIRST = "glasswind_steppe"
FIRST_ROADS = ["stonehorn_rise", "frostpeak_ledge", "verdant_gate", "Beacon of Aster", "cinder_hollow"]
N, NZ = (SIZE - 1) // 2, (ROWS - 1) // 2      # route grid, 8 m


def world(godot, raw):
    d = tempfile.mkdtemp()
    subprocess.run([godot, "--headless", "--path", ROOT, "--script", "res://tools/bake_beyond_passes.gd",
                    "--", d] + (["--raw"] if raw else []), stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=180)
    r = np.fromfile(d + "/rim.bin", "<f4").reshape(ROWS // 2 + 1, SIZE // 2 + 1)
    h = np.empty((ROWS, SIZE), "f4")            # as the ground between its samples really lies
    h[::2, ::2] = r; h[1::2, ::2] = (r[1:] + r[:-1]) / 2
    h[:, 1::2] = (h[:, :-1:2] + h[:, 2::2]) / 2
    i, j = int((-HALF - WX) / 4), int((-NORTH - WZ) / 4)
    h[j:j + 2049, i:i + 1025] = np.fromfile(d + "/heights.bin", "<f4").reshape(2049, 1025)
    p = json.load(open(d + "/places.json"))
    return h, {**p["arrivals"], **p["sites"]}, list(p["arrivals"])


OUTSIDE = np.ones((ROWS, SIZE), bool)      # of the two squares
_i, _j = int((-HALF - WX) / SPACING), int((-NORTH - WZ) / SPACING)
OUTSIDE[_j:_j + int((NORTH + HALF) / SPACING) + 1, _i:_i + int(HALF * 2 / SPACING) + 1] = False


def carve(h, lines):
    """Same as BeyondWorldGen.carved."""
    close = np.full(h.shape, np.inf); wsum = np.zeros(h.shape); lev = np.zeros(h.shape)
    r = int(REACH / SPACING)
    for line in lines:
        for x, z, y in line:
            ci, cj = int(round((x - WX) / SPACING)), int(round((z - WZ) / SPACING))
            i0, i1, j0, j1 = max(ci - r, 0), min(ci + r, SIZE - 1), max(cj - r, 0), min(cj + r, ROWS - 1)
            dx = np.arange(i0, i1 + 1) * SPACING + WX - x
            dz = np.arange(j0, j1 + 1) * SPACING + WZ - z
            d2 = dx[None, :] ** 2 + dz[:, None] ** 2
            on = d2 <= REACH * REACH
            w = np.where(on, 1.0 / (d2 + 9.0) ** 2, 0.0)
            s = np.s_[j0:j1 + 1, i0:i1 + 1]
            close[s] = np.minimum(close[s], np.where(on, d2, np.inf)); wsum[s] += w; lev[s] += w * y
    hit = np.isfinite(close)
    d = np.maximum(np.sqrt(close[hit]) - BED, 0.0)
    bank = 0.55 * d + 0.03 * d * d
    f = lev[hit] / wsum[hit]
    out = h.astype(np.float64).copy()
    was = out[hit]; new = np.clip(was, f - bank, f + bank)
    t = np.clip((-1.5 - was) / 3.5, 0, 1); t = t * t * (3 - 2 * t)      # the round lakes are swum: no causeways
    new = np.where(OUTSIDE[hit] & (f < 3) & (new > was), new + (was - new) * t, new)
    out[hit] = new
    return as_drawn(out)


def as_drawn(h):
    """Outside the two squares the game keeps a height every 8 m only, and draws straight between them."""
    up = np.empty_like(h)
    up[::2, ::2] = h[::2, ::2]
    up[::2, 1::2] = (h[::2, :-1:2] + h[::2, 2::2]) / 2
    up[1::2] = (up[:-1:2] + up[2::2]) / 2
    i, j = int((-HALF - WX) / SPACING), int((-NORTH - WZ) / SPACING)
    s = np.s_[j:j + int((NORTH + HALF) / SPACING) + 1, i:i + int(HALF * 2 / SPACING) + 1]
    up[s] = h[s]
    return up


def faces(h):
    """Steepest slope of each 4 m cell and its mean height."""
    a, b, c, d = h[:-1, :-1], h[:-1, 1:], h[1:, :-1], h[1:, 1:]
    return np.maximum(np.hypot(b - a, c - a), np.hypot(d - c, d - b)) / SPACING, (a + b + c + d) / 4


def crags(places, x, z):
    """True where an arrival's arch stands: a horseshoe of rock, open to the
    front (local -z), that no way can go through (beyond_arch.gd)."""
    out = np.zeros(np.broadcast(x, z).shape, bool)
    for p in places.values():
        if len(p) < 3: continue
        dx, dz = x - p[0], z - p[1]; c, s = np.cos(p[2]), np.sin(p[2])
        lx, lz = dx * c - dz * s, dx * s + dz * c
        out |= ((lx / 36) ** 2 + ((lz - 14) / 32) ** 2 < 1) & ~((np.abs(lx) < 8) & (lz < 5))
    return out


def cell4(p):
    return int((p[1] - WZ) / SPACING), int((p[0] - WX) / SPACING)


def survey(h, places):
    """Walkable ground in one piece (the biggest), and the pieces that need a
    way in or out: traps you can drop into from the open ground, however small
    (TRAP), and plateaus too big to be scenery (PLATEAU)."""
    f, m = faces(h)
    c, v = np.arange(SIZE - 1) * SPACING + WX + 2, np.arange(ROWS - 1) * SPACING + WZ + 2
    rock = crags(places, c[None, :], v[:, None])
    ok = ((f < WALK) | (m < -0.8)) & ~rock & (INSIDE > 4)     # deep enough to swim; past the rim there is only the fall
    lab, k = ndimage.label(ok)
    area = np.bincount(lab.ravel(), minlength=k + 1) * SPACING * SPACING; area[0] = 0
    main = area.argmax()
    n = ok.size; idx = np.arange(n).reshape(ok.shape)
    src, dst = [], []
    for dz, dx in ((0, 1), (1, 0)):
        A = np.s_[:ok.shape[0] - dz, :ok.shape[1] - dx]; B = np.s_[dz:, dx:]
        ia, ib, both = idx[A].ravel(), idx[B].ravel(), (ok[A] & ok[B]).ravel()
        down = (m[B] < m[A]).ravel(); up = (m[A] < m[B]).ravel()   # sliding and dropping
        src += [ia[both | down], ib[both | up]]; dst += [ib[both | down], ia[both | up]]
    src, dst = np.concatenate(src), np.concatenate(dst)
    g = csr_matrix((np.ones(len(src), "i1"), (src, dst)), shape=(n, n))
    fwd = np.zeros(n, bool)
    fwd[breadth_first_order(g, idx[lab == main][0], return_predecessors=False)] = True
    fallen = np.zeros(k + 1, bool); fallen[np.unique(lab[fwd.reshape(ok.shape)])] = True
    land = (INSIDE > 230) & (v[:, None] < HALF - 90)
    land &= np.abs(v[:, None] + HALF) > 230        # the Hushback crest
    inland = np.bincount(lab.ravel(), (land & ok).ravel(), minlength=k + 1) * 16
    bad = [(i, area[i]) for i in np.argsort(-area) if i and i != main
           and ((fallen[i] and area[i] >= TRAP) or inland[i] >= PLATEAU)]
    return lab, bad, lab == main


def graph(h, places):
    """Route grid: cost of every 8 m step, dearest where the ground would need cutting."""
    g = h[1:-1:2, 1:-1:2][:NZ, :N]
    lo = ndimage.minimum_filter(h, 3)[1:-1:2, 1:-1:2][:NZ, :N]
    idx = np.arange(NZ * N).reshape(NZ, N)
    keep = np.ones((NZ, N)); keep[:6] = keep[-14:] = 30; keep[:, :6] = keep[:, -6:] = 30
    keep = keep * np.where(lo < -0.6, 3.0, 1.0)      # swimming is no road
    c, v = np.arange(N) * 8 + 4 + WX, np.arange(NZ) * 8 + 4 + WZ
    keep = np.where(INSIDE[::2, ::2] < 40, 60.0, keep)
    keep = np.where(crags(places, c[None, :], v[:, None]), 60.0, keep)
    I, J, C = [], [], []
    for dz, dx in ((0, 1), (1, 0), (1, 1), (1, -1), (1, 2), (2, 1), (1, -2), (2, -1)):
        x0, x1 = max(0, -dx), N - max(0, dx)
        A = np.s_[:NZ - dz, x0:x1]; B = np.s_[dz:, x0 + dx:x1 + dx]
        ln = 8.0 * np.hypot(dx, dz); gr = np.abs(g[A] - g[B]) / ln
        c = ln * (1 + 3 * gr + 14 * np.maximum(gr - 0.33, 0) + 25 * np.maximum(gr - 0.33, 0) ** 2) * (keep[A] + keep[B]) / 2
        I += [idx[A].ravel(), idx[B].ravel()]; J += [idx[B].ravel(), idx[A].ravel()]; C += [c.ravel()] * 2
    return coo_matrix((np.concatenate(C), (np.concatenate(I), np.concatenate(J))), shape=(NZ * N, NZ * N)).tocsr()


def node(p):
    return min(max(int((p[1] - WZ) / 8), 1), NZ - 2) * N + min(max(int((p[0] - WX) / 8), 1), N - 2)


def way(h, pred, end):
    """Route -> [[x, z, height]] at most GRADE steep, half cut and half fill."""
    path = [end]
    while pred[path[-1]] >= 0:
        path.append(pred[path[-1]])
    q = np.array([[(n % N) * 8 + 4 + WX, (n // N) * 8 + 4 + WZ] for n in path[::-1]], float)
    if len(q) < 2: return []
    for _ in range(3):
        q[1:-1] = q[1:-1] * .5 + (q[:-2] + q[2:]) * .25
    return graded(q, h)


def graded(q, h):
    s = np.r_[0, np.cumsum(np.hypot(*np.diff(q, axis=0).T))]
    t = np.linspace(0, s[-1], max(2, int(round(s[-1] / 5)) + 1))
    x, z = np.interp(t, s, q[:, 0]), np.interp(t, s, q[:, 1])
    y = ndimage.map_coordinates(h, [(z - WZ) / SPACING, (x - WX) / SPACING], order=1)
    dist = np.abs(t[:, None] - t[None, :]) * GRADE
    prof = ((y[None, :] + dist).min(1) + (y[None, :] - dist).max(1)) / 2
    return np.c_[x, z, prof]


def trim(line, h, steep=0.6):
    """Only the stretches that need work: the rest of the land stays as it is."""
    f, _ = faces(h)
    f = ndimage.maximum_filter(f, 3)
    k = [f[min(max(cell4(p)[0], 0), ROWS - 2), min(max(cell4(p)[1], 0), SIZE - 2)] > steep for p in line]
    y = ndimage.map_coordinates(h, [(line[:, 1] - WZ) / SPACING, (line[:, 0] - WX) / SPACING], order=1)
    k = ndimage.binary_dilation(np.array(k) | ((steep < 1) & (np.abs(y - line[:, 2]) > 0.6)), iterations=3 if steep < 1 else 8)
    lab, n = ndimage.label(k)
    return [line[lab == i] for i in range(1, n + 1) if (lab == i).sum() > 1]


def report(h, places, arrivals):
    lab, bad, main = survey(h, places)
    far = []
    for n, p in places.items():
        z, x = cell4(p)
        r = 1 if n in arrivals else 3   # castles stand on their own footing: look around them
        if not main[max(z - r, 0):z + r + 1, max(x - r, 0):x + r + 1].any(): far.append(n)
    n = (main.sum(1) * 16 / 1e6)[:int((-HALF - WZ) / 4)].sum()
    print("  open %.2f km2 (%.2f of it north of the mountains), cut off: %s, walled in: %d (%.3f km2)" % (main.sum() * 16 / 1e6, n, ", ".join(far) or "none", len(bad), sum(a for _, a in bad) / 1e6), flush=True)
    return lab, bad, main, far


def roads(raw, places):
    names = list(places); lines = []; h = raw
    pairs = [(FIRST, b) for b in FIRST_ROADS]
    D = dijkstra(graph(raw, places), indices=[node(places[n]) for n in names])[:, [node(places[n]) for n in names]]
    k = len(names); G = np.zeros((k, k))     # 0 = not joined
    for a, b in pairs:
        i, j = names.index(a), names.index(b); G[i, j] = G[j, i] = D[i, j]
    order = sorted((D[i, j], i, j) for i in range(k) for j in range(i))
    for spare in (False, True):        # spanning tree, then short cuts for long ways round
        for d, i, j in order:
            now = dijkstra(G, indices=i)[j]
            if (not np.isfinite(now)) if not spare else (d < 2200 and now > 2.0 * d):
                G[i, j] = G[j, i] = d; pairs.append((names[i], names[j]))
    for a, b in pairs:
        _, pred = dijkstra(graph(h, places), indices=node(places[a]), return_predecessors=True)
        new = trim(way(h, pred, node(places[b])), h)
        lines += new; h = carve(h, new)
    print("%d roads, %d cuts" % (len(pairs), len(lines)))
    return lines


def open_up(raw, lines, places, arrivals):
    """Adds ways to `lines` until nothing is walled in."""
    for rnd in range(9):
        h = carve(raw, lines)          # all at once, as the game does it
        lab, bad, main, far = report(h, places, arrivals)
        if not bad and not far: break
        big = ndimage.binary_erosion(main, iterations=2)
        zz, xx = np.nonzero(big[:NZ * 2:2, :N * 2:2])
        dd, pred, _ = dijkstra(graph(h, places), indices=zz * N + xx, return_predecessors=True, min_only=True)
        ends = [node(places[n]) for n in far]
        box = ndimage.find_objects(lab)
        for i, _ in bad:
            sl = box[i - 1]; inside = ndimage.distance_transform_edt(np.pad(lab[sl] == i, 1))[1:-1, 1:-1]
            z, x = np.nonzero(inside >= min(inside.max(), 3)); z = z + sl[0].start; x = x + sl[1].start
            c = np.clip(z // 2, 1, NZ - 2) * N + np.clip(x // 2, 1, N - 2)
            ends.append(c[np.argmin(dd[c])])
        lines = lines + [ln for ln in (way(h, pred, e) for e in ends) if len(ln)]
    return lines


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    godot = args[0] if args else "godot"
    if "--check" in sys.argv:
        h, places, arrivals = world(godot, False)
        lab, bad, _, far = report(h, places, arrivals)
        for i, a in bad[:20]:
            z, x = ndimage.center_of_mass(lab == i); print("  %d m2 near %d, %d" % (a, x * 4 + WX, z * 4 + WZ))
        sys.exit(1 if far or bad else 0)
    raw, places, arrivals = world(godot, True)
    raw = raw.astype(np.float64)
    if "--trails" in sys.argv:
        with open(OUT) as f: lines = json.load(f)
        with open(TRAILS) as f: edges = json.load(f)["edges"]
        h = carve(raw, lines); n = len(lines)
        for e in edges:
            q = np.array(e["p"], float).reshape(-1, 2) / 10
            if len(q) > 2: lines += trim(graded(q, h), h, 1.1)
        print("%d steep bits of trail" % (len(lines) - n))
    elif "--mend" in sys.argv:
        with open(OUT) as f: lines = json.load(f)
    else:
        lines = roads(raw, places)
    for go in range(5):
        lines = open_up(raw, lines, places, arrivals)
        lines = [[[round(float(v), 1) for v in p] for p in l] for l in lines]
        with open(OUT, "w") as f: json.dump(lines, f, separators=(",", ":"))
        print("in the game:")
        h, places, _ = world(godot, False)
        _, bad, _, far = report(h, places, arrivals)
        if not bad and not far: break
    cut = h - raw
    print("%d cuts, %.1f km, deepest cut %.0f m, highest bank %.0f m, ground changed %.1f%%" % (len(lines),
          sum(np.hypot(*np.diff(np.array(l)[:, :2], axis=0).T).sum() for l in lines) / 1000, -cut.min(), cut.max(), (np.abs(cut) > .3).mean() * 100))
    if bad or far: sys.exit("still walled in: %s" % (far or bad))


if __name__ == "__main__":
    main()
