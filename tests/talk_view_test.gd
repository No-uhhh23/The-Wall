extends SceneTree
## Conversations: is the face of whoever speaks in the picture, clear of the box, with nothing solid at the lens and no
## jump in the view? In a bare room, 60 or 30 frames a second. -- --town: with the people of the real town where they stand
## (about 4 minutes). -- --shots=DIR: pictures as well (wants a renderer).
##   godot --headless --fixed-fps 60 --path . --script res://tests/talk_view_test.gd [-- --town --shots=DIR --only=Odric,...]

var fails := 0
var opts := {}
var world: Node3D
var p: Adventurer
var ctl: PlayerController
var box: DialogueBox
var fps := 60.0
var last := Transform3D()
var stats := {}


func ok(good: bool, what: String) -> void:
	print(("ok    " if good else "FAIL  ") + what)
	fails += int(not good)

const SCENE_BEYOND := "res://scenes/beyond/beyond.tscn"


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		opts[a.trim_prefix("--").get_slice("=", 0)] = a.get_slice("=", 1) if "=" in a else "1"
	for a in OS.get_cmdline_args():
		if a.is_valid_int() and int(a) in [30, 60]:
			fps = float(a)
	_run.call_deferred()


func _run() -> void:
	if opts.has("town"):
		await _town()
	elif opts.has("odric"):
		await _odric()
	elif opts.has("beyond"):
		await _beyond()
	else:
		await _room()
	print("talk view: %d failure(s)" % fails)
	OS.kill(OS.get_process_id())


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _block(at: Vector3, size: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	var c := CollisionShape3D.new()
	c.shape = BoxShape3D.new()
	(c.shape as BoxShape3D).size = size
	b.add_child(c)
	b.position = at
	world.add_child(b)
	return b


func _person(called: String, at: Vector3, tall := 1.0) -> Adventurer:
	var a: Adventurer = load("res://scenes/characters/adventurer.tscn").instantiate()
	a.display_name = called
	a.position = at
	var info := PeopleRoster.info(PeopleRoster.key_for_name(called))
	if info.has("cls"):
		a.class_id = info.cls
		a.sex = info.sex
	world.add_child(a)
	a.add_to_group("npcs")
	for n in a.get_children():
		if n is NpcCombatBrain or n is NpcBrain:
			n.process_mode = Node.PROCESS_MODE_DISABLED
	if a.look:
		a.look.scale *= tall
	return a


## One frame of the picture against what it should show.
func _look(them: Node3D, settled: bool) -> void:
	var cam := root.get_camera_3d()
	var step := cam.global_position.distance_to(last.origin)
	var turn := rad_to_deg(cam.global_basis.get_rotation_quaternion().angle_to(last.basis.get_rotation_quaternion()))
	last = cam.global_transform
	stats.step = maxf(stats.step, step)
	stats.turn = maxf(stats.turn, turn)
	if not settled:
		return
	stats.frames += 1
	var picture := root.get_visible_rect()
	var free := Rect2(0, 0, picture.size.x, box.top() - 18.0)
	var eyes := TalkView.eyes(them)
	var right := cam.global_basis.x
	var why := ""
	for q: Vector3 in [eyes + Vector3.UP * 0.17, eyes - Vector3.UP * 0.16, eyes + right * 0.12, eyes - right * 0.12]:
		if cam.is_position_behind(q) or not free.has_point(cam.unproject_position(q)):
			why = "out of the picture"
	var space := them.get_world_3d().direct_space_state
	var skip: Array[RID] = [p.get_rid()]
	if them is CollisionObject3D:
		skip.append(them.get_rid())
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(cam.global_position, eyes, 1, skip))
	if not hit.is_empty():
		why = "behind %s" % hit.collider.name
	if not picture.grow(1.0).encloses(box._panel.get_global_rect()):
		why = "the box is too big"
	if (-them.global_basis.z).dot(((p.global_position - them.global_position) * Vector3(1, 0, 1)).normalized()) < 0.7:
		why = "turned away"
	var good := why == ""
	if not good:
		stats.why = "%s, %.1f m away" % [why, p.global_position.distance_to(them.global_position)]
	stats.seen += int(good)
	var ball := PhysicsShapeQueryParameters3D.new()
	ball.shape = SphereShape3D.new()
	(ball.shape as SphereShape3D).radius = 0.27
	ball.collision_mask = 1
	ball.exclude = skip
	ball.transform.origin = cam.global_position
	stats.solid += int(not space.intersect_shape(ball, 1).is_empty())


