"""The splinters of the great maw as split stone: every one a sheaf of flat slabs with hard, chipped edges, each slab a
convex block cut by planes (no voxels: those came out soft). Which ones there are and how they lie: maw.py, SPLINTERS.
carve_foot.py <folder> shards paints them like the rock round them and writes shard_<k>.bin."""
import numpy as np
from scipy.spatial import HalfspaceIntersection, ConvexHull
import maw

def block(planes, inside):
    """Corners and flat faces of what lies behind all planes: [(normal, ring of corners)]."""
    h = np.array(planes)
    try: pts = HalfspaceIntersection(h, inside).intersections
    except Exception: return []
    faces = []
    for p in h:
        on = pts[np.abs(pts @ p[:3] + p[3]) < 1e-5]
        if len(on) < 3: continue
        on = np.unique(np.round(on, 5), axis=0)
        if len(on) < 3: continue
        c = on.mean(0); a = np.cross(p[:3], [.31, .53, .79]); a /= np.linalg.norm(a); b = np.cross(p[:3], a)
        w = np.arctan2((on - c) @ b, (on - c) @ a)
        faces.append((p[:3], on[np.argsort(w)]))
    return faces

def plane(n, through):
    n = np.array(n, float); n /= np.linalg.norm(n)
    return [*n, -float(n @ np.array(through, float))]

def slab(r, L, hw, ht, tip, back):
    """One slab in its own space: x across, y through, z along to the point. Faces with a mark: 0 split face, 1 worn edge."""
    k = ht * r.uniform(.15, .4)
    p = [plane([L, 0, hw - tip], [hw, 0, 0]), plane([-L, 0, hw + tip], [-hw, 0, 0]),
         plane([r.normal(0, .05), 1, (ht - k) / L], [0, ht, 0]), plane([r.normal(0, .05), -1, (ht - k) / L], [0, -ht, 0]),
         plane([0, 0, -1], [0, 0, -back]), plane([r.uniform(-.5, .5), r.uniform(-.9, .9), 1], [tip, 0, L * .985])]
    # one flank breaks back in a second plane, as stone does
    s = r.choice([-1, 1]); z = r.uniform(.45, .75) * L
    p.append(plane([s * L * .6, 0, hw], [s * (hw + (s * tip - hw) * z / L) * .93, 0, z]))
    for _ in range(r.integers(3, 6)):                              # chips knocked off its edges, here and there
        z = r.uniform(.02, .9) * L; f = z / L; s, t = r.choice([-1, 1]), r.choice([-1, 1])
        at = np.array([s * (hw + (s * tip - hw) * f), t * (ht + (k - ht) * f), z])
        deep = min(hw, ht * 2) * r.uniform(.10, .30) * (1 - .6 * f)
        n = np.array([s * r.uniform(.5, 1), t * r.uniform(.5, 1), r.uniform(-.55, .55)]); n /= np.linalg.norm(n)
        p.append(plane(n, at - n * deep))
    mid = np.array([tip * .12, 0, L * .12])
    if any(np.dot(q[:3], mid) + q[3] > -.02 for q in p): mid = np.array([0, 0, -back * .5])
    if any(np.dot(q[:3], mid) + q[3] > -.02 for q in p): return []
    first = block(p, mid)
    # every hard edge is worn a hand's width: that line of light is what makes it read as stone
    more = []; b = np.clip(.055 * hw, .12, .42)
    for i in range(len(first)):
        for j in range(i):
            n1, r1 = first[i]; n2, r2 = first[j]
            if n1 @ n2 > .86: continue
            both = [q for q in r1 if (np.abs(r2 - q).sum(1) < 1e-3).any()]
            if len(both) < 2: continue
            n = n1 + n2; n /= np.linalg.norm(n)
            if np.linalg.norm(n1 + n2) < .3: continue
            more.append(plane(n, both[0] - n * b * r.uniform(.6, 1.5)))
    count = len(p); out = block(p + more, mid)
    flat = [q[:3] for q in p]
    return [(n, ring, 0. if any(np.abs(n - q).sum() < 1e-6 for q in flat) else 1.) for n, ring in out]

