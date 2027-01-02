extends SceneTree
## The Leafmother's fight on her own hill (an empty flat): her eyes open, patience runs out, every blow reaches somebody who
## stands still and misses somebody who moved, hands on the ground and her heart can be struck, she dies, her gift stands there.
##   godot --headless --fixed-fps 60 --path . --script res://tests/leafmother_test.gd
## Pictures of it (Vulkan, like tests/place_shots.gd): -- --film=/tmp/w/f [--moves=palm,sweep]

const Lawn := preload("res://tests/place_shots.gd")
var bad := 0
var scene: Node3D
var place: BeyondPlace
var you: CharacterBody3D
var film := ""
var only := PackedStringArray()
var cam := Camera3D.new()


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--film="):
			film = a.trim_prefix("--film=")
		if a.begins_with("--moves="):
			only = a.trim_prefix("--moves=").split(",")
	_run.call_deferred()


func ok(cond: bool, what: String) -> void:
	if not cond:
		bad += 1
	print("ok   " if cond else "FAIL ", what)


func _ticks(n: int) -> void:
	for i in n:
		await physics_frame


func _run() -> void:
	WorldTime.set_time(2, 16.0)
	WorldTime.frozen = true
	await _world()
	you = _person(Vector3(0, 0, -60))
	scene.player = you
	var at := Node3D.new()
	scene.add_child(at)
	at.position.y = scene.gen.height_at(0, 0)
	place = await BeyondPlace.raise(load("res://scripts/beyond/places/leafmother.gd"), &"leafmother", at, scene.gen, scene)
	if film != "":
		await _film()
		OS.kill(OS.get_process_id())
		return
	place.memory().clear()
	await _ticks(30)
	var m: Mob = place.boss
	ok(is_instance_valid(m), "she is there before you come near")
	ok(not m.is_in_group("mobs"), "asleep, she is nobody's enemy")
	_stand(Vector3(0, 0, -24))
	await _ticks(90)
	ok(place.mother.now("eyes") > 0.2, "her eyes open at 24 m")
	_stand(Vector3(0, 0, -45))
	await _ticks(240)
	ok(place.mother.now("eyes") < 0.1 and not m.ai_enabled, "and close when you go")
	_stand(Vector3(0, 0, -19))
	await _ticks(60 * 8)
	ok(m.ai_enabled and m.fight.engaged, "stand there too long and she rises (state %s)" % Mob.STATE_NAMES[m.state])
	await _ticks(60 * 4)
	m.ai_enabled = false
	m.state = Mob.State.CHASE
	for a: Dictionary in m.def.attacks:
		if not only.is_empty() and not a.id in only:
			continue
		m.fight.stage = int(a.get("stage", 1))
		for spot: Vector3 in ([Vector3(0, 0, -17), Vector3(13, 0, -13), Vector3(-9, 0, -18)] if a.get("hands", false) else [Vector3(6, 0, -20)]):
			var got := await _blow(m, a, spot, false)
			ok(got > 0, "%s hits who stands still at %s (%d)" % [a.id, spot, got])
		if String(a.kind) in ["palm", "fists", "rain", "line"]:
			var away := await _blow(m, a, Vector3(0, 0, -17), true)
			ok(away <= (1 if a.kind in ["fists", "rain"] else 0), "%s misses who runs, but for its ring (%d)" % [a.id, away])
	m.fight.stage = 1
	# what a sword reaches
	_stand(Vector3(0, 0, -18))
	m._attack = {}
	m._set_state(Mob.State.CHASE)
	await _ticks(60)
	var h0 := m.health
	m.take_damage(0.01, you, {})
	_stand(Vector3(0, 0, -21))
	m._start_attack(m._attack_by_id("palm"))
	while m.state == Mob.State.ATTACK and m._attack_t < float(m._attack.windup) + 0.7:
		await physics_frame
	var gap := Combat.gap_to(m, you.global_position)
	ok(gap < 1.6, "the hand that struck can be reached (%.1f m)" % gap)
	var info := {}
	ok(m.incoming_damage_mult(you, info) >= 1.0 and info.get("part", "") == "hand", "and it is flesh enough (%s)" % info.get("part", ""))
	m.ai_enabled = true
	m.stagger(m.fight.BREAK_SEC)
	await _ticks(120)
	var heart: Vector3 = place.mother.heart.global_position
	ok(heart.y - place.global_position.y < 3.2, "her heart lies on the ground (%.1f m up)" % (heart.y - place.global_position.y))
	you.global_position = heart + (you.global_position - heart).normalized() * 3.0
	you.global_position.y = scene.gen.height_at(0, 0)
	info = {}
	ok(Combat.gap_to(m, you.global_position) < 2.2 and m.incoming_damage_mult(you, info) > 1.5 and info.part == "heart", "and can be struck (%s, %.1f m)" % [info.part, Combat.gap_to(m, you.global_position)])
	var shot := m.part_hit(place.mother.eyes_at() + Vector3(0, 0, -20), place.mother.eyes_at(), 0.1)
	ok(not shot.is_empty(), "a shot finds her face")
	await _ticks(60 * 7)
	ok(not m.down and place.mother.now("spill") < 0.3, "she gathers it up again")
	# you leave
	_stand(Vector3(0, 0, -100))
	m.ai_enabled = true
	m._hurt_t = 99.0
	await _ticks(60 * 8)
	ok(place._is == 0 and m.health == m.max_health, "you leave: she sleeps again, healed")
	_stand(Vector3(0, 0, -20))
	await _ticks(20)
	m.take_damage(5.0, you, {})
	ok(m.ai_enabled, "struck, she wakes at once")
	await _ticks(60)
	m.take_damage(m.max_health * 2.0, you, {})
	ok(m.is_dead() and int(place.memory().felled) == WorldTime.day(), "she falls")
	await _ticks(60 * 9)
	ok(is_instance_valid(place._gift_at), "her gift stands before her")
	place._take()
	ok(PlayerData.item(place.GIFT).get("kind", "") == "weapon" and PlayerData.count_of(place.GIFT) > 0, "and is yours")
	ok(place._seat.collision_layer == 1, "the roots stay solid")
	print("leafmother_test: %d failed" % bad)
	OS.kill(OS.get_process_id())


