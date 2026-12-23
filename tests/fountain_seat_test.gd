extends "res://tests/garden_studio.gd"
## Sitting by the fountain (scripts/housing/garden/fountain_seat.gd): the prompt at each
## bench, down onto the seat, the picture going round, the mouse, the hours, up again.
##   godot --headless --fixed-fps 20 --path . --script res://tests/fountain_seat_test.gd
##   xvfb-run godot --rendering-driver opengl3 --fixed-fps 20 --path . --script res://tests/fountain_seat_test.gd -- --out=/tmp/seat --who=apothecary:female   # with pictures
## Set XDG_DATA_HOME to a scratch folder.

class Talk:
	extends CanvasLayer
	var is_open := false

class Hosts:
	extends Node
	var dialogue: CanvasLayer = Talk.new()
	var intro_active := false
	var main: Node
	var asked: Array = []
	func add_interaction(where: Callable, radius: float, text: Callable, run: Callable, enabled := Callable(), priority := 0) -> void:
		asked.append({"pos": where, "radius": radius, "text": text, "run": run, "enabled": enabled, "priority": priority})

var fails := 0
var shoot := false


func ok(cond: bool, what: String) -> void:
	print("ok: " if cond else "FAIL: ", what)
	if not cond:
		fails += 1


func _stage() -> Node3D:
	var world := Node3D.new()
	world.name = "Main"
	root.add_child(world)
	var env := WorldEnvironment.new()
	env.name = "WorldEnvironment"
	env.environment = ArtStyle.environment("outpost_day")
	world.add_child(env)
	var sun: Node = load("res://art/lighting/sun_rig.tscn").instantiate()
	sun.name = "Sun"
	world.add_child(sun)
	return world


func _run() -> void:
	shoot = DisplayServer.get_name() != "headless"
	var size: PackedStringArray = args.size.split("x")
	root.size = Vector2i(int(size[0]), int(size[1]))
	DirAccess.make_dir_recursive_absolute(args.out)
	RenderingServer.render_loop_enabled = false
	WorldTime.frozen = true
	WorldTime.set_time(2, float(args.hours.get_slice(",", 0)))
	var who: PackedStringArray = str(args.get("who", "life:female")).split(":")
	var choice: GDScript = load("res://scripts/characters/player_choice.gd")
	choice.class_id = who[0]
	choice.sex = who[1]
	var world := _stage()
	var town := await _ground(world)
	home = load("res://scripts/housing/apothecary_home.gd").new()
	world.add_child(home)
	var hosts := Hosts.new()
	hosts.name = "OutpostHosts"
	hosts.main = world
	hosts.add_child(hosts.dialogue)
	world.add_child(hosts)
	var player: Adventurer = load("res://scenes/characters/player.tscn").instantiate()
	player.name = "Player"
	world.add_child(player)
	player.global_position = Vector3(0, 40, 0)
	player.set_physics_process(false)
	await home.build(town)
	if shoot:
		await town._grow_plants()
		world.add_child(DayNight.new())
	for i in 10:
		await process_frame
	for cl in root.find_children("*", "CanvasLayer", true, false):
		if cl is ClockHud:
			cl.free()
	var seat: Node = home.court.get_node("FountainSeat")
	var ground := StaticBody3D.new()               # (the studio's ground can't be stood on)
	var flat := CollisionShape3D.new()
	flat.shape = WorldBoundaryShape3D.new()
	(flat.shape as WorldBoundaryShape3D).plane = Plane(Vector3.UP, seat.spot(0.0, 0.0).y)
	ground.add_child(flat)
	world.add_child(ground)
	var asks: Array = hosts.asked.filter(func(e: Dictionary) -> bool: return e.text.call() == "Sit by the fountain")
	ok(asks.size() == 3, "a prompt at each of the three benches (%d)" % asks.size())
	player.set_physics_process(true)
	for b in asks.size():
		var ask: Dictionary = asks[b]
		var a: float = home.court.BENCHES[b]
		player.global_position = seat.spot(a + 0.12, 3.35, 0.2)
		player.velocity = Vector3.ZERO
		for i in 20:
			await physics_frame
		var at := player.global_position
		ok(at.distance_to(ask.pos.call()) < ask.radius and ask.enabled.call(), "bench %d can be used from in front of it" % b)
		var before: Camera3D = root.get_camera_3d()
		var done := [false]
		(func() -> void:
			await ask.run.call()
			done[0] = true).call()
		var t := 0
		while not seat.seated and t < 200:
			t += 1
			await process_frame
		ok(seat.seated, "bench %d: sat down after %.1f s" % [b, t / 20.0])
		var hips := Vector2(player.global_position.x, player.global_position.z).distance_to(Vector2(seat.spot(0.0, 0.0).x, seat.spot(0.0, 0.0).z))
		ok(absf(hips - 4.24) < 0.08, "bench %d: on the seat (%.2f m from the middle)" % [b, hips])
		ok(root.get_camera_3d() == seat.cam, "bench %d: its own picture" % b)
		if b == 0 or shoot:
			await _watch(seat, "bench%d" % b, 6 if b == 0 else 2)
		if b == 0:
			await _hands(seat, player)
		seat._leave = true
		t = 0
		while not done[0] and t < 120:
			t += 1
			await process_frame
		ok(done[0] and not seat.is_open and root.get_camera_3d() == before, "bench %d: up again, the game's own picture back" % b)
		for i in 10:
			await physics_frame
		ok(player.is_on_floor() and absf(player.global_position.y - at.y) < 0.12 and not player.has_meta(&"planted"), "bench %d: standing on the paving (%.2f from before)" % [b, player.global_position.y - at.y])
		ok(player.get_node("PlayerController").is_physics_processing(), "bench %d: the keys are theirs again" % b)
	print("RESULT fountain seat: %d failed" % fails)
	OS.kill(OS.get_process_id())


