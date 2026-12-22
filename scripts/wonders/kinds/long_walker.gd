extends Wonder
## The Long Walker: some nights, far off, something forty metres tall is walking.
## Thin legs, thin arms, no hurry. It never comes near. Walk toward it and it
## stops, turns its head, and is no longer there.

const S := 3.7                                # metres per unit of the sculpts
const HIP := 6.6                              # units: how high the hips ride
const THIGH := 3.15
const SHIN := 3.05
const STRIDE := 15.0                          # metres
const STEP := 2.5                             # seconds in the air

var _mat: ShaderMaterial
var _body := Node3D.new()
var _torso: Node3D
var _legs: Array = []                         # {thigh, shin, foot, from, to, t, side}
var _arms: Array = []
var _eyes: Array = []
var _out := false
var _way := Vector3.ZERO
var _t := 0.0
var _rest_t := 40.0
var _fade := 0.0
var _noticed := 0.0
var _met := 0.0
var _turn := 0


func build() -> void:
	_mat = look("walker", "wonder_walker")
	add_child(_body)
	_torso = Node3D.new()
	_body.add_child(_torso)
	sculpt("walker_body", _mat, Transform3D(Basis.from_scale(Vector3.ONE * S), Vector3.ZERO), _torso)
	await breathe()
	for side: float in [-1.0, 1.0]:
		var thigh := _limb("walker_leg", THIGH, 2.5)
		var shin := _limb("walker_leg", SHIN, 2.0)
		var foot := Node3D.new()
		sculpt("walker_foot", _mat, Transform3D(Basis.from_scale(Vector3.ONE * S * 1.9), Vector3(0, 0.55, 0)), foot)
		_body.add_child(foot)
		_legs.append({"thigh": thigh, "shin": shin, "foot": foot, "from": Vector3.ZERO, "to": Vector3.ZERO, "t": 1.0, "side": side})
		var upper := _limb("walker_arm", 2.6, 2.3)
		var fore := _limb("walker_arm", 2.7, 1.9)
		var hand := Node3D.new()
		sculpt("walker_hand", _mat, Transform3D(Basis.from_scale(Vector3(side * -1.0, 1, 1) * S * 2.0), Vector3.ZERO), hand)
		_body.add_child(hand)
		_arms.append({"upper": upper, "fore": fore, "hand": hand, "side": side})
		var e := MeshInstance3D.new()
		var m := SphereMesh.new()
		m.radius = 0.09
		m.height = 0.15
		e.mesh = m
		e.material_override = ArtStyle.glow(Color(1.0, 0.92, 0.75), 2.2)
		e.position = Vector3(side * 0.085, 3.44, -0.64) * S
		e.visible = false
		_torso.add_child(e)
		_eyes.append(e)
		await breathe()
	for n: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		n.extra_cull_margin = 10.0
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false


## A limb of `length` units hanging from its own origin.
func _limb(what: String, length: float, girth: float) -> Node3D:
	var n := Node3D.new()
	sculpt(what, _mat, Transform3D(Basis.from_scale(Vector3(girth, length, girth) * S), Vector3.ZERO), n)
	_body.add_child(n)
	return n


## Far out in front of the player, walking across their view.
func appear(away := 0.0) -> bool:
	var p := player.global_position
	var c := camera()
	var fwd := -(c.global_basis.z if c else Vector3.BACK)
	var a := atan2(fwd.z, fwd.x) + rng.randf_range(-0.5, 0.5)
	for attempt in 14:
		var dir := Vector3(cos(a), 0, sin(a)).rotated(Vector3.UP, attempt * 0.31 * (1 if attempt % 2 else -1))
		var r := away if away > 0.0 else rng.randf_range(260.0, 390.0)
		var at := p + dir * r
		at.y = gen.height_at(at.x, at.z)
		if absf(at.x) > BeyondWorldGen.HALF - 200.0 or at.z > BeyondWorldGen.HALF - 260.0 or at.y < 0.5:
			continue
		# Its head, at least, must stand clear of the land between.
		var clear := true
		for k in range(1, 12):
			var q := p.lerp(at, k / 12.0)
			if gen.height_at(q.x, q.z) > lerpf(p.y + 2.0, at.y + 30.0, k / 12.0):
				clear = false
				break
		if not clear:
			continue
		global_position = at
		_way = dir.cross(Vector3.UP) * (1.0 if rng.randf() < 0.5 else -1.0)
		_way = (_way + dir * 0.12).normalized()
		_plant()
		visible = true
		_out = true
		_t = 0.0
		_fade = 0.0
		_noticed = 0.0
		return true
	return false


func _plant() -> void:
	global_rotation = Vector3(0, atan2(-_way.x, -_way.z), 0)
	for l: Dictionary in _legs:
		var f := global_position + global_basis.x * float(l.side) * 1.1 * S * 0.5 + _way * STRIDE * (0.22 if l.side > 0.0 else -0.22)
		f.y = gen.height_at(f.x, f.z)
		l.from = f
		l.to = f
		l.t = 1.0


