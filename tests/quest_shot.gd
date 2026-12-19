extends SceneTree
## Pictures of the notice board, its posters and the props. Opens a window.
## OUT=<folder> godot --audio-driver Dummy --path . --resolution 1600x900 --script res://tests/quest_shot.gd

func _initialize() -> void:
	_run.call_deferred()


func _wait(n: int) -> void:
	for i in n:
		await process_frame


func _snap(nm: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [OS.get_environment("OUT"), nm], 0.88)


func _run() -> void:
	await process_frame
	var SQ: Node = root.get_node("SideQuests")
	SaveGame.intro_done = true
	PlayerData.ensure_started()
	PlayerData.level = 4
	WorldTime.set_time(2, 11.0)
	SQ.accept(&"bq_sable")
	SQ.settle_rogue("sable", "caught")
	SQ.complete_step(&"bq_sable")
	SQ.accept(&"bq_cask")
	SQ.settle_rogue("cask", "caught")
	SQ.complete_step(&"bq_cask")
	SQ.accept(&"sq_fiddle")
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _wait(240)
	var s: Node = main.get_node("SideQuestScene")
	var p: Node3D = main.get_node("Player")
	p.global_position = s._beside(-1.0, 7.5) + Vector3(0, 0.2, 0)
	p.rotation.y = s.board_yaw
	await _wait(150)
	await _snap("board_far")
	s._read_board()
	await _wait(120)
	await _snap("board")
	for v in s.board.find_children("*", "SubViewport", true, false):
		var im: Image = v.get_texture().get_image()
		print("VP ", v.size, " used ", im.get_used_rect(), " kids ", v.get_children(), " cam ", v.get_camera_3d(), " ", v.get_camera_3d().global_transform if v.get_camera_3d() else "")
		for a in v.get_children():
			if a is CharacterBody3D:
				print("  who ", a.global_position, a.visible, " meshes ", a.find_children("*", "MeshInstance3D", true, false).size(), a.get_children())
	s.board.close()
	var P: Script = load("res://scripts/quests/quest_props.gd")
	var kinds := ["fiddle", "cairn", "flower", "mushroom", "badge", "crown", "parcel", "crate", "paper", "frog", "lamp", "camp", "stone"]
	var at: Vector3 = s._beside(2.0, 9.0)
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.position = at + Vector3(0, 2.0, 5.0)
	for i in kinds.size():
		var n: Node3D = P.make(kinds[i], i + 3)
		main.add_child(n)
		n.global_position = at + Vector3(-4.6 + (i if i < 10 else (i - 10) * 4) * 1.0, 0, 0.0 if i < 10 else -3.5)
	cam.look_at(at + Vector3(0, 0.5, 0))
	cam.make_current()
	s.hud.visible = false
	await _wait(90)
	cam.make_current()
	await _snap("props")
	quit()
