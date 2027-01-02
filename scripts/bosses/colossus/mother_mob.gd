extends Mob
## The Leafmother as a fight. She is rooted: nothing here walks. The Mob only turns (a little), chooses and times her
## blows with BossFight; her hands do them (mother_body.gd), and a hand that lies on the ground is what a sword can reach.
##
##   bark (the root she sits in)   always in reach, hardly feels it
##   a hand on the ground          after every slam, a second or two
##   the hollow in her breast      for bows and spells, far better once the ribs stand open (second stage on)
##   her heart                     break her stance: she falls forward and it rolls out at your feet for some seconds
##
## Own kinds: palm (one hand comes down where you stand), fists (both, with a ring to jump), sweep (an arm across the
## ground: roll through), cry (the last stage: ring after ring). The rest are the ordinary ones, out of roots and leaves.

const Body := preload("res://scripts/bosses/colossus/mother_body.gd")
const EARTH := Color(1.35, 1.12, 0.90)     # (the paint it tints is dark)
const DOWN_SEC := 7.5                # how long she lies there
const NEAREST := 9.5                 # metres from her middle a hand comes down at the least, and at the most
const FARTHEST := 23.5
const WIDE := 1.75                   # rad to each side she reaches
const PARTS := {"bark": 0.34, "hand": 1.0, "arm": 0.55, "hollow": 0.6, "open": 1.25, "face": 1.1, "heart": 1.9}

var body: Body
var place: Node3D                    # the ground she sits on: her own space
var ground: Node3D                   # the same, or a spot of its own when she stands nowhere (tests)
var base_yaw := 0.0                  # what she looks along when nobody is there
var down := false                    # fallen forward, heart out

var _mark: Node3D                    # the disc where a hand will land
var _aim_at := Vector3.ZERO          # ... in her own space
var _arm_i := 0
var _hit_list := {}
var _down_t := 0.0
var _fall_to := 1.0                  # which side she falls to: +1 her right
var _trail_t := 0.0
var _trail_n := 0
var _ray_at := Vector3.INF
var _ray := Vector2.ZERO


func _ready() -> void:
	super()
	base_yaw = rotation.y
	ground = place
	if ground == null:
		ground = Node3D.new()
		ground.top_level = true
		add_child(ground)
		ground.global_transform = global_transform
	if body == null:
		body = Body.new()
		ground.add_child(body)
		body.build(Body.meshes(), func() -> void: pass)
	set_meta(&"own_fight", true)     # each player's own (scripts/net/shared_mobs.gd)
	stay_put = true
	if fight:
		fight.stage_changed.connect(func(n: int, _name: String) -> void: set_phase(n))
		fight.engaged_changed.connect(func(on: bool) -> void:
			if on:
				set_phase(fight.stage))


# ------------------------------------------------------------------ rooted

func _move(_desired: Vector3, face: Variant, delta: float) -> void:
	velocity = Vector3.ZERO
	if face != null:
		_face(face, delta, 3.0)
	_last_yaw = rotation.y


func _face(point: Vector3, delta: float, rate: float) -> void:
	var to := _flat(point - global_position)
	if to.length() < 0.5:
		return
	var off := clampf(angle_difference(base_yaw, atan2(-to.x, -to.z)), -WIDE, WIDE)
	rotation.y = lerp_angle(rotation.y, base_yaw + off, 1.0 - exp(-minf(rate, 4.0) * delta))


func _mind_perch() -> void: pass
func _maybe_evade() -> void: pass
func _shoulder_out(_delta: float) -> void: pass
func _is_beyond_me() -> bool: return false
func _must_wait(_dist: float) -> bool: return false
func _rushes(_a: Dictionary) -> bool: return false
func _shielded(_t: Node3D, _from: Vector3) -> bool: return false
func plate_due() -> bool: return false
func collision_size() -> Vector2: return Vector2(4.5, 14.0)
func _dust_color() -> Color: return Color(0.34, 0.27, 0.19)


func _far_steps() -> int:
	return 1


## Behind her shoulders only what comes out of the ground reaches you, and the leaves.
func _choose_attack(dist: float) -> Dictionary:
	var to := _flat(target.global_position - global_position)
	var off := absf(angle_difference(base_yaw, atan2(-to.x, -to.z)))
	if off < WIDE - 0.1:
		return super(dist)
	var held := {}
	for a: Dictionary in def.attacks:
		if a.get("hands", false):
			held[a.id] = _cooldowns.get(a.id, 0.0)
			_cooldowns[a.id] = 99.0
	var got := super(dist)
	for id: String in held:
		_cooldowns[id] = held[id]
	return got


