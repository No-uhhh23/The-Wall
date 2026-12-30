extends SceneTree
## Checks the way-back arches in the land beyond (scripts/beyond/beyond_arch.gd).
## Run headless:
##   godot --headless --path . --script res://tests/beyond_arch_test.gd
## For every spawn: the arch is built where the old one stood, the crag faces
## outward, nothing of the crag is inside the tunnel, the walk from the spawn
## into the mouth is clear, and the trigger sends the player home.

var fails := 0


func _check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("FAIL: ", what)


## The crag's rocks that touch no ground (each rock is a mesh of its own within the crag's).
func _hanging(arch: Node3D, verts: PackedVector3Array, idx: PackedInt32Array, gen: BeyondWorldGen) -> Array[String]:
	var head := range(verts.size())
	var find := func(i: int) -> int:
		while head[i] != i:
			head[i] = head[head[i]]
			i = head[i]
		return i
	for t in range(0, idx.size(), 3):
		var a: int = find.call(idx[t])
		head[find.call(idx[t + 1])] = a
		head[find.call(idx[t + 2])] = a
	var low := {}
	var box := {}
	for i in verts.size():
		var h: int = find.call(i)
		var w: Vector3 = arch.global_transform * verts[i]
		low[h] = minf(low.get(h, INF), w.y - gen.drawn_height_at(w.x, w.z))
		box[h] = (box[h] as AABB).expand(verts[i]) if box.has(h) else AABB(verts[i], Vector3.ZERO)
	var out: Array[String] = []
	for h: int in low:
		var b: AABB = box[h]
		if low[h] > -0.1 and b.size.length() > 0.5 and b.end.y < arch._top \
				and not (absf(b.get_center().x) < arch._hw + 1.0 and b.get_center().z > -arch._d - 2.0 and b.get_center().z < 0.0):      # spires stand on the crag; flakes left by the tunnel are inside it
			out.append("a rock %.1f m wide hangs %.1f m over the ground at %s" % [b.size.x, low[h], b.get_center().snappedf(0.1)])
	return out


func _initialize() -> void:
	var t0 := Time.get_ticks_msec()
	var scene: Node = load(BeyondTravel.BEYOND_SCENE).instantiate()
	root.add_child(scene)
	await scene.world_ready
	print("world ready in %d ms" % (Time.get_ticks_msec() - t0))
	for i in 3:
		await physics_frame
	var space := (scene as Node3D).get_world_3d().direct_space_state
	var n := 0
	for m: Marker3D in scene.spawns_root.get_children():
		var arch = m.get_node_or_null("WayBack")
		_check(arch != null, "%s has a BeyondArch" % m.name)
		if arch == null:
			continue
		n += 1
		_check(arch.position.is_equal_approx(Vector3(0, 0, 7)), "%s arch stays 7 m behind the spawn" % m.name)
		var mi: MeshInstance3D = arch.get_node("Crag")
		var arr := mi.mesh.surface_get_arrays(0)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var nrms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		# Inside the tunnel (with a margin): no crag vertex.
		var inside := 0
		for v in verts:
			if absf(v.x) < arch._hw and v.y > 0.2 and v.y < arch._h and v.z > -arch._d and v.z < -0.7:
				inside += 1
		_check(inside == 0, "%s: %d crag vertices inside the tunnel" % [m.name, inside])
		# Faces wound so the normals point the way the face looks.
		var agree := 0
		for t in range(0, idx.size(), 3):
			var a := verts[idx[t]]
			var b := verts[idx[t + 1]]
			var c := verts[idx[t + 2]]
			var fn := (c - a).cross(b - a)
			if fn.dot(nrms[idx[t]] + nrms[idx[t + 1]] + nrms[idx[t + 2]]) > 0.0:
				agree += 1
		_check(agree > idx.size() / 3 * 0.9, "%s: winding agrees with normals (%d/%d)" % [m.name, agree, idx.size() / 3])
		# No rock of the crag hangs in the air: each reaches into the ground, or into the rock below it.
		for hang: String in _hanging(arch, verts, idx, scene.gen):
			_check(false, "%s: %s" % [m.name, hang])
		# Clear walk: from the spawn, chest high, straight into the mouth.
		var from := m.global_position + Vector3(0, 1.2, 0)
		var to: Vector3 = arch.to_global(Vector3(0, 1.2, -4.5))
		var q := PhysicsRayQueryParameters3D.create(from, to)
		q.exclude = [scene.player.get_rid()]
		var seal: Node = arch.get_node_or_null("Seal")      # shut until its wardens fall
		if seal:
			q.exclude += seal.find_children("*", "CollisionObject3D", true, false).map(func(b: CollisionObject3D) -> RID: return b.get_rid())
		q.collide_with_areas = false
		var hit := space.intersect_ray(q)
		_check(hit.is_empty(), "%s: walk into the mouth blocked by %s at %s" % [m.name, (hit.get("collider") as Node).get_path() if not hit.is_empty() else "", hit.get("position")])
		# Something solid above the tunnel and beside it (it is cut into rock).
		for probe: Vector3 in [Vector3(0, arch._h + 6.0, -arch._d * 0.5), Vector3(arch._hw + 3.0, arch._h * 0.5, -arch._d * 0.5)]:
			var down := PhysicsRayQueryParameters3D.create(arch.to_global(probe + Vector3(0, 60, 0)), arch.to_global(probe - Vector3(0, 5, 0)))
			_check(not space.intersect_ray(down).is_empty(), "%s: rock over/next to the tunnel at %s" % [m.name, probe])
		var hs := []
		for lp: Vector3 in [Vector3(0, 0, -2), Vector3(0, 0, 8), Vector3(-12, 0, 6), Vector3(12, 0, 6), Vector3(0, 0, 13)]:
			var gp: Vector3 = arch.to_global(lp)
			hs.append(snappedf(scene.gen.height_at(gp.x, gp.z) - arch.global_position.y, 0.1))
		print("  ground rel (mouth, court, L, R, front): ", hs)
		print("%s: %d verts, %d tris, region %s" % [m.name, verts.size(), idx.size() / 3, arch.gate.region])
	_check(n == BeyondTravel.SPAWNS.size(), "one arch per spawn (%d)" % n)
	# Walking into the mouth takes you home.
	var went := [false]
	var m0: Marker3D = scene.spawns_root.get_child(0)
	var arch0 = m0.get_node("WayBack")
	arch0.area.body_entered.connect(func(b: Node3D) -> void:
		if b == scene.player:
			went[0] = true)
	scene.ready_to_play = false   # don't actually leave the scene
	scene.player.global_position = arch0.to_global(Vector3(0, 1.0, -4.5))
	for i in 10:
		await physics_frame
	_check(went[0], "the trigger fires when the player walks into the mouth")
	print("arches: ", "OK" if fails == 0 else "%d FAILED" % fails)
	quit(1 if fails > 0 else 0)
