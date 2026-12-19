extends SceneTree
## One picture per boss: stage 1 from the front, stage 1 from behind, stage 3
## in a windup. Needs a renderer.
##   OUT=<folder> ONLY=varkhul,ashmaw godot --audio-driver Dummy --path . --resolution 1500x700 --script res://tests/boss_look_shots.gd

const Lords := preload("res://scripts/bosses/boss_look_lords.gd")
const Beasts := preload("res://scripts/bosses/boss_look_beasts.gd")
const YAWS := [0.45, PI + 0.5, -0.5]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var world := Node3D.new()
	root.add_child(world)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.40, 0.46, 0.55)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.62, 0.75)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	we.environment = env
	world.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.75, -0.7, 0)
	sun.light_color = Color(1, 0.93, 0.82)
	sun.light_energy = 1.3
	sun.shadow_enabled = true
	world.add_child(sun)
	var ground := MeshInstance3D.new()
	ground.mesh = PlaneMesh.new()
	(ground.mesh as PlaneMesh).size = Vector2(200, 200)
	ground.material_override = ArtStyle.toon(Color(0.36, 0.38, 0.32))
	world.add_child(ground)
	var cam := Camera3D.new()
	cam.fov = 30.0
	world.add_child(cam)
	cam.make_current()
	var only := OS.get_environment("ONLY")
	var look_script: GDScript = load("res://scripts/bosses/boss_look.gd")
	look_script.build_now = true
	for id: String in Lords.RECIPES.keys() + Beasts.RECIPES.keys():
		if only != "" and not id in only.split(","):
			continue
		var rigs := []
		var def: Dictionary = MobCatalog.get_def(StringName(id))
		var t0 := Time.get_ticks_msec()
		var c := Vector2.ZERO
		for k in 3:
			var r := MobRig.new()
			world.add_child(r)
			r.setup(def)
			MobDetail.dress(r)
			c = r.collision_size()
			rigs.append(r)
		var plan: String = def.plan
		var wide: float = {"biped": 1.35, "quadruped": 2.0, "serpent": 1.7, "blob": 1.7}.get(plan, 1.3)
		var h := c.y
		var span: float = maxf(h * 1.05, c.x * 2.0) * wide
		if plan == "serpent":
			span = float(def.size) * 1.9
		for k in 3:
			rigs[k].position = Vector3((k - 1) * span, 0, 0)
			rigs[k].rotation.y = PI + YAWS[k]
		var look: Node = rigs[0].get_node_or_null("BossLook")
		rigs[2].get_node("BossLook").set_phase(2)
		rigs[2].get_node("BossLook").set_phase(3)
		print("%s: %d triangles, %d nodes, built in %d ms" % [id, look.triangles, look.nodes, Time.get_ticks_msec() - t0])
		cam.position = Vector3(0, h * 0.75, span * 1.5 / tan(deg_to_rad(15.0)) * 0.5)
		cam.look_at(Vector3(0, h * 0.5, 0))
		for i in 70:
			await process_frame
		var a: Dictionary = def.attacks[0]
		rigs[2].play(StringName(a.anim), 0.9, 0.1, 0.4, 0.6)
		rigs[2].get_node("BossLook").telegraph(&"slam", 0.9)
		await create_timer(0.8).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("%s/%s.jpg" % [OS.get_environment("OUT"), id], 0.9)
		for r in rigs:
			r.queue_free()
		await process_frame
	quit(0)
