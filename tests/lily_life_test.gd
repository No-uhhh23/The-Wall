extends SceneTree
## Lily at home: the chest keeps things (its own store, saved), the bed passes
## the night, a doze passes the afternoon, and she can walk away afterwards.
##   godot --headless --audio-driver Dummy --path . --script res://tests/lily_life_test.gd [-- --shots=<dir>]
## Writes the save slot: run it with APPDATA / XDG_DATA_HOME pointed at a scratch folder.

var fails := 0
var shots := ""


func ok(cond: bool, what: String) -> void:
	print("ok: " if cond else "FAIL: ", what)
	if not cond:
		fails += 1


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			shots = a.substr(8)
	_run.call_deferred()


func _snap(name: String) -> void:
	if shots == "":
		return
	for i in 3:
		await process_frame
	root.get_texture().get_image().save_jpg("%s/life_%s.jpg" % [shots, name], 0.9)


func _run() -> void:
	await process_frame
	load("res://scripts/ui/game_flow.gd").begin_new_game(self, "apothecary", "female")
	var main: Node = null
	for i in 9000:
		await process_frame
		if current_scene and current_scene.name == "Main" and current_scene.get("is_built"):
			main = current_scene
			break
	ok(main != null, "the town loads")
	var home: Node3D = main.get_node("ApothecaryHome")
	var life: Node = home.get_node_or_null("LilyLife")
	for i in 600:
		await process_frame
		if life and life.player:
			break
	ok(life != null and life.player != null, "her life at home is wired up")
	var SG = load("res://scripts/ui/save_game.gd")
	var WT = load("res://scripts/time/world_time.gd")
	var ST = load("res://scripts/essentials/stash.gd")
	var PD = load("res://scripts/ui/menus/player_data.gd")
	# the chest
	PD.add_item(&"dreamless_sleep", 3)
	var had: int = PD.count_of(&"dreamless_sleep")
	var at := -1
	for i in PD.bag.size():
		if PD.bag[i].id == &"dreamless_sleep":
			at = i
	ok(ST.deposit(at, 2, ST.LILY) == "" and ST.used(ST.LILY) == 1 and PD.count_of(&"dreamless_sleep") == had - 2, "two bottles go into her chest")
	ok(ST.used(ST.STASH) == 0 and SG.extra.has("lily_chest"), "and only there")
	ok(ST.withdraw(0, 1, ST.LILY) == "" and PD.count_of(&"dreamless_sleep") == had - 1, "one comes back out")
	# a doze until evening
	WT.set_time(2, 15.0)
	var nights: int = SG.nights_slept
	var p: CharacterBody3D = main.player
	p.global_position = life.at(life.Plan.BED_SIDE)
	ok(life.bed_prompt() == "Lie down", "by day the bed offers a rest")
	var ctl := p.get_node("PlayerController")
	var bed_at: Vector3 = life.at(life.Plan.BED)
	ctl._yaw = atan2(p.global_position.x - bed_at.x, p.global_position.z - bed_at.z)
	ok(life._bed_at().distance_to(p.global_position) < 1.5, "and only while she looks at it")
	ctl._yaw += PI
	ok(life._bed_at().distance_to(p.global_position) > 100.0, "not with her back to it")
	life.sleep_until(19.0, false)
	await create_timer(4.0).timeout
	ok(life.asleep and p.global_position.distance_to(life.at(life.Plan.BED)) < 0.1, "she is in bed")
	var head: Node3D = p.look.get_slot("head")
	var hips: Node3D = p.look.get_slot("hips")
	ok(absf(head.global_position.y - hips.global_position.y) < 0.35, "lying down (head %.2f, hips %.2f)" % [head.global_position.y, hips.global_position.y])
	ok(((head.global_position - hips.global_position) * Vector3(1, 0, 1)).normalized().dot(home.global_basis * life.Plan.BED_HEAD) > 0.95, "with her head on the pillow")
	await _snap("doze")
	await _awake(life)
	ok(absf(WT.hour() - 19.0) < 0.2 and WT.day() == 2 and SG.nights_slept == nights, "it is evening, %s day %d" % [WT.clock_text(), WT.day()])
	ok(p.global_position.distance_to(life.at(life.Plan.BED_SIDE)) < 0.6 and p.is_physics_processing(), "she is up and can walk")
	# the night
	ok(life.bed_prompt() == "Sleep until morning", "in the evening the bed offers the night")
	WT.set_time(2, 22.0)
	life.sleep_until(7.0, true)
	await create_timer(3.6).timeout
	await _snap("night_0")
	await create_timer(3.0).timeout
	await _snap("night_1")
	await create_timer(2.6).timeout
	await _snap("night_2")
	await _awake(life)
	ok(WT.day() == 3 and absf(WT.hour() - 7.0) < 0.2 and SG.nights_slept == nights + 1, "it is morning, %s day %d, %d night(s) slept" % [WT.clock_text(), WT.day(), SG.nights_slept])
	var gc := root.get_node("GameClock")
	for i in 260:
		await process_frame
	ok(WT.day() == 3 and WT.hour() < 7.6 and gc._sleep_wait < 0.0, "and the clock runs on from there")
	await _snap("up")
	print("RESULT lily_life: %d failed" % fails)
	OS.kill(OS.get_process_id())


func _awake(life: Node) -> void:
	for i in 6000:
		await process_frame
		if not life.asleep:
			return
	ok(false, "she wakes up")
