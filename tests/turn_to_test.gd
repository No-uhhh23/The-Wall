extends SceneTree
## People turn to you like people (TurnTo): no jump, the head first, there in time, and nothing left running.
##   godot --headless --fixed-fps 60 --path . --script res://tests/turn_to_test.gd     (and once with --fixed-fps 30)
## Pictures of one turn (Vulkan or opengl3): -- --shots=DIR [--who=Maren:water|keeper:armory]   (you come from behind)

var bad := 0


func _initialize() -> void:
	_run.call_deferred()


func ok(good: bool, what: String) -> void:
	print("ok    " if good else "FAIL  ", what)
	bad += int(not good)


func _run() -> void:
	var out := ""
	var name_ := PackedStringArray(["Somebody"])
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="): out = a.substr(8)
		if a.begins_with("--who="): name_ = a.substr(6).split(":")
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	var ground := StaticBody3D.new()
	var flat := CollisionShape3D.new()
	flat.shape = WorldBoundaryShape3D.new()
	ground.add_child(flat)
	world.add_child(ground)
	var cam := Camera3D.new()
	cam.position = Vector3(0.0, 1.5, -3.2)
	cam.rotation.y = PI
	if out != "":      # you are the camera, and come from behind
		cam.position.y = 1.0
		cam.fov = 38.0
	world.add_child(cam)
	cam.make_current()
	if out != "":
		var sun := DirectionalLight3D.new()
		sun.rotation = Vector3(-0.8, 2.6, 0)
		world.add_child(sun)
		var we := WorldEnvironment.new()
		we.environment = Environment.new()
		we.environment.background_mode = Environment.BG_COLOR
		we.environment.background_color = Color(0.45, 0.5, 0.55)
		we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		we.environment.ambient_light_color = Color.WHITE
		we.environment.ambient_light_energy = 0.6
		world.add_child(we)
		DirAccess.make_dir_recursive_absolute(out)
	var who: Node3D = load("res://scenes/characters/adventurer.tscn").instantiate()
	who.display_name = name_[0]
	who.name = name_[0]
	if name_[0] == "keeper":
		who.set("class_id", "metal")
		load("res://scripts/characters/wardrobe.gd").keeper(who, name_[1])
	elif name_[0] != "Somebody":
		var known: Dictionary = load("res://scripts/people/people_roster.gd").info(load("res://scripts/people/people_roster.gd").key_for_name(name_[0]))
		who.set("class_id", name_[1] if name_.size() > 1 else String(known.cls))
		who.set("sex", known.sex)
	world.add_child(who)
	for n in who.get_children():
		if n.name.contains("Brain"):
			n.queue_free()
	for i in 60: await process_frame
	var Turn: GDScript = load("res://scripts/characters/turn_to.gd")
	var look: Node3D = who.get("look")
	for deg: float in ([180.0] if out != "" else [180.0, 90.0, -90.0, 40.0]):
		var first := PI if out != "" else 0.0
		who.rotation.y = first
		for i in 40: await process_frame
		var way: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, first + deg_to_rad(deg)) * 2.0
		Turn.call("face_point", who, who.global_position + way)
		var r: Array = await _watch(who, look, first + deg_to_rad(deg), out if deg == 180.0 else "")
		ok(maxf(r[0], r[1]) <= 15.0, "%4.0f degrees: at most %.1f degrees in 1/60 s (head %.1f)" % [deg, r[0], r[1]])
		ok(r[2] > 0.25 and r[2] < 0.95, "      there after %.2f s" % r[2])
		ok(r[3] > 6.0, "      the head is ahead of the body by up to %.0f degrees" % r[3])
		ok((r[4] > 0.04) == (absf(deg) > 60.0), "      a foot lifts %.0f cm" % (r[4] * 100.0))
	if out != "":
		OS.kill(OS.get_process_id())
	# the trade is over: a breath, then back to the counter
	who.rotation.y = PI
	for i in 40: await process_frame
	Turn.call("back", who, 0.0)
	var held := 0.0
	while held < 2.0 and absf(angle_difference(who.rotation.y, PI)) < 0.01:
		await process_frame
		held += root.get_process_delta_time()
	ok(held > 0.6 and held < 0.9, "after a trade they wait %.2f s before they turn back" % held)
	for i in 90: await process_frame
	# somebody who sits or works
	who.set_meta(&"planted", true)
	who.rotation.y = 0.0
	for i in 40: await process_frame
	Turn.call("face", who, 2.6)
	var sat: Array = await _watch(who, look, 2.6, "")
	var turned := rad_to_deg(angle_difference(look.global_rotation.y, (look.get("_bones")["head"] as Node3D).global_rotation.y))
	ok(who.rotation.y == 0.0 and sat[4] < 0.02, "sitting: the body stays and no foot lifts")
	ok(turned > 40.0 and turned < 75.0 and sat[1] <= 15.0, "      the head comes round %.0f degrees, at most %.1f in 1/60 s" % [turned, sat[1]])
	Turn.call("back", who, 0.0)
	for i in 120: await process_frame
	# (their own idle glances about go on, so only the turn is measured)
	ok(absf(float(look.get("_turn_head"))) < 0.02 and who.get_node_or_null("TurnTo") == null, "      and back again")
	who.remove_meta(&"planted")
	# you walk off while they turn, and are back at once
	who.rotation.y = 0.0
	for i in 40: await process_frame
	Turn.call("face", who, PI)
	for i in 12: await process_frame
	Turn.call("face", who, 0.0)
	for i in 5: await process_frame
	Turn.call("face", who, 2.0)
	var back: Array = await _watch(who, look, 2.0, "")
	ok(back[0] <= 15.0 and absf(angle_difference(who.rotation.y, 2.0)) < 0.02, "left early and back at once: ends facing you, at most %.1f degrees" % back[0])
	for i in 30: await process_frame
	ok(who.get_node_or_null("TurnTo") == null, "nothing runs once it is done")
	print("TURNING ", "PASSED" if bad == 0 else "FAILED: %d" % bad)
	OS.kill(OS.get_process_id())