# ------------------------------------------------------------------ where she can be hit

## [what, from, to, radius] in the world.
func _limbs() -> Array:
	var out := []
	if body == null:
		return out
	if down and body.now("spill") > 0.5:
		out.append(["heart", body.heart.global_position, body.heart.global_position, 2.5])
	for i in 2:
		out.append(["hand", body.hands[i].global_transform * Vector3(0, 0, 1.0), body.hands[i].global_transform * Vector3(0, 0, -3.4), 1.0])
		out.append(["arm", body.hands[i].global_transform * Vector3(0, 0, 2.0), body.elbow(i), 0.9])
	out.append(["face", body.eyes_at(), body.eyes_at(), 1.9])
	out.append(["open" if body.now("ribs") > 0.5 else "hollow", body.hollow(), body.hollow(), 2.3])
	return out


func part_hit(a: Vector3, b: Vector3, wide := 0.0) -> Dictionary:
	var best := {}
	var near := INF
	for l: Array in _limbs():
		var q := Geometry3D.get_closest_points_between_segments(a, b, l[1], l[2] + Vector3(0, 0.01, 0))
		if q[0].distance_to(q[1]) < float(l[3]) + wide and a.distance_to(q[0]) < near:
			near = a.distance_to(q[0])
			best = {"at": q[0].move_toward(a, sqrt(maxf(0.0, pow(float(l[3]), 2) - q[0].distance_squared_to(q[1])))), "on": null}
	return best


## Of hands on the ground, the heart at your feet and the roots: whichever is nearest. x how far off, y which way.
func nearest_part(from: Vector3) -> Vector2:
	var best := _roots(from)
	for l: Array in _limbs():
		if not l[0] in ["heart", "hand"]:
			continue
		var at := Geometry3D.get_closest_point_to_segment(Vector3(from.x, l[1].y, from.z), l[1], l[2])
		if at.y - from.y > 2.9:
			continue
		var to := _flat(at - from)
		var d := to.length() - float(l[3])
		if d < best.x + (0.6 if l[0] == "heart" else 0.15):
			best = Vector2(d, atan2(to.x, to.z))
	return best


func _roots(from: Vector3) -> Vector2:
	if from.distance_squared_to(_ray_at) < 0.01:
		return _ray
	_ray_at = from
	var to := _flat(global_position - from)
	var q := PhysicsRayQueryParameters3D.create(from + Vector3(0, 0.9, 0), global_position + Vector3(0, 0.9, 0))
	q.exclude = [get_rid()] + _people()
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	_ray = Vector2((_flat(hit.position - from).length() if hit else maxf(0.0, to.length() - 9.0)), atan2(to.x, to.z))
	return _ray


func _people() -> Array[RID]:
	var out: Array[RID] = []
	for t in _hostiles():
		if t is CollisionObject3D:
			out.append(t.get_rid())
	return out


## What a blow lands on: a shot says where it struck, a sword strikes what is nearest.
func _struck(attacker: Node, info: Dictionary) -> String:
	var at := Vector3.INF
	if info.get("at") is Vector3:
		at = info.at
	elif attacker is Node3D and is_instance_valid(attacker):
		var from := (attacker as Node3D).global_position
		var n := nearest_part(from)
		at = from + Vector3(sin(n.y), 0, cos(n.y)) * maxf(n.x, 0.0) + Vector3(0, 0.8, 0)
	else:
		return "bark"
	var best := "bark"
	var near := 1.3
	for l: Array in _limbs():
		var d := Geometry3D.get_closest_point_to_segment(at, l[1], l[2]).distance_to(at) - float(l[3])
		if d < near:
			near = d
			best = l[0]
	return best


func incoming_damage_mult(attacker: Node, info: Dictionary) -> float:
	var m := super(attacker, info)
	var part := _struck(attacker, info)
	info["part"] = part
	var k: float = PARTS[part]
	info["poise"] = float(info.get("poise", 10.0)) * (k if part != "hand" else 1.5)
	if part == "bark" and not info.get("dot", false):
		info["guarded"] = true
	return m * k


func aim_point() -> Vector3:
	if body == null:
		return global_position + Vector3(0, 7, 0)
	return body.heart.global_position if down else body.hollow()


func _breast() -> Vector3:
	return body.hollow() if body else super()


func _guard_fx() -> void:      # bark: no shield to ring
	pass