func _fresh() -> void:
	stats = {"why": "", "frames": 0, "seen": 0, "solid": 0, "step": 0.0, "turn": 0.0}
	last = root.get_camera_3d().global_transform


func _tell(what: String, least := 0.95) -> void:
	var share: float = stats.seen / maxf(stats.frames, 1.0)
	ok(share >= least and stats.solid == 0 and stats.step <= 0.3 * maxf(1.0, 1.0), "%s: face whole in %.0f %% of %d frames, solid at the lens in %d, biggest step %.2f m and %.1f degrees  %s" % [what, share * 100.0, stats.frames, stats.solid, stats.step, stats.turn, stats.why])


func _talk(them: Node3D, what: String, least := 0.95) -> void:
	_fresh()
	var was := [ctl._yaw, ctl._pitch]
	var before := root.get_camera_3d().global_transform
	var quiet: Array[int] = []       # --cost, without --fixed-fps: what a frame takes before and in the talk
	for i in 90 if opts.has("cost") else 0:
		var t := Time.get_ticks_usec()
		await process_frame
		quiet.append(Time.get_ticks_usec() - t)
	var cost: Array[int] = []
	box.say([[them.display_name, "First, a few words that take a moment to read."], [them.display_name, "Then some more."]])
	var ease := int(fps * 1.5)
	for i in ease + int(fps):
		if them.has_node("GuideBrain"):      # whoever is talked to stays, as People._talk has it
			them.get_node("GuideBrain").stop()
		if opts.has("trace") and i % 25 == 0:
			var lens := PhysicsShapeQueryParameters3D.new()
			lens.shape = SphereShape3D.new()
			lens.shape.radius = 0.27
			lens.collision_mask = 1
			lens.transform.origin = root.get_camera_3d().global_position
			print("  %d me %s, them %s, lens %s, way %.2f in %.2f place %s on %s, at the lens %s" % [i, p.global_position.snappedf(0.1), them.global_position.snappedf(0.1), root.get_camera_3d().global_position.snappedf(0.01), box._view._k, box._view._in, box._view._place, box._view.on, p.get_world_3d().direct_space_state.intersect_shape(lens, 4).map(func(h: Dictionary) -> String: return "%s/%s" % [h.collider.get_parent().name, h.collider.name])])
		var began := Time.get_ticks_usec()
		await process_frame
		if i > 0:
			cost.append(Time.get_ticks_usec() - began)
		_look(them, i >= ease)
		if opts.has("film") and i % 2 == 0:
			RenderingServer.force_draw(false)
			DirAccess.make_dir_recursive_absolute(opts.film)
			root.get_texture().get_image().save_jpg("%s/%03d.jpg" % [opts.film, i / 2], 0.9)
	if opts.has("shots"):
		await _shot(what)
	if opts.has("cost"):
		var began_with: int = cost.slice(0, 20).max()
		for l: Array[int] in [quiet, cost]:
			l.sort()
		print("cost  %s: a frame %.1f ms before, %.1f in the talk; longest %.1f before, %.1f in it, %.1f as it starts" % [what, quiet[45] / 1000.0, cost[cost.size() / 2] / 1000.0, quiet.back() / 1000.0, cost.back() / 1000.0, began_with / 1000.0])
	box._finish_typing()
	box._advanced.emit()
	await process_frame
	_look(them, false)
	box._advanced.emit()
	for i in int(fps * 1.7):
		await process_frame
		_look(them, false)
	_tell(what, least)
	var cam := root.get_camera_3d()
	ok(ctl._yaw == was[0] and ctl._pitch == was[1] and cam.global_position.distance_to(before.origin) < 0.12 and rad_to_deg(cam.global_basis.get_rotation_quaternion().angle_to(before.basis.get_rotation_quaternion())) < 0.5 and not box._view.is_processing() and absf(cam.fov - float(GameSettings.get_value("fov"))) < 0.1, "%s: the old view is back (%.2f m off, %.0f degrees wide)" % [what, cam.global_position.distance_to(before.origin), cam.fov])


