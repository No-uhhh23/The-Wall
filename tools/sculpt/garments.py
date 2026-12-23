"""Patterns shared by every outfit: coats, plates, boots, gloves, hair. Each lays
one garment on a Piece (tailor.py); armory.py picks, colours and combines them.
Angles and heights are the surfaces' own (see tailor.py)."""
from contextlib import contextmanager
from tailor import *

GOLD = "#dca94a"
SLOTS = ["head", "chest", "hands", "legs", "feet"]
SH = {"shoulder_*": .62, "chest": .38}      # what rides on the shoulder follows the arm most of the way


@contextmanager
def both(p, bone=None):
    """Right side, mirrored to the left."""
    a, b = p.mir, p.bone; p.mir, p.bone = True, bone or p.bone
    yield p
    p.mir, p.bone = a, b


def point(a, at=0., w=60.):
    """1 at angle `at`, falling straight to 0 at `w` degrees away: a pointed hem."""
    d = np.abs((np.asarray(a) - at + 180) % 360 - 180); return np.clip(1 - d / w, 0, 1)


def peaks(a, every, phase=0.):
    """A zigzag / petal hem: 1 at every `every` degrees."""
    x = ((np.asarray(a) - phase) / every) % 1; return np.abs(x * 2 - 1)


def creases(a, x, lean=.5):
    """Soft rucks in loose cloth: x counts them along the limb; they run askew and never all the way round."""
    r = np.radians(a); return np.sin(2 * np.pi * (x + lean * np.sin(r + .7))) * (.55 + .45 * np.sin(r * 2 + x * 1.9))


