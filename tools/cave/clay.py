"""Quick look at the bare rock in Cycles: python3 clay.py x0,y0,z0 x1,y1,z1 out.jpg camx,y,z tox,y,z [...]"""
import sys, time
import numpy as np, bpy, mathutils, math
import field as F, layout
a = sys.argv[1:]; v = lambda s: [float(q) for q in s.split(',')]
t = time.time(); p, fl, ns = F.load('/tmp/cave'); A = layout.arrays(p, fl, ns)
V, N, T = F.mesh(v(a[0]), v(a[1]), A, float(a[2])); print('mesh', len(V), len(T), '%.0f s' % (time.time() - t))
np.savez('/tmp/cave/clay.npz', V=V, N=N, T=T)
bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene; sc.render.engine = 'CYCLES'
B = lambda q: np.stack([q[..., 0], -q[..., 2], q[..., 1]], -1)
me = bpy.data.meshes.new('rock'); me.from_pydata(B(V), [], T.tolist()); me.polygons.foreach_set('use_smooth', np.ones(len(T), bool)); o = bpy.data.objects.new('rock', me); sc.collection.objects.link(o)
m = bpy.data.materials.new('m'); m.use_nodes = True; m.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value = (.45, .42, .4, 1); me.materials.append(m)
views = [(v(a[i + 1]), v(a[i + 2]), a[i]) for i in range(3, len(a), 3)]
sc.world = bpy.data.worlds.new('w')
cam = bpy.data.objects.new('c', bpy.data.cameras.new('c')); cam.data.angle = math.radians(84); sc.collection.objects.link(cam); sc.camera = cam
l = bpy.data.lights.new('l', 'POINT'); l.energy = 9000; l.shadow_soft_size = 1.; lo = bpy.data.objects.new('l', l); sc.collection.objects.link(lo)
l2 = bpy.data.lights.new('l2', 'POINT'); l2.energy = 2500; l2.shadow_soft_size = .5; lo2 = bpy.data.objects.new('l2', l2); sc.collection.objects.link(lo2)
sc.render.resolution_x, sc.render.resolution_y = 960, 540; sc.cycles.samples = 16; sc.cycles.use_denoising = True; sc.cycles.max_bounces = 3; sc.render.image_settings.file_format = 'JPEG'
for c, to, out in views:
    c, to = (mathutils.Vector(B(np.array(q))) for q in (c, to)); cam.location = c; cam.rotation_euler = (to - c).to_track_quat('-Z', 'Y').to_euler(); d = (to - c).normalized(); s = d.cross(mathutils.Vector((0, 0, 1)))
    lo.location = c + (to - c) * .75 + mathutils.Vector((0, 0, 11)); lo2.location = c + s * 5 + d * 3 + mathutils.Vector((0, 0, 3)); sc.render.filepath = out; bpy.ops.render.render(write_still=True)
print('all %.0f s' % (time.time() - t))
