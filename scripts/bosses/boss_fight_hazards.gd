extends Node3D
## Things a boss leaves in the world: shockwave rings, falling blasts with
## warning discs, lingering pools, halos, sweeping beams and gusts of wind. One node per boss,
## asleep while nothing is live. Every hit goes through the combat rules, so a
## roll's i-frames pass through all of it (pools just tick: don't stand there).

const WAVE_HALF := 0.55        # half the thickness of a shockwave that hurts
const WAVE_JUMP := 0.9         # feet this high above it = jumped it
const MAX_ITEMS := 48
const PERIL := Color(0.95, 0.12, 0.16)

var mob: Mob
var _items: Array[Dictionary] = []


func _ready() -> void:
	set_physics_process(not _items.is_empty())


func live_count() -> int:
	return _items.size()


func clear() -> void:
	for it in _items:
		_free(it)
	_items.clear()
	set_physics_process(false)


func _add(it: Dictionary) -> void:
	if _items.size() >= MAX_ITEMS:
		return
	_items.append(it)
	set_physics_process(true)


func _free(it: Dictionary) -> void:
	for k: String in ["node", "mark"]:
		if it.has(k) and is_instance_valid(it[k]):
			it[k].queue_free()


## A ring running out along the ground from `at`. Hits once as it passes.
func wave(at: Vector3, speed: float, reach: float, wait: float, dmg: float, info: Dictionary) -> void:
	_add({"k": "wave", "at": _ground(at), "t": -wait, "speed": speed, "reach": reach, "dmg": dmg, "info": info, "hit": {}})


## `count` blasts round the target: the first where it stands, the rest near.
## Each warns with a disc for `delay` seconds. `pool` leaves burning ground.
func rain(target: Node3D, centre: Vector3, o: Dictionary, dmg: float, info: Dictionary) -> void:
	var n := int(o.get("count", 5))
	var area := float(o.get("area", 7.0))
	for i in n:
		var off := Vector3.ZERO
		if i > 0:
			var a := TAU * (float(i) / maxf(n - 1, 1)) + randf_range(-0.3, 0.3)
			off = Vector3(cos(a), 0, sin(a)) * area * randf_range(0.45, 1.0)
		_add({"k": "blast", "at": centre + off, "t": -i * float(o.get("gap", 0.15)), "delay": float(o.get("delay", 1.0)),
			"radius": float(o.get("drop_radius", 2.4)), "dmg": dmg, "info": info, "pool": float(o.get("drop_pool", 0.0)),
			"follow": target if i == 0 else null, "spike": String(o.get("spike", ""))})


## Ground that hurts every half second while you stand in it.
func pool(at: Vector3, radius: float, seconds: float, dmg: float, type: StringName) -> void:
	_add({"k": "pool", "at": _ground(at), "t": 0.0, "life": seconds, "radius": radius, "dmg": dmg, "tick": 0.5, "type": type})


## Everything between `inner` and `outer` is struck at once: the safe spot is
## right under the boss (MobTelegraphs shows the ring during the windup).
func halo(at: Vector3, inner: float, outer: float, dmg: float, info: Dictionary) -> void:
	var g := _ground(at)
	MobFx.shockwave(mob.get_parent_node_3d(), g, outer, _col())
	MobFx.shockwave(mob.get_parent_node_3d(), g, inner, _col())
	mob._shake_players(0.25, outer * 2.0)
	for t in _foes():
		var d := _dist(t, g)
		if d > inner and d < outer:
			_hit(t, g, dmg, info, 8.0)


## The wind itself, `count` lanes `apart` metres from each other: the ground shows where it
## will run and which way, `delay` seconds ahead, then it comes and carries you along with it.
## For the first `aim` seconds nothing shows yet but the cloak, and the lanes still follow whoever they are meant for.
func gust(t: Node3D, dir: Vector3, o: Dictionary, dmg: float, info: Dictionary) -> void:
	var n := int(o.get("count", 1))
	var side := dir.cross(Vector3.UP)
	for i in n:
		_add({"k": "gust", "t": -float(o.get("gap", 0.0)) * i, "delay": float(o.delay), "aim": float(o.get("aim", 0.0)), "follow": t, "at": t.global_position,
			"off": side * (float(i) - (n - 1) * 0.5) * float(o.get("apart", 0.0)), "dir": dir, "len": float(o.get("reach", 24.0)), "half": float(o.radius),
			"speed": float(o.get("run", 24.0)), "dmg": dmg, "knock": float(o.knockback), "info": info, "n": int(o.get("_n", -1)), "hit": {}})


