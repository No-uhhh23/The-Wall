extends SceneTree
## The insides of the real town buildings, each built alone from TownBuilder's
## specs, and TownFurniture's pieces side by side. Seconds, not minutes.
## Run: LOAD_PACE=0 godot --rendering-driver opengl3 --audio-driver Dummy --path . --script res://tests/room_shots.gd [-- Bakery,Tailor --out=DIR --pieces --street=lamps,board]
## Names pick buildings (all when none are given), --pieces draws the furniture, --street what stands along the roads. Needs a renderer.

const Street := preload("res://scripts/outpost/town/street_props.gd")
const Carved := preload("res://scripts/outpost/town/ruin_stones.gd")

var cam: Camera3D
var world: Node3D
var out := "user://shots"


func _initialize() -> void:
	RenderingServer.render_loop_enabled = false
	var only: Array = []
	var pieces := false
	var street = null
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
		elif a == "--pieces":
			pieces = true
		elif a.begins_with("--street"):
			street = a.trim_prefix("--street").trim_prefix("=").split(",", false)
		else:
			only.append_array(a.split(","))
	DirAccess.make_dir_recursive_absolute(out)
	await process_frame
	world = Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	env.environment = ArtStyle.environment("outpost_day")
	world.add_child(env)
	world.add_child(load("res://art/lighting/sun_rig.tscn").instantiate())
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(300, 300)
	ground.mesh = pm
	ground.material_override = TownMats.get_mat("cobble")
	world.add_child(ground)
	cam = Camera3D.new()
	cam.near = 0.05
	world.add_child(cam)
	ArtStyle.add_post(cam)
	cam.make_current()
	for i in 3:
		await process_frame
		RenderingServer.force_draw(false)
	if pieces:
		await _pieces()
	if street != null:
		await _street(street)
	if not only.is_empty() or not (pieces or street != null):
		await _rooms(only)
	OS.kill(OS.get_process_id())


func _shot(name: String, from: Vector3, to: Vector3, fov := 70.0) -> void:
	cam.fov = fov
	cam.look_at_from_position(from, to)
	await process_frame
	RenderingServer.force_draw(false)
	RenderingServer.force_draw(false)
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [out, name], 0.9)


func _rooms(only: Array) -> void:
	var town := TownBuilder.new()
	town._define_roads()
	town._rng.seed = town.town_seed
	for s: Dictionary in town._building_specs():
		if s.has("rooms") or (not only.is_empty() and not (String(s.name) in only)):
			continue
		var d := s.duplicate()
		d.pos = Vector3.ZERO
		d.yaw = 0.0
		var t0 := Time.get_ticks_msec()
		var b: Dictionary = await TownBuilding.build(world, d)
		var ms := Time.get_ticks_msec() - t0
		var node: Node3D = b.node
		var inside := node.get_node_or_null("MeshInside") as MeshInstance3D
		var tris := 0
		for i in inside.mesh.get_surface_count():
			tris += inside.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX].size() / 3
		await process_frame
		var hw: float = float(s.w) * 0.5 - 0.35
		var hd: float = float(s.get("d", s.w)) * 0.5 - 0.35
		if s.get("round", false):
			hw *= 0.7
			hd *= 0.8
		var door: float = s.get("door_x", 0.0)
		await _shot(s.name + "_1", Vector3(door, 1.72, hd - 0.5), Vector3(door * 0.5, 1.2, -hd))
		await _shot(s.name + "_2", Vector3(-hw + 0.7, 1.72, hd - 0.7), Vector3(hw * 0.7, 1.0, -hd * 0.7))
		await _shot(s.name + "_3", Vector3(hw - 1.2, 1.72, -hd + 0.6 + (1.6 if s.get("stairs", false) else 0.0)), Vector3(-hw * 0.7, 1.1, hd))
		if s.get("stairs", false):
			var up: float = float(s.get("h1", 3.8)) + 0.15
			await _shot(s.name + "_4", Vector3(hw - 0.6, up + 1.7, hd - 0.3), Vector3(-hw, up + 0.7, -hd * 0.2))
			await _shot(s.name + "_5", Vector3(-hw + 0.9, up + 1.7, 0.3), Vector3(hw * 0.6, up + 0.5, hd))
		print("%s  %d ms, inside %d surfaces %d triangles" % [s.name, ms, inside.mesh.get_surface_count(), tris])
		node.free()
	town.free()


