extends SceneTree
## Combat playtest: simulated fights, end to end, no rendering.
##   godot --headless --fixed-fps 60 --path . --script res://tests/combat_playtest.gd [-- options]
## Options:
##   --mobs        every monster and boss against a sword, a maul and a bow
##   --weapons     every weapon type against a mid monster and against an armed rival
##   --pvp         rivals with every weapon kind against each other, duels, loot and grudge
##   --duels=<n>   n fights each of three weapon pairs: wins, length, rolls (to compare two versions; not in the full run)
##   --only=<id>   only these mob ids, comma separated (with --mobs)
##   --with=<type> only these weapon types, comma separated (with --mobs)
##   --runs=<n>    each of those fights n times, and the means (with --mobs)
##   --lives=<n>   bosses: how many lives' worth of health the stand-in has (6); a lot of them lets every fight run to its end
##   --style=<s>   fighting style for the stand-ins (NpcCombatBrain.STYLES; default brawler)
## No option runs all three. Each fight is a simulated adventurer (NpcCombatBrain)
## against a real Mob or Adventurer. It prints one line per fight (winner, time,
## hits, damage per second, stuck time) and FLAG lines for anything that looks
## broken (no hits landed, a fight that never ends, someone frozen, errors).

const ADV := "res://scenes/characters/adventurer.tscn"
const FIGHT_SECONDS := 75.0

var world: Node3D
var flags: Array[String] = []
var rows: Array[String] = []
var _hits := {}       # attacker -> {count, dmg, zero}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var all := not ("--mobs" in args or "--weapons" in args or "--pvp" in args)
	var only := ""
	for a in args:
		if a.begins_with("--only="):
			only = a.substr(7)
	_make_world()
	Combat.events.hit_landed.connect(_on_hit)
	for a in args:
		if a.begins_with("--duels="):
			all = false
			await _many_duels(int(a.substr(8)))
	if all or "--mobs" in args:
		await _mob_matrix(only)
	if all or "--weapons" in args:
		await _weapon_matrix()
	if all or "--pvp" in args:
		await _pvp()
	print("\n==== RESULTS")
	for r in rows:
		print(r)
	print("\n==== FLAGS (%d)" % flags.size())
	for f in flags:
		print("FLAG  " + f)
	quit(0)


func _make_world() -> void:
	world = Node3D.new()
	world.name = "Arena"
	root.add_child(world)
	current_scene = world
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(400, 1, 400)
	shape.shape = box
	shape.position.y = -0.5
	floor_body.add_child(shape)
	world.add_child(floor_body)


func _on_hit(attacker: Node, _target: Node, amount: float, info: Dictionary) -> void:
	var k: int = attacker.get_instance_id() if is_instance_valid(attacker) else 0
	var e: Dictionary = _hits.get(k, {"count": 0, "dmg": 0.0, "zero": 0, "blocked": 0, "parried": 0, "dodged": 0})
	if amount > 0.0:
		e.count += 1
		e.dmg += amount
	else:
		e.zero += 1
	for key in ["blocked", "parried", "dodged"]:
		if info.get(key, false):
			e[key] += 1
	_hits[k] = e


func _stats(n: Object) -> Dictionary:
	return _hits.get(n.get_instance_id(), {"count": 0, "dmg": 0.0, "zero": 0, "blocked": 0, "parried": 0, "dodged": 0})


# --- spawning -------------------------------------------------------------

func spawn_adv(nm: String, pos: Vector3, weapon_id: String, cls := "metal") -> Adventurer:
	var a: Adventurer = load(ADV).instantiate()
	a.display_name = nm
	a.class_id = cls
	a.sex = "male"
	world.add_child(a)
	a.global_position = pos
	var npc := a.get_node_or_null("NpcBrain")
	if npc:
		npc.set_physics_process(false)
		npc.set_process(false)
	var c := Combat.combatant_of(a)
	var wd: WeaponData = ItemCatalog.weapon_data(StringName(weapon_id)) if ItemCatalog.has_item(StringName(weapon_id)) else WeaponData.make(weapon_id)
	c.equip(wd)
	# Fighting style (CombatDepth): fixed so runs compare; --style=name to try one.
	var b := a.get_node_or_null("NpcCombatBrain") as NpcCombatBrain
	if b:
		b.style = "brawler"
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--style="):
				b.style = arg.substr(8)
		b.courage = 1.0
		b.honor = 1.0
	return a


func brain_of(a: Node) -> NpcCombatBrain:
	return a.get_node_or_null("NpcCombatBrain") as NpcCombatBrain


