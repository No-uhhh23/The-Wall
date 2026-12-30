class_name SkillCaster
extends Node
## The local player's class abilities and skill triggers. SkillRuntime adds
## it to the player's body (child "SkillCaster") the first time stats apply.
##
##   Keys 1-4      use the abilities on the bar (PlayerData.ability_slots)
##   Cooldowns, mana/stamina costs, Shadowtide charges, Heart of the Wild
##   Heals over time, lingering zones (Worldbloom, Wyrm's Wrath, Tidal Step)
##   The crossing: XP earned beyond the Wall is carried home; dying there
##   loses half; coming home alive banks it with a 25% bonus.
##   Level-up banners, PvP and duel XP, Hoard Instinct gold and Scavenger drops.

const SLOT_ACTIONS := ["skill_1", "skill_2", "skill_3", "skill_4"]
const SLOT_KEYS := [KEY_1, KEY_2, KEY_3, KEY_4]

var body: CharacterBody3D
var combatant: Combatant
var bar: SkillBar
## skill id -> msec when it's ready again (charges: Array of msec)
var ready_at: Dictionary = {}
var _casts := 0
var _hot: Array = []     # [{per_sec, left}]
var _tick_t := 0.0
var _slick_hit: Dictionary = {}


func _enter_tree() -> void:
	for i in SLOT_ACTIONS.size():
		var a: String = SLOT_ACTIONS[i]
		if not InputMap.has_action(a):
			InputMap.add_action(a)
			var ek := InputEventKey.new()
			ek.physical_keycode = SLOT_KEYS[i]
			InputMap.action_add_event(a, ek)


func _ready() -> void:
	body = get_parent() as CharacterBody3D
	combatant = Combat.combatant_of(body)
	SkillRuntime.set_player(body)
	SpellArt.warm(body)
	var scene := get_tree().current_scene
	var is_beyond := scene != null and scene.has_method("spawn_position")
	var fell: bool = SkillRuntime.state.get("fell", false)
	SkillRuntime.on_arrive(is_beyond)
	bar = SkillBar.new()
	bar.name = "SkillBar"
	bar.caster = self
	add_child(bar)
	var first := FirstPower.new()
	first.caster = self
	add_child(first)
	if is_beyond:
		var carry := CarryHome.new()
		carry.caster = self
		add_child(carry)
	Combat.health_of(body).died.connect(_on_died)
	Combat.events.killed.connect(_on_killed)
	Combat.events.duel_ended.connect(_on_duel_ended)
	Combat.events.loot_dropped.connect(_on_loot_dropped)
	PlayerData.notifier.changed.connect(_on_data_changed)
	if combatant:
		combatant.struck.connect(_on_struck)
		combatant.state_changed.connect(_on_state_changed)
	if not is_beyond and PlayerData.carried_xp > 0:
		_homecoming.call_deferred(fell)


func _exit_tree() -> void:
	for s in [Combat.events.killed, Combat.events.duel_ended, Combat.events.loot_dropped, PlayerData.notifier.changed]:
		for c in s.get_connections():
			if c.callable.get_object() == self:
				s.disconnect(c.callable)


func _homecoming(fell: bool) -> void:
	await preload("res://scripts/ui/loading/load_pace.gd").lifted()   # not behind the loading screen
	if not is_inside_tree():
		return
	await get_tree().create_timer(1.6, false).timeout
	if not is_inside_tree():
		return
	var lvl := PlayerData.level
	var mult := 1.0 if fell else SkillRuntime.HOMECOMING_BONUS
	var amt := PlayerData.bank_carried(mult)
	if fell:
		bar.banner("What you remember", "+%d experience made it home" % amt)
	else:
		bar.banner("Home alive", "+%d experience  ·  25%% homecoming bonus" % amt, "home")
	if PlayerData.level > lvl:
		_level_up_fx()


# --- input ------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED or event.is_echo():
		return
	for i in SLOT_ACTIONS.size():
		if event.is_action_pressed(SLOT_ACTIONS[i]):
			if StringName(PlayerData.ability_slots[i]) != &"":
				# The practice-weapon keys share 1-4: the ability wins when one is set.
				get_viewport().set_input_as_handled()
				use_slot(i)
			return


