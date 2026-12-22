extends SceneTree
## Pictures of bodies, starter clothes and armour sets, off screen and muted:
##   OUT=<dir> bash tests/people_shots.sh name[:class:sex[:weapon[:hair]]] ... [--views=front,three,side,back,face,bust] [--run]
## name is an armour set, "garb" (the class's own clothes), "bare" or lily:apothecary:female.
## All names stand in one row per picture; --run poses them mid-stride.

const VIEWS := {"front": [PI, 0.95, 2.05], "three": [PI * 0.82, 0.95, 2.05], "side": [PI * 0.5, 0.95, 2.05], "back": [0.15, 0.95, 2.05],
	"front_bust": [PI, 1.42, 0.85], "front_face": [PI, 1.60, 0.42],
	"face": [PI * 0.86, 1.62, 0.5], "bust": [PI * 0.86, 1.38, 0.95], "cheek": [PI * 0.55, 1.62, 0.42], "legs": [PI * 0.84, 0.45, 1.1], "feet": [PI * 0.7, 0.14, 0.45], "heels": [PI * 0.25, 0.14, 0.45], "toes": [PI * 0.95, 0.1, 0.4]}


func _initialize() -> void:
	_go.call_deferred()


func _go() -> void:
	var out := ""
	var views := ["three"]
	var who := []
	var run := false
	var beard := -1
	var tag := "people"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--views="):
			views = a.substr(8).split(",")
		elif a.begins_with("--tag="):
			tag = a.substr(6)
		elif a.begins_with("--beard="):   # the first wears this one, the next the one after, ...
			beard = int(a.substr(8))
		elif a == "--run":
			run = true
		else:
			who.append(a.split(":"))
	var world := Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	env.environment = ArtStyle.environment("outpost_day")
	world.add_child(env)
	world.add_child(load("res://art/lighting/sun_rig.tscn").instantiate())
	var ground := MeshInstance3D.new()
	ground.mesh = PlaneMesh.new()
	(ground.mesh as PlaneMesh).size = Vector2(80, 80)
	ground.material_override = load("res://art/materials/ground_grass.tres")
	world.add_child(ground)
	var floor_body := StaticBody3D.new()   # so they stand instead of falling
	floor_body.add_child(CollisionShape3D.new())
	(floor_body.get_child(0) as CollisionShape3D).shape = WorldBoundaryShape3D.new()
	world.add_child(floor_body)
	var bodies := []
	for i in who.size():
		var b := CharacterBody3D.new()
		b.position = Vector3(i * 40.0, 0, 0)
		ground = ground.duplicate()
		ground.position.x = i * 40.0
		world.add_child(ground)
		var look := CharacterLook.new()
		look.name = "Look"
		look.class_id = who[i][1] if who[i].size() > 1 else "metal"
		look.sex = who[i][2] if who[i].size() > 2 else "male"
		look.animate = not run
		if beard >= 0:
			look.features = {"beard": (beard + i) % load("res://scripts/characters/vrm_body.gd").BEARDS.size()}
		elif who[i].size() > 4:                     # a hairstyle, by number
			look.features = {"hair_style": int(who[i][4])}
		look.is_lily = who[i][0] == "lily"
		b.add_child(look)
		var feet := CollisionShape3D.new()
		feet.shape = CapsuleShape3D.new()
		feet.position.y = 1.0
		b.add_child(feet)
		world.add_child(b)
		bodies.append([b, look])
	for k in 24:
		await physics_frame
		for b in bodies:
			b[0].velocity = Vector3(0, -1, 0)
			b[0].move_and_slide()
			b[0].velocity = Vector3.ZERO
	for i in who.size():
		var look: CharacterLook = bodies[i][1]
		if who[i][0] == "bare":
			look.set_cloak_visible(false)
			for s in look.GARB_SLOTS:
				look.set_covered(s, true)
		elif who[i][0].begins_with("folk"):
			look.set_cloak_visible(false)
			look.set_garb(who[i][0], Color.from_hsv(fposmod(0.08 + i * 0.29, 1.0), 0.45, 0.42))
		elif not who[i][0] in ["garb", "lily"]:
			for s in look.GARB_SLOTS:
				Equipment.of(bodies[i][0]).equip("%s_%s" % [who[i][0], s])
		if who[i].size() > 3 and who[i][3] != "":
			Equipment.of(bodies[i][0]).equip(who[i][3])   # sheathed
			Equipment.of(bodies[i][0]).set_drawn("--drawn" in OS.get_cmdline_user_args())
		if run:
			for p in [["thigh_l", Vector3(0.75, 0, 0)], ["knee_l", Vector3(-0.9, 0, 0)], ["thigh_r", Vector3(-0.5, 0, 0)], ["knee_r", Vector3(-0.6, 0, 0)],
					["shoulder_r", Vector3(0.8, 0, 0.25)], ["elbow_r", Vector3(1.4, 0, 0)], ["shoulder_l", Vector3(-0.7, 0, -0.3)], ["elbow_l", Vector3(1.1, 0, 0)],
					["spine", Vector3(-0.2, 0.15, 0)], ["chest", Vector3(0, -0.2, 0)]]:
				look.get_slot(p[0]).rotation = p[1]
			look.get_node("ClothDriver").lean = Vector3(0, 0.1, 0.7)   # cloth trailing
	var vh := 900
	var vw := 520
	for v: String in views:
		var sheet := Image.create(vw * who.size(), vh, false, Image.FORMAT_RGB8)
		for i in who.size():
			var sv := SubViewport.new()
			sv.size = Vector2i(vw, vh)
			sv.world_3d = root.world_3d
			sv.msaa_3d = Viewport.MSAA_4X
			sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
			root.add_child(sv)
			var cam := Camera3D.new()
			cam.fov = 24
			sv.add_child(cam)
			var w: Array = VIEWS[v]
			var at: Vector3 = bodies[i][0].position + Vector3(0, w[1], 0)
			var dist := float(w[2]) * 0.5 / tan(deg_to_rad(12.0))
			cam.look_at_from_position(at + Vector3(sin(w[0]) * dist, 0.1 * w[2], cos(w[0]) * dist), at)
			cam.current = true
			for k in (14 if i == 0 and v == views[0] else 4):
				await process_frame
			await RenderingServer.frame_post_draw
			var im := sv.get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(im, Rect2i(0, 0, vw, vh), Vector2i(i * vw, 0))
			sv.queue_free()
		sheet.save_png("%s/%s_%s.png" % [out, tag, v])
		print("SHOT %s_%s" % [tag, v])
	quit()
