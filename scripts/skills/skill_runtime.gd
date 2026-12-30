class_name SkillRuntime
extends RefCounted
## Turns the skills the local player has learned into numbers, and applies
## them where fights and trade happen. Combat calls in at a few points:
##
##   Combat.deal_damage    before_damage() / after_damage()
##   Combat.on_monster_death   on_monster_kill() (XP)
##   Combatant._apply_class_traits   apply_stats() (health, stamina, mana,
##       regen, armour, resistances, poise, speed; adds the SkillCaster)
##   Combatant.defend / _try_dodge   parry_bonus_ms(), block_bonus(), dodge_cost_mult()
##   ShopCatalog.sell_price    sell_mult();  PlayerData.use_item   heal_item_mult()
##
## Only the local player's build lives here (PlayerData); NPC stand-ins fight
## on their class traits alone for now.
##
## Mods (per rank, summed over learned skills plus running buffs):
##   max_health, max_stamina, max_mana (flat), max_poise_pct, health_regen,
##   regen_delay (s), stamina_regen_pct, mana_regen_pct, armor, resist_<type>,
##   resist_magic_all, move_speed_pct, carry
##   dmg_pct, dmg_melee_pct, dmg_magic_pct, dmg_heavy_pct, dmg_ability_pct,
##   dmg_blade_pct, dmg_blunt_pct, dmg_bow_pct, dmg_staff_pct, dmg_wand_pct
##   crit_chance, crit_mult, heavy_crit_chance, backstab_pct, armor_pierce_heavy,
##   poise_dmg_pct, blunt_poise_pct, lifesteal, crit_heal, momentum,
##   riposte_pct, vs_slowed_pct, vs_burning_pct, burn_on_hit, bleed_heavy,
##   kill_heal, hit_stamina
##   dmg_taken_pct, melee_taken_pct, projectile_taken_pct, evade_chance,
##   projectile_evade, thorns, block_thorns, block_bonus, parry_ms,
##   dodge_cost_pct, slow_pct
##   ability_cost_pct, cd_pct, cd_<ability id> (seconds)
##   sell_pct, gold_pct, drop_chance, xp_pct, heal_item_pct
##   dmg_weapon_pct (mastery), execute_pct (target under 30%), first_blood_pct
##   (unhurt target), dodge_strike_pct (first blow after a dodge), stagger_pct,
##   far_pct (over 16 m), unhurt_magic_pct (8 s without a scratch),
##   night_dmg_pct, day_dmg_pct, night_crit, shockwave (heavy blows, share to
##   everything within 3 m), chain (spells, share to one more enemy),
##   spell_slow (chance), mana_on_hit, mana_on_kill, ability_echo (chance),
##   secret_sense (SecretPlace)
##
## The weapon in hand adds its mastery (weapon_mastery.gd) to every total.

const WellGifts := preload("res://scripts/polish/well_gifts.gd")
const ArmoryFit := preload("res://scripts/outpost/stores/armory_fit.gd")
const RuneCharm := preload("res://scripts/outpost/stores/rune_charm.gd")
const StrapGift := preload("res://scripts/outpost/stores/strap_gift.gd")
const WeaponMastery := preload("res://scripts/skills/weapon_mastery.gd")
const UNHURT_MSEC := 8000
const DODGE_STRIKE_MSEC := 1600

## Every level adds this much on top of the class.
const PER_LEVEL := {"health": 3.0, "stamina": 2.0, "mana": 1.5}
## XP carried home alive gets this bonus; dying beyond the Wall keeps this share.
const HOMECOMING_BONUS := 1.25
const DEATH_KEEP := 0.5
## Base damage of abilities: grows with level and the weapon in hand.
const ABILITY_BASE := 10.0
const BLADES := ["sword", "dagger", "axe", "greatsword"]
const BLUNT := ["hammer", "mace", "fists"]
const MAGIC_TYPES := ["magic", "fire", "frost", "shadow", "nature"]

