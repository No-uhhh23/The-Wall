extends Mob
## What hangs in Moonfall, as a fight (body: hatch_body.gd, place: scripts/beyond/places/moonfall.gd). The Mob stands in the
## middle of the floor the whole time and only times the blows, with BossFight; the body goes where the blows are.
##
##   a hand on the ground     always the nearest thing to strike; it walks on them
##   its head                 low after a swoop
##   its heart                behind ribs that never closed: shots reach it from below, a sword once its stance is broken
##
## Stage 1: it hangs, walks on its hands round you, swoops on its cord like a pendulum. Stage 2: with its cry the pull of
## the ground lets go for a while, and pieces of the shell come down. Stage 3: it tears its cord and comes down after you.
## Own kinds: palm, rake (an arm across the ground), swoop, cry, clap.

const Body := preload("res://scripts/bosses/hatchling/hatch_body.gd")
const PALE := Color(0.66, 0.65, 0.68)
const DOWN_SEC := 7.0
const ROOM := 19.5                   # metres from the middle to the wall, for hands and for swoops
const HANG := 8.6                    # how high its breast hangs, and how high it is carried once it crawls
const CRAWL := 4.7
const PARTS := {"air": 0.25, "tail": 0.5, "hand": 1.0, "arm": 0.7, "ribs": 0.8, "head": 1.15, "heart": 1.9}

var body: Body
var place: Node3D
var ground: Node3D
var down := false

var _mark: Node3D
var _aim_at := Vector3.ZERO          # own space
var _arm_i := 0
var _hit_list := {}
var _down_t := 0.0
var _dir := Vector3(0, 0, -1)        # from it to whoever it fights, flat
var _feet := [Vector3(4, 0, -5), Vector3(-4, 0, -5)]      # where its hands stand
var _left := [Vector3.ZERO, Vector3.ZERO]
var _gait := [1.0, 1.0]
var _run_a := Vector3.ZERO           # a swoop's two ends
var _run_b := Vector3.ZERO
var _run_k := 0.5                    # where along it you stood: there it is lowest
var _trail_t := 0.0


func _ready() -> void:
	super()
	ground = place
	if ground == null:
		ground = Node3D.new()
		ground.top_level = true
		add_child(ground)
		ground.global_transform = global_transform
	if body == null:
		body = Body.new()
		ground.add_child(body)
		body.build(func() -> void: pass)
	set_meta(&"own_fight", true)
	stay_put = true
	collision_layer = 0              # nothing of it stands in the middle of the floor
	collision_mask = 0
	if fight:
		fight.stage_changed.connect(func(n: int, _name: String) -> void: set_phase(n))
		fight.engaged_changed.connect(func(on: bool) -> void:
			if on:
				set_phase(fight.stage))


func _move(_desired: Vector3, face: Variant, delta: float) -> void:
	velocity = Vector3.ZERO
	if face != null:
		_face(face, delta, 4.0)
	_last_yaw = rotation.y


func _face(point: Vector3, delta: float, rate: float) -> void:
	var to := _flat(point - global_position)
	if to.length() > 0.5:
		rotation.y = lerp_angle(rotation.y, atan2(-to.x, -to.z), 1.0 - exp(-minf(rate, 5.0) * delta))


func _mind_perch() -> void: pass
func _maybe_evade() -> void: pass
func _shoulder_out(_delta: float) -> void: pass
func _is_beyond_me() -> bool: return false
func _must_wait(_dist: float) -> bool: return false
func _rushes(_a: Dictionary) -> bool: return false
func _shielded(_t: Node3D, _from: Vector3) -> bool: return false
func plate_due() -> bool: return false
func collision_size() -> Vector2: return Vector2(1.2, 9.0)
func _dust_color() -> Color: return PALE
func _far_steps() -> int: return 1
func _guard_fx() -> void: pass


func crawls() -> bool:
	return body != null and body.torn


# ------------------------------------------------------------------ where it can be hit

## [what, from, to, radius] in the world.
func _limbs() -> Array:
	var out := []
	if body == null or body.hands.is_empty():
		return out
	var h := body.heart.global_position
	out.append(["heart" if down else "ribs", h, h, 1.7])
	for i in 2:
		var p := body.hands[i].global_transform
		out.append(["hand", p * Vector3(0, 0, 1.2), p * Vector3(0, 0, -2.6), 0.75])
		out.append(["arm", p * Vector3(0, 0, 1.7), body.elbow(i), 0.55])
		out.append(["arm", body.elbow(i), body.shoulder(i), 0.65])
	var s := body.skull.global_transform
	out.append(["head", s * Vector3(0, 0.3, 0.8), s * Vector3(0, -0.4, -2.3), 1.15])
	out.append(["tail", h, body.hips(), 1.0])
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


