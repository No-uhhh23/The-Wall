extends SceneTree
## Does every open door hang clear of its own house? Measures what of the house's drawn shapes stands in the way
## of a leaf that opens out to the street, for all town houses and the manor (cottage, one storey, two storeys).
##   LOAD_PACE=0 godot --headless --path . --script res://tests/door_fit.gd [-- --only=Name,Manor0]
## With pictures (shut from inside, open from the street, open from inside), without --headless:
##   LOAD_PACE=0 xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --resolution 960x720 --path . \
##     --script res://tests/door_fit.gd -- --only=Manor0 --dir=/tmp/shots

const House := preload("res://scripts/housing/manor_house.gd")
const Studio := preload("res://tests/place_studio.gd")

var fails := 0
var dir := ""


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var only := PackedStringArray()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="): only = a.substr(7).split(",")
		elif a.begins_with("--dir="): dir = a.substr(6)
	RenderingServer.render_loop_enabled = false
	await process_frame
	var world := Node3D.new()
	root.add_child(world)
	if dir != "":
		DirAccess.make_dir_recursive_absolute(dir)
		_light(world)
	var town: Node = load("res://scripts/outpost/town/town_builder.gd").new()
	town._define_roads()
	town._rng.seed = town.town_seed
	var n := 0
	for s: Dictionary in town._building_specs():
		n += 1
		if s.get("rooms", "") == "lily" or (not only.is_empty() and not s.name in only):
			continue
		var q := s.duplicate()
		q.pos = Vector3(60.0 * (n % 8), 0, 60.0 * (n / 8))
		q.yaw = 0.0
		var b: Dictionary = await TownBuilding.build(world, q)
		await _look(b.node, s.name)
		b.node.free()
	for stage: int in [0, 4, 8]:
		if not only.is_empty() and not "Manor%d" % stage in only:
			continue
		SaveGame.new_game("metal", "male")
		SaveGame.extra.clear()
		PlayerData.started = false
		PlayerData.ensure_started()
		WorldTime.set_time(1, 10.0)
		Studio.own("%s,%d" % [Homestead.PLOTS[0].id, stage])
		var node := Node3D.new()
		world.add_child(node)
		await House.new().build(node)
		await _look(node, "Manor%d" % stage)
		node.free()
	print("[door_fit] %s" % ("all clear" if fails == 0 else "%d doors catch on something" % fails))
	OS.kill(OS.get_process_id())


## Every triangle of the house near each door, in the door's own space.
func _look(house: Node3D, who: String) -> void:
	await process_frame
	var doors := house.find_children("*", "TownDoor", true, false)
	for d: TownDoor in doors:
		var into := d.global_transform.affine_inverse()
		var worst := {}      # side -> [how high it reaches, where]
		var hits := {}
		var tops := {}      # side -> how high the leaf reaches, every 5 cm from its hinge
		for l: Array in d.leaves:
			var high := PackedFloat32Array()
			high.resize(40)
			var f := (d.get_node(l[0] + "/LeafFar") as MeshInstance3D).mesh.get_faces()
			for k in range(0, f.size(), 3):
				for j in 21:
					for e in 3:
						var p := f[k + e].lerp(f[k + (e + 1) % 3], j / 20.0)
						var bin := clampi(int(absf(p.x - l[1] * d.half) / 0.05), 0, 39)
						high[bin] = maxf(high[bin], p.y)
			tops[l[1]] = high
		for mi: MeshInstance3D in house.find_children("*", "MeshInstance3D", true, false):
			if d.is_ancestor_of(mi) or mi.mesh == null:
				continue
			var to := into * mi.global_transform
			if not (to * mi.get_aabb()).grow(0.1).intersects(AABB(Vector3(-2.6, 0.2, -0.05), Vector3(5.2, 2.2, 1.8))):
				continue
			for si in mi.mesh.get_surface_count():
				var arr := mi.mesh.surface_get_arrays(si)
				var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] else PackedInt32Array(range(v.size()))
				for k in range(0, ix.size(), 3):
					var t := [to * v[ix[k]], to * v[ix[k + 1]], to * v[ix[k + 2]]]
					for l: Array in d.leaves:
						var side: float = l[1]
						var wide := d.half * (1.0 if d.leaves.size() > 1 else 2.0)
						for turn: float in [0.3, 0.6, 1.0]:      # on its way, and wide open
							var box := Transform3D(Basis(Vector3.UP, side * deg_to_rad(float(l[3])) * turn), Vector3(side * d.half, 0, d.hang)).affine_inverse()
							# leaf space: x along the leaf (towards the middle of the doorway), z its thickness
							var at := _crosses(box, t, -side, wide, tops[side])
							if at != Vector3.INF:
								hits[side] = hits.get(side, 0) + 1
								worst[side] = box.affine_inverse() * at
								break
		if not hits.is_empty():
			fails += 1
			for side in hits:
				print("  CATCHES %s/%s side %d: %d triangles, near %.2v" % [who, d.name, side, hits[side], worst[side]])
		if dir != "":
			await _shoot(d, who)