func take_damage(amount: float, source: Node = null, info: Dictionary = {}) -> void:
	if not ai_enabled and state != State.DEAD and place:
		place.struck(source)
	super(amount, source, info)
	if body and state != State.DEAD:
		body.flinch(clampf(amount / max_health * 9.0, 0.04, 0.5) * (1.0 if info.get("part", "") != "bark" else 0.3))


# ------------------------------------------------------------------ down, up, dead

func stagger(seconds: float) -> void:
	var long := fight != null and is_equal_approx(seconds, fight.BREAK_SEC)
	super(DOWN_SEC if long else seconds)
	if long and state == State.STAGGER:
		_drop_mark()
		down = true
		_down_t = 0.0
		var to := _local(target.global_position) if _valid_target(target) else Vector3(0, 0, -17)
		var a := clampf(atan2(to.x, -to.z), -0.55, 0.55)
		_fall_to = _fall_side()      # beside you, not on you
		a -= _fall_to * 0.13
		var d := clampf(Vector2(to.x, to.z).length() - 2.5, 15.5, 18.0)
		var at := Vector3(sin(a) * d, 0, -cos(a) * d)
		at.y = _height(at) + 2.1
		body.spill_to(at)
		CombatSounds.play("nova", body.hollow(), {"pitch": 0.6})


func _die(killer: Node = null, info: Dictionary = {}, amount: float = 0.0) -> void:
	_drop_mark()
	down = false
	# What she leaves falls before her, not into the roots.
	var front := Vector3(0, 0, -19.5)
	front.y = _height(front)
	global_position = ground.to_global(front)
	super(killer, info, amount)


func _physics_dead(_delta: float) -> void:
	if -_state_t > minf(6.0, corpse_time):
		queue_free()      # her body stays: it is the place's


func _exit_tree() -> void:
	_drop_mark()


# ------------------------------------------------------------------ her hands

func _physics_step(delta: float) -> void:
	super(delta)
	if place == null:
		body.tick(delta)
	if state == State.DEAD or not (ai_enabled or place == null):
		return
	if state in [State.CHASE, State.ATTACK, State.STAGGER] and _valid_target(target) and target.is_in_group("players") and not target.is_in_group("friends"):
		PlayerCombatInput.giant_until = Engine.get_physics_frames() + 30
	body.look_at_point = target.global_position + Vector3(0, 1.4, 0) if _valid_target(target) else Vector3.INF
	var off := angle_difference(base_yaw, rotation.y)
	if down:
		_down_t += delta
		if state != State.STAGGER:
			down = false
			body.aim("spill", 0.0, 3.2)
			_shove_off()
		else:
			_lie()
			return
	if state != State.ATTACK or _attack.is_empty():
		_guard(off)
	_clear_hands()


## Between blows: bent over you, both hands on the ground like somebody about to get up.
func _guard(off: float, eager := 2.6) -> void:
	_drop_mark()
	var s: int = fight.stage if fight else 1
	body.aim("lean", 0.20 + 0.05 * s, eager)
	body.aim("twist", off * 0.62, eager)
	body.aim("turn", off * 0.30, eager)
	body.aim("roll", 0.0, eager)
	body.aim("tilt", sin(_state_t * 0.5) * 0.06, eager)
	body.aim("nod", -0.12, eager)
	for i in 2:
		var sd := 1.0 if i == 0 else -1.0
		var a := off * -0.6 + sd * 0.72
		var at := Vector3(sin(a) * 15.5, 0, -cos(a) * 15.5)
		at.y = _height(at) + 2.4
		body.hand(i, at, Body.held(Vector3(-sd * 0.25, -1, 0.1), Vector3(sin(a) + sd * 0.2, 0.0, -cos(a))), 0.42, eager)


## Away from whoever stands there.
func _fall_side() -> float:
	return -1.0 if _valid_target(target) and _local(target.global_position).x > 0.0 else 1.0


func _lie() -> void:
	var a := _down_t
	var sd0 := 1.0 if _fall_to > 0.0 else -1.0
	var hit := smoothstep(0.0, 1.0, clampf(a / 1.0, 0.0, 1.0))
	body.aim("lean", 2.02, 3.4 if a < 1.2 else 1.8)
	body.aim("nod", 0.55, 3.0)
	body.aim("tilt", -sd0 * 0.55, 3.0)
	body.aim("twist", -sd0 * 0.62, 3.0)
	body.aim("turn", sd0 * 0.75, 3.0)
	body.aim("roll", sd0 * 0.16, 3.0)
	body.aim("ribs", 1.0, 7.0)
	body.aim("eyes", 0.45, 5.0)
	if a > 0.45:
		body.aim("spill", 1.0, 3.6)
	for i in 2:      # one arm gives way under her, the other is flung out
		var sd := 1.0 if i == 0 else -1.0
		var at := (Vector3(sd * 12.5, 0, -7.0) if sd == sd0 else Vector3(sd * 13.0, 0, -13.0))
		at.y = _height(at) + 1.1
		body.hand(i, at, Body.held(Vector3.DOWN, Vector3(sd * 0.9, 0, -0.5 - 0.5 * hit)), 0.25, 6.0)
	if a - get_physics_process_delta_time() < 0.75 and a >= 0.75:
		_boom(Vector3(0, 0, -14), 7.0, 0.5)
	if _state_t < 1.3:      # she gathers it up before she rises
		body.aim("spill", 0.0, 3.4)
		body.aim("eyes", 1.0, 3.0)