func weapon_for(item_type: String) -> String:
	var best := ""
	var best_tier := 99
	for id in ItemCatalog.all_ids():
		var it := ItemCatalog.get_item(StringName(id))
		if it.get("kind", "") != "weapon" or it.get("weapon_type", "") != item_type:
			continue
		# A mid-tier one: closest to tier 2.
		var t := absi(int(it.get("tier", 1)) - 2)
		if t < best_tier:
			best_tier = t
			best = id
	return best


func clear_world() -> void:
	for c in world.get_children():
		if c is StaticBody3D:
			continue
		c.queue_free()
	Combat.duels.clear()
	Combat.offers.clear()
	_hits.clear()
	await process_frame
	await process_frame


# --- one fight --------------------------------------------------------------

## Runs until one side is dead (or yields), or time runs out.
## Returns {winner, t, stuck_a, stuck_b}.
func fight(a: Node3D, b: Node3D, max_t: float = FIGHT_SECONDS) -> Dictionary:
	var t := 0.0
	var dt := 1.0 / Engine.physics_ticks_per_second
	var still := {a: 0.0, b: 0.0}
	var worst := {a: 0.0, b: 0.0}
	var last_pos := {a: a.global_position, b: b.global_position}
	var hp_last := {a: _hp(a), b: _hp(b)}
	var no_progress := 0.0
	var ends := [false]   # lambdas capture locals by value: use an array
	var ended := func(_w, _l, _d) -> void: ends[0] = true
	Combat.events.duel_ended.connect(ended)
	while t < max_t:
		await physics_frame
		t += dt
		if not is_instance_valid(a) or not is_instance_valid(b):
			break
		if Combat.is_dead(a) or Combat.is_dead(b) or ends[0]:
			break
		for n in [a, b]:
			var moved: float = (n.global_position - last_pos[n]).length()
			last_pos[n] = n.global_position
			still[n] = still[n] + dt if moved < 0.0005 and _idle(n) else 0.0
			worst[n] = maxf(worst[n], still[n])
			if n.global_position.y < -20.0:
				flags.append("%s fell through the floor" % Combat.display_name_of(n))
				t = max_t
		var ha := _hp(a)
		var hb := _hp(b)
		if ha < hp_last[a] - 0.01 or hb < hp_last[b] - 0.01:
			no_progress = 0.0
		else:
			no_progress += dt
		hp_last[a] = ha
		hp_last[b] = hb
		if no_progress > 25.0:
			break
	Combat.events.duel_ended.disconnect(ended)
	var yielded: bool = ends[0]
	var winner: Node = null
	if is_instance_valid(a) and is_instance_valid(b):
		if Combat.is_dead(b) or (yielded and _hp(b) <= 1.01):
			winner = a
		elif Combat.is_dead(a) or (yielded and _hp(a) <= 1.01):
			winner = b
	return {"winner": winner, "t": t, "stuck_a": worst[a], "stuck_b": worst[b], "stall": no_progress > 25.0}


func _hp(n: Node) -> float:
	if not is_instance_valid(n):
		return 0.0
	var h := Combat.health_of(n)
	if h:
		return h.health
	return float(n.get("health")) if n.get("health") != null else 0.0


func _max_hp(n: Node) -> float:
	var h := Combat.health_of(n)
	if h:
		return h.max_health
	return float(n.get("max_health")) if n.get("max_health") != null else 1.0


func _idle(n: Node) -> bool:
	var c := Combat.combatant_of(n)
	if c:
		return c.state == Combatant.State.IDLE
	return "state" in n and n.state in [Mob.State.CHASE, Mob.State.ALERT]


# --- matrices -----------------------------------------------------------------

func _mob_matrix(only: String) -> void:
	print("\n==== MOBS vs player stand-ins")
	var weapons: Array = ["longsword", "maul", "bow", "staff"]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--with="):
			weapons = Array(a.substr(7).split(","))
	for mid in MobCatalog.ids():
		if only != "" and not (String(mid) in only.split(",")):
			continue
		for wt in weapons:
			var sum := [0.0, 0.0, 0]
			var runs := int(_opt("runs", 1.0))
			for i in runs:
				seed(i + 1)
				var r := await _mob_fight(mid, weapon_for(wt), wt)
				sum = [sum[0] + r.t, sum[1] + r.taken, sum[2] + int(r.won)]
			if runs > 1:
				rows.append("%-16s %-10s MEAN of %d: %5.1f s, %.0f hurt taken, won %d" % [mid, wt, runs, sum[0] / runs, sum[1] / runs, sum[2]])


func _opt(key: String, other: float) -> float:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % key):
			return float(a.get_slice("=", 1))
	return other


