"""The dragon post for the game: python post.py <work dir> [pixels] [triangles] [--hurt: one that has been hit] [--fallen: one whose head lies beside it]. Sculpts it fine (dragon.py), thins it, and bakes the
fine one's relief and paint onto the thin one. Writes post.bin and post_look.webp (paint, alpha: what glows), post_turn.webp (its normals, own axes)."""
import sys, time, numpy as np, bpy, cv2
from dragon import *
from look import scene
W = sys.argv[1]; PIX = int(sys.argv[2]) if len(sys.argv) > 2 else 2048; TRIS = int(sys.argv[3]) if len(sys.argv) > 3 else 26000; t0 = time.time()
HURT = "--hurt" in sys.argv; FALLEN = "--fallen" in sys.argv; NAME = "post3" if FALLEN else "post2" if HURT else "post"; c = post(.009 if PIX > 1000 else .014, .30 if HURT else 0., .46 if HURT else .62, HURT, FALLEN); lab, n = nd.label(c.D < 0); big = np.argmax(np.bincount(lab.ravel())[1:]) + 1; size = np.bincount(lab.ravel()); keep = [big] + ([int(np.argsort(size[1:])[-2]) + 1] if FALLEN else []); c.D[~np.isin(lab, keep) & (lab > 0)] = .01
cav = nd.gaussian_filter((c.D < 0).astype(np.float32), .035 / c.h); cav2 = nd.gaussian_filter((c.D < 0).astype(np.float32), .13 / c.h); v, f, K = c.mesh(); print("clay", len(f), round(time.time() - t0, 1))
at = ((v - c.lo) / c.h).T; shut = nd.map_coordinates(cav, at, order=1); shut2 = nd.map_coordinates(cav2, at, order=1); g = np.random.default_rng(1)
def noise(sc, seed, oct_=3):
    o = np.zeros(len(v)); G = np.random.default_rng(seed).uniform(-1, 1, (32, 32, 32))
    for k in range(oct_): o += nd.map_coordinates(G, (v * np.array(sc) * 2 ** k).T, order=1, mode="grid-wrap") * .5 ** k
    return o / 1.3
grain = noise((16, 1.6, 16), 1, 4); blot = noise((2.2, 2.2, 2.2), 2, 4); small = noise((11, 11, 11), 3, 3); streak = noise((26, 1.1, 26), 4, 3)
sm = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1)); up = np.zeros(len(v))
col = np.empty((len(v), 3)); pal = {SKIN: (.105, .050, .032), HORN: (.200, .155, .100), TOOTH: (.52, .45, .32), EYE: (.85, .42, .06), MOUTH: (.060, .034, .026), WOOD: (.215, .185, .150), STONE: (.110, .098, .082), 0: (.25, .2, .15)}
for k, q in pal.items(): col[K == k] = q
wood = (K != STONE) & (K != EYE); col[wood] *= (1 + .26 * grain + .20 * blot + .22 * streak)[wood, None]; col[~wood] *= (1 + .16 * blot + .14 * small)[~wood, None]
y = v[:, 1]; silver = sm(.1, .7, blot + .5 * streak) * (K == WOOD) * .8; col = col * (1 - silver[:, None]) + silver[:, None] * V(.34, .31, .275)                  # old oak goes grey
worn = sm(.45, .27, shut + .05 * small) * (K != EYE); col = col * (1 + .75 * worn[:, None]) + worn[:, None] * V(.035, .026, .016); rub = worn * (K == SKIN) * sm(-.5, .25, blot + .5 * small); col = col * (1 - .62 * rub[:, None]) + .62 * rub[:, None] * V(.27, .20, .135)                                        # edges rubbed by rain and hands
paint = (K == SKIN) * sm(.50, .62, shut + .10 * blot) * sm(-.35, .15, blot + .3 * small) * .85; col = col * (1 - paint[:, None]) + paint[:, None] * V(.165, .030, .022)     # red lead, left where the weather cannot reach
mouth = np.linalg.norm((v - V(.98, 3.03, 0)) / V(.50, .42, .34), axis=1); soot = sm(1.15, .45, mouth + .18 * small + .12 * blot) * (K != TOOTH) * (K != EYE); col *= (1 - .80 * soot)[:, None]; col[K == TOOTH] *= (1 - .45 * sm(1.1, .3, mouth + .2 * small))[K == TOOTH, None]
run_ = sm(.12, .6, streak + .35 * blot) * (K == WOOD) * sm(.2, 2.2, y); col *= (1 - .55 * run_)[:, None]; damp = sm(.55, -.3, y + .35 * blot) * (K == WOOD) + sm(-.45, -.95, y + .25 * blot) * (K == STONE); col *= (1 - .45 * damp)[:, None]; moss = damp * sm(-.1, .35, small + .6 * blot) * sm(.42, .56, shut) + (K == STONE) * sm(.2, .5, blot) * sm(.5, .62, shut) * .8; col = col * (1 - .8 * moss[:, None]) + .8 * moss[:, None] * V(.105, .150, .045)
deep = sm(.49, .72, shut); far = sm(.45, .85, shut2); col *= (1 - .80 * deep)[:, None] * (1 - .38 * far)[:, None]; col = np.clip(col, .004, 1)
glow = ((K == EYE) * 1.).clip(0, 1); ember = sm(.85, .2, mouth) * (K == MOUTH); glow = np.maximum(glow, .55 * ember)
if FALLEN:      # the head down beside the stone, on its cheek, looking back up
    from scipy.sparse import coo_matrix; from scipy.sparse.csgraph import connected_components
    _, who = connected_components(coo_matrix((np.ones(len(f) * 2), (np.r_[f[:, 0], f[:, 1]], np.r_[f[:, 1], f[:, 2]])), shape=(len(v), len(v))), directed=False); top = who == who[np.argmax(v[:, 1])]
    def about(ax, a): i, j = [(1, 2), (2, 0), (0, 1)][ax]; M = np.eye(3); M[i, i] = M[j, j] = np.cos(a); M[i, j] = -np.sin(a); M[j, i] = np.sin(a); return M
    q = (v[top] - V(.35, 3.2, 0)) @ about(2, .42).T @ about(0, -1.02).T @ about(1, .55).T; q[:, 1] += -.845 - np.percentile(q[:, 1], .4); q[:, 0] += .02; q[:, 2] += 1.13; v[top] = q; print("fallen", q.min(0), q.max(0))
