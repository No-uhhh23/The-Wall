"""Builds both floors, bakes four kinds of light into them with Cycles and
writes them out for pack.gd.

    python3 tools/lily_house/bake.py [samples] [out dir]      (about 12 minutes)

Light is kept per point, one set for each thing that changes on its own in the
game: lamps and fire (in colour), the sky at the windows, the cauldron, the
tree's glow. Each point also gets the way most light comes from, so carved and
woven surfaces still catch it.
"""
import json, os, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
import bpy
import blend
from blend import B
from kit import Kit, A, unit
import ground, upper
from scipy.spatial import cKDTree

SETS = ('lamps', 'sky', 'brew', 'magic')
LMAX = 8.0            # brightest light kept, as in lily_house_light.gdshaderinc
CELL = 3.0
HERE = os.path.dirname(os.path.abspath(__file__))


def kits():
    g, u = Kit(3), Kit(5); ground.make(g); upper.make(u); return {'ground': g, 'upper': u}


def matte():
    """Bake materials: colour and nothing else."""
    for m in bpy.data.materials:
        p = m.node_tree.nodes.get('Principled BSDF')
        if p is None: continue
        for l in list(m.node_tree.links):
            if l.to_node == p and l.to_socket.name.startswith('Emission'): m.node_tree.links.remove(l)
        p.inputs['Emission Strength'].default_value = 0; p.inputs['Metallic'].default_value = 0; p.inputs['Roughness'].default_value = 1; p.inputs['Specular IOR Level'].default_value = 0


def lights(K):
    L = {s: [] for s in SETS}
    for f, k in K.items():
        for l in k.lamps:
            kd = l['kind']
            if kd.startswith('sky'):
                _, side, w, h = kd.split(':'); w, h = float(w), float(h); d = bpy.data.lights.new('sky', 'AREA'); d.shape = 'RECTANGLE'; d.size, d.size_y = w, h; d.energy = np.pi * w * h * 1.0; d.spread = np.pi
                o = bpy.data.objects.new('sky', d); inward = {'front': (0, 0, -1), 'back': (0, 0, 1), 'left': (1, 0, 0), 'right': (-1, 0, 0)}[side]; import mathutils
                p = A(l['p']) - A(inward) * .06; o.location = B(p).tolist(); o.rotation_euler = mathutils.Vector(B(A(inward)).tolist()).to_track_quat('-Z', 'Y').to_euler(); bpy.context.scene.collection.objects.link(o); L['sky'].append(o)
            else:
                o = blend.lamp(l); o.data.color = l['c'] if kd in ('lamp', 'fire') else (1, 1, 1); L['lamps' if kd in ('lamp', 'fire') else kd].append(o)
    return L


def toward(P, N, K):
    """The way most of the light comes from at each point."""
    D = np.zeros_like(P); 
    for k in K.values():
        for l in k.lamps:
            e = l['e'] * (14. if l['kind'].startswith('sky') else 1.); v = A(l['p']) - P; d2 = (v * v).sum(1) + .02; u = v / np.sqrt(d2)[:, None]
            D += u * (e / d2 * np.clip((u * N).sum(1) + .15, 0, 1))[:, None]
    return unit(D + N * 1e-3)


def octa(n):
    n = n / (np.abs(n).sum(1, keepdims=True) + 1e-9); a = n[:, :2].copy(); neg = n[:, 2] < 0
    s = np.where(a >= 0, 1., -1.); a[neg] = ((1 - np.abs(a[:, ::-1])) * s)[neg]; return a * .5 + .5


