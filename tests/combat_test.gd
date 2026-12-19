extends SceneTree
## Headless combat rules test: melee, outpost peace, duels and yielding,
## block, parry, dodge, crossbow, bow, staff, death and loot, grudge duel,
## and a duck-typed monster. Prints PASS/FAIL per check.
## Run: godot --headless --path . --script res://tests/combat_test.gd

const ADV := "res://scenes/characters/adventurer.tscn"
const PLAYER := "res://scenes/characters/player.tscn"

var world: Node3D
var fails := 0


func _initialize() -> void:
	await process_frame
	world = Node3D.new()
	root.add_child(world)
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(200, 1, 200)
	shape.shape = box
	shape.position.y = -0.5
	floor_body.add_child(shape)
	world.add_child(floor_body)
	await _run()
	print("\n%s (%d failed)" % ["ALL PASSED" if fails == 0 else "SOME FAILED", fails])
	quit(1 if fails else 0)


func check(name: String, ok: bool, extra: String = "") -> void:
	print(("PASS  " if ok else "FAIL  ") + name + ("  " + extra if extra != "" else ""))
	if not ok:
		fails += 1


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func spawn(name: String, pos: Vector3, kind: String = "sword", scene: String = ADV) -> Adventurer:
	var a: Adventurer = load(scene).instantiate()
	a.display_name = name
	a.class_id = "metal"
	a.sex = "male"
	world.add_child(a)
	a.global_position = pos
	var brain := a.get_node_or_null("NpcCombatBrain")
	if brain:
		brain.set_physics_process(false)
	var pin := a.get_node_or_null("PlayerCombatInput")
	if pin:
		pin.set_physics_process(false)
		pin.set_process_unhandled_input(false)
	var pc := a.get_node_or_null("PlayerController")
	if pc:
		pc.set_physics_process(false)
	Combat.combatant_of(a).equip(WeaponData.make(kind))
	return a


func face(a: Node3D, b: Node3D) -> void:
	var d := b.global_position - a.global_position
	a.rotation.y = atan2(-d.x, -d.z)


func hp(a: Node) -> float:
	return Combat.health_of(a).health


func reset(nodes: Array) -> void:
	for n in nodes:
		var h := Combat.health_of(n)
		h.revive(1.0)
		var c := Combat.combatant_of(n)
		c.stamina = c.max_stamina
		c.mana = c.max_mana
		c.poise = c.max_poise
		c.want_block = false
		c._set_state(Combatant.State.IDLE)
	await frames(30)