class Outfit:
    def __init__(s, cut):
        s.c, s.H = cut, cut.H; s.T, s.A, s.G, s.F, s.Hd, s.Hm = cut.torso, cut.arm, cut.leg, cut.foot, cut.head, cut.helm
        s.head, s.chest, s.hands, s.legs, s.feet = [Piece(cut, k, "head" if k == "head" else None) for k in SLOTS]; s.girl = cut.H.F
        s.SK = skirt_weights(cut.H); s.wear(.6, .5)

    def wear(s, worn, mud=0., tone=None):
        """How old and how dusty everything laid from here on is."""
        for p in (s.head, s.chest, s.hands, s.legs, s.feet): p.worn, p.mud, p.tone = worn, mud, worn if tone is None else tone

    def pieces(s): return [p for p in (s.head, s.chest, s.hands, s.legs, s.feet) if p.q]

    # --- chest -------------------------------------------------------------------
    def shirt(s, col, v0=-.16, v1=.97, off=.003, **kw): s.chest.wrap(s.T, v0, v1, off=off, nu=36, nv=12, edges=kw.pop("edges", ""), lip=False, col=col, **kw); s.under = s.chest.q[-1]

    def tuck_shirt(s, f):
        """Sinks the shirt where the yoke and the sleeve tops lie over it: at the same height its colour cut through them in slivers."""
        q = s.under; P = np.stack([np.abs(q[0][:, 0]), q[0][:, 1], q[0][:, 2]], 1)
        t = (P - s.H.sh) @ s.H.down; m = np.maximum(f(P), ss(-.004, .022, t) * ss(.30, .20, t / s.H.d["upper"])); q[0] = q[0] - q[1] * (.013 * m)[:, None]

    def slope(s, drop=.023):
        """Lets the shoulders fall away from the neck, every layer of the piece together: the arm's own swell stands as high as the collar."""
        for q in s.chest.q:
            P = q[0]; x = np.abs(P[:, 0]) - s.H.sh[0]; y = P[:, 1] - s.H.sh[1]; w = drop * ss(-.095, .012, x) * ss(-.060, .042, y); n = q[1] + 0.
            q[0] = P + np.stack([-.80 * np.sign(P[:, 0]) * w * ss(-.005, .045, x), -w, 0 * w], 1)
            n[:, 0] += np.sign(P[:, 0]) * .40 * w / drop * n[:, 1]; q[1] = n / (np.linalg.norm(n, axis=1)[:, None] + 1e-9)

    def sleeves(s, col, v0=-.11, v1=1.86, puff=0., cuff=0., off=.0035, p=None, over=True, fold=0., **kw):
        """fold: how deep loose cloth creases at the elbow and above the cuff."""
        o = lambda a, v: off + .0035 * np.exp(-((v - 1) / .14) ** 2) + puff * np.exp(-((v - .22) / .30) ** 2) + cuff * ss(1.1, 1.9, v) + (creases(a, 3.1 * v + .55 * np.sin(v * 5.3), .42) * fold * (1.3 * np.exp(-((v - 1.02) / .24) ** 2) + .8 * np.exp(-((v - 1.72) / .18) ** 2) + .25) if fold else 0)
        with both(p or s.chest): (p or s.chest).wrap(s.A, v0, v1, off=o, nu=20 if fold else 14, nv=34 if fold else 14, edges="b", col=col, **kw)
        if over and v0 < .1: s.yoke(col, kind=kw.get("kind", "cloth"), pat=kw.get("pat", "none"), tc=kw.get("tc") if kw.get("pat") else None)

    def yoke(s, col, **kw):
        """Over the tops of the shoulders, where the bodice and the sleeves do not reach."""
        H = s.H
        def f(P): t = (P - H.sh) @ H.down; v = (P[:, 1] - H.hip) / s.c.L; return ss(.30, .20, t / H.d["upper"]) * ss(.66, .74, v) * ss(1.02, .96, v) * ss(.012, .04, P[:, 0])
        if getattr(s, "under", None) is not None: s.tuck_shirt(f)
        P, N, I = s.c.shell(("chest", "shoulder", "spine", "neck"), f)
        with both(s.chest): s.chest.add(P, N, I, col, uv=np.stack([P[:, 0], P[:, 2] - P[:, 1] * .7], 1), **kw)

    def bell(s, col, length=.62, a0=24, flare=.12, split=True, hem=None, top=.20, off=.012, folds=0, amp=0., tc=None, tw=.006, sway=.45, back=.35, nv=17, lining=None, **kw):
        """The old plain coat skirts, smooth or evenly rippled. Lily's alone."""
        S = s.c.skirt(top=top, length=length, flare=flare, off=off, folds=folds, amp=amp, pw=1.25, back=back); hem = hem or (lambda a: .86 + .14 * point(a, 150, 90))
        kw = dict(dict(nu=22, nv=nv, edges="bs", tc=tc, tw=tw, back=True, bone=s.SK, col=col), **kw)
        if split:
            with both(s.chest, s.SK): s.chest.wrap(S, 0, hem, a0, 178.5, **kw)
        else: kw["nu"] = 46; s.chest.wrap(S, 0, hem, a0, 360 - a0, **kw)
        return S

    def coat(s, col, length=.62, a0=24, flare=.12, split=True, hem=None, top=.20, off=.012, folds=11, amp=.034, seed=1, vent=None, tc=None, tw=.006, back=.35, nv=16, nu=None, lining=None, turn=0., gather=.15, **kw):
        """Coat skirts from the waist, open in front at a0, hanging in folds of their own. split: a vent behind,
        its edges tucked in. lining: the colour inside. turn: the front corners are buttoned back and show it."""
        S = s.c.drape(top=top, length=length, flare=flare, off=off, folds=folds, amp=amp, seed=seed, vent=(.045 if vent is None else vent) if split else 0., open_=a0, back=back, gather=gather); hem = hem or (lambda a: .90 + .10 * point(a, 150, 100))
        kw = dict(dict(nv=nv, edges="bs", tc=tc, tw=tw, back=True, bone=s.SK, col=col), **kw)
        if lining: kw["inside"] = lining
        n = nu or max(int(folds * 3.4), 20)
        if split:
            with both(s.chest, s.SK): s.chest.wrap(S, 0, hem, a0, 179.2, **{**kw, "nu": n})
        else: s.chest.wrap(S, 0, hem, a0, 360 - a0, **{**kw, "nu": n * 2})
        if turn:
            with both(s.chest, s.SK): s.chest.panel(S, [(a0 + .5, .10, 1), (a0 + 3, .30), (a0 + 26 * turn, .84, 1), (a0 + 2, .93, 1)], off=.004, thick=.003, bulge=.004, res=.020, col=lining or col, tc=tc, tw=tw * .7, kind=kw.get("kind", "cloth"), bone=s.SK); q, nn = S.at(a0 + 24 * turn, .82, .010); s.chest.stud(q[0], nn[0], .0065, col=tc or GOLD, bone=s.SK)
        return S

    def lapels(s, col, tc, w=15, v0=.22, v1=.95, at=0, off=.010, **kw):
        """Two long revers folding back from the closing line."""
        with both(s.chest): s.chest.panel(s.T, [(at + 1.5, v0, 1), (at + w * .55, v0 + .18), (at + w, v0 + .36, 1), (at + w + 14, v1 - .16, 1), (at + w + 4, v1 - .10, 1), (at + w + 12, v1, 1), (at + 14, v1, 1), (at + 5, v0 + .36)], off=off, col=col, tc=tc, tw=.0035, **kw)

    def breast(s, col, tc, low=.14, high=.84, wide=78, off=.008, ridge=.007, bulge=.004, pat="filigree", tw=.006, back=True, waist=.34, **kw):
        """A fitted breastplate drawn to a point over the belly, and its back."""
        s.chest.panel(s.T, [(0, high - .05, 1), (16, high - .005), (36, high + .045, 1), (54, high - .06), (wide, .62), (wide + 2, .48), (wide - 8, waist + .02, 1), (40, waist - .07), (0, low, 1)], sym=True, off=off, ridge=ridge, bulge=bulge, col=col, tc=tc, tw=tw, pat=pat, kind=kw.pop("kind", "metal"), res=.016, **kw)
        if back:
            q = [(0, high + .04), (30, high + .05, 1), (58, high - .08), (180 - wide - 6, .60), (180 - wide - 4, waist + .04, 1), (48, waist - .02), (0, waist - .12, 1)]
            s.chest.panel(s.T, [(180 - a, *r) for a, *r in q] + [(180 + a, *r) for a, *r in reversed(q[1:-1])], off=off, bulge=bulge, col=col, tc=tc, tw=tw, pat="none", kind="metal", res=.02, **kw)

    def belt(s, col, v=.21, w=.028, tilt=0., tc=None, gem=None, buckle="#d9a84d", off=.013, kind="leather", p=None, **kw):
        p = p or s.chest; h = w / s.c.L / 2; f = lambda a: v + tilt * np.sin(np.radians(a))
        p.wrap(s.T, lambda a: f(a) - h, lambda a: f(a) + h, off=off, nu=36, nv=3, col=col, kind=kind, tc=tc, tw=.003 if tc else 0, **kw)
        if gem: p.gem_on(s.T, 0, v, off=off + .004, r=w * .42, col=gem, setting=buckle)
        elif buckle: p.buckle(s.T, 0, v, off=off + .004, w=w * 1.1, h=w * 1.15, col=buckle)

    def collar(s, col, h=.085, lean=.25, gap=24, back=.35, tc=None, tw=.005, low=.91, p=None, peak=0., **kw):
        C = s.c.collar(low=low, h=h, lean=lean, back=back); (p or s.chest).wrap(C, -.12, lambda a: 1 + peak * point(a, gap, 40) + peak * point(a, -gap, 40), gap, 360 - gap, off=0, nu=26, nv=6, edges="bs", col=col, tc=tc, tw=tw, back=True, **{"bone": {"chest": .75, "neck": .25}, **kw}); return C

    def pauldron(s, col, tc, r=(.072, .070, .066), n=3, drop=.16, flare=.008, tip=.30, pat="filigree", gem=None, side=0, spread=112, up=.62, kind="metal", tw=.005, lift=0., p=None, **kw):
        """A small dome and pointed lames down the arm. side: 0 both, 1 right, -1 left only."""
        p = p or s.chest; H = s.H; r = np.maximum(r, (.070, .068, .062)); c = H.sh + A([.004, -.003 + lift, 0]); D = s.c.cap(c, (np.sin(up), np.cos(up), 0), (np.cos(up), -np.sin(up), 0), r)
        def lay():
            for i in range(n - 1, -1, -1):
                v = .10 + drop * i; o = lambda a, vv, i=i, v=v: .010 + .003 * (n - i) + flare * ss(v, v + drop * 1.5, vv)
                p.wrap(s.A, v, lambda a, v=v: v + drop * (1.05 + tip * 1.6 * point(a, 0, 80)), -spread, spread, off=o, nu=16, nv=4, col=col, tc=tc, tw=tw, kind=kind, edges="bs", bone=SH, back=True, pat="none", **kw)
            p.wrap(D, .03, lambda a: .98 + tip * point(a, 0, 62), off=0, nu=24, nv=7, col=col, tc=tc, tw=tw, kind=kind, pat=pat, bone=SH, edges="b", **kw)
            if gem: q, nn = D.at(0, .62, .002); p.gem(q[0], nn[0], r=.0085, col=gem, setting=tc, bone=SH)
        s.one_side(p, lay, side); return D

    def one_side(s, p, lay, side):
        if side == 0:
            with both(p): lay()
        else:
            k = len(p.q); n0 = p.n; lay()
            if side < 0: s.flip(p, k)

    def flip(s, p, k):
        """Carries everything laid since entry k over to the left side."""
        keys = s.H.keys; sw = [keys.index(b[:-2] + {"_r": "_l", "_l": "_r"}[b[-2:]]) if b[-2:] in ("_r", "_l") else i for i, b in enumerate(keys)]
        for q in p.q[k:]: q[0] = q[0] * [-1, 1, 1]; q[1] = q[1] * [-1, 1, 1]; q[8] = None if q[8] is None else q[8][:, sw]

    def cape(s, col, tc=None, hem=None, side=0, p=None, sway=.6, tw=.007, nu=20, nv=14, a0=-90, a1=90, mantle=None, **kw):
        geo = {**dict(folds=8, amp=.030, seed=2), **{k: kw.pop(k) for k in ("top", "length", "width", "flare", "depth", "trail", "folds", "amp", "shift", "seed") if k in kw}}; nu = max(nu, int(geo["folds"] * 5)); S = s.c.cape(**geo); p = p or s.chest
        p.wrap(S, 0, hem or (lambda a: 1 + 0 * a), a0, a1, off=0, nu=nu, nv=nv, edges="bs", col=col, tc=tc, tw=tw, sway=lambda u, t: free(t * geo.get("length", 1.)) * min(sway / .5, 1), drape=2, **{"bone": s.hang, **kw}); return S

    def hang(s, P):
        t = ss(s.H.chest, s.H.hip - .1, P[:, 1]); return {"chest": 1 - t * .5, "hips": t * .5}

    # --- things that make one outfit unlike the next ---------------------------------
    def back(s, col, tc, style="blades", kind="metal", pat="none", off=.009, **kw):
        """The back of a breastplate. blades: a plate over each shoulder blade and a spine of lames; lames: broad
        bands down the back; laced: two halves drawn together over the shirt; yoke: a short plate across the shoulders."""
        p, T = s.chest, s.T; kw = dict(col=col, tc=tc, tw=.0045, kind=kind, pat=pat, res=.018, **kw)
        if style == "blades":
            for i in range(5): v = .70 - .108 * i; p.panel(T, [(180 - 21, v, 1), (180 + 21, v, 1), (180 + 19 - i, v - .09), (180, v - .155, 1), (180 - 19 + i, v - .09)], off=off + .0008 * (5 - i), **kw)
            with both(p): p.panel(T, [(176, .90, 1), (150, .92), (126, .84, 1), (104, .66), (102, .50, 1), (124, .44), (150, .54), (173, .70, 1)], off=off + .005, bulge=.010, **kw)
            with both(p): p.panel(T, [(98, .60, 1), (150, .50), (164, .34, 1), (160, .20, 1), (100, .24, 1)], off=off - .003, bulge=.003, **{**kw, "pat": "none"})
        elif style == "lames":
            for i in range(6): v = .86 - .112 * i; p.wrap(T, v, lambda a, v=v: v - .118 - .022 * point(a, 180, 60), 100, 260, off=lambda a, vv, i=i: off + .0012 * (6 - i), nu=22, nv=3, col=col, tc=tc, tw=.004, kind=kind, pat=pat, edges="b", back=False)
        elif style == "laced":
            with both(p): p.panel(T, [(174, .88, 1), (140, .93, 1), (112, .78), (98, .52), (102, .22, 1), (174, .17, 1), (168, .50)], off=off, bulge=.003, **kw)
            for i in range(7): v = .26 + .09 * i; q = [(174, v), (180, v + .035), (186, v + .07)]; p.line(T, q, off=off + .007, r=.0017, col="#c9b48a", kind="cloth"); p.line(T, [(360 - a, b) for a, b in q], off=off + .008, r=.0017, col="#c9b48a", kind="cloth")
        elif style == "yoke":
            p.panel(T, [(180, .92, 1), (140, .95, 1), (112, .84), (106, .68, 1), (142, .62), (180, .52, 1), (218, .62), (254, .68, 1), (248, .84), (220, .95, 1)], off=off + .002, bulge=.004, **kw)

    def spaulder(s, col, tc, r=.070, side=0, lames=2, rim=.006, kind="metal", pat="none", drop=.13, reach=.96, **kw):
        """A round shoulder: one deep hammered dome with a rolled rim, broad smooth lames under it. No points."""
        H = s.H; r = max(r, .068); D = s.c.cap(H.sh + A([.004, -.002, 0]), (.50, .87, 0), (.87, -.50, 0), (r, r * .98, r * .93))
        def lay():
            for i in range(lames - 1, -1, -1): v = .16 + drop * i; s.chest.wrap(s.A, v, v + drop * 1.25, -118, 118, off=lambda a, vv, i=i, v=v: .010 + .0025 * (lames - i) + .005 * ss(v, v + drop, vv), nu=18, nv=4, col=col, tc=tc, tw=.003, kind=kind, bone=SH, back=True, edges="bs", **kw)
            s.chest.wrap(D, .03, reach, off=0, nu=26, nv=8, col=col, kind=kind, pat=pat, bone=SH, back=True, edges="b", **kw)
            s.chest.tube([tuple(D.at(a, reach, .001)[0][0]) + (rim,) for a in range(-180, 181, 15)], 6, 40, col=tc, kind=kind, bone=SH)
        s.one_side(s.chest, lay, side); return D

    def flaps(s, col, tc, side=0, n=3, kind="leather", w=52, drop=.13, stud=None, off=.012, col2=None, **kw):
        """Broad tongues of leather or cloth laid over the shoulder, stitched along the edge."""
        def lay():
            for i in range(n - 1, -1, -1): v = -.08 + drop * i; q = w + 9 * i; s.chest.panel(s.A, [(-q, v, 1), (q, v, 1), (q * 1.02, v + drop * .9), (q * .55, v + drop * 1.55), (-q * .55, v + drop * 1.55), (-q * 1.02, v + drop * .9)], off=off + .004 * (n - i), bulge=.004, res=.017, col=col, col2=col2, tc=tc, tw=.0035, tm=0, kind=kind, bone=SH, back=True, **kw)
            if stud:
                for i in range(n):
                    for a in (-34, 34): q, m = s.A.at(a, -.08 + drop * (i + .55), off + .004 * (n - i) + .008); s.chest.stud(q[0], m[0], .0042, col=stud, bone=SH)
        s.one_side(s.chest, lay, side)

    def bracer(s, col, tc, style="laced", v0=1.34, v1=1.88, kind="leather", cord="#c9b48a", **kw):
        """Forearms. laced: a hide cuff drawn shut on the inside; strapped: a plate on two buckled straps; wound: strips of cloth."""
        p = s.hands; b = {"elbow_*": 1.}
        with both(p):
            if style == "wound":
                for i in range(7): f = v0 + (v1 - v0) * i / 7; p.wrap(s.A, lambda a, f=f, i=i: f + .028 * np.sin(np.radians(a) + i * 1.3), lambda a, f=f, i=i: f + .10 + .028 * np.sin(np.radians(a) + i * 1.3), off=.0055 + .0014 * (i % 2), nu=14, nv=2, col=col if i % 2 else tc, kind="cloth")
                return
            if style == "laced":
                p.wrap(s.A, v0, v1, off=lambda a, v: .0065 + .004 * ss(v0 + .14, v0, v) + .002 * ss(v1 - .1, v1, v), nu=18, nv=6, col=col, tc=tc, tw=.004, tm=0, kind=kind, back=True, **kw)
                for i in range(5): v = v0 + .06 + (v1 - v0 - .10) * i / 5; p.line(s.A, [(-108, v), (-90, v + .035), (-72, v + .07)], off=.012, r=.0014, col=cord, kind="cloth"); p.line(s.A, [(-72, v), (-90, v + .035), (-108, v + .07)], off=.0125, r=.0014, col=cord, kind="cloth")
            if style == "strapped":
                p.panel(s.A, [(50, v0, 1), (112, v0 - .05), (170, v0 + .02, 1), (160, (v0 + v1) / 2), (142, v1, 1), (78, v1, 1), (60, (v0 + v1) / 2)], off=.010, bulge=.004, res=.016, col=col, tc=tc, tw=.004, kind=kind, back=True, **kw)
                for v in (v0 + .12, v1 - .10): p.wrap(s.A, v, v + .045, off=.008, nu=16, nv=2, col="#4a3323", kind="leather"); p.buckle(s.A, -40, v + .022, off=.012, w=.012, h=.015, col=tc)

    def patch(s, p, surf, a, v, w, h, col, thread="#d8c8a4", tilt=0., off=.004, bone=None, kind="cloth"):
        """A mended place: a square of other cloth, whipped down by hand."""
        kw = {} if bone is None else {"bone": bone}; c = [(-w, h, 1), (w, h * .9, 1), (w * .94, -h, 1), (-w * 1.04, -h * .93, 1)]; q = [(a + x + tilt * y / h * w, v + y, k) for x, y, k in c]
        p.panel(surf, q, off=off, thick=.0016, res=.02, col=col, kind=kind, **kw); M = A([np.radians(1) * surf.ma, surf.mv])
        for (x0, y0, _), (x1, y1, _) in zip(q, q[1:] + q[:1]):
            L = np.linalg.norm((A([x1, y1]) - A([x0, y0])) * M); n = max(int(L / .011), 2); d = (A([x1, y1]) - A([x0, y0])) * M / L; m = A([-d[1], d[0]]) / M
            for i in range(n): t = (i + .5) / n; e = A([x0 + (x1 - x0) * t, y0 + (y1 - y0) * t]); p.line(surf, [tuple(e - m * .0035), tuple(e + m * .0035)], off=off + .0022, r=.0007, n=2, sides=3, col=thread, kind="cloth", **kw)

    def chain(s, p, pts, r=.0028, col="#8d8a86", every=.0125, **kw):
        """Links along a hanging line of points."""
        P = spline(A(pts), 200); L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]); n = max(int(L[-1] / every), 1)
        for i in range(n):
            q = A([np.interp(L[-1] * (i + .5) / n, L, P[:, k]) for k in range(3)]); d = A([np.interp(L[-1] * (i + .9) / n, L, P[:, k]) for k in range(3)]) - q; d /= np.linalg.norm(d) + 1e-9; u = np.cross(d, (0, 0, 1) if i % 2 else (.7, 0, .7)); u /= np.linalg.norm(u) + 1e-9
            p.tube([tuple(q + d * every * .62 * np.cos(t) + u * r * 1.25 * np.sin(t)) + (r * .42,) for t in np.linspace(0, 2 * np.pi, 7)], 4, 8, up=tuple(np.cross(d, u)), col=col, kind="metal", **kw)

    def hung(s, a, v, off=.045):
        """A point at the belt for things that hang there."""
        return s.T.at(a, v, off)[0][0]

    def book(s, at, w=.030, h=.042, t=.013, col="#5a3428", page="#d9cba6", yaw=0., bone={"hips": 1.}, p=None):
        """A small clasped book."""
        at = A(at); u = A([np.cos(yaw), 0, -np.sin(yaw)]); n = A([np.sin(yaw), 0, np.cos(yaw)]); p = p or s.chest
        def slab(c, x, y, z, col, kind): p.tube([tuple(c - [0, y, 0]) + (.001,), tuple(c - [0, y * .99, 0]) + (x,), tuple(c + [0, y * .99, 0]) + (x,), tuple(c + [0, y, 0]) + (.001,)], 4, 4, up=tuple(u + n), flat=1., col=col, kind=kind, bone=bone)
        for z in (-t * .5, t * .5): p.blade([tuple(at + n * z - [0, h, 0]) + (w, .0022), tuple(at + n * z) + (w, .0022), tuple(at + n * z + [0, h, 0]) + (w, .0022)], n, n=3, col=col, kind="leather", bone=bone)
        p.blade([tuple(at - u * .002 - [0, h * .93, 0]) + (w * .9, t * .42), tuple(at - u * .002) + (w * .9, t * .42), tuple(at - u * .002 + [0, h * .93, 0]) + (w * .9, t * .42)], n, n=3, col=page, kind="cloth", bone=bone); p.stud(at + n * (t * .5 + .002) + u * w * .8, n, .004, col="#b08d4a", bone=bone)

    def lantern(s, at, r=.018, h=.050, frame="#4a4640", light="#e8b45a", glow=.55, bone={"hips": 1.}, p=None):
        """A small caged light with a peaked cap and a ring."""
        at = A(at); p = p or s.chest; up = (0, 0, 1); k = dict(up=up, col=frame, kind="metal", bone=bone)
        p.tube([tuple(at + [0, y, 0]) + (q,) for y, q in ((-h * .5, r * .35), (-h * .42, r * .62), (0, r * .70), (h * .38, r * .55), (h * .5, r * .2))], 8, 8, up=up, col=light, kind="glow", glow=glow, bone=bone)
        p.tube([tuple(at + [0, y, 0]) + (q,) for y, q in ((-h * .66, r * .3), (-h * .62, r * 1.05), (-h * .50, r * 1.05), (-h * .48, r * .4))], 8, 6, **k); p.tube([tuple(at + [0, y, 0]) + (q,) for y, q in ((h * .46, r * .5), (h * .48, r * 1.12), (h * .62, r * .8), (h * .90, r * .14), (h * .98, r * .12))], 8, 8, **k)
        for i in range(4): t = i * np.pi / 2 + .5; e = A([np.cos(t), 0, np.sin(t)]) * r * .95; p.tube([tuple(at + e - [0, h * .52, 0]) + (r * .09,), tuple(at + e + [0, h * .50, 0]) + (r * .09,)], 4, 2, **k)
        p.tube([tuple(at + [np.cos(t) * r * .30, h * 1.18 + np.sin(t) * r * .30, 0]) + (r * .07,) for t in np.linspace(0, 6.283, 9)], 4, 10, **k)

    # --- hands ---------------------------------------------------------------------
    def gloves(s, col, cuff=None, tc=None, v0=1.28, flare=.014, kind="leather", plates=None, point_=.18, pat="none", grow=.0026, cuffkind="metal", knuckle=None, **kw):
        """A fine glove, a flared cuff or vambrace, and plates over the back of the hand."""
        p = s.hands; p.glove(grow, col=col, kind=kind, **kw); H = s.H
        with both(p): p.wrap(s.A, 1.62, 2.08, off=.0032, nu=14, nv=4, col=col, kind=kind, edges="", lip=False)
        if cuff:
            with both(p): p.wrap(s.A, lambda a: v0 - point_ * point(a, 0, 70), 1.93, off=lambda a, v: .006 + flare * ss(1.6, v0 - .1, v), nu=18, nv=7, col=cuff, tc=tc, tw=.005, kind=cuffkind, pat=pat, back=True)
        if plates:
            k = .86 if H.F else 1.
            h = lambda o, t, f: tuple(H.wrist + H.out * o * k + H.down * t + H.fwd * f * k)
            with both(p, "hand_*"):
                p.blade([h(.026, -.020, .002) + (.012, .004), h(.031, .020, .002) + (.027 * k, .006), h(.037, .058, .002) + (.034 * k, .007), h(.038, .084, .002) + (.026 * k, .005), h(.036, .096, .002) + (.004, .002)], H.out, col=plates, kind="metal", tc=tc, tw=.003)
                for f, l in ((.0295, .95), (.0105, 1.05), (-.0085, 1.), (-.0265, .86)):
                    p.blade([h(.034, .082, f) + (.007, .003), h(.034, .096, f) + (.0085, .0045), h(.026, .082 + .030 * l, f) + (.0075, .004), h(.010, .082 + .042 * l, f) + (.003, .002)], H.out, n=6, col=plates, kind="metal")
                if knuckle: p.gem(h(.0405, .046, .002), H.out, r=.008, col=knuckle, setting=tc or "#d9a84d")

    def elbow(s, col, tc, r=.040, p=None, spike=0., **kw):
        p = p or s.hands; E = s.H.elbow; D = s.c.cap(E + s.H.out * .002, s.H.out * .5 - s.H.fwd * .85, s.H.down, (r * 1.15, r, r * .95))
        with both(p, {"elbow_*": .5, "shoulder_*": .5}):
            p.wrap(D, .03, lambda a: .92 + .25 * point(a, 0, 60) + .25 * point(a, 180, 60), off=0, nu=16, nv=5, col=col, tc=tc, tw=.004, kind="metal", back=True, **kw)
            if spike: q, n = D.at(0, .02, 0); q, n = q[0], n[0]; p.blade([tuple(q) + (.014, .009), tuple(q + n * spike * .5 + s.H.down * -.006) + (.009, .006), tuple(q + n * spike - s.H.down * .02) + (.001, .001)], s.H.out, col=tc, kind="metal")

    # --- legs ------------------------------------------------------------------------
    def trousers(s, col, v1=1.94, off=.003, loose=0., stripe=None, p=None, **kw):
        p = p or s.legs; o = lambda a, v: off + loose * np.exp(-((v - .95) / .5) ** 2) * (1 + .12 * np.sin(v * 38 + a * .05))
        with both(p): p.wrap(s.G, -.03, v1, off=o if loose else off, nu=18, nv=20 if loose else 16, edges="", lip=False, col=col, **kw)
        p.wrap(s.T, -.19, .22, off=off + .001, nu=32, nv=6, edges="", lip=False, col=col, **kw)
        H = s.H; P, N, I = s.c.shell(("hips", "thigh", "spine"), lambda P: ss(H.hip - .20, H.hip - .12, P[:, 1]) * ss(H.hip + .13, H.hip + .07, P[:, 1]))
        with both(p): p.add(P, N, I, col, uv=np.stack([P[:, 0], P[:, 1]], 1), kind=kw.get("kind", "cloth"), pat=kw.get("pat", "none"), tc=kw.get("tc"))
        if stripe:
            with both(p): p.line(s.G, [(90, v) for v in np.linspace(.0, v1 - .05, 9)], off=off + loose + .002, r=.0022, col=stripe, kind="metal")

    def cuisse(s, col, tc, v0=.22, v1=.84, a=62, at=18, pat="filigree", off=.009, **kw):
        with both(s.legs): s.legs.panel(s.G, [(at, v0 - .07, 1), (at + a * .62, v0 + .02), (at + a, v0 + .16, 1), (at + a * .86, (v0 + v1) / 2), (at + a * .6, v1 - .05, 1), (at, v1 + .03, 1), (at - a * .6, v1 - .05, 1), (at - a * .86, (v0 + v1) / 2), (at - a * .92, v0 + .16, 1), (at - a * .5, v0 + .02)], off=off, bulge=.005, ridge=0, col=col, tc=tc, tw=.005, pat=pat, kind=kw.pop("kind", "metal"), res=.017, **kw)

    def knee(s, col, tc, r=.050, gem=None, wing=0., **kw):
        K = s.H.knee; D = s.c.cap(K + A([0, 0, .004]), (0, .10, 1), (0, 1, 0), (r * 1.25, r * .92, r * .95)); p = s.legs
        with both(p, {"knee_*": .5, "thigh_*": .5}):
            p.wrap(D, .03, lambda a: .86 + .42 * point(a, 0, 55) + .30 * point(a, 180, 55), off=0, nu=20, nv=6, col=col, tc=tc, tw=.005, kind="metal", back=True, **kw)
            if wing: p.blade([tuple(K + A([.040, .0, .008])) + (.016, .004), tuple(K + A([.058, .022, -.012])) + (.018, .003), tuple(K + A([.066, .052, -.045]) * [1, wing, wing]) + (.001, .001)], (1, 0, .2), col=col, kind="metal", tc=tc, tw=.003)
            if gem: q, n = D.at(0, .02, .001); p.gem(q[0], n[0], r=.0085, col=gem, setting=tc)

    # --- feet --------------------------------------------------------------------------
    def nose(s, p, F, col, sole, kind, end=1):
        """Closes the toe (end 1) or the heel (end -1) of a boot, rounded: upper above, sole below."""
        m = 24; a = np.linspace(-180, 180, m + 1); low = np.abs(a) > 106
        R, N = F.at(a, np.full(m + 1, .982 if end > 0 else .012), np.where(low, .0076, .0036)); c = R[:-1].mean(0); rows, nn = [R - [0, 0, .004 * end]], [N]
        for t in (.35, .65, .88, 1.):
            g = np.sqrt(max(1 - t * t, 0)); P = c + (R - c) * g; P[:, 2] = c[2] + .012 * end * t + (R[:, 2] - c[2]) * g; P[:, 1] -= .002 * t
            n = N * g + A([0, 0, end]) * t; rows.append(P); nn.append(n / np.linalg.norm(n, axis=1)[:, None])
        k = m + 1; I = [[i * k + j, i * k + j + 1, (i + 1) * k + j] for i in range(4) for j in range(m)] + [[i * k + j + 1, (i + 1) * k + j + 1, (i + 1) * k + j] for i in range(4) for j in range(m)]
        C = np.where(np.tile(low, 5)[:, None], rgb(sole), rgb(col)); p.add(np.concatenate(rows), np.concatenate(nn), I, C, kind=kind, bone="ankle_*")

    def boots(s, col, top=1.18, sole="#2a1d1a", tc=None, heel=.052, cuff=None, kind="leather", dip=.10, plate=None, ptc=None, pat="none", toe=None, flare=.006, strap=None, wedge=False, **kw):
        """A tall fitted boot on a heel (`wedge`: a broad soft one); `plate` adds a greave and sabaton lames."""
        p = s.feet; G, F, H = s.G, s.F, s.H; x = H.hipj[0]; q = .94 if H.F else 1.
        hem = lambda a: top - dip * point(a, 0, 100) + dip * .3 * point(a, 180, 80)
        with both(p):
            p.wrap(G, hem, 1.97, off=lambda a, v: .006 + flare * ss(top + .25, top - .1, v), nu=18, nv=12, col=col, tc=tc, tw=.005 if tc else 0, kind=kind, back=True, edges="t", pat=pat, **kw)
            p.wrap(F, .0, .985, off=.003, nu=18, nv=12, col=col, kind=kind, edges="", lip=False, bone="ankle_*", **kw)
            p.wrap(F, .02, .99, 108, 252, off=lambda a, v: .0075, nu=9, nv=12, col=sole, kind="leather", edges="", bone="ankle_*")
            if wedge: p.tube([(x, .060, -.050, .034 * q), (x, .030, -.046, .036 * q), (x, .002, -.044, .037 * q)], 12, 6, up=(0, 0, 1), col=sole, kind="cloth", bone="ankle_*"); p.tube([(x, .040, -.030, .026 * q), (x, .020, .006, .022 * q), (x, .010, .040, .012 * q)], 10, 6, col=sole, kind="cloth", bone="ankle_*")
            else: p.tube([(x, .046, -.044, .022 * q), (x, .026, -.050, .022 * q), (x, .0, -.052, .020 * q)], 10, 5, up=(0, 0, 1), col=sole, col2=sole, kind="leather", bone="ankle_*")
            y_, z_, r_ = (.002, -.044, .037 * q) if wedge else (.0, -.052, .020 * q); p.tube([(x, y_ + .001, z_, r_), (x, y_ + .0002, z_, r_ * .5), (x, y_ - .0005, z_, .0006)], 12 if wedge else 10, 3, up=(0, 0, 1), col=sole, kind="leather", bone="ankle_*")          # the heel has a bottom
            s.nose(p, F, col, sole, kind); s.nose(p, F, col, sole, kind, -1)
            if cuff: p.wrap(G, lambda a: hem(a) - .01, lambda a: hem(a) + .15, off=lambda a, v: .015 + .006 * ss(top + .2, top, v), nu=18, nv=3, col=cuff, tc=tc, tw=.004 if tc else 0, kind=kind)
            if strap:
                for v in (1.55, 1.78): p.wrap(G, v, v + .035, off=.010, nu=14, nv=2, col=strap, kind="leather"); p.buckle(G, 70, v + .017, off=.013, w=.014, h=.018)
            if plate:
                ptc = ptc or tc
                p.panel(G, [(0, top - .14, 1), (34, top - .02), (66, top + .10, 1), (58, 1.5), (46, 1.80), (40, 1.93, 1), (0, 1.99, 1), (-40, 1.93, 1), (-46, 1.80), (-58, 1.5), (-66, top + .10, 1), (-34, top - .02)], off=.0125, ridge=.006, rw=20, bulge=.003, col=plate, tc=ptc, tw=.005, kind="metal", pat="filigree" if pat == "none" else pat, res=.017)
                for i in range(5):
                    v0 = .36 + .125 * i; p.wrap(F, v0, lambda a, v0=v0: v0 + .10 + .075 * point(a, 0, 70), -92, 92, off=.0105 - .0012 * i, nu=12, nv=3, col=plate, tc=ptc, tw=.0028, kind="metal", bone="ankle_*")
            if toe: p.wrap(F, lambda a: .80 - .05 * point(a, 0, 60), .99, -100, 100, off=.006, nu=12, nv=4, col=toe, kind="metal", bone="ankle_*", edges="t")

    # --- head ----------------------------------------------------------------------------
    def hairline(s, a):
        return np.interp(np.abs((np.asarray(a, float) + 180) % 360 - 180), [0, 25, 48, 66, 84, 104, 130, 180], [.80, .78, .70, .54, .50, .40, .12, .02])

    def scalp(s, col, col2=None, off=.007): s.head.wrap(s.Hd, s.hairline, .985, off=lambda a, v: off + .004 * ss(.5, .9, v), nu=30, nv=9, edges="", lip=False, col=col, col2=col2, kind="hair", gp=.7)

    def lock(s, a0, v0, a1, v1, tip=(0, -.1, 0), w=.016, th=.006, off=.011, col="#333333", col2=None, curl=0., sway=0., p=None, kind="hair", lift=0., **kw):
        """One sharp lock of hair combed along the skull from (a0, v0) to (a1, v1), then off by `tip`."""
        t = np.linspace(0, 1, 4); a, v = a0 + (a1 - a0) * t, v0 + (v1 - v0) * t; P, N = s.Hd.at(a, v, off); P = P + N * (lift * np.sin(t * np.pi))[:, None]; tip = A(tip); e = P[-1]; side = np.cross(N[-1], tip); side /= np.linalg.norm(side) + 1e-9
        rows = [tuple(q) + (w * f, th * f) for q, f in zip(P, (.35, .75, 1., 1.))] + [tuple(e + tip * .35 + side * curl * .5 + N[-1] * .004) + (w * .85, th * .9), tuple(e + tip * .7 + side * curl) + (w * .5, th * .6), tuple(e + tip + side * curl * .4) + (.0006, .0005)]
        (p or s.head).blade(rows, N[2], n=14, col=col, col2=col2, kind=kind, sway=sway, **kw)

    def tail(s, at, pts, n=6, w=.02, spread=.02, col="#333333", col2=None, sway=.25, seed=1, kind="hair"):
        """A ponytail or a loose fall: n locks from one root following pts (offsets)."""
        r = np.random.default_rng(seed); at = A(at)
        for i in range(n):
            j = (r.random(3) - .5) * 2 * spread; k = .75 + .4 * r.random(); rows = [tuple(at + j * .25) + (w * .5, w * .3)]
            for q, o in enumerate(pts): f = (q + 1) / len(pts); rows.append(tuple(at + A(o) * (1 if f < 1 else k) + j * f) + ((w, w * .95, w * .7)[min(q, 2)] * (1 if f < 1 else .04), w * .32 * (1 if f < 1 else .06)))
            s.head.blade(rows, (j[0] * 8, .3, -1), n=16, col=col, col2=col2, kind=kind, sway=np.tile(sway * np.linspace(0, 1, 16) ** 1.5, 8))

    def hd(s, x, y, f):
        """A point about the head: metres from the middle of the skull."""
        return (x, s.H.head + .105 + y, f)

    def mane(s, col, col2, sides=.0, back=.05, fringe=.8, part=0., w=.019, lift=.006, n=17, spike=0., seed=3, fall=0.):
        """A head of hair combed from a parting: locks round the sides and back, then a fringe.
        sides / back: how far locks hang past the hairline (metres); fringe 0..1; spike: how far locks stand off."""
        r = np.random.default_rng(seed); s.scalp(col, col2, off=.006)
        for q in range(2):
            for i, a in enumerate(np.linspace(-172, 172, n)):
                if abs(a) < 52: continue
                a = a + (r.random() - .5) * 8 + q * 9; near = .55 + .43 * ss(75, 140, abs(a)); f = ss(60, 170, abs(a)); ln = (sides * (1 - f) + back * f) * (.8 + .4 * r.random()) + .02; x, z = np.sin(np.radians(a)), np.cos(np.radians(a))
                out = spike * (.6 + .8 * r.random()); v1 = float(s.hairline(a)) + .05 + q * .16
                s.lock(part * (1 - ss(75, 140, abs(a))) + (a - part * (1 - ss(75, 140, abs(a)))) * near, .95 - .04 * q, a, v1, tip=(x * (.012 + out), -ln + out * .4, z * (.012 + out) - .012), w=w, col=col, col2=col2, lift=lift + spike * .2, off=.010 + .004 * q, curl=.006 * (r.random() - .5), sway=np.tile(fall * np.linspace(0, 1, 14) ** 2, 8))
        if fringe:
            for a, x, ln in ((-46, -.9, 1.25), (-30, -.5, .95), (-14, -.2, .8), (4, .1, .62), (20, .35, .85), (36, .7, 1.05), (52, 1., 1.35)):
                s.lock(part + (a - part) * .35, .94, a, .80 - .06 * abs(x), tip=(.018 * x, -.055 * ln * fringe, .006 - .012 * abs(x)), w=w * .78, col=col, col2=col2, lift=lift + .006, off=.013, curl=.005 * np.sign(x + .01))

    def lily_hair(s, col, col2):
        """Long and full: a swept fringe, side locks to the jaw, layers down the back, a braid, daisies."""
        r = np.random.default_rng(4); s.scalp(col, col2, off=.012); s.close(s.Hd, .985, .015, rise=.002, col=col, kind="hair", glow=.05); p = s.head; H = s.H
        k = dict(col=col, col2=col2, soft=.55, kind="hair", glow=.05)
        def strand(a0, v0, a1, v1, drop, w, off=.014, lift=.012, sway=.0, th=.35, n=16):
            """Combed over the skull from (a0, v0) to (a1, v1), then falling through the `drop` offsets."""
            t = np.linspace(0, 1, 5); P, N = s.Hd.at(a0 + (a1 - a0) * t, v0 + (v1 - v0) * t, off); P = P + N * (lift * np.sin(t * np.pi) - .012 * (t == 0))[:, None];
            rows = [tuple(q) + (w * f, w * th * f) for q, f in zip(P, (.45, .8, 1., 1.05, 1.05))]; m = len(drop)
            rows += [tuple(P[-1] + A(d)) + (w * g, w * th * g) for d, g in zip(drop, [1. - .35 * i / max(m - 1, 1) for i in range(m - 1)] + [.03])]
            ups = np.concatenate([N, np.tile(N[-1] + [0, .15, 0], (m, 1))]); p.blade(rows, ups, n=n, sway=np.tile(sway * np.linspace(0, 1, n) ** 2, 8), **k)
        # down the back, three layers, the outer ones shorter
        for q, (ln, w, cnt) in enumerate(((.46, .030, 10), (.37, .027, 9), (.27, .024, 9))):
            for a in np.linspace(98, 262, cnt):
                a = a + (r.random() - .5) * 9; l = ln * (.88 + .24 * r.random()); x = np.sin(np.radians(a)); wave = .012 * (r.random() - .5)
                strand(180 + (a - 180) * .45, .945, a, .34 + .05 * q, [(x * .012, -l * .24, -.030), (x * .026 + wave, -l * .52, -.066), (x * .022 - wave, -l * .80, -.074), (x * .034 + wave, -l, -.060)], w, off=.013 + .006 * q, sway=.12, n=20)
        # framing the face
        for q in (1, -1):
            strand(14 * q, .93, 66 * q, .62, [(.006 * q, -.050, .006), (.004 * q, -.105, .016), (-.006 * q, -.150, .022)], .0175, off=.015, sway=.05)
            strand(18 * q, .935, 82 * q, .60, [(.008 * q, -.06, .002), (.010 * q, -.14, .008), (.002 * q, -.215, .020)], .020, off=.016, sway=.07)
            strand(26 * q, .94, 100 * q, .56, [(.008 * q, -.05, -.004), (.014 * q, -.13, -.004), (.008 * q, -.20, .004)], .022, off=.015, sway=.07)
        # the fringe, swept from a parting on her left
        for a0, a1, v1, ln, x, w in ((-9, -60, .70, .062, -.6, .0120), (-11, -47, .74, .052, -.8, .0135), (-12, -34, .76, .046, -.7, .0130), (-13, -22, .78, .050, -.4, .0125), (-13, -10, .78, .042, .1, .0115),
                                     (-11, 2, .78, .054, .5, .0130), (-9, 15, .78, .046, .7, .0125), (-8, 28, .76, .054, .9, .0135), (-7, 41, .74, .050, .9, .0130), (-5, 56, .70, .066, .7, .0125)):
            strand(a0, .94, a1, v1, [(.004 * x, -ln * .40, .004 - .006 * abs(a1) / 60), (.010 * x, -ln * .75, .003 - .010 * abs(a1) / 60), (.018 * x, -ln, -.001 - .012 * abs(a1) / 60)], w, off=.017 + .002 * (r.random() - .5), lift=.012, n=16)
        # the braid over her left shoulder: three strands crossing down a path
        path = spline([(-.070, H.head + .060, -.030), (-.088, H.head - .005, .000), (-.092, H.head - .070, .052), (-.080, H.head - .150, .098), (-.074, H.head - .235, .118), (-.074, H.head - .300, .112)], 60); t = np.linspace(0, 1, 60)
        for j in range(3):
            ph = t * 2 * np.pi * 4.2 + j * 2 * np.pi / 3; w = .0155 * (1 - .35 * t)
            q = path + np.stack([np.sin(ph) * w, 0 * t, np.sin(2 * ph) * w * .55], 1); p.tube(np.concatenate([q, (.0125 * (1 - .35 * t))[:, None]], 1), 8, 60, col=col, col2=col2, kind="hair", glow=.04, sway=np.repeat(.10 * t ** 2, 8))
        e = path[-1]
        for x in (-.010, 0, .010): p.blade([tuple(e) + (.008, .006), tuple(e + [x * .8, -.030, .004]) + (.011, .007), tuple(e + [x * 1.4, -.070, .0]) + (.0006, .0005)], (0, 0, 1), n=9, sway=.12, **k)
        p.tube([tuple(e + [0, .010, 0]) + (.0125,), tuple(e + [0, -.004, 0]) + (.0125,)], 8, 4, col="#4f7d4a", kind="satin", sway=.10)
        for x in (-1, 1): p.blade([tuple(e + [0, .002, .010]) + (.003, .003), tuple(e + [x * .018, .012, .014]) + (.010, .003), tuple(e + [x * .030, .004, .012]) + (.004, .002)], (0, 0, 1), n=7, col="#4f7d4a", kind="satin", sway=.10)
        # daisies above her right ear, two more in the braid
        def daisy(at, n, rr, c="#ffffff"):
            n = A(n) / np.linalg.norm(n); u = np.cross(n, [0, 1, 0]); u /= np.linalg.norm(u); v = np.cross(n, u); at = A(at)
            for i in range(9):
                g = i * 2 * np.pi / 9; d = u * np.cos(g) + v * np.sin(g); p.blade([tuple(at + d * rr * .2) + (rr * .14, .0012), tuple(at + d * rr * .65 + n * rr * .12) + (rr * .27, .0014), tuple(at + d * rr + n * rr * .05) + (rr * .12, .0008)], n, n=5, col=c, kind="satin")
            p.stud(at + n * rr * .10, n, rr * .30, col="#f5b62e")
        for a, v, rr, c in ((58, .80, .021, "#ffffff"), (76, .74, .016, "#e9dcff"), (46, .89, .014, "#fff2c8")):
            q, n = s.Hd.at(a, v, .036 - .018 * ss(.80, .88, v)); daisy(q[0], n[0], rr, c)
        for a, v, x in ((70, .86, .020), (64, .70, .022), (88, .80, .022)):
            q, n = s.Hd.at(a, v, .030); g = A([.2, x * 30 - .5, -.4]); g /= np.linalg.norm(g); p.blade([tuple(q[0]) + (.002, .001), tuple(q[0] + g * .017 + n[0] * .004) + (.008, .002), tuple(q[0] + g * .036) + (.0006, .0005)], n[0], n=7, col="#4f8a3c", col2="#9ccf5a", kind="satin")
        daisy(path[24] + [0, 0, .022], (-.2, .1, 1), .012)

    def horns(s, rows, col, col2=None, glow=0., glow2=None, sides=7, n=16, **kw):
        with both(s.head): s.head.tube([s.hd(*r[:3]) + (r[3],) for r in rows], sides, n, col=col, col2=col2, kind=kw.pop("kind", "bone"), glow=glow, glow2=glow2, gp=kw.pop("gp", 1.5), **kw)

    def hood(s, col, open_=50, peak=.05, off=.020, low=-.34, tc=None, flare=.02, kind="cloth", pat="none", **kw):
        """A deep cowl, its top drawn to a point behind."""
        b = lambda a: .5 - .5 * np.cos(np.radians(a)); o = lambda a, v: off + .62 * peak * np.exp(-((np.asarray(v) - .62) / .24) ** 2) * b(a) ** 2 + flare * ss(.15, -.3, v) + .0035 * np.sin(np.radians(a) * 5 + v * 6) * ss(.8, .2, v)
        s.head.wrap(s.Hm, lambda a: low + 0 * a, .985, open_, 360 - open_, off=o, nu=34, nv=17, edges="s", col=col, tc=tc, tw=.006 if tc else 0, kind=kind, pat=pat, back=True, **kw)
        s.head.wrap(s.Hm, .80, .985, -open_ - 1, open_ + 1, off=o, nu=14, nv=4, edges="t", col=col, tc=tc, tw=.006 if tc else 0, kind=kind, back=True)
        s.close(s.Hm, .985, o, rise=.014, col=col, kind=kind, pat=pat, tc=tc)

    def close(s, surf, v, off, a0=-180, a1=180, rise=.006, n=32, **kw):
        """Draws the open top of a hood or helm to a point."""
        P, N = surf.at(np.linspace(a0, a1, n), np.full(n, v), off); c = P.mean(0) + [0, rise, 0]; m = P * .5 + c * .5 + [0, rise * .55, 0]; V = np.concatenate([P, m, [c]]); up = A([0, 1., 0])
        nn = lambda Q, k: (lambda x: x / np.linalg.norm(x, axis=1)[:, None])((Q - c) * [1, 0, 1] / (np.linalg.norm((Q - c) * [1, 0, 1], axis=1)[:, None] + 1e-6) * k + up); Ns = np.concatenate([nn(P, .9), nn(m, .4), [up]]); i = np.arange(n - 1)
        s.head.add(V, Ns, np.concatenate([np.stack([i, i + 1, i + n], 1), np.stack([i + 1, i + n + 1, i + n], 1), np.stack([i + n, i + n + 1, 0 * i + 2 * n], 1)]), uv=V[:, [0, 2]], **kw)

    def mask(s, pts, col, tc=GOLD, off=.014, ridge=.012, rw=34, pat="none", kind="metal", tw=.0045, **kw):
        """A face plate over the smooth form of the head; remember its shape for slit()."""
        s.m = (off, ridge, rw); s.head.panel(s.Hm, pts, sym=True, off=off, ridge=ridge, rw=rw, col=col, tc=tc, tw=tw, pat=pat, kind=kind, back=True, res=.011, **kw)

    def slit(s, pts, col="#0d0a14", glow=0., up=.0012, sym=True, kind=None):
        off, ridge, rw = s.m; f = lambda: s.head.panel(s.Hm, pts, off=off + up, thick=.0032, ridge=ridge, rw=rw, res=.008, col=col, kind=kind or ("glow" if glow else "cloth"), glow=glow)
        if sym:
            with both(s.head): f()
        else: f()

    def shingle(s, p, surf, rows, every, a0, a1, ln, w, col, col2, off=.010, flare=.010, kind="metal", tc=None, th=.0035, bone=None, n=6, sway=0., grow=0., **kw):
        """Rows of overlapping leaves, feathers or scales. rows: heights, top first (laid bottom up)."""
        for k, v in reversed(list(enumerate(rows))):
            m = max(int(round((a1 - a0) / every)), 1); sh = (k % 2) * .5
            for i in range(m + (0 if k % 2 else 1)):
                a = a0 + (i + sh) * (a1 - a0) / m; L = (ln + grow * k) / surf.mv; t = np.array([0, .35, .75, 1.]); P, N = surf.at(np.full(4, a), v + L * t * np.sign(rows[-1] - rows[0] + 1e-6), lambda aa, vv: off + flare * t)
                p.blade([tuple(q) + (w * f, th * f) for q, f in zip(P, (.55, 1., .72, .03))], N[1], n=n, col=col, col2=col2, kind=kind, tc=tc, tw=.0025 if tc else 0, bone=bone, sway=np.tile(sway * np.linspace(0, 1, n), 8), **kw)

    def rope(s, p, surf, pts, r=.006, col="#c9a86a", **kw): p.line(surf, pts, r=r, col=col, n=len(pts) * 6, **kw)

    def pouch(s, a, v=.10, col="#5a3a28", tc=GOLD):
        q, n = s.T.at(a, v, .030); D = s.c.cap(q[0], n[0], (0, 1, 0), (.030, .026, .022)); s.chest.wrap(D, .03, 1.1, off=0, nu=12, nv=4, col=col, kind="leather", tc=tc, tw=.003, bone={"hips": 1.}); s.chest.gem_on(s.T, a, v, off=.050, r=.004, col=tc, glow=0., setting=None, bone={"hips": 1.})

    def tassel(s, p, at, ln=.10, col="#8e1f2c", cap=GOLD, bone=None):
        at = A(at); p.stud(at, (0, .2, 1), .007, col=cap, bone=bone)
        for x in (-.4, 0, .4): p.blade([tuple(at) + (.004, .003), tuple(at + [x * .02, -ln * .5, 0]) + (.006, .004), tuple(at + [x * .03, -ln, 0]) + (.003, .002)], (0, 0, 1), n=5, col=col, kind="satin", bone=bone, sway=.15)

    def tabard(s, col, tc, length=.5, w=19, kind="cloth", sway=.35, back=False, **kw):
        """A hanging front panel, pointed at the hem."""
        S = s.c.skirt(top=.10, length=length, flare=.07, off=.018); s.chest.wrap(S, 0, lambda a: .84 + .16 * point(a, 0, w), -w, w, nu=12, nv=11, off=.004, col=col, tc=tc, tw=.007, kind=kind, edges="bs", back=True, bone=s.SK, **kw)

    def tassets(s, col, tc, at, w=17, pat="filigree", **kw):
        """Long pointed hip plates, (angle, length) each, on both sides."""
        with both(s.chest, s.SK):
            for i, (a, ln) in enumerate(at): S = s.c.skirt(top=.15, length=ln, flare=.055, off=.024 + .003 * (i % 2)); s.chest.panel(S, [(a - w * .8, 0, 1), (a + w * .8, 0, 1), (a + w, .55), (a + w * .5, .86), (a, 1., 1), (a - w * .5, .86), (a - w, .55)], off=0, res=.022, ridge=0, bulge=.004, col=col, tc=tc, tw=.0045, kind="metal", pat=pat, back=True, **kw)
