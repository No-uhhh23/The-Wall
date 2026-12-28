extends SceneTree
## Shot at from a rock they can't climb, animals give ground and hide (Mob._mind_perch). Headless, a minute and a half:
##   godot --headless --fixed-fps 60 --path . --script res://tests/perch_test.gd
## A pack of three round a rock 3 m high with four boulders in the land about; the hero shoots whoever
## can be seen within 40 m every 1.2 s for 40 s, then steps down. And once on open ground, never on a rock.

const PACKS := [[&"rimefang_wolf", &"rimefang_wolf", &"rimefang_wolf"], [&"thornback_boar", &"stonehorn_ram", &"briar_hound"],
	[&"hollow_stalker", &"drift_lynx", &"revenant"]]
const BACK := 5.0      # s until the first is there again

class Field extends Node3D:
	func spawn_position() -> Vector3:
		return Vector3.ZERO

var world: Field
var fails := 0


func _initialize() -> void:
	_go.call_deferred()


func ok(good: bool, what: String) -> void:
	fails += int(not good)
	print("%s %s" % ["ok  " if good else "FAIL", what])


func _go() -> void:
	await process_frame
	SaveGame.new_game("metal", "male", "T")
	PlayerData.started = false
	PlayerData.ensure_started()
	world = Field.new()
	root.add_child(world)
	current_scene = world
	for pack: Array in PACKS:
		for high: float in [3.0, 0.0]:
			await _siege(pack, high)
	print("RESULT %d failed" % fails)
	OS.kill(OS.get_process_id())


func _rock(at: Vector3, size: Vector3, on: Node3D) -> void:
	var c := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	c.shape = b
	c.position = at + Vector3(0, size.y * 0.5, 0)
	on.add_child(c)


func _siege(pack: Array, high: float) -> void:
	var land := StaticBody3D.new()
	var flat := CollisionShape3D.new()
	flat.shape = WorldBoundaryShape3D.new()
	land.add_child(flat)
	if high > 0.0:
		_rock(Vector3.ZERO, Vector3(3, high, 3), land)
	for i in 4:
		_rock(Vector3(17, 0, 0).rotated(Vector3.UP, 0.6 + i * TAU / 4.0), Vector3(3, 3, 3), land)
	world.add_child(land)
	var hero: CharacterBody3D = load("res://scenes/characters/adventurer.tscn").instantiate()
	hero.class_id = "metal"
	hero.sex = "male"
	var pc := Node.new()
	pc.name = "PlayerController"
	hero.add_child(pc)
	hero.position = Vector3(0, high + 0.1, 0)
	world.add_child(hero)
	var health: Node = Combat.health_of(hero)
	health.max_health = 1e6
	health.health = 1e6
	var ms: Array[Mob] = []
	for i in pack.size():
		var m := Mob.create(pack[i], 1)
		m.position = Vector3(i * 2.0 - 2.0, 0.2, 13)
		m.home = m.position
		m.ground_height = func(_x: float, _z: float) -> float: return 0.0
		world.add_child(m)
		m.max_health = 1e6
		m.health = 1e6
		ms.append(m)
	await physics_frame
	var shots := 0
	var struck := 0
	var from_middle := 0
	var near := 0
	var hits := 0
	var was: float = health.health
	for t in 60 * 40:
		if t % 72 == 0:
			for m in ms:
				shots += 1
				# from the edge on the animal's side: anyone shooting down steps up to it
				var d := m.global_position - hero.global_position
				d.y = 0.0
				d *= 1.6 / maxf(maxf(absf(d.x), absf(d.z)), 0.1)
				var eye := hero.global_position + Vector3(0, 1.5, 0)
				from_middle += int(not m._shielded(m, eye) and _flat_far(m, hero) < 40.0)
				if t == 0 or not m._shielded(m, eye + d) and _flat_far(m, hero) < 40.0:
					struck += 1
					m.take_damage(20.0, hero, {"type": &"pierce", "projectile": true})
		await physics_frame
		hits += int(health.health < was - 0.5)
		was = health.health
		for m in ms:
			near += int(_flat_far(m, hero) < 8.0)
	var share := near / (60.0 * 40 * ms.size())
	var name := ", ".join(pack.map(func(s: StringName) -> String: return String(s)))
	if high > 0.0:
		# Without hiding all 102 find them; with it 46 to 71 over 24 sieges.
		ok(share < 0.4 and struck <= shots * 0.75, "%s: near the rock %.0f %% of the time, %d of %d arrows find them (%d from the middle of the rock)" % [name, share * 100, struck, shots, from_middle])
		ok(ms.all(func(m: Mob) -> bool: return m.health < m.max_health), "no wound closes meanwhile")
		hero.global_position = Vector3(0, 0.1, 4)
		var took := 0.0
		var back := {}
		while took < 9.0 and back.size() < ms.size():
			await physics_frame
			took += 1.0 / 60.0
			for m in ms:
				if not back.has(m) and _flat_far(m, hero) < 6.0:
					back[m] = snappedf(took, 0.1)
		ok(back.size() == ms.size() and float(back.values()[0]) <= BACK, "all back once the hero is down: after %s s" % [back.values()])
	else:
		ok(share > 0.8 and hits > 5, "%s on open ground: near %.0f %% of the time, %d hits" % [name, share * 100, hits])
	for ch in world.get_children():
		ch.queue_free()
	await process_frame
	await process_frame


func _flat_far(a: Node3D, b: Node3D) -> float:
	return Vector2(a.global_position.x - b.global_position.x, a.global_position.z - b.global_position.z).length()
