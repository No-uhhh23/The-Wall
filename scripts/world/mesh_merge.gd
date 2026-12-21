class_name MeshMerge
extends RefCounted
## Fewer draw calls for figures built from many small meshes (feathers, scales,
## plates). Every MeshInstance3D drawn is its own draw call in the colour pass,
## the depth pre-pass and each sun-shadow split, so a griffin of 185 feathers
## cost ~500 draws. merge_children() joins the plain mesh children of each node
## that share a material into one mesh, baked in that node's space, so pivots
## that animate keep moving their parts exactly as before.
##
## Only joins children that nothing can tell apart: no children or script of
## their own, a material_override, the same shadow, layer and visibility
## settings, triangle surfaces without blend shapes or skins.


## Returns how many mesh nodes were removed.
static func merge_children(root: Node) -> int:
	var removed := 0
	var nodes: Array[Node] = [root]
	nodes.append_array(root.find_children("*", "Node3D", true, false))
	for n in nodes:
		if not is_instance_valid(n) or n is MeshInstance3D:
			continue
		var groups := {}
		for c in n.get_children():
			var mi := c as MeshInstance3D
			if mi == null or not _plain(mi):
				continue
			var key := [mi.material_override, mi.cast_shadow, mi.layers, mi.visible, _fmt(mi.mesh, 0)]
			var k := str(key)
			if not groups.has(k):
				groups[k] = []
			groups[k].append(mi)
		for k in groups:
			var list: Array = groups[k]
			if list.size() < 2:
				continue
			var st := SurfaceTool.new()
			for mi: MeshInstance3D in list:
				for s in mi.mesh.get_surface_count():
					st.append_from(mi.mesh, s, mi.transform)
			var first: MeshInstance3D = list[0]
			var out := MeshInstance3D.new()
			out.name = "Merged"
			out.mesh = st.commit()
			out.material_override = first.material_override
			out.cast_shadow = first.cast_shadow
			out.layers = first.layers
			out.visible = first.visible
			out.gi_mode = first.gi_mode
			n.add_child(out)
			for mi: MeshInstance3D in list:
				n.remove_child(mi)
				mi.queue_free()
				removed += 1
			removed -= 1
	return removed


## Attributes that must match for SurfaceTool to join meshes without inventing data.
const _FORMAT_MASK := Mesh.ARRAY_FORMAT_NORMAL | Mesh.ARRAY_FORMAT_TANGENT | Mesh.ARRAY_FORMAT_COLOR \
		| Mesh.ARRAY_FORMAT_TEX_UV | Mesh.ARRAY_FORMAT_TEX_UV2 | Mesh.ARRAY_FORMAT_CUSTOM0 | Mesh.ARRAY_FORMAT_CUSTOM1


static func _plain(mi: MeshInstance3D) -> bool:
	if mi.get_child_count() > 0 or mi.get_script() != null or mi.material_override == null or mi.mesh == null:
		return false
	if mi.skin != null:
		return false
	if mi.visibility_range_end > 0.0 or mi.visibility_range_begin > 0.0 or mi.material_overlay != null:
		return false
	var m: Mesh = mi.mesh
	if m.get_surface_count() == 0 or (m is ArrayMesh and (m as ArrayMesh).get_blend_shape_count() > 0):
		return false
	if m is ArrayMesh:
		for s in m.get_surface_count():
			if (m as ArrayMesh).surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
				return false
	var fmt := _fmt(m, 0)
	for s in m.get_surface_count():
		if _fmt(m, s) != fmt:
			return false
	return true


## Which attributes a surface carries (ArrayMesh knows; primitives are asked for their arrays).
static func _fmt(m: Mesh, s: int) -> int:
	if m is ArrayMesh:
		return (m as ArrayMesh).surface_get_format(s) & _FORMAT_MASK
	var a := m.surface_get_arrays(s)
	var f := 0
	for pair in [[Mesh.ARRAY_NORMAL, Mesh.ARRAY_FORMAT_NORMAL], [Mesh.ARRAY_TANGENT, Mesh.ARRAY_FORMAT_TANGENT],
			[Mesh.ARRAY_COLOR, Mesh.ARRAY_FORMAT_COLOR], [Mesh.ARRAY_TEX_UV, Mesh.ARRAY_FORMAT_TEX_UV],
			[Mesh.ARRAY_TEX_UV2, Mesh.ARRAY_FORMAT_TEX_UV2], [Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_FORMAT_CUSTOM0],
			[Mesh.ARRAY_CUSTOM1, Mesh.ARRAY_FORMAT_CUSTOM1]]:
		if a[pair[0]] != null and a[pair[0]].size() > 0:
			f |= pair[1]
	return f