## A beam that swings across `arc` degrees in front over `dur` seconds.
func beam(a: Dictionary, dmg: float, info: Dictionary) -> void:
	var side := 1.0 if randf() < 0.5 else -1.0
	_add({"k": "beam", "t": 0.0, "dur": float(a.dur), "arc": deg_to_rad(float(a.arc)) * side, "len": float(a.range),
		"yaw": mob.global_rotation.y, "n": int(a.get("_n", 0)), "dmg": dmg, "info": info, "hit": {}})


func _physics_process(delta: float) -> void:
	if not is_instance_valid(mob):
		queue_free()
		return
	var foes := _foes()
	var i := 0
	while i < _items.size():
		var it := _items[i]
		it.t += delta
		var alive := true
		match it.k:
			"wave":
				alive = _tick_wave(it, foes)
			"blast":
				alive = _tick_blast(it, foes)
			"pool":
				alive = _tick_pool(it, foes, delta)
			"beam":
				alive = _tick_beam(it, foes)
			"gust":
				alive = _tick_gust(it, foes)
		if i >= _items.size() or not is_same(_items[i], it):
			_free(it)          # a hit ended the fight and cleared the list
			break
		if alive:
			i += 1
		else:
			_free(it)
			_items.remove_at(i)
	if _items.is_empty():
		set_physics_process(false)


