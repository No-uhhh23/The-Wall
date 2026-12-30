extends SceneTree
## Running at doors: how long it takes to get through, against the same run with
## no door, and that the leaf stays ahead of the body and a hand is out.
##   LOAD_PACE=0 godot --headless --fixed-fps 60 --path . --script res://tests/door_push.gd
## Pictures of one run (street side and over the shoulder), without --headless:
##   ... xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --fixed-fps 60 --resolution 480x400 ... -- OUT.jpg [walk|run] [class] [sex] [in|out]

const Designs := preload("res://scripts/outpost/town/doors/door_designs.gd")
var fails := 0
var world: Node3D


func check(ok: bool, what: String) -> void:
	print("  %s  %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		fails += 1


func _initialize() -> void:
	await process_frame
	world = Node3D.new()
	root.add_child(world)
	var ground := StaticBody3D.new()
	var gs := CollisionShape3D.new()
	gs.shape = WorldBoundaryShape3D.new()
	ground.add_child(gs)
	world.add_child(ground)
	var args := OS.get_cmdline_user_args()
	var single := TownDoor.make(world, "Tailor", Transform3D(Basis.IDENTITY, Vector3.ZERO), Designs.look("tailor", "Tailor"), {"swing": 110.0})
	var pair := TownDoor.make(world, "Chapel", Transform3D(Basis.IDENTITY, Vector3(30, 0, 0)), Designs.look("chapel", "Chapel"), {"swing": 110.0})
	var leaf := Node3D.new()      # hung like the ones modelled elsewhere: opens inward only
	leaf.position = Vector3(-0.8, 0, 0)
	leaf.rotation.y = deg_to_rad(100.0)
	var stand := Node3D.new()
	stand.position = Vector3(60, 0, 0)
	world.add_child(stand)
	stand.add_child(leaf)
	var modelled := TownDoor.adopt(stand, "Modelled", Transform3D.IDENTITY, [[leaf, -100.0]], {"c": 0.8, "hang": 0.0})
	var me: Adventurer = load("res://scenes/characters/player.tscn").instantiate()
	me.use_player_choice = args.is_empty()
	me.class_id = args[2] if args.size() > 2 else "metal"
	me.sex = args[3] if args.size() > 3 else "male"
	world.add_child(me)
	me.get_node("PlayerController").process_mode = Node.PROCESS_MODE_DISABLED
	me.global_position = Vector3(0, 0.05, 5)
	for i in 30:
		await physics_frame
	if args.size() > 0:
		await _pictures(me, single, args)
		OS.kill(OS.get_process_id())
		return
	for sprint: bool in [false, true]:
		var free := await _run(me, null, Vector3(-30, 0, 0), sprint, 1.0)
		for c: Array in [[single, 1.0, "single, in"], [single, -1.0, "single, out"], [pair, 1.0, "pair, in"], [modelled, 1.0, "one-way, pushed"], [modelled, -1.0, "one-way, pulled"]]:
			var r := await _run(me, c[0], (c[0] as Node3D).global_position, sprint, c[1])
			var lost: float = r.time - free.time
			check(lost < 0.32 and lost > 0.03, "%s %s: %.2f s lost, slowest %.1f m/s, hand out %.2f at the door" % [c[2], "sprinting" if sprint else "walking", lost, r.slow, r.hand])
			check(r.slow > 1.5, "    never stopped")
			if c[2] != "one-way, pulled":
				check(r.gap > 0.3, "    the leaf stays %.2f m ahead" % r.gap)
				check(r.hand > 0.6, "    a hand is on it")
	print("DOOR PUSH %s (%d failed)" % ["OK" if fails == 0 else "FAILED", fails])
	OS.kill(OS.get_process_id())


func _run(me: Adventurer, door: TownDoor, at: Vector3, sprint: bool, side: float) -> Dictionary:
	if door:
		door.close(true)
	me.move_intent = Vector3.ZERO
	me.velocity = Vector3.ZERO
	me.global_position = at + Vector3(0.1, 0.05, 4.5 * side)
	me.rotation.y = 0.0 if side > 0.0 else PI
	for i in 30:
		await physics_frame
	var r := {"time": 0.0, "slow": 99.0, "gap": 99.0, "hand": 0.0}
	me.wants_sprint = sprint
	var top := false
	while r.time < 4.0:
		me.move_intent = Vector3(0, 0, -side)
		await physics_frame
		r.time += 1.0 / Engine.physics_ticks_per_second
		var z := (me.global_position.z - at.z) * side
		top = top or z < 2.0
		if top:
			r.slow = minf(r.slow, absf(me.velocity.z))
		if door and door.has_method("spot") and absf(z) < 1.4:
			for i in door.hung().size():
				for k in 8:
					var p: Vector3 = door.spot(i, float(door.hung()[i][1]) * (k + 1) / 8.0, 0.0, side)[0]
					if (p.z - me.global_position.z) * side < 0.25:      # not the part already swung past them
						r.gap = minf(r.gap, Vector2(p.x - me.global_position.x, p.z - me.global_position.z).length())
			var push: Dictionary = me.look.get_driver()._push
			for s in push:
				r.hand = maxf(r.hand, push[s].w)
		if z < -2.5:
			break
	me.move_intent = Vector3.ZERO
	me.wants_sprint = false
	return r


func _pictures(me: Adventurer, door: TownDoor, args: PackedStringArray) -> void:
	var env := WorldEnvironment.new()
	env.environment = load("res://art/art_style.gd").environment("outpost_day")
	world.add_child(env)
	world.add_child(load("res://art/lighting/sun_rig.tscn").instantiate())
	var floor_ := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(30, 30)
	floor_.mesh = pm
	floor_.material_override = load("res://scripts/outpost/town/town_mats.gd").get_mat("flagstone")
	world.add_child(floor_)
	var cam := Camera3D.new()
	cam.fov = 45.0
	world.add_child(cam)
	cam.make_current()
	var side := -1.0 if args.size() > 4 and args[4] == "out" else 1.0
	var sprint := args.size() > 1 and args[1] == "run"
	me.global_position = Vector3(0.1, 0.05, 4.5 * side)
	me.rotation.y = 0.0 if side > 0.0 else PI
	me.wants_sprint = sprint
	var tiles: Array[Image] = []
	var n := 0
	while me.global_position.z * side > -1.6 and n < 200:
		me.move_intent = Vector3(0, 0, -side)
		await physics_frame
		await process_frame
		if me.global_position.z * side > 1.6:
			continue
		n += 1
		if n % (2 if sprint else 4) != 0 or tiles.size() >= 24:
			continue
		for v: Vector3 in [Vector3(2.6, 1.7, 1.0 * side), Vector3(0.9 * side, 2.0, 0) + Vector3(0, 0, 2.8 * side)]:
			var mid := Vector3(0, 1.1, 0.2 * side) if v.x > 2.0 else me.global_position + Vector3(0, 1.2, -0.6 * side)
			cam.look_at_from_position(v if v.x > 2.0 else me.global_position + v, mid)
			cam.force_update_transform()
			RenderingServer.force_draw(false)
			var im := root.get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			tiles.append(im)
	var w := tiles[0].get_width()
	var h := tiles[0].get_height()
	var cols := 6
	var s := Image.create(w * cols, h * 2 * ceili(tiles.size() / 2.0 / cols), false, Image.FORMAT_RGB8)
	for i in tiles.size():
		var k := i / 2
		s.blit_rect(tiles[i], Rect2i(0, 0, w, h), Vector2i(k % cols * w, (k / cols * 2 + i % 2) * h))
	s.save_jpg(args[0], 0.9)
	print("saved ", args[0])
