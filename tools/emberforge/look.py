"""python3 look.py <view,view> [night|day] [size]: quick Cycles pictures of the model as it stands."""
import sys, time
from smithing import *
from kit import Kit
import blend, room
VIEWS = {'hand': ((1.85, 1.35, .75), (2.02, .84, .12), 26), 'hand2': ((2.45, 1.05, .55), (2.02, .84, .12), 26), 'door': ((0, 1.75, 4.0), (.4, 1.5, -1.0), 72), 'forge': ((.3, 1.75, 1.6), (4.4, 1.5, .2), 66), 'counter': ((-.6, 1.75, 3.6), (-3.0, 1.2, .4), 66), 'wall': ((-1.6, 1.7, -.4), (-5.1, 1.7, 0), 72), 'back': ((-.8, 1.75, .6), (-1.6, 1.4, -4.1), 74),
         'anvil': ((1.4, 1.65, 1.35), (2.2, .75, 0), 55), 'stone': ((1.6, 1.7, 1.4), (4.2, .9, 3.1), 58), 'glass': ((1.2, 1.7, -1.2), (4.0, 1.6, -3.9), 62), 'roof': ((-4.6, 1.7, 3.6), (1.5, 3.2, -1.0), 80), 'keeper': ((-3.4, 1.75, -.6), (.6, 1.3, 3.2), 74)}
a = sys.argv[1:]; mode = a[1] if len(a) > 1 else 'night'; size = tuple(int(v) for v in a[2].split('x')) if len(a) > 2 else (960, 540)
t = time.time(); k = Kit(7); room.make(k); n = {}
for (g, s), ps in k.groups.items(): n[s] = n.get(s, 0) + sum(len(p.F) for p in ps)
print('modelled in %.0f s' % (time.time() - t), n, 'points', sum(len(p.P) for ps in k.groups.values() for p in ps), flush=True)
blend.reset(); blend.build(k)
import bpy
for m in bpy.data.materials:
    p = m.node_tree.nodes.get('Principled BSDF') if m.node_tree else None
    if p and 'metal' in m.name or p and m.name.endswith('_11'): p.inputs['Metallic'].default_value = .35; p.inputs['Roughness'].default_value = .4
day = mode == 'day'; blend.sky((.62, .78, 1.) if day else (.05, .07, .16), 1.6 if day else .4)
for l in k.lamps:
    if l['kind'].startswith('sky'): continue
    blend.lamp({**l, 'c': {'brew': (1., .42, .13), 'magic': (.50, .36, 1.)}.get(l['kind'], l['c'])}, 1.)
if day:
    import bpy; d = bpy.data.lights.new('sun', 'SUN'); d.energy = 5; d.angle = .02; d.color = (1, .87, .68); o = bpy.data.objects.new('sun', d); o.rotation_euler = (.75, .35, .6); bpy.context.scene.collection.objects.link(o)
for v in a[0].split(','): at, to, fov = VIEWS[v]; blend.camera(at, to, fov); blend.shoot(f'/tmp/ef_{v}.jpg', size, 16)
print('done %.0f s' % (time.time() - t))
