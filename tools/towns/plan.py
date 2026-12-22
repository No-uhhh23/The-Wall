"""Where everything in the three towns stands: the one place both the models and
the game take it from. `python3 tools/towns/plan.py` writes
scripts/beyond/towns/town_spots.gd.

Town space: metres, x right, y up, the way in at -Z, the levelled ground at y 0.
A house is (x, z, faces) with faces the point its door looks at; its own space
has the door toward +Z.
"""
import json, os, sys
import numpy as np

HOUSES = {
    'candlewake': {      # two crowded clusters, a gap between them on the right of the gate
        'wakehouse': (-12, -31, (0, -27)), 'kiln_tongs': (-23, -12, (-6, -10)), 'home_c': (-31.5, -4, (-29, 8)), 'home_d': (-24, -28, (-16, -20)), 'chandlery': (-20, 9, (-4, 6)), 'bricked_b': (-31, 17, (-20, 23)),
        'second_shift': (21, -6, (4, -6)), 'home_a': (27, -18, (15, -21)), 'home_b': (30.3, -.5, (31, 14)), 'home_e': (27, 13, (13, 11)), 'bricked_a': (38, 11, (32, 24)), 'home_f': (21, 29, (10, 20)),
        'chapel': (5, 37, (2, 12)), 'hives': (-11, 29, (-6, 14)),
    },
    'stillreed': {
        'loom_hall': (0, 31, (0, 10)), 'eel_house': (-27, 9, (-10, 3)), 'soft_landing': (27, 13, (10, 5)), 'rush_sole': (-19, -17, (-8, -8)), 'glow_jars': (19, -17, (8, -8)),
        'belfry': (-25, 34, (-9, 14)), 'home_a': (-37, -10, (-22, -8)), 'home_b': (35, -5, (22, -5)), 'home_c': (43, 12, (34, 10)), 'home_d': (24, 33, (14, 24)), 'home_e': (33, 26, (24, 18)),
    },
    'nevertide': {
        'patience': (0, 27, (0, 10)), 'capsize': (27, -6, (8, -4)), 'good_measure': (-27, -9, (-8, -6)), 'second_wife': (-31, 19, (-10, 10)), 'compass_rose': (29, 27, (12, 12)),
        'slip': (-14, -36, (0, -30)), 'lighthouse': (45, 6, (30, 4)), 'crew_a': (-47, 2, (-30, 4)), 'crew_b': (16, -36, (0, -30)), 'crew_c': (12, 49, (6, 36)),
    },
}


def yaw(town, name):
    """Degrees that turn a house's +Z toward what its door looks at."""
    x, z, (a, b) = HOUSES[town][name]; return float(np.degrees(np.arctan2(a - x, b - z)))


def at(town, name): x, z, _ = HOUSES[town][name]; return dict(p=(x, 0, z), yaw=yaw(town, name))


def _in(town, name, p, look=0.):
    """A spot in a house's own space; look: degrees, 0 = out of the door."""
    a = np.radians(yaw(town, name)); x, z, _ = HOUSES[town][name]; c, s = np.cos(a), np.sin(a)
    return (x + c * p[0] + s * p[2], p[1], z - s * p[0] + c * p[2]), yaw(town, name) + 180 + look


