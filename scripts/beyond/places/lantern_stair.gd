extends "res://scripts/beyond/places/stead.gd"
## Every One Come Home: a hill of stones with a stair wound round it, and on every turn
## the iron staffs of those who went out on the cloud, a lantern each. One is dark.

const TURNS := 2.25
const HIGH := 6.6
const FOOT := 8.6
const N := 27
const DARK := 19

var _flames: Array = []
var _light: OmniLight3D
var _lit := -1.0
var _at_dark := Vector3.ZERO


func tint() -> Dictionary:
	return {"stone_a": Color(0.42, 0.43, 0.47), "stone_b": Color(0.30, 0.31, 0.36), "stone_c": Color(0.53, 0.52, 0.52)}


var _low := 0.0      # how far the ground lies down where the stair begins


## The way up: t from 0 at the ground to 1 at the top.
func _way(t: float, out_ := 0.0) -> Vector3:
	var a := 1.1 + TAU * TURNS * t
	var r := lerpf(FOOT, 1.7, pow(t, 0.92)) + out_
	return Vector3(cos(a) * r, HIGH * t + _low * pow(1.0 - clampf(t, 0.0, 1.0), 6.0), sin(a) * r)


func draw() -> void:
	_low = minf(0.0, k._g(cos(1.1) * FOOT, sin(1.1) * FOOT) + 0.08)
	# the hill itself, stones on stones; its heart is solid
	k.tm.lathe(Vector3.ZERO, [Vector2(FOOT - 0.8, -1.6), Vector2(FOOT - 1.4, 0.1), Vector2(5.7, 1.7), Vector2(4.0, 3.3), Vector2(2.4, 5.0), Vector2(1.3, HIGH - 0.4), Vector2(0, HIGH - 0.3)], 22, "boulder")
	for i in 640:
		var t := 1.0 - pow(rng.randf(), 0.62)
		var a := rng.randf() * TAU
		var y := lerpf(-0.3, HIGH - 0.5, t)
		var r := lerpf(FOOT - 0.55, 1.4, t) + rng.randfn(0, 0.12)
		var s := rng.randf_range(0.8, 1.7) * lerpf(1.15, 0.7, t)
		k.stones.put("round" if i % 3 else "field", Vector3(cos(a) * r, y + minf(k._g(cos(a) * r, sin(a) * r), 0.0) * (1.0 - t), sin(a) * r), Vector3(s * 1.2, s * 0.7, s), Kit.Loose.turned(rng.randfn(0, 14), -rad_to_deg(a), rng.randfn(0, 14)), 0.35, 0.25, 0.15 if i % 5 == 0 else 0.0)
	# the stair, slab over slab
	var solid := PackedVector3Array()
	var steps := 104
	for i in steps:
		var t := (i + 0.5) / steps
		var p := _way(t)
		var q := _way(t + 0.004)
		var yaw := rad_to_deg(atan2(q.x - p.x, q.z - p.z))
		k.stones.put("flat", p + Vector3(0, -0.02, 0), Vector3(rng.randf_range(1.55, 1.9), 0.30, 0.95), Kit.Loose.turned(rng.randfn(0, 1.5), yaw, rng.randfn(0, 1.5)), 0.1, 0.4)
	for i in 80:
		var q := [_way(i / 80.0, -0.9), _way((i + 1) / 80.0, -0.9), _way((i + 1) / 80.0, 0.9), _way(i / 80.0, 0.9)]
		solid.append_array([q[0], q[1], q[2], q[0], q[2], q[3]])
		var d: Array = [q[3] - Vector3(0, 1.4, 0), q[2] - Vector3(0, 1.4, 0)]
		solid.append_array([q[3], q[2], d[1], q[3], d[1], d[0]])
	var sh := ConcavePolygonShape3D.new()
	sh.backface_collision = true
	sh.set_faces(solid)
	k.tm.add_shape(sh, Transform3D.IDENTITY, "stone")
	# the staffs: each bent by whoever's hand made it
	for i in N:
		var t := (i + 0.6) / N
		var p := _way(t, 0.95) + Vector3(0, -0.3, 0)
		var tall := rng.randf_range(2.5, 3.0)
		var a := atan2(p.z, p.x)
		var out_ := Vector3(cos(a), 0, sin(a))
		var side := out_.cross(Vector3.UP) * (1.0 if i % 2 else -1.0)
		var lean := out_ * rng.randf_range(0.05, 0.28) + side * rng.randfn(0, 0.10)
		var top := p + lean + Vector3(0, tall, 0)
		var hook := top + out_ * 0.42 + Vector3(0, 0.10, 0)
		k.tm.tube([p, p.lerp(top, 0.5) + side * 0.04, top, top + out_ * 0.14 + Vector3(0, 0.26, 0), top + out_ * 0.34 + Vector3(0, 0.27, 0), hook, hook - Vector3(0, 0.08, 0) - out_ * 0.08], [0.045, 0.040, 0.034, 0.030, 0.026, 0.02, 0.014], "iron_rust" if i % 3 else "iron", 7)
		if i % 4 == 1:      # a twist in the shaft
			for j in 5:
				k.fine.lathe(p.lerp(top, 0.35 + j * 0.05), [Vector2(0.0, -0.05), Vector2(0.075, 0), Vector2(0, 0.05)], 6, "iron")
		k.rope(hook + Vector3(0, 0.0, 0), hook - Vector3(0, 0.22, 0), 0.0, 0.012, "iron")
		var l := hook - Vector3(0, 0.24, 0)
		if i == DARK:
			_at_dark = l
		var big := rng.randf_range(1.35, 1.8)
		TownFurniture.lantern(k.tm, l, "glass_dark", big)
		_flames.append(Transform3D(Basis.from_scale(Vector3.ONE * big), l - Vector3(0, 0.35 * big, 0)))
		# what they left with it
		match i % 5:
			0: k.flags.streamer(p.lerp(top, 0.78), (side + Vector3(0, -0.3, 0)).normalized(), 0.9, 0.11, [Kit.Flags.RUST, Kit.Flags.STORM, Kit.Flags.SALT][i % 3], true)
			1: Kit.TownWares.boots(k.fine, _way(t, 0.45) + Vector3(0, 0.14, 0), i * 50.0)
			2: Kit.TownWares.hanging_coil(k.fine, p.lerp(top, 0.62), 0.16)
			3: Kit.TownWares.candle(k.fine, _way(t, 0.55) + Vector3(0, 0.14, 0), 0.10 + 0.05 * (i % 3))
			4: Kit.TownWares.round_loaf(k.fine, _way(t, 0.5) + Vector3(0, 0.14, 0), 0.7)
	# the top: a bench for one, looking out
	k.stones.put("flat", Vector3(0, HIGH - 0.08, 0), Vector3(3.6, 0.42, 3.4), Kit.Loose.turned(0, 20, 0), 0.05, 0.5)
	k.tm.add_shape(TownMesh.cyl_shape(1.8, 0.4), Transform3D(Basis(), Vector3(0, HIGH - 0.12, 0)), "stone")
	k.stones.put("field", Vector3(0.7, HIGH + 0.25, 0.5), Vector3(1.3, 0.45, 0.5), Kit.Loose.turned(0, 130, 0), 0.1, 0.4)
	# two stones to go in between, worn by hands at the height of a hand
	var g := _way(0.0)
	for s: float in [-1.0, 1.0]:
		var q := _way(0.0, s * 1.7)
		k.stones.put("field", Vector3(q.x, k._g(q.x, q.z) + 1.0, q.z), Vector3(1.0, 3.6 if s > 0 else 3.0, 0.7), Kit.Loose.turned(4.0 * s, 60.0, -5.0 * s), 0.3, 0.3)
		k.pole_shape(Vector3(q.x, -0.5, q.z), Vector3(q.x, 2.2, q.z), 0.45)
	for i in 7:
		var q := g + (g.normalized() * 1.1 * (i + 1)) + Vector3(sin(i * 1.3) * 0.5, 0, cos(i * 1.7) * 0.4)
		k.stones.put("flat", Vector3(q.x, k._g(q.x, q.z) + 0.02, q.z), Vector3(1.5, 0.26, 1.0), k.stones.lie(q.x, q.z, i * 40.0), 0.5, 0.5)