func _shove_off() -> void:
	body.aim("ribs", 1.0 if fight and fight.stage >= 2 else 0.0, 3.0)
	body.aim("eyes", 1.0, 4.0)


func _update_attack(delta: float) -> Vector3:
	var a := _attack
	var was := _attack_t
	super(delta)
	if a.is_empty() or _attack != a or body == null:
		if _attack.is_empty():
			_drop_mark()
		return Vector3.ZERO
	var t := _attack_t
	var w := float(a.windup)
	var s := float(a.strike)
	var off := angle_difference(base_yaw, rotation.y)
	match String(a.kind):
		"palm":
			_palm(a, t, was, w, s, off)
		"fists":
			_fists(a, t, was, w, s, off)
		"sweep":
			_sweep(a, t, was, w, s, off)
		"cry":
			_cry(a, t, was, w, s, off)
		"line", "spokes", "rain":
			_delve(a, t, was, w, s, off)
		_:
			_shake_crown(a, t, was, w, s, off)
	return Vector3.ZERO


func _on_strike() -> void:
	if not String(_attack.kind) in ["palm", "fists", "sweep", "cry"]:
		super()


func _start_attack(src: Dictionary, windup_scale := 1.0) -> void:
	_drop_mark()
	super(src, windup_scale)
	_hit_list = {}
	_trail_t = 0.0
	if _valid_target(target):
		var to := _local(target.global_position).rotated(Vector3.UP, 0.0)
		_arm_i = 0 if to.x >= 0.0 else 1
		if src.get("other", false):      # the second of two comes from the other side
			_arm_i = 1 - int(src.get("_was", _arm_i))
	_aim_at = _reach(target.global_position) if _valid_target(target) else Vector3(0, 0, -16)


## Where a hand can come down for somebody standing at `who` (own space, on the ground).
func _reach(who: Vector3) -> Vector3:
	var to := _local(who)
	var d := clampf(Vector2(to.x, to.z).length(), NEAREST, FARTHEST)
	var a := clampf(atan2(to.x, -to.z), -WIDE, WIDE)
	var at := Vector3(sin(a) * d, 0, -cos(a) * d)
	at.y = _height(at)
	return at


func _palm(a: Dictionary, t: float, was: float, w: float, s: float, off: float) -> void:
	var r := float(a.radius)
	var i := _arm_i
	var sd := 1.0 if i == 0 else -1.0
	var lock := w * 0.72
	if t < lock and _valid_target(target):
		_aim_at = _aim_at.lerp(_reach(target.global_position), 1.0 - exp(-9.0 * get_physics_process_delta_time()))
	_show_mark(r, clampf(t / w, 0.0, 1.0), t >= lock)
	var way := Vector3(_aim_at.x, 0, _aim_at.z).normalized()
	var palm_at := _aim_at - way * 1.2
	if t < w:
		var k := smoothstep(0.0, 1.0, t / lock)
		body.aim("lean", 0.10 - 0.44 * k, 3.6)
		body.aim("twist", off * 0.6 - sd * 1.15 * k, 3.8)
		body.aim("roll", sd * 0.30 * k, 3.6)
		_strain(was, t, w * 0.35)
		body.hand(i, way * (5.5 - 7.0 * k) + way.cross(Vector3.UP) * sd * 14.0 + Vector3(0, 21.0 + 3.0 * k, 0), Body.held(Vector3(way.x, -0.5, way.z), way * -0.25 + way.cross(Vector3.UP) * sd * 0.45 + Vector3(0, 1, 0)), 0.30 - 0.34 * k, 5.0)
	elif t < w + s + float(a.hold):
		body.aim("lean", 1.18, 17.0)
		body.aim("twist", off * 0.8 + sd * 0.38, 13.0)
		body.aim("roll", -sd * 0.20, 13.0)
		body.hand(i, palm_at + Vector3(0, 1.0, 0), Body.held(Vector3.DOWN, way), 0.02, 30.0)
	else:
		_lift(i, sd, off)
	body.aim("turn", off * 0.35, 5.0)
	body.aim("nod", -0.25, 5.0)
	_brace(1 - i, off)
	if was < w + s and t >= w + s:
		_boom(_aim_at, r, 0.35)
		_slam_at(ground.to_global(_aim_at), r, float(a.damage) * _damage_mult, float(a.knockback))
		_drop_mark()
		if fight:
			fight._aftershock(a, ground.to_global(_aim_at))


