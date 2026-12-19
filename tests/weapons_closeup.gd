extends SceneTree
## Large side-on renders of weapons, one per row, for judging weapon art.
## Needs a renderer (not --headless):
##   godot --audio-driver Dummy --path . --script res://tests/weapons_closeup.gd -- only=arming_sword,anvilfall [out=name] [w=1100] [h=230]
## Saves user://shots/<out>.png (default weapons_closeup.png).

func _initialize() -> void:
	var only := PackedStringArray()
	var out := "weapons_closeup"
	var w := 1100
	var h := 230
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			only = a.substr(5).split(",")
		elif a.begins_with("out="):
			out = a.substr(4)
		elif a.begins_with("w="):
			w = int(a.substr(2))
		elif a.begins_with("h="):
			h = int(a.substr(2))
	if only.is_empty():
		only = ItemCatalog.ids_by_kind("weapon")

	var vp := SubViewport.new()
	vp.size = Vector2i(w, h)
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var world := Node3D.new()
	vp.add_child(world)
	var env := WorldEnvironment.new()
	var e := (ArtStyle.environment("outpost_day").duplicate() as Environment)
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.13, 0.13, 0.17)
	e.fog_enabled = false
	e.volumetric_fog_enabled = false
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.62, 0.66, 0.8)
	e.ambient_light_energy = 0.8
	e.glow_enabled = true
	e.glow_intensity = 0.6
	e.glow_bloom = 0.05
	env.environment = e
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.93, 0.8)
	sun.light_energy = 1.25
	sun.rotation = Vector3(-0.75, 0.6, 0.0)
	world.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.light_color = Color(0.55, 0.65, 1.0)
	fill.light_energy = 0.35
	fill.rotation = Vector3(-0.2, PI + 0.8, 0.0)
	world.add_child(fill)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	world.add_child(cam)
	cam.current = true

	var sheet := Image.create(w, h * only.size(), false, Image.FORMAT_RGBA8)
	var row := 0
	for id in only:
		var it := ItemCatalog.get_item(id)
		if it.is_empty():
			continue
		var holder := Node3D.new()
		world.add_child(holder)
		var model := ItemVisuals.build(id)
		holder.add_child(model)
		match str(it.weapon_type):
			"shield":
				model.rotation = Vector3(0, PI + 0.5, 0)
			"bow":
				model.basis = Basis(Vector3.BACK, -PI * 0.5) * Basis(Vector3.UP, PI * 0.5)
			"crossbow":
				model.rotation = Vector3(0.0, PI * 0.5 + 0.35, 0.0)
			_:
				# Lying along +X (tip to the right), flat toward the camera, slightly turned.
				model.rotation = Vector3(0.25, 0, -PI * 0.5)
		var box := ItemVisuals.bounds(holder)
		var c := box.get_center()
		cam.size = maxf(box.size.y * 1.15, box.size.x * 1.08 * h / float(w)) + 0.02
		cam.look_at_from_position(c + Vector3(0.0, 0.1, 1.0).normalized() * 6.0, c)
		for k in 6:
			await process_frame
		await RenderingServer.frame_post_draw
		var img := vp.get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		sheet.blit_rect(img, Rect2i(0, 0, w, h), Vector2i(0, row * h))
		holder.queue_free()
		row += 1
	DirAccess.make_dir_recursive_absolute("user://shots")
	sheet.save_png("user://shots/%s.png" % out)
	print("weapons_closeup: %d -> %s" % [row, ProjectSettings.globalize_path("user://shots/%s.png" % out)])
	quit()