## Every shot in the round, from the moment it has arrived.
func _watch(seat: Node, n: String, shots: int) -> void:
	for s in shots:
		if s > 0:
			seat._shot = s
			seat._go(0.2)
		else:
			seat._k = 1.0
		for i in 30:
			await process_frame
		var eye: Vector3 = seat.cam.global_position
		var q := PhysicsRayQueryParameters3D.create(eye, seat.spot(seat._bench, 4.2, 1.02) if s in [1, 4] else seat.spot(0.0, 0.0, 2.2))
		q.exclude = [seat.player.get_rid()]
		if s in [1, 4]:
			ok(root.world_3d.direct_space_state.intersect_ray(q).is_empty(), "%s shot %d sees whoever sits there" % [n, s])
		if shoot:
			RenderingServer.force_draw(false)
			RenderingServer.force_draw(false)
			root.get_texture().get_image().save_jpg("%s/%s_%d.jpg" % [args.out, n, s], 0.92)


func _hands(seat: Node, player: Node3D) -> void:
	var m := InputEventMouseMotion.new()
	m.relative = Vector2(60, 10)
	seat._input(m)
	ok(seat._hand > 0.0, "the mouse takes the picture over")
	for i in 40:
		await process_frame
	if shoot:
		RenderingServer.force_draw(false)
		root.get_texture().get_image().save_jpg("%s/hand.jpg" % args.out, 0.92)
	for i in 200:
		await process_frame
	ok(seat._hand <= 0.0, "left alone, it drifts on")
	WorldTime.frozen = false
	var h := WorldTime.hour()
	Input.action_press("jump")
	for i in 60:
		await process_frame
	Input.action_release("jump")
	ok(fposmod(WorldTime.hour() - h, 24.0) > 0.7, "holding jump lets the hours pass (%.1f h in 3 s)" % fposmod(WorldTime.hour() - h, 24.0))
	WorldTime.frozen = true
	ok(seat.seated and player.is_inside_tree(), "and they are still sitting")
