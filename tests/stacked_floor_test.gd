extends SceneTree
## No two floors at the same height: flat surfaces of different materials
## within 1.2 cm of each other fight for every pixel and flicker. Walks every
## visible mesh, notes each upward-facing triangle on a 25 cm grid, and lists
## the places where two lie together. (headless)
##   -- --scene=outpost|beyond

const STEP := 0.25
const NEAR := 0.012

var _cells := {}     # grid cell -> [[height, name], ...]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var which := "outpost"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--scene="):
			which = a.trim_prefix("--scene=")
	var scene: Node = load("res://scenes/%s/%s.tscn" % [which, which]).instantiate()
	root.add_child(scene)
	current_scene = scene
	if "ready_to_play" in scene:
		while not scene.ready_to_play:
			await process_frame
	for i in 60:
		await process_frame
	_walk(scene)
	# group what was found by the two names and a 6 m square
	var found := {}
	for c: Vector2i in _cells:
		var l: Array = _cells[c]
		var low := 1e9
		for e: Array in l:
			low = minf(low, e[0])
		for i in l.size():
			if l[i][0] > low + 4.5:
				continue   # tops of towers and gables, under their caps
			for j in range(i + 1, l.size()):
				if l[i][1].begins_with("Ground/Terrain") and l[j][1].begins_with("Ground/Terrain"):
					continue   # two squares of the same ground meeting at their seam
				if _walled_in(l, l[i]) or _walled_in(l, l[j]):
					continue
				if l[i][1] != l[j][1] and absf(l[i][0] - l[j][0]) < NEAR:
					var names := [l[i][1], l[j][1]]
					names.sort()
					var key := "%s  +  %s  at height %.2f near (%d, %d)" % [names[0], names[1], snappedf(l[i][0], 0.05), int(c.x * STEP / 6.0) * 6, int(c.y * STEP / 6.0) * 6]
					found[key] = int(found.get(key, 0)) + 1
	var bad := 0
	var keys := found.keys()
	keys.sort_custom(func(a, b): return found[a] > found[b])
	for k: String in keys:
		if found[k] >= 16:   # a square metre; smaller ones are slopes passing through a step
			bad += 1
			if bad <= 60:
				print("STACKED %5.1f m2  %s" % [found[k] * STEP * STEP, k])
	print("stacked floors: ", bad)
	quit(1 if bad else 0)


## A joint inside a pier of hewn blocks: the next course lies right on top of it.
func _walled_in(l: Array, e: Array) -> bool:
	if not String(e[1]).ends_with("_cut"):
		return false
	for o: Array in l:
		if o[1] == e[1] and o[0] > e[0] + 0.1 and o[0] < e[0] + 0.8:
			return true
	return false


func _walk(n: Node) -> void:
	if n is Node3D and not (n as Node3D).visible:
		return
	if n is CharacterBody3D or n.name == "Cobbles":
		return
	if n is MeshInstance3D and (n as MeshInstance3D).mesh is ArrayMesh:
		_note(n)
	for c in n.get_children():
		_walk(c)


func _note(mi: MeshInstance3D) -> void:
	var xf := mi.global_transform
	for s in mi.mesh.get_surface_count():
		var mat := mi.get_active_material(s)
		var what := "%s/%s" % [mi.get_parent().name, mi.name]
		if mat:
			var tag := mat.resource_name if mat.resource_name != "" else str(s)
			if mat is ShaderMaterial and mat.get_shader_parameter("pattern") != null:
				tag += " pattern %s %s" % [mat.get_shader_parameter("pattern"), mat.get_shader_parameter("base_color")]
			if mi.mesh is ArrayMesh and (mi.mesh as ArrayMesh).surface_get_name(s) != "":
				tag = (mi.mesh as ArrayMesh).surface_get_name(s)
			what += ":" + tag
			if mat is BaseMaterial3D and (mat as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
				continue
		var arr := mi.mesh.surface_get_arrays(s)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var idx = arr[Mesh.ARRAY_INDEX]
		var count: int = idx.size() if idx != null else v.size()
		for t in range(0, count - 2, 3):
			var a := xf * (v[idx[t]] if idx != null else v[t])
			var b := xf * (v[idx[t + 1]] if idx != null else v[t + 1])
			var c := xf * (v[idx[t + 2]] if idx != null else v[t + 2])
			var nrm := (c - a).cross(b - a)
			var len := nrm.length()
			if len < 0.12 or nrm.y / len < 0.97:
				continue
			_fill(a, b, c, what)


func _fill(a: Vector3, b: Vector3, c: Vector3, what: String) -> void:
	var lo := Vector2(minf(a.x, minf(b.x, c.x)), minf(a.z, minf(b.z, c.z)))
	var hi := Vector2(maxf(a.x, maxf(b.x, c.x)), maxf(a.z, maxf(b.z, c.z)))
	if hi.x - lo.x > 200.0 or hi.y - lo.y > 200.0:
		return
	var d := (b.z - c.z) * (a.x - c.x) + (c.x - b.x) * (a.z - c.z)
	if absf(d) < 1e-6:
		return
	for i in range(ceili(lo.x / STEP), floori(hi.x / STEP) + 1):
		for j in range(ceili(lo.y / STEP), floori(hi.y / STEP) + 1):
			var x := i * STEP
			var z := j * STEP
			var u := ((b.z - c.z) * (x - c.x) + (c.x - b.x) * (z - c.z)) / d
			var w := ((c.z - a.z) * (x - c.x) + (a.x - c.x) * (z - c.z)) / d
			if u < 0.0 or w < 0.0 or u + w > 1.0:
				continue
			var k := Vector2i(i, j)
			if not _cells.has(k):
				_cells[k] = []
			_cells[k].append([a.y * u + b.y * w + c.y * (1.0 - u - w), what])
