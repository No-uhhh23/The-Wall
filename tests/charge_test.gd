extends SceneTree
## A charge, a pounce or a dive hurts where the beast arrives, not where it sets off (Mob._rush_meets),
## and one volley of bombs is not three full blows. Headless, about a minute:
##   godot --headless --fixed-fps 60 --path . --script res://tests/charge_test.gd [-- --only=ram,wolf]
## For every blow that rushes: someone who stands still is hit from both ends of its range, with the
## beast's reach no more than half a metre short of them; someone who walks aside as it sets off is not.

const SHORT := 0.5       # m
const WALK := 5.5        # m/s, a run without a roll
const VOLLEY := 1.7      # bombs' worth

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
	world.add_child(ground)
	var only := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=")
	var rushes := 0
	for id: StringName in MobCatalog.MOBS:
		if only != "" and not Array(only.split(",")).any(func(s: String) -> bool: return s in String(id)):
			continue
		for blow in await _blows_of(id):
			rushes += 1
			await _try(id, blow)
	if only == "" or "crawler" in only:
		await _bombs()
	print("RESULT %d rushes, %d failed" % [rushes, fails])
	OS.kill(OS.get_process_id())


func _blows_of(id: StringName) -> Array:
	var m := _beast(id, 5.0)
	await physics_frame
	var ids := (m.def.attacks as Array).filter(func(a: Dictionary) -> bool: return m._rushes(a)).map(func(a: Dictionary) -> String: return a.id)
	await _clear()
	return ids


func _beast(id: StringName, off: float) -> Mob:
	var m := Mob.create(id, 1)
	m.position = Vector3(0, 0.3, -off)
	world.add_child(m)
	m.ground_height = func(_x: float, _z: float) -> float: return 0.0
	m.global_position = Vector3(0, float(m.def.get("hover", 3.0)) if m.flying else 0.3, -off)
	m.home = m.global_position
	m.rotation.y = PI
	return m


func _hero() -> CharacterBody3D:
	var a: CharacterBody3D = load("res://scenes/characters/adventurer.tscn").instantiate()
	a.class_id = "metal"
	a.sex = "male"
	var pc := Node.new()      # stands in for the player's own controls
	pc.name = "PlayerController"
	a.add_child(pc)
	world.add_child(a)
	return a


func _clear() -> void:
	for ch in world.get_children():
		if not ch is StaticBody3D:
			ch.queue_free()
	await process_frame
	await process_frame


func _try(id: StringName, blow: String) -> void:
	var said := []
	var bad := false
	for aside in [false, true]:
		for part in [0.95, 0.5]:
			var hero := _hero()
			var m := _beast(id, 5.0)
			await physics_frame
			var a := m._attack_by_id(blow)
			var off := lerpf(float(a.get("min_range", 0.0)), float(a.range), part) + m.collision_size().x * 0.5
			m.global_position.z = -off
			m.home = m.global_position
			m.target = hero
			m._start_attack(a)
			a = m._attack
			var health: Node = Combat.health_of(hero)
			var was: float = health.health
			var hurt := INF
			var took := 0.0
			while took < 4.0 and String(m._attack.get("id", "")) == blow:
				if aside and m._attack_struck:
					hero.global_position.x += WALK / 60.0
				await physics_frame
				took += 1.0 / 60.0
				if health.health < was - 0.5:
					hurt = Vector2(m.global_position.x - hero.global_position.x, m.global_position.z - hero.global_position.z).length() - m._ahead(blow) - Mob.CHEST
					break
			# From close by, or before a broad beast, there is no time to walk aside: that is what a roll is for.
			var late: bool = aside and float(a.get("way", 0.0)) * WALK < float(a.get("beside", 0.0)) + 0.3
			if aside and hurt < INF and not late or not aside and (hurt == INF or hurt > SHORT):
				bad = true
			said.append("%s %.1f m: %s" % ["aside" if aside else "still", off, "hit %.2f m short, %.2f s" % [hurt, took] if hurt < INF else "no hit"])
			await _clear()
	fails += int(bad)
	print("%s %s %s: %s" % ["FAIL" if bad else "ok  ", id, blow, "; ".join(said)])


## One bomb's burst against three at the same spot in the same moment.
func _bombs() -> void:
	var lost := []
	for n in [1, 3]:
		var hero := _hero()
		var m := _beast(&"vent_crawler", 9.0)
		m.ai_enabled = false
		await physics_frame
		var health: Node = Combat.health_of(hero)
		var was: float = health.health
		var struck := {}
		for i in n:
			m.burn_ground(hero.global_position, MobProjectile.BOMB_WIDE, 6.0, {}, struck)
		for i in 300:
			await physics_frame
		lost.append(was - health.health)
		await _clear()
	var ok: bool = lost[0] > 0.0 and lost[1] <= lost[0] * VOLLEY + 0.1
	fails += int(not ok)
	print("%s vent_crawler: one bomb %.1f, three %.1f" % ["ok  " if ok else "FAIL", lost[0], lost[1]])
