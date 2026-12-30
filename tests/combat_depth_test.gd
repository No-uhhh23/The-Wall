extends SceneTree
## Headless test of the combat depth layer (CombatDepth): weak points,
## flanking, parry -> Exposed -> riposte, monster stance breaks, perfect dodge
## focus, feints, the duel countdown, monster attack telegraphs, NPC fighting
## styles (duelists parry), and mercy (beg, spare, ransom).
## Run: godot --headless --fixed-fps 60 --path . --script res://tests/combat_depth_test.gd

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
	box.size = Vector3(300, 1, 300)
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


func spawn(name: String, pos: Vector3, kind: String = "sword", scene: String = ADV, think := false) -> Adventurer:
	var a: Adventurer = load(scene).instantiate()
	a.display_name = name
	a.class_id = "metal"
	a.sex = "male"
	world.add_child(a)
	a.global_position = pos
	var brain := a.get_node_or_null("NpcCombatBrain")
	if brain and not think:
		brain.set_physics_process(false)
	var pin := a.get_node_or_null("PlayerCombatInput")
	if pin:
		pin.set_physics_process(false)
		pin.set_process_unhandled_input(false)
	var pc := a.get_node_or_null("PlayerController")
	if pc:
		pc.set_physics_process(false)
	var nb := a.get_node_or_null("NpcBrain")
	if nb:
		nb.set_physics_process(false)
	Combat.combatant_of(a).equip(WeaponData.make(kind))
	return a


func spawn_mob(id: StringName, pos: Vector3, ai := false) -> Mob:
	var m := Mob.create(id, 1)
	m.position = pos
	m.home = pos
	world.add_child(m)
	m.ai_enabled = ai
	return m


func face(a: Node3D, b: Node3D) -> void:
	var d := b.global_position - a.global_position
	a.rotation.y = atan2(-d.x, -d.z)


func hp(a: Node) -> float:
	var h := Combat.health_of(a)
	return h.health if h else float(a.get("health"))


func clear() -> void:
	for c in world.get_children():
		if not (c is StaticBody3D):
			c.queue_free()
	Combat.duels.clear()
	Combat.offers.clear()
	await frames(2)