var _multi: MultiMesh


func dress() -> void:
	var drop := CapsuleMesh.new()
	drop.radius = 0.114
	drop.height = 0.33
	drop.radial_segments = 10
	drop.rings = 3
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(1.0, 0.74, 0.40) * 1.6
	var at := []
	for i in _flames.size():
		at.append(_xf(i, 1.0 if i != DARK else 0.0))
	_multi = many(drop, glow, at, 700.0)
	lamp(_way(0.12, 0.6) + Vector3(0, 2.3, 0), Color(1.0, 0.68, 0.38), 1.6, 9.0)
	lamp(_way(0.55, 0.6) + Vector3(0, 2.3, 0), Color(1.0, 0.68, 0.38), 1.6, 9.0)
	_light = lamp(_at_dark, Color(1.0, 0.72, 0.42), 0.0, 10.0)
	use_spot(_at_dark - Vector3(0, 1.1, 0), 2.2, func() -> String: return "" if _lit >= 0.0 else "Light the dark one", func() -> void:
		_lit = 0.0
		sound("snuff", _at_dark, 0.0))


func _xf(i: int, s: float) -> Transform3D:
	var f: Transform3D = _flames[i]
	return Transform3D(f.basis * Basis.from_scale(Vector3.ONE * maxf(s, 0.0001)), f.origin)


func tick(delta: float, _d: float) -> void:
	if _multi == null or _lit < 0.0 or _lit > 14.0:
		return
	var was := _lit
	_lit += delta
	# they all go out for one breath, and come back one after another from the bottom
	for i in N:
		var on := clampf((_lit - 2.4 - i * 0.22) * 4.0, 0.0, 1.0)
		if i == DARK:
			on = clampf((_lit - 9.4) * 2.0, 0.0, 1.0) * 1.4
		_multi.set_instance_transform(i, _xf(i, maxf(1.0 - _lit * 3.0, on) if i != DARK else on))
	_light.light_energy = 2.4 * clampf((_lit - 9.4) * 2.0, 0.0, 1.0)
	if was < 9.4 and _lit >= 9.4:
		sound("chimes_all", _at_dark, 0.0, 0.8, 90.0)
		chest(_way(1.0) + Vector3(-0.7, 0.15, -0.6), 3, 200.0)
		say("They all go out for the length of a breath, and come back one by one, from the bottom up, as if somebody were walking home past them. The last one stops at yours.", 8.0)
