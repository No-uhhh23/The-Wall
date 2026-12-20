"""The people of The Wall: a slim, long-legged body (male and female) sculpted
from soft volumes, plus the fields that clothes and armour are cut to fit
(tailor.py, armory.py). Nothing here runs in the game; `bake_people.sh` does it all.

Space: x to the character's right, y up, f forward (the game's -Z), metres,
feet on y = 0. Parts are written for the right side and mirrored. Arms are
modelled held out (ARM radians) so the shoulders and armpits bend well; the
skeleton's pivots carry the same numbers as CharacterLook.DIMS.
"""
import numpy as np
from sculpt import *

ARM = .55      # how far the arms are held out from the sides in the sculpt

DIMS = {
    "male": dict(hip_y=1.00, spine_y=.05, chest_y=.19, shoulder=(.166, .175), neck_y=.235, neck=.075, upper=.285, fore=.255, leg_x=.086, thigh=.45, shin=.44),
    "female": dict(hip_y=.98, spine_y=.05, chest_y=.18, shoulder=(.142, .165), neck_y=.222, neck=.075, upper=.268, fore=.242, leg_x=.084, thigh=.44, shin=.43),
}


class Caps:
    """A round chain of capsules; rows x, y, f, radius."""
    def __init__(s, rows, n=0):
        R = spline(rows, n or (len(rows) - 1) * 4 + 1); s.C, s.r = R[:, :3], np.maximum(R[:, 3], .001)
        m = s.r.max(); s.lo, s.hi = s.C.min(0) - m, s.C.max(0) + m

    def __call__(s, p):
        best = np.full(len(p), 9.)
        for i in range(len(s.C) - 1):
            a, ab = s.C[i], s.C[i + 1] - s.C[i]
            t = np.clip((p - a) @ ab / (ab @ ab + 1e-12), 0, 1)
            best = np.minimum(best, np.linalg.norm(p - a - t[:, None] * ab, axis=1) - (s.r[i] * (1 - t) + s.r[i + 1] * t))
        return best


