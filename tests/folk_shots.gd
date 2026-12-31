extends SceneTree
## Every named person as the game dresses them, front, back and face, on one sheet per group:
##   xvfb-run godot --rendering-driver opengl3 --path . --script res://tests/folk_shots.gd -- --out=<dir> [--group=regulars|story|suitors|customers|keepers] [--night]

const Wardrobe := preload("res://scripts/characters/wardrobe.gd")
const Suitors := preload("res://scripts/romance/suitors.gd")
const VIEWS := [[PI * 0.86, 0.95, 2.1], [0.2, 0.95, 2.1], [PI * 0.88, 1.58, 0.62]]
const THROAT := [[PI * 0.95, 1.44, 0.22], [PI * 0.7, 1.44, 0.22], [PI * 1.2, 1.44, 0.22]]
const W := 300
const H := 420


func _initialize() -> void:
	_go.call_deferred()


func _go() -> void:
	var opt := {"out": "/tmp/folk", "group": "regulars"}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		opt[kv[0]] = kv[1] if kv.size() > 1 else "1"
	DirAccess.make_dir_recursive_absolute(opt.out)
	var world := Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	env.environment = ArtStyle.environment("outpost_day")
	world.add_child(env)
	world.add_child(load("res://art/lighting/sun_rig.tscn").instantiate())
	var body := StaticBody3D.new()
	body.add_child(CollisionShape3D.new())
	(body.get_child(0) as CollisionShape3D).shape = WorldBoundaryShape3D.new()
	world.add_child(body)
	var ground := MeshInstance3D.new()
	ground.mesh = PlaneMesh.new()
	(ground.mesh as PlaneMesh).size = Vector2(600, 60)
	ground.material_override = load("res://art/materials/ground_grass.tres")
	world.add_child(ground)
	var who := _people(opt.group)
	var bodies := []
	for i in who.size():
		var w: Dictionary = who[i]
		var a: Adventurer = w.get("made") if w.has("made") else load("res://scenes/characters/adventurer.tscn").instantiate()
		if not w.has("made"):
			a.display_name = w.name
			a.class_id = w.cls
			a.sex = w.sex
			if w.has("key"):
				a.set_meta("people_key", w.key)
			if w.has("age"):
				a.set_meta("age", float(w.age))
			if w.has("features"):
				a.set_meta("features", w.features)
		world.add_child(a)
		a.global_position = Vector3(i * 12.0, 0.1, 0)
		(w.dress as Callable).call(a)
		bodies.append(a)
	for i in 90:
		await process_frame
	var per := 6
	var views: Array = THROAT if opt.has("throat") else VIEWS
	for page in ceili(who.size() / float(per)):
		var n := mini(per, who.size() - page * per)
		var sheet := Image.create(W * per, H * views.size(), false, Image.FORMAT_RGB8)
		for k in n:
			var i := page * per + k
			for v in views.size():
				var sv := SubViewport.new()
				sv.size = Vector2i(W, H)
				sv.world_3d = root.world_3d
				sv.msaa_3d = Viewport.MSAA_4X
				sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
				root.add_child(sv)
				var cam := Camera3D.new()
				cam.fov = 24
				sv.add_child(cam)
				var w: Array = views[v]
				var at: Vector3 = bodies[i].global_position + Vector3(0, w[1], 0)
				var dist := float(w[2]) * 0.5 / tan(deg_to_rad(12.0))
				var turn: float = w[0] + bodies[i].rotation.y
				cam.look_at_from_position(at + Vector3(sin(turn) * dist, 0.1 * w[2], cos(turn) * dist), at)
				cam.current = true
				for f in 5:
					await process_frame
				await RenderingServer.frame_post_draw
				var im := sv.get_texture().get_image()
				im.convert(Image.FORMAT_RGB8)
				sheet.blit_rect(im, Rect2i(0, 0, W, H), Vector2i(k * W, v * H))
				sv.queue_free()
		sheet.save_jpg("%s/%s_%d.jpg" % [opt.out, opt.group, page], 0.88)
		print("FOLK %s %d: %s" % [opt.group, page, ", ".join(who.slice(page * per, page * per + n).map(func(w): return w.name))])
	quit()


func _people(group: String) -> Array:
	var out := []
	match group:
		"regulars", "story":
			var from: Dictionary = PeopleRoster.REGULARS if group == "regulars" else PeopleRoster.STORY
			for key: String in from:
				var i: Dictionary = from[key]
				out.append({"name": i.name, "cls": i.cls, "sex": i.sex, "key": key,
					"dress": func(a): Wardrobe.regular(a, key)})
		"suitors":
			for key: String in Suitors.KEYS:
				out.append({"name": key, "made": Suitors.body(key), "dress": func(a): Suitors.dress(a, key)})
		"customers":
			for w: Dictionary in load("res://scripts/alchemy/explorers.gd").PEOPLE:
				var p := {"name": w.name, "cls": w.cls, "sex": w.sex, "age": w.get("age", 0),
					"dress": func(a): Wardrobe.regular(a, w.name, String(w.get("wear", ""))) if not w.has("garb") else Wardrobe.plain(a, RandomNumberGenerator.new(), w.garb[0], w.garb[1])}
				if w.has("features"):
					p.features = w.features
				out.append(p)
		"keepers":
			for s: Dictionary in ShopCatalog.everybody():
				var classes: Array = load("res://scripts/ui/menus/outpost_merchants.gd").CLASSES
				var p := {"name": s.keeper, "sex": ShopCatalog.keeper_sex(s.keeper),
					"cls": s.get("class", classes[absi(String(s.id).hash()) % classes.size()]),
					"dress": func(a): (Wardrobe.dress(a, s.wear) if s.has("wear") else Wardrobe.keeper(a, String(s.id)))}
				if s.has("features"):
					p.features = s.features
				out.append(p)
	return out