func _fists(a: Dictionary, t: float, was: float, w: float, s: float, off: float) -> void:
	var r := float(a.radius)
	var lock := w * 0.66
	if t < lock and _valid_target(target):
		_aim_at = _aim_at.lerp(_reach(target.global_position), 1.0 - exp(-7.0 * get_physics_process_delta_time()))
	_show_mark(r, clampf(t / w, 0.0, 1.0), t >= lock)
	var way := Vector3(_aim_at.x, 0, _aim_at.z).normalized()
	var across := way.cross(Vector3.UP)
	for i in 2:
		var sd := 1.0 if i == 0 else -1.0
		if t < w:
			var k := smoothstep(0.0, 1.0, t / lock)
			body.hand(i, way * 9.5 + across * sd * (9.0 - 2.5 * k) + Vector3(0, 23.5 + 2.5 * k, 0), Body.held(Vector3(way.x * 0.5, -0.6, way.z * 0.5), way * 0.4 + Vector3(0, 1, 0)), 1.25, 4.2)
		elif t < w + s + float(a.hold):
			body.hand(i, _aim_at - way * 1.0 + across * sd * 2.1 + Vector3(0, 1.5, 0), Body.held(Vector3.DOWN, way), 1.35, 28.0)
		else:
			_lift(i, sd, off)
	body.aim("lean", lerpf(0.1, -0.42, smoothstep(0.0, 1.0, t / lock)) if t < w else 1.24, 3.5 if t < w else 16.0)
	body.aim("twist", off * 0.75, 5.0)
	body.aim("nod", 0.15 if t < w else -0.3, 5.0)
	_strain(was, t, w * 0.35)
	if was < w + s and t >= w + s:
		_boom(_aim_at, r, 0.55)
		_slam_at(ground.to_global(_aim_at), r, float(a.damage) * _damage_mult, float(a.knockback))
		_drop_mark()
		if fight:
			fight._aftershock(a, ground.to_global(_aim_at))


