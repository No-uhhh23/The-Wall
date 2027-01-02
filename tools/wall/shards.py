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

def slab(r, L, hw, ht, tip, back, rough=1.):
    """One slab in its own space: x across, y through, z along to the point. Faces with a mark: 0 split face, 1 worn edge."""
    k = ht * r.uniform(.04, .14)
    p = [plane([L, 0, hw - tip], [hw, 0, 0]), plane([-L, 0, hw + tip], [-hw, 0, 0]),
         plane([r.normal(0, .05), 1, (ht - k) / L], [0, ht, 0]), plane([r.normal(0, .05), -1, (ht - k) / L], [0, -ht, 0]),
         plane([0, 0, -1], [0, 0, -back]), plane([r.uniform(-.5, .5), r.uniform(-.9, .9), 1], [tip, 0, L * .995])]
    # one flank breaks back in a second plane, as stone does
    s = r.choice([-1, 1]); z = r.uniform(.45, .75) * L
    p.append(plane([s * L * .6, 0, hw], [s * (hw + (s * tip - hw) * z / L) * .93, 0, z]))
    for _ in range(int(r.integers(3, 6) * rough)):                 # chips knocked off its edges, here and there
        z = r.uniform(.02, .9) * L; f = z / L; s, t = r.choice([-1, 1]), r.choice([-1, 1])
        at = np.array([s * (hw + (s * tip - hw) * f), t * (ht + (k - ht) * f), z])
        deep = min(hw, ht * 2) * r.uniform(.10, .30) * (1 - .6 * f) * rough ** .5
        n = np.array([s * r.uniform(.5, 1), t * r.uniform(.5, 1), r.uniform(-.55, .55)]); n /= np.linalg.norm(n)
        p.append(plane(n, at - n * deep))
    mid = np.array([tip * .12, 0, L * .12])
    if any(np.dot(q[:3], mid) + q[3] > -.02 for q in p): mid = np.array([0, 0, -back * .5])
    if any(np.dot(q[:3], mid) + q[3] > -.02 for q in p): return []
    return worn(r, p, mid, np.clip(.055 * hw, .12, .42))

def shaft(r, L, hw, ht, tip, back, chips=6, blunt=1., sunk=False):
    """The same, but it always reaches its point: a wedge that swells a little before it runs out, with long flakes split off its edges."""
    for _ in range(20):
        p = [plane([0, 0, -1], [0, 0, -back]), plane([r.uniform(-.5, .5), r.uniform(-.6, .6), 1], [tip * blunt, 0, L * .995 * blunt])]      # blunt: where it broke off
        for axis, half, end in ((0, hw, tip), (1, ht, 0.)):
            for s in (-1, 1):
                z = r.uniform(.3, .78); w = half + (s * end - half) * z + half * r.uniform(.05, .40); n = [0, 0, (half * 1.02 - w) / (z * L)]; n[axis] = s
                at = [0, 0, 0.]; at[axis] = s * half * 1.02; p.append(plane(n, at))
                n = [0, 0, (w - s * end - .02 * half) / ((1 - z) * L)]; n[axis] = s; at = [0, 0, L]; at[axis] = end + s * .02 * half; p.append(plane(n, at))
        for _ in range(chips):
            z = r.uniform(.05, .8); s, t = r.choice([-1, 1]), r.choice([-1, 1]); f = 1 - z
            at = np.array([tip * z + s * hw * f, t * ht * f, z * L]); n = np.array([s * r.uniform(.35, 1) / hw, t * r.uniform(.35, 1) / ht, 0]); n /= np.linalg.norm(n)
            n[2] = (hw + ht) / 2 / L * r.uniform(.3, 1.5); p.append(plane(n, at - n * ht * f * r.uniform(.15, .55)))
        if sunk:      # its root has no square end: it slopes back into the cliff, in two broken planes, and narrows
            q = np.random.default_rng(int(L * 1000))
            for side in (-1, 1): p.append(plane([side * q.uniform(.15, .55) * ht / hw, 1, -ht * q.uniform(1.9, 2.7) / back], [0, ht * q.uniform(.8, 1.), q.uniform(-.25, .1) * back]))
            w = q.choice([-1, 1]); p.append(plane([w, 0, -hw * q.uniform(1.0, 1.5) / back], [w * hw, 0, 0])); p.append(plane([-w, 0, -hw * q.uniform(.2, .8) / back], [-w * hw, 0, 0]))
        mid = np.array([0, 0, 0.])
        if any(np.dot(q[:3], mid) + q[3] > -.02 for q in p): continue
        f = worn(r, p, mid, np.clip(.055 * hw, .16, .6))
        if f and max(c[:, 2].max() for _, c, _ in f) >  .9 * L * blunt ** 1.3: return f
    return []

def worn(r, p, mid, b, joints=()):
    """joints: planes that are a crack through the rock and no edge of it, so nothing is worn there."""
    still = [q[:3] for q in joints]
    first = block(p, mid)
    # every hard edge is worn a hand's width: that line of light is what makes it read as stone
    more = []
    for i in range(len(first)):
        for j in range(i):
            n1, r1 = first[i]; n2, r2 = first[j]
            if n1 @ n2 > .86 or any(np.abs(m - q).sum() < 1e-6 for q in still for m in (n1, n2)): continue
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
        out.append((a + v * side * th + u * lay * fl, q, w, np.cross(q, w) * np.sign(np.cross(q, w) @ u), long, hw, fl * r.uniform(.26, .48), hw * r.uniform(-.7, .7)))
    return out