def main(spp=96, out='/tmp/lily_bake'):
    os.makedirs(out, exist_ok=True); t0 = time.time(); K = kits(); sc = blend.reset(); blend.sky((0, 0, 0), 0)
    obs = {f: blend.build(k) for f, k in K.items()}; matte(); L = lights(K)
    for f, d in obs.items():
        for (g, s), o in d.items():
            o.data.color_attributes.new('light', 'FLOAT_COLOR', 'POINT'); o.data.color_attributes.active_color = o.data.color_attributes['light']; o.data.color_attributes.render_color_index = [a.name for a in o.data.color_attributes].index('light')
            if g in ('QuiltTucked',): o.hide_render = True
            if g in ('ChestLid', 'RecipeBook', 'BedCushions') or s == 'glass': o.visible_shadow = False; o.visible_diffuse = False
    sc.cycles.samples = spp; sc.cycles.max_bounces = 5; sc.cycles.diffuse_bounces = 4; sc.cycles.transparent_max_bounces = 16; sc.cycles.sample_clamp_indirect = 3; sc.cycles.use_adaptive_sampling = False
    b = sc.render.bake; b.target = 'VERTEX_COLORS'; b.use_pass_direct = True; b.use_pass_indirect = True; b.use_pass_color = False
    print('scene %.0f s' % (time.time() - t0), flush=True); res = {}
    for s in SETS:
        for q in SETS:
            for o in L[q]: o.hide_render = q != s
        for f, d in obs.items():
            if s == 'brew' and f == 'upper': continue
            t = time.time(); bpy.ops.object.select_all(action='DESELECT'); todo = [o for (g, sf), o in d.items() if sf != 'glass' and g != 'QuiltTucked']
            for o in todo: o.select_set(True)
            bpy.context.view_layer.objects.active = todo[0]; bpy.ops.object.bake(type='DIFFUSE')
            for key, o in d.items():
                a = np.zeros(len(o.data.vertices) * 4, np.float32); o.data.color_attributes['light'].data.foreach_get('color', a); res[f, key, s] = a.reshape(-1, 4)[:, :3].astype(float)
            print(f, s, '%.0f s' % (time.time() - t), flush=True)
    for f, k in K.items(): write(f, k, K, res, out)
    json.dump({f: dict(lamps=[l for l in k.lamps if not l['kind'].startswith('sky')], flames=k.flames, spots=k.spots, boxes=k.boxes) for f, k in K.items()}, open(f'{out}/house.json', 'w'))
    rooms(K, obs, L, out); print('all %.0f s' % (time.time() - t0))


def calm(P, F, v, n=2):
    """Takes the grain out of the light: each point leans on its neighbours in the same piece."""
    m = len(P); i = np.concatenate([F[:, 0], F[:, 1], F[:, 2], F[:, 1], F[:, 2], F[:, 0]]); j = np.concatenate([F[:, 1], F[:, 2], F[:, 0], F[:, 0], F[:, 1], F[:, 2]])
    c = np.bincount(i, minlength=m)[:, None] + 1e-9
    for _ in range(n): s = np.stack([np.bincount(i, v[j, q], m) for q in range(v.shape[1])], 1) / c; v = np.where(c > .5, .5 * v + .5 * s, v)
    return v


