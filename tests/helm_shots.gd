extends SceneTree
## Every helmet on a head, from ahead, the side, behind and behind-above (the player's own camera):
##   xvfb-run godot --rendering-driver opengl3 --path . --script res://tests/helm_shots.gd -- --out=<dir>
##     [--sex=female|male] [--sets=pilgrim,crowfoot] [--chest=gravewatch] [--hair=3] [--night]
## Without --hair each set gets the next hairstyle in turn.

const Vrm := preload("res://scripts/characters/vrm_body.gd")
const VIEWS := [[PI, 0.02], [PI * 0.5, 0.02], [0.0, 0.02], [0.35, 0.45]]   # [side the camera stands on, how far above]
const W := 260
const H := 300


func _initialize() -> void:
	_go.call_deferred()


func _go() -> void:
	var opt := {"out": "/tmp/helms", "sex": "female", "sets": "", "chest": "", "hair": ""}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		opt[kv[0]] = kv[1] if kv.size() > 1 else "1"
	DirAccess.make_dir_recursive_absolute(opt.out)
	var world := Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	env.environment = ArtStyle.environment("outpost_night" if opt.has("night") else "outpost_day")
	world.add_child(env)
	world.add_child(load("res://art/lighting/sun_rig.tscn").instantiate())
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	ground.add_child(shape)
	world.add_child(ground)
	var sets: Array = Array(str(opt.sets).split(",", false))
	if sets.is_empty():
		sets = ItemCatalog.ARMOR_SETS.map(func(s): return s.id)
	var styles: int = Vrm.HAIR_STYLES[opt.sex].size()
	var bodies := []
	for i in sets.size():
		var a: Adventurer = load("res://scenes/characters/adventurer.tscn").instantiate()
		a.sex = opt.sex
		a.display_name = ""
		a.set_meta("features", {"hair_style": int(opt.hair) if opt.hair != "" else i % styles})
		world.add_child(a)
		a.global_position = Vector3(i * 6.0, 0.05, 0)
		var eq := Equipment.of(a)
		eq.equip(StringName(sets[i] + "_head"))
		eq.equip(StringName((opt.chest if opt.chest != "" else sets[i]) + "_chest"))
		bodies.append(a)
	for i in 90:
		await process_frame
	var per := 8
	for page in ceili(sets.size() / float(per)):
		var n := mini(per, sets.size() - page * per)
		var sheet := Image.create(W * n, H * VIEWS.size(), false, Image.FORMAT_RGB8)
		for k in n:
			var at: Vector3 = bodies[page * per + k].global_position + Vector3(0, 1.5, 0)
			for v in VIEWS.size():
				var sv := SubViewport.new()
				sv.size = Vector2i(W, H)
				sv.world_3d = root.world_3d
				sv.msaa_3d = Viewport.MSAA_4X
				sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
				root.add_child(sv)
				var cam := Camera3D.new()
				cam.fov = 24
				sv.add_child(cam)
				var turn: float = VIEWS[v][0]
				cam.look_at_from_position(at + Vector3(sin(turn), VIEWS[v][1], cos(turn)) * 2.2, at)
				cam.current = true
				for f in 4:
					await process_frame
				await RenderingServer.frame_post_draw
				var im := sv.get_texture().get_image()
				im.convert(Image.FORMAT_RGB8)
				sheet.blit_rect(im, Rect2i(0, 0, W, H), Vector2i(k * W, v * H))
				sv.queue_free()
		sheet.save_jpg("%s/%s_%d.jpg" % [opt.out, opt.sex, page], 0.9)
		print("HELMS %s %d: %s" % [opt.sex, page, ", ".join(sets.slice(page * per, page * per + n))])
	quit()