class Human:
    def __init__(s, sex, smooth=False):
        s.smooth = smooth   # a featureless soft face, for a painted face texture (Lily)
        s.sex = sex; s.d = d = DIMS[sex]; F = sex == "female"; s.F = F
        s.hip = d["hip_y"]; s.spine = s.hip + d["spine_y"]; s.chest = s.spine + d["chest_y"]
        s.sh = A([d["shoulder"][0], s.chest + d["shoulder"][1], 0]); s.neck = s.chest + d["neck_y"]; s.head = s.neck + d["neck"]
        s.down = A([np.sin(ARM), -np.cos(ARM), 0]); s.out = A([np.cos(ARM), np.sin(ARM), 0]); s.fwd = A([0, 0, 1.])
        s.elbow = s.sh + s.down * d["upper"]; s.wrist = s.elbow + s.down * d["fore"]
        s.hipj = A([d["leg_x"], s.hip - .04, 0]); s.knee = s.hipj - [0, d["thigh"], 0]; s.ankle = s.knee - [0, d["shin"], 0]
        s.body = a = Animal("body_" + sex); piv = a.pivot
        piv("hips", "", (0, s.hip, 0)); piv("spine", "hips", (0, s.spine, 0)); piv("chest", "spine", (0, s.chest, 0))
        piv("neck", "chest", (0, s.neck, 0)); piv("head", "neck", (0, s.head, 0))
        m = A([-1, 1, 1])
        for k, g in (("l", m), ("r", A([1, 1, 1]))):
            piv("shoulder_" + k, "chest", s.sh * g); piv("elbow_" + k, "shoulder_" + k, s.elbow * g); piv("hand_" + k, "elbow_" + k, s.wrist * g)
            piv("thigh_" + k, "hips", s.hipj * g); piv("knee_" + k, "thigh_" + k, s.knee * g); piv("ankle_" + k, "knee_" + k, s.ankle * g)
        s.keys = list(a.pivots)
        s._torso(); s._arm(a); s._leg(a)
        s.skull = Animal("head_" + sex); s.skull.pivots = a.pivots; s._head(s.skull)

    # a point in the arm's own frame: out from the bone, down along it, forward
    def arm(s, o, t, f, origin=None): return tuple((s.sh if origin is None else origin) + s.out * o + s.down * t + s.fwd * f)

    def _torso(s):
        a, F, L = s.body, s.F, Loft; y0, K = s.hip, (s.neck - s.hip) / .475
        Y = lambda v: y0 + v * K
        if F:
            rows = [(0, Y(-.10), 0, .085, .060, .075), (0, Y(-.045), 0, .136, .078, .096), (0, Y(.01), 0, .146, .081, .098), (0, Y(.065), .002, .135, .078, .086), (0, Y(.125), .004, .100, .072, .064),
                    (0, Y(.165), .004, .097, .072, .064), (0, Y(.22), .002, .108, .078, .074), (0, Y(.29), .0, .122, .082, .084), (0, Y(.355), -.004, .126, .072, .086), (0, Y(.415), -.010, .098, .050, .070), (0, Y(.455), -.012, .052, .038, .050)]
        else:
            rows = [(0, Y(-.10), 0, .080, .060, .070), (0, Y(-.045), 0, .128, .080, .092), (0, Y(.01), 0, .135, .084, .095), (0, Y(.065), .002, .127, .081, .082), (0, Y(.125), .004, .113, .077, .068),
                    (0, Y(.17), .004, .114, .079, .068), (0, Y(.22), .002, .124, .085, .078), (0, Y(.29), .0, .150, .094, .092), (0, Y(.355), -.004, .158, .086, .094), (0, Y(.415), -.010, .118, .055, .076), (0, Y(.455), -.012, .058, .040, .052)]
        n = len(rows)
        for bone, i, j in (("hips", 0, 5), ("spine", 3, 8), ("chest", 6, n)): a.add(bone, L(rows[i:j]), .02)
        if F:
            a.add("chest", Ball((.056, Y(.293), .068), (.052, .050, .046), .1), .028)
            a.add("hips", Ball((.068, Y(-.055), -.052), (.074, .078, .064)), .05)
        else:
            a.add("chest", Ball((.066, Y(.318), .058), (.068, .050, .034), .25), .03)
            a.add("spine", L([(.030, Y(.07), .070, .022, .014, .02), (.032, Y(.15), .074, .024, .014, .02), (.034, Y(.23), .080, .024, .014, .02)]), .02)
            a.add("hips", Ball((.062, Y(-.05), -.048), (.068, .076, .060)), .05)
        x = s.sh[0]; ys = s.sh[1]
        a.add("chest", L([(.018, Y(.475), -.018, .026, .024, .03), (x * .5, ys + .030, -.016, .03, .022, .026), (x * .92, ys + .008, -.008, .03, .026, .028)]), .035)      # trapezius
        a.add("chest", Caps([(.016, ys + .004, .052, .009), (x * .5, ys + .012, .040, .0085), (x * .95, ys + .016, .012, .009)]), .014)                                        # collar bone
        a.add("chest", L([(x * .80, ys - .03, -.035, .028, .04, .035), (x * .72, ys - .10, -.045, .03, .04, .035), (x * .55, ys - .19, -.045, .03, .03, .03)]), .04)               # flank
        nr = .041 if F else .049
        a.add("neck", L([(0, s.neck - .035, -.016, nr * 1.25, nr * 1.1, nr * 1.15), (0, s.neck + .03, -.006, nr, nr, nr * 1.02), (0, s.head + .04, .002, nr * .95, nr * .95, nr)]), .03)
        a.add("neck", Caps([(.008, s.neck - .012, .030, .007), (.026, s.neck + .04, .020, .009), (.044, s.head + .035, -.008, .010)]), .014)                                # neck strap muscle

    def _arm(s, a):
        F, L = s.F, Loft; u, f = s.d["upper"], s.d["fore"]; k = .86 if F else 1.; P = s.arm
        R = lambda o, t, ff, w, up, dn: P(o, t, ff) + (w * k, up * k, dn * k)
        a.add("shoulder_*", L([R(.004, -.012, 0, .040, .042, .042), R(.010, .035, 0, .046, .050, .048), R(.004, .10, 0, .040, .044, .042), R(0, u * .7, .002, .036, .041, .038), R(0, u, 0, .032, .034, .036)]), .03)
        a.add("shoulder_*", L([R(-.004, .10, .012, .022, .030, .02), R(-.004, .17, .016, .026, .034, .02), R(-.002, .24, .010, .018, .022, .02)]), .02)          # biceps
        a.add("elbow_*", L([R(0, u - .01, 0, .031, .033, .036), R(.004, u + .055, .004, .037, .038, .036), R(.002, u + .13, .003, .031, .031, .030), R(0, u + f * .80, 0, .024, .023, .023), R(0, u + f, 0, .021, .026, .026)]), .015)
        s._hand(a, k)

    def _hand(s, a, k=1.):
        """A hand closed loosely round a grip (grip centre .065 below the wrist, along f)."""
        H = lambda o, t, f: tuple(s.wrist + s.out * o * k + s.down * t + s.fwd * f * k)
        q = .93 if s.F else 1.
        a.add("hand_*", Loft([H(.002, -.012, 0) + (.019 * k, .025 * k, .025 * k), H(.012, .022, .002) + (.015 * k, .033 * k, .031 * k), H(.021, .058, .002) + (.0135 * k, .038 * k, .036 * k), H(.022, .084, .002) + (.012 * k, .037 * k, .036 * k)]), .012)
        for i, (f, ln) in enumerate(((.0295, .95), (.0105, 1.05), (-.0085, 1.0), (-.0265, .86))):
            r = (.0092 - .0005 * (i == 3)) * q
            a.add("hand_*", Caps([H(.022, .082, f) + (r * 1.12,), H(.020, .082 + .024 * ln, f * 1.02) + (r,), H(-.002, .082 + .035 * ln, f * 1.02) + (r * .95,), H(-.022, .080 + .024 * ln, f) + (r * .88,), H(-.028, .080 + .006 * ln, f * .98) + (r * .78,)], 13), .004)
        a.add("hand_*", Caps([H(.010, .018, .022) + (.0135 * q,), H(.000, .042, .040) + (.0115 * q,), H(-.013, .066, .044) + (.0098 * q,), H(-.024, .088, .036) + (.0078 * q,)], 10), .009)

    def _leg(s, a):
        F, L = s.F, Loft; x, yh, yk, ya = s.hipj[0], s.hipj[1], s.knee[1], s.ankle[1]; k = .97 if F else 1.
        T = lambda t: yh + (yk - yh) * t
        S = lambda t: yk + (ya - yk) * t
        w = 1.06 if F else 1.
        a.add("thigh_*", L([(x - .004, T(-.06), -.004, .064 * w, .070, .075), (x, T(.12), -.002, .071 * w, .078, .078), (x, T(.35), .006, .065 * w, .070, .066), (x, T(.65), .008, .054, .056, .052), (x, T(.88), .005, .045 * k, .046, .044), (x, T(1.0), .002, .043 * k, .045, .042)]), .03)
        a.add("thigh_*", L([(x + .020, T(.55), .026, .02, .022, .02), (x + .020, T(.78), .028, .022, .022, .02), (x + .014, T(.90), .022, .016, .016, .016)]), .025)
        a.add("knee_*", L([(x, S(-.02), .002, .042 * k, .043, .041), (x, S(.08), .000, .041 * k, .038, .046), (x, S(.25), -.004, .044 * k, .036, .056), (x, S(.45), -.005, .038 * k, .033, .047), (x, S(.72), -.003, .028 * k, .029, .031), (x, S(.92), -.002, .0255 * k, .027, .029), (x, S(1.0), -.002, .028 * k, .030, .032)]), .02)
        a.add("knee_*", Ball((x, yk + .008, .036), (.024, .030, .014)), .02)
        a.add("ankle_*", L([(x, ya + .02, -.004, .027, .030, .032), (x, ya - .025, -.012, .028, .05, .030), (x, .022, -.018, .027, .05, .030)]), .02, floor=True)
        a.add("ankle_*", L([(x, .040, -.034, .026, .034, .038), (x + .002, .042, .02, .030, .034, .042), (x + .006, .028, .085, .037, .020, .028), (x + .004, .020, .132, .032, .014, .020), (x - .002, .016, .158, .020, .010, .016)]), .02, floor=True)

    def _head(s, a):
        """After Noah's model sheet (Dec 20): soft anime-realist faces. Hers is short and round with a small chin,
        small nose and full cheeks; his is lean with a clean, defined jaw and a straight nose. Rounded human ears."""
        F, L = s.F, Loft; y = s.head; k = .955 if F else 1.
        H = lambda x, yy, f: (x * k, y + yy * k, f * k)
        R = lambda yy, f, w, fr, b: H(0, yy, f) + (w * k, fr * k, b * k)
        j = .86 if F else .93       # jaw width
        c = .010 if F else .004     # how much the jaw sits higher (a shorter lower face)
        add = lambda sh, kk=.02, **kw: a.add("head", sh, kk, **kw)
        add(L([R(.016 + c, .052, .018 * j, .020, .020), R(.036 + c * .7, .040, .041 * j, .040, .040), R(.066, .022, .060 * j + (.004 if F else 0), .062, .062), R(.100, .004, .0685, .080, .080), R(.136, -.006, .0725, .088, .090)]), .02)      # its round end is the crown
        add(L([R(-.03, -.004, .044 * j, .042, .045), R(.05, -.010, .046 * j, .045, .055)]), .025)
        add(Caps([H(.054 * j, .062, -.006) + (.010,), H(.044 * j, .032 + c * .6, .026) + (.010 if F else .0105,), H(.014, .030 if F else .012 + c, .066 if F else .060) + (.0105,)]), .022 if F else .016)      # jaw line
        if F:
            add(Ball(H(.040, .072, .054), (.022, .020, .016)), .018)                                                               # full, soft cheeks
        else:
            add(Caps([H(.061, .096, .022) + (.007,), H(.048, .086, .052) + (.0075,), H(.036, .080, .064) + (.005,)]), .016)          # cheekbone
        if s.smooth:
            add(Ball(H(0, .085, .060), (.040, .045, .026)), .03)        # one soft rounded front instead of features
            add(Caps([H(.066, .080, -.006) + (.0050,), H(.074, .098, -.012) + (.0085,), H(.077, .114, -.020) + (.0065,), H(.074, .124, -.026) + (.003,)]), .007)
            s.eye = A(H(.0300, .1030, .0715)); s.hk = k
            return
        add(Caps([H(.008, .124, .079) + (.0050,), H(.030, .127, .071) + (.0055,), H(.056, .121, .044) + (.005,)]), .016)                       # brow
        if F:
            # Traced from the profile on Noah's model sheet (Dec 20): straight bridge, a small nose with a
            # clear tip, full lips set well forward, a rounded chin that comes forward to meet them.
            add(Caps([H(0, .118, .081) + (.0048,), H(0, .100, .0835) + (.0046,), H(0, .088, .0885) + (.0050,), H(0, .0785, .0925) + (.0058,), H(0, .0715, .0875) + (.0048,)]), .010)   # nose
            add(Ball(H(.0068, .0735, .0838), (.0052, .0040, .0052)), .006)                                                   # nostril wings
            add(Ball(H(.030, .104, .0800), (.0165, .0085, .012)), .010, cut=True)                                              # eye socket
            add(Caps([H(0, .0560, .0835) + (.0046,), H(.008, .0555, .0815) + (.0038,), H(.0145, .0530, .0765) + (.0018,)]), .005)   # upper lip
            add(Caps([H(0, .0460, .0810) + (.0056,), H(.008, .0470, .0785) + (.0042,), H(.0140, .0505, .0745) + (.0018,)]), .005)   # lower lip
            add(Ball(H(0, .0350, .0720), (.0115, .0105, .0090)), .014)                                                       # chin
        else:
            n = .8
            add(Caps([H(0, .118, .080) + (.0055 * n + .002,), H(0, .100, .0845) + (.006 * n,), H(0, .080, .0845 + .009 * n) + (.0062 * n,), H(0, .074, .082 + .006 * n) + (.0052 * n,)]), .012)   # nose
            add(Ball(H(.0062, .0705, .080 + .004 * n), (.0046 * n + .001, .0038, .005)), .006)
            add(Ball(H(.030, .104, .0800), (.0165, .0085, .012)), .010, cut=True)                                          # eye socket
            m = c * .8
            add(Caps([H(0, .0475 + m, .0800) + (.0040,), H(.008, .0472 + m, .0780) + (.0033,), H(.015, .0460 + m, .0730) + (.0018,)]), .005)       # upper lip
            add(Caps([H(0, .0400 + m, .0785) + (.0040,), H(.008, .0405 + m, .0760) + (.0034,), H(.014, .0432 + m, .0722) + (.0018,)]), .005)
            add(Ball(H(0, .0165 + c * 1.2, .0705), (.012, .009, .008)), .010)                                               # chin
        add(Caps([H(.066, .080, -.006) + (.0050,), H(.074, .098, -.012) + (.0085,), H(.077, .114, -.020) + (.0065,), H(.074, .124, -.026) + (.003,)]), .007)      # a rounded ear
        add(Ball(H(.079, .100, -.010), (.0035, .011, .006)), .004, cut=True)
        s.eye = A(H(.0300, .1030, .0715)); s.hk = k

    def eyes(s):
        """Two almond eyes as little domes, in body space."""
        P, N, I = [], [], []
        for sg in (1, -1):
            o = len(P)
            for i in range(7):
                for q in range(16):
                    r, t = i / 6, 2 * np.pi * q / 16
                    x, yy = np.cos(t) * r, np.sin(t) * r
                    yy *= (1 - .55 * abs(x) ** 1.6); up = .0018 * x
                    v = A([x * .0150, yy * .0062 + up, .0052 * np.sqrt(max(0, 1 - r * r)) - .006 * max(x, 0) ** 2 * .8]) * s.hk
                    p = s.eye + v; n = A([x * .6 + .22, yy * .5, .9]); P.append(p * [sg, 1, 1]); N.append(n / np.linalg.norm(n) * [sg, 1, 1])
            for i in range(6):
                for q in range(16):
                    a, b = o + i * 16 + q, o + i * 16 + (q + 1) % 16; I += [[a, b, a + 16], [b, b + 16, a + 16]]
        return A(P), A(N), np.array(I)