func _shot(called: String) -> void:
	for i in 2:
		RenderingServer.force_draw(false)
	DirAccess.make_dir_recursive_absolute(opts.shots)
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [opts.shots, called.to_snake_case().replace(" ", "_").replace(",", "")], 0.9)


func _room() -> void:
	Controls.apply()
	SaveGame.new_game("metal", "male")
	world = Node3D.new()
	root.add_child(world)
	current_scene = world
	_block(Vector3(0, -0.5, 0), Vector3(200, 1, 200))
	if opts.has("shots"):
		var env := WorldEnvironment.new()
		env.environment = ArtStyle.environment("outpost_day")
		world.add_child(env)
		world.add_child(load("res://art/lighting/sun_rig.tscn").instantiate())
		var mi := MeshInstance3D.new()
		mi.mesh = PlaneMesh.new()
		mi.mesh.size = Vector2(200, 200)
		mi.material_override = ArtStyle.toon(Color(0.36, 0.42, 0.22))
		world.add_child(mi)
		RenderingServer.render_loop_enabled = false
	p = load("res://scenes/characters/player.tscn").instantiate()
	world.add_child(p)
	ctl = p.get_node("PlayerController")
	box = DialogueBox.new()
	box.player = p
	world.add_child(box)
	await _frames(60)
	if opts.has("off"):
		GameSettings.set_value("talk_camera", false)
	if opts.has("cast"):         # --cast=Odric,Maren --shots=DIR: how each of them holds up close by
		for who: String in opts.cast.split(","):
			var one := _person(who.replace("_", " "), Vector3(0, 0, -2.2))
			await _frames(60)
			await _talk(one, one.display_name)
			one.free()
			await _frames(5)
		return
	var a := _person("Odric", Vector3(0, 0, -2.4))
	await _frames(30)
	await _talk(a, "in front of you")
	ctl._yaw = PI
	await _frames(40)
	await _talk(a, "behind your back")
	ctl._yaw = PI * 0.5
	await _frames(40)
	await _talk(a, "to your side")
	ctl._yaw = 0.0
	for tall: float in [0.62, 1.25]:
		a.look.scale = Vector3.ONE * tall
		await _frames(30)
		await _talk(a, "%.0f %% as tall" % (tall * 100.0))
	a.look.scale = Vector3.ONE
	# Walls: at your back, at your right, a low roof, a counter between you.
	for w: Array in [["a wall at your back", [Vector3(0, 1.5, 0.8), Vector3(8, 3, 0.4)]], ["a wall at your right", [Vector3(0.75, 1.5, 0), Vector3(0.4, 3, 9)]],
			["a wall at your left", [Vector3(-0.75, 1.5, 0), Vector3(0.4, 3, 9)]], ["a low roof", [Vector3(0, 2.35, 0), Vector3(9, 0.2, 9)]],
			["a counter between you", [Vector3(0, 0.55, -1.2), Vector3(4, 1.1, 0.6)]], ["a post in the way", [Vector3(0.22, 1.5, -1.3), Vector3(0.18, 3, 0.18)]]]:
		var b := _block(w[1][0], w[1][1])
		await _frames(40)
		await _talk(a, w[0])
		b.free()
		await _frames(20)
	# On stairs: they stand above you, then below.
	for up: float in [1.2, -1.2]:
		var steps := []
		for i in 9:
			var h := clampf(i * 0.2, 0.0, 1.2)      # from under you to under them
			steps.append(_block(Vector3(0, (h if up > 0.0 else 1.2 - h) * 0.5, 0.45 - i * 0.36), Vector3(3, maxf(h if up > 0.0 else 1.2 - h, 0.01), 0.36 if i < 8 else 1.6)))
		p.global_position = Vector3(0, 0.1 if up > 0.0 else 1.4, 0.3)
		a.global_position = Vector3(0, 1.4 if up > 0.0 else 0.1, -2.4)
		await _frames(40)
		await _talk(a, "stairs, %s you" % ("above" if up > 0.0 else "below"))
		for b in steps:
			b.free()
		p.global_position = Vector3(0, 0.1, 0)
		a.global_position = Vector3(0, 0.1, -2.4)
		await _frames(30)
	# They walk off in the middle of it: along with them for a while, then calmly back.
	_fresh()
	box.say([["Odric", "One."], ["Odric", "Two."]])
	await _frames(int(fps * 1.5))
	_fresh()
	for i in int(fps * 6.0):
		a.global_position += Vector3(0.35, 0, -1).normalized() * 1.6 / fps
		await process_frame
		_look(a, false)
	ok(stats.step <= 0.3 and not box._view.on and not box._view.is_processing(), "a speaker who walks off: biggest step %.2f m and %.1f degrees, and the old view is back" % [stats.step, stats.turn])
	for i in 2:
		box._finish_typing()
		box._advanced.emit()
		await process_frame
	a.global_position = Vector3(0, 0.1, -2.4)
	await _frames(int(fps))
	for scale: float in [0.8, 1.5]:
		root.content_scale_factor = scale
		await _frames(20)
		await _talk(a, "interface size %.1f" % scale)
		_fresh()
		box.ask("Odric", "Well? Which is it to be, then?", ["Show me around", "A bed, please", "Tell me about the Wall", "Nothing"])
		for i in int(fps * 3.0):
			await process_frame
			_look(a, i > int(fps * 2.0))
		if opts.has("shots"):
			await _shot("choices_%.1f" % scale)
		box._picked.emit(0)
		await _frames(int(fps * 1.7))
		_tell("interface size %.1f, four answers" % scale)
	root.content_scale_factor = 1.0
	# A fire where the view would stand first, and one before the face.
	var fire := _block(Vector3(0.62, 1.2, 0.62), Vector3(0.7, 2.4, 0.5))
	fire.collision_layer = TalkView.FIRE
	await _frames(20)
	await _talk(a, "a fire at your shoulder")
	ok(p.global_position.distance_to(Vector3(0, p.global_position.y, 0)) < 0.1, "nobody bumps into the body of a flame")
	fire.free()
	# A first line that nobody says: the face comes with the first one that somebody does, and stays with what you think.
	box.say([["", "It's warm."], ["Odric", "Must have been the sun."], ["", "He says it before I can."]])
	var shown := []
	for i in 3:
		await _frames(int(fps))
		shown.append(box._view.on)
		box._finish_typing()
		box._advanced.emit()
	ok(shown == [false, true, true], "a talk that begins with nobody's line shows the face from the second on: %s" % [shown])
	await _frames(int(fps * 2.0))
	# One line, and then one more after a pause, is no talk.
	shown = []
	for i in 2:
		box.say([["Odric", "Mind the step."]])
		await _frames(int(fps))
		shown.append(box._view.on)
		box._finish_typing()
		box._advanced.emit()
		await _frames(int(fps))
	ok(shown == [false, false], "single lines leave the view alone: %s" % [shown])
	# The mouse takes the view back, for the whole of the talk.
	box.say([["Odric", "One."], ["Odric", "Two."], ["Odric", "Three."]])
	await _frames(int(fps))
	ctl._yaw += 0.2
	await _frames(3)
	shown = [box._view.on]
	for i in 3:
		box._finish_typing()
		box._advanced.emit()
		await _frames(int(fps * 0.5))
		shown.append(box._view.on)
	ok(not true in shown, "looking round yourself ends it for this talk: %s" % [shown])
	ctl._yaw = 0.0
	await _frames(int(fps * 1.5))
	# A long talk: from the other shoulder once, as a line begins; a stranger's name goes and comes back.
	var c := _person("Maren", Vector3(-2.6, 0, -5.0))
	c.get_node("NameLabel").text = "Maren"
	await _frames(60)
	var tag: Label3D = c.get_node("NameLabel")
	var named := tag.modulate.a
	_fresh()
	var talk := []
	for i in 7:
		talk.append(["Odric", "Line %d of a long talk, long enough to be read for a moment." % i])
	box.say(talk)
	var sides := []
	var moved := 0       # frames in the middle of a line in which the view set out again
	for i in 7:
		await process_frame
		_look(a, false)
		var side: float = box._view._place[0]
		if sides.is_empty() or sides.back() != side:
			sides.append(side)
		for k in int(fps * 2.2):
			await process_frame
			_look(a, k > int(fps * 2.0))
			moved += int(box._view._place[0] != side)
		if i == 3:
			ok(named > 0.5 and tag.modulate.a < 0.05, "a stranger's name fades while the face is shown (%.2f, then %.2f)" % [named, tag.modulate.a])
			Notices.tell("News that can wait.")
			await _frames(int(fps * 0.5))
			ok(Notices._it._card.modulate.a < 0.05, "news stays off the face")
		box._finish_typing()
		box._advanced.emit()
	ok(sides.size() == 2 and moved == 0 and stats.seen == stats.frames and stats.step <= 0.3, "seven lines: %d places, %d changes inside a line, face whole in %d of %d, biggest step %.2f m %s" % [sides.size(), moved, stats.seen, stats.frames, stats.step, stats.why])
	await _frames(int(fps * 2.5))
	ok(tag.modulate.a > 0.5 and Notices._it._card.modulate.a > 0.5, "afterwards the name and the news are there (%.2f, %.2f)" % [tag.modulate.a, Notices._it._card.modulate.a])
	# Somebody whose way leads right between the two goes round them.
	box.say([["Odric", "One."], ["Odric", "Two."]])
	await _frames(int(fps))
	var at := Vector3(-5, 0, -1.2)
	var nearest := 9.0
	for i in int(fps * 9.0):
		var to := Vector3(5, 0, -1.2) - at
		at += TalkView.round_us(at, to.normalized()) * 1.6 / fps
		nearest = minf(nearest, Geometry2D.get_closest_point_to_segment(Vector2(at.x, at.z), Vector2(0, 0), Vector2(0, -2.4)).distance_to(Vector2(at.x, at.z)))
	ok(nearest > 1.0 and at.distance_to(Vector3(5, 0, -1.2)) < 1.0, "a passer-by goes round: never nearer than %.1f m, %.1f m from where they were going" % [nearest, at.distance_to(Vector3(5, 0, -1.2))])
	for i in 2:
		box._finish_typing()
		box._advanced.emit()
		await _frames(2)
	ok(TalkView.round_us(Vector3(-2, 0, -1.2), Vector3.RIGHT) == Vector3.RIGHT, "after the talk everybody walks as before")
	c.free()
	await _frames(40)
	# Two who take turns, skipped as fast as fingers go.
	var b2 := _person("Maren", Vector3(1.9, 0, -1.6))
	await _frames(30)
	_fresh()
	var lines := []
	for i in 10:
		lines.append([["Odric", "Maren"][i % 2], "Line %d." % i])
	box.say(lines)
	for i in 10:
		for k in int(fps * 0.15):
			await process_frame
			_look(a, false)
		box._finish_typing()
		box._advanced.emit()
	for i in int(fps * 1.7):
		await process_frame
		_look(a, false)
	ok(stats.step <= 0.3, "ten lines by two people skipped at once: biggest step %.2f m, %.1f degrees" % [stats.step, stats.turn])
	b2.free()
	# One line only: nothing moves.
	_fresh()
	box.say([["Odric", "Morning."]])
	for i in int(fps):
		await process_frame
		_look(a, false)
	ok(not box._view.is_processing() and stats.step < 0.02, "a single remark leaves the view alone")
	box._finish_typing()
	box._advanced.emit()
	await _frames(20)
	# Let go of at once.
	for how: String in ["hurt", "a menu", "in a duel"]:
		box.say([["Odric", "One."], ["Odric", "Two."], ["Odric", "Three."]])
		await _frames(int(fps))
		var was_on := box._view.is_processing()
		var menu := Node.new()
		match how:
			"hurt": Combat.health_of(p).take_damage(5.0, null, {})
			"a menu":
				menu.set_script(_open_menu())
				root.add_child(menu)
				menu.add_to_group("modal_ui")
			"in a duel": Combat.combatant_of(p)._duel = {"with": a}
		await _frames(3)
		ok(was_on and not box._view.is_processing() and not ctl.look_held and absf(root.get_camera_3d().fov - 70.0) < 2.0, "%s: the normal view at once" % how)
		menu.free()
		Combat.combatant_of(p)._duel = {}
		for i in 3:
			box._finish_typing()
			box._advanced.emit()
			await _frames(2)
		await _frames(30)
	GameSettings.set_value("camera_shake", false)
	box.say([["Odric", "One."], ["Odric", "Two."]])
	await _frames(3)
	_fresh()
	_look(a, true)
	ok(stats.seen == 1, "without camera motion it cuts to the face")
	box._finish_typing()
	box._advanced.emit()
	await process_frame
	box._advanced.emit()
	GameSettings.set_value("camera_shake", true)


