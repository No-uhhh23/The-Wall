extends Wonder
## Old Moss: a hill that walks. Slowly, round and round its own meadow, with a garden
## on its back. It does not mind passengers.

const RING := 15.0
const SPEED := 0.85
const STEP := 2.5                    # seconds to a stride

var _body: AnimatableBody3D
var _head := Node3D.new()
var _legs: Array = []                # {node, hip, phase, down}
var _eyes: Array = []
var _go := 0.0
var _along := 0.0
var _look := 0.0
var _hum := 5.0
var _blink := 0.0
var _fed := -1.0
var _live := false


func build() -> void:
	var shell := stone("moss_shell", Color(0.215, 0.185, 0.135), Color(0.34, 0.29, 0.20), Color(0.155, 0.215, 0.055), 0.75, 0.0)
	var skin := look("moss_skin", "wonder_ware", {"base": Color(0.34, 0.32, 0.23), "deep": Color(0.095, 0.085, 0.062), "high": Color(0.52, 0.48, 0.35), "spot": Color(0.18, 0.205, 0.105), "spots": 0.6, "grain": Vector3(9, 14, 9), "grain_amount": 0.7, "gloss": 0.16})
	_body = AnimatableBody3D.new()
	_body.sync_to_physics = false
	add_child(_body)
	sculpt("tortoise", shell, Transform3D(), _body, 520.0)
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces((load(DIR % "tortoise_shape") as ConcavePolygonShape3D).get_faces())
	var cs := CollisionShape3D.new()
	cs.shape = shape
	_body.add_child(cs)
	await breathe()
	for h: Array in [[-1.75, -1.9, 0.0], [1.75, -1.9, 0.5], [-1.8, 1.9, 0.75], [1.8, 1.9, 0.25]]:
		var hip := Node3D.new()
		hip.position = Vector3(h[0], 1.75, h[1])
		_body.add_child(hip)
		sculpt("tortoise_leg", skin, Transform3D(Basis(Vector3.UP, 0.0 if h[1] < 0.0 else PI) * Basis.from_scale(Vector3.ONE), Vector3(0, -1.75, 0)), hip, 520.0)
		_legs.append({"node": hip, "hip": hip.position, "phase": h[2], "down": true})
	_body.add_child(_head)
	_head.position = Vector3(0, 1.95, -2.75)
	sculpt("tortoise_head", skin, Transform3D(), _head, 520.0)
	for s: float in [-1.0, 1.0]:
		tm.blob(Vector3.ZERO, Vector3(0.085, 0.085, 0.085), "cloth_cream")
		var eye := commit("Eye", _head, 90.0)
		eye.position = Vector3(s * 0.405, 0.60, -1.62)
		eye.material_override = look("moss_eye", "wonder_ware", {"base": Color(0.10, 0.058, 0.018), "deep": Color(0.008, 0.006, 0.004), "high": Color(0.35, 0.2, 0.06), "grain": Vector3.ONE * 18.0, "grain_amount": 0.8, "gloss": 0.95, "baked": 0.0})
		_eyes.append(eye)
	await breathe()
	# The garden.
	var plants: Array = [["oak", Transform3D(Basis(Vector3.UP, 0.7).scaled(Vector3.ONE * 0.36), Vector3(0.5, 3.52, 1.0)), Color(0.24, 0.33, 0.09)]]
	for i in 12:
		var a := TAU * i / 12.0 + rng.randf_range(-0.2, 0.2)
		var r := rng.randf_range(1.3, 1.9)
		var x := cos(a) * r
		var z := sin(a) * r * 1.2
		plants.append([["fern", "flower_shrub", "shrub"][i % 3], Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.26, 0.42)), Vector3(x, _back(x, z), z)), [Color(0.22, 0.33, 0.10), Color(0.70, 0.62, 0.40), Color(0.24, 0.31, 0.10)][i % 3]])
	TownProps.grow(_body, plants)
	var tufts: Array = []
	for i in 420:
		var x := rng.randf_range(-2.3, 2.3)
		var z := rng.randf_range(-2.9, 2.9)
		if Vector2(x / 2.4, z / 3.0).length() < 1.0:
			tufts.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.45, 0.9)), Vector3(x, _back(x, z) - 0.04, z)))
	_grass(tufts, _body)
	(_body.get_child(_body.get_child_count() - 1) as MultiMeshInstance3D).material_override = look("moss_grass", "wonder_tuft", {"low": Color(0.07, 0.10, 0.025), "high": Color(0.30, 0.39, 0.11)})
	_put(0.0)
	var gift := chest(_body.transform * Vector3(-0.9, 3.42, 1.9), 3, 0.3)
	carry(gift, _body)
	var up := use_spot(Vector3.ZERO, 3.6, func() -> String: return "Climb up" if you().y < _body.position.y + 2.4 else "", func() -> void:
		if player:
			player.global_position = _body.to_global(Vector3(0.0, 4.0, -0.6)))
	up.reparent(_body)
	up.position = Vector3(0, 1.0, 0.4)
	var feed := use_spot(Vector3.ZERO, 2.2, func() -> String: return "Scratch its chin" if _fed < 0.0 else "", func() -> void:
		_fed = 0.0
		sound("moss_happy", _head.position + _body.position, 2.0, 1.0, 70.0))
	feed.reparent(_head)
	feed.position = Vector3(0, -0.4, -2.1)