func _mob_fight(mid: StringName, weapon_id: String, label: String) -> Dictionary:
	await clear_world()
	var p := spawn_adv("Tester", Vector3(0, 0.1, 0), weapon_id)
	var m := Mob.create(mid, 1)
	m.position = Vector3(0, 0.5, -10.0 - float(MobCatalog.get_def(mid).get("size", 1.0)) * 1.5)
	m.home = m.position
	world.add_child(m)
	if m.is_boss:
		# Bosses are group content: give the tester a few lives' worth of health.
		var h := Combat.health_of(p)
		h.max_health *= _opt("lives", 6.0)
		h.health = h.max_health
	await physics_frame
	brain_of(p)._fight(m)
	var r := await fight(p, m, 240.0 if m.is_boss else FIGHT_SECONDS)
	var ps := _stats(p)
	var ms := _stats(m)
	var who := "player" if r.winner == p else ("mob" if r.winner == m else "none")
	var dps: float = ps.dmg / maxf(r.t, 0.1)
	rows.append("%-16s %-10s win=%-6s t=%5.1fs  p.hits=%3d p.dps=%5.1f  m.hits=%3d m.dmg=%6.1f  p.hp=%3.0f%% m.hp=%3.0f%%  blk=%d par=%d dodge=%d  stuck p/m=%.1f/%.1f" % [
		mid, label, who, r.t, ps.count, dps, ms.count, ms.dmg,
		100.0 * _hp(p) / _max_hp(p), 100.0 * _hp(m) / _max_hp(m),
		ms.blocked, ms.parried, ms.dodged, r.stuck_a, r.stuck_b])
	if ps.count == 0:
		flags.append("%s vs %s: player never landed a hit (%d whiffs refused/0)" % [label, mid, ps.zero])
	if ms.count == 0 and ms.zero == 0 and who != "player":
		flags.append("%s vs %s: mob never attacked" % [label, mid])
	if who == "none":
		flags.append("%s vs %s: no result after %.0fs%s" % [label, mid, r.t, " (no damage for 25 s)" if r.stall else ""])
	if r.stuck_a > 6.0:
		flags.append("%s vs %s: player frozen %.1fs" % [label, mid, r.stuck_a])
	if who == "player" and m.is_dead():
		# Loot from the kill.
		var bags := get_nodes_in_group("loot_bags")
		if bags.is_empty() and not m.def.get("loot", []).is_empty():
			pass   # loot is random; summarised in _loot_check
	return {"t": r.t, "taken": float(ms.dmg), "won": who == "player"}


func _weapon_matrix() -> void:
	print("\n==== EVERY WEAPON TYPE")
	var types: Array = []
	for id in ItemCatalog.all_ids():
		var it := ItemCatalog.get_item(StringName(id))
		if it.get("kind", "") == "weapon" and not types.has(it.get("weapon_type", "")) and it.get("weapon_type", "") != "shield":
			types.append(it.get("weapon_type", ""))
	types.sort()
	for wt in types:
		var wid := weapon_for(wt)
		await _mob_fight(&"stonehorn_ram", wid, wt)
		await _mob_fight(&"rimeclaw", wid, wt)
		await _rival_fight(wid, weapon_for("longsword"), wt, "longsword")


func _rival_fight(wa: String, wb: String, la: String, lb: String) -> void:
	await clear_world()
	var a := spawn_adv("Tester", Vector3(0, 0.1, 0), wa, "metal")
	var b := spawn_adv("Rival", Vector3(0, 0.1, -9), wb, "metal")
	await physics_frame
	brain_of(a)._fight(b)
	brain_of(b)._fight(a)
	var r := await fight(a, b)
	var sa := _stats(a)
	var sb := _stats(b)
	var who := "A" if r.winner == a else ("B" if r.winner == b else "none")
	rows.append("PVP %-11s vs %-11s win=%-4s t=%5.1fs  A hits=%3d dps=%5.1f blk/par/dodge by B=%d/%d/%d  B hits=%3d dps=%5.1f  stuck=%.1f/%.1f" % [
		la, lb, who, r.t, sa.count, sa.dmg / maxf(r.t, 0.1), sa.blocked, sa.parried, sa.dodged,
		sb.count, sb.dmg / maxf(r.t, 0.1), r.stuck_a, r.stuck_b])
	if sa.count == 0:
		flags.append("PvP %s vs %s: %s never landed a hit (%d blocked/zero)" % [la, lb, la, sa.zero])
	if who == "none":
		flags.append("PvP %s vs %s: no result after %.0fs" % [la, lb, r.t])