DECK = -2.2          # Stillreed's boardwalks: 1.4 m over the water (the real sea level), below the bank the road comes in on
SPOTS = {
    'candlewake': {
        'gate': ((0, 0, -53), 180), 'hall': _in('candlewake', 'wakehouse', (0, .05, .3)), 'inn': _in('candlewake', 'second_shift', (0, .05, 2.2), 180), 'cellar': ((0, .05, 3.4), 180), 'shrine': _in('candlewake', 'chapel', (0, .05, 0), 180),
        'lookout': ((0, 21.1, .2), 0), 'long_candle': ((0, .03, -6.5), 180), 'lamp_ring': ((-30, 0, -44), 35), 'bricked_house': _in('candlewake', 'bricked_a', (0, 0, 6.), 180),
        'edda': _in('candlewake', 'wakehouse', (.4, .05, -1.)), 'osk': ((-6.6, .03, 9.4), 60), 'mirren': _in('candlewake', 'hives', (0, .03, 2.)), 'jonah': _in('candlewake', 'second_shift', (-2.2, .05, -.2), 40), 'petra': _in('candlewake', 'kiln_tongs', (0, .05, 5.6)),
        'lumen': _in('candlewake', 'chapel', (.8, .05, -1.6)), 'hob': _in('candlewake', 'second_shift', (0, .05, -2.2)), 'pike': ((3.6, 0, -50), 0),
    },
    'stillreed': {
        'gate': ((0, .1, -53), 180), 'hall': _in('stillreed', 'loom_hall', (0, DECK, 2.)), 'inn': _in('stillreed', 'soft_landing', (0, DECK, 1.5), 180), 'cellar': _in('stillreed', 'eel_house', (0, DECK, -8.)), 'shrine': ((0, DECK, 13.2), 0), 'lookout': _in('stillreed', 'belfry', (0, 15.4, 0)),
        'bell_pool': ((0, DECK, -13.2), 180), 'belfry': _in('stillreed', 'belfry', (0, DECK, 4.6), 180), 'ferry': ((47, DECK, -22), -90),
        'oona': _in('stillreed', 'loom_hall', (0, DECK, -2.)), 'hesk': _in('stillreed', 'belfry', (1.4, DECK, 4.)), 'tilly': ((11.5, DECK, 7.), 60), 'ferrin': ((45, DECK, -20), -90), 'marl': _in('stillreed', 'eel_house', (0, DECK, -.6)),
        'nessa': _in('stillreed', 'rush_sole', (0, DECK, -1.4)), 'dob': _in('stillreed', 'glow_jars', (0, DECK, -1.3)), 'wyn': _in('stillreed', 'soft_landing', (.6, DECK, -1.8)),
    },
    'nevertide': {
        'gate': ((0, 0, -53), 180), 'hall': _in('nevertide', 'patience', (0, .3, 0)), 'inn': _in('nevertide', 'capsize', (0, .1, 1.5), 180), 'cellar': _in('nevertide', 'good_measure', (-5, .3, -.5)), 'shrine': _in('nevertide', 'compass_rose', (0, .2, 5.), 180), 'lookout': _in('nevertide', 'lighthouse', (0, 16.4, 1.9)),
        'sand_ring': ((0, 0, -9), 180), 'lighthouse': _in('nevertide', 'lighthouse', (0, 0, 5.), 180), 'tide_edge': ((-6, 0, -48), 0),
        'ysabeau': _in('nevertide', 'patience', (6, .3, -.6)), 'dacre': _in('nevertide', 'good_measure', (0, .3, -1.)), 'barnaby': ((-9, 0, -32), 100), 'coralie': ((9, 0, -46), 0), 'zuri': _in('nevertide', 'second_wife', (0, .3, -1.)),
        'tobias': _in('nevertide', 'capsize', (0, .1, -1.8)), 'ilario': _in('nevertide', 'compass_rose', (1.5, .2, 5.5)), 'nine': ((10, 0, 6), 30),
    },
}


def write():
    """The models put the last word on a spot into marks_<town>.json (see build.py)."""
    here = os.path.dirname(os.path.abspath(__file__)); out = ['class_name TownSpots', '## Written by tools/towns/plan.py. Do not edit by hand.', '## [x, y, z, degrees] in town space; you stand there looking along -Z turned by the degrees.', 'const SPOTS := {']
    for t, S in SPOTS.items():
        f = f'{here}/marks_{t}.json'; S = {**{k: [*p, y] for k, (p, y) in S.items()}, **(json.load(open(f)) if os.path.exists(f) else {})}; out.append('\t"%s": {' % t)
        out += ['\t\t"%s": [%s],' % (k, ', '.join('%.2f' % v for v in (q[0], q[1], q[2], (q[3] + 180) % 360 - 180))) for k, q in S.items()]; out.append('\t},')
    open(f'{here}/../../scripts/beyond/towns/town_spots.gd', 'w').write('\n'.join(out + ['}', '']))


if __name__ == '__main__': os.makedirs(os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../scripts/beyond/towns'), exist_ok=True); write()
