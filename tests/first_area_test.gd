extends SceneTree
## Can a brand-new character survive the first area?
##   godot --headless --fixed-fps 60 --path . --script res://tests/first_area_test.gd [-- --fights] [-- --land]
## --fights  a level 1 stand-in with the starter kit against every START_MOBS
##           kind, alone and in twos (win rate, health left, blows to die)
## --land    the real first area: what the spawner puts there for level 1,
##           and that killing it levels you up on the spot
## No option runs both.

const ADV := "res://scenes/characters/adventurer.tscn"
const TRIES := 6
const LAND_SECONDS := 20.0
var fails := 0


func _initialize() -> void:
	_run.call_deferred()


func ok(v: bool, what: String) -> void:
	print(("ok    " if v else "FAIL  ") + what)
	if not v:
		fails += 1


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var all := not ("--fights" in args or "--land" in args)
	PlayerData.ensure_started()
	PlayerData._start_fresh(0)
	if all or "--fights" in args:
		await _fights()
	if all or "--land" in args:
		await _land()
	print("first_area_test: %d failed" % fails)
	OS.kill(OS.get_process_id())   # a normal quit hangs in the cloud


# ---------------------------------------------------------------------- fights

func _fights() -> void:
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(400, 1, 400)
	shape.shape = box
	shape.position.y = -0.5
	ground.add_child(shape)
	world.add_child(ground)
	var weapon: StringName = PlayerData.equipment.get("main_hand", &"skinning_knife")
	print("starter weapon: %s" % weapon)
	for id: StringName in EconomyBalance.START_MOBS:
		for n in [1, EconomyBalance.START_PACK_MAX]:
			var wins := 0
			var left := 0.0
			var time := 0.0
			for i in TRIES:
				var r := await _fight(world, id, n, weapon)
				wins += 1 if r.won else 0
				left += r.left
				time += r.t
			print("%-12s x%d  wins %d/%d  health left %3.0f%%  %4.1f s" % [id, n, wins, TRIES, 100.0 * left / TRIES, time / TRIES])
			ok(wins >= (TRIES - 1 if n == 1 else ceili(TRIES * 0.5)), "a new character can beat %d %s" % [n, id])


func _fight(world: Node3D, id: StringName, n: int, weapon: StringName) -> Dictionary:
	var a: Adventurer = load(ADV).instantiate()
	a.class_id = "shadow"
	a.sex = "male"
	world.add_child(a)
	a.global_position = Vector3(0, 0.1, 0)
	var npc := a.get_node_or_null("NpcBrain")
	if npc:
		npc.set_physics_process(false)
		npc.set_process(false)
	Combat.combatant_of(a).equip(ItemCatalog.weapon_data(weapon))
	var brain := a.get_node("NpcCombatBrain") as NpcCombatBrain
	brain.style = "brawler"
	brain.courage = 1.0
	brain.honor = 1.0
	var mobs: Array = []
	for i in n:
		var m := Mob.create(id, 1)
		var hover: float = float(m_def(id).get("hover", 0.0))
		m.position = Vector3(i * 2.5, 0.4 + hover, -10)
		m.ground_height = func(_x: float, _z: float) -> float: return 0.0
		m.home = m.position
		world.add_child(m)
		mobs.append(m)
	await physics_frame
	for m in mobs:
		m.target = a
		m._set_state(Mob.State.CHASE)
	var t := 0.0
	while t < 90.0 and not Combat.is_dead(a):
		var alive := mobs.filter(func(m) -> bool: return is_instance_valid(m) and not m.is_dead())
		if alive.is_empty():
			break
		if brain.mode != NpcCombatBrain.Mode.FIGHT or not alive.has(brain.target):
			brain._fight(alive[0])
		await physics_frame
		t += 1.0 / Engine.physics_ticks_per_second
	var h := Combat.health_of(a)
	var out := {"won": not h.dead and t < 90.0, "left": h.ratio(), "t": t}
	for c in world.get_children():
		if not c is StaticBody3D:
			c.queue_free()
	await process_frame
	await process_frame
	return out


func m_def(id: StringName) -> Dictionary:
	return MobCatalog.MOBS[id]


# ------------------------------------------------------------------------ land

func _land() -> void:
	PlayerData._start_fresh(0)
	ok(PlayerData.level == 1, "starts at level 1")
	BeyondTravel.pending_spawn = GateLocks.FIRST_GATE
	var scene: Node3D = load(BeyondTravel.BEYOND_SCENE).instantiate()
	root.add_child(scene)
	current_scene = scene
	while not scene.ready_to_play:
		await process_frame
	scene.player.set_physics_process(false)
	Combat.health_of(scene.player).invulnerable = true
	var spawner := scene.get_node("Mobs") as MobSpawner
	var t := 0.0
	while t < LAND_SECONDS:
		await physics_frame
		t += 1.0 / Engine.physics_ticks_per_second
	var here := Vector2(scene.player.global_position.x, scene.player.global_position.z)
	ok(EconomyBalance.start_distance(here) < EconomyBalance.START_RADIUS * 0.5, "the first gate comes out well inside the first area (%.0f m off)" % EconomyBalance.start_distance(here))
	var near: Array = []
	for m: Mob in spawner.all_mobs():
		if m.is_boss:
			continue
		var xz := Vector2(m.home.x, m.home.z)
		var d := EconomyBalance.start_distance(xz)
		print("  %-22s level %d  %-10s %4.0f m from the gate, %4.0f hp" % [m.mob_id, m.level, m.elite, d, m.max_health])
		if d < EconomyBalance.START_RADIUS:
			near.append(m)
			ok(EconomyBalance.START_MOBS.has(m.mob_id) and m.level <= 2 and m.elite == "", "%s is a fair first foe" % m.mob_id)
	ok(near.size() >= 6, "enough to fight near the first gate (%d)" % near.size())
	var kills := 0
	for m: Mob in near:
		if PlayerData.level > 1:
			break
		Combat.deal_damage(scene.player, m, 9999.0, {"type": "slash", "true_damage": true})
		kills += 1
		await physics_frame
	ok(PlayerData.level >= 2, "level 2 after %d kills, still beyond the Wall" % kills)
