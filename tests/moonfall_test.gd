extends SceneTree
## Moonfall from end to end on an empty flat: two keepers, the skin over every hole, one falls and the other goes wild, both
## fall and the skin goes; what hangs inside wakes, every blow reaches who stands still and misses who runs, its heart can be
## struck, its cord tears and the walls burst, you leave and all is as before, it dies, its gift stands there.
##   godot --headless --fixed-fps 60 --path . --script res://tests/moonfall_test.gd [-- --moves=palm,rake]
## Pictures (Vulkan): -- --film=/tmp/w/f --moves=keepers | orrun[,ram] | vael[,needle] | guard,palm,down,stage3,die [--wide] [--side]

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
	you = _person(Vector3(0, 0, -90))
	scene.player = you
	var at := Node3D.new()
	scene.add_child(at)
	at.position.y = scene.gen.height_at(0, 0)
	WondersMemory()
	place = await BeyondPlace.raise(load("res://scripts/beyond/places/moonfall.gd"), &"moonfall", at, scene.gen, scene)
	if film != "":
		await _film()
		OS.kill(OS.get_process_id())
		return
	await _ticks(60)
	ok(place.keepers.size() == 2, "two keep watch")
	ok(place._is == 0 and _shut(), "every hole is shut")
	var o: Mob = place.keepers[&"orrun"]
	var v: Mob = place.keepers[&"vael"]
	ok(o.state in [Mob.State.IDLE, Mob.State.WANDER] and not o.fight.engaged, "from afar they leave you be (%s)" % Mob.STATE_NAMES[o.state])
	_stand(Vector3(0, 0, -50))
	await _ticks(60 * 5)
	ok(o.fight.engaged and v.fight.engaged, "come near and both come (%s, %s)" % [Mob.STATE_NAMES[o.state], Mob.STATE_NAMES[v.state]])
	await _ticks(60 * 20)
	ok(you.hits > 1, "they hurt (%d blows in 20 s)" % you.hits)
	v.take_damage(v.max_health * 2.0, you, {})
	await _ticks(10)
	ok(v.is_dead() and o.fight.stage == 2, "one falls, the other goes wild (stage %d)" % o.fight.stage)
	ok(_shut() and place._is == 0, "and the skin holds")
	_stand(Vector3(0, 0, -125))
	await _ticks(60 * 45)
	ok(is_instance_valid(place.keepers.get(&"vael")) and not place.keepers[&"vael"].is_dead(), "you leave: there are two again")
	_stand(Vector3(0, 0, -60))
	await _ticks(30)
	for id: StringName in [&"orrun", &"vael"]:
		place.keepers[id].take_damage(1.0e6, you, {})
	await _ticks(60 * 6)
	ok(place._is == 1 and not _shut() and place.memory().get("open", false), "both dead: the skin is gone")
	ok(_way_in(), "and one can walk in")
	var m: Mob = place.boss
	ok(is_instance_valid(m) and not m.ai_enabled, "it hangs asleep")
	you.hits = 0
	_stand(Vector3(0, 0, -16))
	await _ticks(60 * 4)
	ok(m.ai_enabled and m.fight.engaged, "come in and it wakes (%s)" % Mob.STATE_NAMES[m.state])
	await _ticks(60 * 4)
	m.ai_enabled = false
	for a: Dictionary in m.def.attacks:
		if not only.is_empty() and not a.id in only:
			continue
		for stage: int in ([int(a.get("stage", 1)), 3] if a.kind in ["palm", "clap", "rake", "swoop"] else [int(a.get("stage", 1))]):
			m.fight.stage = stage
			m.set_phase(stage)
			for spot: Vector3 in [Vector3(0, 0, -14), Vector3(11, 0, 6)]:
				var got := await _blow(m, a, spot, false)
				ok(got > 0, "%s, stage %d, hits who stands still at %s (%d)" % [a.id, stage, spot, got])
			if String(a.kind) in ["palm", "clap", "rain", "swoop"]:
				var away := await _blow(m, a, Vector3(0, 0, -10), true)
				ok(away <= (stage if a.kind == "clap" else 1 if a.kind == "rain" else 0), "%s, stage %d, misses who runs (%d)" % [a.id, stage, away])
	m.fight.stage = 1
	m.set_phase(1)
	_stand(Vector3(0, 0, -12))
	m._attack = {}
	m._set_state(Mob.State.CHASE)
	m.ai_enabled = true
	m.fight._rest_t = 99.0
	var reach := 99.0
	for i in 240:
		await physics_frame
		reach = minf(reach, Combat.gap_to(m, you.global_position))
	ok(reach < 6.0, "between blows a hand stands %.1f m from you" % reach)
	m.stagger(m.fight.BREAK_SEC)
	await _ticks(130)
	var heart: Vector3 = place.hatchling.heart.global_position
	ok(heart.y - you.global_position.y < 3.2, "its heart lies low (%.1f m up, %.1f off)" % [heart.y - you.global_position.y, Vector2(heart.x - you.global_position.x, heart.z - you.global_position.z).length()])
	var to := you.global_position - heart
	to.y = 0.0
	you.global_position = Vector3(heart.x, you.global_position.y, heart.z) + to.normalized() * 2.8
	var info := {}
	var mult := m.incoming_damage_mult(you, info)
	ok(Combat.gap_to(m, you.global_position) < 2.0 and mult > 1.4, "and can be struck (%s, %.1f m, x%.2f)" % [info.part, Combat.gap_to(m, you.global_position), mult])
	var shot := m.part_hit(place.hatchling.mouth() + Vector3(0, 0, -12), place.hatchling.mouth(), 0.1)
	ok(not shot.is_empty(), "a shot finds its head")
	await _ticks(60 * 7)
	ok(not m.down, "it gets up again")
	m.fight.stage = 3
	m.set_phase(3)
	await _ticks(60 * 3)
	ok(place.hatchling.torn and place._burst == 1.0, "the cord tears, the walls burst")
	_stand(Vector3(0, 0, -130))
	m.ai_enabled = true
	m._hurt_t = 99.0
	await _ticks(60 * 10)
	ok(place._is == 1 and not place.hatchling.torn and place._burst == 0.0, "you leave: it hangs again, the shell is whole")
	_stand(Vector3(0, 0, -14))
	await _ticks(60 * 4)
	m = place.boss
	m.take_damage(1.0e6, you, {})
	ok(m.is_dead() and int(place.memory().felled) == WorldTime.day(), "it dies")
	await _ticks(60 * 6)
	ok(is_instance_valid(place._gift_at), "its gift stands there")
	place._take()
	ok(PlayerData.item(place.GIFT).get("kind", "") == "weapon" and PlayerData.count_of(place.GIFT) > 0, "and is yours")
	print("moonfall_test: %d failed" % bad)
	OS.kill(OS.get_process_id())