static func _crosses(box: Transform3D, t: Array, s: float, wide: float, tops: PackedFloat32Array) -> Vector3:
	# where, or INF. Sample the triangle finely enough for a post of 4 cm
	var q := [box * t[0], box * t[1], box * t[2]]
	var lo: Vector3 = (q[0] as Vector3).min(q[1]).min(q[2])
	var hi: Vector3 = (q[0] as Vector3).max(q[1]).max(q[2])
	var a0 := 0.02 if s > 0.0 else -wide
	var a1 := wide if s > 0.0 else -0.02
	if hi.x < a0 or lo.x > a1 or hi.y < 0.2 or lo.y > 3.2 or hi.z < -0.02 or lo.z > 0.05:
		return Vector3.INF
	var n := clampi(ceili(maxf((q[1] - q[0]).length(), (q[2] - q[0]).length()) / 0.03), 1, 80)
	for i in n + 1:
		for j in n + 1 - i:
			var p: Vector3 = q[0] + (q[1] - q[0]) * (float(i) / n) + (q[2] - q[0]) * (float(j) / n)
			if p.x > a0 and p.x < a1 and p.y > 0.2 and p.y < tops[clampi(int(absf(p.x) / 0.05), 0, 39)] - 0.02 and p.z > -0.02 and p.z < 0.05:
				return p
	return Vector3.INF


func _shoot(d: TownDoor, who: String) -> void:
	var cam := Camera3D.new()
	d.add_child(cam)
	cam.make_current()
	cam.fov = 58.0
	for view: Array in [["in", Vector3(0.5, 1.65, -4.2), Vector3(0, 1.6, 0), false], ["out", Vector3(-0.5, 1.7, 4.6), Vector3(0, 1.4, 0), false], ["open", Vector3(-1.2, 1.7, 3.6), Vector3(0.5, 1.3, 0), true]]:
		d._t = 1.0 if view[3] else 0.0
		d.is_open = view[3]
		d._way = -1.0
		if d.leaves.size() == 1 and d.leaves[0][1] < 0.0 and view[3]:
			view[1].x *= -1.0
			view[2].x *= -1.0
		d._pose()
		cam.position = view[1]
		cam.look_at(d.global_transform * (view[2] as Vector3))
		await process_frame
		RenderingServer.force_draw(false)
		RenderingServer.force_draw(false)
		root.get_texture().get_image().save_jpg("%s/%s_%s_%s.jpg" % [dir, who.replace(" ", "_"), d.name, view[0]], 0.9)
	cam.free()


func _light(world: Node3D) -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 28, 0)
	sun.light_energy = 1.2
	sun.shadow_enabled = true
	world.add_child(sun)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.6, 0.72, 0.85)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.95, 0.92, 0.9)
	env.ambient_light_energy = 0.7
	we.environment = env
	world.add_child(we)