def column(r):
    """What the blocks of one pillar share, so that it reads as one stone cracked across: where its front folds, and how its slate lies."""
    s = r.choice([-1, 1]); return (s * r.uniform(.25, .75), s * r.uniform(.15, .7), r.uniform(0, 90, 2))

def chunk(r, w, h, back, lean, rough=1., col=None, hang=False):
    """One upright block of the Wall, x across, y up, z out to its front (at 0): flat broken faces, corners knocked off."""
    j = lambda s: r.normal(0, s); k = 1. if col is None else .25
    p = [plane([lean[0] + j(.05 * k), lean[1] + j(.05 * k), 1], [0, 0, 0]), plane([0, 0, -1], [0, 0, -back]),
         plane([1, j(.05 * k), j(.06 * k)], [w, 0, 0]), plane([-1, j(.05 * k), j(.06 * k)], [-w, 0, 0]),
         plane([j(.10), 1, j(.14)], [0, h, 0]), plane([j(.10), -1, j(.14)], [0, -h, 0])]
    if hang:      # nothing stands under it: it runs out into the rock below (hang: how far it stands out there), not along a flat underside
        q = np.random.default_rng(int(w * 1000)); k = q.uniform(-.6, .6) * w
        up = q.uniform(.5, .9); t = float(hang)
        for side in (-1, 1): p.append(plane([side * q.uniform(.15, .6), -up, 1.], [k, -h + q.uniform(0., .3) * w, -t * q.uniform(.9, 1.2)]))      # its front runs back into the rock below it
    # its front broke in two or three planes, never one
    if col is None:
        s = r.choice([-1, 1]); p.append(plane([s * r.uniform(.2, .8), j(.08), 1], [s * w * r.uniform(.45, .85), 0, 0]))
        s = r.choice([-1, 1]); p.append(plane([j(.10), s * r.uniform(.2, .7), 1], [0, s * (h - w * r.uniform(.2, .6)), 0]))
    else: p.append(plane([lean[0] + col[0], lean[1] + j(.015), 1], [col[1] * w, 0, -lean[0] * col[1] * w]))
    for _ in range(r.integers(3, 6) if col is None else r.integers(1, 4)):
        s, t = r.choice([-1, 1]), r.choice([-1, 1]); n = np.array([s * r.uniform(.2, 1), t * r.uniform(.1, 1), r.uniform(.3, 1)]); n /= np.linalg.norm(n)
        p.append(plane(n, np.array([s * w, t * h, 0]) - n * min(w, h) * r.uniform(.06, .36) * rough))
    return worn(r, p, np.array([0, 0, -back * .6]), np.clip(.03 * w, .12, .3))

def ledges(r, out, x, y, d, w, h, s, big, most=3):
    """What is left of the sheets that split off a pillar's front: broken plates, a step prouder than it."""
    for _ in range(int(r.integers(0, most))):
        a, b = w * r.uniform(.16, .36), min(h * r.uniform(.10, .34), w * 1.1)
        u, v = r.uniform(-1, 1) * (w / 2 - a * .8), r.uniform(-1, 1) * (h / 2 - b)
        out.append((np.array([x + u, y + v, d + s[0] * u + s[1] * v + r.uniform(.5, 1.9) * big]), a, b, 3.5 * big, -np.array(s[:2]) + r.normal(0, .06, 2), 2.))

def brim(x, y):
    """Metres from the hole's brim, along the face."""
    return float(np.hypot(max(abs(x - float(maw.hole_mid(np.array(y)))) - max(float(maw.hole_half(np.array(y))), 0.), 0.), .8 * max(y - 150., 0.)))

def turned(x, y):
    """How far from upright the grain of the rock lies that points into the hole from here (radians)."""
    s = -1 if x < 0 else 1; up = np.interp(y, [-5, 25, 58, 95, 135, 190], [1.25, .55, .10, -.62, -1.45, -4.]); q = np.array([-s, up]) * (1 if up >= 0 else -1)
    return -np.arctan2(q[0], q[1])

def leaning(x, y):
    """The pillars give way toward the hole: each a little more than the one before it."""
    q = np.random.default_rng(int(abs(x) * 100 + y * 10)); f = 1 - float(maw.ss(14., 72., brim(x, y)))
    return float(np.clip(turned(x, y), -1., 1.)) * f * q.uniform(.08, .34)