func _blow(m: Mob, a: Dictionary, spot: Vector3, runs: bool) -> int:
	_stand(spot)
	m.target = you
	m._attack = {}
	m._set_state(Mob.State.CHASE)
	m._cooldowns.clear()
	await _ticks(40)
	you.hits = 0
	m._start_attack(a)
	var w := float(m._attack.windup)
	while m.state == Mob.State.ATTACK and m._attack.get("id", "") == a.id:
		if runs and m._attack_t > w * 0.45:
			you.global_position += Vector3(6.5 / 60.0, 0, 0)
		await physics_frame
	m._attack = {}
	m._set_state(Mob.State.CHASE)
	await _ticks(70)
	return you.hits


func _stand(p: Vector3) -> void:
	you.global_position = place.to_global(Vector3(p.x, place.g(p.x, p.z) + 0.05, p.z))


func _person(p: Vector3) -> CharacterBody3D:
	var s := GDScript.new()
	s.source_code = "extends CharacterBody3D\nvar health := 1.0e9\nvar in_safe_zone := false\nvar hits := 0\nfunc take_damage(a: float, _s: Node = null, _i: Dictionary = {}) -> void:\n\thealth -= a\n\thits += 1\nfunc is_dead() -> bool:\n\treturn health <= 0.0\n"
	s.reload()
	var d := CharacterBody3D.new()
	d.set_script(s)
	var c := CollisionShape3D.new()
	c.shape = CapsuleShape3D.new()
	c.position.y = 1.0
	d.add_child(c)
	d.add_to_group("players")
	scene.add_child(d)
	d.global_position = p
	return d