## Whichever part of it is nearest and low enough to strike: x how far off, y which way.
func nearest_part(from: Vector3) -> Vector2:
	var best := Vector2(30.0, 0.0)
	for l: Array in _limbs():
		var at := Geometry3D.get_closest_point_to_segment(from + Vector3(0, 0.9, 0), l[1], l[2])
		if at.y - float(l[3]) - from.y > 2.5:
			continue
		var to := _flat(at - from)
		var d := to.length() - float(l[3])
		if d < best.x + (0.8 if l[0] == "heart" else 0.0):
			best = Vector2(d, atan2(to.x, to.z))
	return best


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
		return "air"
	var best := "tail"
	var near := 1.6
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
	info["poise"] = float(info.get("poise", 10.0)) * (1.35 if part in ["hand", "head"] else 0.8)
	return m * float(PARTS[part])


func aim_point() -> Vector3:
	return body.heart.global_position if body else global_position + Vector3(0, 7, 0)


func _breast() -> Vector3:
	return body.heart.global_position if body else super()


func take_damage(amount: float, source: Node = null, info: Dictionary = {}) -> void:
	if not ai_enabled and state != State.DEAD and place:
		place.struck(source)
	super(amount, source, info)
	if body and state != State.DEAD:
		body.flinch(clampf(amount / max_health * 9.0, 0.05, 0.6))


# ------------------------------------------------------------------ down, up, dead

func stagger(seconds: float) -> void:
	var long := fight != null and is_equal_approx(seconds, fight.BREAK_SEC)
	super(DOWN_SEC if long else seconds)
	if long and state == State.STAGGER:
		_drop_mark()
		down = true
		_down_t = 0.0
		var to := _local(target.global_position) if _valid_target(target) else Vector3(0, 0, -12)
		_aim_at = Vector3(to.x, 0, to.z) - _dir * 4.6      # its breast comes down just before you
		_aim_at = _aim_at.limit_length(13.0)
		CombatSounds.play("nova", body.heart.global_position, {"pitch": 0.6})


func _die(killer: Node = null, info: Dictionary = {}, amount: float = 0.0) -> void:
	_drop_mark()
	down = false
	super(killer, info, amount)


func _physics_dead(_delta: float) -> void:
	if -_state_t > minf(6.0, corpse_time):
		queue_free()      # its body stays: it is the place's


func _exit_tree() -> void:
	_drop_mark()


# ------------------------------------------------------------------ how it goes about

func _physics_step(delta: float) -> void:
	super(delta)
	if place == null:
		body.tick(delta)
	if state == State.DEAD or not (ai_enabled or place == null):
		return
	if state in [State.CHASE, State.ATTACK, State.STAGGER] and _valid_target(target) and target.is_in_group("players") and not target.is_in_group("friends"):
		PlayerCombatInput.giant_until = Engine.get_physics_frames() + 30
	body.look_at_point = target.global_position + Vector3(0, 1.3, 0) if _valid_target(target) else Vector3.INF
	rig.mouth.global_position = body.mouth()
	if down:
		_down_t += delta
		if state != State.STAGGER:
			down = false
		else:
			_lie()
			return
	if state != State.ATTACK or _attack.is_empty():
		_guard(delta)
		_drop_mark()
		body.aim("jaw", 0.10 + 0.05 * sin(_state_t * 1.3), 3.0)
		body.aim("nod", 0.0, 3.0)
	_clear_hands()


func _height(at: Vector3) -> float:
	return place.g(at.x, at.z) if place else 0.0


func _local(p: Vector3) -> Vector3:
	return ground.to_local(p)


func _you() -> Vector3:      # own space, on the floor
	var p := _local(target.global_position) if _valid_target(target) else Vector3(0, 0, -14)
	return Vector3(p.x, 0, p.z)