def blocks(r, face):
    """The Wall beside the opening as great upright blocks, stacked in columns, and behind the splinters the dim steps of the
    hole's own sides. face(x, y): how far the carved rock stands out. Gives (origin, half w, half h, thickness, lean, light)."""
    out = []
    for layer in (0, 1):      # a second row of pillars stands behind the first, seen wherever that one leaves a cleft
        x = -366. if layer == 0 else -158.
        while x < (366. if layer == 0 else 158.):
            w = r.uniform(15., 33.) if layer == 0 else r.uniform(11., 19.); xc = x + w / 2; x += w * .97; y = -6. - r.uniform(0, 12)
            own = r.uniform(-.5, 9.) if layer == 0 else r.uniform(-2.6, -.8); turn = r.normal(0, .10); was = None; up = 0.; col = column(r); under = False      # tall pillars, each its own depth, with deep cracks between
            while y < (232. if abs(xc) - w / 2 < 152. else 120.):
                h = w * r.uniform(1.8, 5.0); yc = y + h / 2; y += h * .985; xx = xc - .035 * yc; stood, under = under, False
                half, mid = float(maw.hole_half(np.array(yc))), float(maw.hole_mid(np.array(yc)))
                low = float(np.max(maw.hole_half(np.array([yc - h / 2, yc, yc + h / 2]))))
                if abs(xx - mid) - w / 2 < low - 1.5 and low > -3.: continue
                if float(maw.cleft(np.array(xx), np.array(yc))) < w * .5 + 5.: continue
                gx, gy = np.meshgrid(np.linspace(-.42, .42, 5) * w, np.linspace(-.42, .42, 5) * h); f = face(xx + gx, yc + gy)
                ok = f > -3.
                if ok.mean() < .35: continue
                if r.random() < .55 * maw.ss(330., 372., abs(xx)): continue      # further off the plain Wall takes over, block by block
                A = np.stack([gx[ok], gy[ok], np.ones(ok.sum())], 1); s = np.linalg.lstsq(A, f[ok], rcond=None)[0]
                s[:2] = np.clip(s[:2] * [.5, 1.], -.22, .22) + [turn, 0.]; up = s[1] = .6 * up + .4 * s[1]
                d = np.percentile(f[ok] - A[:, :2] @ s[:2], 62); was = d if was is None else .72 * was + .28 * d      # the pillar runs on, block upon block
                d = max(was, d - 2.5) + own + r.uniform(-.4, .6)
                out.append((np.array([xx, yc, d]), w / 2 - .12, h / 2 - .10, 11., -s[:2], 2., col, 0. if stood or yc - h / 2 < 12. else min(max(d - float(np.percentile(f[:1], 40)), 2.) + 2., 9.), leaning(xx, yc))); under = True
                
                if layer == 0: ledges(r, out, xx, yc, d, w, h, s, 1., 2)
    # the sides of the hole behind the brim wear blocks too, smaller, each step further in darker than the last
    x = -68.
    while x < 68.:
        w = r.uniform(4.5, 9.5); xc = x + w / 2; x += w * .96; y = -6. - r.uniform(0, 8)
        while y < 150.:
            h = w * r.uniform(1.2, 3.2); yc = y + h / 2; y += h * .97
            half, mid = float(maw.hole_half(np.array(yc))), float(maw.hole_mid(np.array(yc)))
            if abs(xc - mid) > half + 10.: continue
            if yc > 30. and abs(xc - mid) + w * .5 < half * np.interp(yc, [30, 60, 120], [.62, .5, .3]): continue      # the middle stays open and black, all the way up into the arch
            gx, gy = np.meshgrid(np.linspace(-.45, .45, 5) * w, np.linspace(-.45, .45, 7) * h); f = face(xc + gx, yc + gy)
            if (f < 1.5).mean() > (.34 if yc < 84. else .62) or abs(xc) - w / 2 < 14.5 and yc - h / 2 < 46.: continue
            d = np.percentile(f, 66) + r.uniform(.3, 2.6)
            out.append((np.array([xc, yc, d]), w * .58, h * .56, 11., np.array([-np.sign(xc - mid) * r.uniform(.1, .6), r.uniform(-.25, .25)]), (.36 + .63 * float(maw.ss(3., 30., d)) ** 1.25) * (.62 + .38 * float(maw.ss(.5, 1.25, abs(xc - mid) / max(half, 12.))))))
    return out

def tall(r, face):
    """The great face over the foot: the same pillars, three times as big, up to where the storm begins."""
    out = []
    for layer in (0, 1):      # (a second row behind the first here too, over the hole)
        x = -700. if layer == 0 else -260.
        while x < (700. if layer == 0 else 260.):
            w = r.uniform(20., 50.) if layer == 0 else r.uniform(15., 28.); xc = x + w / 2; x += w * .975; y = (226. if abs(xc) < 150. else 112.) - r.uniform(0, 40)
            own = r.uniform(0., 12.) if layer == 0 else r.uniform(-1.5, 1.); turn = r.normal(0, .09); was = None; up = 0.; col = column(r); under = False
            while y < (750. if layer == 0 else 470.):
                h = w * r.uniform(2.0, 5.5); yc = y + h / 2; y += h * .985; xx = xc - .035 * yc
                off = float(maw.ss(300., 660., abs(xc) + .25 * yc))      # out there they stand ever further apart and deeper, until the plain Wall has closed over them
                if r.random() < max(maw.ss(520., 760., yc), off * .85) * .9: under = False; continue
                gx, gy = np.meshgrid(np.linspace(-.42, .42, 5) * w, np.linspace(-.42, .42, 7) * h); f = face(xx + gx, yc + gy)
                A = np.stack([gx.ravel(), gy.ravel(), np.ones(gx.size)], 1); s = np.linalg.lstsq(A, f.ravel(), rcond=None)[0]
                s[:2] = np.clip(s[:2] * [.5, 1.], -.25, .30) + [turn, 0.]; up = s[1] = .6 * up + .4 * s[1]
                d = np.percentile(f.ravel() - A[:, :2] @ s[:2], 64); was = d if was is None else .75 * was + .25 * d
                d = max(was, d - 5.) + own * (1 - .8 * off) - 3.5 * off + r.uniform(-.8, 1.4)
                out.append((np.array([xx, yc, d]), w / 2 - .2, h / 2 - .15, 26., -s[:2], 2., col, 0. if under else min(max(d - float(np.percentile(f[:1], 40)), 3.) + 3., 22.))); under = True
                if layer == 0: ledges(r, out, xx, yc, d, w, h, s, 2.2, 2)
    return out