static var _totals: Dictionary = {}
static var _dirty := true
static var _connected := false
## name -> {"mods": {}, "until": msec}
static var buffs: Dictionary = {}
## Small runtime state (momentum, riposte, cheat-death timers, ...).
static var state: Dictionary = {}
## True while the local player is beyond the Wall (SkillCaster sets it).
static var beyond := false
static var _player: WeakRef
## Mods from practice with the weapon in hand.
static var _held := ""
static var _held_mods: Dictionary = {}


## Another character is about to be played: drop buffs, timers and sums.
static func forget() -> void:
	buffs.clear()
	state.clear()
	beyond = false
	_player = null
	_held = ""
	_held_mods = {}
	_dirty = true


# --- totals -------------------------------------------------------------------

static func _ensure() -> void:
	if _connected:
		return
	_connected = true
	PlayerData.notifier.changed.connect(_on_data_changed)


static func _on_data_changed(section: String) -> void:
	if section in ["skills", "all", "level", "equipment"]:
		_dirty = true
		var p := player()
		if p:
			var c := Combat.combatant_of(p)
			if c:
				apply_stats(c)


static func mark_dirty() -> void:
	_dirty = true


static func _recompute() -> void:
	_totals.clear()
	for t in SkillTreeData.trees():
		for n in t.nodes:
			var r := PlayerData.rank_of(n.id)
			if r <= 0:
				continue
			var mods: Dictionary = n.get("mods", {})
			for k in mods:
				_totals[k] = float(_totals.get(k, 0.0)) + float(mods[k]) * r
	LootCatalog.add_worn_mods(_totals)  # worn rings and amulets (scripts/loot/)
	for gift: Dictionary in [WellGifts.mods(), ArmoryFit.mods(), RuneCharm.mods(), StrapGift.mods()]:      # a coin in the Moonwell, straps set at the Armory, a slate cut at Vell's, a strap sewn at Needle & Hem
		for k in gift:
			_totals[k] = float(_totals.get(k, 0.0)) + float(gift[k])
	_dirty = false


## Sum of a mod from learned skills and running buffs.
static func total(key: String) -> float:
	_ensure()
	if _dirty:
		_recompute()
	var v: float = float(_totals.get(key, 0.0)) + float(_held_mods.get(key, 0.0))
	if not buffs.is_empty():
		var now := Combat.now_msec()
		for b in buffs.values():
			if int(b.until) > now:
				v += float(b.mods.get(key, 0.0))
	return v


## Call when the weapon in hand may have changed.
static func hold(kind: String, force := false) -> void:
	if kind != _held or force:
		_held = kind
		_held_mods = WeaponMastery.mods_for(kind)


static func has(id: StringName) -> bool:
	return PlayerData.rank_of(id) > 0


static func buff_active(name: String) -> bool:
	return buffs.has(name) and int(buffs[name].until) > Combat.now_msec()


static func add_buff(name: String, seconds: float, mods: Dictionary = {}) -> void:
	buffs[name] = {"mods": mods, "until": Combat.now_msec() + int(seconds * 1000.0)}
	_refresh_player_stats()


## Drops expired buffs; returns true if any ended (stats need reapplying).
static func expire_buffs() -> bool:
	var now := Combat.now_msec()
	var gone := false
	for k in buffs.keys():
		if int(buffs[k].until) <= now:
			buffs.erase(k)
			gone = true
	if gone:
		_refresh_player_stats()
	return gone


static func _refresh_player_stats() -> void:
	var p := player()
	if p:
		var c := Combat.combatant_of(p)
		if c:
			apply_stats(c)


static func set_player(body: Node) -> void:
	_player = weakref(body)


static func player() -> Node3D:
	if _player == null:
		return null
	var p = _player.get_ref()
	return p if p is Node3D and (p as Node3D).is_inside_tree() else null


static func now() -> int:
	return Combat.now_msec()


# --- simple multipliers used outside combat -------------------------------------

static func xp_mult() -> float:
	return 1.0 + total("xp_pct")


static func sell_mult() -> float:
	return 1.0 + total("sell_pct")


static func heal_item_mult() -> float:
	return 1.0 + total("heal_item_pct")


static func parry_bonus_ms(body: Node) -> int:
	return int(total("parry_ms")) if Combat.is_local_player(body) else 0


static func block_bonus(body: Node) -> float:
	return total("block_bonus") if Combat.is_local_player(body) else 0.0


