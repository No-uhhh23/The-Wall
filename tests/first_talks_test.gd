extends SceneTree
## Every talk of the first day (greeting, the five stops of the tour, the inn), with Odric and you where the tour stands
## you: is the face of whoever speaks, or the thing that is named, in the picture and free?
##   godot --headless --fixed-fps 60 --path . --script res://tests/first_talks_test.gd [-- --sex=female --scale=1.5 --only=TourMarket,inn --shots=DIR]
## --shots wants a renderer: xvfb-run, --rendering-driver opengl3, LOAD_PACE=0. About 2 minutes.

const L := preload("res://scripts/intro/intro_lines.gd")
const FACE := 0.17

var opts := {}
var fails := 0
var fastest := 0.0
var longest := 0.0
var shots := 0
var p: Adventurer
var hosts: Node          # OutpostHosts
var box: DialogueBox


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		opts[a.trim_prefix("--").get_slice("=", 0)] = a.get_slice("=", 1)
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	OS.low_processor_usage_mode_sleep_usec = 0
	RenderingServer.render_loop_enabled = false
	root.size = Vector2i(1280, 720)
	if DisplayServer.get_name() == "headless":
		root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
	SaveGame.new_game("metal", opts.get("sex", "male"))
	root.get_node("Journey").finish_intro()
	change_scene_to_file("res://scenes/main.tscn")
	while true:
		await process_frame
		if current_scene and current_scene.has_node("OutpostHosts") and root.get_node("Loading")._curtain == null:
			hosts = current_scene.get_node("OutpostHosts")
			if hosts.props and hosts.props.things.has("ring") and hosts.props.things.has("keys"):
				break
	print("town after %d s" % (Time.get_ticks_msec() / 1000))
	root.content_scale_factor = float(opts.get("scale", "1.0"))
	p = current_scene.get_node("Player")
	box = hosts.dialogue
	await _frames(120)
	var director: Node = load("res://scripts/intro/intro_director.gd").new()
	director.hosts = hosts
	director.main = current_scene
	var odric: GuideBrain = hosts.brain_of(hosts.guide)
	var town: Node = hosts.town()
	var only: PackedStringArray = opts.get("only", "").split(",", false)
	var before: Vector3 = hosts.spot("OutpostArrival") + Vector3(0, 0, -9)
	for stop: String in ["greet"] + L.TOUR_ORDER + ["inn"]:
		var who: Adventurer = hosts.guide
		var him := before
		var me := Vector3.ZERO
		var lines: Array
		match stop:
			"greet":
				him = hosts.spot("OutpostArrival") + Vector3(0, 0, -2.6)
				me = hosts.spot("OutpostArrival")
				lines = L.GREETING + L.FELL["few"] + L.NAMES_HIMSELF + L.NOTICED["metal"] + L.SOME_PEOPLE
			"inn":
				who = hosts.innkeeper
				var keeper: Vector3 = hosts.spot("InnkeeperSpot")
				var out: Vector3 = (hosts.spot("InnDoor") - keeper).normalized()
				him = Vector3(keeper.x, keeper.y, keeper.z) + out * 2.2 + out.cross(Vector3.UP) * 1.2
				me = Vector3(keeper.x, keeper.y, keeper.z) + out * 2.6
				lines = L.INN_TALK + L.INN_WHY["gold"]
			_:
				# you come along behind him
				him = hosts.spot(stop)
				var road: PackedVector3Array = town.route(before, him)
				road.insert(0, before)
				road.append(him)
				me = him
				var left := 3.3
				for i in range(road.size() - 1, 0, -1):
					var d := me.distance_to(road[i - 1])
					if d >= left:
						me = me.move_toward(road[i - 1], left)
						break
					left -= d
					me = road[i - 1]
				before = him
				lines = L.TOUR[stop]
				if stop == "TourShrine":
					lines = lines + L.SHARD_LEANS
				elif stop == "TourWallGate":
					lines = lines + L.NOT_TOUCHED + L.PAST_THE_GATE
		if not only.is_empty() and not stop in only:
			continue
		odric.place(him)
		p.global_position = me + Vector3(0, 0.15, 0)
		p.velocity = Vector3.ZERO
		var ahead := who.global_position - me
		(p.get_node("PlayerController") as PlayerController)._yaw = atan2(-ahead.x, -ahead.z)
		await _frames(50)
		odric.stop()
		odric.face_point(p.global_position)
		await _frames(40)
		await _talk(stop, director._seen_things(lines))
	director.free()
	ok(fastest <= 8.4, "the view never moves faster than %.1f m/s" % fastest)
	print("longest frame as a line begins: %.1f ms" % longest)
	print("first talks: %d failure(s)" % fails)
	OS.kill(OS.get_process_id())