## It keeps its breast an arm's length from you, never over you, and never through the wall.
func _breast_goes(far: float) -> Vector3:
	var you := _you()
	var here: Vector3 = body.chest_at()
	here.y = 0.0
	var to := you - here
	if to.length() > 1.5:
		_dir = _dir.slerp(to.normalized(), 0.06).normalized() if _dir.angle_to(to.normalized()) < 3.0 else (_dir + _dir.cross(Vector3.UP) * 0.1).normalized()
	return (you - _dir * far).limit_length(11.5 if not crawls() else 13.5)


func _carry(at: Vector3, high: float, eager: float, lean := 0.0) -> void:
	at.y = _height(at) + high
	if crawls():
		body.chest(at, _dir + Vector3(0, 0.30 + lean, 0), Vector3(0, -1, 0) + _dir * 0.2, eager)
	else:
		body.chest(at, _dir + Vector3(0, -0.42 + lean, 0), Vector3(0, -1, 0), eager)


## Between blows: round you on its hands, one always planted.
func _guard(delta: float, eager := 1.7) -> void:
	var sway := _dir.cross(Vector3.UP) * sin(_state_t * 0.55) * 2.2
	_carry(_breast_goes(9.0 if not crawls() else 8.2) + sway, (HANG if not crawls() else CRAWL) + 0.4 * sin(_state_t * 0.9), eager)
	_walk(delta)


func _walk(delta: float, only := -1) -> void:
	var c: Vector3 = body.chest_at()
	for i in 2:
		if only >= 0 and i != only:
			continue
		var sd := 1.0 if i == 0 else -1.0
		var side := _dir.cross(Vector3.UP) * sd
		var want := Vector3(c.x, 0, c.z) + _dir * 4.6 + side * 4.4
		want = want.limit_length(ROOM)
		if _gait[i] >= 1.0:
			if (_feet[i] as Vector3).distance_to(want) > 3.0 and _gait[1 - i] >= 0.75:
				_left[i] = _feet[i]
				_feet[i] = want + _dir * 0.8
				_gait[i] = 0.0
		else:
			var was: float = _gait[i]
			_gait[i] = minf(1.0, was + delta * (1.9 if not crawls() else 2.5))
			if _gait[i] >= 1.0:
				var p := _ground_at(_feet[i])
				MobFx.dust(_fx_root(), p, PALE, 1.3, 6)
				CombatSounds.play("slam", p, {"pitch": 0.9, "volume_db": -11.0})
				_shake_players(0.06, 30.0)
		var k: float = smoothstep(0.0, 1.0, _gait[i])
		var at := (_left[i] as Vector3).lerp(_feet[i], k) if _gait[i] < 1.0 else _feet[i] as Vector3
		at.y = _height(at) + 0.45 + sin(k * PI) * 2.6
		body.hand(i, at, Body.held(Vector3(0, -1, 0) - side * 0.15, _dir + side * 0.35), 0.24 + 0.35 * sin(k * PI), 9.0)


func _ground_at(p: Vector3) -> Vector3:
	return ground.to_global(Vector3(p.x, _height(p), p.z))


## Its stance is broken: it drops on its breast before you, arms flung out, the heart at the height of your hands.
func _lie() -> void:
	var a := _down_t
	var at := _aim_at
	at.y = _height(at) + (2.15 if a > 0.35 else 3.5)
	body.chest(at, _dir + Vector3(0, -0.10, 0), Vector3(0, -1, 0) + _dir * 0.9, 7.0 if a < 0.8 else 4.0)      # turned up a little, so that the cage faces you
	body.aim("jaw", 0.75 if a < 1.0 else 0.35, 6.0)
	body.aim("nod", -0.35, 4.0)
	body.aim("glow", 1.5, 5.0)
	for i in 2:
		var sd := 1.0 if i == 0 else -1.0
		var p := at + _dir.cross(Vector3.UP) * sd * 7.2 + _dir * (1.0 + sd)
		p.y = _height(p) + 0.4
		body.hand(i, p, Body.held(Vector3.DOWN, _dir.cross(Vector3.UP) * sd + _dir * 0.3), 0.5 + 0.1 * sin(a * 9.0 + i), 6.0)
		_feet[i] = Vector3(p.x, 0, p.z)
		_gait[i] = 1.0
	if a - get_physics_process_delta_time() < 0.5 and a >= 0.5:
		_boom(at, 5.5, 0.45)
	if _state_t < 0.8:
		body.aim("glow", 0.8, 3.0)