## Tries the ability on slot `i` (0..3). Returns true if it went off.
func use_slot(i: int) -> bool:
	if i < 0 or i >= PlayerData.ability_slots.size():
		return false
	var id := StringName(PlayerData.ability_slots[i])
	if id == &"":
		return false
	return use_skill(id)


func use_skill(id: StringName) -> bool:
	var n := SkillTreeData.get_node_info(id)
	if n.is_empty() or not n.has("ability") or PlayerData.rank_of(id) <= 0:
		return false
	if combatant == null or combatant.state in [Combatant.State.DEAD, Combatant.State.YIELD, Combatant.State.STAGGER, Combatant.State.DODGE]:
		return false
	if combatant.sip and combatant.sip.busy():      # the hands are full; after the swallow they are free
		if combatant.sip.before_swallow():
			bar.deny(id, "")
			return false
		combatant.sip.put_away()
	var ab: Dictionary = n.ability
	var left := cooldown_left(id)
	if left > 0.0:
		bar.deny(id, "%.0f s" % ceilf(left))
		return false
	var cost := cost_of(id)
	var res: String = ab.get("res", "mana")
	var have := combatant.mana if res == "mana" else combatant.stamina
	if have < cost:
		bar.deny(id, "Not enough " + res)
		Notices.quick("Not enough %s." % res)
		return false
	var boost := 1.0
	var free := false
	if SkillRuntime.has(&"life_heart_wild") and (_casts + 1) % 4 == 0:
		boost = 1.4
		free = true
	if SkillAbilities.too_high(self, String(ab.id)):
		bar.deny(id, "Too high")
		Notices.quick("Too high up.")
		return false
	if not SkillAbilities.cast(self, String(ab.id), boost):
		if String(ab.id) in ["veilstep", "quicksilver_charge"]:
			bar.deny(id, "No room")
			Notices.quick("No room to land.")
		return false
	_casts += 1
	if not free:
		if res == "mana":
			combatant.mana -= cost
		else:
			combatant.stamina -= cost
	else:
		Combat.events.notice.emit("Heart of the Wild.")
	_start_cooldown(id, float(ab.cd))
	if randf() < SkillRuntime.total("ability_echo"):
		reset_cooldown(id)
		Combat.events.notice.emit("The echo answers.")
	combatant._last_action_msec = Combat.now_msec()
	bar.flash(id)
	Tips.mark("do_" + id)
	return true


func cost_of(id: StringName) -> float:
	var n := SkillTreeData.get_node_info(id)
	if n.is_empty() or not n.has("ability"):
		return 0.0
	var m := 1.0 + SkillRuntime.total("ability_cost_pct")
	if SkillRuntime.has(&"shadow_eclipse_heart") and combatant and combatant.mana > combatant.max_mana * 0.5:
		m -= 0.15
	return float(n.ability.cost) * clampf(m, 0.2, 2.0)


func cooldown_of(id: StringName) -> float:
	var n := SkillTreeData.get_node_info(id)
	if n.is_empty() or not n.has("ability"):
		return 0.0
	var ab: Dictionary = n.ability
	var cd := float(ab.cd) * (1.0 + SkillRuntime.total("cd_pct")) + SkillRuntime.total("cd_" + String(ab.id))
	return maxf(cd, 1.0)


func _charges(id: StringName) -> int:
	return 2 if id == &"shadow_veilstep" and SkillRuntime.has(&"shadow_shadowtide") else 1


func _start_cooldown(id: StringName, _base: float) -> void:
	var cd_ms := int(cooldown_of(id) * 1000.0)
	var now := Combat.now_msec()
	var list: Array = ready_at.get(id, [])
	list = list.filter(func(t): return int(t) > now)
	list.append(now + cd_ms if list.is_empty() else int(list.max()) + cd_ms)
	ready_at[id] = list


## Seconds until the skill can be used (0 = ready).
func cooldown_left(id: StringName) -> float:
	var now := Combat.now_msec()
	var list: Array = (ready_at.get(id, []) as Array).filter(func(t): return int(t) > now)
	ready_at[id] = list
	if list.size() < _charges(id):
		return 0.0
	return (int(list.min()) - now) / 1000.0


## 0..1 of the cooldown still to run, for the bar.
func cooldown_ratio(id: StringName) -> float:
	var left := cooldown_left(id)
	return clampf(left / maxf(cooldown_of(id), 0.01), 0.0, 1.0)