func _open_menu() -> GDScript:
	var s := GDScript.new()
	s.source_code = "extends Node\nvar is_open := true\n"
	s.reload()
	return s


## --odric --film=DIR (opengl3, LOAD_PACE=0): the first talk at the top of the climb as it comes, 15 pictures a second.
func _odric() -> void:
	RenderingServer.render_loop_enabled = false
	SaveGame.new_game("metal", "male")
	var j := root.get_node("Journey")
	j.reset_for_new_game()
	j.intro_pending = true
	j.skip_climb = true
	change_scene_to_file("res://scenes/main.tscn")
	await process_frame
	for v in root.find_children("*", "SubViewport", true, false):
		(v as SubViewport).render_target_update_mode = SubViewport.UPDATE_DISABLED
	while current_scene == null or DialogueBox.speaking == 0 or root.get_node("Loading")._curtain != null:
		await process_frame
	DirAccess.make_dir_recursive_absolute(opts.film)
	var talk: DialogueBox = current_scene.get_node("OutpostHosts").dialogue
	print("%s, the box says: %s" % [root.get_node("GameClock").time_text() if root.get_node("GameClock").has_method("time_text") else "", talk._text.text.left(60)])
	for i in int(opts.get("frames", "260")):
		await process_frame
		if i % 4 == 0:
			RenderingServer.force_draw(false)
			root.get_texture().get_image().save_jpg("%s/%03d.jpg" % [opts.film, i / 4], 0.9)