## How high its back is.
func _back(x: float, z: float) -> float:
	return 1.2 + 2.40 * pow(maxf(1.0 - pow(Vector2(x / 2.95, z / 3.65).length(), 2.8), 0.0), 0.62)


func _put(delta: float) -> void:
	var a := _along / RING
	var at := Vector3(cos(a), 0, sin(a)) * RING
	var way := Vector3(-sin(a), 0, cos(a))
	var side := way.cross(Vector3.UP)
	var fore := g(at.x + way.x * 2.0, at.z + way.z * 2.0)
	var aft := g(at.x - way.x * 2.0, at.z - way.z * 2.0)
	var l := g(at.x - side.x * 1.8, at.z - side.z * 1.8)
	var r := g(at.x + side.x * 1.8, at.z + side.z * 1.8)
	at.y = (fore + aft + l + r) * 0.25 + 0.03 * sin(_along * 5.0)
	var fwd := Vector3(way.x * 4.0, fore - aft, way.z * 4.0).normalized()
	var right := Vector3(side.x * 3.6, r - l, side.z * 3.6).normalized()
	var want := Basis(right, right.cross(fwd) * 1.0, -fwd).orthonormalized()
	want = want * Basis(Vector3.BACK, sin(_along / (SPEED * STEP) * TAU) * 0.018)
	_body.transform = Transform3D(want if delta == 0.0 else _body.basis.slerp(want, clampf(delta * 3.0, 0.0, 1.0)), at)


## It moves with the physics, or whoever stands on it would slide.
func _physics_process(delta: float) -> void:
	_live = awake and get_parent() is Wonders and get_parent().is_processing()
	if _live:
		_walk(delta)


func _walk(delta: float) -> void:
	_along += SPEED * _go * delta
	_put(delta)


func tick(delta: float, d: float) -> void:
	var p := you()
	var ahead := _body.transform.affine_inverse() * p
	var in_the_way := ahead.z < -2.0 and ahead.z > -7.5 and absf(ahead.x) < 2.4 and ahead.y < 2.5
	_go = move_toward(_go, 0.0 if in_the_way or _fed >= 0.0 else 1.0, delta * 0.7)
	if not _live:
		_walk(delta)
	var t := _along / (SPEED * STEP)
	for l: Dictionary in _legs:
		var f := fposmod(t + float(l.phase), 1.0)
		var z: float                                       # three quarters of the time it stands
		var lift := 0.0
		if f < 0.75:
			z = lerpf(-0.62, 0.62, f / 0.75)
		else:
			var u := (f - 0.75) / 0.25
			z = lerpf(0.62, -0.62, smoothstep(0.0, 1.0, u))
			lift = sin(u * PI) * 0.30
		(l.node as Node3D).position = l.hip + Vector3(0, lift, 0)
		(l.node as Node3D).rotation.x = -atan2(z, 1.75)
		var down := f < 0.75
		if down and not l.down and d < 70.0:
			sound("moss_step", _body.transform * (l.hip as Vector3) - Vector3(0, 1.6, 0), -4.0, rng.randf_range(0.9, 1.1), 70.0)
			shake(0.05, 14.0)
		l.down = down
	# It looks at you, in its own time.
	if _fed >= 0.0:
		_fed += delta
		if _fed > 2.5 and _fed - delta <= 2.5:
			keepsake(&"wonder_moss")
		if _fed > 7.0:
			_fed = -1.0
	var near := ahead.length() < 12.0 and ahead.z < 0.0
	_look = lerp_angle(_look, clampf(atan2(-ahead.x, -ahead.z - 2.0), -0.7, 0.7) if near else 0.25 * sin(_along * 0.3), clampf(delta * 0.8, 0.0, 1.0))
	var now := Time.get_ticks_msec() * 0.001
	var joy := smoothstep(0.0, 1.5, _fed) * smoothstep(7.0, 5.5, _fed) if _fed >= 0.0 else 0.0
	_head.rotation = Vector3(0.05 * sin(now * 0.7) - 0.10 * (1.0 - _go) + 0.30 * joy, _look, 0.10 * joy * sin(now * 5.0))
	_blink -= delta
	if _blink < -0.35:
		_blink = rng.randf_range(2.5, 7.0)
	for e: Node3D in _eyes:
		e.scale.y = 0.12 if _blink < 0.0 or joy > 0.4 else 1.0
	_hum -= delta
	if _hum < 0.0 and d < 60.0:
		_hum = rng.randf_range(9.0, 18.0)
		sound("moss_low", _body.position + Vector3(0, 2, 0), -6.0, rng.randf_range(0.9, 1.05), 80.0)


func rest() -> void:
	_fed = -1.0
