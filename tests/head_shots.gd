extends SceneTree
## Heads close up, from ahead and half from the side, one column each:
##   xvfb-run godot --rendering-driver opengl3 --fixed-fps 60 --path . --script res://tests/head_shots.gd -- --out=<file.jpg>
##     [--sex=male] [--sets=outrider,wyrmscale]   armour heads, on --hair=<n> or each hairstyle in turn
##     without --sets: every hairstyle, bareheaded  [--age=70]
## Drawing is off while the people settle: it needs --fixed-fps, as waits are counted in frames.

const Vrm := preload("res://scripts/characters/vrm_body.gd")
const VIEWS := [PI, PI * 0.74, PI * 0.5, 0.35]
const W := 230
const H := 270


func _initialize() -> void:
	_go.call_deferred()


func _go() -> void:
	RenderingServer.render_loop_enabled = false
	var opt := {"out": "/tmp/heads.jpg", "sex": "male", "sets": "", "hair": "", "age": "0"}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		opt[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var world := Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	env.environment = ArtStyle.environment("outpost_day")
	world.add_child(env)
	world.add_child(load("res://art/lighting/sun_rig.tscn").instantiate())
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	ground.add_child(shape)
	world.add_child(ground)
	var sets: Array = Array(str(opt.sets).split(",", false))
	if opt.sets == "all":
		sets = ItemCatalog.ARMOR_SETS.map(func(s): return s.id)
	var styles: int = Vrm.HAIR_STYLES[opt.sex].size()
	var n: int = sets.size() if sets else styles
	var bodies := []
	for i in n:
		var a: Adventurer = load("res://scenes/characters/adventurer.tscn").instantiate()
		a.sex = opt.sex
		a.display_name = ""
		if float(opt.age) > 0.0:
			a.set_meta("age", float(opt.age))
		a.set_meta("features", {"hair_style": int(opt.hair) if opt.hair != "" else i % styles, "beard": 0, "hair_color": Color(0.45, 0.26, 0.14), "skin": 1})
		world.add_child(a)
		a.global_position = Vector3(i * 6.0, 0.05, 0)
		if sets:
			Equipment.of(a).equip(StringName(sets[i] + "_head"))
			Equipment.of(a).equip(StringName(sets[i] + "_chest"))
		bodies.append(a)
	for i in 70:
		await process_frame
	RenderingServer.render_loop_enabled = true
	var sv := SubViewport.new()
	sv.size = Vector2i(W, H)
	sv.world_3d = root.world_3d
	sv.msaa_3d = Viewport.MSAA_4X
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(sv)
	root.disable_3d = true
	root.size = Vector2i(64, 64)
	var cam := Camera3D.new()
	cam.fov = 14
	sv.add_child(cam)
	cam.current = true
	var sheet := Image.create(W * n, H * VIEWS.size(), false, Image.FORMAT_RGB8)
	for k in n:
		var vrm: Node3D = bodies[k].find_children("VrmBody", "", true, false)[0]
		var sk: Skeleton3D = vrm.skel
		var head := sk.global_transform * sk.get_bone_global_pose(vrm._head_i)
		var at: Vector3 = head.origin + Vector3(0, vrm.head_box.get_center().y * 1.1 + 0.01, 0)
		var ahead: Vector3 = head.basis.z.normalized()      # they look about: go by the head, not the body
		for v in VIEWS.size():
			var dir := ahead.rotated(Vector3.UP, VIEWS[v] + PI)
			dir.y = 0.45 if v == 3 else 0.05
			cam.look_at_from_position(at + dir.normalized() * 1.75, at)
			for f in 3:
				await process_frame
			await RenderingServer.frame_post_draw
			var im := sv.get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(im, Rect2i(0, 0, W, H), Vector2i(k * W, v * H))
	for page in ceili(n / 8.0):      # eight heads to a picture
		var cut := sheet.get_region(Rect2i(page * 8 * W, 0, mini(8, n - page * 8) * W, sheet.get_height()))
		cut.save_jpg(str(opt.out).replace(".jpg", "_%d.jpg" % page), 0.9)
	print("HEADS ", opt.sex, " ", sets if sets else Vrm.HAIR_NAMES[opt.sex])
	OS.kill(OS.get_process_id())
