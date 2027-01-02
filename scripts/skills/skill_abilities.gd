class_name SkillAbilities
extends RefCounted
## The twenty class abilities. SkillCaster checks cooldowns and costs and
## calls cast(); everything here hurts through Combat.deal_damage with
## info["ability"] = true, so the outpost peace, blocks, dodges and skill
## bonuses all apply. Damage scales with SkillRuntime.ability_power().

const NOW_SHADOW := "shadow"


## Runs ability `id`. `boost` multiplies its damage (Heart of the Wild).
## Returns false if it could not be used (no target, nowhere to go).
static func cast(sc: SkillCaster, id: String, boost: float = 1.0) -> bool:
	match id:
		"veilstep": return _veilstep(sc)
		"hollow_mark": return _hollow_mark(sc)
		"umbral_grasp": return _umbral_grasp(sc, boost)
		"total_eclipse": return _total_eclipse(sc)
		"sap_mend": return _sap_mend(sc)
		"rootgrasp": return _rootgrasp(sc, boost)
		"spore_burst": return _spore_burst(sc, boost)
		"worldbloom": return _worldbloom(sc, boost)
		"mirror_plate": return _mirror_plate(sc)
		"quicksilver_charge": return _charge(sc, boost)
		"shrapnel_burst": return _shrapnel(sc, boost)
		"argent_colossus": return _colossus(sc)
		"undertow": return _undertow(sc)
		"tidal_lance": return _tidal_lance(sc, boost)
		"rain_cleanse": return _rain_cleanse(sc)
		"riptide_deluge": return _deluge(sc, boost)
		"ember_breath": return _ember_breath(sc, boost)
		"wingbeat": return _wingbeat(sc, boost)
		"war_roar": return _war_roar(sc)
		"wyrms_wrath": return _wyrms_wrath(sc, boost)
	push_warning("Unknown ability " + id)
	return false


static func has(id: StringName) -> bool:
	return SkillRuntime.has(id)


# --- targeting helpers -----------------------------------------------------------

static func _enemies(sc: SkillCaster) -> Array:
	var out: Array = []
	for n in sc.get_tree().get_nodes_in_group("damageable"):
		if n == sc.body or not (n is Node3D) or Combat.is_dead(n):
			continue
		if not Combat.can_harm(sc.body, n):
			continue
		out.append(n)
	return out


static func _flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


const CHEST := Vector3(0, 1.1, 0)      # a burst or a charge starts this far over the ground
const EYES := Vector3(0, 1.6, 0)       # what the hero aims at


## Everything that can be hurt within `radius` of `center` (measured to bodies), with no wall or rock between.
static func near(sc: SkillCaster, center: Vector3, radius: float) -> Array:
	var out: Array = []
	for n in _enemies(sc):
		var p: Vector3 = (n as Node3D).global_position
		if _flat_dist(p, center) - Combat.hit_radius_of(n, 0.4) <= radius and absf(p.y - center.y) < 4.0 and not Cover.hides(n, center + CHEST, sc.body):
			out.append(n)
	return out


## Everything in a cone in front, short of walls and rocks.
static func in_cone(sc: SkillCaster, dir: Vector3, length: float, angle_deg: float) -> Array:
	var out: Array = []
	var o := sc.body.global_position
	var steep := absf(dir.y) > 0.01      # then the cone is a real one, from the chest
	for n in _enemies(sc):
		var to: Vector3 = Combat.aim_point_of(n) - o - Vector3(0, 1.3, 0) if steep else (n as Node3D).global_position - o
		var dy := to.y
		if not steep:
			to.y = 0.0
		var d := to.length()
		var r := Combat.hit_radius_of(n, 0.4)
		if d - r > length or not steep and absf(dy) > 4.0:
			continue
		var head: bool = steep and n is Mob and not n.part_hit(o + Vector3(0, 1.3, 0), o + Vector3(0, 1.3, 0) + dir * length, 0.4).is_empty()
		if d > 0.4 and not head and rad_to_deg(dir.angle_to(to / d)) > angle_deg * 0.5 + rad_to_deg(atan2(r, d)):
			continue
		if Cover.hides(n, o + EYES, sc.body):
			continue
		out.append(n)
	return out


## Everything within `width` of the segment a..b.
static func on_line(sc: SkillCaster, a: Vector3, b: Vector3, width: float) -> Array:
	var out: Array = []
	var ab := b - a
	var steep := absf(ab.y) > STEEP
	if not steep:
		ab.y = 0.0
	var l2 := maxf(ab.length_squared(), 0.001)
	for n in _enemies(sc):
		var p: Vector3 = (n as Node3D).global_position
		var ap := p - a
		if not steep:
			ap.y = 0.0
		var t := clampf(ap.dot(ab) / l2, 0.0, 1.0)
		var closest := a + ab * t
		var off := p.distance_to(closest) if steep else _flat_dist(p, closest)
		if steep and n is Mob and not n.part_hit(a + Vector3(0, 1.3, 0), b + Vector3(0, 1.3, 0), width * 0.5).is_empty():
			off = 0.0      # up at a long neck's head
		if off <= width + Combat.hit_radius_of(n, 0.4) and (steep or absf(p.y - a.y) < 4.0) \
				and not Cover.hides(n, Vector3(closest.x, lerpf(a.y, b.y, t), closest.z) + CHEST, sc.body):
			out.append(n)
	return out


## The enemy you're locked on to (nobody, if a wall hides it), or the best one in front within `range_`.
static func target_in_front(sc: SkillCaster, range_: float, cone_deg: float = 40.0) -> Node3D:
	var lock := sc.combatant.lock_target
	if lock and is_instance_valid(lock) and not Combat.is_dead(lock) and Combat.can_harm(sc.body, lock) \
			and lock.global_position.distance_to(sc.body.global_position) <= range_:
		return lock if not Cover.hides(lock, sc.body.global_position + EYES, sc.body) else null
	var best: Node3D
	var best_score := INF
	var dir := sc.aim_dir()
	for n in in_cone(sc, dir, range_, cone_deg * 2.0):
		var to: Vector3 = (n as Node3D).global_position - sc.body.global_position
		to.y = 0.0
		var score := rad_to_deg(dir.angle_to(to.normalized())) + to.length() * 0.8
		if score < best_score:
			best_score = score
			best = n
	return best