func WondersMemory() -> void:
	Wonders.memory("moonfall").clear()
	Wonders.memory("place_moonfall").clear()


func _ray(a: Vector3, b: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(place.to_global(a), place.to_global(b), 1)
	return scene.get_world_3d().direct_space_state.intersect_ray(q)


## The way in, the crown and the small hole, each from without to within.
func _shut() -> bool:
	return _ray(Vector3(0, 8, -40), Vector3(0, 8, 0)).get("collider") == place._caul_body and _ray(Vector3(-12, 50, -8), Vector3(0, 12, 0)).get("collider") != null and _ray(Vector3(0, 1.0, -40), Vector3(0, 1.0, -5)).get("collider") == place._caul_body


func _way_in() -> bool:
	return _ray(Vector3(0, 1.6, -30), Vector3(0, 1.6, -6)).is_empty()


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


## Each move as a strip of pictures from behind whoever it fights.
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
	await _ticks(20)
	if only[0] == "keepers":
		_stand(Vector3(0, 0, -47))
		await _shots("keepers", [10, 150, 210, 270, 330, 390, 450, 510])
		return
	if only[0] in ["orrun", "vael"]:
		var k: Mob = place.keepers[StringName(only[0])]
		place.keepers[&"vael" if only[0] == "orrun" else &"orrun"].queue_free()
		_stand(Vector3(0, 0, -46))
		await _ticks(120)
		k.ai_enabled = true
		for a: Dictionary in k.def.attacks:
			if only.size() > 1 and not a.id in only:
				continue
			k.fight.stage = int(a.get("stage", 1))
			k.fight._rest_t = 99.0
			k.target = you
			k._attack = {}
			var off := Mob._flat(you.global_position - k.global_position).normalized()
			k.global_position = you.global_position - off * clampf(float(a.range) * 0.7, 3.5, 9.0)
			k._set_state(Mob.State.CHASE)
			await _ticks(20)
			k._start_attack(a)
			var w := int(float(k._attack.windup) * 60.0)
			await _shots(a.id, [int(w * 0.8), w + int(float(k._attack.strike) * 30.0), w + int(float(k._attack.strike) * 60.0) + 6], k)
		return
	for id in place.keepers:
		place.keepers[id].queue_free()
	place.memory()["open"] = true
	place._is = 1
	place._unseal()
	_stand(Vector3(0, 0, -21))
	await _ticks(30)
	await _shots("asleep", [30])
	_stand(Vector3(1, 0, -15))
	await _ticks(150)
	var m: Mob = place.boss
	for id in only:
		if id == "down":
			m.stagger(m.fight.BREAK_SEC)
			await _shots("down", [25, 50, 140])
			continue
		if id == "die":
			m.take_damage(m.max_health * 2.0, you, {})
			await _shots("die", [40, 90, 260])
			continue
		if id == "stage3":
			m.fight.stage = 3
			m.set_phase(3)
			await _shots("torn", [20, 60, 160])
			continue
		if id == "guard":
			m.fight._rest_t = 99.0
			await _shots("guard", [60, 120, 180])
			continue
		var a := m._attack_by_id(id)
		m.fight.stage = maxi(m.fight.stage, int(a.get("stage", 1)))
		m.set_phase(m.fight.stage)
		m.target = you
		m._set_state(Mob.State.CHASE)
		m.fight._rest_t = 99.0
		_stand(Vector3(1, 0, -12))
		await _ticks(100)
		m._start_attack(a)
		var w := int(float(m._attack.windup) * 60.0)
		await _shots(id, [int(w * 0.85), w + int(float(m._attack.strike) * 60.0 * 0.5), w + int(float(m._attack.strike) * 60.0) + 8])
		m._attack = {}


func _shots(name_: String, at: Array, who: Mob = null) -> void:
	var t := 0
	for k in at.size():
		RenderingServer.render_loop_enabled = true
		root.disable_3d = true
		while t < at[k]:
			await physics_frame
			t += 1
		var it: Vector3 = who.global_position + Vector3(0, 2.0, 0) if who else (place.global_position + Vector3(0, 2.5, -33) if name_ == "keepers" else place.hatchling.heart.global_position)
		var away := Mob._flat(you.global_position - it).normalized()
		var far := 5.5 if who and who.def.size < 3.0 else 7.5
		if "--side" in OS.get_cmdline_user_args():
			away = away.rotated(Vector3.UP, 1.45)
			far = 11.0 if who else 15.0
			cam.global_position = (you.global_position + it) * 0.5 + away * far
		else:
			cam.global_position = you.global_position + away.rotated(Vector3.UP, 0.25) * far
		cam.global_position.y = you.global_position.y + (2.6 if who or name_ == "keepers" else 2.9)
		cam.look_at(it.lerp(you.global_position + Vector3(0, 1.0, 0), 0.35))
		for c in root.find_children("*", "CanvasLayer", true, false):
			(c as CanvasLayer).visible = false
		paused = true
		root.disable_3d = false
		RenderingServer.force_draw(false)
		RenderingServer.force_draw(false)
		root.get_texture().get_image().save_jpg("%s/%s_%d.jpg" % [film, name_, k], 0.9)
		paused = false
		root.disable_3d = true
		print("SAVED ", name_, " ", k)
