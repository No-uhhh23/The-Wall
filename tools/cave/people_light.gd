extends SceneTree
## Writes models/cave/people_light.res: the light baked into the cave's rock,
## gathered per square metre at the height people walk, so CaveModel can light
## them the same way. pack.gd calls make() after it saves cave.scn; alone:
##   godot --headless --path . --script res://tools/cave/people_light.gd   (under a minute)
##
## Two images (RGBA8, one pixel per CELL metres):
## glow rgb + lanterns; daylight + the way most light comes from (packed as in
## cave_light.gdshaderinc) + openness. Light is stored as in the points: sqrt(v / 8).

const CELL := 1.0
const REACH := 3          ## cells: how far off rock still counts for a spot
const LOW := -1.0         ## rock between these heights lights people
const HIGH := 6.5
const OUT := "res://models/cave/people_light.res"


func _initialize() -> void:
	make(load("res://models/cave/cave.scn"))
	OS.kill(OS.get_process_id())


static func make(cave: PackedScene) -> void:
	var model: Node3D = cave.instantiate()
	var box := AABB()
	for mi: MeshInstance3D in model.get_children():
		if mi.get_meta("surf") == "rock":
			box = mi.get_aabb() if box.size == Vector3.ZERO else box.merge(mi.get_aabb())
	var x0 := floorf(box.position.x) - REACH
	var z0 := floorf(box.position.z) - REACH
	var w := ceili((box.end.x - x0) / CELL) + REACH
	var h := ceili((box.end.z - z0) / CELL) + REACH
	var n := w * h
	const K := 9      # glow rgb, lanterns, daylight, way xyz, openness
	var sum := PackedFloat32Array()
	sum.resize(n * K)
	var hits := PackedFloat32Array()
	hits.resize(n)
	for mi: MeshInstance3D in model.get_children():
		if mi.get_meta("surf") != "rock":
			continue
		var a := mi.mesh.surface_get_arrays(0)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var c0: PackedByteArray = a[Mesh.ARRAY_CUSTOM0]
		var c1: PackedByteArray = a[Mesh.ARRAY_CUSTOM1]
		for i in v.size():
			var p := v[i]
			if p.y < LOW or p.y > HIGH:
				continue
			var at := floori((p.z - z0) / CELL) * w + floori((p.x - x0) / CELL)
			var o := at * K
			var j := i * 4
			var most := 0.0
			for k in 5:
				var b := (c0[j + k] if k < 4 else c1[j]) / 255.0
				sum[o + k] += b * b
				most += b * b
			var way := _unfold(c1[j + 1] / 127.5 - 1.0, c1[j + 2] / 127.5 - 1.0) * most
			sum[o + 5] += way.x
			sum[o + 6] += way.y
			sum[o + 7] += way.z
			sum[o + 8] += c1[j + 3] / 255.0
			hits[at] += 1.0
	model.free()
	var one := PackedByteArray()
	var two := PackedByteArray()
	one.resize(n * 4)
	two.resize(n * 4)
	for z in h:
		for x in w:
			var s := PackedFloat32Array()
			s.resize(K)
			var all := 0.0
			for dz in range(-REACH, REACH + 1):
				for dx in range(-REACH, REACH + 1):
					var xx := x + dx
					var zz := z + dz
					if xx < 0 or zz < 0 or xx >= w or zz >= h:
						continue
					var q := zz * w + xx
					if hits[q] == 0.0:
						continue
					var k := exp(-(dx * dx + dz * dz) / 4.0)      # every cell counts once, however finely its rock is cut
					for m in K:
						s[m] += sum[q * K + m] / hits[q] * k
					all += k
			if all == 0.0:
				continue
			var i := (z * w + x) * 4
			for m in 4:
				one[i + m] = roundi(sqrt(s[m] / all) * 255.0)
			two[i] = roundi(sqrt(s[4] / all) * 255.0)
			var f := _fold(Vector3(s[5], s[6], s[7]))
			two[i + 1] = roundi((f.x * 0.5 + 0.5) * 255.0)
			two[i + 2] = roundi((f.y * 0.5 + 0.5) * 255.0)
			two[i + 3] = roundi(s[8] / all * 255.0)
	var out := Resource.new()
	out.set_meta("from", Vector2(x0, z0))
	out.set_meta("cell", CELL)
	out.set_meta("glow_lamp", Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, one))
	out.set_meta("day_way", Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, two))
	print("people light %d x %d: " % [w, h], ResourceSaver.save(out, OUT, ResourceSaver.FLAG_COMPRESS))


static func _unfold(x: float, y: float) -> Vector3:
	var d := Vector3(x, y, 1.0 - absf(x) - absf(y))
	var t := maxf(-d.z, 0.0)
	d.x += -t if d.x >= 0.0 else t
	d.y += -t if d.y >= 0.0 else t
	return d.normalized()


static func _fold(d: Vector3) -> Vector2:
	var m := absf(d.x) + absf(d.y) + absf(d.z)
	if m < 1e-6:
		return Vector2.ZERO
	var p := Vector2(d.x, d.y) / m
	if d.z < 0.0:
		p = Vector2((1.0 - absf(p.y)) * (1.0 if p.x >= 0.0 else -1.0), (1.0 - absf(p.x)) * (1.0 if p.y >= 0.0 else -1.0))
	return p