static func dodge_cost_mult(body: Node) -> float:
	if not Combat.is_local_player(body):
		return 1.0
	return clampf(1.0 + total("dodge_cost_pct"), 0.0, 2.0)


## How hard abilities hit: level and the weapon in hand.
static func ability_power(c: Combatant) -> float:
	var wd := c.weapon.damage if c and c.weapon else 8.0
	return ABILITY_BASE + 2.0 * PlayerData.level + 0.6 * wd


# --- stats --------------------------------------------------------------------

## Sets the player's numbers from class + level + skills. Safe to call often:
## the class values are remembered the first time.
static func apply_stats(c: Combatant) -> void:
	if c == null or c.body == null or not Combat.is_local_player(c.body):
		return
	set_player(c.body)
	hold(String(c.weapon.kind) if c.weapon else "", true)
	var h := c.health
	var body := c.body
	if not c.has_meta("skill_base"):
		c.set_meta("skill_base", {
			"max_health": h.max_health, "max_stamina": c.max_stamina, "max_mana": c.max_mana,
			"stamina_regen": c.stamina_regen, "mana_regen": c.mana_regen, "max_poise": c.max_poise,
			"regen": h.regen_per_second, "regen_delay": h.regen_delay, "armor": h.trait_armor,
			"res": h.trait_resistances.duplicate(),
			"walk": float(body.get("walk_speed")) if body.get("walk_speed") != null else 5.0,
			"sprint": float(body.get("sprint_speed")) if body.get("sprint_speed") != null else 9.0,
		})
		c.set_meta("skill_fill", true)
	var b: Dictionary = c.get_meta("skill_base")
	var lv := float(PlayerData.level - 1)
	var hp_ratio := h.ratio() if h.max_health > 0.0 else 1.0
	var st_ratio := c.stamina / maxf(c.max_stamina, 1.0)
	var mp_ratio := c.mana / maxf(c.max_mana, 1.0)
	h.max_health = float(b.max_health) + PER_LEVEL.health * lv + total("max_health")
	c.max_stamina = float(b.max_stamina) + PER_LEVEL.stamina * lv + total("max_stamina")
	c.max_mana = float(b.max_mana) + PER_LEVEL.mana * lv + total("max_mana")
	c.stamina_regen = float(b.stamina_regen) * (1.0 + total("stamina_regen_pct"))
	c.mana_regen = float(b.mana_regen) * (1.0 + total("mana_regen_pct"))
	c.max_poise = float(b.max_poise) * (1.0 + total("max_poise_pct"))
	h.regen_per_second = float(b.regen) + total("health_regen")
	h.regen_delay = maxf(float(b.regen_delay) + total("regen_delay"), 1.0)
	h.trait_armor = float(b.armor) + total("armor")
	var res: Dictionary = (b.res as Dictionary).duplicate()
	for t in ["slash", "blunt", "pierce", "magic", "fire", "frost", "shadow", "nature"]:
		var v := float(res.get(t, 0.0)) + total("resist_" + t)
		if t in MAGIC_TYPES and t != "nature":
			v += total("resist_magic_all")
		if absf(v) > 0.0001:
			res[t] = v
	h.trait_resistances = res
	var spd := 1.0 + total("move_speed_pct")
	if body.has_method("set_foot_speeds"):   # never the speeds of a mount being ridden
		body.set_foot_speeds(float(b.walk) * spd, float(b.sprint) * spd)
	PlayerData.carry_limit = 60.0 + total("carry") + PlayerData.Outfitting.carry_bonus()
	if c.get_meta("skill_fill", false):
		c.set_meta("skill_fill", false)
		h.health = h.max_health
		c.stamina = c.max_stamina
		c.mana = c.max_mana
	elif not h.dead:
		h.health = clampf(h.max_health * hp_ratio, 1.0, h.max_health)
		c.stamina = c.max_stamina * st_ratio
		c.mana = c.max_mana * mp_ratio
	c.poise = minf(c.poise, c.max_poise)
	# The ability bar and passive triggers live on the player.
	if body.get_node_or_null("SkillCaster") == null and not body.has_meta(&"caster_coming"):
		body.set_meta(&"caster_coming", true)      # several calls in one frame gave you five of them, bars and all
		var sc := SkillCaster.new()
		sc.name = "SkillCaster"
		sc.tree_exited.connect(func() -> void:
			if is_instance_valid(body):
				body.remove_meta(&"caster_coming"))
		body.add_child.call_deferred(sc)


