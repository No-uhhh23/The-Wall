extends "res://tests/weapons_shots.gd"
## Someone treading water and swimming, a moment later in every picture: a row
## from the side and a row from ahead. Water is drawn as a clear sheet.
##   xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --fixed-fps 60 --path . \
##     --resolution 400x300 --script res://tests/swim_shots.gd -- <out.jpg> [class] [sex]


func _initialize() -> void:
	await process_frame
	_setup_world()
	var args := OS.get_cmdline_user_args()
	var level := 3.0
	var sheet := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(60, 60)
	sheet.mesh = plane
	var clear := StandardMaterial3D.new()
	clear.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	clear.albedo_color = Color(0.2, 0.55, 0.7, 0.35)
	clear.cull_mode = BaseMaterial3D.CULL_DISABLED
	sheet.material_override = clear
	sheet.position.y = level
	world.add_child(sheet)
	var a: Adventurer = load(ADV).instantiate()
	a.class_id = args[1] if args.size() > 1 else "metal"
	a.sex = args[2] if args.size() > 2 else "male"
	world.add_child(a)
	a.global_position = Vector3(0, level - 1.35, 0)
	a.water_level = level
	var brain := a.get_node_or_null("NpcCombatBrain")
	if brain:
		brain.set_physics_process(false)
		brain.set_process(false)
	var tiles: Array[Image] = []
	for row in [[Vector3.ZERO, Vector3(-2.9, 0.1, 0)], [Vector3.FORWARD, Vector3(-2.9, 0.1, 0)], [Vector3.FORWARD, Vector3(-1.2, 1.1, -2.6)]]:
		for f in 100:
			a.move_intent = row[0]
			await physics_frame
		for shot in 6:
			for f in 13:
				a.move_intent = row[0]
				await physics_frame
			var mid := a.global_position + Vector3(0, 1.0, 0)
			cam.look_at_from_position(mid + row[1], mid, Vector3.UP)
			await process_frame
			await RenderingServer.frame_post_draw
			var im := root.get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			tiles.append(im)
	var w := tiles[0].get_width()
	var h := tiles[0].get_height()
	var s := Image.create(w * 6, h * 3, false, Image.FORMAT_RGB8)
	for i in tiles.size():
		s.blit_rect(tiles[i], Rect2i(0, 0, w, h), Vector2i(i % 6 * w, i / 6 * h))
	s.save_jpg(args[0] if args.size() > 0 else "user://swim.jpg", 0.9)
	quit()
