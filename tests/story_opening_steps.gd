extends Node
## The steps of story_opening_test.gd.

var fails := 0
var opt := {}
var main: Node
var p: Adventurer
var ctl: PlayerController
var hosts: Node
var J: Node


func ok(good: bool, what: String) -> void:
	print(("ok    " if good else "FAIL  ") + what)
	fails += int(not good)


func begin() -> void:
	for a in OS.get_cmdline_user_args():
		opt[a.trim_prefix("--").get_slice("=", 0)] = a.get_slice("=", 1)
	_run()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _key(code: Key) -> void:
	for down in [true, false]:
		var k := InputEventKey.new()
		k.keycode = code
		k.physical_keycode = code
		k.pressed = down
		Input.parse_input_event(k)
		await get_tree().process_frame


func shoot(name: String) -> void:
	if not opt.has("shots") or (opt.has("pick") and not opt.pick in name):
		return
	DirAccess.make_dir_recursive_absolute(opt.shots)
	for i in 3:
		RenderingServer.force_draw(false)
	get_tree().root.get_texture().get_image().save_jpg("%s/%s.jpg" % [opt.shots, name], 0.9)


func _run() -> void:
	OS.low_processor_usage_mode_sleep_usec = 0
	RenderingServer.render_loop_enabled = false
	J = get_tree().root.get_node("Journey")
	SaveGame.slot = 0
	SaveGame.new_game("metal", "male")
	J.reset_for_new_game()
	J.finish_intro()
	J.sleep_night()
	J.notify(&"entered_beyond")
	J.add_loot(&"cinder_ore", 2)
	J.add_loot(&"frostpeak_pelt", 1)
	J.notify(&"returned_home")
	J.sell_all_loot()
	if opt.get("only", "") == "maren":
		J.pay_night()
	if opt.has("ui"):
		EssentialsSettings.set_value("ui_scale", float(opt.ui))
	get_tree().change_scene_to_file("res://scenes/main.tscn")
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 400000:
		await get_tree().process_frame
		if get_tree().current_scene and get_tree().current_scene.has_node("OutpostHosts") and get_tree().root.get_node("Loading")._curtain == null and Time.get_ticks_msec() - t0 > 5000:
			break
	print("town after %.0f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
	main = get_tree().current_scene
	p = main.get_node("Player")
	ctl = p.get_node("PlayerController")
	hosts = main.get_node("OutpostHosts")
	for v in main.find_children("*", "SubViewport", true, false):
		(v as SubViewport).render_target_update_mode = SubViewport.UPDATE_DISABLED
	if opt.has("hour"):
		var clock := get_tree().root.get_node("GameClock")
		clock.skip_hours(fposmod(float(opt.hour) - WorldTime.hour(), 24.0))
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	await _frames(120)
	if opt.get("only", "") == "turn":      # shopkeepers and the stable keeper turn to you and back
		await _turns()
	elif opt.get("only", "title") != "maren":
		await _title()
	else:
		await _frames(900)
	if opt.get("only", "maren") == "maren":
		await _maren()
	print("story opening: %d failure(s)" % fails)
	OS.kill(OS.get_process_id())


func _turns() -> void:
	var m: OutpostMerchants = main.get_node("OutpostMerchants")
	var stable := main.find_children("*", "MountStable", true, false)[0] as MountStable
	p.set_physics_process(false)
	var tried := 0
	for st: Dictionary in m.stands:
		if tried >= 4 or OutpostMerchants.after_hours(st.shop):
			continue
		var at: Vector3 = st.pos
		p.global_position = at + Vector3(sin(float(st.yaw) + 0.6), 0.0, cos(float(st.yaw) + 0.6)) * 1.8      # behind them
		await _frames(90)      # they come when you do
		if not is_instance_valid(st.body):
			continue
		tried += 1
		await _there_and_back(st.shop.keeper, st.body, float(st.yaw), func() -> void: m.open_shop(st.shop, st), m.shop_menu.close)
	ok(tried == 4, "%d shopkeepers tried" % tried)
	p.global_position = stable.keeper_pos + Vector3(sin(stable.keeper_yaw), 0.0, cos(stable.keeper_yaw)) * 1.8
	await _frames(90)
	await _there_and_back("the stable keeper", stable.keeper, stable.keeper_yaw, stable.talk, func() -> void: stable.shop.close())


func _there_and_back(title: String, body: Node3D, home: float, open: Callable, close: Callable) -> void:
	var most := [0.0]
	var last := [body.rotation.y]
	var watch := func() -> void:
		most[0] = maxf(most[0], absf(rad_to_deg(angle_difference(last[0], body.rotation.y))))
		last[0] = body.rotation.y
	open.call()
	for i in 70:
		await get_tree().process_frame
		watch.call()
	var to := p.global_position - body.global_position
	var off := absf(rad_to_deg(angle_difference(body.rotation.y, atan2(-to.x, -to.z))))
	close.call()
	for i in 90:
		await get_tree().process_frame
		watch.call()
	ok(most[0] < 15.0 and off < 3.0 and absf(angle_difference(body.rotation.y, home)) < 0.05 and TurnTo.at(body) == null,
		"%s: at most %.1f degrees a frame, %.1f off you, back in place" % [title, most[0], off])


## What E does (OutpostHosts._unhandled_input).
func _as_pressed(run: Callable) -> void:
	hosts._busy = true
	await run.call()
	hosts._busy = false


func _hud() -> EssentialsHud:
	return get_tree().root.get_node("Essentials").hud


func _title() -> void:
	var inn: Adventurer = hosts.innkeeper
	p.global_position = inn.global_position - inn.global_basis.z * 2.0 + Vector3(0, 0.2, 0)
	await _frames(60)
	var bar := (main.find_children("*", "SkillBar", true, false) + get_tree().root.find_children("*", "SkillBar", true, false))[0] as SkillBar
	var hud := _hud()
	hud.tip("test_tip", "The outpost is safe", "Nobody can hurt you inside the outpost unless you both agree to a duel.", true)
	var card: TitleCard = hosts._card
	print("before: step ", J.current_step(J.QUEST).get("id", "done"), " level ", PlayerData.level)
	_as_pressed(hosts._talk_innkeeper)      # her side quest is asked for first on this spot
	await _frames(2)
	var seen := {"title": -1, "level": -1, "tip": -1}
	var both := 0
	var texts := {}
	var last_press := 0
	for i in 60 * 60:
		await get_tree().process_frame
		if hosts.dialogue.is_open and i - last_press > 40:
			last_press = i
			await _key(KEY_1 if hosts.dialogue._waiting_choice else KEY_E)
		var title := card.visible
		var level := bar.visible and bar._banner.modulate.a > 0.05
		var tip := hud.visible and hud._tip.modulate.a > 0.05
		if title:
			texts[card._title + " / " + card._under] = true
			if seen.title < 0:
				seen.title = i
			if int(card._t * 60.0) == 190:
				await shoot("title_%s" % card._title.to_lower().replace(" ", "_"))
		if level and seen.level < 0:
			seen.level = i
			await _frames(40)
			await shoot("level")
		if tip and seen.title >= 0 and seen.tip < 0:
			seen.tip = i
			await _frames(40)
			await shoot("tip")
		both += int(title and (level or tip or hosts.dialogue.is_open)) + int(level and tip and seen.title >= 0)
		if seen.tip >= 0 and not title:
			break
	print(seen, " ", texts.keys(), " step ", J.current_step(J.QUEST).get("id", "done"), " story ", MainQuest.current().get("key", ""), " open ", hosts.dialogue.is_open, " busy ", hosts._busy, " due ", TitleCard.due, " queue ", main.find_child("StoryOutpost", true, false)._announce_queue, " text ", hosts.dialogue._text.text)
	ok(seen.title >= 0 and texts.size() == 2, "the act and the chapter have their title")
	ok(seen.level > seen.title and seen.tip > seen.level, "title, then level, then tip")
	ok(both == 0, "never two of them at once (%d frames)" % both)
	ok(TitleCard.due == 0, "nothing goes on waiting")


func _maren() -> void:
	var story: Node = main.find_child("StoryOutpost", true, false)
	var maren: Adventurer = story.maren
	p.global_position = maren.global_position - maren.global_basis.z * 2.0 + Vector3(0, 0.2, 0)
	await _frames(90)
	await shoot("maren_before")
	var box: DialogueBox = hosts.dialogue
	var shard := main.find_child("ShrineCrystal", true, false) as Node3D
	var home := ctl.camera.global_transform
	var gem := shard.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var own := gem.get_active_material(0) as ShaderMaterial      # what is really drawn, whichever override wins
	var own_glow := float(own.get_shader_parameter("glow"))
	var least := own_glow
	await _key(KEY_E)
	await _frames(5)
	ok(box.is_open, "Maren talks (%s)" % MainQuest.current().get("key", ""))
	var last := ctl.camera.global_transform
	var fastest := 0.0
	var turn := 0.0
	var looked := 0
	var shots := {}
	for i in 60 * 60:
		await get_tree().process_frame
		var now := ctl.camera.global_transform
		fastest = maxf(fastest, now.origin.distance_to(last.origin) * 60.0)
		turn = maxf(turn, rad_to_deg(now.basis.get_rotation_quaternion().angle_to(last.basis.get_rotation_quaternion())) * 60.0)
		last = now
		if box.shows(shard):
			looked += 1
			least = minf(least, float((gem.get_active_material(0) as ShaderMaterial).get_shader_parameter("glow")))
			if looked == 150:
				_measure(shard)
			if looked in [20, 45, 150, 190, 230, 270]:
				await shoot("shard_%03d" % looked)
		if box.is_open and i % 170 == 169 and not box._waiting_choice:
			if not shots.has(box._text.text) and not box.shows(shard):
				shots[box._text.text] = true
				await shoot("maren_%d" % shots.size())
			await _key(KEY_E)
			await _key(KEY_E)
		if box._waiting_choice:
			break
	ok(looked > 300, "the view is on the crystal while they speak of it (%d frames)" % looked)
	ok(fastest < 14.0 and turn < 260.0, "no jump: %.1f m/s, %.0f degrees/s at most" % [fastest, turn])
	ok(not box.shows(shard), "and back on Maren for the question")
	await _frames(90)
	var lights := shard.find_children("*", "FailingLight", true, false)
	ok(least < own_glow * 0.5, "the crystal's light sinks while they look (%.2f to %.2f)" % [own_glow, least])
	ok(lights.is_empty() and gem.get_active_material(0) == own, "the crystal has its light back")
	box._picked.emit(0)
	for i in 60 * 30:
		await get_tree().process_frame
		if not box.is_open and i > 30:
			break
		if i % 20 == 19:
			await _key(KEY_E)
	await _frames(100)
	ok(not box._view.on and get_tree().root.get_camera_3d() == ctl.camera and not ctl.look_held, "the view is yours again")
	# leaving in the middle of the look
	var t := FailingLight.on(shard, box)
	box.say([["Maren", "one"], ["Maren", "two", shard], ["Maren", "three", shard]])
	await _frames(30)
	await _key(KEY_E)
	await _key(KEY_E)
	await _frames(20)
	ok(box.shows(shard), "looking up again")
	box._close()
	var n := 0
	while ctl.look_held and n < 120:
		await get_tree().process_frame
		n += 1
	ok(n <= 30, "closed on the way: keys and mouse are back after %d frames" % n)
	t.let_go()


func _measure(shard: Node3D) -> void:
	var cam := ctl.camera
	var lo := INF
	var hi := -INF
	var tall := TalkView._height_of(shard) * 0.5
	for y: float in [-tall, tall]:
		var at := cam.unproject_position(shard.global_position + Vector3(0, y, 0)).y
		lo = minf(lo, at)
		hi = maxf(hi, at)
	var high := get_tree().root.get_visible_rect().size.y
	ok((hi - lo) / high > 0.33 and hi < hosts.dialogue.top() and lo > 0.0, "the crystal takes %.0f %% of the picture's height, all of it over the box" % ((hi - lo) / high * 100.0))