def fine(ring, most):
    """A flat ring of corners as triangles with no side longer than `most` (split by side, so neighbours agree)."""
    todo = [np.array([ring[0], ring[i], ring[i + 1]]) for i in range(1, len(ring) - 1)]; done = []
    while todo:
        t = todo.pop(); e = [np.linalg.norm(t[(i + 1) % 3] - t[i]) for i in range(3)]; i = int(np.argmax(np.round(e, 4)))
        if e[i] <= most: done.append(t); continue
        m = (t[i] + t[(i + 1) % 3]) / 2; o = t[(i + 2) % 3]
        todo += [np.array([t[i], m, o]), np.array([m, t[(i + 1) % 3], o])]
    return done

def sheaf(r, a, ax, L, th, fl, turn, n):
    """The slabs of one splinter: (origin, frame, L, half width, half thickness, tip)."""
    v = np.cross(ax, [0, 0, 1.]); v /= np.linalg.norm(v); u = np.cross(v, ax)
    v, u = v * np.cos(turn) + u * np.sin(turn), u * np.cos(turn) - v * np.sin(turn)
    if u[2] < 0: u, v = -u, -v
    out = [(a, ax, v, u, L, th * .66, fl * .52, th * r.uniform(-.35, .35))]
    for j in range(n):
        lay = (j % 5 - 1.6) / 2.6                                 # plate on plate, front to back
        side = r.uniform(-.85, .85)
        long = L * np.clip(r.uniform(.40, .93) - .12 * abs(side), .3, .93)
        q = ax + v * (r.normal(0, .035) - side * th / L * .55) + u * (r.normal(0, .025) - lay * fl / L * .4); q /= np.linalg.norm(q)
        w = v - q * (v @ q); w /= np.linalg.norm(w)
        hw = th * r.uniform(.26, .52)
        out.append((a + v * side * th + u * lay * fl, q, w, np.cross(q, w) * np.sign(np.cross(q, w) @ u), long, hw, fl * r.uniform(.20, .36), hw * r.uniform(-.7, .7)))
    return out

def build():
    """All slabs: arrays pos, normal, worn, light, along (metres across and along), triangles' slab; and the plain hulls."""
    r = np.random.default_rng(4031)
    P, N, W, S, UV, solid = [], [], [], [], [], []
    count = 0
    for k, (a, ax, L, th, fl, cut, turn) in enumerate(maw.SPLINTERS):
        light = 1. if k < maw.FIRST else maw.SHINE[k - maw.FIRST]
        kind = maw.KIND[k]
        n = {'giant': 20, 'sheaf': 0, 'root': 3, 'small': 3, 'tooth': 4, 'row': 5}[kind]
        if kind == 'sheaf': continue                              # (the voxel giants' own side plates: the sheaf below has better ones)
        if kind == 'giant': th, fl = th / .7, fl / .62
        if kind == 'small': th, fl = th * 1.15, fl * 1.5
        for o, q, v, u, l, hw, ht, tip in sheaf(r, np.array(a), np.array(ax), L * cut, th, fl, turn, n):
            f = slab(r, l, hw, ht, tip, min(.35 * l, 16.) if kind != 'row' else 26.)
            if not f: continue
            R = np.stack([v, u, q], 1)
            ring = [(R @ m, o + c @ R.T, w, c) for m, c, w in f]
            allp = np.concatenate([x[1] for x in ring])
            if ((np.abs(allp[:, 0]) < 11.) & (allp[:, 1] < 13.)).any(): continue      # the way in stays open
            count += 1
            most = 4.5 if kind in ('giant', 'tooth') else 7.
            shift = r.uniform(0, 90, 2)
            for m, c, w, loc in ring:
                for t in ([c[[0, i, i + 1]] for i in range(1, len(c) - 1)] if c[:, 1].min() < 30. else []): solid.append(t)
                for t in fine(c, most):
                    if np.cross(t[1] - t[0], t[2] - t[0]) @ m < 0: t = t[::-1]
                    e = t - o; s = light if light >= 1 else light * np.clip((t - np.array(a)) @ np.array(ax) / L * 1.3 - .08, .24, 1.)      # those behind come out of the dark, they do not hang in it
                    P.append(t); N.append(np.repeat(m[None], 3, 0)); W.append([w] * 3); S.append(list(np.broadcast_to(s, 3)))
                    UV.append(np.stack([e @ v * .8 + e @ u * .6 + shift[0], e @ q + shift[1]], 1))
    print(count, 'slabs', len(P), 'triangles')
    return [np.concatenate(z).astype('f8') if np.ndim(z[0]) > 1 else np.array(z, 'f8').ravel() for z in (P, N, W, S, UV)], np.array(solid)