# ------------------------------------------------------------------ its blows

const OWN := ["palm", "rake", "swoop", "cry", "clap"]

func _on_strike() -> void:
	if not String(_attack.kind) in OWN:
		super()


func _start_attack(src: Dictionary, windup_scale := 1.0) -> void:
	_drop_mark()
	super(src, windup_scale)
	_hit_list = {}
	_trail_t = 0.0
	var c: Vector3 = body.chest_at()
	var you := _you()
	_arm_i = 0 if (you - Vector3(c.x, 0, c.z)).dot(_dir.cross(Vector3.UP)) >= 0.0 else 1
	if src.get("other", false):
		_arm_i = 1 - _last_arm
	_last_arm = _arm_i
	_aim_at = you.limit_length(ROOM)
	if src.kind == "swoop":
		_lay_run(you)

var _last_arm := 0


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
	match String(a.kind):
		"palm":
			_palm(a, t, was, w, s, delta)
		"clap":
			_clap(a, t, was, w, s, delta)
		"rake":
			_rake(a, t, was, w, s, delta)
		"swoop":
			_swoop(a, t, was, w, s, delta)
		"cry":
			_cry(a, t, was, w, s, delta)
		_:
			_gape(a, t, w, s, delta)
	return Vector3.ZERO


## One hand goes up and comes down where you stand.
func _palm(a: Dictionary, t: float, was: float, w: float, s: float, delta: float) -> void:
	var r := float(a.radius)
	var i := _arm_i
	var sd := 1.0 if i == 0 else -1.0
	var lock := w * 0.72
	if t < lock:
		_aim_at = _aim_at.lerp(_you().limit_length(ROOM), 1.0 - exp(-9.0 * delta))
	_show_mark(r, clampf(t / w, 0.0, 1.0), t >= lock)
	var base := _breast_goes(8.2)
	var side := _dir.cross(Vector3.UP) * sd
	if t < w:
		var k := smoothstep(0.0, 1.0, t / lock)
		_carry(base - _dir * 1.5 * k, (HANG if not crawls() else CRAWL) + 2.4 * k, 3.5, 0.45 * k)
		var c: Vector3 = body.chest_at()
		body.hand(i, c + side * 4.6 + Vector3(0, 6.0 + 1.5 * k, 0) + _dir * (1.5 - 3.0 * k), Body.held(Vector3(_dir.x, -0.55, _dir.z), Vector3(_dir.x * 0.3, 1, _dir.z * 0.3) + side * 0.3), 0.75 - 0.6 * k, 6.0)
		body.aim("jaw", 0.55 * k, 5.0)
	elif t < w + s + float(a.hold):
		_carry(base + _dir * 0.6 - side * 2.4, (HANG if not crawls() else CRAWL) - 1.2, 12.0, -0.20)      # the head beside the blow, looking at you over the hand
		body.aim("nod", 0.30, 8.0)
		var at := _aim_at
		at.y = _height(at) + 0.40
		body.hand(i, at - _dir * 1.3, Body.held(Vector3.DOWN, _dir), 0.10 if t < w + s + 0.25 else 0.5, 32.0)
		_plant(i, at - _dir * 1.3)
		body.aim("jaw", 0.2, 6.0)
	else:
		_guard(delta, 2.5)
	if t >= w + s + float(a.hold) or t < w:
		body.aim("nod", 0.0, 4.0)
	_walk(delta, 1 - i)
	if was < w + s and t >= w + s:
		_boom(_aim_at, r, 0.3)
		_slam_at(_ground_at(_aim_at), r, float(a.damage) * _damage_mult, float(a.knockback))
		_drop_mark()
		fight._aftershock(a, _ground_at(_aim_at))


