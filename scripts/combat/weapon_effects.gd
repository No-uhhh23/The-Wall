class_name WeaponEffects
extends RefCounted
## The extras a weapon carries beyond plain damage (WeaponData.effects) and
## how hard a hit should feel (hit-stop and camera kick from weight).
##
##   bleed        slash damage over time: share of the hit, over 3 s
##   burn         fire damage over time: share of the hit, over 3 s
##   lifesteal    share of damage dealt healed back to the attacker
##   armor_pierce share of the target's armour ignored
##   guard_break  multiplier on the stamina a block costs the defender
##   chill        seconds the target moves at half speed
## Damage over time refreshes instead of stacking, so fast weapons don't
## snowball; the strongest running tick wins.

const DOT_TIME := 3.0
const DOT_TICKS := 6


## Fills info before Combat.deal_damage: armour pierce, guard break, hit-stop.
static func before_hit(weapon: WeaponData, info: Dictionary) -> void:
	var fx: Dictionary = weapon.effects if weapon else {}
	if fx.has("armor_pierce"):
		info["armor_pierce"] = float(fx.armor_pierce)
	if fx.has("guard_break"):
		info["guard_break"] = float(fx.guard_break)
	info["hitstop"] = hitstop_for(weapon, info)
	info["kick"] = kick_for(weapon, info)


## Seconds the world freezes on impact: heavier weapons and heavy/crit hits hold longer.
static func hitstop_for(weapon: WeaponData, info: Dictionary) -> float:
	var w := weapon.weight if weapon else 2.0
	var s := 0.035 + clampf(w, 0.3, 10.0) * 0.0055
	if info.get("heavy", false):
		s *= 1.7
	if info.get("crit", false):
		s += 0.025
	if info.get("projectile", false):
		s *= 0.6
	return clampf(s, 0.03, 0.16)


## Camera kick 0..1.2 for the local player.
static func kick_for(weapon: WeaponData, info: Dictionary) -> float:
	var w := weapon.weight if weapon else 2.0
	var k := 0.35 + clampf(w, 0.3, 10.0) * 0.05
	if info.get("heavy", false) or info.get("crit", false):
		k += 0.35
	return clampf(k, 0.3, 1.2)


## After damage landed: lifesteal, damage over time, chill.
static func after_hit(attacker: Node, target: Node, weapon: WeaponData, dealt: float, info: Dictionary) -> void:
	if weapon == null or dealt <= 0.0 or info.get("dot", false):
		return
	var fx: Dictionary = weapon.effects
	if fx.is_empty():
		return
	if fx.has("lifesteal"):
		var h := Combat.health_of(attacker)
		if h and not h.dead:
			h.heal(dealt * float(fx.lifesteal))
	for kind in ["bleed", "burn"]:
		if fx.has(kind):
			_dot(attacker, target, kind, dealt * float(fx[kind]))
	if fx.has("chill"):
		var c := Combat.combatant_of(target)
		if c:
			c.slow_until_msec = maxi(c.slow_until_msec, Combat.now_msec() + int(float(fx.chill) * 1000.0))


static func _dot(attacker: Node, target: Node, kind: String, total: float) -> void:
	if total <= 0.5 or not (target is Node) or not target.is_inside_tree():
		return
	var key := "_dot_" + kind
	var running = target.get_meta(key) if target.has_meta(key) else null
	var per := total / DOT_TICKS
	if running is Dictionary and float(running.per) >= per and int(running.left) > DOT_TICKS / 2:
		return
	var state := {"per": per, "left": DOT_TICKS, "attacker": attacker}
	target.set_meta(key, state)
	if running is Dictionary:
		return   # the running ticker picks up the new numbers
	_tick(target, key, kind)


static func _tick(target: Node, key: String, kind: String) -> void:
	var tree := target.get_tree()
	if tree == null:
		return
	# Bound to a weak reference: the target may be gone by the next tick.
	tree.create_timer(DOT_TIME / DOT_TICKS, false).timeout.connect(_on_tick.bind(weakref(target), key, kind))


static func _on_tick(ref: WeakRef, key: String, kind: String) -> void:
	var target: Node = ref.get_ref()
	if target == null or not target.is_inside_tree() or not target.has_meta(key):
		return
	var st: Dictionary = target.get_meta(key)
	if Combat.is_dead(target) or int(st.left) <= 0:
		target.remove_meta(key)
		return
	st.left = int(st.left) - 1
	var att: Node = st.attacker if is_instance_valid(st.attacker) else null
	Combat.deal_damage(att, target, float(st.per), {
		"type": "slash" if kind == "bleed" else "fire", "dot": true, "true_damage": true,
		"unblockable": true, "poise": 0.0, "knockback": Vector3.ZERO, kind: true,
	})
	_tick(target, key, kind)
