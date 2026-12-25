extends SceneTree
## A boss's moves as strips of pictures, seen the way the player sees them (Vulkan, about a minute):
##   godot --fixed-fps 60 --rendering-driver vulkan --audio-driver Dummy --resolution 960x540 --path . --script res://tests/boss_moves_film.gd -- \
##     --boss=ysolde_gale --moves=2:gust,3:ambient --shots=8 --every=12 [--from=0] [--view=game|side|high] [--stand=9] [--out=name] [--film] [--castle=Windhallow --turn=0]
## moves are stage:id ("ambient" = what the arena does in that stage). --film: every second frame as JPEG in user://shots/<out>/.

var world: Node3D
var cam: Camera3D
var opt := {"boss": "ysolde_gale", "moves": "1:gust", "shots": "8", "every": "12", "from": "0", "view": "game", "stand": "9", "out": "moves", "cols": "4", "seed": "3"}


func _initialize() -> void:
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await physics_frame
		await process_frame


func _snap(m: Node3D, a: Node3D) -> Image:
	var to := ((m.global_position - a.global_position) * Vector3(1, 0, 1)).normalized()
	var side := to.cross(Vector3.UP)
	var mid := (m.global_position + a.global_position) * 0.5
	match String(opt.view):
		"side":
			cam.look_at_from_position(mid + side * 11.0 + Vector3(0, 3.5, 0), mid + Vector3(0, 1.6, 0))
		"high":
			cam.look_at_from_position(mid - to * 9.0 + Vector3(0, 13.0, 0), mid)
		_:
			cam.look_at_from_position(a.global_position - to * 4.6 + side * 0.9 + Vector3(0, 2.7, 0), a.global_position + to * 5.0 + Vector3(0, 1.7, 0))
	cam.force_update_transform()
	RenderingServer.force_draw(false)
	RenderingServer.force_draw(false)
	var im := root.get_texture().get_image()
	im.convert(Image.FORMAT_RGB8)
	return im


## The castle whose court they fight in, moved so that the boss's spot is the middle of the world.
func _castle(which: String) -> void:
	var gen := BeyondWorldGen.new()
	gen.generate()
	var info: Array = BeyondWorldGen.CASTLES[which]
	var holder := Node3D.new()
	world.add_child(holder)
	var node := Node3D.new()
	node.set_meta("landmark_name", which)
	node.position = Vector3(info[0].x, info[1], info[0].y)
	node.rotation.y = info[2] + deg_to_rad(float(opt.get("turn", "0")))
	holder.add_child(node)
	await BeyondCastles.build(node, gen, BeyondLandmarks.castle_theme(which, gen.biome_at(info[0].x, info[0].y)), 1234)
	holder.position = -(node.get_meta("boss_spot") as Vector3)
	await _frames(5)


func _run() -> void:
	for a in OS.get_cmdline_user_args():
		opt[a.get_slice("=", 0).substr(2)] = a.get_slice("=", 1) if "=" in a else "1"
	RenderingServer.render_loop_enabled = false
	DirAccess.make_dir_recursive_absolute("user://shots/" + String(opt.out))
	world = Node3D.new()
	root.add_child(world)
	current_scene = world
	var env := WorldEnvironment.new()
	env.environment = ArtStyle.environment("outpost_day").duplicate()
	env.environment.volumetric_fog_enabled = false
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 35, 0)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	world.add_child(sun)
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	col.shape = BoxShape3D.new()
	col.shape.size = Vector3(200, 2, 200)
	col.position.y = -1.0
	body.add_child(col)
	var ground := MeshInstance3D.new()
	ground.mesh = PlaneMesh.new()
	(ground.mesh as PlaneMesh).size = Vector2(200, 200)
	ground.material_override = ArtStyle.toon(Color(0.36, 0.38, 0.40))
	if opt.has("castle"):
		await _castle(String(opt.castle))
	else:
		body.add_child(ground)
		world.add_child(body)
	cam = Camera3D.new()
	cam.fov = 60
	world.add_child(cam)
	cam.current = true
	ArtStyle.add_post(cam)
	var a: Adventurer = load("res://scenes/characters/adventurer.tscn").instantiate()
	a.display_name = ""
	a.class_id = "metal"
	world.add_child(a)
	a.get_node("NameLabel").visible = false
	a.in_safe_zone = false
	Equipment.of(a).equip("arming_sword")
	Equipment.of(a).set_drawn(true)
	Combat.health_of(a).max_health = 1.0e5
	Combat.health_of(a).health = 1.0e5
	var tele := MobTelegraphs.new()
	tele.player = a
	a.add_child(tele)
	var m := Mob.create(StringName(opt.boss), 10)
	world.add_child(m)
	m.ai_enabled = false
	await _frames(30)
	var images: Array[Image] = []
	var worst := 0.0
	for want: String in String(opt.moves).split(","):
		seed(int(opt.seed))
		var st := int(want.get_slice(":", 0))
		var id := want.get_slice(":", 1)
		m.global_position = Vector3(0, 0.1, 0)
		m.home = Vector3.ZERO
		a.global_position = Vector3(0, 0.1, float(opt.stand))
		m.look_at(Vector3(0, 0.1, 20))
		a.look_at(Vector3(0, 0.1, 0))
		m.target = a
		var f: Node = m.fight
		f._engage()
		f.stage = st
		f._apply_stage()
		f._tell(&"set_phase", [st])
		await _frames(20)
		m._set_state(2)
		m._state_t = 99.0
		f._engage()
		f.stage = st
		f._apply_stage()
		if id == "ambient":
			f._ambient_t = 0.0
			m.ai_enabled = true
			f._ambient(0.02)
			m.ai_enabled = false
		else:
			m._start_attack(m._attack_by_id(id))
		await _frames(int(opt.from))
		if opt.has("film"):
			for i in int(opt.shots) * int(opt.every) / 2:
				await _frames(2)
				_snap(m, a).save_jpg("user://shots/%s/%s_%s_%03d.jpg" % [opt.out, st, id, i], 0.88)
		else:
			for i in int(opt.shots):
				images.append(_snap(m, a))
				var t0 := Time.get_ticks_usec()
				await _frames(int(opt.every))
				worst = maxf(worst, (Time.get_ticks_usec() - t0) / 1000.0 / int(opt.every))
		f._disengage()
		m._attack = {}
		m._set_state(0)
		m.rig.stop_action()
		await _frames(40)
	if not images.is_empty():
		var size := images[0].get_size()
		var cols := int(opt.cols)
		var s := Image.create(size.x * cols, size.y * int(ceil(images.size() / float(cols))), false, Image.FORMAT_RGB8)
		for i in images.size():
			s.blit_rect(images[i], Rect2i(Vector2i.ZERO, size), Vector2i((i % cols) * size.x, (i / cols) * size.y))
		s.save_jpg("user://shots/%s.jpg" % opt.out, 0.9)
	print("MOVES done ", ProjectSettings.globalize_path("user://shots/"), " mean frame at worst %.1f ms" % worst)
	OS.kill(OS.get_process_id())
