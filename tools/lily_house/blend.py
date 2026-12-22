"""Lily's house in Blender: quick pictures while modelling, and the light bake."""
import json, math, os, sys
import numpy as np
import bpy
from textures import LAYERS

TEX = os.environ.get('LILY_TMP', '/tmp/lily_tex')
HERE = os.path.dirname(os.path.abspath(__file__))
B = lambda p: np.stack([np.asarray(p)[..., 0], -np.asarray(p)[..., 2], np.asarray(p)[..., 1]], -1)   # house space to Blender's
GLOSS = {'metal': .28, 'glaze': .22, 'wax': .5, 'leather': .5, 'wood': .5, 'walnut': .42, 'tiles': .4}


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene; sc.render.engine = 'CYCLES'; sc.cycles.device = 'CPU'; sc.render.threads_mode = 'AUTO'
    w = bpy.data.worlds.new('w'); sc.world = w; w.use_nodes = True
    return sc


def material(kind, layer, picture=None):
    key = f'{kind}_{layer}'
    if key in bpy.data.materials: return bpy.data.materials[key]
    m = bpy.data.materials.new(key); m.use_nodes = True; nt = m.node_tree; N, L = nt.nodes, nt.links
    name = LAYERS[layer][0] if layer < len(LAYERS) else 'plaster'
    p = N['Principled BSDF']; out = N['Material Output']
    im = N.new('ShaderNodeTexImage'); path = picture or f'{TEX}/{name}.png'; im.image = bpy.data.images.load(path, check_existing=True)
    at = N.new('ShaderNodeAttribute'); at.attribute_name = 'tint'
    mul = N.new('ShaderNodeVectorMath'); mul.operation = 'MULTIPLY'; L.new(im.outputs['Color'], mul.inputs[0])
    two = N.new('ShaderNodeVectorMath'); two.operation = 'SCALE'; two.inputs['Scale'].default_value = 2; L.new(at.outputs['Color'], two.inputs[0]); L.new(two.outputs[0], mul.inputs[1])
    sq = N.new('ShaderNodeGamma'); sq.inputs['Gamma'].default_value = 2.2
    L.new(two.outputs[0], sq.inputs['Color']); L.new(sq.outputs[0], mul.inputs[1])
    L.new(mul.outputs[0], p.inputs['Base Color'])
    em = N.new('ShaderNodeAttribute'); em.attribute_name = 'emit'
    k = N.new('ShaderNodeMath'); k.operation = 'MULTIPLY'; k.inputs[1].default_value = 3.; L.new(em.outputs['Fac'], k.inputs[0]); L.new(k.outputs[0], p.inputs['Emission Strength']); L.new(mul.outputs[0], p.inputs['Emission Color'])
    p.inputs['Roughness'].default_value = GLOSS.get(name, .85); p.inputs['Metallic'].default_value = 1. if name == 'metal' else 0.
    if kind == 'glass':
        lp = N.new('ShaderNodeLightPath'); tr = N.new('ShaderNodeBsdfTransparent'); gl = N.new('ShaderNodeBsdfGlossy'); gl.inputs['Roughness'].default_value = .05
        fr = N.new('ShaderNodeFresnel'); fr.inputs['IOR'].default_value = 1.35; mx = N.new('ShaderNodeMixShader'); mx2 = N.new('ShaderNodeMixShader')
        L.new(sq.outputs[0], tr.inputs['Color']); L.new(fr.outputs[0], mx.inputs[0]); L.new(tr.outputs[0], mx.inputs[1]); L.new(gl.outputs[0], mx.inputs[2])
        L.new(lp.outputs['Is Shadow Ray'], mx2.inputs[0]); L.new(mx.outputs[0], mx2.inputs[1]); L.new(tr.outputs[0], mx2.inputs[2]); L.new(mx2.outputs[0], out.inputs['Surface'])
    if kind == 'leaf':
        tl = N.new('ShaderNodeBsdfTranslucent'); mx = N.new('ShaderNodeMixShader'); mx.inputs[0].default_value = .35
        L.new(mul.outputs[0], tl.inputs['Color']); L.new(p.outputs[0], mx.inputs[1]); L.new(tl.outputs[0], mx.inputs[2]); L.new(mx.outputs[0], out.inputs['Surface'])
    return m


