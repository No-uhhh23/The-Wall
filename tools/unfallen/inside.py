"""The inside of the Unfallen: the lined road and the great hall, the way up to
the crest, and the second titan's arm that stands in the hall.

    python3 tools/unfallen/wave.py && python3 tools/unfallen/inside.py [lining] [arm] [shaft], then pack.gd

Same frame as wave.py (its node stands at Unfallen.AT). Surfaces are drawn
from inside, so normals look into the air. Colour: r = height over the road / 160,
g = 0 road tunnel .. 1 hall, b = open air behind the skin (creases).
"""
import os, sys
import numpy as np
import bpy  # noqa: brings mathutils
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.path.join(HERE, "..", "sculpt")]
import wave as W
from sculpt import nets, adjacency, Ball, Loft, Animal, A
from monuments import noise, mesh, wear
from scipy import ndimage as nd

HALL = (0.0, 100.0, -190.0)      # floor of the hall
HALL_TOP = 168.0
R_AT = ((-20, 50), (0, 50), (22, 47.5), (60, 45), (100, 48), (125, 49), (145, 41), (158, 26), (HALL_TOP, 13), (190, 12.5), (230, 12.5))


def smin(a, b, k):
    g = np.maximum(k - np.abs(a - b), 0) / k
    return np.minimum(a, b) - g * g * k * .25


def lining(h, detail):
    ax = [np.arange(-62, 62 + h, h), np.arange(26, 292, h), np.arange(-640, 90, h)]
    X, Y, Z = np.meshgrid(*ax, indexing="ij")
    ry = W.road_y(Z[0, 0])[None, None, :]
    t = np.sqrt((X / W.ARCH[0]) ** 2 + ((Y - ry + 1) / W.ARCH[1]) ** 2)
    d = (t - 1) * np.minimum(W.ARCH[0], W.ARCH[1]) * .95
    r = np.hypot(X - HALL[0], Z - HALL[2])
    k = np.array(R_AT, float)
    prof = nd.gaussian_filter1d(np.interp(np.arange(-20, 230, 1.), k[:, 0], k[:, 1]), 5)
    R = np.interp(Y - HALL[1], np.arange(-20, 230, 1.), prof)
    hall = (r - R) * .9
    F = smin(d, hall, 9.0)
    if detail:
        # Water wound round the hall: ropes that climb as they turn.
        a = np.arctan2(Z - HALL[2], X)
        lift = (Y - HALL[1]) / 34
        u = a / (2 * np.pi) * 9 + lift * 2.2
        warp = noise(ax, .035, 5, 2)
        rope = 1 - np.abs(np.sin(np.pi * (u + warp * .5)))
        rope2 = 1 - np.abs(np.sin(np.pi * (u * 2.6 + warp * 1.1 + .3)))
        hallness = np.clip((d - hall) / 14 + .5, 0, 1)
        F = F + hallness * (1.9 * (rope ** 2 - .35) + .8 * (rope2 ** 2 - .35))
        # The tunnel: long flutes with the flow, and slow swellings.
        fl = noise((ax[0], ax[1], ax[2] * .12), .16, 9, 3)
        F = F + (1 - hallness) * .8 * fl + .35 * noise(ax, .11, 11, 2)
    F = nd.gaussian_filter(F, .6)
    V, I = nets(F)
    nb = adjacency(I, len(V)); V = V * .4 + .6 * nb(V)
    G = [nd.sobel(F, i) for i in range(3)]
    N = np.stack([nd.map_coordinates(g, V.T, order=1, mode="nearest") for g in G], 1)
    N /= np.linalg.norm(N, axis=1)[:, None] + 1e-9
    P = np.array([a[0] for a in ax]) + V * h
    # Keep what lies inside the wave, between the two mouths.
    w = np.load(os.path.join(W.OUT, "wave.npz"))
    ang = lambda p: np.degrees(np.arctan2(p[:, 1] - W.road_y(p[:, 2]) + 1, p[:, 0] * W.ARCH[1] / W.ARCH[0]))
    an = np.linspace(-14, 194, 90)
    aa = np.where(ang(P) < -90, ang(P) + 360, ang(P)).clip(-14, 194)
    south = np.interp(aa, an, w["south"][:, 2]); north = np.interp(aa, an, w["north"][:, 2])
    ok = (P[:, 2] < south + .4) & (P[:, 2] > north - .4) & (P[:, 1] < HALL[1] + 176) & (P[:, 1] > W.road_y(P[:, 2]) - 5)
    I = I[ok[I].all(1)]
    used, inv = np.unique(I, return_inverse=True)
    P, N, I = P[used], -N[used], inv.reshape(-1, 3)
    I = wind(P, N, I)
    hall_c = np.clip((np.abs(P[:, 0]) - 11) / 10, 0, 1) * (np.abs(P[:, 2] - HALL[2]) < 60)
    hall_c = np.maximum(hall_c, np.clip((P[:, 1] - 120) / 12, 0, 1))
    col = np.stack([np.clip((P[:, 1] - W.road_y(P[:, 2])) / 200, 0, 1), hall_c, 0 * hall_c + 1, 0 * hall_c + 1], 1)
    # along the wall / up it, metres / 10
    around = np.arctan2(P[:, 2] - HALL[2], P[:, 0]) * 46
    uv = np.stack([np.where(hall_c > .5, around, P[:, 2]) / 10, (P[:, 1] - W.road_y(P[:, 2])) / 10], 1)
    return P, N, I, col, uv


