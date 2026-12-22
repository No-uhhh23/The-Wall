extends SceneTree
## Townspeople as they look from 3 to 50 m on a 1080p screen, cropped and blown up:
##   xvfb-run godot --rendering-driver opengl3 --path . --script res://tests/people_far_shots.gd -- --out=<file.png> [--who=key,key]

const FAR := [3.0, 13.0, 28.0, 34.0, 64.0, 100.0]
const CELL := Vector2i(260, 400)


func _initialize() -> void:
	_go.call_deferred()


func _go() -> void:
	var out := "/tmp/people_far.png"
	var who := PackedStringArray()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		if a.begins_with("--who="):
			who = a.substr(6).split(",")
	var keys: Array = PeopleRoster.REGULARS.keys() if who.is_empty() else Array(who)
	keys = keys.slice(0, 5)
	var sv := SubViewport.new()
	sv.size = Vector2i(1920, 1080)
	sv.msaa_3d = Viewport.MSAA_4X
	sv.own_world_3d = true
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(sv)
	var env := WorldEnvironment.new()
	env.environment = ArtStyle.environment("outpost_day")
	sv.add_child(env)
	sv.add_child(load("res://art/lighting/sun_rig.tscn").instantiate())
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(shape)
	sv.add_child(floor_body)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(300, 300)
	ground.mesh = plane
	ground.material_override = load("res://art/materials/ground_grass.tres")
	sv.add_child(ground)
	var cam := Camera3D.new()
	cam.fov = 60
	sv.add_child(cam)
	cam.current = true
	var sheet := Image.create(CELL.x * FAR.size(), CELL.y * keys.size(), false, Image.FORMAT_RGB8)
	for row in keys.size():
		var info: Dictionary = PeopleRoster.REGULARS[keys[row]]
		var a: Adventurer = load("res://scenes/characters/adventurer.tscn").instantiate()
		a.display_name = info.name
		a.class_id = info.cls
		a.sex = info.sex
		a.set_meta("people_key", keys[row])
		sv.add_child(a)
		load("res://scripts/characters/wardrobe.gd").regular(a, keys[row])
		for f in 20:
			await process_frame
		for col in FAR.size():
			var dir := (-a.global_basis.z).rotated(Vector3.UP, 0.5)
			cam.look_at_from_position(a.global_position + dir * FAR[col] + Vector3(0, 1.3, 0), a.global_position + Vector3(0, 0.95, 0))
			sv.render_target_update_mode = SubViewport.UPDATE_DISABLED
			for f in 26:   # the bodies look at their distance every 20 frames
				await process_frame
			sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
			for f in 2:
				await process_frame
			await RenderingServer.frame_post_draw
			var sum := [0, 0]
			for t in [RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW]:
				sum[0] += sv.get_render_info(t, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
				sum[1] += sv.get_render_info(t, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
			print("COST %-12s %4.0f m  draws %4d  triangles %7d" % [keys[row], FAR[col], sum[0], sum[1]])
			var im := sv.get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			var h := mini(int(1080.0 * 2.1 / (2.0 * FAR[col] * tan(deg_to_rad(30.0)))), 1080)
			var w := h * CELL.x / CELL.y
			var bit := im.get_region(Rect2i(960 - w / 2, 540 - h / 2, w, h))
			bit.resize(CELL.x, CELL.y, Image.INTERPOLATE_NEAREST if h < CELL.y else Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(bit, Rect2i(Vector2i.ZERO, CELL), Vector2i(col * CELL.x, row * CELL.y))
		a.free()
	sheet.save_png(out)
	print("PEOPLE FAR saved")
	quit()