func _sweep(a: Dictionary, t: float, was: float, w: float, s: float, off: float) -> void:
	var i := _arm_i
	var sd := 1.0 if i == 0 else -1.0
	var mid := atan2(_aim_at.x, -_aim_at.z)
	var out := clampf(Vector2(_aim_at.x, _aim_at.z).length(), 12.5, 19.0)
	var from := mid + sd * 1.15
	var to := mid - sd * 0.95
	var k := smoothstep(0.0, 1.0, clampf((t - w) / s, 0.0, 1.0))
	var ang := lerpf(from, to, k)
	var way := Vector3(sin(ang), 0, -cos(ang))
	var run := way.cross(Vector3.UP) * sd * -1.0      # the way the hand travels
	var at := way * (out - 1.5)
	at.y = _height(at) + 1.35
	if t < w:
		# She winds up with her whole back: the arm drawn out and up, then the hand drops to the ground beside you.
		var drop := smoothstep(0.68, 0.94, t / w)
		var cocked := way * (out - 6.0) + Vector3(0, 23.0, 0) - run * 6.0
		body.hand(i, cocked.lerp(at - run * 1.0, drop), Body.held(run + Vector3(0, -0.15 - 0.4 * (1.0 - drop), 0), way + Vector3(0, 0.9 * (1.0 - drop), 0)), 0.30 - 0.15 * (1.0 - drop), lerpf(6.5, 14.0, drop))
		body.aim("lean", lerpf(0.18, 0.72, drop), lerpf(3.2, 9.0, drop))
		body.aim("twist", off * 0.5 - sd * 1.0, 3.4)
		body.aim("roll", lerpf(sd * 0.22, -sd * 0.14, drop), 5.0)
		if was < w * 0.94 and t >= w * 0.94:
			_boom(at - Vector3(0, 1.3, 0), 3.0, 0.25, false)
	elif t < w + s:
		body.hand(i, at, Body.held(run + Vector3(0, -0.15, 0), way), 0.30, 30.0)
		body.aim("lean", 0.84, 8.0)
		body.aim("roll", lerpf(-sd * 0.14, sd * 0.16, k), 10.0)
		body.aim("twist", off * 0.5 + lerpf(-sd * 1.0, sd * 0.75, k), 18.0)
		if _trail_t <= 0.0:
			_trail_t = 0.05
			var low := ground.to_global(at - Vector3(0, 1.2, 0))
			if _trail_n % 2 == 0:      # a wall of it behind the whole length of the hand
				MobFx.plume(_fx_root(), low + ground.global_basis * (way * (float(_trail_n % 3) * 3.0 - 3.0)), Color(0.56, 0.47, 0.36), 2.1, 6.0)
			if _trail_n % 3 == 0:
				MobFx.heave(_fx_root(), low - ground.global_basis * run * 1.5, 1.6, EARTH, 1.2)
			_trail_n += 1
			_clods(low, 7, ground.global_basis * run * 0.8 + Vector3(0, 0.8, 0), 9.0)
			_shake_players(0.10, 45.0)
		var p0 := body.hands[i].global_transform * Vector3(0, 0, 4.0)
		var p1 := body.hands[i].global_transform * Vector3(0, 0, -4.2)
		for q in _hostiles():
			if _hit_list.has(q) or not _valid_target(q):
				continue
			var c: Vector3 = q.global_position + Vector3(0, 0.9, 0)
			var d := Geometry3D.get_closest_point_to_segment(c, p0, p1)
			if _flat(d - c).length() < 1.7 and c.y < d.y + 2.4:
				_hit_list[q] = true
				_deal(q, float(a.damage) * _damage_mult, ground.global_basis * run * float(a.knockback) + Vector3(0, 3.5, 0))
	else:
		body.hand(i, at + Vector3(0, 0.0, 0), Body.held(Vector3(0, -1, 0) + run * 0.3, way), 0.25, 6.0)
		if t > w + s + float(a.hold):
			_lift(i, sd, off)
	_trail_t -= get_physics_process_delta_time()
	body.aim("turn", off * 0.35, 5.0)
	body.aim("nod", -0.2, 5.0)
	_brace(1 - i, off)
	_strain(was, t, w * 0.3)
	_show_path(mid, out, smoothstep(0.0, 1.0, t / w) if t < w else 1.0 - smoothstep(0.0, s, t - w))
	if was < w and t >= w:
		CombatSounds.play("swing_great", body.palm(i), {"pitch": 0.38, "volume_db": 7.0})


## The cry goes out through the ground: ring after ring of it heaves, further and further.
func _ripple() -> void:
	for r in 4:
		var far := 12.0 + r * 6.5
		var n := 7 + r * 2
		for i in n:
			var a := TAU * i / n + r * 0.3
			var d := Vector3(cos(a) * far, 0, sin(a) * far)
			d.y = _height(d)
			var p := ground.to_global(d)
			MobFx.dust(_fx_root(), p, Color(0.60, 0.51, 0.40), 4.5, 7)
			if i % 3 == 0:
				MobFx.heave(_fx_root(), p, 1.7, EARTH, 0.9)
		await get_tree().create_timer(0.11, false, true).timeout
		if not is_inside_tree() or state == State.DEAD:
			return


## She pulls at her own roots when she draws back: the ground round them gives.
func _strain(was: float, t: float, at: float) -> void:
	if was >= at or t < at:
		return
	for i in 7:
		var a := (i - 3) * 0.42
		var p := Vector3(sin(a) * 15.5, 0, -cos(a) * 15.5)
		p.y = _height(p)
		MobFx.heave(_fx_root(), ground.to_global(p), 1.3, EARTH, 1.3)
		MobFx.dust(_fx_root(), ground.to_global(p), Color(0.56, 0.47, 0.36), 2.2, 6)
	CombatSounds.play("slam", global_position, {"pitch": 0.4, "volume_db": 0.0})
	_shake_players(0.15, 50.0)


