extends SceneTree
## Rock and wall protect from breath, slam and blow (Mob._shielded), and a breath's flame is as long
## as it burns. Headless, about two minutes:
##   godot --headless --fixed-fps 60 --path . --script res://tests/cover_test.gd [-- --only=ashmaw]
## Every such attack of every creature against a hero in the open, then behind a wall 8 m high; then
## five of them against a hero who stays behind a pillar: they have to come round it.

const AWAY := ["sand_basilisk tail", "mossback_tortoise shellslam", "dunecarver erupt", "sandmaw erupt", "rimecoil erupt"]      # land behind it, or beneath you once it has moved
const ROUND := [&"ashmaw", &"hrimgar", &"varkhul", &"thornback_boar", &"stonehorn_ram"]

class Field extends Node3D:
	func spawn_position() -> Vector3:
		return Vector3.ZERO

var world: Field
var fails := 0


func _initialize() -> void:
	_go.call_deferred()


func _go() -> void:
	await process_frame
	SaveGame.new_game("metal", "male", "T")
	PlayerData.started = false
	PlayerData.ensure_started()
	world = Field.new()
	root.add_child(world)
	current_scene = world
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	ground.add_child(shape)
	ground.set_meta("stays", true)
	world.add_child(ground)
	var only := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=")
	var n := 0
	for id: StringName in MobCatalog.MOBS:
		if only != "" and not only in String(id):
			continue
		for a: Dictionary in MobCatalog.get_def(id).get("attacks", []):
			var kind := String(a.get("kind", "melee"))
			if kind in ["breath", "slam"] or kind == "melee" and float(a.get("range", 0.0)) >= 3.5 and float(a.get("lunge", 0.0)) < 3.0:
				n += 1
				await _try(id, a, kind)
	for id: StringName in ROUND:
		if only == "" or only in String(id):
			await _pillar(id)
	print("RESULT %d attacks, %d failed" % [n, fails])
	OS.kill(OS.get_process_id())


func _wall(at: Vector3, size: Vector3) -> StaticBody3D:
	var w := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	c.shape = b
	w.add_child(c)
	w.position = at
	world.add_child(w)
	return w


func _beast(id: StringName, at: Vector3) -> Mob:
	var m := Mob.create(id, 1)
	m.position = at
	m.home = at
	m.ground_height = func(_x: float, _z: float) -> float: return 0.0
	world.add_child(m)
	return m


func _hero(at: Vector3) -> CharacterBody3D:
	var a: CharacterBody3D = load("res://scenes/characters/adventurer.tscn").instantiate()
	a.class_id = "metal"
	a.sex = "male"
	var pc := Node.new()
	pc.name = "PlayerController"
	a.add_child(pc)
	a.position = at
	world.add_child(a)
	return a


func _clear() -> void:
	for ch in world.get_children():
		if not ch.has_meta("stays"):
			ch.queue_free()
	await process_frame
	await process_frame


func _try(id: StringName, a: Dictionary, kind: String) -> void:
	var hurt := []
	var flame := ""
	var short := false
	for walled in [false, true]:
		var m := _beast(id, Vector3(0, 0.1, 0))
		for i in 20:
			await physics_frame
		var off: float = m._ahead("rest") + 1.6
		if kind == "slam":
			off = maxf(m._ahead("rest") + 1.2, float(m._attack_by_id(a.id).offset))
		elif kind == "breath":
			off = minf(8.0, m._ahead("rest") + 4.0)
		var spot := Vector3(0, 0.1, -off)
		var hero := _hero(spot)
		if walled:
			_wall(Vector3(0, 4, -off + 0.8), Vector3(12, 8, 0.3))
		await physics_frame
		m.global_position = Vector3(0, 0.1, 0)
		m.rotation = Vector3.ZERO
		m.target = hero
		m._start_attack(m._attack_by_id(a.id))
		var health: Node = Combat.health_of(hero)
		var low: float = health.health
		var t := 0.0
		while t < 3.0 and m.state == Mob.State.ATTACK:
			await physics_frame
			t += 1.0 / 60.0
			low = minf(low, health.health)
			if walled:
				hero.global_position = spot
			var out: CPUParticles3D = m.rig._breath
			if kind == "breath" and not walled and out and out.emitting and flame == "":
				var way: Vector3 = -out.global_basis.z * out.initial_velocity_max * out.lifetime
				var drawn := Vector2(way.x, way.z).length()
				var burns: float = m._breath_reach(float(a.range))
				short = absf(drawn - burns) > burns * 0.1 or absf(out.spread * 2.0 - float(a.arc)) > float(a.arc) * 0.1
				flame = ", flame %.1f m of %.1f, %.0f degrees of %.0f" % [drawn, burns, out.spread * 2.0, float(a.arc)]
		hurt.append(health.max_health - low > 0.5)
		await _clear()
	var bad: bool = hurt[1] or short or not hurt[0] and not "%s %s" % [id, a.id] in AWAY
	fails += int(bad)
	print("%s %s %s %s: open %s, behind the wall %s%s" % ["FAIL" if bad else "ok  ", kind, id, a.id, hurt[0], hurt[1], flame])


## The hero stays behind a pillar, always on the far side of where the beast stood at first.
func _pillar(id: StringName) -> void:
	var m := _beast(id, Vector3(0, 0.1, 14))
	_wall(Vector3(0, 4, 0), Vector3(2.4, 8, 2.4))
	var hero := _hero(Vector3(0, 0.1, -2.0))
	await physics_frame
	m.target = hero
	m._set_state(Mob.State.CHASE)
	var health: Node = Combat.health_of(hero)
	var was: float = health.health
	var t := 0.0
	while t < 20.0 and health.health >= was - 0.5:
		await physics_frame
		t += 1.0 / 60.0
		hero.global_position = Vector3(0, 0.1, -2.0)
	var bad := t >= 20.0
	fails += int(bad)
	print("%s %s against a pillar: %s" % ["FAIL" if bad else "ok  ", id, "never came round" if bad else "there after %.1f s" % t])
	await _clear()
