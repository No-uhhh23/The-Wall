extends SceneTree
## Fast pictures of monster bodies and their moves, without the game around
## them. A move is one picture: the same monster several times side by side,
## each a moment later. Needs a renderer.
##   OUT=<folder> godot --audio-driver Dummy --path . --resolution 1600x700 --script res://tests/mob_strips.gd -- ids [look|walk|run|attacks|a0 ...]

var world: Node3D
var cam: Camera3D


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	world = Node3D.new()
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
	cam = Camera3D.new()
	cam.fov = 20.0
	world.add_child(cam)
	cam.make_current()
	(load("res://scripts/bosses/boss_look.gd") as GDScript).set("build_now", true)
	var args := OS.get_cmdline_user_args()
	var what := args.slice(1) if args.size() > 1 else PackedStringArray(["look"])
	for id in args[0].split(","):
		var def: Dictionary = MobCatalog.get_def(StringName(id))
		for w in what:
			if w == "look":
				await _look(def)
			elif w == "attacks":
				var seen := []
				for i in def.attacks.size():
					if not def.attacks[i].anim in seen:
						seen.append(def.attacks[i].anim)
						await _attack(def, i)
			elif w.begins_with("a"):
				await _attack(def, int(w.substr(1)))
			else:
				await _walk(def, w)
	OS.kill(OS.get_process_id())   # quit() waits for the loading thread


func _rig(def: Dictionary) -> MobRig:
	var r := MobRig.new()
	world.add_child(r)
	r.setup(def)
	MobDetail.dress(r)
	r.set_process(false)
	return r


func _shoot(def: Dictionary, rigs: Array, gap: float, name: String, side := 1.0) -> void:
	var c: Vector2 = rigs[0].collision_size()
	var wide: float = gap * rigs.size()
	var aspect := float(root.size.x) / root.size.y
	var lift: float = float(def.get("hover", 1.0)) if def.plan == "flyer" else 0.0
	for i in rigs.size():
		if rigs[i].sculpt:
			rigs[i].sculpt.follow(true)
		rigs[i].position += Vector3((i - (rigs.size() - 1) * 0.5) * gap, lift, 0)
	var dist := maxf(wide / aspect, c.y * 1.9) * 0.5 / tan(deg_to_rad(10.0))
	cam.position = Vector3(0, c.y * 0.5 + lift + dist * 0.16 * side, dist)
	cam.look_at(Vector3(0, c.y * 0.52 + lift, 0))
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("%s/%s_%s.jpg" % [OS.get_environment("OUT"), def.id, name], 0.92)
	for r in rigs:
		r.queue_free()
	await process_frame


func _look(def: Dictionary) -> void:
	var rigs := []
	for k in 3:
		var r := _rig(def)
		r.rotation.y = PI + [0.75, -1.35, PI - 0.6][k]
		for i in 20:
			r._process(0.03)
		rigs.append(r)
	await _shoot(def, rigs, maxf(rigs[0].collision_size().y * 1.2, rigs[0].collision_size().x * 3.0), "look")


func _attack(def: Dictionary, i: int) -> void:
	var a: Dictionary = def.attacks[i]
	var w: float = a.windup
	var s: float = a.strike
	var rigs := []
	for t: float in [w * 0.35, w * 0.8, w * 0.99, w + s * 0.35, w + s * 0.8, w + s + a.hold * 0.8, w + s + a.hold + a.recover * 0.5]:
		var r := _rig(def)
		r.rotation.y = PI * 0.5 + 0.35 + PI
		for k in 30:
			r._process(0.03)
		r.play(StringName(a.anim), w, s, a.hold, a.recover, a)
		var left := t
		while left > 0.0:
			r._process(minf(left, 0.016))
			left -= 0.016
		rigs.append(r)
	await _shoot(def, rigs, rigs[0].collision_size().x * 3.1, "%d_%s" % [i, a.id])


func _walk(def: Dictionary, how: String) -> void:
	var rigs := []
	for k in 7:
		var r := _rig(def)
		r.rotation.y = PI * 0.5 + PI
		r.move_speed = def.get("run", 5.0) if how == "run" else def.get("walk", 2.0)
		for j in 60:
			r._process(0.02)
		r._process(k * 0.09)
		rigs.append(r)
	await _shoot(def, rigs, rigs[0].collision_size().x * 3.1, how)
