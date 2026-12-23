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
    def __init__(s, sex):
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
            rows = [(0, Y(-.10), 0, .085, .060, .075), (0, Y(-.045), 0, .142, .080, .100), (0, Y(.01), 0, .152, .083, .102), (0, Y(.065), .002, .135, .078, .086), (0, Y(.125), .004, .100, .072, .064),
                    (0, Y(.165), .004, .097, .072, .064), (0, Y(.22), .002, .108, .078, .074), (0, Y(.29), .0, .122, .082, .084), (0, Y(.355), -.004, .126, .072, .086), (0, Y(.415), -.010, .098, .050, .070), (0, Y(.455), -.012, .052, .038, .050)]
        else:
            # straight from the ribs to the hips: with a drawn-in waist every coat and breastplate cut from this looked like a woman's
            rows = [(0, Y(-.10), 0, .082, .060, .072), (0, Y(-.045), 0, .131, .080, .093), (0, Y(.01), 0, .139, .084, .096), (0, Y(.065), .002, .138, .082, .089), (0, Y(.125), .003, .136, .080, .085),
                    (0, Y(.17), .003, .138, .082, .086), (0, Y(.22), .002, .143, .086, .088), (0, Y(.29), .0, .150, .092, .091), (0, Y(.355), -.004, .152, .084, .091), (0, Y(.415), -.010, .120, .055, .076), (0, Y(.455), -.012, .058, .040, .052)]
        n = len(rows)
        for bone, i, j in (("hips", 0, 5), ("spine", 3, 8), ("chest", 6, n)): a.add(bone, L(rows[i:j]), .02)
        if F:
            a.add("chest", Ball((.054, Y(.296), .053), (.052, .052, .040), .1), .032)      # small (Noah); every chest piece is cut over it
            a.add("hips", Ball((.068, Y(-.055), -.052), (.074, .078, .064)), .05)
        else:
            a.add("chest", Ball((.056, Y(.325), .044), (.092, .066, .046), .1), .05)      # one flat plane, not two rounds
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
        F, L = s.F, Loft; y = s.head; k = .955 if F else 1.
        H = lambda x, yy, f: (x * k, y + yy * k, f * k)
        R = lambda yy, f, w, fr, b: H(0, yy, f) + (w * k, fr * k, b * k)
        j = .88 if F else 1.        # a finer jaw
        add = lambda sh, kk=.02, **kw: a.add("head", sh, kk, **kw)
        add(L([R(.014, .056, .019 * j, .020, .020), R(.034, .042, .041 * j, .040, .040), R(.066, .022, .058 * j, .062, .062), R(.100, .004, .0685, .080, .080), R(.136, -.006, .0725, .088, .090)]), .02)      # its round end is the crown
        add(L([R(-.03, -.004, .044 * j, .042, .045), R(.05, -.010, .046 * j, .045, .055)]), .025)
        add(Caps([H(.054 * j, .062, -.006) + (.010,), H(.044 * j, .030, .028) + (.010,), H(.016, .010, .064) + (.0105,)]), .018)            # jaw line
        add(Caps([H(.061, .096, .022) + (.008,), H(.048, .084, .055) + (.0095,), H(.036, .078, .068) + (.006,)]), .016)                       # cheekbone
        add(Caps([H(.008, .124, .079) + (.0055,), H(.030, .128, .071) + (.0065,), H(.056, .122, .044) + (.006,)]), .014)                       # brow
        add(Caps([H(0, .120, .080) + (.0065,), H(0, .098, .0885) + (.006,), H(0, .0745, .0965) + (.0062,), H(0, .067, .090) + (.0052,)]), .012)   # nose
        add(Ball(H(.0068, .0695, .0872), (.0050, .0042, .0062)), .006)
        add(Ball(H(.030, .104, .0800), (.0165, .0085, .012)), .010, cut=True)                                                          # eye socket
        add(Caps([H(0, .0475, .0815) + (.0044,), H(.009, .0470, .0790) + (.0036,), H(.018, .0455, .0725) + (.0020,)]), .005)                   # upper lip
        add(Caps([H(0, .0392, .0795) + (.0050,), H(.009, .0398, .0768) + (.0038,), H(.0165, .0432, .0722) + (.0020,)]), .005)
        add(Ball(H(0, .0165, .0705), (.011, .010, .008)), .012)
        add(Caps([H(.066, .078, -.006) + (.0045,), H(.073, .100, -.014) + (.0085,), H(.079, .122, -.026) + (.0065,), H(.082, .146, -.044) + (.0016,)]), .006)      # a pointed ear
        add(Ball(H(.079, .104, -.010), (.0035, .012, .006)), .004, cut=True)
        s.eye = A(H(.0300, .1030, .0715)); s.hk = k

    def anime_head(s, name):
        """A head drawn rather than modelled: round cheeks, small chin, a hint of nose and lips. Same skull as
        _head, so hair and helms still fit. Eyes, brows and mouth are painted by lily_face.gdshader."""
        a = Animal(name); a.pivots = s.body.pivots; L = Loft; y = s.head; k = s.hk
        H = lambda x, yy, f: (x * k, y + yy * k, f * k)
        R = lambda yy, f, w, fr, b: H(0, yy, f) + (w * k, fr * k, b * k)
        add = lambda sh, kk=.02, **kw: a.add("head", sh, kk, **kw)
        add(L([R(.026, .052, .010, .016, .020), R(.040, .038, .029, .038, .038), R(.066, .020, .049, .060, .062), R(.100, .004, .0665, .079, .080), R(.136, -.006, .0725, .087, .090)]), .018)
        add(L([R(-.03, -.006, .034, .035, .039), R(.05, -.012, .036, .038, .050)]), .022)
        add(Ball(H(.028, .066, .042), (.027, .026, .032)), .030)                                    # cheek
        add(Ball(H(0, .0290, .0640), (.0085, .0080, .0090)), .020)                                  # chin
        add(Caps([H(0, .084, .0800) + (.0020,), H(0, .0710, .0862) + (.0026,)]), .014)              # nose
        add(Ball(H(0, .0480, .0765), (.0100, .0045, .0045)), .010)                                  # lips
        add(Caps([H(.066, .080, -.004) + (.0045,), H(.074, .098, -.012) + (.0085,), H(.076, .112, -.018) + (.0075,)]), .006)      # a small round ear
        add(Ball(H(.079, .100, -.010), (.0030, .010, .006)), .004, cut=True)
        return a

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