## Both hands shut, over its head, and down: the floor rings.
func _clap(a: Dictionary, t: float, was: float, w: float, s: float, delta: float) -> void:
	var r := float(a.radius)
	var lock := w * 0.68
	if t < lock:
		_aim_at = _aim_at.lerp(_you().limit_length(ROOM - 2.0), 1.0 - exp(-7.0 * delta))
	_show_mark(r, clampf(t / w, 0.0, 1.0), t >= lock)
	var base := _breast_goes(7.8)
	var side := _dir.cross(Vector3.UP)
	var k := smoothstep(0.0, 1.0, t / lock)
	if t < w:
		_carry(base - _dir * 1.5 * k, (HANG if not crawls() else CRAWL + 1.0) + 2.0 * k, 3.5, 0.75 * k)
	else:
		_carry(base - _dir * 0.4, (HANG if not crawls() else CRAWL) - 1.0, 12.0, -0.15)
	var c: Vector3 = body.chest_at()
	for i in 2:
		var sd := 1.0 if i == 0 else -1.0
		if t < w:
			body.hand(i, c + side * sd * 2.2 + Vector3(0, 7.5, 0) + _dir * 1.5, Body.held(Vector3(_dir.x * 0.6, -0.6, _dir.z * 0.6), _dir * 0.3 + Vector3(0, 1, 0)), 1.15, 5.0)
		elif t < w + s + float(a.hold):
			var at := _aim_at + side * sd * 1.25
			at.y = _height(at) + 0.9
			body.hand(i, at - _dir * 0.8, Body.held(Vector3.DOWN, _dir), 1.2, 30.0)
			_plant(i, at - _dir * 0.8)
	if t >= w + s + float(a.hold):
		_guard(delta, 2.5)
	body.aim("nod", 0.35 if t >= w and t < w + s + float(a.hold) else 0.0, 7.0)
	body.aim("jaw", 0.7 * k if t < w else 0.15, 6.0)
	if was < w + s and t >= w + s:
		_boom(_aim_at, r, 0.5)
		_slam_at(_ground_at(_aim_at), r, float(a.damage) * _damage_mult, float(a.knockback))
		_drop_mark()
		fight._aftershock(a, _ground_at(_aim_at))


## An arm across the floor, nails first. Roll through it, or be under its breast.
func _rake(a: Dictionary, t: float, was: float, w: float, s: float, delta: float) -> void:
	var i := _arm_i
	var sd := 1.0 if i == 0 else -1.0
	var side := _dir.cross(Vector3.UP) * sd
	if t < w * 0.55:
		_aim_at = _you().limit_length(ROOM - 2.0)
		_run_a = Vector3(_aim_at.x, 0, _aim_at.z) - _dir * 9.0      # what the arm turns round
		_run_b = _dir
	var hub := _run_a
	var out := 9.6
	var mid := atan2(_run_b.x, -_run_b.z)
	var k := smoothstep(0.0, 1.0, clampf((t - w) / s, 0.0, 1.0))
	var ang := lerpf(mid + sd * 1.25, mid - sd * 1.05, k)
	var way := Vector3(sin(ang), 0, -cos(ang))
	var run := way.cross(Vector3.UP) * -sd
	var at := hub + way * out
	at.y = _height(at) + 0.9
	if t < w:
		var q := smoothstep(0.0, 1.0, t / w)
		_carry(_breast_goes(9.0) - side * 1.4 * q, (HANG if not crawls() else CRAWL) - 1.6 * q, 3.5)
		var cocked := at + Vector3(0, 5.5 * (1.0 - smoothstep(0.7, 1.0, q)), 0) + side * 1.5 - _dir * 2.0
		body.hand(i, cocked, Body.held(run + Vector3(0, -0.35, 0), way + Vector3(0, -0.15, 0)), 0.55, 6.0)
		body.aim("jaw", 0.35 * q, 4.0)
		_show_path(hub, mid, out, 0.85 * q)
	elif t < w + s:
		_carry(_breast_goes(9.0) + side * (1.4 - 2.8 * k), (HANG if not crawls() else CRAWL) - 1.9, 8.0)
		body.hand(i, at, Body.held(run + Vector3(0, -0.5, 0), way + Vector3(0, -0.12, 0)), 0.42, 34.0)
		_show_path(hub, mid, out, 0.85 * (1.0 - k))
		_trail_t -= delta
		if _trail_t <= 0.0:
			_trail_t = 0.05
			var p := body.hands[i].global_transform * Vector3(0, 0, -2.0)
			p.y = _ground_at(_local(p)).y
			MobFx.dust(_fx_root(), p, PALE, 2.0, 7)
			MobFx.chips(_fx_root(), p + Vector3(0, 0.2, 0), Color(0.62, 0.60, 0.64), 8, (ground.global_basis * run + Vector3(0, 0.9, 0)).normalized(), 8.0, 0.5)
		var x := body.hands[i].global_transform
		for q in _hostiles():
			if _hit_list.has(q) or not _valid_target(q):
				continue
			var c: Vector3 = q.global_position + Vector3(0, 0.9, 0)
			var d := Geometry3D.get_closest_point_to_segment(c, x * Vector3(0, 0, 3.5), x * Vector3(0, 0, -3.0))
			if _flat(d - c).length() < 1.5 and c.y < d.y + 2.3:
				_hit_list[q] = true
				_deal(q, float(a.damage) * _damage_mult, ground.global_basis * run * float(a.knockback) + Vector3(0, 3.0, 0))
	else:
		_drop_mark()
		_plant(i, at)
		_guard(delta, 2.5)
	_walk(delta, 1 - i)
	if was < w and t >= w:
		CombatSounds.play("swing_great", body.hands[i].global_position, {"pitch": 0.5, "volume_db": 6.0})