## Rows of furniture on a boarded floor, near enough to see how each is made.
func _pieces() -> void:
	var F := TownFurniture
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var rows := {
		"tables": func(t: TownMesh) -> void:
			for k in 6:
				F.table(t, Vector3(-3.0 + (k % 3) * 2.6, 0, -1.2 + (k / 3) * 2.0), 0.0, Vector2(1.5, 0.9), k > 2)
				F.stool(t, Vector3(-3.9 + k * 1.1, 0, 2.1)),
		"chairs": func(t: TownMesh) -> void:
			for k in 6:
				F.chair(t, Vector3(-2.6 + k, 0, 0), [20, -30, 150, 0, 60, 200][k])
			F.bench(t, Vector3(-1.4, 0, 1.4), 5, 2.0)
			F.bench(t, Vector3(1.4, 0, 1.5), -5, 2.0)
			F.pew(t, Vector3(0, 0, -1.4), 0, 3.0),
		"beds": func(t: TownMesh) -> void:
			F.bed(t, Vector3(-2.6, 0, 0), 10, "rug_red")
			F.bed(t, Vector3(-0.6, 0, 0), 0, "rug_blue", true)
			F.bed(t, Vector3(1.4, 0, 0), 0, "rug_green")
			F.bunk(t, Vector3(3.2, 0, -0.2), -10, "rug_red"),
		"stores": func(t: TownMesh) -> void:
			F.shelf(t, Vector3(-2.6, 0, -1.5), 0, 1.6, "books", rng)
			F.shelf(t, Vector3(-0.8, 0, -1.5), 0, 1.6, "jars", rng)
			F.shelf(t, Vector3(1.0, 0, -1.5), 0, 1.6, "goods", rng)
			F.counter(t, Vector3(-1.4, 0, 0.6), 0, 2.6)
			F.counter(t, Vector3(1.7, 0, 0.6), 170, 2.6)
			F.barrel(t, Vector3(2.7, 0, -1.0))
			F.barrel(t, Vector3(3.6, 0, -1.0), false),
		"fire": func(t: TownMesh) -> void:
			F.fireplace(t, Vector3(-2.0, 0, -1.5), 0, 1.8)
			F.anvil(t, Vector3(0.0, 0, 0.4), 20)
			F.cauldron(t, Vector3(1.4, 0, 0.6))
			F.weapon_rack(t, Vector3(1.4, 0, -1.5), 0, rng)
			F.candle_ring(t, Vector3(0.1, 1.9, 0.0), 0.5),
		"maps": func(t: TownMesh) -> void:
			F.map_table(t, Vector3(0, 0, 0), 0),
	}
	for name: String in rows:
		var t := TownMesh.new()
		t.box(Vector3(0, -0.02, 0), Vector3(12, 0.1, 8), "floor", Vector3.ZERO, false)
		t.box(Vector3(0, 2, -1.6), Vector3(12, 4, 0.1), "plaster", Vector3.ZERO, false)
		(rows[name] as Callable).call(t)
		var tris := 0
		for k: String in t._surfaces:
			tris += t._surfaces[k].v.size() / 3
		var holder := Node3D.new()
		world.add_child(holder)
		t.commit(holder, "Piece")
		await process_frame
		await _shot("piece_" + name, Vector3(0.6, 1.75, 4.2), Vector3(0, 0.6, 0), 62.0)
		await _shot("piece_%s_near" % name, Vector3(-0.6, 1.5, 2.6), Vector3(-1.6, 0.6, 0), 55.0)
		print("%s: %d triangles" % [name, tris])
		holder.free()