## Why target_in_front() found nobody: the locked target may be close enough, but hidden.
static func _why_none(sc: SkillCaster, range_: float, else_: String) -> String:
	var lock := sc.combatant.lock_target
	if is_instance_valid(lock) and not Combat.is_dead(lock) and Combat.can_harm(sc.body, lock) \
			and lock.global_position.distance_to(sc.body.global_position) <= range_:
		return "Something stands in the way."
	return else_


# --- from the air -------------------------------------------------------------------

const HIGH := 4.0         # metres over the ground: from here on it is out of reach for what works around you
const STEEP := 3.0        # a target this much higher or lower is aimed at in three dimensions


## Metres of air under the hero, 60 at most.
static func height_up(sc: SkillCaster) -> float:
	var from := sc.body.global_position + Vector3(0, 0.5, 0)
	var ex: Array[RID] = [sc.body.get_rid()]
	var space := sc.body.get_world_3d().direct_space_state
	for i in 6:      # past creatures, the one ridden among them
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 60.0, 1, ex))
		if hit.is_empty():
			break
		if not Cover.is_alive(hit.collider):
			return minf(maxf(sc.body.global_position.y - hit.position.y, 0.0), sc.body.global_position.y - Adventurer.water_at(from.x, from.z))
		ex.append(hit.rid)
	return minf(60.0, sc.body.global_position.y - Adventurer.water_at(from.x, from.z))


## Where the hero aims: level, unless the target lies well above or below, or the ground rises in the way
## to it. At a locked foe: the first of level, its middle and its head with a clear way. With nobody locked
## on a look down counts only from the air: on foot the view often ends on a slope far below, and would
## drag the aim into the grass.
static func aim_dir_steep(sc: SkillCaster) -> Vector3:
	var level := sc.aim_dir()
	var chest := sc.body.global_position + Vector3(0, 1.3, 0)
	var lock := sc.combatant.lock_target
	var locked := lock != null and is_instance_valid(lock)
	var d := (Combat.aim_point_of(lock) if locked else sc.combatant.aim_point) - chest
	if not d.is_finite() or not locked and d.length() > 40.0:
		return level
	if not locked and d.y < -STEEP and not sc.body.is_on_floor():
		return d.normalized()
	var far := Vector2(d.x, d.z).length()
	if locked and d.length() < 26.0:
		var enough := 1.2 + Combat.hit_radius_of(lock, 0.4)      # short of it by less still hits
		var head: Vector3 = lock.global_position + Vector3(0, Cover.head_height(lock), 0) - chest
		for way: Vector3 in [level * far, d, head]:
			if (way.y != 0.0 or absf(d.y) <= STEEP) and _clear_distance(sc, way.normalized(), way.length()) > way.length() - enough:
				return way.normalized() if way.y != 0.0 else level
	if absf(d.y) > STEEP and locked:
		return d.normalized()
	if d.y > 0.5 and far < 25.0 and _clear_distance(sc, level, far) < far - 1.5:      # a foe uphill
		return d.normalized()
	return level


## Up in the air, with nobody the power could reach: it is kept, and costs nothing.
static func too_high(sc: SkillCaster, id: String) -> bool:
	if sc.body.is_on_floor() or height_up(sc) <= HIGH:
		return false
	if id in ["quicksilver_charge", "wingbeat"] and sc.body.mount == null:      # a leap: on foot it always carries you
		return false
	var at := sc.body.global_position
	var dir := sc.aim_dir()
	match id:
		"umbral_grasp": return near(sc, at, 7.0 if has(&"shadow_hungering_dark") else 5.0).is_empty()
		"rootgrasp": return in_cone(sc, dir, 8.0, 50.0).is_empty()
		"spore_burst": return _spore_foes(sc).is_empty()
		"worldbloom", "wyrms_wrath": return near(sc, at, 7.0).is_empty()
		"quicksilver_charge": return on_line(sc, at, at + sc.move_or_aim_dir() * 8.0, 1.4).is_empty()
		"shrapnel_burst": return in_cone(sc, dir, 8.0, 85.0 if has(&"metal_hailstorm") else 60.0).is_empty()
		"tidal_lance": return _lance_foes(sc, aim_dir_steep(sc)).is_empty()
		"riptide_deluge": return in_cone(sc, dir, 12.0, 120.0).is_empty()
		"ember_breath": return in_cone(sc, aim_dir_steep(sc), 9.0 if has(&"dragon_dragonfire") else 6.0, 75.0 if has(&"dragon_dragonfire") else 50.0).is_empty()
		"wingbeat": return target_in_front(sc, 13.5 if has(&"dragon_skyfall") else 9.5, 30.0) == null
	return false


static func _ground(sc: SkillCaster, p: Vector3) -> Vector3:
	var space := sc.body.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 2.5, 0), p - Vector3(0, 12, 0))
	q.exclude = [sc.body.get_rid()]
	q.collision_mask = 1
	var hit := space.intersect_ray(q)
	return hit.position if hit else p


## How far a straight line along `dir` goes before a wall (minus a margin).
static func _clear_distance(sc: SkillCaster, dir: Vector3, want: float) -> float:
	var space := sc.body.get_world_3d().direct_space_state
	var from := sc.body.global_position + Vector3(0, 1.3, 0)      # where the lance is drawn from
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * want)
	var ex: Array[RID] = [sc.body.get_rid()]
	for n in sc.get_tree().get_nodes_in_group("damageable"):
		if n is CollisionObject3D:
			ex.append((n as CollisionObject3D).get_rid())
	q.exclude = ex
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return want
	return maxf(from.distance_to(hit.position) - 0.6, 0.0)