hi = scene(v, f, col); me = hi.data; a = me.color_attributes.new("g", "FLOAT_COLOR", "POINT"); a.data.foreach_set("color", np.c_[glow, glow, glow, np.ones(len(v))].astype(np.float32).ravel()); a = me.color_attributes.new("w", "FLOAT_COLOR", "POINT"); w_ = wood * (1 - .8 * (K == TOOTH)) * 1.; a.data.foreach_set("color", np.c_[w_, w_, w_, np.ones(len(v))].astype(np.float32).ravel())
lo = hi.copy(); lo.data = hi.data.copy(); bpy.context.collection.objects.link(lo); bpy.context.view_layer.objects.active = lo; hi.select_set(False); lo.select_set(True)
m = lo.modifiers.new("d", "DECIMATE"); m.ratio = TRIS / len(f); bpy.ops.object.modifier_apply(modifier="d"); print("thin", len(lo.data.polygons), round(time.time() - t0, 1))
sharp = np.empty(len(lo.data.vertices) * 3, np.float32); lo.data.vertices.foreach_get("co", sharp); m = lo.modifiers.new("s", "SMOOTH"); m.factor = .6; m.iterations = 14; bpy.ops.object.modifier_apply(modifier="s")
bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.uv.smart_project(angle_limit=1.25, island_margin=.0030, area_weight=.3, correct_aspect=True); bpy.ops.object.mode_set(mode="OBJECT"); lo.data.vertices.foreach_set("co", sharp); lo.data.update(); print("uv", round(time.time() - t0, 1))
def mat(o, kind):
    M = bpy.data.materials.new(kind); M.use_nodes = True; N = M.node_tree; N.nodes.clear(); out = N.nodes.new("ShaderNodeOutputMaterial")
    if kind in ("c", "g"):
        e = N.nodes.new("ShaderNodeEmission"); q = N.nodes.new("ShaderNodeVertexColor"); q.layer_name = kind; src = q.outputs[0]
        if kind == "c":      # finer grain than the clay can hold
            tc = N.nodes.new("ShaderNodeTexCoord"); mp = N.nodes.new("ShaderNodeMapping"); mp.inputs["Scale"].default_value = (60, 60, 4.5); nz = N.nodes.new("ShaderNodeTexNoise"); nz.inputs["Detail"].default_value = 6; N.links.new(tc.outputs["Object"], mp.inputs[0]); N.links.new(mp.outputs[0], nz.inputs["Vector"])
            r = N.nodes.new("ShaderNodeMapRange"); r.inputs[1].default_value = .3; r.inputs[2].default_value = .7; r.inputs[3].default_value = .72; r.inputs[4].default_value = 1.25; N.links.new(nz.outputs[0], r.inputs[0]); mx = N.nodes.new("ShaderNodeVectorMath"); mx.operation = "SCALE"; N.links.new(src, mx.inputs[0]); N.links.new(r.outputs[0], mx.inputs["Scale"]); src = mx.outputs[0]
        N.links.new(src, e.inputs[0]); N.links.new(e.outputs[0], out.inputs[0])
    else:
        b = N.nodes.new("ShaderNodeBsdfDiffuse"); tc = N.nodes.new("ShaderNodeTexCoord"); mp = N.nodes.new("ShaderNodeMapping"); mp.inputs["Scale"].default_value = (55, 55, 4); nz = N.nodes.new("ShaderNodeTexNoise"); nz.inputs["Detail"].default_value = 5; N.links.new(tc.outputs["Object"], mp.inputs[0]); N.links.new(mp.outputs[0], nz.inputs["Vector"])
        bu = N.nodes.new("ShaderNodeBump"); bu.inputs["Distance"].default_value = .007; q = N.nodes.new("ShaderNodeVertexColor"); q.layer_name = "w"; N.links.new(q.outputs[0], bu.inputs["Strength"]); N.links.new(nz.outputs[0], bu.inputs["Height"]); N.links.new(bu.outputs[0], b.inputs["Normal"]); N.links.new(b.outputs[0], out.inputs[0])
    return M