def wind(P, N, I):
    g = np.cross(P[I[:, 1]] - P[I[:, 0]], P[I[:, 2]] - P[I[:, 0]])
    bad = (g * N[I[:, 0]]).sum(1) < 0
    I = I.copy(); I[bad] = I[bad][:, ::-1]
    return I


# --- the way up -------------------------------------------------------------------

def shaft_path(n=120, room=False):
    """From the hall's throat to just under the crest, down the middle of the wave's body."""
    from mathutils.bvhtree import BVHTree
    from mathutils import Vector
    d = np.load(os.path.join(W.OUT, "wave.npz")); cx, cy, cz = d["spot"]
    tree = BVHTree.FromPolygons([tuple(p) for p in d["v"]], [tuple(f) for f in d["f"]])
    pts, wide = [[0, 262, -190], [0, 285, -190]], [12.5, 13]
    for y in np.arange(330, cy - 110, 40.):
        x = W.lean(np.array(y)) + (cx - W.lean(np.array(cy))) * W.smooth(300, 900, np.array(y)) + 16 * np.sin((y - 285) / 150)
        back = tree.ray_cast(Vector((x, y, -900)), Vector((0, 0, 1)), 2000)[0]
        face = tree.ray_cast(back + Vector((0, 0, 1.5)), Vector((0, 0, 1)), 2000)[0]
        z0, z1 = back[2], face[2]
        sides = [tree.ray_cast(Vector((x, y, (z0 + z1) / 2)), Vector((k, 0, 0)), 400)[3] or 400 for k in (-1, 1)]
        pts.append([x, y, (z0 + z1) / 2]); wide.append(min((z1 - z0) / 2 - 9, min(sides) - 9, 38))
    pts += [[cx, cy - 60, cz], [cx, cy - 1.0, cz]]; wide += [min(18, wide[-1]), 6.5]
    pts = np.array(pts, float)
    pts[2:-2, 2] = np.convolve(np.pad(pts[2:-2, 2], 1, mode="edge"), np.ones(3) / 3, "valid")
    t = np.linspace(0, len(pts) - 1, n)
    path = W.spline(pts, t)
    return (path, np.interp(t, np.arange(len(pts)), wide)) if room else path