# --- damage hooks -----------------------------------------------------------------

## Combat.deal_damage calls this first. Returns the amount to use.
static func before_damage(attacker: Node, target: Node, amount: float, info: Dictionary) -> float:
	if info.get("reflected", false) or info.get("echo", false):
		return amount
	if Combat.is_local_player(attacker) and not info.get("dot", false):
		amount = _outgoing(attacker, target, amount, info)
	if Combat.is_local_player(target):
		amount = _incoming(attacker, target, amount, info)
	return amount


static func _weapon_of(attacker: Node, info: Dictionary) -> WeaponData:
	var wd = info.get("weapon_data")
	if wd is WeaponData:
		return wd
	var c := Combat.combatant_of(attacker)
	return c.weapon if c else null


static func _outgoing(attacker: Node, target: Node, amount: float, info: Dictionary) -> float:
	var c := Combat.combatant_of(attacker)
	var w := _weapon_of(attacker, info)
	if w:
		hold(String(w.kind))
	var t_now := now()
	var mult := 1.0 + total("dmg_pct") + total("night_dmg_pct" if WorldTime.is_night() else "day_dmg_pct")
	if info.get("ability", false):
		mult += total("dmg_ability_pct")
	elif w:
		mult += total("dmg_weapon_pct")
		if w.is_melee():
			mult += total("dmg_melee_pct")
		if w.kind in BLADES:
			mult += total("dmg_blade_pct")
		elif w.kind in BLUNT:
			mult += total("dmg_blunt_pct")
			info["poise"] = float(info.get("poise", amount)) * (1.0 + total("blunt_poise_pct"))
		elif w.kind in ["bow", "crossbow"]:
			mult += total("dmg_bow_pct")
		elif w.is_magic():
			mult += total("dmg_magic_pct") + total("dmg_staff_pct" if w.kind == "staff" else "dmg_wand_pct")
	var heavy: bool = info.get("heavy", false)
	if heavy:
		mult += total("dmg_heavy_pct")
		var ap := total("armor_pierce_heavy")
		if ap > 0.0:
			info["armor_pierce"] = maxf(float(info.get("armor_pierce", 0.0)), ap)
	info["poise"] = float(info.get("poise", amount)) * (1.0 + total("poise_dmg_pct"))
	# Criticals: forced (The Unlit, Total Eclipse) or rolled on top of the weapon's own.
	var crit: bool = info.get("crit", false)
	if not crit:
		var chance := total("crit_chance") + (total("heavy_crit_chance") if heavy else 0.0) \
				+ (total("night_crit") if WorldTime.is_night() else 0.0)
		var forced: bool = state.get("unlit_crit", false) or buff_active("total_eclipse")
		if forced or randf() < chance:
			crit = true
			info["crit"] = true
			amount *= 1.6
	if crit:
		state.erase("unlit_crit")
		var cm := total("crit_mult")
		if cm > 0.0:
			amount *= (1.6 + cm) / 1.6
	if target is Node3D and attacker is Node3D:
		var tf := -(target as Node3D).global_basis.z
		var to_att: Vector3 = (attacker as Node3D).global_position - (target as Node3D).global_position
		to_att.y = 0.0
		tf.y = 0.0
		if to_att.length() > 0.1 and tf.length() > 0.1 and tf.normalized().dot(to_att.normalized()) < -0.35:
			mult += total("backstab_pct")
	if target and target.has_meta("_hollow_mark"):
		var mk: Dictionary = target.get_meta("_hollow_mark")
		if int(mk.until) > t_now:
			mult += float(mk.bonus)
	if total("vs_slowed_pct") > 0.0 and is_slowed(target):
		mult += total("vs_slowed_pct")
	if target and target.has_meta("_dot_burn"):
		mult += total("vs_burning_pct")
	var life := _life_of(target)
	if life < 0.3:
		mult += total("execute_pct")
	elif life > 0.995:
		mult += total("first_blood_pct")
	if total("stagger_pct") > 0.0 and _reeling(target):
		mult += total("stagger_pct")
	if int(state.get("dodged_at", -100000)) + DODGE_STRIKE_MSEC > t_now and not info.get("ability", false):
		mult += total("dodge_strike_pct")
		state.erase("dodged_at")
	if target is Node3D and attacker is Node3D and total("far_pct") > 0.0 \
			and (target as Node3D).global_position.distance_to((attacker as Node3D).global_position) > 16.0:
		mult += total("far_pct")
	if (info.get("ability", false) or (w and w.is_magic())) and int(state.get("hurt_at", -100000)) + UNHURT_MSEC < t_now:
		mult += total("unhurt_magic_pct")
	# Momentum: consecutive hits.
	var mo := total("momentum")
	if mo > 0.0:
		mult += mo * int(state.get("momentum", 0))
	if int(state.get("riposte_until", 0)) > t_now:
		mult += total("riposte_pct")
		state.erase("riposte_until")
	if int(state.get("flurry_hits", 0)) > 0:
		mult += 0.25
		state["flurry_hits"] = int(state.flurry_hits) - 1
	# Keystones that read the moment.
	if c:
		if has(&"shadow_eclipse_heart") and c.mana > c.max_mana * 0.5:
			mult += 0.15
		if has(&"water_abyssal_tide") and c.mana > c.max_mana * 0.8 and (info.get("ability", false) or (w and w.is_magic())):
			mult += 0.3
		if has(&"dragon_wyrms_resolve") and c.health.ratio() < 0.4:
			mult += 0.2
	return amount * maxf(mult, 0.0)


