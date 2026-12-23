extends SceneTree
## Quests can be put away with one key: checks, and pictures if OUTDIR is given.
## Needs a window (xvfb is fine): headless has no captured mouse, so no compass and no keys.
##   xvfb-run -s "-screen 0 1920x1080x24" godot --audio-driver Dummy --rendering-driver opengl3 \
##     --path . --resolution 1920x1080 --script res://tests/quest_corner_test.gd -- town|beyond OUTDIR
## Uses (and erases) the save slot; puts the setting back to shown.

var out := ""
var fails := 0
var beyond := false


func _init() -> void:
	_run.call_deferred()


func ok(cond: bool, what: String) -> void:
	print("ok: " if cond else "FAIL: ", what)
	fails += int(not cond)


func _shot(name: String) -> void:
	if out == "":
		return
	root.disable_3d = false
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/" + name + ".png")
	root.disable_3d = true


func _wait(s: float) -> void:
	var t0 := Time.get_ticks_msec()
	var frames := 0          # seconds alone can be one single slow frame here
	while Time.get_ticks_msec() - t0 < s * 1000.0 or frames < 25:
		await process_frame
		frames += 1


func _press(ev: InputEvent) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	ev.set("pressed", true)
	root.push_input(ev)
	var up := ev.duplicate()
	up.set("pressed", false)
	root.push_input(up)
	await _wait(0.7)


func _key() -> void:
	var k := InputEventKey.new()
	k.physical_keycode = KEY_Z
	k.keycode = KEY_Z
	await _press(k)


## Everything quests are showing right now, by name.
func _seen(hud: EssentialsHud) -> Array:
	var got := []
	var corner: CanvasLayer = current_scene.get_meta("quest_corner")
	if corner._parts.is_visible_in_tree():
		got.append("text")
	for path in ["OutpostHosts", "StoryBeyond"]:
		var n := current_scene.get_node_or_null(path)
		if n and n._waypoint.visible:
			got.append("story arrow")
	for l: Label3D in current_scene.find_children("*", "Label3D", true, false):
		if l.visible and l.text == "◇":
			got.append("side arrow")
		elif l.visible and l.text in ["!", "?"]:
			got.append("sign")
	for m in hud._markers:
		if m.kind in ["quest", "beacon"]:
			got.append("compass " + m.kind)
	return got


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	beyond = args[0] == "beyond"
	if args.size() > 1:
		out = args[1]
		DirAccess.make_dir_recursive_absolute(out)
	EssentialsSettings.set_value("quests_hidden", false)
	SaveGame.new_game("metal", "male")
	SaveGame.intro_done = true
	PlayerData.started = false
	PlayerData.ensure_started()
	var journey := root.get_node("Journey")
	journey.set("intro_pending", false)
	root.disable_3d = true
	change_scene_to_file("res://scenes/beyond/beyond.tscn" if beyond else "res://scenes/main.tscn")
	var t0 := Time.get_ticks_msec()
	var hud: EssentialsHud
	while Time.get_ticks_msec() - t0 < 240000:
		await process_frame
		hud = current_scene.get_node_or_null("EssentialsHud") if current_scene else null
		if hud and hud.is_node_ready():
			break
	ok(hud != null, "in the %s after %d ms" % [args[0], Time.get_ticks_msec() - t0])
	hud.player.process_mode = Node.PROCESS_MODE_DISABLED
	Combat.health_of(hud.player).invulnerable = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var side := root.get_node("SideQuests")
	if side.active().is_empty():
		side.accept(side.Data.QUESTS.keys()[0])
	if journey.active_quest_id() == &"":
		var mq: GDScript = load("res://scripts/story/main_quest.gd")
		journey.start_quest(mq.ORDER[0])
	await _wait(5.0)
	var loading := root.get_node("Loading")      # "press any key" would eat the first one
	for i in 60:
		if loading._curtain == null:
			break
		var any := InputEventKey.new()
		any.physical_keycode = KEY_ENTER
		await _press(any)
	ok(loading._curtain == null, "the loading screen has gone")
	var corner: CanvasLayer = current_scene.get_meta("quest_corner")
	var before := _seen(hud)
	print("shown: ", before)
	ok(before.has("text") and before.has("story arrow") and before.has("compass quest"), "quests show to begin with")
	ok(corner._what.is_visible_in_tree() and corner._key.text.begins_with("Z"), "the key is on the panel: %s %s" % [corner._key.text, corner._what.text])
	await _shot(args[0] + "_shown")
	var gone: String = str(journey.quests)
	await _key()
	var after := _seen(hud)
	ok(QuestCorner.hidden() and after.is_empty(), "one key puts all of it away: %s" % [after])
	ok(corner._what.is_visible_in_tree() and corner._what.text == "Quests", "a small hint stays")
	ok(str(journey.quests) == gone, "the quests themselves are untouched")
	await _shot(args[0] + "_away")
	EssentialsSettings._loaded = false
	ok(QuestCorner.hidden(), "remembered on disk")
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_DPAD_LEFT
	await _press(pad)
	ok(_seen(hud).size() == before.size(), "left on the D-pad brings it back: %s" % [_seen(hud)])
	var menu := current_scene.find_child("GameMenu", true, false)
	menu.open("quests")
	await _wait(0.5)
	ok(menu.is_open, "journal open")
	await _shot(args[0] + "_journal")
	var k := InputEventKey.new()
	k.physical_keycode = KEY_Z
	k.pressed = true
	root.push_input(k)
	await _wait(0.2)
	ok(QuestCorner.hidden(), "the key works in the journal too")
	QuestCorner.put_away(false)
	SaveGame.erase()
	print("done, %d failed" % fails)
	OS.kill(OS.get_process_id())