func _lay_run(you: Vector3) -> void:
	var c: Vector3 = body.chest_at()
	var way := (you - Vector3(c.x, 0, c.z))
	way = way.normalized() if way.length() > 1.0 else _dir
	# From wall to wall through you, along the line it already stands on.
	var mid := you - way * you.dot(way)
	var half := sqrt(maxf(25.0, 17.0 * 17.0 - mid.length_squared()))
	_run_a = mid - way * half
	_run_b = mid + way * half
	_run_k = clampf((you - _run_a).dot(way) / (half * 2.0), 0.15, 0.85)


## It draws back up its cord and comes down through you like a pendulum, or, once it crawls, along the ground.
func _swoop(a: Dictionary, t: float, was: float, w: float, s: float, delta: float) -> void:
	var lock := w * 0.70
	if t < lock:
		_lay_run(_you())
	var way := (_run_b - _run_a).normalized()
	_dir = _dir.slerp(way, 0.12).normalized() if _dir.angle_to(way) < 3.0 else way
	var high := not crawls()
	var half := float(a.radius)
	if t < w:
		var k := smoothstep(0.0, 1.0, t / lock)
		var p := _run_a * lerpf(0.5, 0.92, k)
		p.y = _height(p) + (lerpf(HANG, 15.5, k) if high else CRAWL + 0.8 * k)
		body.chest(p, way + Vector3(0, -0.55 if high else 0.15, 0), Vector3(0, -1, 0) + way * 0.3, 3.6)
		_show_lane(half, clampf(t / w, 0.0, 1.0), t >= lock)
		body.aim("jaw", 0.8 * k, 4.0)
		_tuck(way, 0.0)
	elif t < w + s:
		var k := clampf((t - w) / s, 0.0, 1.0)
		k = k * k * (3.0 - 2.0 * k) * 0.55 + k * 0.45
		var p := _run_a.lerp(_run_b, k)
		var arc := absf(k - _run_k) / maxf(_run_k, 1.0 - _run_k)
		p.y = _height(p) + ((2.6 + 9.5 * arc * arc) if high else 2.7)
		body.chest(p, way + Vector3(0, lerpf(-0.7, 0.7, k) if high else 0.05, 0), Vector3(0, -1, 0) + way * 0.15, 34.0)
		_tuck(way, 1.0)
		body.aim("jaw", 0.9, 8.0)
		_trail_t -= delta
		if _trail_t <= 0.0 and (not high or arc < 0.55):
			_trail_t = 0.045
			var q := _ground_at(p)
			MobFx.dust(_fx_root(), q, PALE, 3.0, 8)
			_shake_players(0.08, 35.0)
		var c := ground.to_global(p)
		for q in _hostiles():
			if _hit_list.has(q) or not _valid_target(q):
				continue
			var to: Vector3 = q.global_position + Vector3(0, 0.9, 0) - c
			var along := to.dot(ground.global_basis * way)
			if absf(along) < 3.6 and (to - ground.global_basis * way * along).length() < half + 0.9:
				_hit_list[q] = true
				var off := to - ground.global_basis * way * along
				_deal(q, float(a.damage) * _damage_mult, (ground.global_basis * way * 0.8 + off.normalized() * 0.6).normalized() * float(a.knockback) + Vector3(0, 4.5, 0))
	else:
		_drop_mark()
		var p := _run_b * 0.72
		_carry(p, (HANG if high else CRAWL) - 2.6 * (1.0 - smoothstep(w + s, w + s + float(a.hold), t)), 2.6)      # it hangs low a moment: strike its head
		for i in 2:
			_gait[i] = 1.0
		_walk(delta)
		body.aim("jaw", 0.2, 3.0)
	if was < w and t >= w:
		CombatSounds.play("swing_great", body.heart.global_position, {"pitch": 0.38, "volume_db": 9.0})
		CombatSounds.play("nova", body.mouth(), {"pitch": 0.9, "volume_db": 0.0})
	if was < w + s and t >= w + s:
		_plant(0, _run_b * 0.72 + way.cross(Vector3.UP) * 4.0)
		_plant(1, _run_b * 0.72 - way.cross(Vector3.UP) * 4.0)
		var hit := _run_b.limit_length(ROOM)
		_boom(hit, 3.0, 0.35)
		if place:
			place.rattled(ground.to_global(hit + Vector3(0, 8, 0)))


