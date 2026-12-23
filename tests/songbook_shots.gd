extends SceneTree
## Renders the Players' Stand, the "now playing" plate and the songbook, and
## checks that sound really comes out of the Music bus when a song is picked.
##   godot --audio-driver Dummy --path . --script res://tests/songbook_shots.gd
## Add  -- --list-only  to skip the town (seconds instead of minutes).
## Add  -- --wild  for the book of songs from beyond the Wall, on its own.
## Saves user://shots/songbook_*.png

func _init() -> void:
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(name: String) -> void:
	await _frames(2)
	DirAccess.make_dir_recursive_absolute("user://shots")
	root.get_texture().get_image().save_png("user://shots/songbook_%s.png" % name)
	print("saved songbook_", name)


func _run() -> void:
	root.size = Vector2i(1600, 900)
	SaveGame.new_game("metal", "male")
	SaveGame.intro_done = true
	PlayerData.ensure_started()
	root.get_node("Journey").set("intro_pending", false)
	EssentialsSettings.set_value("tips", false)
	if "--wild" in OS.get_cmdline_user_args():
		await _wild()
		_done()
		return
	Songbook.play("lantern_way")
	await _list()
	if "--list-only" in OS.get_cmdline_user_args():
		_done()
		return
	WorldTime.set_time(1, 10.0)
	change_scene_to_file("res://scenes/main.tscn")
	for i in 3000:
		await process_frame
		if current_scene and current_scene.get_node_or_null("PlayersStand"):
			break
	await _frames(12)
	var m: MusicDirector = root.get_node("Essentials").music
	var stand: Node3D = current_scene.get_node("PlayersStand")
	var player := m._local_player()
	var ctl := player.get_node("PlayerController")
	player.global_position = stand.to_global(Vector3(-0.6, 0.4, 4.6))
	ctl._yaw = stand.global_rotation.y + 0.1
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	await create_timer(3.0).timeout
	await _shot("stand")
	_done()


## The list on its own, over an empty scene: quick, and enough to hear a switch.
func _list() -> void:
	var m: MusicDirector = root.get_node("Essentials").music
	var here := Node3D.new()
	here.scene_file_path = MusicDirector.OUTPOST_SCENE
	root.add_child(here)
	current_scene = here
	var menu := SongbookMenu.new()
	menu.music = m
	here.add_child(menu)
	await create_timer(1.5).timeout
	Songbook.play("lantern_way")
	menu.open()
	for id in ["ledge_jig", "moonwell"]:
		(menu._rows[id].play as Button).pressed.emit()
		var t0 := Time.get_ticks_usec()
		m._process(0.1)
		var ms := (Time.get_ticks_usec() - t0) / 1000.0
		await create_timer(4.0).timeout
		var pk := AudioServer.get_bus_peak_volume_left_db(AudioServer.get_bus_index(&"Music"), 0)
		print("%s: playing '%s', switch took %.1f ms, music bus peak %.1f dB" % [id, m.track, ms, pk])
	for id in ["ledge_jig", "last_light"]:
		(menu._rows[id].heart as Button).pressed.emit()
	(menu._rows["old_stone"].switch as Button).pressed.emit()
	await _shot("list")
	menu.close()
	Songbook.play("lantern_way")


func _wild() -> void:
	var here := Node3D.new()
	here.scene_file_path = "res://scenes/beyond/nowhere.tscn"
	root.add_child(here)
	current_scene = here
	var menu := SongbookMenu.new()
	menu.music = root.get_node("Essentials").music
	menu.wild = true
	here.add_child(menu)
	menu.music.mood = "wild"       # what it would be out there; this scene has no land
	menu.music.set_process(false)
	await create_timer(1.0).timeout
	menu.open()
	(menu._rows["here_be_teeth"].heart as Button).pressed.emit()
	(menu._rows["blood_on_the_map"].switch as Button).pressed.emit()
	await create_timer(0.6).timeout
	await _shot("wild")


func _done() -> void:
	SaveGame.erase()
	for k in ["songs_favorite", "songs_off"]:
		EssentialsSettings.set_value(k, [])
	EssentialsSettings.save()
	OS.kill(OS.get_process_id())