def write(floor, k, K, res, out):
    solid = {}                                                                 # light for glass and for the drawn-up quilt comes from whatever is next to them
    P0 = np.vstack([np.vstack([p.P for p in ps]) for (g, s), ps in k.groups.items() if s != 'glass' and g != 'QuiltTucked']); tree = cKDTree(P0)
    for q in SETS: solid[q] = np.vstack([res.get((floor, (g, s), q), np.zeros((sum(len(p.P) for p in ps), 3))) for (g, s), ps in k.groups.items() if s != 'glass' and g != 'QuiltTucked'])
    head = []; blob_ = open(f'{out}/{floor}.bin', 'wb')
    for (g, s), ps in k.groups.items():
        n = np.cumsum([0] + [len(p.P) for p in ps]); P = np.vstack([p.P for p in ps]); N = np.vstack([p.N for p in ps]); F = np.vstack([p.F + o for p, o in zip(ps, n)])
        if s == 'glass' or g == 'QuiltTucked': _, i = tree.query(P, k=6); V = {q: solid[q][i].mean(1) if g != 'QuiltTucked' else solid[q][i[:, 0]] for q in SETS}
        else: V = {q: res.get((floor, (g, s), q), np.zeros((len(P), 3))) for q in SETS}
        W = calm(P, F, np.hstack([V['lamps'], V['sky'][:, :1], V['brew'][:, :1], V['magic'][:, :1]])); en = lambda v: np.sqrt(np.clip(v / LMAX, 0, 1)); D = octa(toward(P, N, K))
        lay = np.concatenate([np.full(len(p.P), p.mat) for p in ps]); C = np.c_[np.vstack([p.tint for p in ps]), lay / 255.]
        c0 = en(W[:, :4]); c1 = np.c_[en(W[:, 4:6]), D]; c2 = np.c_[np.concatenate([p.emit for p in ps]), np.concatenate([p.sway for p in ps]), np.clip(np.concatenate([p.gloss for p in ps]) / 2, 0, 1), np.ones(len(P))]
        UV = np.vstack([p.UV for p in ps]); M = k.origin.get(g); 
        if M is not None: I = np.linalg.inv(M); P = P @ I[:3, :3].T + I[:3, 3]; N = unit(N @ np.linalg.inv(I[:3, :3]))
        cell = np.zeros(len(F), int) if g != 'main' else np.concatenate([np.full(len(p.F), int((p.P[:, 0].mean() + 6) // CELL) * 10 + int((p.P[:, 2].mean() + 6) // CELL)) for p in ps])
        for c in np.unique(cell):
            f = F[cell == c]; u, inv = np.unique(f, return_inverse=True); f = inv.reshape(-1, 3)[:, ::-1]; r8 = lambda a: (np.clip(a, 0, 1) * 255 + .5).astype(np.uint8).tobytes()
            head.append(dict(group=g if g != 'main' else 'main_%d' % c, surf=s, v=len(u), i=len(f) * 3, frame=None if M is None else M[:3, :4].T.ravel().tolist()))
            for a in (P[u].astype('<f4').tobytes(), N[u].astype('<f4').tobytes(), UV[u].astype('<f4').tobytes(), r8(C[u]), r8(c0[u]), r8(c1[u]), r8(c2[u]), f.astype('<i4').tobytes()): blob_.write(a)
    blob_.close(); json.dump(head, open(f'{out}/{floor}.json', 'w')); print(floor, 'points', sum(h['v'] for h in head), 'triangles', sum(h['i'] for h in head) // 3, 'pieces', len(head))


def rooms(K, obs, L, out):
    """What shiny things reflect: each floor seen from its middle. Colour: by lamplight, alpha: by day."""
    from PIL import Image
    sc = bpy.context.scene; sc.render.engine = 'CYCLES'; c = bpy.data.cameras.new('pano'); c.type = 'PANO'; c.panorama_type = 'EQUIRECTANGULAR'; o = bpy.data.objects.new('pano', c); sc.collection.objects.link(o); sc.camera = o; o.rotation_euler = (np.pi / 2, 0, 0)
    sc.render.resolution_x, sc.render.resolution_y = 512, 256; sc.cycles.samples = 48; sc.cycles.use_denoising = True; sc.render.image_settings.file_format = 'OPEN_EXR'; sc.view_settings.view_transform = 'Standard'
    for f, p in (('ground', (-.6, 1.65, .9)), ('upper', (-.6, 5.6, .6))):
        o.location = B(A(p)).tolist(); R = []
        for s in (('lamps', 'magic'), ('sky',)):
            for q in SETS:
                for l in L[q]: l.hide_render = q not in s
            sc.render.filepath = f'{out}/pano.exr'; bpy.ops.render.render(write_still=True); im = bpy.data.images.load(f'{out}/pano.exr', check_existing=False); a = np.array(im.pixels[:]).reshape(256, 512, 4)[::-1, :, :3]; bpy.data.images.remove(im); R.append(a)
        rgba = np.dstack([np.sqrt(np.clip(R[0] / 4, 0, 1)), np.sqrt(np.clip(R[1].mean(-1) / 4, 0, 1))]); Image.fromarray((rgba * 255 + .5).astype(np.uint8), 'RGBA').save(f'{out}/room_{f}.png')


if __name__ == '__main__':
    a = sys.argv[1:]; main(int(a[0]) if a else 96, a[1] if len(a) > 1 else '/tmp/lily_bake')