func _tuck(way: Vector3, out: float) -> void:
	var c: Vector3 = body.chest_at()
	for i in 2:
		var side := way.cross(Vector3.UP) * (1.0 if i == 0 else -1.0)
		var at := c + side * lerpf(3.4, 2.6, out) + way * lerpf(1.0, 6.5, out) + Vector3(0, lerpf(-4.0, -1.6, out), 0)
		at.y = maxf(at.y, _height(at) + 0.7)
		body.hand(i, at, Body.held(way * out + Vector3(0, -1.0, 0) - side * 0.5, way + side * 0.25), lerpf(0.9, 0.15, out), lerpf(5.0, 30.0, out))


## It screams, and the ground lets go of you for a while. Ring after ring runs out under your feet.
func _cry(a: Dictionary, t: float, was: float, w: float, s: float, delta: float) -> void:
	var k := smoothstep(0.0, 1.0, t / w)
	var up := 1.0 - smoothstep(w + s + float(a.hold) * 0.6, w + s + float(a.hold), t)
	_carry(_breast_goes(10.0), (HANG if not crawls() else CRAWL + 1.5) + 1.5 * k * up, 3.0, (-0.1 if t < w else 0.9) * up)
	body.aim("jaw", 0.15 if t < w * 0.7 else 1.05 * up, 9.0)
	body.aim("nod", -0.3 * k if t < w else 0.25 * up, 6.0)
	body.aim("shake", 0.25 * up if t >= w else 0.0, 8.0)
	body.aim("glow", lerpf(0.9, 0.35, k) if t < w else 1.5, 4.0 if t < w else 10.0)
	_walk(delta)
	if was < w and t >= w:
		fight._aftershock(a, global_position)
		_shake_players(0.45, 60.0)
		SpellArt.ground(_fx_root(), _ground_at(Vector3.ZERO) + Vector3(0, 0.1, 0), ROOM, Color(0.60, 0.74, 1.0), 1.2)
		CombatSounds.play("nova", body.mouth(), {"pitch": 0.5, "volume_db": 7.0})
		if place:
			place.let_go(float(a.get("float", 9.0)))


## Everything that only needs its mouth.
func _gape(_a: Dictionary, t: float, w: float, s: float, delta: float) -> void:
	_carry(_breast_goes(10.5), HANG if not crawls() else CRAWL + 0.6, 2.5, 0.25)
	_walk(delta)
	body.aim("jaw", 0.9 if t > w * 0.4 and t < w + s + 1.2 else 0.2, 5.0)
	body.aim("glow", 1.3 if t > w * 0.3 else 0.9, 4.0)


func _plant(i: int, at: Vector3) -> void:
	_feet[i] = Vector3(at.x, 0, at.z)
	_gait[i] = 1.0


## Nobody stands inside a hand that lies there.
func _clear_hands() -> void:
	for t in _hostiles():
		if not t is CharacterBody3D or not _valid_target(t):
			continue
		for i in 2:
			var h := body.hands[i].global_transform
			var at := Geometry3D.get_closest_point_to_segment(t.global_position + Vector3(0, 0.5, 0), h * Vector3(0, 0, 1.5), h * Vector3(0, 0, -3.2))
			var off := _flat(t.global_position - at)
			if absf(at.y - t.global_position.y) < 1.6 and off.length() < 1.0:
				var away := off.normalized() if off.length() > 0.05 else _flat(t.global_position - global_position).normalized()
				(t as CharacterBody3D).move_and_collide(away * minf(1.0 - off.length(), 0.14))


# ------------------------------------------------------------------ small things

