"""python people.py out.bin [body] [garb_shadow traveler ...] [--sex=male] [--slot=chest]
Bodies and outfits, ready for bake_people.gd. No names = everything."""
import sys, time
from tailor import *
try: import armory
except ImportError: armory = None

ROOT = "res://models/people/"


def body(book, sex):
    c = Cut(sex); H = c.H; c.skin(.0032)
    K = lambda P: np.concatenate([P * [1, 1, -1], np.zeros((len(P), 1))], 1)
    col = lambda ao: np.stack([np.ones(len(ao))] * 3 + [ao], 1)
    # Legs and hands are always in boots, hose and gloves: they are left out. The rest is
    # drawn in a few millimetres wherever clothes lie, so it never shows through them: only the neck is always bare.
    y = c.P[:, 1]; out = (c.P - H.wrist) @ H.down; P0 = c.P - c.N * (.0055 * ss(H.neck + .01, H.neck - .03, y) * (1 - .65 * ss(-.01, .03, out)))[:, None]
    keep = (y > H.hip - .20) & (np.abs(c.P[:, 0]) * H.down[0] + (y - H.sh[1]) * H.down[1] - H.sh[0] * H.down[0] < H.d["upper"] + H.d["fore"] * .93); I = c.I[keep[c.I].all(1)]; u, I = np.unique(I, return_inverse=True); c.P, c.N, c.I, c.cav, c.B, c.W, P0 = c.P[u], c.N[u], I.reshape(-1, 3), c.cav[u], c.B[u], c.W[u], P0[u]
    book.mesh(ROOT + "body_%s.res" % sex, [("skin", 4000, dict(P=P0, N=c.N, I=c.I, C=col(c.cav), K=K(c.P), B=c.B, W=c.W))],
              [[k, p, [v[0], v[1], -v[2]]] for k, (p, v) in H.body.pivots.items()])
    P, N, I, ao = H.skull.build(h=.0021, lo=(-.02, H.head - .05, -.14), hi=(.12, H.head + .25, .15)); o = H.body.pivots["head"][1]
    P2, N2, I2 = H.eyes(); Z = np.ones(len(P2))
    book.mesh(ROOT + "head_%s.res" % sex, [("skin", 6500, dict(P=P - o, N=N, I=I, C=col(ao), K=K(P))), ("eyes", 0, dict(P=P2 - o, N=N2, I=I2, C=col(Z), K=K(P2)))])


def lily_head(book):
    """Lily's head: the female skull with a smooth, featureless face; her face is Noah's model sheet,
    painted on by apothecary_body.gdshader. The eye surface is kept (hidden inside) so materials line up."""
    H = Human("female", smooth=True); K = lambda P: np.concatenate([P * [1, 1, -1], np.zeros((len(P), 1))], 1)
    col = lambda ao: np.stack([np.ones(len(ao))] * 3 + [ao], 1)
    P, N, I, ao = H.skull.build(h=.0021, lo=(-.02, H.head - .05, -.14), hi=(.12, H.head + .25, .15)); o = H.body.pivots["head"][1]
    P2, N2, I2 = H.eyes(); P2 = P2 - [0, 0, .02]; Z = np.ones(len(P2))
    book.mesh(ROOT + "head_lily.res", [("skin", 6500, dict(P=P - o, N=N, I=I, C=col(ao), K=K(P))), ("eyes", 0, dict(P=P2 - o, N=N2, I=I2, C=col(Z), K=K(P2)))])


def main():
    args = [a for a in sys.argv[2:] if not a.startswith("--")]; sexes = [a[6:] for a in sys.argv if a.startswith("--sex=")] or ["male", "female"]; slots = [a[7:] for a in sys.argv if a.startswith("--slot=")]
    book = Book(); t = time.time()
    for sex in sexes:
        if not args or "body" in args: body(book, sex)
        if sex == "female" and (not args or "lily" in args): lily_head(book)
        names = [n for n in armory.SETS if not args or n in args] if armory else []
        if not names: continue
        cut = Cut(sex)
        for n in names:
            tris = {}
            pieces = armory.make(cut, n); openness(pieces)
            if slots: pieces = [p for p in pieces if p.name in slots]
            for p in pieces: tris[p.name] = book.piece(ROOT + "%s_%s_%s.res" % (n, p.name, sex), p)
            print(sex, n, sum(tris.values()), tris, "%.0fs" % (time.time() - t), flush=True)
    book.save(sys.argv[1]); print("%.0fs" % (time.time() - t))


main()