## Fingers go into the ground, and the ground answers.
func _delve(a: Dictionary, t: float, was: float, w: float, s: float, off: float) -> void:
	var both: bool = a.kind != "line"
	for i in 2:
		var sd := 1.0 if i == 0 else -1.0
		if not both and i != _arm_i:
			_brace(i, off)
			continue
		var n := off * -0.8 + sd * (0.62 if both else 0.5)
		var way := Vector3(sin(n), 0, -cos(n))
		var at := way * 14.0
		at.y = _height(at)
		if t < w * 0.55:
			body.hand(i, at + Vector3(0, 9.0, 0), Body.held(Vector3(way.x, -0.25, way.z) * -1.0, Vector3(way.x * 0.25, -1, way.z * 0.25)), 0.35, 6.0)
		elif t < w + s + float(a.hold) + float(a.recover) * 0.4:
			body.hand(i, at + Vector3(0, 2.1, 0), Body.held(Vector3(way.x, -0.25, way.z) * -1.0, Vector3(way.x * 0.15, -1, way.z * 0.15)), 0.12, 17.0)
		else:
			_lift(i, sd, off)
		if was < w * 0.72 and t >= w * 0.72:
			_boom(at, 2.6, 0.18)
	body.aim("lean", 0.52, 4.0)
	body.aim("twist", off * 0.65, 4.0)
	body.aim("turn", off * 0.3, 4.0)
	body.aim("nod", -0.3, 4.0)


## Her crown shakes: what hangs in it comes down on you, or the wind does.
func _shake_crown(_a: Dictionary, t: float, was: float, w: float, s: float, off: float) -> void:
	var up := smoothstep(0.0, 0.8, t) * (1.0 - smoothstep(w + s + 1.0, w + s + 1.8, t))
	body.aim("lean", 0.06, 3.0)
	body.aim("twist", off * 0.5, 3.0)
	body.aim("turn", off * 0.3 + sin(t * 9.0) * 0.16 * up, 14.0)
	body.aim("tilt", sin(t * 7.3) * 0.13 * up, 14.0)
	body.aim("nod", 0.05 + sin(t * 8.1) * 0.10 * up, 14.0)
	rig.mouth.global_position = body.head.global_transform * Vector3(0, 8.0, -9.0)
	for i in 2:
		var sd := 1.0 if i == 0 else -1.0
		var at := Vector3(sd * 11.0, 13.0, -10.5).rotated(Vector3.UP, off * 0.7)
		body.hand(i, at, Body.held(Vector3(-sd * 0.3, 1, -0.3), Vector3(sd * 0.6, 0.25, -1)), 0.30, 3.2)
	if was <= 0.0 or int(was * 4.0) != int(t * 4.0):
		if place:
			place.shed(0.5 * up)


func _cry(a: Dictionary, t: float, was: float, w: float, s: float, off: float) -> void:
	var k := smoothstep(0.0, 1.0, t / w)
	body.aim("lean", -0.38 * k if t < w else 0.86, 2.8 if t < w else 13.0)
	body.aim("nod", 0.30 if t < w else -0.1, 3.0 if t < w else 9.0)
	body.aim("twist", off * 0.5, 3.0)
	body.aim("turn", off * 0.3, 3.0)
	body.aim("mask", 0.55 if t < w else 1.35, 3.0 if t < w else 12.0)
	for i in 2:
		var sd := 1.0 if i == 0 else -1.0
		var at := Vector3(sd * (9.0 + 4.0 * k), 17.0 + 3.0 * k, -6.0 - 3.0 * k).rotated(Vector3.UP, off * 0.6)
		if t >= w:      # flung wide by it, and down
			at = Vector3(sd * 17.0, 9.0, -4.0).rotated(Vector3.UP, off * 0.6)
		body.hand(i, at, Body.held(Vector3(-sd * 0.45, 0.1 if t < w else -0.6, -1), Vector3(sd * (0.5 if t < w else 1.2), 1 if t < w else 0.2, 0)), 0.45 - 0.35 * k if t < w else 0.0, 3.5 if t < w else 9.0)
	if was < w and t >= w:
		if fight:
			fight._aftershock(a, global_position)
		_shake_players(0.5, 70.0)
		_ripple()
		SpellArt.ground(_fx_root(), ground.global_position, 34.0, Color(0.86, 0.74, 0.54), 1.1)
		CombatSounds.play("nova", body.eyes_at(), {"pitch": 0.45, "volume_db": 6.0})
		if place:
			place.cried()
			place.shed(3.5)
	if t > w + s + float(a.hold):
		body.aim("mask", 0.75, 3.0)


func _lift(i: int, sd: float, off: float) -> void:
	var at := Vector3(sd * 9.0, 7.5, -12.0).rotated(Vector3.UP, off * 0.7)
	body.hand(i, at, Body.held(Vector3(-sd * 0.2, -1, 0.1), Vector3(sd * 0.3, 0.1, -1)), 0.4, 3.2)


## The hand that isn't striking holds her up.
func _brace(i: int, off: float) -> void:
	var sd := 1.0 if i == 0 else -1.0
	var a := off * -0.5 + sd * 0.95
	var at := Vector3(sin(a) * 13.0, 0, -cos(a) * 13.0)
	at.y = _height(at) + 1.0
	body.hand(i, at, Body.held(Vector3.DOWN, Vector3(sin(a), 0, -cos(a))), 0.12, 5.0)


