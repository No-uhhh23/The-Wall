extends SceneTree
## Everything outdoors in town stands on something. Each mesh is taken apart
## into its separate bodies; bodies that touch (within 14 cm or so) make one
## prop; a prop whose lowest point is well above the land under it hangs in the
## air, one whose highest point is under the land is buried, and one with a flat
## foot that sticks out over a slope has a gap you can look through. (headless)
##   -- --all       also print what is allowed to float
##   -- --near=x,z  only within 12 m of there, with sizes

const CELL := 0.14
const AIR := 0.06       # metres a foot may hang over the land
const GAP := 0.30       # the same for the far side of a flat foot on a slope
## these float on purpose, or are no props
const MAGIC := ["crystal", "rune", "relic", "portal", "spring", "flame", "window", "candle", "void", "water", "spill", "splash", "stream"]
const AROUND: Array[Vector3i] = [Vector3i.ZERO, Vector3i.RIGHT, Vector3i.LEFT, Vector3i.UP, Vector3i.DOWN, Vector3i.FORWARD, Vector3i.BACK]
const SKIP := ["SkyLanterns", "ShrineCrystal", "RuneRing0", "RuneRing1", "RuneRing2", "Ground", "Cobbles", "Anim", "Grass", "PlantList", "Markers", "StreamWater"]