func _boom(at: Vector3, wide: float, strong: float) -> void:
	var p := _ground_at(at)
	var fx := _fx_root()
	for i in 6:
		var d := Vector3(cos(i * TAU / 6.0), 0.05, sin(i * TAU / 6.0))
		MobFx.dust(fx, p + d * wide * 0.8, PALE, wide * 0.6, 9)
		MobFx.chips(fx, p + d * wide * 0.4 + Vector3(0, 0.3, 0), Color(0.62, 0.60, 0.64), 10, (d + Vector3(0, 1.2, 0)).normalized(), 5.0 + wide * 1.2, 0.6)
	MobFx.shells(fx, p, wide * 1.15, 4.0)
	MobFx.heave(fx, p, wide * 0.62, Color(0.30, 0.29, 0.31), 4.5)
	MobFx.dust_ring(fx, p, PALE, wide)
	SpellArt.ground(fx, p, wide * 2.3, Color(0.8, 0.8, 0.82), 5.0, 0.9, 0.0)      # it cracks far out
	MobFx.plume(fx, p, PALE, wide * 0.8, 3.0 + wide * 1.5, 0.7)
	_shake_players(strong, 50.0)
	CombatSounds.play("slam", p, {"pitch": 0.7, "volume_db": 5.0})


func _show_path(hub: Vector3, mid: float, out: float, k: float) -> void:
	if not is_instance_valid(_mark):
		_mark = fight._haz()._disc(_ground_at(hub), out + 2.6, Color(fight.Hazards.PERIL, 0.3))
		(_mark as Decal).texture_albedo = MobTelegraphs._wedge_tex(132.0, MobTelegraphs.Line.DOUBLE)
		(_mark as Decal).size.y = 7.0
		MobTelegraphs.light_up(_mark)
	_mark.global_position = _ground_at(hub)
	_mark.global_basis = ground.global_basis.orthonormalized() * Basis(Vector3.UP, -mid)
	(_mark as Decal).modulate.a = 0.75 * k
	MobTelegraphs.glow(_mark)


## The strip of floor a swoop will go over.
func _show_lane(half: float, k: float, locked: bool) -> void:
	if not is_instance_valid(_mark):
		_mark = fight._haz()._disc(ground.global_position, half, Color(fight.Hazards.PERIL, 0.3))
		(_mark as Decal).texture_albedo = MobTelegraphs._lane_tex(MobTelegraphs.Line.DOUBLE)
		MobTelegraphs.light_up(_mark)
	var way := (_run_b - _run_a)
	(_mark as Decal).size = Vector3(half * 2.0, 8.0, way.length())
	_mark.global_position = _ground_at((_run_a + _run_b) * 0.5)
	_mark.global_basis = ground.global_basis.orthonormalized() * Basis(Vector3.UP, atan2(-way.x, -way.z))
	(_mark as Decal).modulate.a = 0.30 + 0.35 * k + (0.30 if locked else 0.0)
	MobTelegraphs.glow(_mark)


func _show_mark(radius: float, k: float, locked: bool) -> void:
	if not is_instance_valid(_mark):
		_mark = fight._haz()._disc(_ground_at(_aim_at), radius, Color(MobTelegraphs.COL_HEAVY if not _attack.get("unblockable", false) else fight.Hazards.PERIL, 0.3))
	_mark.global_position = _ground_at(_aim_at)
	(_mark as Decal).modulate.a = 0.25 + 0.35 * k + (0.35 if locked else 0.0)
	MobTelegraphs.glow(_mark)


func _drop_mark() -> void:
	if is_instance_valid(_mark):
		_mark.queue_free()
	_mark = null


# ------------------------------------------------------------------ what BossFight tells it

func set_phase(n: int) -> void:
	if body == null or state == State.DEAD:
		return
	body.aim("glow", [0.0, 0.75, 0.95, 1.2][n], 1.5)
	body.aim("pace", [0.0, 0.1, 0.5, 1.0][n], 1.5)
	if n < 3 and body.torn:
		body.mend()
	if n >= 3 and not body.torn:
		var c: Vector3 = body.chest_at()
		body.tear(Vector3(c.x, 14.0, c.z) - _dir * 4.0)
		CombatSounds.play("nova", body.hips(), {"pitch": 0.45, "volume_db": 6.0})
		if place:
			place.cord_torn()
