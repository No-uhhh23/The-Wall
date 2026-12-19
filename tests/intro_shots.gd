extends SceneTree
## Screenshots of the intro (needs a renderer, not --headless):
##   godot --audio-driver Dummy --path . --script res://tests/intro_shots.gd
## Saves to user://shots/intro_*.png

var main: Node
var player: Node3D
var ctl: Node


func _initialize() -> void:
	_run.call_deferred()


func _shot(name: String) -> void:
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("user://shots")
	root.get_viewport().get_texture().get_image().save_png("user://shots/intro_%s.png" % name)
	print("saved ", name)


func _pose(pos: Vector3, yaw: float, pitch: float) -> void:
	player.global_position = pos
	player.velocity = Vector3.ZERO
	player.rotation.y = yaw
	ctl._yaw = yaw
	ctl._pitch = pitch
	for i in 30:
		await physics_frame


func _run() -> void:
	root.size = Vector2i(1600, 900)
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
	# 1. The start ledge, looking along the first leg.
	await _pose(trail.start_point, trail.start_yaw, -0.15)
	await _shot("1_start_ledge")
	# 2. Mid climb, looking up the switchbacks.
	var c2: Dictionary = trail.checkpoints[2]
	await _pose(c2["pos"] + Vector3(c2["yaw"] * -8.0, 0.3, 0), c2["yaw"] + 0.6, 0.45)
	await _shot("2_switchbacks_up")
	# 3. Looking down from the top leg over the drop.
	var c4: Dictionary = trail.checkpoints[4]
	var x4: float = trail.lane_x(4, 30.0)
	await _pose(Vector3(x4, trail.lane_y(4, 30.0) + 0.3, trail.cliff_z + trail.lane_inner_d(4, 30.0) + 1.6), PI * 0.85, -0.55)
	await _shot("3_looking_down")
	# 4. Side view of the whole trail from out over the drop.
	var cam := Camera3D.new()
	main.add_child(cam)
	cam.far = 30000
	cam.global_position = Vector3(trail.arrival.x - 35, -45, trail.cliff_z + 120)
	cam.look_at(Vector3(trail.arrival.x - 35, -55, trail.cliff_z))
	cam.current = true
	await _shot("4_trail_from_air")
	cam.current = false
	(player.find_child("Camera3D", true, false) as Camera3D).current = true
	# 5. Arrival: the guide waiting at the top.
	var arrive: Vector3 = hosts.spot("OutpostArrival")
	hosts.brain_of(hosts.guide).place(arrive + Vector3(-1.5, 0, -2.5), 0.0)
	hosts.guide.rotation.y = 0.0
	await _pose(arrive + Vector3(1.5, 0.3, -6.5), -0.35, -0.08)
	hosts.dialogue.say([["Odric", "Easy, easy. The last ten steps are the ones that kill people. Legs go soft when they see the top."]])
	await create_timer(2.5).timeout
	await _shot("5_arrival_dialogue")
	hosts.dialogue._close()
	# 6. The shrine, rules talk.
	var sh: Vector3 = hosts.spot("TourShrine")
	hosts.brain_of(hosts.guide).place(sh, PI)
	await _pose(sh + Vector3(0, 0.3, 3.5), 0.0, -0.1)
	hosts.set_intro_objective("Follow Odric")
	hosts.dialogue.say([["Odric", "First rule of the outpost: no killing here. Draw steel on someone in the outpost and every soul in it turns on you."]])
	await create_timer(3.0).timeout
	await _shot("6_shrine_rules")
	hosts.dialogue._close()
	# 7. The inn: Ilsabet behind the bar.
	var keeper: Vector3 = hosts.spot("InnkeeperSpot")
	var door: Vector3 = hosts.spot("InnDoor")
	var front: Vector3 = keeper + (door - keeper).normalized() * 3.2
	var yaw := atan2(-(keeper - front).x, -(keeper - front).z)
	await _pose(front + Vector3(0, 0.3, 0), yaw, -0.1)
	hosts.dialogue.say([["Ilsabet", "First night under my roof is free. Every climber gets one. It's an old promise and I keep it."]])
	await create_timer(3.0).timeout
	await _shot("7_inn_innkeeper")
	hosts.dialogue._close()
	# 8. Morning: quest tracker.
	hosts.intro_active = false
	J.start_quest(J.QUEST)
	J.complete_step(J.QUEST, "rest")
	hosts._refresh_tracker()
	await _pose(hosts.spot("TourInn") + Vector3(0, 0.3, 0), PI, -0.05)
	hosts.toast("Quest started: A Bed for the Night")
	await create_timer(1.0).timeout
	await _shot("8_morning_quest")
	quit()
