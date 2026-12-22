"""python3 tools/towns/look.py <town> <part,part|all> <view> [day|night] [WxH]: a quick Cycles picture of the model as it stands.
view: x,y,z:x,y,z:fov in town space, @house:... for a house's own space, or several with ';'."""
import os, sys, time, importlib
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE); os.environ.setdefault('LILY_TMP', '/tmp/town_tex'); sys.path.append(HERE + '/../lily_house')
import numpy as np
import tkit, plan, blend, bpy
from tkit import A, unit
blend.GLOSS.update(iron=.5, clinker=.6, pane=.2, coral=.6, paint=.5); FLAMES = 1


def flames(k):
    """Stand-ins for the living flames the game draws."""
    if not k.flames: return
    P, F = tkit.ico(1); P = P * [.24, .5, .24] + [0, .5, 0]; P[:, [0, 2]] *= np.clip(1.25 - P[:, 1:2], .1, 1); V, T = [], []
    for i, f in enumerate(k.flames): V.append(P * f['h'] + f['p']); T.append(F + i * len(P))
    me = bpy.data.meshes.new('fl'); me.from_pydata(blend.B(np.vstack(V)).tolist(), [], np.vstack(T).tolist()); o = bpy.data.objects.new('fl', me); bpy.context.scene.collection.objects.link(o); m = bpy.data.materials.new('fl'); m.use_nodes = True
    p = m.node_tree.nodes['Principled BSDF']; p.inputs['Emission Color'].default_value = (1, .5, .14, 1); p.inputs['Emission Strength'].default_value = 9; me.materials.append(m); o.visible_diffuse = False; o.visible_shadow = False


def scene(town, parts, mode='day', only_town=None):
    t = time.time(); k = tkit.TownKit(7); m = importlib.import_module(town); m.make(k, None if parts == 'all' else set(parts.split(',')))
    n = {}
    for (g, s), ps in k.groups.items():
        for p in ps: q = f'{s}'; n[q] = n.get(q, 0) + len(p.F)
    print('modelled in %.0f s, triangles %s, flames %d, lamps %d, solid %d' % (time.time() - t, n, len(k.flames), len(k.lamps), sum(len(s[1]) for s in k.soup)), flush=True)
    blend.reset(); blend.build(k); flames(k); day = mode == 'day'; blend.sky((.55, .62, .75) if day else (.05, .07, .15), 1.0 if day else .35)
    for l in k.lamps: blend.lamp(l, .3 if day else 1.)
    if mode != 'inside': d = bpy.data.lights.new('sun', 'SUN'); d.energy = 4 if day else .12; d.angle = .02; d.color = (1, .85, .68) if day else (.6, .7, 1); o = bpy.data.objects.new('sun', d); o.rotation_euler = (.9, .25, .5); bpy.context.scene.collection.objects.link(o)
    me = bpy.data.meshes.new('g'); s = 90; y = getattr(m, 'BED', -.06); me.from_pydata([(-s, -s, y), (s, -s, y), (s, s, y), (-s, s, y)], [], [(0, 1, 2, 3)]); o = bpy.data.objects.new('g', me); mt = bpy.data.materials.new('g'); mt.use_nodes = True; mt.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value = m.GROUND; me.materials.append(mt)
    if m.GROUND[3]: bpy.context.scene.collection.objects.link(o)
    return k


def world(town, v):
    """A view string to camera, target, fov."""
    house = None
    if v.startswith('@'): house, v = v[1:].split(':', 1)
    a, b, f = v.split(':'); a, b = (A([float(q) for q in x.split(',')]) for x in (a, b))
    if house:
        h = plan.at(town, house); k = tkit.TownKit()
        with k.at(h['p'], h['yaw']): a, b = k.w(a), k.w(b)
    return a, b, float(f)


if __name__ == '__main__':
    town, parts, views = sys.argv[1:4]; mode = sys.argv[4] if len(sys.argv) > 4 else 'day'; size = tuple(int(v) for v in sys.argv[5].split('x')) if len(sys.argv) > 5 else (960, 540); scene(town, parts, mode)
    for i, v in enumerate(views.split(';')): t = time.time(); blend.camera(*world(town, v)); blend.shoot(f'{os.environ.get("TL", "/tmp/tl")}_{i}.jpg', size, 12); print('picture %d in %.0f s' % (i, time.time() - t), flush=True)