static func _incoming(attacker: Node, target: Node, amount: float, info: Dictionary) -> float:
	var t_now := now()
	var c := Combat.combatant_of(target)
	var dot: bool = info.get("dot", false)
	# Untouchable moments: mid-Veilstep, silver statue, turned to water.
	if not dot and (int(state.get("veil_until", 0)) > t_now or int(state.get("statue_until", 0)) > t_now \
			or int(state.get("waterform_until", 0)) > t_now):
		info["evaded"] = true
		return 0.0
	if not dot and not info.get("unblockable", false):
		var ev := total("evade_chance")
		if info.get("projectile", false):
			ev += total("projectile_evade")
		if ev > 0.0 and randf() < minf(ev, 0.6):
			info["evaded"] = true
			if target is Node3D:
				CombatFX.glint(target as Node3D, Color(0.75, 0.6, 1.0))
			return 0.0
		# Mirror Plate: blows turned aside and sent back.
		var mirror: Dictionary = state.get("mirror", {})
		if not mirror.is_empty() and int(mirror.until) > t_now and int(mirror.charges) > 0:
			if not info.get("projectile", false) or mirror.get("full", false):
				mirror.charges = int(mirror.charges) - 1
				var back := amount * (1.0 if mirror.get("full", false) else 0.6)
				if attacker and is_instance_valid(attacker) and attacker != target:
					Combat.deal_damage(target, attacker, back, {"type": "magic", "reflected": true, "unblockable": true,
							"poise": back, "knockback": Vector3.ZERO})
				if target is Node3D:
					CombatFX.glint(target as Node3D, Color(0.85, 0.92, 1.0))
				info["evaded"] = true
				return 0.0
	# Hyper armour: heavy swings (Unstoppable) and the Colossus.
	if c and (buff_active("argent_colossus") or (has(&"metal_unstoppable") and c.state == Combatant.State.ATTACK \
			and bool(c._move.get("heavy", false)))):
		info["stagger"] = false
		info["poise"] = 0.0
	var mult := 1.0 + total("dmg_taken_pct")
	if info.get("projectile", false):
		mult += total("projectile_taken_pct")
	elif attacker is Node3D and target is Node3D and (attacker as Node3D).global_position.distance_to((target as Node3D).global_position) < 4.5:
		mult += total("melee_taken_pct")
	if c and has(&"dragon_wyrms_resolve") and c.health.ratio() < 0.4:
		mult -= 0.15
	amount *= maxf(mult, 0.1)
	info["_pre"] = amount
	# Cheat death: Ever-Changing first, then Last Breath.
	if _water_ready() or _last_breath_ready():
		info["min_health"] = maxf(float(info.get("min_health", 0.0)), 1.0)
		info["_cheat"] = true
	return amount