## The same three pairs over and over, for changes to stamina, rolls and blows.
func _many_duels(n: int) -> void:
	for pair: Array in [["longsword", "axe"], ["dagger", "maul"], ["spear", "mace"]]:
		var wins := 0
		var times: Array[float] = []
		var rolls := [0]
		for i in n:
			await clear_world()
			seed(i)
			var a := spawn_adv("A", Vector3(0, 0.1, 0), weapon_for(pair[0]))
			var b := spawn_adv("B", Vector3(0, 0.1, -4), weapon_for(pair[1]))
			await physics_frame
			for x: Node in [a, b]:
				Combat.combatant_of(x).state_changed.connect(func(st: int) -> void: rolls[0] += int(st == Combatant.State.DODGE))
			brain_of(a)._fight(b)
			brain_of(b)._fight(a)
			var r := await fight(a, b, 60.0)
			wins += int(r.winner == a)
			times.append(r.t)
		var mean: float = times.reduce(func(x: float, y: float) -> float: return x + y, 0.0) / n
		var spread := sqrt(times.reduce(func(x: float, y: float) -> float: return x + (y - mean) * (y - mean), 0.0) / n)
		rows.append("%s against %s: wins %d of %d, %.1f s (spread %.1f), %.1f rolls a fight" % [pair[0], pair[1], wins, n, mean, spread, rolls[0] / float(n)])


func _pvp() -> void:
	print("\n==== PVP, DUELS, LOOT, GRUDGES")
	var kinds := ["dagger", "longsword", "greatsword", "axe", "maul", "mace", "spear", "bow", "crossbow", "staff", "wand"]
	for k in kinds:
		await _rival_fight(weapon_for(k), weapon_for(k), k, k + "(mirror)")
	# Duel in the outpost: non-lethal, loser yields at 1 HP.
	await clear_world()
	var a := spawn_adv("Tester", Vector3(0, 0.1, 0), weapon_for("longsword"))
	var b := spawn_adv("Duelist", Vector3(0, 0.1, -4), weapon_for("axe"))
	a.in_safe_zone = true
	b.in_safe_zone = true
	await physics_frame
	var err := Combat.challenge(a, b)
	var st := [false]
	var on_start := func(_d) -> void: st[0] = true
	Combat.events.duel_started.connect(on_start)
	var waited := 0.0
	while not st[0] and waited < 25.0 and Combat.pending_offer_for(b):
		await physics_frame
		waited += 1.0 / 60.0
	Combat.events.duel_started.disconnect(on_start)
	var started: bool = st[0]
	if not started:
		# 35% decline: force the duel so the rest can be tested.
		Combat.start_duel(a, b)
	brain_of(a)._fight(b)
	var r := await fight(a, b, 90.0)
	var someone_dead := Combat.is_dead(a) or Combat.is_dead(b)
	rows.append("DUEL offer='%s' accepted=%s winner=%s t=%.1fs a.hp=%.0f b.hp=%.0f dead=%s" % [
		err, started, Combat.display_name_of(r.winner), r.t, _hp(a), _hp(b), someone_dead])
	if someone_dead:
		flags.append("Duel in the outpost killed someone")
	if r.winner == null:
		flags.append("Duel never finished (%.0fs)" % r.t)
	await process_frame
	if not Combat.duels.is_empty():
		flags.append("Duel still listed after it ended")
	# After the duel both should be peaceful again and unable to hurt each other.
	for i in 200:
		await physics_frame
	var hpa := _hp(a)
	var hpb := _hp(b)
	for i in 120:
		await physics_frame
	if _hp(a) < hpa - 0.1 or _hp(b) < hpb - 0.1:
		flags.append("Fighting continued in the outpost after the duel ended")
	rows.append("AFTER DUEL a.state=%d b.state=%d a.mode=%d b.mode=%d hp %.0f/%.0f" % [
		Combat.combatant_of(a).state, Combat.combatant_of(b).state, brain_of(a).mode, brain_of(b).mode, _hp(a), _hp(b)])

	# Mob kill drops loot.
	await clear_world()
	var p := spawn_adv("Tester", Vector3(0, 0.1, 0), weapon_for("greatsword"))
	var drops := 0
	var kills := 0
	var ke := [0]
	var on_kill := func(v, _k) -> void:
		if v is Mob:
			ke[0] += 1
	Combat.events.killed.connect(on_kill)
	for i in 12:
		var m := Mob.create(&"mossling", 1)
		m.position = Vector3(0, 0.5, -2.0)
		world.add_child(m)
		await physics_frame
		Combat.deal_damage(p, m, 9999.0, {"type": "slash"})
		if m.is_dead():
			kills += 1
		await physics_frame
	Combat.events.killed.disconnect(on_kill)
	var killed_events: int = ke[0]
	drops = get_nodes_in_group("loot_bags").size()
	rows.append("MOB LOOT kills=%d killed_events=%d bags=%d" % [kills, killed_events, drops])
	if killed_events < kills:
		flags.append("Killing a monster doesn't fire Combat.events.killed (%d/%d)" % [killed_events, kills])
	if drops == 0:
		flags.append("Monsters never drop loot (12 mossling kills, 0 bags)")
