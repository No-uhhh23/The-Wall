extends SceneTree
## Screenshots of the intro cliff climb (needs a renderer, not --headless):
##   godot --audio-driver Dummy --path . --script res://tests/climb_shots.gd -- [prefix]
## Saves to user://shots/climb_<prefix>_*.png

var main: Node
var player: Node3D
var ctl: Node
var prefix := "now"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		prefix = args[0]
	_run.call_deferred()


func _shot(name: String) -> void:
	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("user://shots")
	root.get_viewport().get_texture().get_image().save_png("user://shots/climb_%s_%s.png" % [prefix, name])
	print("saved ", name)


func _pose(pos: Vector3, yaw: float, pitch: float) -> void:
	player.global_position = pos
	player.velocity = Vector3.ZERO
	player.rotation.y = yaw
	ctl._yaw = yaw
	ctl._pitch = pitch
	for i in 30:
		await physics_frame


func _cam_shot(cam: Camera3D, name: String, from: Vector3, to: Vector3) -> void:
	cam.global_position = from
	cam.look_at(to)
	cam.current = true
	await _shot(name)


func _run() -> void:
	root.size = Vector2i(1280, 720)
	SaveGame.new_game("metal", "female")
	var J := root.get_node("Journey")
	J.reset_for_new_game()
	J.intro_pending = true
	change_scene_to_file("res://scenes/main.tscn")
	await create_timer(1.0).timeout
	main = current_scene
	player = main.get_node("Player")
	ctl = player.get_node("PlayerController")
	var trail = main.get_node("ClimbTrail")
	var hosts = main.get_node("OutpostHosts")
	var director = main.get_node("IntroDirector")
	director.set_physics_process(false)
	await create_timer(6.0).timeout   # vista terrain build
	hosts.set_black(0.0)
	var pcam := player.find_child("Camera3D", true, false) as Camera3D
	# 1. The start ledge, looking along the first leg.
	await _pose(trail.start_point, trail.start_yaw, -0.15)
	await _shot("1_start_ledge")
	# 2. Walking a leg: the rail should run beside the path, never across it.
	var c1: Dictionary = trail.checkpoints[1]
	await _pose(c1["pos"] + Vector3(0, 0.3, 0), c1["yaw"], -0.1)
	await _shot("2_on_the_path")
	# 3. Mid climb, looking up the switchbacks.
	var c2: Dictionary = trail.checkpoints[2]
	await _pose(c2["pos"] + Vector3(c2["yaw"] * -8.0, 0.3, 0), c2["yaw"] + 0.6, 0.45)
	await _shot("3_switchbacks_up")
	# 4. Looking down from the top leg over the drop.
	var x4: float = trail.lane_x(4, 30.0)
	await _pose(Vector3(x4, trail.lane_y(4, 30.0) + 0.3, trail.cliff_z + trail.lane_inner_d(4, 30.0) + 1.6), PI * 0.85, -0.55)
	await _shot("4_looking_down")
	var cam := Camera3D.new()
	main.add_child(cam)
	cam.far = 30000
	cam.fov = 60
	var ax: float = trail.arrival.x
	var cz: float = trail.cliff_z
	# 5. The whole trail from out over the drop.
	await _cam_shot(cam, "5_trail_from_air", Vector3(ax - 35, -45, cz + 120), Vector3(ax - 35, -55, cz))
	# 6. Close on a hairpin landing from the air.
	var L1: Dictionary = trail._legs[1]
	var hx: float = L1["x0"] + L1["dir"] * trail.leg_length
	var hy: float = L1["y1"]
	await _cam_shot(cam, "6_hairpin", Vector3(hx - L1["dir"] * 14.0, hy + 9.0, cz + trail.face_d(hx, hy) + 18.0), Vector3(hx, hy, cz + trail.face_d(hx, hy) + 2.0))
	# 7. Over the shoulder on the trail looking out at the land below.
	var s7 := 40.0
	var x7: float = trail.lane_x(3, s7)
	var y7: float = trail.lane_y(3, s7)
	var z7: float = cz + trail.lane_inner_d(3, s7) + 1.2
	await _cam_shot(cam, "7_vista_from_trail", Vector3(x7, y7 + 2.2, z7), Vector3(x7 - 40.0, y7 - 25.0, z7 + 120.0))
	# 8b. The Warden, seen from out over the drop.
	var wx: float = trail.statue_x
	var wy: float = trail.statue_base + 24.0
	await _cam_shot(cam, "9_warden", Vector3(wx + 18.0, wy + 4.0, cz + 70.0), Vector3(wx, wy, cz + trail.vista_d(wx, wy)))
	cam.current = false
	pcam.current = true
	# 8. Arrival at the top.
	var arrive: Vector3 = hosts.spot("OutpostArrival")
	await _pose(trail.top_point + Vector3(0, 0.3, 4.0), 0.0, 0.05)
	await _shot("8_arrival")
	quit()