def shaft():
    p, wide = shaft_path(150, True)
    s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])
    t = np.gradient(p, axis=0); t /= np.linalg.norm(t, axis=1)[:, None]
    u = np.cross(t, [0, 0, 1.]); u /= np.linalg.norm(u, axis=1)[:, None]; v = np.cross(t, u)
    sides = 28
    a = np.linspace(0, 2 * np.pi, sides + 1)
    S = s[:, None]; Aa = a[None, :]
    rad = np.repeat(wide[:, None], sides + 1, 1)
    # wound like the hall
    turn = Aa * 5 + S / 21
    rad = rad * (.92 + .05 * np.abs(np.sin(turn)) + .04 * np.sin(Aa * 2 - S / 60))
    P = p[:, None] + (u[:, None] * np.cos(Aa)[..., None] + v[:, None] * np.sin(Aa)[..., None]) * rad[..., None]
    n = np.cross(np.gradient(P, axis=0), np.gradient(P, axis=1)); n /= np.linalg.norm(n, axis=-1, keepdims=True)
    to = p[:, None] - P; n *= np.sign((n * to).sum(-1, keepdims=True))
    f = W.grid_faces(len(p), sides + 1)
    P = P.reshape(-1, 3); n = n.reshape(-1, 3)
    col = np.tile([.45, 1., 0., 1.], (len(P), 1))       # b = 0: by its own UV
    col[:, 0] = np.repeat(.50 + .42 * (s / s[-1]) ** 1.5, sides + 1)             # lighter toward the top
    uv = np.stack([np.repeat(a[None] * 30 / 10, len(p), 0).ravel(), np.repeat(s[:, None] / 10, sides + 1, 1).ravel()], 1)
    return P, n, wind(P, n, f), col, uv


# --- the arm ------------------------------------------------------------------------
S = 14.0         # metres to a unit
PALM = 206.0     # height of the palm's plane


