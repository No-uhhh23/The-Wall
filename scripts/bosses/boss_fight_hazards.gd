extends Node3D
## Things a boss leaves in the world: shockwave rings, falling blasts with
## warning discs, lingering pools, halos and sweeping beams. One node per boss,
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
			"follow": target if i == 0 else null})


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
		it["node"] = SpellArt.wall(self, it.at - Vector3(0, 0.1, 0), _col())
		it["mark"] = SpellArt.floor_mark(self, it.at, it.reach, _col(), 0.45)
	var far := r / float(it.reach)
	(it.node as Node3D).scale = Vector3(maxf(r, 0.1), 1.35 - 0.45 * far, maxf(r, 0.1))
	((it.node as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("power", 1.0 - smoothstep(0.88, 1.0, far))
	if it.mark:
		var m: ShaderMaterial = it.mark.material_override
		m.set_shader_parameter("front", far)
		m.set_shader_parameter("fade", 1.0 - smoothstep(0.7, 1.0, far))
	for t in foes:
		var up: float = t.global_position.y - it.at.y
		if it.hit.has(t) or up > WAVE_JUMP or up < -3.0:
			continue
		if absf(_dist(t, it.at) - r) < WAVE_HALF:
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
	if it.t < it.delay:
		return true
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
		if along > 0.0 and along < from + it.len and (to - dir * along).length() < 0.8:
			it.hit[t] = it.t + 0.8
			_hit(t, at, it.dmg, it.info, 6.0)
	return true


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
	d.texture_albedo = MobTelegraphs._disc_tex()
	d.modulate = col
	d.size = Vector3(radius * 2.0, 2.0, radius * 2.0)
	MobTelegraphs.light_up(d)
	add_child(d)
	d.global_position = at
	return d
