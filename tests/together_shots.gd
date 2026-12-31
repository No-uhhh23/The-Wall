extends SceneTree
## Pictures for playing together: the title screen's page (default), or the other player's body in the outpost
## (`-- --town`), fed by hand, so one copy is enough. Into OUT (default /tmp/together).
##   LOAD_PACE=0 xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --path . --script res://tests/together_shots.gd

const Traveller := preload("res://scripts/net/traveller.gd")
var out := OS.get_environment("OUT") if OS.has_environment("OUT") else "/tmp/together"


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(1280, 720)
	if "--town" in OS.get_cmdline_user_args():
		_town.call_deferred()
	else:
		_title.call_deferred()


func _shot(n: String) -> void:
	RenderingServer.force_draw(false)
	RenderingServer.force_draw(false)
	root.get_texture().get_image().save_png(out.path_join(n + ".png"))


func _title() -> void:
	SaveGame.new_game("shadow", "male", "Kael")
	change_scene_to_file("res://scenes/ui/title_menu.tscn")
	await create_timer(3.5).timeout
	_shot("title")
	current_scene._on_together()
	await create_timer(0.6).timeout
	var net := root.get_node("Together")
	net.found = {"192.168.1.20": {"name": "Kael", "computer": "NOAHSPC", "busy": false, "at": Time.get_ticks_msec() + 99999}}
	net.changed.emit()
	await create_timer(0.3).timeout
	_shot("panel")
	net._address = "192.168.1.20"
	net._looking = false
	net._no_answer()
	await create_timer(0.3).timeout
	_shot("panel_no_answer")
	net.host_name = "Kael"
	current_scene._pick_for("Who goes to Kael's world? Everything they find and carry stays theirs.")
	await create_timer(0.6).timeout
	_shot("pick")
	OS.kill(OS.get_process_id())


func _town() -> void:
	RenderingServer.render_loop_enabled = false
	SaveGame.new_game("shadow", "male", "Kael")
	root.get_node("Journey").reset_for_new_game()
	root.get_node("Journey").finish_intro()
	WorldTime.set_time(2, 11.0)
	root.get_node("GameClock").store()
	change_scene_to_file(GameFlow.GAME)
	while current_scene == null or current_scene.get("is_built") != true:
		await process_frame
	for i in 30:
		await process_frame
	var p: Adventurer = current_scene.player
	var ctl := p.get_node("PlayerController")
	var fwd := Vector3(-sin(ctl._yaw), 0, -cos(ctl._yaw))
	var side := fwd.cross(Vector3.UP)
	var kit := {"items": {"main_hand": "arming_sword"}, "ready": [], "walk": 5.0, "run": 9.0}
	var b := Traveller.make(current_scene, {"name": "Lily", "class_id": "apothecary", "sex": "female", "features": {}}, kit)
	var t := 0
	for k in 5:
		var at := p.global_position + fwd * (3.4 if k < 3 else 5.5) + side * 1.0
		var yaw := atan2(fwd.x, fwd.z)
		var v := Vector3.ZERO
		var flags := Traveller.FLOOR
		var mount := ""
		if k == 1:      # walking across
			v = -side * 5.0
			yaw = atan2(-v.x, -v.z)
		elif k == 2:
			flags |= Traveller.ARMED | Traveller.GUARD
		elif k == 4:      # far off, as the compass has them
			at += fwd * 14.0 + Vector3.UP * 1.0
		elif k == 3:
			mount = "pony"
			yaw = atan2(-side.x, -side.z) + PI
			flags |= Traveller.RIDES
		for i in 150:
			await physics_frame
			t = Time.get_ticks_msec()
			b.moved([t, 1, at, yaw, v, flags, mount, at + side * (0.0 if k == 3 else 2.0), yaw, null, ""])
		_shot("town_%d" % k)
		print("shot ", k, " visible ", b.visible, " at ", b.global_position)
	var menu: GameMenu = current_scene.find_children("*", "GameMenu", true, false)[0]
	menu.open("friends")
	await create_timer(1.0, true).timeout
	_shot("friends")
	OS.kill(OS.get_process_id())