func charges_ready(id: StringName) -> int:
	var now := Combat.now_msec()
	var list: Array = (ready_at.get(id, []) as Array).filter(func(t): return int(t) > now)
	return maxi(_charges(id) - list.size(), 0)


func reset_cooldown(id: StringName) -> void:
	ready_at.erase(id)


func reduce_cooldowns(seconds: float) -> void:
	var ms := int(seconds * 1000.0)
	for k in ready_at:
		ready_at[k] = (ready_at[k] as Array).map(func(t): return int(t) - ms)


# --- helpers for SkillAbilities ---------------------------------------------------------

func power() -> float:
	return SkillRuntime.ability_power(combatant)


## Flat direction toward what you aim at (lock-on, crosshair) or forward.
func aim_dir() -> Vector3:
	var target := Vector3.INF
	if combatant.lock_target and is_instance_valid(combatant.lock_target):
		target = combatant.lock_target.global_position
	elif combatant.aim_point != Vector3.INF:
		target = combatant.aim_point
	var d := Vector3.ZERO
	if target != Vector3.INF:
		d = target - body.global_position
		d.y = 0.0
	if d.length() < 0.5:
		var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
		d = -cam.global_basis.z if cam else combatant.forward()
		d.y = 0.0
	return d.normalized() if d.length() > 0.01 else combatant.forward()


func aim_distance() -> float:
	if combatant.lock_target and is_instance_valid(combatant.lock_target):
		return body.global_position.distance_to(combatant.lock_target.global_position)
	if combatant.aim_point != Vector3.INF:
		return body.global_position.distance_to(combatant.aim_point)
	return 10.0


## Where you're running, else where you aim (dashes, blinks, leaps).
func move_or_aim_dir() -> Vector3:
	var mi = body.get("move_intent")
	if mi is Vector3 and (mi as Vector3).length() > 0.3:
		var d: Vector3 = mi
		d.y = 0.0
		return d.normalized()
	return aim_dir()


## Holds a casting pose for a moment (only from a standstill or guard).
func pose(name: String, seconds: float) -> void:
	if combatant == null or not (combatant.state in [Combatant.State.IDLE, Combatant.State.BLOCK, Combatant.State.READY]):
		return
	var dir := aim_dir()
	body.rotation.y = atan2(-dir.x, -dir.z)
	combatant._t = seconds
	combatant._push = Vector3.ZERO
	combatant._push_w = 0.0
	combatant._set_state(Combatant.State.STAGGER)
	combatant._set_pose(CombatMoves.pose(name), 34.0)


func shake(amount: float) -> void:
	var pci := body.get_node_or_null("PlayerCombatInput")
	if pci and "_shake" in pci:
		pci._shake = maxf(float(pci._shake), amount)


## Heals `total` over `seconds`.
func heal_over_time(total: float, seconds: float) -> void:
	_hot.append({"per_sec": total / maxf(seconds, 0.1), "left": seconds})


## Calls fn(i) every `interval` seconds for `duration` (i = 0, 1, ...).
func zone(_center: Vector3, duration: float, interval: float, fn: Callable, immediate := false) -> void:
	var count := int(floor(duration / interval + 0.001))
	for i in count:
		var delay := interval * (i if immediate else i + 1)
		if delay <= 0.0:
			fn.call(i)
			continue
		get_tree().create_timer(delay, false).timeout.connect(_zone_tick.bind(weakref(self), fn, i))


static func _zone_tick(ref: WeakRef, fn: Callable, i: int) -> void:
	var sc = ref.get_ref()
	if sc is SkillCaster and (sc as SkillCaster).is_inside_tree() and not Combat.is_dead((sc as SkillCaster).body) and fn.is_valid():
		fn.call(i)