## What stands along the roads, each kind by itself: [draw, eye, looking at].
func _street(only: PackedStringArray) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var kinds := {
		"lamps": [func(t: TownMesh) -> void:
			for k in 5:
				TownProps.lamp_post(t, Vector3(-3.6 + k * 1.8, 0, 0), 0.0, rng), Vector3(0.4, 1.7, 6.0), Vector3(-0.4, 2.0, 0)],
		"fence": [func(t: TownMesh) -> void:
			Street.fence(t, [Vector2(-6, 1), Vector2(0, 0), Vector2(5, 2)], func(_x: float, _z: float) -> float: return 0.0, false), Vector3(-1.5, 1.6, 4.0), Vector3(0, 0.5, 0)],
		"stone_bridge": [func(t: TownMesh) -> void:
			Street.bridge(t, Vector3(0, 0.1, -6), Vector3(0, 0.1, 6), 4.5, true), Vector3(8.5, 1.6, 7.0), Vector3(0, 0.3, 0)],
		"stone_bridge_on": [func(t: TownMesh) -> void:
			Street.bridge(t, Vector3(0, 0.1, -6), Vector3(0, 0.1, 6), 4.5, true), Vector3(0.6, 1.8, 9.5), Vector3(0, 0.6, 0)],
		"wood_bridge": [func(t: TownMesh) -> void:
			Street.bridge(t, Vector3(0, 0.1, -6), Vector3(0, 0.1, 6), 2.6, false), Vector3(5.0, 1.8, 8.0), Vector3(0, 0.6, 0)],
		"board": [func(t: TownMesh) -> void:
			Street.notice_board(t), Vector3(0.7, 1.7, 3.0), Vector3(0, 1.6, 0)],
		"yard": [func(t: TownMesh) -> void:
			for k in 4:
				Street.straw_man(t, Vector3(-3.6 + k * 1.5, 0, 0), 0.0, k)
			for k in 2:
				Street.archery_butt(t, Vector3(2.4 + k * 1.8, 0, 0), 0.0, k), Vector3(0.2, 1.7, 4.4), Vector3(0.2, 1.0, 0)],
		"steles": [func(t: TownMesh) -> void:
			for k in 8:
				t.push_at(Vector3(-4.9 + k * 1.4, 0, 0), 0.0)
				Carved.stele(t, k, 60 + k * 7)
				t.pop(), Vector3(0, 1.7, 5.4), Vector3(0, 1.1, 0)],
		"menhirs": [func(t: TownMesh) -> void:
			for k in 5:
				t.push_at(Vector3(-4.6 + k * 2.3, -0.3, 0), 0.0)
				Carved.menhir(t, 2.8 + k * 0.4, 20 + k * 3, [8, 9, 10, 3, 5][k], k == 1)
				t.pop(), Vector3(0, 1.7, 7.0), Vector3(0, 1.8, 0)],
		"face": [func(t: TownMesh) -> void:
			t.push_at(Vector3(-3.0, 2.6, 0), 14.0)
			Carved.face(t, 2.6, 1.0, 3)
			t.pop()
			t.push_at(Vector3(3.0, 2.6, 0), -40.0)
			Carved.face(t, 2.6, 1.7, 8)
			t.pop(), Vector3(0, 2.2, 9.5), Vector3(0, 2.8, 0)],
		"legs": [func(t: TownMesh) -> void:
			for sx: float in [-1.0, 1.0]:
				Carved.foot(t, Vector3(sx * 1.3, 0, 0), 2.7, -sx)
				Carved.leg(t, Vector3(sx * 1.3, 0.55, -0.18), 5.4 if sx < 0.0 else 2.9, 1.0, 5 if sx < 0.0 else 9), Vector3(2.6, 1.8, 7.5), Vector3(0, 2.6, 0)],
		"flags": [func(t: TownMesh) -> void:
			Street.flag_pole(t, Vector3(-4, 0, 0), 4.9)
			Street.flag_pole(t, Vector3(5, 0, 1), 4.9)
			Street.bunting(t, Vector3(-4, 4.6, 0), Vector3(5, 4.6, 1), 5, 0.6), Vector3(0, 1.7, 6.0), Vector3(-0.3, 3.0, 0)],
	}
	for name: String in kinds:
		if not only.is_empty() and not name in only:
			continue
		var t := TownMesh.new()
		(kinds[name][0] as Callable).call(t)
		var tris := 0
		for key: String in t._surfaces:
			tris += (t._surfaces[key].v as PackedVector3Array).size() / 3
		var holder := Node3D.new()
		world.add_child(holder)
		if name.begins_with("stone_bridge") or name == "wood_bridge":
			holder.position.y = 1.2      # the banks are not here: lift it to see the arch
		t.commit(holder, name)
		await process_frame
		await _shot("st_" + name, (kinds[name][1] as Vector3) + holder.position, (kinds[name][2] as Vector3) + holder.position)
		print("%s  %d triangles" % [name, tris])
		holder.free()