## Where a body that moves up to `want` along `dir` ends: as far as the way is clear, and
## then back to where the whole body fits, short of a deadly drop. Creatures don't stop it. INF:
## less than `least` is free.
static func _landing(sc: SkillCaster, dir: Vector3, want: float, least: float, drop: float) -> Vector3:
	var ex: Array[RID] = [sc.body.get_rid()]
	for n in sc.get_tree().get_nodes_in_group("damageable"):
		if n is CollisionObject3D:
			ex.append((n as CollisionObject3D).get_rid())
	var from := sc.body.global_position
	var chest := SphereShape3D.new()
	chest.radius = 0.15             # slips past a post beside the way, but through no crack
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = chest
	q.transform.origin = from + Vector3.UP * 1.15      # over all that is lower than a metre
	q.motion = dir * want
	q.exclude = ex
	var part := sc.body.get_world_3d().direct_space_state.cast_motion(q)
	var dist := want if part[1] >= 1.0 else maxf(part[0] * want - 0.45, 0.0)
	var edge := false
	while dist >= least:
		var to := Standing.ground(sc.body, from + dir * dist, ex)
		if to.is_finite() and from.y - to.y <= drop:
			if edge:                                   # not on the very brink
				var back := Standing.ground(sc.body, from + dir * maxf(dist - 0.6, 0.0), ex)
				return back if back.is_finite() and absf(back.y - to.y) < 1.0 else to
			return to
		to = from + dir * dist                         # over a drop: out into the air, as far as asked
		if _is_deadly(sc, to, ex):
			edge = true
		elif _is_drop(sc, to, drop, ex) and Standing.fits(sc.body, to, ex):
			return to
		if dist <= least:
			break
		dist = maxf(dist - 0.5, least)
	return from if edge else Vector3.INF               # at the brink already: the skill still works, on the spot


## A fall from here would kill. Ground too steep to stand on is no end of it: the look goes on
## down the slope, to where a body comes to rest.
static func _is_deadly(sc: SkillCaster, p: Vector3, ex: Array[RID]) -> bool:
	if sc.body.fall == null:
		return false
	var space := sc.body.get_world_3d().direct_space_state
	var stands := cos(sc.body.floor_max_angle) + 0.03
	var at := p + Vector3.UP * 0.3
	for i in 24:             # a metre further each: past DEADLY on anything that steep
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at, Vector3(at.x, p.y - FallDamage.LOOK_DOWN, at.z), sc.body.collision_mask, ex))
		var lake: float = Adventurer.water_at(at.x, at.z)
		if hit.is_empty():
			return lake < p.y - FallDamage.LOOK_DOWN
		if lake - hit.position.y >= Adventurer.SWIM_DEPTH:
			return false
		if p.y - hit.position.y >= FallDamage.DEADLY:
			return true
		var n: Vector3 = hit.normal
		if n.y >= stands:
			return false
		at = hit.position + Vector3(n.x, 0.0, n.z).normalized() + Vector3.UP * 1.5      # over the foot of the next rise
	return false


static func _is_drop(sc: SkillCaster, p: Vector3, drop: float, ex: Array[RID]) -> bool:
	return sc.body.get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(p + Vector3.UP * 1.35, p + Vector3.DOWN * drop, sc.body.collision_mask, ex)).is_empty()


# --- effects on targets -------------------------------------------------------------

static func hit(sc: SkillCaster, n: Node, amount: float, type: String, extra: Dictionary = {}) -> float:
	var info := {"type": type, "ability": true, "poise": amount * 0.6, "knockback": Vector3.ZERO}
	info.merge(extra, true)
	return Combat.deal_damage(sc.body, n, amount, info)


## Holds a monster in place (people are slowed and shaken instead).
static func hold(n: Node, seconds: float) -> void:
	if n == null or not is_instance_valid(n) or Combat.is_dead(n):
		return
	var c := Combat.combatant_of(n)
	if c:
		slow(n, seconds + 1.5)
		c.stagger(minf(seconds * 0.3, 0.5), Vector3.ZERO)
		return
	if n.has_method("stagger"):
		n.call("stagger", seconds * (0.5 if n.get("is_boss") == true else 1.0))
	n.set_meta("_skill_slow_until", SkillRuntime.now() + int((seconds + 1.0) * 1000.0))


static func slow(n: Node, seconds: float) -> void:
	if n == null or not is_instance_valid(n):
		return
	seconds *= 1.0 + SkillRuntime.total("slow_pct")
	var until := SkillRuntime.now() + int(seconds * 1000.0)
	var c := Combat.combatant_of(n)
	if c:
		c.slow_until_msec = maxi(c.slow_until_msec, until)
	n.set_meta("_skill_slow_until", until)


const PULL_STEP := 0.4      # m