func ok(good: bool, what: String) -> void:
	print(("ok    " if good else "FAIL  ") + what)
	fails += int(not good)


func _talk(stop: String, lines: Array) -> void:
	box.say(lines)
	var view: TalkView = box._view
	var was := root.get_camera_3d().global_position
	for k in lines.size():
		for f in 120:
			var t := Time.get_ticks_usec()
			await process_frame
			if f < 3:
				longest = maxf(longest, (Time.get_ticks_usec() - t) / 1000.0)
			var at := root.get_camera_3d().global_position
			if k > 0 or f > 1:
				fastest = maxf(fastest, at.distance_to(was) * 60.0)
			was = at
		box._finish_typing()
		await process_frame
		var why := _seen(view)
		var named: bool = lines[k].size() > 2
		if why == "" and named and view._tall == 0.0:
			why = "the thing it names isn't shown"
		elif why == "" and not named and view._tall > 0.0 and lines[k][0] != "":
			why = "still at the thing"
		ok(why == "", "%s, line %d: %s  %s" % [stop, k + 1, String(lines[k][1]).left(38), why])
		if opts.has("shots"):
			DirAccess.make_dir_recursive_absolute(opts.shots)
			for i in 2:
				await process_frame
				RenderingServer.force_draw(false)
			root.get_texture().get_image().save_jpg("%s/%02d_%s.jpg" % [opts.shots, shots, stop], 0.9)
			shots += 1
		box._advanced.emit()
	await _frames(100)
	ok(not view.is_processing() and not TalkView.names_away(), "%s: the view is yours again" % stop)


## "" or what is wrong with the picture.
func _seen(view: TalkView) -> String:
	if not view.on or not is_instance_valid(view._who):
		return "the view isn't there"
	var cam := root.get_camera_3d()
	var free := Rect2(0, 0, root.get_visible_rect().size.x, box.top() - 10.0)
	var what := view._who
	var at := view._face_of(what)
	var points := [at + Vector3.UP * FACE, at - Vector3.UP * FACE] if view._tall == 0.0 else [at]
	for q: Vector3 in points:
		if cam.is_position_behind(q) or not free.has_point(cam.unproject_position(q)):
			return "out of the picture"
	var skip: Array[RID] = [p.get_rid()]
	if what is CollisionObject3D:
		skip.append((what as CollisionObject3D).get_rid())
	var hit := p.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(cam.global_position, at, 1 | TalkView.FIRE, skip))
	if not hit.is_empty() and (view._tall == 0.0 or hit.collider is Adventurer or (hit.position as Vector3).distance_to(at) > view._tall):
		return "behind %s" % hit.collider.name
	for n: Node3D in view._others(p, what) if view._tall == 0.0 else []:
		var head := TalkView.eyes(n)
		if cam.global_position.distance_to(head) < cam.global_position.distance_to(at) + 0.3 and not cam.is_position_behind(head) \
				and cam.unproject_position(head).distance_to(cam.unproject_position(at)) < 40.0:
			return "%s stands before the face" % n.name
	return ""
