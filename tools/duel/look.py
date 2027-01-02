"""Quick clay picture of a mesh: python look.py mesh.npz out.png az el [az el ...] [--c x,y,z --d dist]"""
import bpy, sys, numpy as np, math
from mathutils import Vector
def scene(v, f, col=None, smooth=True):
    bpy.ops.wm.read_factory_settings(use_empty=True); me = bpy.data.meshes.new("m"); me.vertices.add(len(v)); w = np.stack([v[:, 0], -v[:, 2], v[:, 1]], 1)
    me.vertices.foreach_set("co", w.astype(np.float32).ravel()); me.loops.add(len(f) * 3); me.polygons.add(len(f)); me.loops.foreach_set("vertex_index", f.astype(np.int32).ravel())
    me.polygons.foreach_set("loop_start", np.arange(0, len(f) * 3, 3, dtype=np.int32)); me.update(calc_edges=True); me.polygons.foreach_set("use_smooth", np.full(len(f), smooth))
    if col is not None: a = me.color_attributes.new("c", "FLOAT_COLOR", "POINT"); a.data.foreach_set("color", np.c_[col, np.ones(len(v))].astype(np.float32).ravel())
    o = bpy.data.objects.new("m", me); bpy.context.collection.objects.link(o); return o
if __name__ == "__main__":
    A = sys.argv[1:]; c = None; d = None
    if "--c" in A: i = A.index("--c"); c = [float(q) for q in A[i + 1].split(",")]; del A[i:i + 2]
    if "--d" in A: i = A.index("--d"); d = float(A[i + 1]); del A[i:i + 2]
    z = np.load(A[0]); o = scene(z["v"], z["f"], z["c"] if "c" in z else None); S = bpy.context.scene
    m = bpy.data.materials.new("m"); m.use_nodes = True; b = m.node_tree.nodes["Principled BSDF"]; b.inputs["Roughness"].default_value = .75; b.inputs["Base Color"].default_value = (.42, .33, .25, 1)
    if "c" in z: n = m.node_tree.nodes.new("ShaderNodeVertexColor"); n.layer_name = "c"; m.node_tree.links.new(n.outputs[0], b.inputs["Base Color"])
    o.data.materials.append(m); S.render.engine = "CYCLES"; S.cycles.samples = 10; S.cycles.use_denoising = True; S.cycles.max_bounces = 2; S.render.resolution_x = S.render.resolution_y = 620
    S.view_settings.view_transform = "Standard"; W = bpy.data.worlds.new("w"); S.world = W; W.use_nodes = True; W.node_tree.nodes["Background"].inputs[0].default_value = (.5, .6, .75, 1); W.node_tree.nodes["Background"].inputs[1].default_value = .55
    L = bpy.data.objects.new("s", bpy.data.lights.new("s", "SUN")); L.data.energy = 3.2; L.data.angle = .05; L.rotation_euler = (.85, .15, .9); bpy.context.collection.objects.link(L)
    v = z["v"]; mid = (v.min(0) + v.max(0)) / 2 if c is None else np.array(c); d = d or np.linalg.norm(v.max(0) - v.min(0)) * 1.25; mid = Vector((mid[0], -mid[2], mid[1]))
    cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); cam.data.lens = 50; bpy.context.collection.objects.link(cam); S.camera = cam; out = []
    for i in range(2, len(A), 2):
        az, el = math.radians(float(A[i])), math.radians(float(A[i + 1])); cam.location = mid + Vector((math.cos(az) * math.cos(el), math.sin(az) * math.cos(el), math.sin(el))) * d
        cam.rotation_euler = (mid - cam.location).to_track_quat("-Z", "Y").to_euler(); S.render.filepath = f"/tmp/_l{i}.png"; bpy.ops.render.render(write_still=True); out.append(f"/tmp/_l{i}.png")
    import cv2; cv2.imwrite(A[1], np.hstack([cv2.imread(q) for q in out]))