## Pulls a target over the ground toward `dest` in `time` (bosses barely budge). It stops at walls and
## rocks, at deep water and at any brink.
static func drag(n: Node3D, dest: Vector3, time: float = 0.3) -> void:
	if not n is CharacterBody3D or Combat.is_dead(n):
		return
	var body := n as CharacterBody3D
	var way := dest - body.global_position
	way.y = 0.0
	var far := way.length() * (0.2 if n.get("is_boss") == true else 1.0)
	if far < 0.05:
		return
	way = way.normalized()
	var ex: Array[RID] = []
	for other in body.get_tree().get_nodes_in_group("damageable"):
		if other is CharacterBody3D:
			ex.append((other as CharacterBody3D).get_rid())
	var pull := {"at": body.global_position, "gone": 0.0, "wet": _is_deep(body.global_position)}
	var tw := body.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tw.tween_method(func(want: float) -> void:
		while pull.gone < want and not Combat.is_dead(body):
			var step := minf(want - float(pull.gone), PULL_STEP)
			var next := _pulled(body, pull.at, way * step, ex)
			if not next.is_finite() or not pull.wet and _is_deep(next):
				pull.gone = INF      # as far as it goes
				break
			pull.at = next
			pull.gone += step
		if not Combat.is_dead(body):
			body.global_position = pull.at
			body.velocity = Vector3.ZERO, 0.0, far, time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


## Where `body` is one step on: on the ground, or as high over it as before if it flies. INF: no way.
static func _pulled(body: CharacterBody3D, at: Vector3, step: Vector3, ex: Array[RID]) -> Vector3:
	if body.get("flying") != true:
		return Standing.ground(body, at + step, ex, 1.0, 0.4)      # over a steep bit too, but down no cliff
	var space := body.get_world_3d().direct_space_state
	var next := at + step
	var under: Array = [at, next].map(func(p: Vector3) -> Dictionary:
		return space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP, p + Vector3.DOWN * 12.0, body.collision_mask, ex)))
	if under[0] and under[1]:
		next.y += clampf(under[1].position.y - under[0].position.y, -step.length(), step.length())
	return next if Standing.fits(body, next, ex) else Vector3.INF


static func _is_deep(p: Vector3) -> bool:
	var lake: float = Adventurer.water_at(p.x, p.z)
	return lake - p.y >= Adventurer.SWIM_DEPTH


## Shove with knockback info and a stagger for monsters.
static func shove_info(dir: Vector3, strength: float, stagger: bool = true) -> Dictionary:
	return {"knockback": dir.normalized() * strength, "stagger": stagger}


## Damage over time, any type: `total` spread over `ticks` in `seconds`.
static func dot(sc: SkillCaster, n: Node, total: float, type: String, ticks: int = 5, seconds: float = 4.0) -> void:
	if n == null or not is_instance_valid(n) or total <= 0.5:
		return
	var per := total / ticks
	for i in ticks:
		sc.get_tree().create_timer(seconds * (i + 1) / ticks, false).timeout.connect(
				_dot_tick.bind(weakref(sc.body), weakref(n), per, type))


static func _dot_tick(body_ref: WeakRef, target_ref: WeakRef, per: float, type: String) -> void:
	var t = target_ref.get_ref()
	var b = body_ref.get_ref()
	if not (t is Node) or Combat.is_dead(t) or not (b is Node):
		return
	Combat.deal_damage(b, t, per, {"type": type, "dot": true, "true_damage": true, "unblockable": true,
			"ability": true, "poise": 0.0, "knockback": Vector3.ZERO})


## A burst of `type` damage at a point (Inferno Heart, spore pods).
static func explode(sc: SkillCaster, at: Vector3, radius: float, mult: float, type: String) -> void:
	var col := SkillFx.FIRE if type == "fire" else (SkillFx.LIFE if type == "nature" else SkillFx.VOID)
	SkillFx.burst(sc.body, at + Vector3(0, 0.6, 0), col, radius * 0.45)
	SkillFx.ring(sc.body, at, radius, col)
	CombatSounds.play("nova", at)
	var dmg := sc.power() * mult
	for n in near(sc, at, radius):
		var to: Vector3 = (n as Node3D).global_position - at
		hit(sc, n, dmg, type, shove_info(Vector3(to.x, 0, to.z) if to.length() > 0.1 else Vector3.FORWARD, 4.0, false))


# --- Voidborn ---------------------------------------------------------------------------

static func _veilstep(sc: SkillCaster) -> bool:
	var body := sc.body
	var dir := sc.move_or_aim_dir()
	var from := body.global_position
	var to := _landing(sc, dir, 9.0, 1.0, 3.0)
	if not to.is_finite():
		return false
	SkillRuntime.state["veil_until"] = SkillRuntime.now() + 350
	SkillFx.afterimage(body, SkillFx.VOID)
	SkillFx.particles(SkillFx._parent(body), from + Vector3(0, 1, 0), SkillFx.VOID, 30, 0.7, 3.0)
	if has(&"shadow_smoke_hem"):
		SkillFx.smoke(body, from, 3.0, 2.5)
		for n in near(sc, from, 3.5):
			hold(n, 1.2)
			slow(n, 3.0)
	body.velocity = Vector3.ZERO
	body.global_position = to + Vector3(0, 0.05, 0)
	SkillFx.streak(body, from + Vector3(0, 1, 0), to + Vector3(0, 1, 0), SkillFx.VOID, 0.35, 0.3)
	SkillFx.burst(body, to + Vector3(0, 1.0, 0), SkillFx.VOID, 0.8)
	CombatSounds.play("cast", to + Vector3(0, 1.2, 0))
	if has(&"shadow_the_unlit"):
		sc.go_unseen(3.0)
	return true


static func _hollow_mark(sc: SkillCaster) -> bool:
	var t := target_in_front(sc, 20.0)
	if t == null:
		Notices.quick(_why_none(sc, 20.0, "Nothing to mark."))
		return false
	var deep := has(&"shadow_deep_mark")
	var secs := 12.0 if deep else 8.0
	t.set_meta("_hollow_mark", {"until": SkillRuntime.now() + int(secs * 1000.0), "bonus": 0.35 if deep else 0.2})
	SkillFx.sigil(t, SkillFx.VOID, secs)
	SkillFx.streak(sc.body, sc.body.global_position + Vector3(0, 1.4, 0), Combat.aim_point_of(t), SkillFx.VOID, 0.08, 0.25)
	CombatSounds.play("cast", Combat.aim_point_of(t))
	sc.pose("cast_strike", 0.25)
	return true


