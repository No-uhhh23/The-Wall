"""The suits the Armory shows are the ones it sells: tools/sculpt/armory.py's own
designs, laid out as plain meshes for room.py. Runs by itself (its modules share
names with lily_house's):  python3 suits.py <out.npz> <set,set>"""
import os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'sculpt'))
import numpy as np, armory, tailor
cut = tailor.Cut('male'); O = {}; H = cut.H; J = [i for i, k in enumerate(H.keys) if k.split('_')[0] in ('shoulder', 'elbow', 'hand', 'thumb', 'finger', 'fingers', 'wrist')]


def lower(P, N, W, deg=21.):
    """The arms, cut held out from the body, let down to hang."""
    w = W[:, J].sum(1)
    for s in (-1, 1):
        m = P[:, 0] * s > 0; a = -np.radians(deg) * w[m] * s; c, q = np.cos(a), np.sin(a); o = H.sh * [s, 1, 1]
        for X, at in ((P, o), (N, 0 * o)): x, y = X[m, 0] - at[0], X[m, 1] - at[1]; X[m, 0] = at[0] + x * c - y * q; X[m, 1] = at[1] + x * q + y * c

for n in sys.argv[2].split(','):
    for p in armory.make(cut, n):
        q = p.q; g = lambda i: np.concatenate([a[i] for a in q]); k = f'{n}/{p.name}/'
        P_, N_ = g(0).copy(), g(1).copy()
        if p.name in ('chest', 'hands'): lower(P_, N_, np.concatenate([a[8] for a in q]))
        O[k + 'P'] = P_.astype('f4'); O[k + 'N'] = N_.astype('f4'); O[k + 'F'] = g(2).astype('i4'); O[k + 'C'] = g(3).astype('f4'); O[k + 'UV'] = g(4).astype('f4'); O[k + 'D'] = g(5).astype('f4'); O[k + 'T'] = g(6).astype('f4'); O[k + 'X'] = g(7).astype('f4')
        print(n, p.name, len(O[k + 'F']), O[k + 'P'].min(0).round(2), O[k + 'P'].max(0).round(2), flush=True)
np.savez_compressed(sys.argv[1], **O)