func _tick_wave(it: Dictionary, foes: Array) -> bool:
	if it.t < 0.0:
		return true
	var r: float = it.t * it.speed
	if r > it.reach:
		return false
	if not it.has("node"):
		it["air"] = it.info.get("air", false)
		it["node"] = SpellArt.gust_ring(self, it.at) if it.air else SpellArt.wall(self, it.at - Vector3(0, 0.1, 0), _col())
		it["mark"] = SpellArt.floor_mark(self, it.at, it.reach, _col(), 0.45)
	var far := r / float(it.reach)
	(it.node as Node3D).scale = Vector3(maxf(r, 0.1), 1.35 - 0.45 * far, maxf(r, 0.1))
	((it.node as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("fade" if it.air else "power", 1.0 - smoothstep(0.88, 1.0, far))
	if it.mark:
		var m: ShaderMaterial = it.mark.material_override
		m.set_shader_parameter("front", far)
		m.set_shader_parameter("fade", 1.0 - smoothstep(0.7, 1.0, far))
	for t in foes:
		var up: float = t.global_position.y - it.at.y
		if it.hit.has(t) or up > WAVE_JUMP or up < -3.0:
			continue
		if absf(_dist(t, it.at) - r) < WAVE_HALF and not mob._shielded(t, it.at + Vector3(0, 0.5, 0)) and not mob._shielded(t, mob._breast()):
			it.hit[t] = true       # rolled through or not, this ring is done with you
			_hit(t, it.at, it.dmg, it.info, 7.0)
	return true


func _tick_blast(it: Dictionary, foes: Array) -> bool:
	if it.t < 0.0:
		return true
	if not it.has("node"):
		# The first one marks where you are now, not where you were.
		if it.follow != null and is_instance_valid(it.follow):
			it.at = it.follow.global_position
		it.at = _ground(it.at)
		it["node"] = _disc(it.at, it.radius, Color(PERIL, 0.35))
	(it.node as Decal).modulate.a = 0.45 + 0.55 * clampf(it.t / it.delay, 0.0, 1.0)
	MobTelegraphs.glow(it.node)
	if it.spike == "shell" and not it.has("drop") and it.t > it.delay - 0.55:
		it["drop"] = true
		MobFx.shell_drop(mob.get_parent_node_3d(), it.at, it.radius, it.delay - it.t)
	if it.t < it.delay:
		return true
	if it.spike != "":
		MobFx.spikes(mob.get_parent_node_3d(), it.at, it.radius, _col(), it.spike)
		CombatSounds.play("slam", it.at, {"pitch": 1.1, "volume_db": -4.0})
	else:
		MobFx.shockwave(mob.get_parent_node_3d(), it.at, it.radius, _col())
	if it.pool > 0.0:
		pool(it.at, it.radius, it.pool, it.dmg * 0.25, it.info.type)
	for t in foes:
		if _dist(t, it.at) <= it.radius and absf(t.global_position.y - it.at.y) < 2.5:
			_hit(t, it.at, it.dmg, it.info, 6.0)
	return false


func _tick_pool(it: Dictionary, foes: Array, delta: float) -> bool:
	if not it.has("node"):
		it["node"] = SpellArt.floor_mark(self, it.at, it.radius, _col(), 1.0, 0.7, 1.0)
		var k := SpellArt.school(_col())
		SpellArt.puffs(self, it.at + Vector3(0, 0.15, 0), k, {"amount": int(6 + it.radius * 5), "life": 0.9, "seconds": maxf(it.life - 0.9, 0.2), "speed": 0.7,
			"spread": 20.0, "gravity": Vector3(0, 1.2, 0), "size": {SpellArt.FIRE: 0.6, SpellArt.VOID: 0.6, SpellArt.METAL: 0.06}.get(k, 0.18), "tint": _col(),
			"box": Vector3(it.radius * 0.6, 0.05, it.radius * 0.6)})
	var left: float = it.life - it.t
	if it.node:
		((it.node as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("fade", clampf(left * 1.5, 0.0, 1.0))
	it.tick -= delta
	if it.tick <= 0.0:
		it.tick = 0.5
		for t in foes:
			if _dist(t, it.at) <= it.radius and absf(t.global_position.y - it.at.y) < 1.2:
				mob.deal_damage_to(t, it.dmg, {"type": it.type, "unblockable": true, "dot": true, "poise": 0.0})
	return left > 0.0


func _tick_beam(it: Dictionary, foes: Array) -> bool:
	# Broken out of the move: the beam goes out.
	if it.t > it.dur or int(mob._attack.get("_n", -1)) != it.n:
		return false
	var at := mob.global_position
	var yaw: float = it.yaw + it.arc * (it.t / it.dur - 0.5)
	var dir := Vector3(-sin(yaw), 0, -cos(yaw))
	var from := mob.collision_size().x * 0.6
	if not it.has("node"):
		it["node"] = SpellArt.trail(self, _col(), it.len, 1.5)
		((it.node as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("thin", 0.0)
		((it.node as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("kind", SpellArt.LIGHT)      # a beam burns, whatever its colour
	var n: Node3D = it.node
	n.global_transform = Transform3D(Basis(dir.cross(Vector3.UP), dir * float(it.len), Vector3.UP),
		at + Vector3(0, 0.9, 0) + dir * (from + it.len * 0.5))
	for t in foes:
		var to: Vector3 = t.global_position - at
		if it.t < float(it.hit.get(t, 0.0)) or to.y > 1.6 or to.y < -2.0:
			continue
		to.y = 0.0
		var along := to.dot(dir)
		if along > 0.0 and along < from + it.len and (to - dir * along).length() < 0.8 and not mob._shielded(t, at + Vector3(0, 0.9, 0)):
			it.hit[t] = it.t + 0.8
			_hit(t, at, it.dmg, it.info, 6.0)
	return true


func _tick_gust(it: Dictionary, foes: Array) -> bool:
	var t: float = it.t
	# Knocked out of it before it came: there is no wind.
	if t < it.delay and int(it.n) >= 0 and int(mob._attack.get("_n", -1)) != int(it.n):
		return false
	var dir: Vector3 = it.dir
	if t < it.aim:                    # only the cloak tells, so far
		if is_instance_valid(it.follow):
			it.at = it.follow.global_position
		return true
	if not it.has("node"):
		it["mid"] = _ground(it.at + it.off)
		it["node"] = SpellArt.lane(self, it.mid, dir, it.half, it.len, MobTelegraphs.COL_HEAVY)
		it["run"] = randf() * 4.0
	var on: ShaderMaterial = (it.node as MeshInstance3D).material_override
	var k := clampf((t - it.aim) / maxf(float(it.delay) - it.aim, 0.05), 0.0, 1.0)
	it.run += get_physics_process_delta_time() * lerpf(5.0, 15.0, k)
	on.set_shader_parameter("run", it.run)
	on.set_shader_parameter("near", k)
	if t < it.delay:
		on.set_shader_parameter("fade", smoothstep(0.0, 0.18, t - it.aim))
		return true
	var gone: float = (t - it.delay) * it.speed
	var from: Vector3 = it.mid - dir * float(it.len) * 0.5
	if not it.has("mark"):
		it["mark"] = SpellArt.gust(self, from, dir, float(it.half) * 2.3, 2.6)
		var long: float = float(it.len) / float(it.speed)
		SpellArt.puffs(self, from + Vector3(0, 0.7, 0), SpellArt.METAL, {"amount": 26, "life": long * 1.1, "seconds": 0.25, "slow": it.speed * 0.7, "speed": it.speed * 1.05,
			"dir": dir, "spread": 3.0, "size": 0.05, "stretch": 5.0, "damping": 0.0, "box": Vector3(it.half * 0.8, 0.6, it.half * 0.8), "tint": _col()})
		MobFx.dust(self, from + dir * 2.0, Color(0.66, 0.62, 0.55), float(it.half), 12)
		CombatSounds.play("swing_great", it.mid + Vector3(0, 1.0, 0), {"pitch": 0.42, "volume_db": 5.0})      # a great slow blade of air
	var far := gone / float(it.len)
	var m: MeshInstance3D = it.mark
	m.global_position = from + dir * gone
	(m.material_override as ShaderMaterial).set_shader_parameter("fade", smoothstep(0.0, 0.12, far) * (1.0 - smoothstep(0.85, 1.0, far)))
	on.set_shader_parameter("fade", 1.0 - smoothstep(0.1, 0.9, far))
	for f in foes:
		var to: Vector3 = f.global_position - from
		if it.hit.has(f) or absf(to.y) > 2.5 or absf(to.dot(dir.cross(Vector3.UP))) > it.half or absf(to.dot(dir) - gone) > 1.4:
			continue
		it.hit[f] = true
		var i: Dictionary = (it.info as Dictionary).duplicate()
		i["knockback"] = dir * float(it.knock) + Vector3(0, 3.0, 0)
		mob.deal_damage_to(f, it.dmg, i)
		var c := Combat.combatant_of(f)
		if c and not (i.get("dodged", false) or i.get("blocked", false) or i.get("parried", false) or i.get("refused", false)):
			c._push = dir * float(it.knock)      # it does not strike and stop: it carries you
			c._push_w = 1.4
	return far < 1.0


# --- helpers ---------------------------------------------------------------------

func _hit(t: Node3D, from: Vector3, dmg: float, info: Dictionary, knock: float) -> void:
	var i := info.duplicate()
	i["knockback"] = Mob._flat(t.global_position - from).normalized() * knock + Vector3(0, 2.0, 0)
	mob.deal_damage_to(t, dmg, i)


func _foes() -> Array:
	var out: Array = []
	for t in mob._hostiles():
		if mob._valid_target(t):
			out.append(t)
	return out


func _dist(t: Node3D, at: Vector3) -> float:
	return Vector2(t.global_position.x - at.x, t.global_position.z - at.z).length()


func _col() -> Color:
	return mob.fight.color() if mob.fight else Color(1, 0.6, 0.3)


func _ground(p: Vector3) -> Vector3:
	var y := mob.global_position.y
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, y + 3.0, p.z), Vector3(p.x, y - 8.0, p.z), 1)
	var skip: Array[RID] = [mob.get_rid()]
	for t in mob._hostiles():
		if t is CollisionObject3D:
			skip.append(t.get_rid())
	q.exclude = skip
	var hit := mob.get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position if hit else Vector3(p.x, y, p.z)


func _disc(at: Vector3, radius: float, col: Color) -> Decal:
	var d := Decal.new()
	d.texture_albedo = MobTelegraphs._disc_tex(MobTelegraphs.Line.BARBED if Color(col, 1.0) == PERIL else MobTelegraphs.Line.DOUBLE)
	d.modulate = col
	d.size = Vector3(radius * 2.0, 2.0, radius * 2.0)
	MobTelegraphs.light_up(d)
	add_child(d)
	d.global_position = at
	return d