static func _umbral_grasp(sc: SkillCaster, boost: float) -> bool:
	var body := sc.body
	var radius := 7.0 if has(&"shadow_hungering_dark") else 5.0
	var c := body.global_position
	sc.pose("nova_strike", 0.35)
	SkillFx.ring(body, c, radius, SkillFx.VOID)
	SkillFx.spikes(body, SkillFx.ring_points(c, radius, 14), SkillFx.VOID, 1.6, Color(0.08, 0.05, 0.12), 0.015)
	CombatSounds.play("nova", c)
	var dmg := sc.power() * 1.1 * boost
	for n in near(sc, c, radius):
		hit(sc, n, dmg, "shadow")
		hold(n, 1.6)
		if has(&"shadow_hungering_dark"):
			var p: Vector3 = (n as Node3D).global_position
			drag(n, c + (p - c).normalized() * 1.6, 0.35)
	return true


static func _total_eclipse(sc: SkillCaster) -> bool:
	SkillRuntime.add_buff("total_eclipse", 8.0, {"move_speed_pct": 0.25, "dodge_cost_pct": -1.0})
	SkillFx.aura(sc.body, SkillFx.VOID, 8.0, 1.0, true)
	SkillFx.burst(sc.body, sc.body.global_position + Vector3(0, 1.0, 0), SkillFx.VOID, 2.0)
	SkillFx.ring(sc.body, sc.body.global_position, 6.0, SkillFx.VOID)
	CombatSounds.play("cast_heavy", sc.body.global_position + Vector3(0, 1.2, 0))
	Combat.events.notice.emit("Total Eclipse.")
	sc.pose("nova_wind", 0.3)
	return true


# --- Verdant ------------------------------------------------------------------------------

static func _sap_mend(sc: SkillCaster) -> bool:
	var h := sc.combatant.health
	h.heal(h.max_health * 0.10)
	sc.heal_over_time(h.max_health * 0.30, 6.0)
	SkillFx.petals(sc.body, SkillFx.LIFE, 50)
	CombatFX.glint(sc.body, SkillFx.LIFE)
	CombatSounds.play("cast", sc.body.global_position + Vector3(0, 1.2, 0))
	if has(&"life_bloomfall"):
		for key in ["_dot_burn", "_dot_bleed"]:
			if sc.body.has_meta(key):
				sc.body.remove_meta(key)
		sc.combatant.slow_until_msec = 0
		for n in sc.get_tree().get_nodes_in_group("npcs"):
			if n is Node3D and (n as Node3D).global_position.distance_to(sc.body.global_position) < 7.0:
				var nh := Combat.health_of(n)
				if nh and not nh.dead and SkillCaster.is_friend(n):
					nh.heal(nh.max_health * 0.25)
					SkillFx.petals(n as Node3D, SkillFx.LIFE, 20)
	sc.pose("cast_wind", 0.3)
	return true


static func _rootgrasp(sc: SkillCaster, boost: float) -> bool:
	var dir := sc.aim_dir()
	var strangle := has(&"life_strangling_roots")
	sc.pose("slam_strike", 0.35)
	SkillFx.spikes(sc.body, SkillFx.line_points(sc.body.global_position + dir * 0.8, dir, 8.0, 16, 0.9), SkillFx.LIFE,
			1.5, Color(0.34, 0.24, 0.13), 0.02)
	CombatSounds.play("swing_heavy", sc.body.global_position + dir * 3.0)
	var dmg := sc.power() * 1.0 * boost
	for n in in_cone(sc, dir, 8.0, 50.0):
		hit(sc, n, dmg, "nature")
		hold(n, 3.0 if strangle else 2.0)
		if strangle:
			dot(sc, n, dmg * 0.5, "nature", 3, 3.0)
	return true


## Where a pod thrown along `d` comes down: from the air it flies its usual reach, then drops.
static func _spore_lands(sc: SkillCaster, d: Vector3) -> Vector3:
	var at := sc.body.global_position
	return _pod_lands(sc, at + Vector3(0, 1.5, 0), _ground(sc, at + d * clampf(sc.aim_distance(), 4.0, 14.0)))


## Whom the pods would reach from up here: no farther than from the ground, reach and burst together.
static func _spore_foes(sc: SkillCaster) -> Array:
	return near(sc, _spore_lands(sc, aim_dir_steep(sc)), 4.0).filter(func(n: Node3D) -> bool:
		return n.global_position.distance_to(sc.body.global_position) <= 18.0 + Combat.hit_radius_of(n, 0.4))


static func _spore_burst(sc: SkillCaster, boost: float) -> bool:
	var dir := aim_dir_steep(sc)
	var dirs: Array = [dir]
	if has(&"life_overgrowth"):
		dirs = [dir.rotated(Vector3.UP, 0.42), dir, dir.rotated(Vector3.UP, -0.42)]
	sc.pose("cast_strike", 0.3)
	CombatSounds.play("cast", sc.body.global_position + Vector3(0, 1.4, 0))
	for d in dirs:
		var from := sc.body.global_position + Vector3(0, 1.5, 0)
		var land := _spore_lands(sc, d)
		_lob(sc, from, land, SkillFx.LIFE, func() -> void:
			SkillFx.smoke_tinted(sc.body, land, 4.0, Color(0.55, 0.75, 0.3))
			var dmg := sc.power() * 0.9 * boost
			for n in near(sc, land, 4.0):
				hit(sc, n, dmg, "nature")
				dot(sc, n, dmg * 0.6, "nature", 4, 4.0)
			SkillFx.burst(sc.body, land + Vector3(0, 0.5, 0), SkillFx.LIFE, 1.2)
			CombatSounds.play("nova", land))
	return true


const POD_RISE := 2.2


static func _arc(from: Vector3, to: Vector3, k: float) -> Vector3:
	return from.lerp(to, k) + Vector3(0, sin(k * PI) * POD_RISE, 0)