## 0..1 of a target's health (1 when unknown).
static func _life_of(n: Node) -> float:
	var h := Combat.health_of(n)
	if h:
		return h.ratio()
	var mx: Variant = n.get("max_health") if n else null
	return float(n.get("health")) / maxf(float(mx), 1.0) if mx != null else 1.0


static func _reeling(n: Node) -> bool:
	if n is Mob:
		return (n as Mob).state == Mob.State.STAGGER
	var c := Combat.combatant_of(n)
	return c != null and c.state == Combatant.State.STAGGER


static func is_slowed(n: Node) -> bool:
	if n == null or not is_instance_valid(n):
		return false
	var c := Combat.combatant_of(n)
	if c and c.slow_until_msec > now():
		return true
	return n.has_meta("_skill_slow_until") and int(n.get_meta("_skill_slow_until")) > now()


static func _water_ready() -> bool:
	return has(&"water_ever_changing") and int(state.get("water_ready_at", 0)) <= now()


static func _last_breath_ready() -> bool:
	return has(&"wander_last") and beyond and not state.get("last_breath_used", false)


## Combat.deal_damage calls this after damage landed (also with 0 for blocks,
## parries and dodges).
static func after_damage(attacker: Node, target: Node, dealt: float, info: Dictionary) -> void:
	if info.get("reflected", false) or info.get("echo", false):
		return
	var t_now := now()
	if Combat.is_local_player(attacker) and dealt > 0.0 and not info.get("dot", false):
		var c := Combat.combatant_of(attacker)
		var h := Combat.health_of(attacker)
		var steal := total("lifesteal")
		if info.get("crit", false):
			steal += total("crit_heal")
			if has(&"arcane_starfall") and c and (info.get("ability", false) or (c.weapon and c.weapon.is_magic())):
				c.mana = minf(c.mana + 6.0, c.max_mana)
		if buff_active("total_eclipse"):
			steal += 0.1
		var roaring := buff_active("war_roar")
		if roaring and has(&"dragon_ascendant"):
			steal += 0.05
		if steal > 0.0 and h and not h.dead:
			h.heal(dealt * steal)
		if c:
			var gain := total("hit_stamina")
			if info.get("heavy", false) and has(&"metal_unstoppable"):
				gain += 8.0
			if gain > 0.0:
				c.stamina = minf(c.stamina + gain, c.max_stamina)
		# Momentum stacks: hits within 3 s of each other.
		if total("momentum") > 0.0:
			var last := int(state.get("momentum_at", -100000))
			state["momentum"] = mini(int(state.get("momentum", 0)) + 1, 5) if t_now - last < 3000 else 0
			state["momentum_at"] = t_now
		if not info.get("killed", false):
			if (roaring and has(&"dragon_ascendant")) or (total("burn_on_hit") > 0.0 and not info.get("ability", false) and randf() < total("burn_on_hit")):
				WeaponEffects._dot(attacker, target, "burn", dealt * 0.3)
			if info.get("heavy", false) and total("bleed_heavy") > 0.0:
				WeaponEffects._dot(attacker, target, "bleed", dealt * total("bleed_heavy"))
		_spread(attacker, target, dealt, info, c)
		if info.get("killed", false):
			_on_kill(attacker, target)
	if Combat.is_local_player(target):
		_after_hit_on_player(attacker, target, dealt, info)