def mesh(name, parts, kind):
    n = np.cumsum([0] + [len(p.P) for p in parts]); P = np.vstack([p.P for p in parts]); F = np.vstack([p.F + o for p, o in zip(parts, n)])
    me = bpy.data.meshes.new(name); me.vertices.add(len(P)); me.vertices.foreach_set('co', B(P).ravel().astype(np.float32))
    me.loops.add(F.size); me.loops.foreach_set('vertex_index', F.ravel().astype(np.int32)); me.polygons.add(len(F))
    me.polygons.foreach_set('loop_start', np.arange(0, F.size, 3, np.int32))
    lay = np.concatenate([np.full(len(p.F), p.mat) for p in parts]); used = np.unique(lay); slot = np.searchsorted(used, lay)
    for u in used: me.materials.append(material(kind, int(u)))
    me.polygons.foreach_set('material_index', slot.astype(np.int32)); me.polygons.foreach_set('use_smooth', np.ones(len(F), bool))
    uv = np.vstack([p.UV for p in parts])[F.ravel()]; uv = np.stack([uv[:, 0], 1 - uv[:, 1]], 1); me.uv_layers.new(name='uv').data.foreach_set('uv', uv.ravel().astype(np.float32))
    t = me.attributes.new('tint', 'FLOAT_COLOR', 'POINT'); c = np.hstack([np.vstack([p.tint for p in parts]), np.ones((len(P), 1))]); t.data.foreach_set('color', c.ravel().astype(np.float32))
    e = me.attributes.new('emit', 'FLOAT', 'POINT'); e.data.foreach_set('value', np.concatenate([p.emit for p in parts]).astype(np.float32))
    me.update(calc_edges=True)
    q = me.attributes.new('custom_normal', 'FLOAT_VECTOR', 'POINT'); q.data.foreach_set('vector', B(np.vstack([p.N for p in parts])).ravel().astype(np.float32))
    ob = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(ob); return ob


def build(kit, only=None):
    return {k: mesh(f'{k[0]}|{k[1]}', v, k[1]) for k, v in kit.groups.items() if only is None or k[0] in only}


def lamp(l, power=1.):
    d = bpy.data.lights.new('lamp', 'POINT'); d.color = l['c']; d.energy = l['e'] * power; d.shadow_soft_size = l['r']
    o = bpy.data.objects.new('lamp', d); o.location = B(np.array(l['p'])).tolist(); bpy.context.scene.collection.objects.link(o); return o


def sky(color, strength):
    bg = bpy.context.scene.world.node_tree.nodes['Background']; bg.inputs[0].default_value = (*color, 1); bg.inputs[1].default_value = strength


def camera(at, to, fov=70):
    c = bpy.data.cameras.new('c'); c.sensor_fit = 'VERTICAL'; c.angle_y = math.radians(fov); c.clip_start = .02
    o = bpy.data.objects.new('c', c); bpy.context.scene.collection.objects.link(o)
    import mathutils
    a, b = mathutils.Vector(B(np.array(at, float))), mathutils.Vector(B(np.array(to, float))); o.location = a; o.rotation_euler = (b - a).to_track_quat('-Z', 'Y').to_euler()
    bpy.context.scene.camera = o


def shoot(path, size=(960, 540), spp=24):
    sc = bpy.context.scene; sc.render.resolution_x, sc.render.resolution_y = size; sc.render.resolution_percentage = 100; sc.cycles.samples = spp
    sc.cycles.use_denoising = True; sc.cycles.denoiser = 'OPENIMAGEDENOISE'; sc.cycles.max_bounces = 4; sc.cycles.diffuse_bounces = 3; sc.cycles.glossy_bounces = 2; sc.cycles.transparent_max_bounces = 12
    sc.cycles.use_adaptive_sampling = True; sc.cycles.adaptive_threshold = .06; sc.cycles.sample_clamp_indirect = 4
    sc.view_settings.view_transform = 'AgX'; sc.view_settings.look = 'AgX - Medium High Contrast'; sc.view_settings.exposure = 0
    sc.render.image_settings.file_format = 'JPEG'; sc.render.filepath = path; bpy.ops.render.render(write_still=True)
