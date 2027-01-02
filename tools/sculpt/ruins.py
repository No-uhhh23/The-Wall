"""What the old builders left between the gates and the giants: real ruins, each from a free scan, a different one for each land.
Two units tall, x right, y up, their fronts toward -z, their feet carried on down so that they stand on slopes.

  bash tools/sculpt/bake_monuments.sh --wonders abbey rock_temple
"""
import numpy as np
from statues import read, fetch, weld, tidy, done, ss, join


def few(P, I, n):
    import fast_simplification
    P, I = fast_simplification.simplify(P.astype(np.float32), I.astype(np.int32), target_count=n); return P.astype(float), I.astype(int)


def whole(P, I, least):
    """Only the pieces with at least `least` of all faces: no crumbs hang in the air."""
    from scipy.sparse import coo_matrix; from scipy.sparse.csgraph import connected_components
    _, k = connected_components(coo_matrix((np.ones(len(I) * 2), (I[:, [0, 1]].ravel(), I[:, [1, 2]].ravel())), (len(P),) * 2))
    c = np.bincount(k[I[:, 0]], minlength=k.max() + 1); return tidy(P, I[c[k[I[:, 0]]] >= least * len(I)])


def turned(P, a):
    c, s = np.cos(a), np.sin(a); return P @ np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]]).T


def sunk(P, I, mid, reach, drop):
    """Only what stands within `reach` of a middle (shares of the size); toward that rim the ground dives under, so no cut edge shows."""
    a, b = P.min(0), P.max(0); w = (b - a)[[0, 2]].max(); c = a + (b - a) * [mid[0], 0, mid[1]]; d = P - c; t = np.arctan2(d[:, 2], d[:, 0])
    r = np.hypot(d[:, 0], d[:, 2]) / (w * reach * (1 + .07 * np.sin(3 * t + 1) + .04 * np.sin(8 * t))); P = P.copy(); P[:, 1] -= drop * (b - a)[1] * ss(.72, 1., r); return tidy(P, I[(r[I] < 1).all(1)])


def solid(P, I, back, thick=0.):
    """A scan of a front only: its rim is carried back to a plane `back` behind it and closed, so that it is a block and no shell.
    With `thick` the back follows the front at that distance."""
    e = np.sort(np.concatenate([I[:, [0, 1]], I[:, [1, 2]], I[:, [2, 0]]]), 1); d = np.concatenate([I[:, [0, 1]], I[:, [1, 2]], I[:, [2, 0]]])
    _, inv, n = np.unique(e, axis=0, return_inverse=True, return_counts=True); rim = d[n[inv.reshape(-1)] == 1]; m = len(P)
    Q = P.copy(); Q[:, 2] = back if thick == 0 else P[:, 2] - thick
    a, b = rim.T; side = np.concatenate([np.stack([a, a + m, b], -1), np.stack([b, a + m, b + m], -1)])
    return tidy(np.concatenate([P, Q]), np.concatenate([I, I[:, ::-1] + m, side]))


def crop(P, I, lo, hi):
    """Keeps what lies between two corners, given as shares of the whole size."""
    a, b = P.min(0), P.max(0); m = ((P >= a + (b - a) * lo) & (P <= a + (b - a) * hi)); return tidy(P, I[m.all(1)[I].all(1)])


def set_up(P, I, n, foot=.0, deep=.35):
    lo, hi = P.min(0), P.max(0); P = (P - [(lo[0] + hi[0]) / 2, lo[1], (lo[2] + hi[2]) / 2]) * 2. / (hi[1] - lo[1])
    P, I = few(P, I, n); P[:, 1] -= deep * ss(.06, .0, P[:, 1]); return P * [-1, 1, -1], I      # the scans look along +z, the game along -z


def abbey():
    """Verdant: a wall of an abbey church, its row of pointed windows open to the sky. (St. Mary's Abbey, York, scanned by mmauriello.)"""
    P, I = whole(*weld(*read(fetch("a4dafcba9bf149ba96e34e37c3885250"))), .30); d = P[:, [0, 2]] - P[:, [0, 2]].mean(0); v = np.linalg.eigh(d.T @ d)[1][:, 1]
    P = turned(P, np.arctan2(v[1], v[0]) + np.pi * (v[0] < 0)); return set_up(*solid(P, I, 0, .10 * np.ptp(P[:, 1])), 60000)


def cloister():
    """Glasswind: the corner of a cloister with stone tracery in its windows. (San Salvador de Ona, about 1505, scanned by iliedom.)"""
    P, I = whole(*weld(*read(fetch("69f4351215e84d3ca61feea9fe9890db"))), .02); P, I = crop(P, I, [.10, .225, 0], [1, .93, 1]); return set_up(*whole(P, I, .02), 60000)


def rock_temple():
    """Sunscar: a temple front cut into the living rock. (Ad-Dayr, Petra, from travellers' pictures, by miguelbandera.)"""
    P, I = whole(*weld(*read(fetch("56138c424a6740339767ce25a8ff2bb1"))), .02); P, I = crop(P, I, [.09, .03, 0], [.92, 1, .62]); P, I = whole(P, I, .05)
    return set_up(*solid(P, I, P[:, 2].min() - .15 * np.ptp(P[:, 0])), 46000)


def great_door():
    """Stonehorn: the round arch of a cathedral door, ring within ring. (Seu Vella, Lleida, 13th century, scanned by albert_sierra.)"""
    P, I = whole(*weld(*read(fetch("7f2279061a9d438a9270f788c110a431"))), .02); P, I = crop(P, I, [0, .03, 0], [1, 1, 1]); x = (P[:, 0] - P[:, 0].mean()) / np.ptp(P[:, 0]); h = (P[:, 1] - P[:, 1].min()) / np.ptp(P[:, 1])
    torn = .93 - .22 * ss(.10, .5, x) + .035 * np.round(1.5 * np.sin(x * 11 + 1) + np.sin(x * 29)); P, I = tidy(P, I[(h < torn)[I].all(1)])      # its upper corner has come down
    return set_up(*solid(*whole(P, I, .05), P[:, 2].min() - .02 * np.ptp(P[:, 0])), 36000)


def carved_cross():
    """Mirefen: the shaft of a carved cross, a thousand years in the rain. (Bakewell, 8th or 9th century, scanned by obscureed.)"""
    P, I = whole(*weld(*read(fetch("56638c29506a4da4a79c4c336740e60a"))), .02); P, I = crop(P, I, [.36, .13, .22], [.72, 1, .62]); return set_up(*whole(P, I, .2), 16000)


def stone_tomb():
    """Frostpeak: a grave house of great slabs. (Dolmen of Ca l'Arenes, scanned by miguelbandera.)"""
    P, I = whole(*weld(*read(fetch("3d6c997ff6084cad929f54a7d3348ab2"))), .02); return set_up(*sunk(P, I, (.55, .52), .27, .30), 24000)


def burnt_hold():
    """Ashen: a castle that burned out, its stair gable still up. (Ballycarbery, scanned by FUD-UJEP.)"""
    P, I = whole(*weld(*read(fetch("26ea562f32d54afe919b73486dbf7d53"))), .02); return set_up(*sunk(P, I, (.50, .47), .24, .35), 30000)


ALL = {k.__name__: (lambda f=k: done(*f()), 60000, 1400) for k in (abbey, cloister, rock_temple, great_door, carved_cross, stone_tomb, burnt_hold)}
