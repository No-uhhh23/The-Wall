"""python3 look.py <floor> <view> [day|night] [size]: a quick Cycles picture of the model as it stands."""
import sys, time, importlib
sys.path.insert(0, __file__.rsplit('/', 1)[0])
import numpy as np
from kit import Kit
import blend
from shell import UP
VIEWS = {'g_left': ((1.6, 1.75, 1.0), (-4.2, 1.35, -1.0), 62), 'g_front': ((.3, 1.9, -3.2), (-.6, 1.2, 3.0), 75), 'g_right': ((-3.6, 1.8, 2.9), (3.4, 1.35, -1.5), 72), 'g_back': ((1.8, 1.8, 3.1), (-2.2, 1.2, -3.0), 72),
         'g_brew': ((-1.95, 2.1, -1.05), (-3.9, .85, -1.05), 62), 'g_counter': ((-.5, 1.7, 2.6), (-.8, .8, 0), 55), 'g_nook': ((-.6, 1.8, .6), (-3.4, .8, 3.0), 65), 'u_bed': ((-1.25, 5.75, -1.7), (-4.2, 5.2, .9), 70), 'u_bed2': ((-1.2, 5.6, 3.3), (-4.3, 5.4, -.6), 72), 'u_sit': ((2.6, 5.75, 3.4), (-.6, 5.2, -1.2), 72), 'u_sit2': ((-.5, 5.7, -3.3), (2.2, 5.3, 1.6), 75), 'u_sky': ((-1.6, 5.2, -3.2), (-2.6, 7.6, .8), 85), 'u_front': ((-1.3, 5.7, -3.2), (-3.4, 5.0, 3.4), 72),
         'g_top': ((0, 3.3, 2.9), (-1.5, .3, -1.5), 85)}


def run(floor, view, mode='night', size=(960, 540), spp=14, out=None):
    t = time.time(); k = Kit(3 if floor == 'ground' else 5); mod = importlib.import_module(floor); mod.make(k)
    n = {}
    for (g, s), ps in k.groups.items(): n[s] = n.get(s, 0) + sum(len(p.F) for p in ps)
    print('modelled in %.0f s' % (time.time() - t), n, flush=True)
    blend.reset(); blend.build(k)
    day = mode == 'day'; blend.sky((.62, .78, 1.) if day else (.05, .07, .16), 1.6 if day else .5)
    if mode == 'clay': blend.sky((1, .95, .9), .9); k.lamps = [dict(p=p, c=(1, .9, .8), e=60, r=.5, kind='lamp') for p in ((-2.6, 2.9 + (UP if floor == 'upper' else 0), 1.0), (1.2, 2.9 + (UP if floor == 'upper' else 0), .5), (-1.5, 2.6 + (UP if floor == 'upper' else 0), -2.0))]
    for l in k.lamps:
        if l['kind'].startswith('sky'): continue
        blend.lamp(l if l['kind'] != 'brew' else {**l, 'c': (.35, 1., .75)}, .25 if day else 1.)
    if day:
        import bpy; d = bpy.data.lights.new('sun', 'SUN'); d.energy = 5; d.angle = .02; d.color = (1, .87, .68); o = bpy.data.objects.new('sun', d); o.rotation_euler = (.75, .35, .6); bpy.context.scene.collection.objects.link(o)
    for v in view.split(','):
        at, to, fov = VIEWS[v]; blend.camera(at, to, fov); out = f'/tmp/look_{v}_{mode}.jpg'; blend.shoot(out, size, spp)
    print('done %.0f s' % (time.time() - t))


if __name__ == '__main__':
    a = sys.argv[1:]; run(a[0], a[1], a[2] if len(a) > 2 else 'night', tuple(int(v) for v in a[3].split('x')) if len(a) > 3 else (960, 540))