func _run() -> void:
	await frames(2)

	# 1. Weak points: a Rimeclaw (frost beast) takes extra fire, little frost.
	var a := spawn("Hunter", Vector3(0, 0.1, 0), "sword")
	var m := spawn_mob(&"rimeclaw", Vector3(0, 0.1, -3))
	await frames(2)
	var res := {}
	for t in ["slash", "fire", "frost"]:
		m.health = m.max_health
		m._poise = 999.0
		var info := {"type": t, "true_damage": false}
		Combat.deal_damage(a, m, 10.0, info)
		res[t] = m.max_health - m.health
	check("weak point: fire hurts a rimeclaw x1.5", absf(res.fire / res.slash - 1.5) < 0.05, str(res))
	check("resistance: frost barely bites a rimeclaw (x0.6)", absf(res.frost / res.slash - 0.6) < 0.05, str(res))
	check("unknown monsters get region weaknesses", CombatDepth._region_affinity({"biomes": [2]}, true)[0].has("fire") \
		and CombatDepth._region_affinity({"biomes": [2]}, true)[0].has("pierce"))
	SaveGame.extra.erase("bestiary")
	CombatDepth.learn(m, "fire", 1.5)
	CombatDepth.learn(m, "frost", 0.6)
	check("bestiary line", CombatDepth.known_line(m) == "Weak: Fire   Resists: Frost", CombatDepth.known_line(m))
	await clear()

	# 2. Flanking: from behind does +30%.
	a = spawn("Attacker", Vector3(0, 0.1, 0))
	var b := spawn("Target", Vector3(0, 0.1, -2))
	await frames(2)
	face(b, a)   # b looks at a: a is in front
	var i1 := {"type": "slash"}
	var front := Combat.deal_damage(a, b, 10.0, i1)
	Combat.health_of(b).revive(1.0)
	b.rotation.y += PI   # b turns its back
	var i2 := {"type": "slash"}
	var back := Combat.deal_damage(a, b, 10.0, i2)
	check("flank hit does more than a front hit", back > front * 1.2 and i2.get("flank", false), "%.1f vs %.1f" % [back, front])
	await clear()

	# 3. Parry leaves the attacker Exposed; the next hit is a riposte.
	a = spawn("Swinger", Vector3(0, 0.1, 0))
	b = spawn("Parrier", Vector3(0, 0.1, -1.6))
	await frames(2)
	face(a, b)
	face(b, a)
	var bc := Combat.combatant_of(b)
	bc.want_block = true
	await frames(2)
	var pinfo := {"type": "slash"}
	Combat.deal_damage(a, b, 10.0, pinfo)
	check("block in time parries", pinfo.get("parried", false))
	check("parried attacker is Exposed", CombatDepth.is_exposed(a))
	check("exposed mark shows", a.get_node_or_null("ExposedMark") != null)
	bc.want_block = false
	await frames(2)
	var before := hp(a)
	var rinfo := {"type": "slash"}
	var dealt := Combat.deal_damage(b, a, 10.0, rinfo)
	Combat.health_of(a).revive(1.0)
	var plain := Combat.deal_damage(b, a, 10.0, {"type": "slash"})
	check("riposte doubles the hit", rinfo.get("riposte", false) and dealt >= plain * 1.95, "%.1f vs %.1f" % [dealt, plain])
	check("riposte spends the opening", not CombatDepth.is_exposed(a))
	await clear()

	# 4. Breaking a monster's stance exposes it.
	a = spawn("Breaker", Vector3(0, 0.1, 0), "hammer")
	m = spawn_mob(&"thornback_boar", Vector3(0, 0.1, -2.5))
	await frames(2)
	var hits := 0
	while not CombatDepth.is_exposed(m) and hits < 10 and not m.is_dead():
		Combat.deal_damage(a, m, 4.0, {"type": "blunt", "poise": 12.0})
		hits += 1
	check("monster stance breaks into Exposed", CombatDepth.is_exposed(m), "%d hits" % hits)
	check("stance bar reads full again after the break", CombatDepth.stance_ratio(m) > 0.9)
	var mh := m.health
	var minfo := {"type": "slash"}
	Combat.deal_damage(a, m, 5.0, minfo)
	check("riposte on an exposed monster (x2)", minfo.get("riposte", false) and mh - m.health >= 9.5, "%.1f" % (mh - m.health))
	# A parried monster is exposed too.
	m._attack = {}
	await frames(1)
	var pc_ := spawn("Guard", Vector3(1.5, 0.1, -1.0))
	face(pc_, m)
	Combat.combatant_of(pc_).want_block = true
	await frames(2)
	var minf := {"type": "slash", "knockback": Vector3.ZERO}
	m.deal_damage_to(pc_, 10.0, minf)
	check("parried monster is Exposed", minf.get("parried", false) and CombatDepth.is_exposed(m))
	await clear()

	# 5. Perfect dodge -> focus -> the next hit is stronger.
	a = spawn("Roller", Vector3(0, 0.1, 0))
	b = spawn("Striker", Vector3(0, 0.1, -2))
	await frames(2)
	var ac := Combat.combatant_of(a)
	ac.want_dodge = true
	await frames(3)   # 0.05 s into the roll
	var dinfo := {"type": "slash"}
	Combat.deal_damage(b, a, 10.0, dinfo)
	check("early dodge is perfect", dinfo.get("dodged", false) and dinfo.get("perfect_dodge", false))
	check("perfect dodge grants focus", CombatDepth.has_focus(a))
	await frames(30)
	face(b, a)
	face(a, b)
	var finfo := {"type": "slash"}
	var fd := Combat.deal_damage(a, b, 10.0, finfo)
	Combat.health_of(b).revive(1.0)
	var unf := Combat.deal_damage(a, b, 10.0, {"type": "slash"})
	check("focused hit is stronger (x1.3)", finfo.get("focused", false) and fd > unf * 1.25, "%.1f vs %.1f" % [fd, unf])
	ac.want_dodge = true
	await frames(15)  # late in the roll
	var late := {"type": "slash"}
	Combat.deal_damage(b, a, 10.0, late)
	check("late dodge is not perfect", late.get("dodged", false) and not late.get("perfect_dodge", false), str(late))
	await clear()

	# 6. Feint: block pressed during a heavy windup cancels it.
	a = spawn("Feinter", Vector3(0, 0.1, 0), "greatsword")
	await frames(2)
	ac = Combat.combatant_of(a)
	var st0 := ac.stamina
	ac.want_heavy = true
	await frames(5)
	check("heavy winds up", ac.is_winding_up())
	ac.want_block = true
	await frames(2)
	check("feint cancels the heavy", not ac.is_winding_up() and ac.state != Combatant.State.ATTACK, "state %d" % ac.state)
	check("feint costs stamina", ac.stamina < st0)
	ac.want_block = false
	# Holding block before swinging is not a feint.
	await frames(30)
	ac.want_block = true
	await frames(2)
	ac.want_heavy = true
	await frames(10)
	check("held block doesn't feint a fresh heavy", ac.state == Combatant.State.ATTACK, "state %d" % ac.state)
	ac.want_block = false
	await clear()

	# 7. Duel countdown holds blows.
	a = spawn("Duelist A", Vector3(0, 0.1, 0))
	b = spawn("Duelist B", Vector3(0, 0.1, -2))
	a.in_safe_zone = true
	b.in_safe_zone = true
	await frames(2)
	Combat.start_duel(a, b)
	ac = Combat.combatant_of(a)
	ac.want_light = true
	await frames(3)
	check("no swings during the duel countdown", ac.state != Combatant.State.ATTACK)
	await frames(int(Combatant.DUEL_COUNTDOWN_MSEC / 1000.0 * 60.0) + 5)
	ac.want_light = true
	await frames(3)
	check("swings after the countdown", ac.state == Combatant.State.ATTACK)
	Combat.end_duel(Combat.duel_of(a), a, b)
	await clear()

	# 8. Telegraphs: a monster's windup paints the ground, gone after.
	var you := spawn("You", Vector3(0, 0.1, 0), "sword", PLAYER)
	await frames(2)
	var tele := you.find_child("MobTelegraphs", true, false) as MobTelegraphs
	check("player has a telegraph painter", tele != null)
	m = spawn_mob(&"slag_golem", Vector3(0, 0.1, -4))
	await frames(2)
	m.target = you
	var slam: Dictionary = {}
	for at in m.def.attacks:
		if at.kind == "slam":
			slam = at
	if slam.is_empty():
		slam = m.def.attacks[0]
	m._start_attack(slam)
	await frames(3)
	check("windup shows a telegraph", tele != null and tele.live_count() == 1)
	var decals := 0
	for c in world.get_children():
		if c is Decal:
			decals += 1
	check("telegraph is a ground decal (rim + fill)", decals == 2, str(decals))
	m.ai_enabled = true
	await frames(int((float(slam.windup) + float(slam.strike) + float(slam.hold) + float(slam.recover)) * 60.0) + 30)
	var left := 0
	for c in world.get_children():
		if c is Decal:
			left += 1
	check("telegraph clears after the blow", left == 0 and tele.live_count() == 0, "%d decals, %d live" % [left, tele.live_count()])
	# Perilous attacks are crimson.
	var peril := {"kind": "melee", "unblockable": true, "range": 2.0, "arc": 90.0, "windup": 0.6}
	check("unblockable reads crimson", tele._kind_color(peril) == MobTelegraphs.COL_PERIL)
	# And told apart without their colours: the line, and the "!" that stays until the blow.
	check("three kinds, three lines", [MobTelegraphs._line_of({"kind": "melee"}), MobTelegraphs._line_of({"kind": "slam"}), MobTelegraphs._line_of(peril)]
			== [MobTelegraphs.Line.PLAIN, MobTelegraphs.Line.DOUBLE, MobTelegraphs.Line.BARBED])
	var warned := slam.duplicate()
	warned["unblockable"] = true
	warned["windup"] = 2.0
	m.ai_enabled = false
	m._start_attack(warned)
	var marked := func() -> bool: return m.find_children("*", "Label3D", true, false).any(func(l: Label3D) -> bool: return l.text == "!")
	await frames(100)
	check("the ! stands until the blow", marked.call())
	m.ai_enabled = true
	await frames(60)
	check("and goes with it", not marked.call())
	await clear()

	# 9. Styles from who people are.
	var sera := spawn("Seraphine Duval", Vector3(0, 0.1, 0), "sword")
	sera.set_meta("people_key", "seraphine")
	var sb := sera.get_node("NpcCombatBrain") as NpcCombatBrain
	sb.style = ""
	sb._pick_style()
	check("Seraphine fights as a duelist", sb.style == "duelist", sb.style)
	var archer := spawn("Rival archer", Vector3(3, 0.1, 0), "bow")
	var ab := archer.get_node("NpcCombatBrain") as NpcCombatBrain
	ab.style = ""
	ab._pick_style()
	check("bow rivals are marksmen", ab.style == "marksman", ab.style)
	await clear()

	# 10. A duelist reads heavy windups and parries.
	a = spawn("Brute", Vector3(0, 0.1, 0), "hammer")
	b = spawn("Fencer", Vector3(0, 0.1, -1.8), "sword", ADV, true)
	await frames(2)
	var fb := b.get_node("NpcCombatBrain") as NpcCombatBrain
	fb.style = "duelist"
	fb._fight(a)
	var parries := [0]
	ac = Combat.combatant_of(a)
	var counter := func(att: Node, tgt: Node, _amt: float, inf: Dictionary) -> void:
		if att == a and tgt == b and inf.get("parried", false):
			parries[0] += 1
	Combat.events.hit_landed.connect(counter)
	for k in 24:   # a matter of odds: enough tries to judge them by
		Combat.health_of(a).revive(1.0)
		Combat.health_of(b).revive(1.0)
		a.global_position = b.global_position + CombatDepth.facing_of(b) * 1.6
		face(a, b)
		ac.stamina = ac.max_stamina
		ac.lock_target = b
		ac.want_heavy = true
		if parries[0] >= 3:
			break
		await frames(110)
	Combat.events.hit_landed.disconnect(counter)
	check("duelist parries some heavy blows", parries[0] >= 3, "%d of 24" % parries[0])
	await clear()

	# 11. Mercy: a beaten rival begs; Y spares them for a ransom.
	you = spawn("You", Vector3(0, 0.1, 0), "sword", PLAYER)
	var rival := spawn("Rival Bram", Vector3(0, 0.1, -2.5), "sword", ADV, true)
	await frames(2)
	var rb := rival.get_node("NpcCombatBrain") as NpcCombatBrain
	rb.style = "brawler"
	rb.courage = 0.5
	rb.honor = 0.8
	var rc := Combat.combatant_of(rival)
	rc.pack = {"items": [{"id": "relic_shard", "count": 1, "name": "Relic shard", "value": 30}], "gold": 40}
	rb._fight(you)
	Combat.health_of(rival).health = Combat.health_of(rival).max_health * 0.2
	await frames(4)
	check("beaten rival begs", rb.is_begging() and rc.begging and rc.state == Combatant.State.YIELD, "mode %d" % rb.mode)
	await frames(200)
	check("still begging, doesn't heal up", rb.is_begging() and Combat.health_of(rival).ratio() < 0.3)
	var gold0 := PlayerData.gold
	var pin := you.get_node("PlayerCombatInput") as PlayerCombatInput
	pin._spare_nearest()
	check("spared rival pays a ransom", PlayerData.gold == gold0 + 20 and rc.pack.items.is_empty(), "gold %d -> %d" % [gold0, PlayerData.gold])
	check("spared rival leaves", rb.mode == NpcCombatBrain.Mode.FLEE and not rc.begging)
	rb._fight(you)
	check("spared rival won't fight you again", rb.mode != NpcCombatBrain.Mode.FIGHT)
	# A begging rival can still be cut down.
	var rival2 := spawn("Rival Cass", Vector3(4, 0.1, -2.5), "sword", ADV, true)
	await frames(2)
	var rb2 := rival2.get_node("NpcCombatBrain") as NpcCombatBrain
	rb2.courage = 0.5
	rb2.honor = 0.8
	rb2._fight(you)
	Combat.health_of(rival2).health = 5.0
	await frames(4)
	var kinfo := {"type": "slash"}
	Combat.deal_damage(you, rival2, 20.0, kinfo)
	check("begging rival can be finished", Combat.is_dead(rival2) and kinfo.get("killed", false))
	# The faint-hearted run instead.
	var rival3 := spawn("Rival Pip", Vector3(-4, 0.1, -2.5), "sword", ADV, true)
	await frames(2)
	var rb3 := rival3.get_node("NpcCombatBrain") as NpcCombatBrain
	rb3.courage = 0.1
	rb3._fight(you)
	Combat.health_of(rival3).health = 5.0
	await frames(4)
	check("coward flees", rb3.mode == NpcCombatBrain.Mode.FLEE)
	await clear()