S = bpy.context.scene; S.render.engine = "CYCLES"; S.cycles.samples = 4; S.render.bake.use_selected_to_active = True; S.render.bake.cage_extrusion = .02; S.render.bake.max_ray_distance = .05; S.render.bake.margin = 6; S.render.bake.normal_space = "OBJECT"
L = bpy.data.materials.new("lo"); L.use_nodes = True; lo.data.materials.clear(); lo.data.materials.append(L); tx = L.node_tree.nodes.new("ShaderNodeTexImage"); L.node_tree.nodes.active = tx; hi.select_set(True); lo.select_set(True); bpy.context.view_layer.objects.active = lo; img = {}
for kind, ty in (("c", "EMIT"), ("g", "EMIT"), ("n", "NORMAL")):
    hi.data.materials.clear(); hi.data.materials.append(mat(hi, kind)); I = bpy.data.images.new(kind, PIX, PIX, float_buffer=True, is_data=True); tx.image = I; bpy.ops.object.bake(type=ty); a = np.empty(PIX * PIX * 4, np.float32); I.pixels.foreach_get(a); img[kind] = a.reshape(PIX, PIX, 4)[::-1]; print(kind, round(time.time() - t0, 1))
srgb = lambda x: np.where(x < .0031308, x * 12.92, 1.055 * np.clip(x, 0, 1) ** (1 / 2.4) - .055); n = img["n"][..., :3] * 2 - 1; bare = np.abs(img["n"][..., :3]).sum(2) < 1e-4; to = nd.distance_transform_edt(bare, return_distances=False, return_indices=True); fill = lambda a: a[to[0], to[1]]
C = fill(srgb(img["c"][..., :3])); G = fill(img["g"][..., 0]); n = fill(np.dstack([n[..., 0], n[..., 2], -n[..., 1]])); n /= np.linalg.norm(n, axis=2)[..., None] + 1e-6; from PIL import Image
Image.fromarray((np.clip(np.dstack([C, G]), 0, 1) * 255 + .5).astype(np.uint8)).save(W + "/" + NAME + "_look.webp", quality=90, method=4, exact=True)
Image.fromarray((np.vstack([n[..., 0], n[..., 1], n[..., 2]]) * 127.5 + 128).clip(0, 255).astype(np.uint8)).save(W + "/" + NAME + "_turn.webp", quality=90, method=4)
me = lo.data; me.calc_loop_triangles(); nt = len(me.loop_triangles); li = np.empty(nt * 3, np.int32); me.loop_triangles.foreach_get("loops", li); vi = np.empty(len(me.loops), np.int32); me.loops.foreach_get("vertex_index", vi); uv = np.empty(len(me.loops) * 2, np.float32); me.uv_layers[0].data.foreach_get("uv", uv); uv = uv.reshape(-1, 2); co = np.empty(len(me.vertices) * 3, np.float32); me.vertices.foreach_get("co", co); co = co.reshape(-1, 3); no = np.empty(len(me.vertices) * 3, np.float32); me.vertex_normals.foreach_get("vector", no); no = no.reshape(-1, 3)
key = np.c_[vi[li].astype(np.int64), np.round(uv[li] * 65535).astype(np.int64)]; _, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True); flip = lambda a: np.stack([a[:, 0], a[:, 2], -a[:, 1]], 1)
P, Nn, U = flip(co[vi[li]][first]), flip(no[vi[li]][first]), uv[li][first] * [1, -1] + [0, 1]; idx = inv.reshape(-1, 3)[:, ::-1].astype(np.int32)
with open(W + "/" + NAME + ".bin", "wb") as o: np.array([len(P), idx.size], np.int32).tofile(o); P.astype(np.float32).tofile(o); Nn.astype(np.float32).tofile(o); U.astype(np.float32).tofile(o); idx.tofile(o)
print("post", len(P), "corners", len(idx), "triangles", round(time.time() - t0, 1))