def build_tall(face):
    r = np.random.default_rng(77); P, N, W, UV = [], [], [], []
    for o, w, h, back, lean, _, *col in tall(np.random.default_rng(31), face):
        shift = r.uniform(0, 90, 2); hang = len(col) > 1 and col[1]; col = col[0] if col else None; base = o
        if col: shift, base = col[2], o * [1, 0, 1]      # the slate runs on over the cracks
        for m, c, wn in chunk(r, w, h, back, lean, 1., col, hang):
            if m[2] < -.9: continue
            c = c + o
            for t in fine(c, 90.):
                if np.cross(t[1] - t[0], t[2] - t[0]) @ m < 0: t = t[::-1]
                e = (t - base) * .42; across = e[:, 0] if abs(m[0]) < .75 else e[:, 2]
                P.append(t); N.append(np.repeat(m[None], 3, 0)); W.append([wn] * 3)
                UV.append(np.stack([across + shift[0], (e[:, 1] if abs(m[1]) < .8 else e[:, 2]) + shift[1]], 1))
    return np.concatenate(P), np.concatenate(N), np.array(W).ravel(), np.concatenate(UV)

# side, height at the brim, half height of the bundle, how far over the hole its longest point reaches (0 brim, 1 middle)
FANS = [(-1, 138., 9., 1.0), (1, 126., 10., 1.0), (-1, 102., 14., .95), (1, 88., 17., 1.0), (-1, 60., 20., .98), (1, 46., 16., .80), (-1, 26., 14., .74), (1, 14., 15., .78), (-1, 0., 10., .60), (1, -6., 9., .52)]