var town: Node3D
var ground
var cells := {}                  # Vector3i -> body
var parent := PackedInt32Array() # union-find over bodies
var low := PackedFloat32Array()  # smallest height over the land
var high := PackedFloat32Array() # biggest
var foot := PackedFloat32Array() # lowest world y
var edge := PackedFloat32Array() # biggest gap under the points of the foot
var flat := PackedInt32Array()   # how many points the foot has
var at: Array[Vector3] = []
var box: Array[AABB] = []
var what := PackedStringArray()
var magic := PackedByteArray()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var only := Vector2.INF
	var all := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--near="):
			var f := a.trim_prefix("--near=").split_floats(",")
			only = Vector2(f[0], f[1])
		all = all or a == "--all"
	var scene: Node = load("res://scenes/outpost/outpost.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	if "ready_to_play" in scene:
		while not scene.ready_to_play:
			await process_frame
	for i in 60:
		await process_frame
	town = scene.find_child("Town", true, false)
	ground = town.ground
	var t0 := Time.get_ticks_msec()
	var indoors := {}
	for b in town.buildings:
		indoors[b.node] = true
	for c in town.get_children():
		if not indoors.has(c) and c is Node3D and not (String(c.name) in SKIP):
			_walk(c)
	# one entry for each prop
	var props := {}
	for i in parent.size():
		var r := _find(i)
		if not props.has(r):
			props[r] = {"low": 1e9, "high": -1e9, "foot": 1e9, "edge": 0.0, "flat": 0, "at": Vector3.ZERO, "what": {}, "magic": true, "box": box[i]}
		var p: Dictionary = props[r]
		if low[i] < p.low:
			p.low = low[i]
			p.at = at[i]
		p.high = maxf(p.high, high[i])
		if foot[i] < p.foot - 0.03:
			p.foot = foot[i]
			p.edge = edge[i]
			p.flat = flat[i]
		p.what[what[i]] = true
		p.magic = p.magic and magic[i] == 1
		p.box = (p.box as AABB).merge(box[i])
	var bad := 0
	for r: int in props:
		var p: Dictionary = props[r]
		if only != Vector2.INF and Vector2(p.at.x, p.at.z).distance_to(only) > 12.0:
			continue
		var fault := ""
		if p.low > AIR:
			fault = "FLOATS %.2f m" % p.low
		elif p.high < -0.06 and p.box.get_longest_axis_size() > 0.15:
			fault = "BURIED %.2f m" % -p.high
		elif p.edge > GAP and p.flat >= 4 and p.box.size.y > 0.25:
			fault = "GAP    %.2f m under its foot" % p.edge
		if fault == "" or (p.magic and not all):
			continue
		if not p.magic:
			bad += 1
		if bad <= 80:
			print("%s  at (%.1f, %.1f, %.1f) size %.1f x %.1f x %.1f  %s" % [fault, p.at.x, p.at.y, p.at.z, p.box.size.x, p.box.size.y, p.box.size.z, ", ".join(PackedStringArray(p.what.keys().slice(0, 4)))])
	print("props_seated_test: %d bodies in %d props, %d not seated (%d ms)" % [parent.size(), props.size(), bad, Time.get_ticks_msec() - t0])
	quit(1 if bad else 0)


func _walk(n: Node) -> void:
	if n is Node3D and not (n as Node3D).visible:
		return
	if n is GPUParticles3D or n is Label3D or n is CharacterBody3D:
		return
	if n is MeshInstance3D and (n as MeshInstance3D).mesh:
		_mesh(n)
	elif n is MultiMeshInstance3D and (n as MultiMeshInstance3D).multimesh and (n as MultiMeshInstance3D).visibility_range_begin <= 0.0:
		_many(n)
	for c in n.get_children():
		_walk(c)


func _find(i: int) -> int:
	while parent[i] != i:
		parent[i] = parent[parent[i]]
		i = parent[i]
	return i


func _body(name: String, is_magic: bool) -> int:
	parent.append(parent.size())
	low.append(1e9)
	high.append(-1e9)
	foot.append(1e9)
	edge.append(0.0)
	flat.append(0)
	at.append(Vector3.ZERO)
	box.append(AABB())
	what.append(name)
	magic.append(1 if is_magic else 0)
	return parent.size() - 1


func _point(b: int, p: Vector3) -> void:
	var g: float = p.y - ground.height(p.x, p.z)
	if low[b] > 1e8:
		box[b] = AABB(p, Vector3.ZERO)
	else:
		box[b] = box[b].expand(p)
	if g < low[b]:
		low[b] = g
		at[b] = p
	high[b] = maxf(high[b], g)
	if p.y < foot[b] - 0.03:
		foot[b] = p.y
		edge[b] = g
		flat[b] = 1
	elif p.y < foot[b] + 0.03:
		edge[b] = maxf(edge[b], g)
		flat[b] += 1
	_cell(b, p)


func _cell(b: int, p: Vector3) -> void:
	var k := Vector3i((p / CELL).floor())
	var here: int = cells.get(k, -1)
	if here == b:
		return
	if here < 0:
		cells[k] = b
	for d: Vector3i in AROUND:
		var other: int = cells.get(k + d, -1)
		if other >= 0 and other != b:
			var r := _find(other)
			var s := _find(b)
			if r != s:
				parent[s] = r


func _mesh(mi: MeshInstance3D) -> void:
	var xf := mi.global_transform
	for s in mi.mesh.get_surface_count():
		var arr := mi.mesh.surface_get_arrays(s)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var idx = arr[Mesh.ARRAY_INDEX]
		var key: String = (mi.mesh as ArrayMesh).surface_get_name(s) if mi.mesh is ArrayMesh else ""
		var is_magic := false
		for m: String in MAGIC:
			is_magic = is_magic or key.begins_with(m)
		# weld: points at the same place are one
		var ids := {}
		var of := PackedInt32Array()
		of.resize(v.size())
		var up := PackedInt32Array()
		var pts := PackedVector3Array()
		for i in v.size():
			var k := Vector3i(v[i] * 500.0)
			var j: int = ids.get(k, -1)
			if j < 0:
				j = up.size()
				ids[k] = j
				up.append(j)
				pts.append(xf * v[i])
			of[i] = j
		var n: int = idx.size() if idx != null else v.size()
		for t in range(0, n - 2, 3):
			var a: int = of[idx[t] if idx != null else t]
			while up[a] != a:
				a = up[a]
			for q in 2:
				var b: int = of[idx[t + 1 + q] if idx != null else t + 1 + q]
				while up[b] != b:
					up[b] = up[up[b]]
					b = up[b]
				if a != b:
					up[b] = a
		var bodies := {}
		for i in up.size():
			var r := i
			while up[r] != r:
				r = up[r]
			if not bodies.has(r):
				bodies[r] = _body("%s/%s:%s" % [mi.get_parent().name, mi.name, key], is_magic)
			_point(bodies[r], pts[i])
			up[i] = r
		# the insides of big faces, so that what stands on a table touches it
		for t in range(0, n - 2, 3):
			var a := pts[of[idx[t] if idx != null else t]]
			var b := pts[of[idx[t + 1] if idx != null else t + 1]]
			var c := pts[of[idx[t + 2] if idx != null else t + 2]]
			var l1 := a.distance_to(b)
			var l2 := a.distance_to(c)
			var most := maxf(maxf(l1, l2), b.distance_to(c))
			if most < CELL or most > 60.0:
				continue
			var body: int = bodies[up[of[idx[t] if idx != null else t]]]
			var nu := ceili(l1 / CELL) + 1
			var nw := ceili(l2 / CELL) + 1
			for i in nu + 1:
				for j in nw + 1:
					var fu := float(i) / nu
					var fw := float(j) / nw
					if fu + fw <= 1.0:
						_cell(body, a + (b - a) * fu + (c - a) * fw)


func _many(mi: MultiMeshInstance3D) -> void:
	var mm := mi.multimesh
	if mm.mesh == null:
		return
	var bb := mm.mesh.get_aabb()
	var xf := mi.global_transform
	var name := "%s/%s" % [mi.get_parent().name, mi.name]
	if mm.instance_count > 0 and mm.get_instance_transform(0) == Transform3D():
		return      # without a renderer the engine keeps no places for these: they would all lie in the middle of their square
	for i in mm.instance_count:
		var x := xf * mm.get_instance_transform(i)
		var b := _body(name, false)
		for k in 8:
			_point(b, x * bb.get_endpoint(k))
		for k in 5:
			_cell(b, x * (bb.position + bb.size * Vector3(0.5, k / 4.0, 0.5)))
