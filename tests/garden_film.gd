extends "res://tests/fountain_seat_test.gd"
## A short film of Lily's garden: somebody runs through the flowers, comes through the
## round gate and sits down by the fountain while the day goes. Frames only; ffmpeg joins them.
##   LOAD_PACE=0 xvfb-run -a godot --rendering-driver opengl3 --fixed-fps 24 --audio-driver Dummy --path . \
##     --script res://tests/garden_film.gd -- --out=/tmp/film --part=flowers|close|gate|sit [--who=apothecary:female] [--every=12]
## --every=N draws only each Nth frame (to look over the way and the framing first).

const FPS := 24.0

## [way walked, home x,z], how fast (1 = full walk), seconds, [camera from, to: x, up, z], [looks at from, to], hour, fov
const PARTS := {
	"flowers": [[Vector2(-2.6, -8.4), Vector2(-5.4, -11.4), Vector2(-8.0, -13.2), Vector2(-9.4, -18.0)], 0.5, 4.6,
		[Vector3(-1.5, 1.75, -6.2), Vector3(-5.4, 1.65, -10.4)], [], 10.0, 55.0],
	"close": [[Vector2(-6.6, -10.2), Vector2(-9.2, -16.0)], 0.42, 3.0,
		[Vector3(-10.5, 0.92, -12.0), Vector3(-10.35, 0.95, -12.6)], [], 10.0, 46.0],
	"gate": [[Vector2(-7.4, -20.6), Vector2(-9.0, -24.0), Vector2(-11.0, -27.6)], 0.42, 4.5,
		[Vector3(-6.4, 1.7, -17.2), Vector3(-9.2, 1.8, -23.6)], [Vector3(-12.0, 1.4, -29.0), Vector3(-13.0, 1.5, -31.0)], 10.0, 58.0],
}

var _n := 0


func _run() -> void:
	shoot = true
	var size: PackedStringArray = args.size.split("x")
	root.size = Vector2i(int(size[0]), int(size[1]))
	DirAccess.make_dir_recursive_absolute(args.out)
	RenderingServer.render_loop_enabled = false
	var part := str(args.get("part", "flowers"))
	var hour: float = PARTS[part][5] if PARTS.has(part) else 18.1
	WorldTime.frozen = true
	WorldTime.set_time(2, hour)
	var who: PackedStringArray = str(args.get("who", "apothecary:female")).split(":")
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
	await town._grow_plants()
	world.add_child(DayNight.new())
	for i in 10:
		await process_frame
	for cl in root.find_children("*", "CanvasLayer", true, false):
		if cl is ClockHud:
			cl.free()
	_floor(world)
	player.set_physics_process(true)
	if part != "sit":
		for cl: CanvasLayer in root.find_children("*", "CanvasLayer", true, false):
			cl.visible = false
	if part == "sit":
		await _sit(hosts, player)
	else:
		await _walk(player, PARTS[part])
	print("FILM %s: %d frames" % [part, _n])
	OS.kill(OS.get_process_id())


## Something to walk on: the lie of the land over the garden.
func _floor(world: Node3D) -> void:
	var tris := PackedVector3Array()
	for x in range(-24, 10):
		for z in range(-42, 0):
			var a: Vector3 = home.to_global(home._on(x, z))
			var b: Vector3 = home.to_global(home._on(x + 1, z))
			var c: Vector3 = home.to_global(home._on(x + 1, z + 1))
			var d: Vector3 = home.to_global(home._on(x, z + 1))
			tris.append_array([a, b, c, a, c, d])
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(tris)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	world.add_child(body)


func _spot3(v: Vector3) -> Vector3:
	return home.to_global(home._on(v.x, v.z) + Vector3(0, v.y, 0))


func _walk(player: Adventurer, p: Array) -> void:
	player.get_node("PlayerController").process_mode = Node.PROCESS_MODE_DISABLED
	cam = Camera3D.new()
	cam.fov = p[6]
	cam.near = 0.05
	cam.far = 4000.0
	home.get_parent().add_child(cam)
	ArtStyle.add_post(cam)
	cam.make_current()
	var way: Array = p[0]
	var at := func(v: Vector2) -> Vector3: return home.to_global(home._on(v.x, v.y))
	player.global_position = at.call(way[0]) + Vector3(0, 0.1, 0)
	var first: Vector3 = at.call(way[1]) - at.call(way[0])
	player.rotation.y = atan2(-first.x, -first.z)
	var to := 1
	var watch := player.global_position + Vector3(0, 0.9, 0)
	var total := int(p[2] * FPS)
	for i in range(-14, total):
		var left: Vector3 = at.call(way[to]) - player.global_position
		left.y = 0.0
		if left.length() < 0.7 and to < way.size() - 1:
			to += 1
		player.move_intent = left.normalized() * p[1] * clampf(left.length() * 1.5, 0.0, 1.0)
		var t := clampf(i / float(total), 0.0, 1.0)
		t = t * t * (3.0 - 2.0 * t)
		cam.global_position = _spot3((p[3][0] as Vector3).lerp(p[3][1], t))
		watch = watch.lerp(player.global_position + Vector3(0, 0.75, 0), 0.2)
		cam.look_at(watch if (p[4] as Array).is_empty() else _spot3((p[4][0] as Vector3).lerp(p[4][1], t)))
		await process_frame
		if i >= 0:
			_frame(i)


func _sit(hosts: Hosts, player: Adventurer) -> void:
	var seat: Node = home.court.get_node("FountainSeat")
	var ask: Dictionary = hosts.asked.filter(func(e: Dictionary) -> bool: return e.text.call() == "Sit by the fountain")[0]
	var a: float = home.court.BENCHES[0]
	player.global_position = seat.spot(a + 0.12, 3.35, 0.2)
	for i in 20:
		await physics_frame
	ask.run.call()
	var i := 0
	while i < int(12.0 * FPS):
		if i == int(4.6 * FPS):       # down, and the hours are let go by
			WorldTime.frozen = false
			Input.action_press("jump")
		if i == int(9.6 * FPS):
			Input.action_release("jump")
		if i > int(4.6 * FPS) and i <= int(9.6 * FPS):
			WorldTime.minutes += 200.0 / (5.0 * FPS)      # (quicker than in the game: the film is short)
		await process_frame
		_frame(i)
		i += 1


func _frame(i: int) -> void:
	if i % int(args.get("every", "1")):
		return
	RenderingServer.force_draw(false)
	root.get_texture().get_image().save_jpg("%s/%s_%04d.jpg" % [args.out, args.get("part", "flowers"), i], 0.93)
	_n += 1