def fans(face):
    """The Wall itself, torn inward round the hole: bundles of thick plates, all of one grain, which lie along the cliff and come
    together in one point over the dark; between them the same beds, broken off short. Gives (light, origin, direction, length, parts)."""
    r = np.random.default_rng(611); out = []
    def way(s, y, dy=0.):
        q = np.array([-s, np.interp(y, [-5, 25, 58, 95, 135], [1.25, .55, .10, -.62, -1.45]) + dy, 0.]); return q / np.linalg.norm(q)
    def brim(s, y): return float(maw.hole_mid(np.array(y))) + s * max(float(maw.hole_half(np.array(y))), 3.)
    def deep(p, least=6.): return max(float(np.percentile(face(p[0] + np.array([-4., 0, 4, 0, 0]), p[1] + np.array([0., 4, 0, -4, 0])), 60)), least)
    def frame(q, flat):
        v = np.cross(q, [0, 0, 1.]); v /= np.linalg.norm(v); u = np.cross(v, q); u *= np.sign(u[2])
        return v * np.cos(flat) + u * np.sin(flat), u * np.cos(flat) - v * np.sin(flat)
    for s, y, T, reach in FANS:
        q = way(s, y); b = np.array([brim(s, y), y, 0.]); over = max(float(maw.hole_half(np.array(y))), 14.) * reach / max(abs(q[0]), .55)
        a = b - q * T * 1.1; a[2] = deep(a) - T * .15
        tip = b + q * over; tip[2] = a[2] + (over + T) * .30 + 4.; L = np.linalg.norm(tip - a)
        for row, (n, back, light) in enumerate(((9, 0., 1.), (6, -T * .75, .62))):      # a second, darker bundle behind the first
            parts = []
            for j in range(n):
                t = (j - (n - 1) / 2) / ((n - 1) / 2) + r.uniform(-.10, .10); m = 1 - min(abs(t), 1.)
                v, u = frame((tip - a) / L, 0.)
                o = a + v * t * T * (1.25 if row else 1.) + np.array([0, 0, back + T * (.50 * m + r.uniform(-.16, .16))]) - q * r.uniform(0., .5) * T
                aim = tip + v * t * T * (.55 if row else .30) + np.array([0, 0, back * .8]) - o; l = np.linalg.norm(aim); p = aim / l
                l *= (1. if j == n // 2 and not row else r.uniform(.46, .84) * (.70 + .30 * m)) * (.82 if row else 1.)
                v, u = frame(p, r.normal(0, .22)); hw = T * (.34 + .16 * m) * r.uniform(.85, 1.2) * (1.25 if j == n // 2 and not row else 1.)
                parts.append((o, p, v, u, l, hw, hw * r.uniform(.45, .75), hw * r.uniform(-.5, .5), 1. if r.random() < .75 or j == n // 2 else r.uniform(.72, .88)))
            out.append((light, a, (tip - a) / L, L, parts))
        parts = []                                                           # its bed: wide plates, step on step back into the cliff
        for j in range(7):
            far = .95 - .30 * j; v, u = frame(q, 0.); p = way(s, y, r.normal(0, .08))
            o = b - q * T * (far + .9) + v * T * r.uniform(-.95, .95); o[2] = deep(o) - T * .12 + r.uniform(-.6, 1.2)
            e = o + p * T * 1.7; p = np.array([p[0], p[1], np.clip((deep(e) - deep(o)) / (T * 1.7) * .5 + .10, -.25, .35)]); p /= np.linalg.norm(p); v, u = frame(p, r.normal(0, .12)); hw = T * r.uniform(.42, .70)
            parts.append((o, p, v, u, T * r.uniform(1.9, 2.7), hw, hw * r.uniform(.40, .6), hw * r.uniform(-.3, .3), r.uniform(.55, .85)))
        out.append((1., a, q, L, parts))
    for s in (-1, 1):                                                      # and all along the brim between them the beds end short
        y = -6.
        while y < 150.:
            T = r.uniform(4., 7.5); y += T * 1.15; q = way(s, y, r.normal(0, .10)); b = np.array([brim(s, y), y, 0.]); o = b - q * r.uniform(14., 24.); o[2] = deep(o) - r.uniform(0., 4.)
            p = q + np.array([0, 0, r.uniform(-.05, .28)]); p /= np.linalg.norm(p); v, u = frame(p, r.normal(0, .3))
            out.append((r.uniform(.75, 1.), o, p, 20., [(o, p, v, u, r.uniform(15., 27.), T, T * r.uniform(.45, .7), T * r.uniform(-.6, .6), 1. if r.random() < .5 else r.uniform(.6, .85))])); y += T * .35
    return out

def seam(face, stones):
    """Between the upright pillars and the plates that point into the hole the cliff is shattered: long broken stones lie flush in it,
    in rings round the hole, each ring turned further from upright than the one outside it."""
    r = np.random.default_rng(97); out = []; st = np.array([[o[0], o[1], o[2], w, h] for o, w, h, _, _, light, *_ in stones if light > 1])
    def deep(x, y):
        on = (np.abs(st[:, 0] - x) < st[:, 3]) & (np.abs(st[:, 1] - y) < st[:, 4]); return max(float(face(np.array([x]), np.array([y]))[0]), st[on, 2].max(initial=-9.))
    # And on into the cave: smaller and more worn with every step, over its edge, so that no line shows where the one rock ends.
    for s in (-1, 1):
        for j in range(46):
            y = -3. + 74. * ((j + r.uniform(0., 1.)) / 46.) ** 1.15; into = r.uniform(0., 1.); T = r.uniform(1.5, 2.6) + 2.0 * into
            x = float(maw.cave_mid(np.array(y))) + s * (float(maw.cave_half(np.array(y))) + 1.2 + T * .5 + 9. * into)
            a = r.normal(0, .2) + .16 * s; q = np.array([-np.sin(a) * 1., np.cos(a), r.uniform(-.22, .05)]); q = q * r.choice([1, 1, -1]); q /= np.linalg.norm(q)
            v = np.cross(q, [0, 0, 1.]); v /= np.linalg.norm(v); u = np.cross(v, q); u *= np.sign(u[2]); g = r.normal(0, .5) - s * .5; v, u = v * np.cos(g) + u * np.sin(g), u * np.cos(g) - v * np.sin(g)
            z = float(face(np.array([x]), np.array([y]))[0])
            if z < -3.5: continue      # no rock there to lie on
            T *= .8; l = T * r.uniform(3., 5.2); o = np.array([x, y, z - T * .25]) - q * l * .35
            out.append((.49, o, q, l,      # (black from afar: build(), wall_stone)
                [(o, q, v, u, l, T, T * r.uniform(.45, .65), T * r.uniform(-.6, .6), r.uniform(.8, 1.))]))
    return out

# ---- The spikes: the Wall itself, standing out further and further toward the hole --------------------------------------
def ridges(face, stones):
    """Every spike is a long ridge that lies wholly inside the cliff some fifty metres from the brim, comes out of it little by
    little and ends in a point over the dark. The Wall's own upright joints run on through it: it is cut into the same columns
    as the pillars round it, each a hand's breadth further in or out, and their slate goes on over it.
    Gives (light, [(normal, ring, worn)], where the column's slate begins)."""
    r = np.random.default_rng(2027); out = []; cols = {}
    for o, w, h, _, _, light, col, *_ in [q for q in stones if q[5] > 1 and len(q) > 6]: cols.setdefault(id(col), (o[0] + .035 * o[1], w, col))
    cols = list(cols.values()); edges = []      # the joints: where pillars meet, and one or two cracks down each broad one
    for xc, w, col in cols:
        k = max(1, int(round(2 * w / 9.))); cut = np.linspace(-w, w, k + 1); cut[1:-1] += r.uniform(-1.3, 1.3, k - 1)
        edges += list(xc + cut)
    edges = np.sort(np.array(edges)); keep = [edges[0]]
    for e in edges[1:]:
        if e - keep[-1] > 3.6: keep.append(e)
    edges = np.array(keep)
    def brimx(s, y): return float(maw.hole_mid(np.array(y))) + s * max(float(maw.hole_half(np.array(y))), 3.)
    top = np.array([[o[0], o[1], o[2], w, h] for o, w, h, _, _, light, *_ in stones if light > 1])
    def deep(p, pillars=True):
        v = float(np.percentile(face(p[0] + np.array([-4., 0, 4, 0, 0]), p[1] + np.array([0., 4, 0, -4, 0])), 60))
        on = (np.abs(top[:, 0] - p[0]) < top[:, 3]) & (np.abs(top[:, 1] - p[1]) < top[:, 4]); return max(v, 5., top[on, 2].max(initial=-9.) if pillars else -9.)
    todo = [(s, y, T, reach, 0, 1.) for s, y, T, reach in FANS]
    todo += [(s, y + r.uniform(-9., 9.), T * .72, reach * .8, 1, .62) for s, y, T, reach in FANS]
    for s in (-1, 1):
        y = -2.
        while y < 150.: T = r.uniform(4.5, 8.5); todo.append((s, y, T, r.uniform(.10, .46), 2, r.uniform(.8, 1.))); y += T * 1.25
    for s, y, T, reach, row, light in todo:
        up = float(np.interp(y, [-5, 25, 58, 95, 135], [1.25, .55, .10, -.62, -1.45])) + (r.normal(0, .07) if row else 0.); q = np.array([-s, up, 0.]); q /= np.linalg.norm(q)
        b = np.array([brimx(s, y), y, 0.]); over = max(float(maw.hole_half(np.array(y))), 14.) * reach * 1.02 / max(abs(q[0]), .55)
        back = T * r.uniform(2.9, 3.6) + (12. if row < 2 else 6.); R = b - q * back; side = np.array([-q[1], q[0], 0.]); side *= np.sign(side[1]) or 1.
        ht = T * r.uniform(.85, 1.05); zb = deep(b, False); R[2] = min(deep(R - q * k) for k in (0., 6., 12., 18.)) - ht - r.uniform(1., 2.5) - (T * .6 if row == 1 else 0.)
        tip = b + q * over; tip[2] = zb + (over + T) * .32 + (4. if row == 0 else 0.) - (T * .8 if row == 1 else 0.)
        # a pyramid: its broad foot deep in the cliff, its point free
        n = 6; a0 = r.uniform(-.25, .25); foot = []
        for ang, l in ((90 + 24 * a0 * 4, ht), (38, 1.25), (-4, 1.5), (-90, 1.3), (184, 1.5), (142, 1.2)):
            ang = np.radians(ang + r.uniform(-7, 7)); l = l if l == ht else T * l * r.uniform(.9, 1.1); foot.append(R + side * np.cos(ang) * l + np.array([0, 0, 1.]) * np.sin(ang) * l)
        wedge = []
        for k in range(n):
            A, B = foot[k], foot[(k + 1) % n]; m = np.cross(B - A, tip - A); m /= np.linalg.norm(m)
            if m @ (R - A) > 0: m = -m
            wedge.append((m, A))
        ax = (tip - R) / np.linalg.norm(tip - R); wedge.append((-ax, R)); L = np.linalg.norm(tip - R)
        for _ in range(4):      # where great flakes have come off
            z = r.uniform(.25, .68); k = int(r.integers(0, n)); A = foot[k] + (tip - foot[k]) * z; m = A - (R + ax * ((A - R) @ ax)); w = np.linalg.norm(m); m = m / w + ax * w / ((1. - z) * L) * r.uniform(.55, .85); m /= np.linalg.norm(m); wedge.append((m, A - m * w * r.uniform(.03, .14)))      # (flatter than the ridge itself, never so flat that it takes the root off)
        # cut along the Wall's joints
        lo, hi = sorted((R[0] - s * -1.6 * T, tip[0])); lo = min(lo, hi) - 2. * T; hi = hi + 2. * T; stop = tip[0] - q[0] * min(20., over * .7)      # the last of it is one piece
        js = [e for e in edges if lo < e < hi and (e - .035 * tip[1] - stop) * q[0] < 0.]; js = [-9e3] + js + [9e3]
        for a, c in zip(js[:-1], js[1:]):
            pl = []; shift = r.uniform(-.75, .55) * min(1., T / 12.)
            for i, (m, A) in enumerate(wedge): pl.append(plane(m, A + m * (shift if m[2] > .15 else shift * .5) * (1 if i != n else 0)))
            j = lambda: r.normal(0, .012); own = len(pl)
            if a > -8e3: pl.append(plane([-1., -.035 + j(), j()], [a + .09 - .035 * y, y, 0.]))
            if c < 8e3: pl.append(plane([1., .035 + j(), j()], [c - .09 - .035 * y, y, 0.]))
            pl = np.array([np.concatenate([u[:3], [u[3]]]) / np.linalg.norm(u[:3]) for u in pl])
            # a point inside, as deep as can be
            from scipy.optimize import linprog
            sol = linprog([0, 0, 0, -1], A_ub=np.column_stack([pl[:, :3], np.ones(len(pl))]), b_ub=-pl[:, 3], bounds=[(None, None)] * 3 + [(0, 30)])
            if not sol.success or sol.x[3] < .12: continue
            f = worn(r, list(pl), sol.x[:3], np.clip(.10 * sol.x[3], .1, .4), pl[own:])
            if not f: f = [(m, c, 0.) for m, c in block(list(pl), sol.x[:3])]      # (too slim to be worn)
            if not f: continue
            x = sol.x[0] + .035 * sol.x[1]; near = min(cols, key=lambda k_: max(abs(k_[0] - x) - k_[1], 0.))
            out.append((light, f, np.array([near[0], 0., 0.]), near[2][2]))
    return out

def build(face):
    """All slabs: arrays pos, normal, worn, light, along (metres across and along), triangles' slab; and the plain hulls."""
    r = np.random.default_rng(4031)
    P, N, W, S, UV, solid = [], [], [], [], [], []
    count = 0
    stones = blocks(np.random.default_rng(907), face)
    for o, w, h, back, lean, light, *col in stones:
        hang, tilt = col[1:] if len(col) > 1 else (False, 0.); col = col[0] if col else None; f = chunk(r, w, h, back, lean, 1. if light > 1 else 2.0, col, hang); count += 1
        if tilt: g = np.array([[np.cos(tilt), -np.sin(tilt), 0], [np.sin(tilt), np.cos(tilt), 0], [0, 0, 1.]]); f = [(g @ m, c @ g.T, wn) for m, c, wn in f]
        if light < 1:      # inside they hang and stand crooked
            g = r.normal(0, .10); g = np.array([[np.cos(g), -np.sin(g), 0], [np.sin(g), np.cos(g), 0], [0, 0, 1.]])
            f = [(g @ m, c @ g.T, wn) for m, c, wn in f]
        shift, base = (r.uniform(0, 90, 2), o) if col is None else (col[2], o * [1, 0, 1]); q = np.concatenate([c for _, c, _ in f]) + o
        if (np.abs(q[:, 0]).min() < 13.5) & (q[:, 1].min() < 14.): continue      # the way in stays open
        for m, c, wn in f:
            if m[2] < -.9: continue
            c = c + o
            if ((np.abs(c[:, 0]) < 13.) & (c[:, 1] < 14.)).any(): print('in the way', o)
            tri = [c[[0, i, i + 1]] for i in range(1, len(c) - 1)]
            if c[:, 1].min() < 30.: solid += tri
            for t in fine(c, 26.):
                if np.cross(t[1] - t[0], t[2] - t[0]) @ m < 0: t = t[::-1]
                e = t - base; across = e[:, 0] if abs(m[0]) < .75 else e[:, 2]
                P.append(t); N.append(np.repeat(m[None], 3, 0)); W.append([wn] * 3); S.append([light] * 3)
                UV.append(np.stack([across + shift[0], (e[:, 1] if abs(m[1]) < .8 else e[:, 2]) + shift[1]], 1))
    print(count, 'blocks', len(P), 'triangles')
    for light, f, base, shift in ridges(face, stones):
        q = np.concatenate([c for _, c, _ in f])
        if ((np.abs(q[:, 0]) < 11.) & (q[:, 1] < 13.)).any(): continue
        for m, c, wn in f:
            if c[:, 1].min() < 30.: solid += [c[[0, i, i + 1]] for i in range(1, len(c) - 1)]
            for t in fine(c, 20.):
                if np.cross(t[1] - t[0], t[2] - t[0]) @ m < 0: t = t[::-1]
                across = t[:, 0] + .035 * t[:, 1] - base[0] if abs(m[0]) < .8 else t[:, 2]
                P.append(t); N.append(np.repeat(m[None], 3, 0)); W.append([wn] * 3); S.append([light] * 3)
                UV.append(np.stack([across + shift[0], (t[:, 1] if abs(m[1]) < .8 else t[:, 2]) + shift[1]], 1))
    print('with the ridges', len(P), 'triangles')
    made = seam(face, stones)
    for k, (a, ax, L, th, fl, cut, turn) in enumerate(maw.SPLINTERS + [(a, ax, L, 1., 1., 1., 0.) for _, a, ax, L, _ in made]):
        r = np.random.default_rng(5200 + k)                       # each its own chance: a change to one leaves the others as they are
        g = k - len(maw.SPLINTERS); light = made[g][0] if g >= 0 else 1. if k < maw.FIRST else maw.SHINE[k - maw.FIRST]
        kind = 'fan' if g >= 0 else maw.KIND[k]
        if kind in ('giant', 'small', 'root'): continue
        n = {'giant': 7, 'sheaf': 0, 'root': 2, 'small': 1, 'tooth': 2, 'row': 2, 'fan': 0}[kind]
        if kind == 'sheaf': continue                              # (the voxel giants' own side plates: the sheaf below has better ones)
        if kind == 'giant': th, fl = th / .7, fl / .62
        if kind == 'small': th, fl = th * 1.15, fl * 1.9
        small = kind == 'giant' and L < 62.
        if small: n = 3
        if kind == 'giant': L *= 1.17; cut = max(cut, .92); th *= 1.32; fl *= 1.2
        parts = sheaf(r, np.array(a), np.array(ax), L * cut, th, fl, turn, n) if g < 0 else made[g][4]
        if kind == 'giant':      # heavy: wedges as thick as they are wide, and round its root the broken ends of the beds it was torn from
            mid = parts[0][0]      # what split off it lies proud of it, step on step
            parts = [(o + u * ((o - mid) @ u) * .4 + v * ((o - mid) @ v) * .1, q, v, u, l, hw, max(ht * .8, hw * r.uniform(.34, .52)), tip) for o, q, v, u, l, hw, ht, tip in parts]
            for i in range(1, len(parts)):
                o, q, v, u, l, hw, ht, tip = parts[i]; aim = parts[0][0] + parts[0][1] * parts[0][4] * r.uniform(.92, 1.1) + (o - mid) * .12 - o
                q = aim / np.linalg.norm(aim); v = v - q * (v @ q); v /= np.linalg.norm(v); w = np.cross(q, v); parts[i] = (o, q, v, w * np.sign(w @ u), min(l, L * cut * .84) * r.uniform(.62, 1.), hw * r.uniform(.8, 1.5), ht * r.uniform(.8, 1.3), tip * .5)
            for j, far in enumerate((.25, .42, .58) if small else (.20, .30, .40, .50, .60, .70)):      # out of the cliff in steps, each bed a little narrower and longer than the one it lies on
                o, q, v, u = parts[0][:4]; wide = 1.95 - 1.45 * far; s = 1 if j % 2 else -1
                at = o + v * s * th * r.uniform(.15, .5) * (1.1 - far) + u * fl * r.uniform(-.7, .25)
                q = q + v * r.normal(0, .035) + u * r.normal(0, .03); q /= np.linalg.norm(q); w = v - q * (v @ q); w /= np.linalg.norm(w)
                parts.append((at, q, w, np.cross(q, w), L * cut * far * 1.45, th * .62 * wide, th * r.uniform(.20, .30) * wide, 0., .62))
            for j in range(3 if small else 9):
                o, q, v, u = parts[0][:4]; g = 2.4 * j + r.uniform(-.5, .5); far = r.uniform(.5, 1.25)
                at = o + (v * np.cos(g) * th + u * np.sin(g) * max(fl, th * .6)) * far
                q = q + v * r.normal(0, .07) + u * r.normal(0, .07); q /= np.linalg.norm(q); v = v - q * (v @ q); v /= np.linalg.norm(v)
                parts.append((at + q * L * cut * r.uniform(.05, .36) * (1.25 - .6 * far), q, v, np.cross(q, v), 0., th * r.uniform(.28, .62), th * r.uniform(.24, .48), None))
        for o, q, v, u, l, hw, ht, tip, *cutoff in parts:
            if tip is None: f = chunk(r, hw, ht, .5 * L, r.normal(0, .3, 2), 1.6)
            else:
                f = shaft(r, l, hw, ht, tip, (min(.5 * l, 20.) if kind == "fan" else min(.45 * l, 30.) if kind == 'giant' else min(.35 * l, 16.)) if kind != 'row' else 26., {'giant': 7, 'fan': 6, 'row': 2}.get(kind, 3), cutoff[0] if cutoff else 1. if kind != 'giant' or l > .9 * L * cut or r.random() < .35 else r.uniform(.55, .8), kind == 'fan')
                for _ in range(0 if f else 12):
                    f = slab(r, l, hw, ht, tip, min(.35 * l, 16.) if kind != 'row' else 26., 1.35 if kind == 'giant' else 1.)
                    if f and max(c[:, 2].max() for _, c, _ in f) > .94 * l: break
            if not f: continue
            R = np.stack([v, u, q], 1)
            ring = [(R @ m, o + c @ R.T, w, c) for m, c, w in f]
            allp = np.concatenate([x[1] for x in ring])
            if ((np.abs(allp[:, 0]) < 11.) & (allp[:, 1] < 13.)).any(): continue      # the way in stays open
            count += 1
            most = 16. if kind in ('giant', 'tooth') else 24.
            shift = r.uniform(0, 90, 2)
            for m, c, w, loc in ring:
                for t in ([c[[0, i, i + 1]] for i in range(1, len(c) - 1)] if c[:, 1].min() < 30. else []): solid.append(t)
                for t in fine(c, most):
                    if np.cross(t[1] - t[0], t[2] - t[0]) @ m < 0: t = t[::-1]
                    e = t - o; s = light if light >= 1 else .05 if light == .49 else max(light, .48) * np.clip((t - np.array(a)) @ np.array(ax) / L * 1.3 - .08, .6, 1.)      # those behind come out of the dark, they do not hang in it
                    P.append(t); N.append(np.repeat(m[None], 3, 0)); W.append([w] * 3); S.append(list(np.broadcast_to(s, 3)))
                    b1 = np.cross(q, m); b1 = b1 / np.linalg.norm(b1) if np.linalg.norm(b1) > .25 else v; b2 = np.cross(m, b1)      # laid flat on every face: no streaks
                    UV.append(np.stack([e @ b1 + shift[0], e @ b2 * np.sign(b2 @ q + 1e-9) + shift[1]], 1))
    print(count, 'slabs', len(P), 'triangles')
    return [np.concatenate(z).astype('f8') if np.ndim(z[0]) > 1 else np.array(z, 'f8').ravel() for z in (P, N, W, S, UV)], np.array(solid)

def loose(k):
    """One broken block that lies about (half a size of 1): corners, flat normals, worn, uv. Rockfall strews them before the opening."""
    r = np.random.default_rng(600 + k); P, N, W, UV = [], [], [], []
    for j in range(2 if k % 2 else 1):
        f = chunk(r, r.uniform(.8, 1.1) * (1 - .35 * j), r.uniform(.55, 1.2) * (1 - .3 * j), r.uniform(1.2, 1.9), r.normal(0, .25, 2))
        turn = np.linalg.qr(np.eye(3) + r.normal(0, .35 * j, (3, 3)))[0]; off = np.array([.8 * j, -.3 * j, .75])
        if np.linalg.det(turn) < 0: turn[0] *= -1
        for m, c, w in f:
            m = turn @ m; c = c @ turn.T + off
            for i in range(1, len(c) - 1):
                t = c[[0, i, i + 1]]
                if np.cross(t[1] - t[0], t[2] - t[0]) @ m < 0: t = t[::-1]
                a = np.argsort(-np.abs(m))[1:]; a.sort()
                P.append(t); N.append(np.repeat(m[None], 3, 0)); W.append([w] * 3); UV.append(t[:, a] * 1.9 + 11. * k)
    return np.concatenate(P), np.concatenate(N), np.array(W).ravel(), np.concatenate(UV)
