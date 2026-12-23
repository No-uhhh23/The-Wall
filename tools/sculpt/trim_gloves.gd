extends SceneTree
## Cuts the sculpted, stiff mitt out of every *_hands_*.res (models/people). The base
## bodies have real fingers that close round what they hold (HandGrip); the glove is
## painted onto them instead (VrmBody.gloved), in the colour kept here as meta
## "glove". Cuffs, vambraces and the plate over the back of the hand stay; the finger
## plates go, and leave their colour as meta "plates". Run after people.py/bake_people.gd
## made new hands:
##   godot --headless --path . --script res://tools/sculpt/trim_gloves.gd
## (Meshes already trimmed are left alone. Lily's are her own skin and stay whole.)

const DIR := "res://models/people/"
const HAND_BONES := ["hand_l", "hand_r"]


func _initialize() -> void:
	for f in DirAccess.get_files_at(DIR):
		if f.contains("_hands_") and f.ends_with(".res") and not f.begins_with("garb_apothecary"):
			_trim(f)
	quit()


func _trim(f: String) -> void:
	var mesh := load(DIR + f) as ArrayMesh
	if mesh == null or mesh.has_meta("glove"):
		return
	var arr := mesh.surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var col: PackedColorArray = arr[Mesh.ARRAY_COLOR]
	var up := PackedInt32Array()
	up.resize(v.size())
	for i in v.size():
		up[i] = i
	var root := func(i: int) -> int:
		while up[i] != i:
			up[i] = up[up[i]]
			i = up[i]
		return i
	for t in range(0, idx.size(), 3):
		up[root.call(idx[t + 1])] = root.call(idx[t])
		up[root.call(idx[t + 2])] = root.call(idx[t])
	var parts := {}
	for i in v.size():
		var r: int = root.call(i)
		if not parts.has(r):
			parts[r] = [0, AABB(v[i], Vector3.ZERO)]
		parts[r][0] += 1
		parts[r][1] = (parts[r][1] as AABB).expand(v[i])
	# the two mitts are the largest whole skins; their lowest point is the fingertips
	var sizes := parts.keys()
	sizes.sort_custom(func(a: int, b: int) -> bool: return parts[a][0] > parts[b][0])
	var gone := {sizes[0]: true, sizes[1]: true}
	var mitt: AABB = parts[sizes[0]][1]
	var glove := col[sizes[0]]
	var plates := Color(0, 0, 0, 0)
	var most := 0
	for r: int in parts:
		var b: AABB = parts[r][1]
		# finger plates: small, and wholly on the lower half of the mitt
		if not gone.has(r) and b.end.y < mitt.position.y + mitt.size.y * 0.55:
			gone[r] = true
			if parts[r][0] > most:
				most = parts[r][0]
				plates = col[r]
	var keep := PackedInt32Array()
	for t in range(0, idx.size(), 3):
		if not gone.has(root.call(idx[t])):
			for k in 3:
				keep.append(idx[t + k])
	# only the points still used
	var to := {}
	var from := PackedInt32Array()
	for i in keep.size():
		if not to.has(keep[i]):
			to[keep[i]] = from.size()
			from.append(keep[i])
		keep[i] = to[keep[i]]
	for a in Mesh.ARRAY_INDEX:
		if arr[a] == null or arr[a].is_empty():
			continue
		var n: int = arr[a].size() / v.size()
		var was = arr[a]
		var now = was.duplicate()
		now.resize(from.size() * n)
		for i in from.size():
			for k in n:
				now[i * n + k] = was[from[i] * n + k]
		arr[a] = now
	arr[Mesh.ARRAY_INDEX] = keep
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, mesh.surface_get_material(0), mesh.surface_get_name(0), mesh.surface_get_format(0) & ~0x1FFF)
	im.generate_lods(60.0, 25.0, [])
	var out := im.get_mesh()
	out.resource_name = mesh.resource_name
	for m in mesh.get_meta_list():
		out.set_meta(m, mesh.get_meta(m))
	glove.a = 1.0
	out.set_meta("glove", glove)
	if plates.a > 0.0 or plates != Color(0, 0, 0, 0):
		plates.a = 1.0
		out.set_meta("plates", plates)
	print(f, " ", v.size(), " -> ", from.size(), " points, parts gone ", gone.size(), " of ", parts.size(), " glove ", glove.to_html(false), " plates ", plates, " error ", ResourceSaver.save(out, DIR + f, ResourceSaver.FLAG_COMPRESS))
