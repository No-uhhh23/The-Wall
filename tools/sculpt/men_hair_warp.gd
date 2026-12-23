extends SceneTree
## More men's hairstyles, made from the VRoid hair already in the game: the
## locks of a hair file are lifted off, fitted to base_male's skull, bent into
## another cut and saved as models/people/hair_men_<name>.res. Worn like the
## grown ones (VrmBody._wear_hair): on the head pivot, no bones, no springs.
## Run people_lods.gd afterwards.
## Run: godot --headless --path . --script res://tools/sculpt/men_hair_warp.gd [-- name,name]

const DIR := "res://models/people/"
const Vrm := preload("res://scripts/characters/vrm_body.gd")

var _to := AABB()      # the men's skull, round the head bone


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var only: PackedStringArray = args[0].split(",") if args.size() > 0 else PackedStringArray()
	_to = _skull("base_male.vrm")
	var cuts := {
		"parted": ["hair_female_5.vrm", _parted], "low_tail": ["hair_female_5.vrm", _fuller.bind(0.07)],
		"high_tail": ["hair_female_2.vrm", _same], "windswept": ["hair_male_3.vrm", _windswept],
		"ruffled": ["base_male.vrm", _ruffled],
	}
	for key: String in cuts:
		if only.is_empty() or key in only:
			_cut(key, cuts[key][0], cuts[key][1])
	OS.kill(OS.get_process_id())   # a plain quit() can hang for minutes in the cloud


func _same(p: Vector3) -> Vector3:
	return p


## The tail cut off: a short cut that falls from a middle parting. INF = this lock goes.
func _parted(p: Vector3) -> Vector3:
	return Vector3.INF if p.z < -0.128 else _fuller(p, 0.09)


## Turned about, lifted, and blown over to one side.
func _windswept(p: Vector3) -> Vector3:
	p.x = -p.x
	p = _fuller(p, 0.10)
	var front := smoothstep(0.02, 0.10, p.z) * smoothstep(0.17, 0.05, p.y)
	p.x += 0.010 * front
	p.y += (0.028 + 0.012 * smoothstep(-0.02, 0.05, absf(p.x))) * front
	p.x += signf(p.x) * 0.022 * smoothstep(0.02, 0.08, p.z) * smoothstep(0.11, 0.05, p.y) * smoothstep(0.0, 0.03, absf(p.x))   # long locks beside the eyes, not over them
	return p


func _ruffled(p: Vector3) -> Vector3:
	p.x = -p.x
	p = _fuller(p, 0.08)
	var front := smoothstep(0.02, 0.10, p.z)
	p.y += 0.034 * front * smoothstep(0.16, 0.04, p.y)      # the fringe a little shorter, the brow open
	p.x *= 1.0 + 0.10 * front
	return p


## More body on top, none at the temples and neck.
func _fuller(p: Vector3, by: float) -> Vector3:
	var top := smoothstep(0.06, 0.19, p.y)
	return p + Vector3(p.x * 0.5, 0.19 * 0.55, p.z * 0.4) * by * top


func _skull(file: String) -> AABB:
	var got: Array = Vrm._load(DIR + file)
	var sk: Skeleton3D = (got[0] as Node3D).find_children("*", "Skeleton3D", true, false)[0]
	return Vrm._measure_head(got[0], sk, sk.find_bone(String(got[1]["head"])))


func _cut(key: String, file: String, bend: Callable) -> void:
	var got: Array = Vrm._load(DIR + file)
	var scene: Node3D = got[0]
	var sk: Skeleton3D = scene.find_children("*", "Skeleton3D", true, false)[0]
	var at := sk.get_bone_global_rest(sk.find_bone(String(got[1]["head"]))).origin
	var from := _to if file.contains("_male") else _skull("base_female.vrm")
	var fit := _to.size / from.size
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tris := 0
	var turned: bool = bend.call(Vector3(0.05, 0, 0)).x < 0.0
	for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		if not mi.name.contains("Hair"):
			continue
		for i in mi.mesh.get_surface_count():
			var m := mi.get_active_material(i)
			if m == null or not m.resource_name.contains("Hair_00_HAIR"):
				continue
			var arr := mi.mesh.surface_get_arrays(i)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
			var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
			var order: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
			if turned:      # a mirrored triangle faces inward unless its corners go the other way round
				order.reverse()
			var gone := _whole_locks(order, v, func(p: Vector3) -> bool: return bend.call((p - at - from.get_center()) * fit + _to.get_center()) == Vector3.INF)
			for t in range(0, order.size(), 3):
				if gone.has(v[order[t]]):
					continue
				var at3 := []
				for c in 3:
					at3.append(bend.call((v[order[t + c]] - at - from.get_center()) * fit + _to.get_center()))
				for c in 3:
					var k := order[t + c]
					st.set_normal(n[k] * Vector3(-1, 1, 1) if turned else n[k])
					st.set_uv(uv[k])
					st.add_vertex(at3[c])
				tris += 3
	st.index()
	ResourceSaver.save(st.commit(), DIR + "hair_men_" + key + ".res", ResourceSaver.FLAG_COMPRESS)
	print(key, " ", tris / 3, " triangles")


## Every point of the locks that `cut` takes a point of: a lock goes whole, or its root is left as a stub.
func _whole_locks(order: PackedInt32Array, v: PackedVector3Array, cut: Callable) -> Dictionary:
	var next := {}
	for t in range(0, order.size(), 3):
		for c in 3:
			next.get_or_add(v[order[t + c]], []).append(v[order[t + (c + 1) % 3]])
			next.get_or_add(v[order[t + (c + 1) % 3]], []).append(v[order[t + c]])
	var gone := {}
	var open: Array = next.keys().filter(cut)
	for p: Vector3 in open:
		gone[p] = true
	while not open.is_empty():
		for q: Vector3 in next[open.pop_back()]:
			if not gone.has(q):
				gone[q] = true
				open.append(q)
	return gone