## `to`, or the foot of the wall the pod would fly into on its way there.
static func _pod_lands(sc: SkillCaster, from: Vector3, to: Vector3) -> Vector3:
	var ex: Array[RID] = [sc.body.get_rid()]
	for n in sc.get_tree().get_nodes_in_group("damageable"):
		if n is CollisionObject3D:
			ex.append((n as CollisionObject3D).get_rid())
	for i in 9:      # the last stretch meets the ground anyway
		var a := _arc(from, to, i / 10.0)
		var hit := sc.body.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, _arc(from, to, (i + 1) / 10.0), 1, ex))
		if hit:
			return _ground(sc, hit.position + hit.normal * 0.4 - Vector3.UP * 2.0)
	return to


## A glowing pod arcing from `from` to `to`, then `on_land`.
static func _lob(sc: SkillCaster, from: Vector3, to: Vector3, col: Color, on_land: Callable) -> void:
	var parent := SkillFx._parent(sc.body)
	var pod := Node3D.new()
	parent.add_child(pod)
	pod.global_position = from
	SpellArt.bolt(pod, col, 0.24, 0.8)
	var last := [from]
	var t := 0.45
	var tw := pod.create_tween()
	tw.tween_method(func(k: float) -> void:
		if is_instance_valid(pod):
			pod.global_position = _arc(from, to, k)
			var way: Vector3 = pod.global_position - (last[0] as Vector3)
			if way.length_squared() > 0.0001 and absf(way.normalized().y) < 0.99:
				pod.look_at(pod.global_position + way)      # its tail follows
			last[0] = pod.global_position, 0.0, 1.0, t)
	tw.tween_callback(pod.queue_free)
	tw.tween_callback(func() -> void:
		if is_instance_valid(sc) and is_instance_valid(sc.body):
			on_land.call())


static func _worldbloom(sc: SkillCaster, boost: float) -> bool:
	var at := sc.body.global_position
	SkillFx.world_tree(sc.body, _ground(sc, at - sc.aim_dir() * 1.9 + sc.aim_dir().cross(Vector3.UP) * 1.3), 10.0)      # beside you, not through you
	SkillFx.burst(sc.body, at + Vector3(0, 1.0, 0), SkillFx.LIFE, 2.2)
	CombatSounds.play("cast_heavy", at + Vector3(0, 1.0, 0))
	sc.pose("nova_wind", 0.4)
	var dmg := sc.power() * 0.45 * boost
	sc.zone(at, 10.0, 1.0, func(i: int) -> void:
		var h := sc.combatant.health
		if sc.body.global_position.distance_to(at) <= 7.0 and not h.dead:
			h.heal(h.max_health * 0.05)
		if i % 2 == 0:
			var foes := near(sc, at, 7.0)
			for n in foes:
				hit(sc, n, dmg, "nature")
				hold(n, 1.0)
			if not foes.is_empty():
				SkillFx.spikes(sc.body, SkillFx.ring_points(at, 6.5, 10), SkillFx.LIFE, 1.3, Color(0.34, 0.24, 0.13)))
	return true


# --- Argent ---------------------------------------------------------------------------------

static func _mirror_plate(sc: SkillCaster) -> bool:
	var full := has(&"metal_polished")
	var secs := 5.0 if full else 3.0
	SkillRuntime.state["mirror"] = {"charges": 5 if full else 3, "until": SkillRuntime.now() + int(secs * 1000.0), "full": full}
	SkillFx.mirror(sc.body, secs)
	CombatSounds.play("parry", sc.body.global_position + Vector3(0, 1.3, 0))
	sc.pose("block", 0.25)
	return true