func _run() -> void:
	var a := spawn("Aldra", Vector3(0, 0.1, 0))
	var b := spawn("Bram", Vector3(0, 0.1, -1.4))
	await frames(10)
	face(a, b)
	face(b, a)
	var ca := Combat.combatant_of(a)
	var cb := Combat.combatant_of(b)

	# 1. Plain melee beyond the wall.
	var before := hp(b)
	ca.want_light = true
	await frames(40)
	check("sword light hit lands beyond the wall", hp(b) < before, "%.1f -> %.1f" % [before, hp(b)])

	# 2. Outpost peace.
	await reset([a, b])
	a.in_safe_zone = true
	b.in_safe_zone = true
	before = hp(b)
	ca.want_light = true
	await frames(40)
	check("no damage inside the outpost", is_equal_approx(hp(b), before))

	# 3. Duel inside the outpost, loser yields at 1 HP.
	var why := Combat.challenge(a, b)
	check("challenge offered", why == "", why)
	var d := Combat.answer(a, b, true)
	check("duel started", not d.is_empty() and Combat.are_dueling(a, b))
	await frames(int(Combatant.DUEL_COUNTDOWN_MSEC * 0.06) + 2)   # "En garde ... Fight!"
	before = hp(b)
	ca.want_light = true
	await frames(40)
	check("duel hits land in the outpost", hp(b) < before)
	var ended := [null]
	Combat.events.duel_ended.connect(func(w, _l, _d): ended[0] = w, CONNECT_ONE_SHOT)
	Combat.health_of(b).health = 5.0
	Combat.health_of(b).regen_per_second = 0.0
	for i in 4:
		ca.want_heavy = true
		await frames(60)
		if ended[0]:
			break
	check("duel loser yields alive", ended[0] == a and hp(b) >= 1.0 and not Combat.is_dead(b), "winner=%s hp=%.1f" % [Combat.display_name_of(ended[0]), hp(b)])
	check("duel over", not Combat.are_dueling(a, b))
	await frames(180)
	a.in_safe_zone = false
	b.in_safe_zone = false

	# 4. Block reduces, parry negates and staggers.
	await reset([a, b])
	face(a, b)
	face(b, a)
	cb.want_block = true
	await frames(30)
	before = hp(b)
	ca.want_light = true
	await frames(40)
	var blocked := before - hp(b)
	check("block reduces damage", blocked > 0.0 and blocked < ca.weapon.damage * 0.7, "took %.1f of %.1f" % [blocked, ca.weapon.damage])
	cb.want_block = false
	await reset([a, b])
	face(a, b)
	face(b, a)
	ca.want_light = true
	var windup: float = CombatMoves.light_combo("sword")[0].windup / ca.weapon.attack_speed
	await frames(int(windup * 60.0) - 4)
	cb.want_block = true
	await frames(30)
	check("parry negates and staggers the attacker", is_equal_approx(hp(b), Combat.health_of(b).max_health) and ca.state == Combatant.State.STAGGER, "state=%d" % ca.state)
	cb.want_block = false

	# 5. Dodge i-frames.
	await reset([a, b])
	face(a, b)
	face(b, a)
	ca.want_light = true
	await frames(int(windup * 60.0) - 2)
	cb.want_dodge = true
	await frames(30)
	check("dodge through the swing", is_equal_approx(hp(b), Combat.health_of(b).max_health))

	# 6. Crossbow at range.
	await reset([a, b])
	b.global_position = Vector3(0, 0.1, -12)
	await frames(5)
	face(a, b)
	ca.equip(WeaponData.make("crossbow"))
	ca.aim_point = b.global_position + Vector3(0, 1.1, 0)
	before = hp(b)
	ca.want_light = true
	await frames(40)
	check("crossbow bolt hits at 12 m", hp(b) < before, "%.1f -> %.1f" % [before, hp(b)])
	check("crossbow reloads", ca.state == Combatant.State.RELOAD or not ca.loaded)
	await frames(90)
	check("crossbow loaded again", ca.loaded)

	# 7. Bow: hold to draw, release to loose.
	await reset([a, b])
	ca.equip(WeaponData.make("bow"))
	ca.aim_point = b.global_position + Vector3(0, 1.1, 0)
	before = hp(b)
	ca.hold_attack = true
	await frames(5)
	check("bow draws while held", ca.state == Combatant.State.DRAW)
	await frames(55)
	ca.hold_attack = false
	await frames(40)
	check("bow arrow hits", hp(b) < before, "%.1f -> %.1f" % [before, hp(b)])

	# 8. Staff bolt and nova, wand lance.
	await reset([a, b])
	ca.equip(WeaponData.make("staff"))
	ca.aim_point = b.global_position + Vector3(0, 1.1, 0)
	before = hp(b)
	var mana_before := ca.mana
	ca.want_light = true
	await frames(70)
	check("staff bolt hits and costs mana", hp(b) < before and ca.mana < mana_before, "%.1f -> %.1f" % [before, hp(b)])
	b.global_position = Vector3(0, 0.1, -3)
	await reset([a, b])
	before = hp(b)
	ca.want_heavy = true
	await frames(60)
	check("staff nova hits around", hp(b) < before)
	await reset([a, b])
	b.global_position = Vector3(0, 0.1, -10)
	await frames(3)
	ca.equip(WeaponData.make("wand"))
	ca.aim_point = b.global_position + Vector3(0, 1.1, 0)
	before = hp(b)
	ca.want_heavy = true
	await frames(60)
	check("wand lance hits", hp(b) < before)

	# 9. Every melee kind swings and hits.
	b.global_position = Vector3(0, 0.1, -1.4)
	await frames(3)
	face(a, b)
	for kind in ["fists", "dagger", "sword", "greatsword", "axe", "hammer", "mace", "spear"]:
		await reset([a, b])
		a.global_position = Vector3(0, 0.1, 0)
		b.global_position = Vector3(0, 0.1, -1.3)
		await frames(3)
		face(a, b)
		ca.equip(WeaponData.make(kind))
		before = hp(b)
		ca.want_light = true
		await frames(60)
		var l := before - hp(b)
		await reset([a, b])
		a.global_position = Vector3(0, 0.1, 0)
		b.global_position = Vector3(0, 0.1, -1.3)
		await frames(3)
		face(a, b)
		before = hp(b)
		ca.want_heavy = true
		await frames(90)
		var h := before - hp(b)
		check("%s light and heavy hit" % kind, l > 0.0 and h > l, "light %.1f heavy %.1f" % [l, h])

	# 10. Death beyond the wall drops the pack; the killer loots it -> grudge.
	a.queue_free()
	b.queue_free()
	await frames(5)
	var you := spawn("You", Vector3(0, 0.1, 0), "sword", PLAYER)
	var rival := spawn("Garrow", Vector3(0, 0.1, -1.4), "greatsword")
	await frames(10)
	PlayerData.bag.clear()
	PlayerData.add_item(&"cinder_ore", 2)
	PlayerData.gold = 42
	var rb: NpcCombatBrain = rival.get_node("NpcCombatBrain")
	rb.aggression = 1.0
	rb.set_physics_process(true)
	Combat.health_of(you).health = 3.0
	Combat.health_of(you).regen_per_second = 0.0
	face(rival, you)
	var cr := Combat.combatant_of(rival)
	var dropped := [false]
	Combat.events.loot_dropped.connect(func(_b): dropped[0] = true, CONNECT_ONE_SHOT)
	cr.want_light = true
	await frames(60)
	check("player dies beyond the wall", Combat.is_dead(you))
	check("a pack was dropped", dropped[0])
	check("player bag and purse are emptied", PlayerData.bag.is_empty() and PlayerData.gold == 0)
	for i in 240:
		await physics_frame
		if get_nodes_in_group("loot_bags").is_empty():
			break
	check("killer loots the pack", get_nodes_in_group("loot_bags").is_empty() and cr.pack.gold == 42)
	check("grudge recorded against the looter", not Combat.grudge_against("Garrow").is_empty())
	check("grudge listed in the menus", PlayerData.grudges.size() > 0 and PlayerData.grudges[0].get("killer") == "Garrow")
	check("rival loot uses real item ids", PlayerData.item(StringName(str(Combat.random_loot().id))).get("description", "") != "Unknown item.")

	# 11. Back at the outpost: challenge the looter and win the pack back.
	Combat.health_of(you).revive(1.0)
	you.global_position = Vector3(0, 0.1, 0)
	rival.global_position = Vector3(0, 0.1, -1.4)
	you.in_safe_zone = true
	rival.in_safe_zone = true
	rb.aggression = 0.0
	rb._calm()
	await frames(10)
	face(you, rival)
	var reclaim := not Combat.grudge_against("Garrow").is_empty()
	why = Combat.challenge(you, rival, reclaim)
	check("reclaim challenge offered", why == "", why)
	for i in 120:
		await physics_frame
		if Combat.are_dueling(you, rival):
			break
	check("looter accepts the reclaim duel", Combat.are_dueling(you, rival))
	rb.set_physics_process(false)
	Combat.health_of(rival).health = 4.0
	Combat.health_of(rival).regen_per_second = 0.0
	var cy := Combat.combatant_of(you)
	for i in 6:
		face(you, rival)
		cy.want_light = true
		await frames(40)
		if not Combat.are_dueling(you, rival):
			break
	check("reclaim duel won", not Combat.are_dueling(you, rival) and not Combat.is_dead(rival))
	check("pack returned", PlayerData.gold == 42 and PlayerData.count_of(&"cinder_ore") == 2, "gold %d ore %d" % [PlayerData.gold, PlayerData.count_of(&"cinder_ore")])
	check("grudge shown as won in the menus", PlayerData.grudges.size() > 0 and PlayerData.grudges[0].get("state") == "won")
	check("grudge settled", Combat.grudge_against("Garrow").is_empty())

	# 12. A duck-typed monster (mobs thread interface).
	you.in_safe_zone = false
	var mob := FakeMob.new()
	world.add_child(mob)
	mob.global_position = Vector3(0, 0.1, -1.4)
	await frames(5)
	await reset([you])
	face(you, mob)
	cy.equip(WeaponData.make("sword"))
	cy.want_light = true
	await frames(40)
	check("player hits a monster through take_damage", mob.health < mob.max_health, "%.1f" % mob.health)
	before = hp(you)
	var dealt := Combat.deal_damage(mob, you, 10.0, {"type": "slash"})
	check("monster hurts player beyond the wall", dealt > 0.0 and hp(you) < before)
	you.in_safe_zone = true
	check("monster can't hurt player in the outpost", Combat.deal_damage(mob, you, 10.0, {}) == 0.0)
	var other := FakeMob.new()
	world.add_child(other)
	check("monsters don't hurt each other", Combat.deal_damage(mob, other, 10.0, {}) == 0.0)


class FakeMob:
	extends CharacterBody3D
	var max_health := 50.0
	var health := 50.0
	var faction := "monster"
	func _ready() -> void:
		add_to_group("damageable")
		add_to_group("mobs")
	func take_damage(amount: float, _source: Node = null, _info: Dictionary = {}) -> void:
		health -= amount
	func is_dead() -> bool:
		return health <= 0.0