## Grows the look (Argent Colossus) and shrinks it back.
func grow(factor: float, seconds: float) -> void:
	var look = body.get("look")
	if not (look is Node3D):
		return
	var l := look as Node3D
	var tw := l.create_tween()
	tw.tween_property(l, "scale", Vector3.ONE * factor, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(seconds)
	tw.tween_property(l, "scale", Vector3.ONE, 0.4)


## The Unlit: monsters lose you for a few seconds; next strike crits.
func go_unseen(seconds: float) -> void:
	SkillRuntime.state["unlit_crit"] = true
	body.remove_from_group("players")
	for m in get_tree().get_nodes_in_group("mobs"):
		if m.get("target") == body:
			m.set("target", null)
	SkillFx.aura(body, SkillFx.VOID, seconds, 0.75, false)
	get_tree().create_timer(seconds, false).timeout.connect(_seen_again.bind(weakref(body)))


static func _seen_again(ref: WeakRef) -> void:
	var b = ref.get_ref()
	if b is Node and not (b as Node).is_in_group("players"):
		(b as Node).add_to_group("players")


static func is_friend(n: Node) -> bool:
	var nm := Combat.display_name_of(n)
	for f in PlayerData.friends:
		if f is Dictionary and str(f.get("name", "")) == nm:
			return true
	return false


# --- the loop ---------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if combatant == null:
		return
	SkillRuntime.expire_buffs()
	var h := combatant.health
	if h.dead:
		_hot.clear()
		return
	for e in _hot.duplicate():
		var dt := minf(delta, float(e.left))
		h.heal(float(e.per_sec) * dt, false)
		e.left = float(e.left) - delta
		if float(e.left) <= 0.0:
			_hot.erase(e)
	_tick_t += delta
	if _tick_t >= 0.5:
		_tick_t = 0.0
		if SkillRuntime.has(&"life_photosynthesis") and not WorldTime.is_night():
			h.heal(1.5, false)


func _on_state_changed(s: int) -> void:
	if s == Combatant.State.DODGE:
		SkillRuntime.state["dodged_at"] = Combat.now_msec()
	if s == Combatant.State.DODGE and SkillRuntime.has(&"water_tidal_step"):
		var at := body.global_position
		SkillFx.disc(body, at, 1.8, SkillFx.WATER, 3.0, 0.4)
		_slick_hit.clear()
		zone(at, 3.0, 0.25, func(_i: int) -> void:
			for n in SkillAbilities.near(self, at, 1.8):
				if not _slick_hit.has(n):
					_slick_hit[n] = true
					SkillAbilities.hold(n, 1.0)
					SkillFx.particles(SkillFx._parent(body), (n as Node3D).global_position + Vector3(0, 0.3, 0), SkillFx.WATER, 14, 0.5, 2.5), true)


func _on_struck(move: Dictionary) -> void:
	if SkillRuntime.buff_active("argent_colossus") and move.get("heavy", false):
		SkillAbilities.colossus_shock(self)


func _on_died(_killer: Node) -> void:
	_hot.clear()
	if SkillRuntime.beyond and PlayerData.carried_xp > 0:
		var lost := SkillRuntime.on_fell_beyond()
		Combat.events.notice.emit("Half of what you learned out here is lost with you (%d XP)." % lost)


func _on_killed(victim: Node, killer: Node) -> void:
	if killer != body or victim == body or not is_instance_valid(victim):
		return
	if Combat.faction_of(victim) == &"player" and not Combat.are_dueling(body, victim):
		PlayerData.add_xp(90 + 6 * PlayerData.level, SkillRuntime.beyond)


func _on_duel_ended(winner: Node, _loser: Node, d: Dictionary) -> void:
	if winner == body:
		PlayerData.add_xp(120 if d.get("reclaim", false) else 60)


func _on_loot_dropped(bag: Node) -> void:
	if bag == null or bag.get("dropped_by_local_player") == true:
		return
	if str(bag.get("killer_name")) != Combat.display_name_of(body):
		return
	var gp := SkillRuntime.total("gold_pct")
	if gp > 0.0:
		bag.set("gold", int(round(int(bag.get("gold")) * (1.0 + gp))))
	var dc := SkillRuntime.total("drop_chance")
	if dc > 0.0 and randf() < dc:
		var items: Array = bag.get("items")
		items.append(Combat.random_loot())


func _on_data_changed(section: String) -> void:
	if section == "level":
		_level_up_fx()


func _level_up_fx() -> void:
	var pts := PlayerData.skill_points
	bar.banner("Level %d" % PlayerData.level, ("%d skill point to spend  ·  %s" if pts == 1 else "%d skill points to spend  ·  %s") % [pts, FirstPower.sign_of()], "level")
	if body.is_inside_tree():
		SkillFx.burst(body, body.global_position + Vector3(0, 1.0, 0), Color(1.0, 0.84, 0.5), 1.6)
		SkillFx.ring(body, body.global_position, 3.0, Color(1.0, 0.84, 0.5))
