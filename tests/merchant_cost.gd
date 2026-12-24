extends SceneTree
## How long the game stands still when a shopkeeper shows up because the player comes
## near (OutpostMerchants). Headless, so building time only. About 2 min.
##   godot --headless --path . --script res://tests/merchant_cost.gd
## With FRAME_LOG=1 a long frame also names its parts.
## Goes to every shop in turn. FAIL: a frame over 60 ms, or a keeper who isn't there
## and dressed within 6 s.

const LIMIT := 60.0
const Pace := preload("res://scripts/ui/loading/load_pace.gd")

var came := []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	OS.low_processor_usage_mode = false
	Engine.max_fps = 0
	await process_frame
	var loading := root.get_node("Loading")
	change_scene_to_file("res://scenes/ui/title_menu.tscn")
	await create_timer(4.0).timeout
	SaveGame.new_game("shadow", "female")
	SaveGame.mark_intro_done()
	PlayerData.ensure_started()
	WorldTime.set_time(2, 11.0)
	load("res://scripts/ui/game_flow.gd").continue_game(self)
	await create_timer(1.0).timeout
	while loading.busy:
		await process_frame
	await create_timer(5.0).timeout
	var m := current_scene.find_children("*", "OutpostMerchants", true, false)[0] as OutpostMerchants
	var me: Node3D = current_scene.get_node("Player")
	me.set_physics_process(false)
	Pace.record = true
	node_added.connect(func(n: Node) -> void: came.append(n.name))
	var bad := 0
	var all := []
	for st: Dictionary in m.stands:
		me.global_position = Vector3(0, 400, 0)      # everybody goes
		await create_timer(1.2).timeout
		me.global_position = st.pos + Vector3(0, 0.2, 2.5)
		var worst := 0.0
		var t0 := Time.get_ticks_msec()
		var there := -1
		while Time.get_ticks_msec() - t0 < 3000 or there < 0 and Time.get_ticks_msec() - t0 < 6000:
			Pace.log.clear()
			came.clear()
			var t := Time.get_ticks_usec()
			await process_frame
			var ms := (Time.get_ticks_usec() - t) / 1000.0
			if ms > LIMIT:
				var named := Pace.log.filter(func(e: Array) -> bool: return e[0] >= t and e[1] != "").map(func(e: Array) -> String: return "%s @%d" % [e[1], (e[0] - t) / 1000])
				var fl := root.find_child("FrameLog", true, false)
				print("   %.0f ms while waiting for %s (there: %s) | builders, scripts, physics, late, rest: %s | %s | came %s" % [ms, st.shop.id, there >= 0, fl.parts if fl else [], named, came])
			worst = maxf(worst, ms)
			if there < 0 and is_instance_valid(st.body) and st.body.visible:
				there = Time.get_ticks_msec() - t0
		var garb: int = st.body.look.get_child_count() if is_instance_valid(st.body) else 0
		if worst > LIMIT or there < 0 or garb < 3:
			bad += 1
		all.append(worst)
		print("%-18s %-14s longest frame %6.1f ms, there after %4d ms, parts %d, at %s" % [st.shop.id, st.shop.keeper, worst, there, garb, st.pos.snappedf(0.1)])
	print("%s: %d shopkeepers, longest frame %.0f ms, %d over the limit or missing" % ["FAIL" if bad else "PASS", all.size(), all.max(), bad])
	OS.kill(OS.get_process_id())
