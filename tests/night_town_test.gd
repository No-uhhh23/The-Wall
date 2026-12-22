extends SceneTree
## The outpost after dark: counters close, the bell wakes a keeper, and the
## watch walks. SHOT_OUT=<dir> with a window also takes pictures.

var _bad := 0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("  ok    " if ok else "FAIL  ", what)
	if not ok:
		_bad += 1


func wait(s: float) -> void:
	await create_timer(s).timeout


func shot(name: String, from: Vector3, to: Vector3) -> void:
	if OS.get_environment("SHOT_OUT") == "":
		return
	var gm: Node = current_scene.find_children("*", "GameMenu", true, false)[0]
	if gm.get("is_open"):
		gm.close()
		await wait(0.5)
	var old := root.get_camera_3d()
	var cam := Camera3D.new()
	current_scene.add_child(cam)
	cam.global_position = from
	cam.look_at(to)
	cam.make_current()
	for i in 12:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [OS.get_environment("SHOT_OUT"), name], 0.88)
	old.make_current()
	cam.queue_free()


func _run() -> void:
	SaveGame.new_game("warrior", "male")
	SaveGame.intro_done = true
	PlayerData.ensure_started()
	WorldTime.set_time(2, 14.0)
	change_scene_to_file("res://scenes/main.tscn")
	await wait(3.0)
	var main := current_scene
	var p: Adventurer = main.get_node("Player")
	var om = main.get_node("OutpostMerchants")
	var hosts = main.get_node("OutpostHosts")
	for i in 60:
		await wait(0.1)
		if om.stands.size() > 5:
			break
	var st: Dictionary = {}
	for s in om.stands:
		if s.shop.id == "stall_plate":
			st = s
	if st.is_empty():
		print("stands: ", om.stands.map(func(s: Dictionary) -> String: return s.shop.id))
		quit(1)
		return
	var fwd := Vector3(-sin(st.yaw), 0, -cos(st.yaw))
	var before: Vector3 = st.pos + fwd * 9.0 + Vector3(0, 0.5, 0)
	p.global_position = before
	await wait(1.5)
	check(is_instance_valid(st.body), "keeper at the counter by day")
	check(not om.asleep(st), "open by day")

	WorldTime.set_time(2, 22.5)
	p.global_position = st.pos + fwd * 70.0 + Vector3(0, 1, 0)
	await wait(1.5)
	check(not is_instance_valid(st.body) and om.asleep(st), "gone to bed after ten")
	p.global_position = before
	await wait(1.5)
	check(st.get("sign") != null and st.sign.visible, "a closed sign on the counter")
	var up: float = st.sign.global_position.y - st.pos.y
	check(up > 0.5 and up < 1.0, "at counter height (%.2f m)" % up)
	await shot("closed", st.sign.global_position + fwd * 2.2 + Vector3(0, 0.7, 0), st.sign.global_position + Vector3(0, 0.1, 0))

	p.global_position = st.pos + fwd * 2.4 + Vector3(0, 0.3, 0)
	await wait(0.8)
	var said := [false]
	var ring := func() -> void:
		await om.open_shop(st.shop, st)
		said[0] = true
	ring.call()
	for i in 80:
		await wait(0.1)
		if hosts.dialogue.is_open:
			hosts.dialogue._finish_typing()
			hosts.dialogue._advanced.emit()
		if om.shop_menu.is_open:
			break
	check(is_instance_valid(st.body), "the bell brings the keeper down")
	check(om.shop_menu.is_open, "and they trade")
	om.shop_menu.close()
	await wait(1.0)
	check(is_instance_valid(st.body) and not st.sign.visible, "still there while you stand by")
	p.global_position = st.pos + fwd * 70.0 + Vector3(0, 1, 0)
	await wait(2.0)
	check(not is_instance_valid(st.body), "back to bed when you go")
	var owl: Dictionary = om.stands.filter(func(s: Dictionary) -> bool: return s.shop.id == "tavern")[0]
	check(not om.asleep(owl), "the tavern stays open")

	var air := {}
	var folk := main.find_children("*", "Adventurer", true, false).filter(func(a: Node) -> bool: return a.is_in_group("npcs") and a.visible)
	for i in 80:
		await wait(0.1)
		for a in folk:
			if is_instance_valid(a) and not a.is_on_floor():
				air[a] = int(air.get(a, 0)) + 1
	var hoppers := air.keys().filter(func(a: Variant) -> bool: return int(air[a]) > 24)
	for a: Node3D in hoppers:
		print("        ", a.name, " at ", a.global_position)
	check(hoppers.is_empty(), "nobody hops on the spot (%d of %d)" % [hoppers.size(), folk.size()])
	# Two people stuck on the way to the same corner are not put inside each other.
	var pair := folk.filter(func(a: Variant) -> bool: return is_instance_valid(a) and a.has_node("NpcBrain")).slice(0, 2)
	var corner: Vector3 = pair[0].global_position
	pair[1].global_position = pair[1]._free_ground(corner)
	await physics_frame
	var gap: float = pair[1].global_position.distance_to(corner)
	check(gap > 0.7 and gap < 4.0, "stuck people get a spot of their own (%.1f m apart)" % gap)
	if OS.get_environment("SHOT_OUT") != "":
		var gm: Node = main.find_children("*", "GameMenu", true, false)[0]
		gm.open("settings")
		await wait(0.8)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg(OS.get_environment("SHOT_OUT") + "/settings.jpg", 0.9)
		gm.close()
		await wait(0.5)
	var nw: Node = main.get_node("NightWatch")
	for i in 100:
		await wait(0.1)
		if is_instance_valid(nw.watch):
			break
	check(is_instance_valid(nw.watch), "the watch is out")
	if is_instance_valid(nw.watch):
		var w: Adventurer = nw.watch
		var start := w.global_position
		var far := 0.0
		for i in 60:
			await wait(0.25)
			far = maxf(far, w.global_position.distance_to(start))
		check(far > 5.0, "and walks the round (%.1f m in 15 s)" % far)
		var dir := -w.global_basis.z
		await shot("watch", w.global_position + dir * 4.0 + w.global_basis.x * -1.4 + Vector3(0, 1.6, 0), w.global_position + Vector3(0, 1.0, 0))
		await shot("watch_far", w.global_position + dir * 13.0 + Vector3(0, 3.0, 0), w.global_position + Vector3(0, 1.2, 0))
		p.global_position = w.global_position + dir * 6.0 + Vector3(0, 0.5, 0)
		WorldTime.set_time(3, 1.05)
		await wait(0.8)
		check(String(load("res://scripts/people/people_hud.gd").last_caption).begins_with("Harrow"), "calls the hour")
		WorldTime.set_time(3, 9.0)
		p.global_position = before
		await wait(3.0)
		check(not is_instance_valid(nw.watch) or nw._seen(nw.watch.global_position), "goes home by day")
	for i in 12:
		await wait(0.5)
		if is_instance_valid(st.body):
			break
	check(not om.asleep(st), "and the stall is open again")
	print("night_town_test: ", "PASS" if _bad == 0 else "FAILED (%d)" % _bad)
	quit(1 if _bad else 0)