func tick(delta: float, d: float) -> void:
	if not _out:
		_rest_t -= delta
		if _rest_t < 0.0 and night() > 0.7:
			_rest_t = 25.0 if not appear() else rng.randf_range(420.0, 900.0)
		return
	_t += delta
	var leaving := _noticed > 4.2 or _t > 80.0 or night() < 0.3
	_fade = move_toward(_fade, 0.0 if leaving else 1.0, delta / (1.6 if _noticed > 0.0 else 7.0))
	_mat.set_shader_parameter("fade", _fade)
	if leaving and _fade <= 0.0:
		_out = false
		visible = false
		return
	if (d < 150.0 or _noticed > 0.0) and _fade > 0.0:
		if _noticed == 0.0:
			sound("walker_stop", Vector3(0, 20, 0), 2.0, 1.0, 500.0)
		_noticed += delta
	_walk(delta)
	if _t > 4.0 and d < float(def.find) and in_view(global_position + Vector3(0, 20, 0), 16.0):
		_met += delta
		if _met > 3.0:
			(get_parent() as Wonders).found(self)


func _walk(delta: float) -> void:
	var still := _noticed > 0.0
	if not still:
		global_position += _way * (STRIDE * 0.5 / STEP) * delta
	# Feet: one is always down; the other swings when it has fallen behind.
	for i in 2:
		var l: Dictionary = _legs[i]
		if l.t >= 1.0 and not still and i == _turn and _legs[1 - i].t >= 1.0:
			var f := global_position + global_basis.x * float(l.side) * 0.5 * S + _way * STRIDE * 0.75         # it lands ahead, and is left behind
			f.y = gen.height_at(f.x, f.z)
			l.from = l.to
			l.to = f
			l.t = 0.0
		if l.t < 1.0:
			l.t = minf(l.t + delta / STEP, 1.0)
			if l.t >= 1.0:
				_turn = 1 - i
				sound("walker_step", to_local(l.to), 0.0, rng.randf_range(0.9, 1.05), 480.0)
	var low := minf(gen.height_at(global_position.x, global_position.z), minf(_at(_legs[0]).y, _at(_legs[1]).y) + 4.0)
	var sway := sin(_t * PI / STEP)
	global_position.y = lerpf(global_position.y, low, clampf(delta * 1.2, 0.0, 1.0))
	_torso.position = Vector3(sway * 0.35, HIP * S - 1.2 + absf(cos(_t * PI / STEP)) * 0.6, 0)
	_torso.rotation = Vector3(-0.10 + sin(_t * 0.7) * 0.02, 0, sway * 0.03)
	if still:                                                   # only the top of it turns
		var to := to_local(player.global_position)
		var k := smoothstep(0.4, 2.0, _noticed)
		_torso.rotation.y = lerp_angle(0.0, atan2(-to.x, -to.z), k)
		for e: Node3D in _eyes:
			e.visible = _noticed > 1.7
	else:
		for e: Node3D in _eyes:
			e.visible = false
	for l: Dictionary in _legs:
		var hip: Vector3 = _torso.transform * (Vector3(float(l.side) * 0.27, -0.25, 0) * S)
		var ankle := to_local(_at(l)) + Vector3(0, 0.9, 0)
		var knee := _bend(hip, ankle, THIGH * S, SHIN * S, Vector3(float(l.side) * 0.15, 0.1, -1.0))
		_hang(l.thigh, hip, knee)
		_hang(l.shin, knee, ankle)
		(l.foot as Node3D).position = ankle - Vector3(0, 0.9, 0)
		(l.foot as Node3D).rotation.x = -sin(clampf(l.t, 0.0, 1.0) * PI) * 0.5
	for a: Dictionary in _arms:
		var sh: Vector3 = _torso.transform * (Vector3(float(a.side) * 0.66, 2.32, 0.04) * S)
		var swing := sin(_t * PI / STEP + (PI if a.side > 0.0 else 0.0)) * (0.0 if still else 1.0)
		var wrist := sh + Vector3(float(a.side) * 1.6, -5.0 * S, -1.5 - swing * 3.2)
		var elbow := _bend(sh, wrist, 2.6 * S, 2.7 * S, Vector3(float(a.side) * 0.5, 0, 1.0))
		_hang(a.upper, sh, elbow)
		_hang(a.fore, elbow, wrist)
		(a.hand as Node3D).position = wrist
		(a.hand as Node3D).rotation = Vector3(0.12 + swing * 0.12, 0, 0)


## Where a foot is now: down, or on its way in a long low arc.
func _at(l: Dictionary) -> Vector3:
	var k := smoothstep(0.0, 1.0, float(l.t))
	return (l.from as Vector3).lerp(l.to, k) + Vector3(0, sin(k * PI) * 4.2, 0)


## The joint between two lengths of limb, bending toward `way`.
static func _bend(a: Vector3, b: Vector3, la: float, lb: float, way: Vector3) -> Vector3:
	var ab := b - a
	var d := clampf(ab.length(), 0.01, (la + lb) * 0.999)
	var n := ab.normalized()
	var x := (la * la - lb * lb + d * d) / (2.0 * d)
	var side := (way - n * way.dot(n)).normalized()
	return a + n * x + side * sqrt(maxf(la * la - x * x, 0.0))


static func _hang(limb: Node3D, from: Vector3, to: Vector3) -> void:
	var y := (from - to).normalized()
	var x := y.cross(Vector3.BACK).normalized()
	limb.transform = Transform3D(Basis(x, y, x.cross(y)), from)


func rest() -> void:
	_out = false
	visible = false