## Five talks out in the land, at five gates: slopes, rocks and trees as they come.
func _beyond() -> void:
	SaveGame.new_game("metal", "male")
	root.get_node("Journey").finish_intro()
	change_scene_to_file(SCENE_BEYOND)
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 300000:
		await process_frame
		if current_scene and "ready_to_play" in current_scene and current_scene.ready_to_play:
			break
	print("beyond after %.0f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
	world = current_scene
	world.ready_to_play = false      # standing by a gate is not going home
	p = world.player
	ctl = p.get_node("PlayerController")
	box = DialogueBox.new()
	box.player = p
	world.add_child(box)
	for gate: StringName in world.gen.arrivals.keys().slice(0, 5):
		var at: Vector3 = world.gen.arrivals[gate][0]
		world.spawn_name = gate
		p.global_position = at + Vector3(0, 1.0, 0)
		p.velocity = Vector3.ZERO
		await world.terrain.refresh_now(at)
		var ahead := -p.global_basis.z * 2.3
		var them := _person("Lorcan", at + ahead + Vector3(0, 1.0, 0))
		await _frames(200)
		for m in get_nodes_in_group("mobs"):
			m.queue_free()
		await _talk(them, String(gate))
		them.free()


func _town() -> void:
	OS.low_processor_usage_mode_sleep_usec = 0
	RenderingServer.render_loop_enabled = false
	SaveGame.new_game("metal", "male")
	root.get_node("Journey").finish_intro()
	change_scene_to_file("res://scenes/main.tscn")
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 300000:
		await process_frame
		if current_scene and current_scene.has_node("OutpostHosts") and root.get_node("Loading")._curtain == null and Time.get_ticks_msec() - t0 > 5000:
			break
	print("town after %.0f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
	world = current_scene
	p = world.get_node("Player")
	ctl = p.get_node("PlayerController")
	box = world.get_node("OutpostHosts").dialogue
	await _frames(240)
	var only: PackedStringArray = opts.get("only", "").split(",", false)
	var most := int(opts.get("most", "24"))
	var seen := {}
	var no_view := []
	for n in get_nodes_in_group("story_npcs") + get_nodes_in_group("npcs"):
		if seen.size() >= most:
			break
		if not is_instance_valid(n) or not n is Adventurer or n == p or not n.is_visible_in_tree() or n.display_name == "" or seen.has(n.display_name) or (not only.is_empty() and not n.display_name in only):
			continue
		if n.has_node("NpcBrain"):       # rivals wander, trade and duel: they hold no talks
			continue
		if n.has_node("GuideBrain"):
			n.get_node("GuideBrain").stop()
		# In front of them, where somebody would stand to talk.
		var front: Vector3 = -n.global_basis.z * Vector3(1, 0, 1)
		var stood := false
		for turn: float in [0.0, 0.5, -0.5, 1.0, -1.0, 2.0, -2.0, PI]:
			for far: float in [2.2, 1.7, 2.8]:
				var at: Vector3 = n.global_position + front.normalized().rotated(Vector3.UP, turn) * far + Vector3(0, 0.25, 0)
				var ball := PhysicsShapeQueryParameters3D.new()
				ball.shape = CapsuleShape3D.new()
				ball.transform.origin = at + Vector3(0, 1.0, 0)
				ball.collision_mask = 1
				ball.exclude = [p.get_rid()]
				if p.get_world_3d().direct_space_state.intersect_shape(ball, 1).is_empty():
					p.global_position = at
					p.velocity = Vector3.ZERO
					stood = true
					break
			if stood:
				break
		if not stood:
			continue
		seen[n.display_name] = true
		for i in 50:
			if is_instance_valid(n) and n.has_node("GuideBrain"):
				n.get_node("GuideBrain").stop()
			await process_frame
		if not is_instance_valid(n) or n.global_position.distance_to(p.global_position) > 5.0:
			continue
		if TalkView.new()._choose(p, n).is_empty() if false else box._view._choose(p, n).is_empty():
			no_view.append(n.display_name)
			continue
		await _talk(n, n.display_name)
	print("%d people; no clear place for the camera: %s" % [seen.size(), no_view])