## [most degrees in a sixtieth (body), (head), seconds until there, most the head was ahead, highest foot]
func _watch(who: Node3D, look: Node3D, to: float, out: String) -> Array:
	var bones: Dictionary = look.get("_bones")
	var head: Node3D = bones["head"]
	var low := minf((bones["ankle_l"] as Node3D).global_position.y, (bones["ankle_r"] as Node3D).global_position.y)
	var from := look.global_rotation.y
	var head_from := head.global_rotation.y
	var most := 0.0
	var head_most := 0.0
	var ahead := 0.0
	var foot := 0.0
	var t := 0.0
	var there := -1.0
	var side := signf(angle_difference(from, to))
	for i in 90:
		if out != "" and i % 4 == 0 and i < 48:
			root.get_texture().get_image().save_png("%s/turn_%02d.png" % [out, i])
		await process_frame
		var dt := root.get_process_delta_time()
		t += dt
		var now := look.global_rotation.y
		var h := head.global_rotation.y
		most = maxf(most, absf(rad_to_deg(angle_difference(from, now))) / dt / 60.0)
		head_most = maxf(head_most, absf(rad_to_deg(angle_difference(head_from, h))) / dt / 60.0)
		if t < 0.3:
			ahead = maxf(ahead, rad_to_deg(angle_difference(now, h)) * side)
		foot = maxf(foot, maxf((bones["ankle_l"] as Node3D).global_position.y, (bones["ankle_r"] as Node3D).global_position.y) - low)
		from = now
		head_from = h
		if there < 0.0 and absf(angle_difference(now, to)) < 0.05:
			there = t
	return [most, head_most, there, ahead, foot]