static func _charge(sc: SkillCaster, boost: float) -> bool:
	var body := sc.body
	var dir := sc.move_or_aim_dir()
	var from := body.global_position
	var to := _landing(sc, dir, 8.0, 1.5, 3.0)
	if not to.is_finite():
		return false
	SkillRuntime.state["veil_until"] = SkillRuntime.now() + 250
	var dmg := sc.power() * 1.2 * boost
	var side := dir.cross(Vector3.UP).normalized()
	for n in on_line(sc, from, to, 1.4):
		var p: Vector3 = (n as Node3D).global_position
		var away := side * (1.0 if (p - from).dot(side) >= 0.0 else -1.0) + dir * 0.6
		hit(sc, n, dmg, "blunt", shove_info(away, 7.0))
	body.velocity = Vector3.ZERO
	SkillFx.afterimage(body, SkillFx.METAL)
	var tw := body.create_tween()
	tw.tween_property(body, "global_position", to + Vector3(0, 0.05, 0), 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	SkillFx.streak(body, from + Vector3(0, 1.0, 0), to + Vector3(0, 1.0, 0), SkillFx.METAL, 0.5, 0.4)
	CombatSounds.play("swing_heavy", from + Vector3(0, 1, 0), {"weight": 8.0})
	sc.pose("thrust_strike", 0.25)
	if has(&"metal_juggernaut"):
		tw.tween_callback(func() -> void:
			if is_instance_valid(sc) and is_instance_valid(body):
				SkillFx.ring(body, body.global_position, 4.0, SkillFx.METAL)
				CombatSounds.play("nova", body.global_position)
				for n in near(sc, body.global_position, 4.0):
					var to2: Vector3 = (n as Node3D).global_position - body.global_position
					hit(sc, n, dmg * 0.8, "blunt", shove_info(Vector3(to2.x, 0, to2.z), 6.0)))
	return true


static func _shrapnel(sc: SkillCaster, boost: float) -> bool:
	var dir := sc.aim_dir()
	var wide := has(&"metal_hailstorm")
	var ang := 85.0 if wide else 60.0
	SkillFx.shards(sc.body, dir, 8.0, ang, SkillFx.METAL, 18 if wide else 12)
	CombatSounds.play("crossbow_fire", sc.body.global_position + Vector3(0, 1.2, 0))
	sc.pose("thrust_strike", 0.25)
	var dmg := sc.power() * 1.0 * boost
	for n in in_cone(sc, dir, 8.0, ang):
		var to: Vector3 = (n as Node3D).global_position - sc.body.global_position
		var dealt := hit(sc, n, dmg, "pierce", shove_info(Vector3(to.x, 0, to.z), 5.0, false))
		if wide and dealt > 0.0:
			WeaponEffects._dot(sc.body, n, "bleed", dealt * 0.4)
	return true


static func _colossus(sc: SkillCaster) -> bool:
	SkillRuntime.add_buff("argent_colossus", 10.0, {"dmg_taken_pct": -0.5})
	sc.grow(1.25, 10.0)
	SkillFx.aura(sc.body, SkillFx.METAL, 10.0, 1.1, true)
	SkillFx.burst(sc.body, sc.body.global_position + Vector3(0, 1.2, 0), SkillFx.METAL, 2.2)
	SkillFx.ring(sc.body, sc.body.global_position, 6.0, SkillFx.METAL)
	CombatSounds.play("cast_heavy", sc.body.global_position + Vector3(0, 1.2, 0))
	Combat.events.notice.emit("Argent Colossus.")
	sc.pose("slam_wind", 0.35)
	return true


## Colossus: heavy swings send out a shockwave (SkillCaster listens to struck).
static func colossus_shock(sc: SkillCaster) -> void:
	var c := sc.body.global_position + sc.combatant.forward() * 1.5
	SkillFx.ring(sc.body, c, 4.0, SkillFx.METAL)
	for n in near(sc, c, 4.0):
		var to: Vector3 = (n as Node3D).global_position - c
		hit(sc, n, sc.power() * 0.6, "blunt", shove_info(Vector3(to.x, 0, to.z), 5.0))


# --- Tidebound -------------------------------------------------------------------------------

static func _undertow(sc: SkillCaster) -> bool:
	var t := target_in_front(sc, 20.0)
	if t == null:
		Notices.quick(_why_none(sc, 20.0, "Nothing in reach."))
		return false
	var body := sc.body
	var grip := has(&"water_riptide_grip")
	var pulled: Array = [t]
	if has(&"water_maelstrom"):
		for n in near(sc, t.global_position, 6.0):
			if not pulled.has(n):
				pulled.append(n)
	var front := body.global_position + sc.aim_dir() * 1.8
	SkillFx.streak(body, body.global_position + Vector3(0, 1.3, 0), Combat.aim_point_of(t), SkillFx.WATER, 0.18, 0.45)
	CombatSounds.play("cast", body.global_position + Vector3(0, 1.2, 0))
	sc.pose("cast_strike", 0.3)
	for i in pulled.size():
		var n: Node3D = pulled[i]
		var off := Vector3(randf_range(-1.2, 1.2), 0, randf_range(-1.2, 1.2)) if i > 0 else Vector3.ZERO
		drag(n, front + off, 0.32)
		hit(sc, n, sc.power() * 0.4, "frost")
		slow(n, 3.0)
		if grip:
			hold(n, 1.5)
			SkillFx.aura(n, Color(0.75, 0.92, 1.0), 1.5, 0.9, false)
		SkillFx.particles(SkillFx._parent(n), n.global_position + Vector3(0, 1, 0), SkillFx.WATER, 20, 0.6, 3.0)
	if grip:
		sc.combatant.stamina = minf(sc.combatant.stamina + 25.0, sc.combatant.max_stamina)
	return true


static func _level(d: Vector3) -> Vector3:
	return Vector3(d.x, 0, d.z).normalized() if absf(d.y) < 0.98 else Vector3.FORWARD


## Everybody the lance goes through.
static func _lance_foes(sc: SkillCaster, d: Vector3, length := -1.0) -> Array:
	var a := sc.body.global_position
	return on_line(sc, a, a + d * (length if length >= 0.0 else _clear_distance(sc, d, 25.0) + 0.6), 0.8)


static func _tidal_lance(sc: SkillCaster, boost: float) -> bool:
	var dir := aim_dir_steep(sc)
	var dirs: Array = [dir]
	if has(&"water_trident"):
		dirs = [dir.rotated(Vector3.UP, 0.21), dir, dir.rotated(Vector3.UP, -0.21)]
	var from := sc.body.global_position + Vector3(0, 1.3, 0)
	var dmg := sc.power() * 1.3 * boost
	sc.pose("thrust_strike", 0.25)
	CombatSounds.play("cast_heavy", from)
	var hit_once := {}
	for d in dirs:
		var len_ := _clear_distance(sc, d, 25.0) + 0.6
		var to := from + (d as Vector3) * len_
		SkillFx.streak(sc.body, from, to, SkillFx.WATER, 0.22, 0.45)
		SkillFx.particles(SkillFx._parent(sc.body), to, SkillFx.WATER, 16, 0.5, 3.0)
		for n in _lance_foes(sc, d, len_):
			if hit_once.has(n):
				continue
			hit_once[n] = true
			hit(sc, n, dmg, "frost", shove_info(_level(d), 3.0, true))
	return true


static func _rain_cleanse(sc: SkillCaster) -> bool:
	var body := sc.body
	for key in ["_dot_burn", "_dot_bleed"]:
		if body.has_meta(key):
			body.remove_meta(key)
	sc.combatant.slow_until_msec = 0
	var h := sc.combatant.health
	h.heal(h.max_health * 0.15)
	SkillFx.rain(body, body.global_position, 3.5, 1.6)
	CombatFX.glint(body, SkillFx.WATER)
	CombatSounds.play("cast", body.global_position + Vector3(0, 1.3, 0))
	if has(&"water_monsoon"):
		sc.heal_over_time(h.max_health * 0.2, 5.0)
		for n in near(sc, body.global_position, 6.0):
			slow(n, 3.0)
	sc.pose("nova_wind", 0.3)
	return true


static func _deluge(sc: SkillCaster, boost: float) -> bool:
	var dir := sc.aim_dir()
	SkillFx.wave(sc.body, dir, 12.0, 9.0)
	CombatSounds.play("nova", sc.body.global_position + dir * 4.0)
	sc.pose("nova_strike", 0.4)
	var dmg := sc.power() * 2.2 * boost
	for n in in_cone(sc, dir, 12.0, 120.0):
		hit(sc, n, dmg, "frost", shove_info(dir, 12.0, true))
		hold(n, 1.2)
	return true


# --- Wyrmkin -------------------------------------------------------------------------------------

static func _ember_breath(sc: SkillCaster, boost: float) -> bool:
	var dir := aim_dir_steep(sc)
	var big := has(&"dragon_dragonfire")
	var length := 9.0 if big else 6.0
	var ang := 75.0 if big else 50.0
	SkillFx.cone(sc.body, dir, length, ang, SkillFx.FIRE, 110 if big else 80, 0.13)
	CombatSounds.play("cast_heavy", sc.body.global_position + Vector3(0, 1.5, 0))
	sc.pose("cast_strike", 0.35)
	var dmg := sc.power() * 1.0 * boost
	for n in in_cone(sc, dir, length, ang):
		var dealt := hit(sc, n, dmg, "fire")
		if dealt > 0.0:
			WeaponEffects._dot(sc.body, n, "burn", dealt * (0.8 if big else 0.4))
	return true


static func _wingbeat(sc: SkillCaster, boost: float) -> bool:
	var body := sc.body
	var big := has(&"dragon_skyfall")
	var dir := sc.move_or_aim_dir()
	var max_d := 12.0 if big else 8.0
	var dist := max_d
	# Leap at whoever you face, landing just short of them.
	var prey := target_in_front(sc, max_d + 1.5, 30.0)
	if prey:
		var to_prey := prey.global_position - body.global_position
		to_prey.y = 0.0
		dir = to_prey.normalized()
		dist = clampf(to_prey.length() - 1.4 - Combat.hit_radius_of(prey), 1.0, max_d)
	var from := body.global_position
	var to := _landing(sc, dir, dist, 0.5, 4.0)
	if not to.is_finite():
		to = from      # no room ahead: up and down on the spot
	SkillFx.ring(body, from, 3.0, SkillFx.FIRE)
	SkillFx.particles(SkillFx._parent(body), from + Vector3(0, 0.5, 0), SkillFx.FIRE, 30, 0.6, 4.0)
	CombatSounds.play("swing_heavy", from + Vector3(0, 1, 0), {"weight": 6.0})
	SkillRuntime.state["veil_until"] = SkillRuntime.now() + 450
	body.velocity = Vector3.ZERO
	var t := 0.55
	var tw := body.create_tween()
	tw.tween_method(func(k: float) -> void:
		if is_instance_valid(body):
			body.global_position = from.lerp(to, k) + Vector3(0, sin(k * PI) * (3.2 if big else 2.4), 0), 0.0, 1.0, t)
	tw.tween_callback(func() -> void:
		if not is_instance_valid(sc) or not is_instance_valid(body):
			return
		var r := 7.0 if big else 3.5
		var at := body.global_position
		SkillFx.ring(body, at, r, SkillFx.FIRE)
		SkillFx.burst(body, at + Vector3(0, 0.4, 0), SkillFx.FIRE, r * 0.4)
		CombatSounds.play("nova", at)
		for n in near(sc, at, r):
			var away: Vector3 = (n as Node3D).global_position - at
			hit(sc, n, sc.power() * 1.0 * boost, "blunt", shove_info(Vector3(away.x, 0, away.z), 8.0, big))
			if big:
				hold(n, 1.0))
	sc.pose("slam_strike", t + 0.15)
	return true


static func _war_roar(sc: SkillCaster) -> bool:
	var big := has(&"dragon_terrify")
	var r := 9.0 if big else 5.0
	var secs := 12.0 if big else 8.0
	var at := sc.body.global_position
	SkillRuntime.add_buff("war_roar", secs, {"dmg_pct": 0.2})
	SkillFx.ring(sc.body, at, r, SkillFx.FIRE)
	SkillFx.ring(sc.body, at, r * 0.6, Color(1.0, 0.3, 0.15))
	SkillFx.aura(sc.body, SkillFx.FIRE, secs, 0.95, true)
	CombatSounds.play("guard_break", at + Vector3(0, 1.6, 0))
	sc.pose("nova_wind", 0.4)
	sc.shake(0.8)
	for n in near(sc, at, r):
		if Combat.combatant_of(n):
			if big:
				Combat.combatant_of(n).stagger(0.6, Vector3.ZERO)
		else:
			hold(n, 1.0)
	return true


static func _wyrms_wrath(sc: SkillCaster, boost: float) -> bool:
	var dmg := sc.power() * 0.9 * boost
	sc.pose("nova_strike", 0.4)
	Combat.events.notice.emit("Wyrm's Wrath.")
	sc.zone(sc.body.global_position, 3.0, 1.0, func(_i: int) -> void:
		var at := sc.body.global_position
		SkillFx.ring(sc.body, at, 7.0, SkillFx.FIRE)
		SkillFx.burst(sc.body, at + Vector3(0, 1.0, 0), SkillFx.FIRE, 2.0)
		SkillFx.particles(SkillFx._parent(sc.body), at + Vector3(0, 0.3, 0), SkillFx.FIRE, 90, 0.9, 9.0, 80.0,
				Vector3.UP, Vector3(0, -3, 0), 0.12)
		CombatSounds.play("nova", at)
		sc.shake(0.5)
		for n in near(sc, at, 7.0):
			var away: Vector3 = (n as Node3D).global_position - at
			var dealt := hit(sc, n, dmg, "fire", shove_info(Vector3(away.x, 0, away.z), 5.0, true))
			if dealt > 0.0:
				WeaponEffects._dot(sc.body, n, "burn", dealt * 0.5), true)
	return true