## What a landed blow does beyond its own damage: shockwaves, leaping spells,
## cold fingers, mana, and practice with the weapon.
static func _spread(attacker: Node, target: Node, dealt: float, info: Dictionary, c: Combatant) -> void:
	var sc := attacker.get_node_or_null("SkillCaster") as SkillCaster
	var w := _weapon_of(attacker, info)
	var ability: bool = info.get("ability", false)
	var spell: bool = not ability and w != null and w.is_magic()
	if c:
		c.mana = minf(c.mana + total("mana_on_hit") + (total("mana_on_kill") if info.get("killed", false) else 0.0), c.max_mana)
	if sc and target is Node3D:
		var at := (target as Node3D).global_position
		var share := total("shockwave")
		if share > 0.0 and info.get("heavy", false) and not ability:
			var hit := false
			for n in SkillAbilities.near(sc, at, 3.0):
				if n != target:
					hit = true
					Combat.deal_damage(attacker, n, dealt * share, {"type": info.get("type", "slash"), "echo": true, "true_damage": true, "poise": dealt * share})
			if hit:
				SkillFx.ring(target as Node3D, at, 3.0, Color(1.0, 0.86, 0.6))
		share = total("chain")
		if share > 0.0 and spell:
			var best: Node3D
			for n in SkillAbilities.near(sc, at, 7.0):
				if n != target and (best == null or (n as Node3D).global_position.distance_squared_to(at) < best.global_position.distance_squared_to(at)):
					best = n
			if best:
				SkillFx.streak(attacker, at + Vector3(0, 1.0, 0), best.global_position + Vector3(0, 1.0, 0), CombatFX.ink_color(str(info.get("type", "magic"))), 0.12, 0.3)
				Combat.deal_damage(attacker, best, dealt * share, {"type": info.get("type", "magic"), "echo": true, "true_damage": true, "poise": 0.0})
		if spell and not info.get("killed", false) and randf() < total("spell_slow"):
			SkillAbilities.slow(target, 2.5)
	# Practice: only against things that fight back.
	if w == null or ability or not (target.is_in_group("mobs") or Combat.combatant_of(target)):
		return
	var r := WeaponMastery.gain(String(w.kind), 1 + int(info.get("heavy", false)) + int(info.get("crit", false)) + (4 if info.get("killed", false) else 0))
	if r > 0:
		hold(String(w.kind), true)
		var said := WeaponMastery.news(String(w.kind), r)
		if sc and sc.bar and r in WeaponMastery.PERK_RANKS:
			sc.bar.banner(said[0], said[1])
		else:
			Combat.events.notice.emit("%s. %s" % said)


static func _after_hit_on_player(attacker: Node, target: Node, dealt: float, info: Dictionary) -> void:
	var c := Combat.combatant_of(target)
	var h := Combat.health_of(target)
	var t_now := now()
	if info.get("parried", false):
		if total("riposte_pct") > 0.0:
			state["riposte_until"] = t_now + 2000
		if has(&"martial_flurry"):
			state["flurry_hits"] = 3
		if has(&"metal_perfect_form") and c:
			c.stamina = c.max_stamina
			var sc := target.get_node_or_null("SkillCaster") as SkillCaster
			if sc:
				sc.reduce_cooldowns(2.0)
	var near: bool = attacker is Node3D and is_instance_valid(attacker) and attacker != target \
			and (attacker as Node3D).global_position.distance_to((target as Node3D).global_position) < 4.5
	var melee: bool = near and not info.get("projectile", false) and not info.get("dot", false)
	# Thorns: blows that landed, and (Briar Guard) blows that were blocked.
	if melee:
		var back := dealt * total("thorns")
		if info.get("blocked", false):
			back += maxf(float(info.get("_pre", dealt)) - dealt, 0.0) * total("block_thorns")
		if back > 0.5:
			var poise := back * 2.0 if has(&"life_bramble_king") else 0.0
			Combat.deal_damage(target, attacker, back, {"type": "nature", "reflected": true, "unblockable": true,
					"poise": poise, "knockback": Vector3.ZERO})
	if h == null or h.dead:
		return
	# Cheat death.
	if info.get("_cheat", false) and h.health <= 1.001:
		if _water_ready():
			state["water_ready_at"] = t_now + 45000
			state["waterform_until"] = t_now + 2000
			h.heal(h.max_health * 0.3)
			SkillFx.waterform(target as Node3D)
			Combat.events.notice.emit("Ever-Changing: you turn to water.")
		elif _last_breath_ready():
			state["last_breath_used"] = true
			SkillFx.burst(target as Node3D, (target as Node3D).global_position + Vector3(0, 1.0, 0), Color(0.6, 0.95, 0.65), 1.4)
			Combat.events.notice.emit("Last Breath: you cling on.")
	if dealt <= 0.0:
		return
	state["hurt_at"] = t_now
	# Old Growth: under 25% health.
	if has(&"life_old_growth") and h.ratio() < 0.25 and int(state.get("old_growth_at", 0)) <= t_now:
		state["old_growth_at"] = t_now + 120000
		h.heal(h.max_health * 0.4)
		add_buff("old_growth", 5.0, {"dmg_taken_pct": -0.5})
		SkillFx.grove_burst(target as Node3D)
		Combat.events.notice.emit("Old Growth: you burst into leaf.")
	# Argent Bastion: guard broken or under 30% health.
	if has(&"metal_bastion") and (info.get("guard_broken", false) or h.ratio() < 0.3) and int(state.get("bastion_at", 0)) <= t_now:
		state["bastion_at"] = t_now + 60000
		state["statue_until"] = t_now + 4000
		SkillFx.statue(target as Node3D, 4.0)
		Combat.events.notice.emit("Argent Bastion: nothing gets through.")