## Nobody stands inside a hand that lies there.
func _clear_hands() -> void:
	for t in _hostiles():
		if not t is CharacterBody3D or not _valid_target(t):
			continue
		for i in 2:
			var h := body.hands[i].global_transform
			var at := Geometry3D.get_closest_point_to_segment(t.global_position + Vector3(0, 0.5, 0), h * Vector3(0, 0, 1.5), h * Vector3(0, 0, -3.2))
			var off := _flat(t.global_position - at)
			if absf(at.y - t.global_position.y) < 1.9 and off.length() < 1.25:
				var away := off.normalized() if off.length() > 0.05 else _flat(t.global_position - global_position).normalized()
				(t as CharacterBody3D).move_and_collide(away * minf(1.25 - off.length(), 0.14))


# ------------------------------------------------------------------ small things

func _local(p: Vector3) -> Vector3:
	return ground.to_local(p)


func _height(at: Vector3) -> float:
	return place.g(at.x, at.z) if place else 0.0


func _boom(at: Vector3, wide: float, strong: float, rooted := true) -> void:
	var p := ground.to_global(at)
	var fx := _fx_root()
	for i in 7:      # a ring of earth thrown outward, and what hangs over it
		var d := Vector3(cos(i * TAU / 7.0), 0.05, sin(i * TAU / 7.0))
		MobFx.dust(fx, p + d * wide * 0.85, Color(0.56, 0.47, 0.36), wide * 0.62, 11)
		_clods(p + d * wide * 0.4, 7, d + Vector3(0, 1.2, 0), 6.0 + wide * 1.3)
	MobFx.heave(fx, p, wide * 0.8, EARTH, 2.6)
	MobFx.heave(fx, p, wide * 1.35, EARTH, 4.0)
	MobFx.plume(fx, p, Color(0.56, 0.47, 0.36), wide, 5.0 + wide * 1.9)
	if rooted:
		MobFx.spikes(fx, p, wide * 0.55, Color(0.45, 0.33, 0.2), "bough")
	_shake_players(strong, 60.0)
	CombatSounds.play("slam", p, {"pitch": 0.55, "volume_db": 6.0})


func _clods(p: Vector3, amount: int, dir: Vector3, speed: float) -> void:
	MobFx.chips(_fx_root(), p + Vector3(0, 0.3, 0), Color(0.40, 0.30, 0.20), amount * 2, dir.normalized(), speed, 0.6)


## The ground her arm will go over.
func _show_path(mid: float, out: float, k: float) -> void:
	if not is_instance_valid(_mark):
		_mark = fight._haz()._disc(ground.global_position, out + 3.0, Color(MobTelegraphs.COL_HEAVY, 0.3))
		(_mark as Decal).texture_albedo = MobTelegraphs._wedge_tex(120.0, MobTelegraphs.Line.DOUBLE)
		(_mark as Decal).size.y = 7.0
		MobTelegraphs.light_up(_mark)
		_mark.global_basis = ground.global_basis.orthonormalized() * Basis(Vector3.UP, -mid)
	(_mark as Decal).modulate.a = 0.7 * k
	MobTelegraphs.glow(_mark)


func _show_mark(radius: float, k: float, locked: bool) -> void:
	if not is_instance_valid(_mark):
		_mark = fight._haz()._disc(ground.to_global(_aim_at), radius, Color(MobTelegraphs.COL_HEAVY if not _attack.get("unblockable", false) else fight.Hazards.PERIL, 0.3))
	_mark.global_position = ground.to_global(_aim_at)
	(_mark as Decal).modulate.a = 0.25 + 0.35 * k + (0.35 if locked else 0.0)
	MobTelegraphs.glow(_mark)


func _drop_mark() -> void:
	if is_instance_valid(_mark):
		_mark.queue_free()
	_mark = null


# ------------------------------------------------------------------ what BossFight tells her

func set_phase(n: int) -> void:
	if body == null or state == State.DEAD:
		return
	body.aim("sap", [0.0, 0.18, 0.62, 1.0][n], 1.2)
	body.aim("ribs", 1.0 if n >= 2 else 0.0, 2.2)
	body.aim("mask", 0.75 if n >= 3 else 0.0, 2.5)
	body.foliage([1.0, 1.0, 0.72, 0.34][n])
	if n >= 2 and place:
		place.shed(1.0)
		place.cried()