def arm(h, detail=True):
    """A right hand, palm up and closed round what it caught, on a raised forearm.
    Hand space: x across the palm, y toward the fingers, f out of the palm (up)."""
    L = Loft
    a = Animal("arm"); add = lambda s, k=.05, cut=False: a.add("b", s, k, cut=cut)
    add(L([(0, -.52, -.03, .33, .24, .24), (0, -.10, 0, .37, .23, .21), (0, .12, 0, .47, .22, .20), (-.01, .45, .0, .54, .18, .18), (-.01, .66, .02, .50, .15, .15)]), .06)
    add(L([(0, -.30, -.02, .33, .24, .25), (0, -.66, -.10, .31, .27, .27), (0, -.86, -.38, .31, .29, .28), (0, -.93, -.85, .35, .33, .31), (.02, -.93, -1.7, .43, .40, .37),
           (.03, -.90, -2.9, .47, .43, .41), (.02, -.86, -4.2, .42, .40, .38), (0, -.82, -5.6, .37, .36, .35), (0, -.80, -7.9, .44, .42, .42)]), .10)
    add(Ball((.32, .06, .13), (.21, .36, .17)), .09); add(Ball((-.32, .02, .10), (.18, .36, .15)), .09)
    # two tendons down the inside of the wrist
    for x in (-.09, .09):
        add(L([(x, -.30, .18, .035, .05, .05), (x * 1.2, -.62, .13, .035, .05, .05), (x * 1.6, -.70, -.35, .03, .05, .05), (x * 2, -.62, -1.0, .03, .05, .05)]), .10)
    F4 = [(-.40, .60, .80, .108, .74), (-.14, .68, .98, .120, .66), (.13, .70, 1.05, .124, .60), (.39, .66, .96, .120, .68)]
    for x, y, ln, g, cu in F4:
        p, ang = A([x, y - .12, .02]), 0.
        rows = [(*p, g, g * 1.05, g)]
        for j, (seg, bend) in enumerate(((.46, .55), (.31, 1.0), (.24, .75))):
            for s in (.5, 1.):
                ang += cu * bend * .5
                p = p + A([x * -.10 * seg * (j > 0) + x * .05 * (j == 0), np.cos(ang), np.sin(ang)]) * (ln * seg * .5 + (.06 if j == 0 else 0))
                k = g * (1.05 if s == 1. else .90) * (1 - .10 * j)
                rows.append((*p, k, k, k))
        q = p + A([0, np.cos(ang), np.sin(ang)]) * .06
        rows.append((*q, g * .55, g * .5, g * .5))
        add(L(rows), .035)
        nail = p + A([0, np.cos(ang), np.sin(ang)]) * -.02 + A([0, np.sin(ang), -np.cos(ang)]) * g * .78
        add(Ball(tuple(nail), (g * .55, .05, .05)), .02)
        add(Ball((x, y + .02, -.12), (.10, .11, .07)), .05)
    add(L([(.34, -.04, .06, .17, .15, .15), (.60, .20, .20, .155, .14, .14), (.74, .44, .40, .13, .12, .12), (.76, .60, .56, .135, .125, .12), (.70, .78, .74, .11, .10, .10), (.66, .86, .82, .05, .05, .05)]), .07)
    add(L([(-.46, .42, .22, .30, .018, .018), (0, .36, .20, .30, .018, .018), (.44, .50, .22, .20, .018, .018)]), .03, True)
    add(L([(-.40, .24, .22, .2, .016, .016), (0, .16, .20, .2, .016, .016), (.20, .02, .24, .16, .016, .016)]), .03, True)

    def relief(ax, F):
        X, Y, Z = np.meshgrid(*ax, indexing="ij")
        # three broad rings round the forearm, as its sibling wears in the Ashen Reach
        G = F.copy()
        for z0, w in ((-1.75, .10), (-2.05, .05), (-5.2, .13)):
            c = np.abs(Z - z0 - .02 * np.sin(X * 7 + Y * 3)) - w
            G = np.minimum(G, np.maximum(F - .05, c))
        # long splits where the light went in, healed at the edges
        cr = np.abs(noise(ax, .55, 41, 3, (1, 1, .35)))
        G = G + np.clip(.035 - cr, 0, .035) * 1.1 * (F > -.12)
        beds = noise(ax, 1.1, 83, 2, (.35, .35, 3.2)) * .016
        return G + beds + wear(ax, 84, .055) - F
    lo, hi = (-.86, -1.55, -7.8), (1.06, 1.75, 1.10)
    P, N, I, cav = mesh(a, h, lo, hi, relief if detail else None, soft=.6)
    place = lambda q, off: np.stack([-(q[:, 1] - off * .25) * (S if off else 1), q[:, 2] * (S if off else 1) + off * PALM, -q[:, 0] * (S if off else 1) + off * HALL[2]], 1)
    P, N = place(P, 1), place(N, 0)
    return P, N, wind(P, N, I), np.stack([cav, cav * 0, cav * 0, cav * 0 + 1], 1), None


def main():
    want = sys.argv[1:] or ["lining", "arm", "shaft"]
    out = lambda n: os.path.join(W.OUT, n + ".glb")
    if "lining" in want:
        m = lining(1.7, True); W.write_glb(out("lining"), [("Lining", *m)]); print("lining", len(m[2]), m[0].min(0), m[0].max(0))
        m = lining(3.4, False); W.write_glb(out("lining_hull"), [("LiningHull", *m)]); print("hull", len(m[2]))
    if "shaft" in want:
        m = shaft(); W.write_glb(out("shaft"), [("Shaft", *m)]); print("shaft", len(m[2]))
        np.savetxt(os.path.join(W.OUT, "path.txt"), shaft_path(24), "Vector3(%.1f, %.1f, %.1f),")
    if "arm" in want:
        m = arm(.034); W.write_glb(out("arm"), [("Arm", *m)]); print("arm", len(m[2]), m[0].min(0), m[0].max(0))
        m = arm(.062, False); W.write_glb(out("arm_hull"), [("ArmHull", *m)]); print("arm hull", len(m[2]))


if __name__ == "__main__":
    main()
