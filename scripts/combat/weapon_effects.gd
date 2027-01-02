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
	if fx.has("rootburst") and info.get("heavy", false):
		_roots(attacker, target, dealt * float(fx.rootburst))
	if fx.has("moonfall") and info.get("heavy", false):
		_moon(attacker, target, dealt * float(fx.moonfall))
	if fx.has("chill"):
		var c := Combat.combatant_of(target)
		if c:
			c.slow_until_msec = maxi(c.slow_until_msec, Combat.now_msec() + int(float(fx.chill) * 1000.0))


## Roots come up round whoever a heavy blow struck, and go through those who stand by.
const ROOTS_REACH := 4.0
static func _roots(attacker: Node, target: Node, amount: float) -> void:
	if not attacker is Node3D or not target is Node3D or not (attacker as Node3D).is_inside_tree():
		return
	var at: Vector3 = (target as Node3D).global_position
	if target.has_method("nearest_part"):      # a giant: where you struck it, not its middle
		var from: Vector3 = (attacker as Node3D).global_position
		var n: Vector2 = target.call("nearest_part", from)
		at = from + Vector3(sin(n.y), 0, cos(n.y)) * maxf(n.x, 0.0)
	MobFx.spikes((attacker as Node3D).get_parent_node_3d(), at, 2.2, Color(0.45, 0.33, 0.2), "bough")
	CombatSounds.play("slam", at, {"pitch": 1.2, "volume_db": -6.0})
	for n in attacker.get_tree().get_nodes_in_group("damageable"):
		if n == attacker or n == target or not n is Node3D or Combat.is_dead(n) or not Combat.can_harm(attacker, n):
			continue
		if Combat.gap_to(n, at) < ROOTS_REACH and absf((n as Node3D).global_position.y - at.y) < 3.0:
			Combat.deal_damage(attacker, n, amount, {"type": &"pierce", "dot": true, "poise": 12.0})


## Where a heavy blow struck, on the ground: a giant has no one middle.
static func _spot(attacker: Node3D, target: Node3D) -> Vector3:
	if not target.has_method("nearest_part"):
		return target.global_position
	var n: Vector2 = target.call("nearest_part", attacker.global_position)
	return attacker.global_position + Vector3(sin(n.y), 0, cos(n.y)) * maxf(n.x, 0.0)


## The First Crescent: a small moon hangs over whoever a heavy blow struck, draws in those who stand near, and comes down.
const MOON_REACH := 6.5
const MOON_SEC := 1.1
static var _moon_busy := 0      # until when one hangs: one at a time
static func _moon(attacker: Node, target: Node, amount: float) -> void:
	if not attacker is Node3D or not target is Node3D or not (attacker as Node3D).is_inside_tree() or Combat.now_msec() < _moon_busy and Combat.now_msec() > _moon_busy - 5000:
		return
	_moon_busy = Combat.now_msec() + int(MOON_SEC * 1000.0)
	var at := _spot(attacker, target)
	var moon: Node3D = load("res://scripts/combat/small_moon.gd").new()
	(attacker as Node3D).get_parent_node_3d().add_child(moon)
	moon.global_position = at + Vector3(0, 3.1, 0)
	moon.call("hang", attacker, at, amount, MOON_SEC, MOON_REACH)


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
