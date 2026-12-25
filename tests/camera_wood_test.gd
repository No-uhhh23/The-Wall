extends SceneTree
## Zigzag through a wood of 60 trunks, half thin and half thick: how the camera takes a trunk slipping in right
## behind you. Steps are of the camera's distance from you, per 60th of a second. The number is the frame rate:
##   godot --headless --fixed-fps 60 --path . --script res://tests/camera_wood_test.gd -- 60 [--log]
## hidden: frames in which something solid is between the camera and the middle of you; close: something within
## 0.2 m of the lens; in it: the lens in something.

var world := Node3D.new()
var p: Adventurer
var pc: Node
var cam: Camera3D
var fails := 0
var fps := 60.0


func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	fails += int(not ok)


func _touches(r: float) -> bool:
	var ball := SphereShape3D.new()
	ball.radius = r
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = ball
	q.transform.origin = cam.global_position
	q.exclude = [p.get_rid()]
	return not world.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


func _hidden() -> bool:
	var q := PhysicsRayQueryParameters3D.create(cam.global_position, p.global_position + Vector3(0, 1.1, 0), 1)
	q.exclude = [p.get_rid()]
	return not world.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _go(what: String, seconds: float, speed: float, locked: bool) -> Dictionary:
	var r := {"step": 0.0, "big": 0, "hidden": 0, "longest": 0, "close": 0, "in": 0, "n": 0}
	p.walk_speed = speed
	p.sprint_speed = speed
	p.velocity = Vector3.ZERO
	p.global_position = Vector3(0, 0.05, 0)
	pc._yaw = 0.0
	pc._pitch = -0.12
	Input.action_press("move_forward")
	for i in int(fps * 0.5):
		await process_frame
	var run := 0
	var last := cam.position.z
	for i in int(seconds * fps):
		var t := i / fps
		var home := atan2(p.global_position.x, p.global_position.z)      # back towards the middle now and then
		var goal := home if p.global_position.length() > 17.0 else pc._yaw as float
		pc._yaw = lerp_angle(pc._yaw, goal, minf(4.0 / fps, 1.0)) + sin(t * 4.1) * 3.4 / fps
		if locked:      # stepping round a foe: sideways, the picture kept on the middle
			Input.action_release("move_forward")
			Input.action_press("move_left" if fmod(t, 3.0) < 1.5 else "move_right")
			pc._yaw = lerp_angle(pc._yaw, atan2(p.global_position.x - 3.0, p.global_position.z - 3.0), minf(8.0 / fps, 1.0))
		await process_frame
		var step := absf(cam.position.z - last) * fps / 60.0
		last = cam.position.z
		r.n += 1
		r.step = maxf(r.step, step)
		r.big += int(step > 0.5)
		run = run + 1 if _hidden() else 0
		r.hidden += int(run > 0)
		r.longest = maxi(r.longest, run)
		r.close += int(_touches(0.2))
		r["in"] += int(_touches(0.07))
	for a in ["move_forward", "move_left", "move_right"]:
		Input.action_release(a)
	print("%s: biggest step %.2f m, over half a metre %d, hidden %d of %d frames, longest %.2f s, close %d, in it %d" % [what, r.step, r.big, r.hidden, r.n, r.longest / fps, r.close, r["in"]])
	return r


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty() and args[0].is_valid_float():
		fps = float(args[0])
	Controls.apply()
	root.add_child(world)
	current_scene = world
	var floor_ := StaticBody3D.new()
	var fs := CollisionShape3D.new()
	fs.shape = WorldBoundaryShape3D.new()
	floor_.add_child(fs)
	world.add_child(floor_)
	var rng := RandomNumberGenerator.new()
	rng.seed = 60
	for i in 60:
		var b := StaticBody3D.new()
		var c := CollisionShape3D.new()
		var s := CylinderShape3D.new()
		s.radius = rng.randf_range(0.18, 0.32) if i % 2 else rng.randf_range(0.38, 0.7)
		s.height = 9.0
		c.shape = s
		b.add_child(c)
		var at := Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf_range(0.02, 1.0)) * 19.0
		b.position = Vector3(at.x, 4.5, at.y)
		world.add_child(b)
	p = load("res://scenes/characters/player.tscn").instantiate()
	world.add_child(p)
	for i in 60:
		await process_frame
	pc = p.get_node("PlayerController")
	cam = pc.camera
	for v: Array in [["on foot, running", 40.0, 6.5, false], ["at a gallop", 40.0, 13.0, false], ["round a foe, locked on", 30.0, 4.5, true]]:
		var r: Dictionary = await _go("%s at %d" % [v[0], fps], v[1], v[2], v[3])
		_check(r.step <= 0.5, "no step over half a metre")
		_check(r.longest / fps <= 0.2 + 1.0 / fps, "never hidden longer than 0.2 s")
	print("camera in the wood: %d failure(s)" % fails)
	OS.kill(OS.get_process_id())