func _world() -> void:
	var gen = Lawn.Lawn.new()
	gen.b = 10
	var s := GDScript.new()
	s.source_code = "extends Node3D\nvar gen\nvar player\nvar ready_to_play := true\nvar wonders\n"
	s.reload()
	scene = s.new()
	scene.gen = gen
	root.add_child(scene)
	current_scene = scene
	var floor_ := StaticBody3D.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in 61:
		for i in 61:
			var x := (i - 30) * 5.0
			var z := (j - 30) * 5.0
			st.set_uv(Vector2(x, z) * 0.1)
			st.add_vertex(Vector3(x, gen.height_at(x, z), z))
	for j in 60:
		for i in 60:
			var a := j * 61 + i
			for q: int in [a, a + 1, a + 61, a + 1, a + 62, a + 61]:
				st.add_index(q)
	st.generate_normals()
	var mesh := st.commit()
	var c := CollisionShape3D.new()
	c.shape = mesh.create_trimesh_shape()
	(c.shape as ConcavePolygonShape3D).backface_collision = true
	floor_.add_child(c)
	scene.add_child(floor_)
	if film == "":
		return
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.20, 0.17, 0.09)
	mat.roughness = 1.0
	mi.material_override = mat
	scene.add_child(mi)
	var we := WorldEnvironment.new()
	we.environment = load("res://art/lighting/env_beyond_day.tres")
	scene.add_child(we)
	scene.add_child(load("res://art/lighting/sun_rig.tscn").instantiate())
	DayNight.attach(scene)
	scene.add_child(cam)
	cam.far = 3000.0
	cam.fov = 66.0
	cam.current = true
	root.size = Vector2i(1280, 720) if "--wide" in OS.get_cmdline_user_args() else Vector2i(640, 360)
	await process_frame


## Each move as a strip of pictures seen from behind whoever she fights.
func _film() -> void:
	DirAccess.make_dir_recursive_absolute(film)
	RenderingServer.render_loop_enabled = false
	OS.low_processor_usage_mode = false
	OS.low_processor_usage_mode_sleep_usec = 0
	Engine.max_fps = 0
	Engine.max_physics_steps_per_frame = 12
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var doll := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.32
	cap.height = 1.8
	doll.mesh = cap
	doll.position.y = 0.9
	you.add_child(doll)
	place.memory().clear()
	await _ticks(20)
	var m: Mob = place.boss
	_stand(Vector3(4, 0, -21))
	place.rise(you)
	await _shots("rise", [20, 60, 110])
	await _ticks(60)
	m.ai_enabled = false
	m.state = Mob.State.CHASE
	for id in only:
		if id == "down":
			m.fight.stage = 2
			m.set_phase(2)
			await _ticks(60)
			m.stagger(m.fight.BREAK_SEC)
			m._set_state(Mob.State.STAGGER)
			m.ai_enabled = true
			await _shots("down", [35, 60, 120, 330])
			continue
		if id == "die":
			m.take_damage(m.max_health * 2.0, you, {})
			await _shots("die", [70, 150, 190, 420])
			continue
		var a := m._attack_by_id(id)
		m.fight.stage = int(a.get("stage", 1))
		m.set_phase(m.fight.stage)
		m.target = you
		m.ai_enabled = true
		m._set_state(Mob.State.CHASE)
		m.fight._rest_t = 99.0
		await _ticks(90)
		m._start_attack(a)
		var w := int(float(m._attack.windup) * 60.0)
		await _shots(id, [int(w * 0.6), w - 3, w + int(float(m._attack.strike) * 60.0 * (0.5 if id == "sweep" else 1.0)) + 5, w + 45])
		while m.state == Mob.State.ATTACK:
			await physics_frame


func _shots(name_: String, at: Array) -> void:
	var t := 0
	for k in at.size():
		RenderingServer.render_loop_enabled = true      # (off, every frame here waits a full second for something)
		root.disable_3d = true
		var t0 := Time.get_ticks_msec()
		while t < at[k]:
			await physics_frame
			t += 1
		var back := Vector3(3.2, 0, 7.5).rotated(Vector3.UP, 0.0)
		var eye := you.global_position + (you.global_position - place.global_position).normalized() * 14.0 + Vector3(5.0, 3.0, 0) - back * 0.0
		cam.global_position = eye
		print("TICKS ", t, " in ", Time.get_ticks_msec() - t0, " loop ", RenderingServer.render_loop_enabled)
		cam.look_at(place.global_position + Vector3(0, 13.5, -6.0))
		if "--side" in OS.get_cmdline_user_args():
			cam.global_position = place.global_position + Vector3(-30.0, 5.0, -24.0)
			cam.look_at(place.global_position + Vector3(0, 11.0, -9.0))
		for c in root.find_children("*", "CanvasLayer", true, false):
			(c as CanvasLayer).visible = false
		paused = true
		root.disable_3d = false
		RenderingServer.force_draw(false)
		RenderingServer.force_draw(false)
		root.get_texture().get_image().save_jpg("%s/%s_%d.jpg" % [film, name_, k], 0.9)
		paused = false
		root.disable_3d = true
		print("SAVED ", name_, " ", k, " ", Time.get_ticks_msec())