static func _on_kill(attacker: Node, victim: Node) -> void:
	var h := Combat.health_of(attacker)
	var kh := total("kill_heal")
	if kh > 0.0 and h and not h.dead:
		h.heal(h.max_health * kh)
	var sc := attacker.get_node_or_null("SkillCaster") as SkillCaster
	if victim.has_meta("_hollow_mark") and int(victim.get_meta("_hollow_mark").until) > now() and has(&"shadow_severance"):
		if sc:
			sc.reset_cooldown(&"shadow_veilstep")
			sc.reset_cooldown(&"shadow_hollow_mark")
		var c := Combat.combatant_of(attacker)
		if c:
			c.stamina = minf(c.stamina + 30.0, c.max_stamina)
		Combat.events.notice.emit("Severance.")
	if has(&"dragon_inferno_heart") and victim.has_meta("_dot_burn") and victim is Node3D and sc:
		SkillAbilities.explode(sc, (victim as Node3D).global_position, 4.0, 0.9, "fire")


# --- XP and the crossing -----------------------------------------------------------

## Replaces the flat XP Combat used to give: bosses' first kills count double,
## and XP earned beyond the Wall is carried until you get home (from
## EconomyBalance.SEASONED_LEVEL on; before that it counts at once).
static func on_monster_kill(mob: Node, killer: Node, boss: bool, max_hp: float) -> void:
	if not Combat.is_local_player(killer):
		return
	var amount := int(round(EconomyBalance.kill_xp(max_hp, boss) * EconomyBalance.green_xp()))
	if boss:
		var kind := str(mob.get("mob_id")) if mob.get("mob_id") != null else str(mob.name)
		if not PlayerData.bosses_slain.has(kind):
			PlayerData.bosses_slain.append(kind)
			amount *= 2
			Combat.events.notice.emit("First time anyone has seen that fall: double experience.")
	# A green player learns on the spot; later, XP must be carried home.
	PlayerData.add_xp(amount, beyond and not EconomyBalance.is_green())


## Arriving somewhere: beyond = in the land past the Wall.
static func on_arrive(is_beyond: bool) -> void:
	beyond = is_beyond
	WellGifts.crossed(is_beyond)
	ArmoryFit.crossed(is_beyond)
	RuneCharm.crossed(is_beyond)
	StrapGift.crossed(is_beyond)
	_dirty = true
	buffs.clear()
	var keep := {}
	for k in ["water_ready_at", "old_growth_at", "bastion_at"]:
		if state.has(k):
			keep[k] = state[k]
	state = keep
	if is_beyond:
		state["last_breath_used"] = false


## Called when you die beyond the Wall: half of what you carried is lost.
static func on_fell_beyond() -> int:
	var lost := PlayerData.carried_xp - int(round(PlayerData.carried_xp * DEATH_KEEP))
	PlayerData.carried_xp -= lost
	state["fell"] = true
	PlayerData.notifier.changed.emit("skills")
	return lost
