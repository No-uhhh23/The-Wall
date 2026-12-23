extends BeyondPlace
## Widow's Light: a lighthouse on an island, built by hand by somebody who was
## not a builder. The lamp turns although nobody tends it. From the beach you
## can see her on the gallery. When you get there she is somewhere else. Turn
## the lamp out to sea and, far off, something turns a lamp back.

const TALL := 25.0
const FOOT := 5.6
const TOP := 3.5
const TURNS := 2.6
const LAMP := Color(1.0, 0.86, 0.60)

var _beam := Node3D.new()
var _spot: SpotLight3D
var _core: OmniLight3D
var _haze: ShaderMaterial
var _widow: MeshInstance3D
var _stands: Array[Vector3] = []
var _stand := 0
var _to_sea := 0.0
var _yaw := 0.0
var _far: MeshInstance3D
var _blink := 0.0
var _base := 0.0


func _r(y: float) -> float:
	var f := clampf(y / TALL, 0.0, 1.0)
	return lerpf(FOOT, TOP, pow(f, 0.8)) + 0.14 * sin(y * 1.1)


func build() -> void:
	wake = 420.0
	_base = g(0, 0)
	# The tower, courses of beach stone, a little out of true.
	var prof: Array = [Vector2(FOOT + 0.9, -1.6), Vector2(FOOT + 0.7, 0.35), Vector2(FOOT + 0.05, 0.75)]
	var y := 1.6
	while y < TALL - 0.6:
		prof.append(Vector2(_r(y), y))
		y += 1.5
	prof.append(Vector2(_r(TALL), TALL))
	tm.lathe(Vector3(0, _base, 0), prof, 34, "light_stone", Vector3(0.5, 0, 0.3))
	for k in 5:                              # solid as it looks: it narrows and leans, and the stair needs the room
		var ring := PackedVector3Array()
		for h: float in [TALL * k / 5.0 - (1.5 if k == 0 else 0.0), TALL * (k + 1) / 5.0]:
			for i in 20:
				ring.append(Vector3(0, _base + h, 0) + Vector3(0.5, 0, 0.3) * pow(maxf(h, 0.0) / TALL, 2.0) + Vector3(_r(h) - 0.1, 0, 0).rotated(Vector3.UP, TAU * i / 20.0))
		var wall := ConvexPolygonShape3D.new()
		wall.points = ring
		tm.add_shape(wall, Transform3D(), "stone")
	await breathe()
	await _stairs()
	_door()
	put("Tower", 1500.0)
	await breathe()
	await _gallery()
	put("Lantern", 1500.0)
	await breathe()
	_light()
	_yard()
	put("Yard", 220.0)
	await breathe()
	_widow = sculpt("onlooker0", stone("widow", Color(0.055, 0.055, 0.07), Color(0.04, 0.04, 0.05), Color(0.16, 0.17, 0.18), 0.12, 0.2))
	_stands = [Vector3(1.4, _base + TALL + 0.42, 4.1), Vector3(-9.0, g(-9.0, -7.0), -7.0), Vector3(21.0, g(21.0, 25.0), 25.0), Vector3(-19.0, g(-19.0, 21.0), 21.0)]
	_put_widow(0)
	await boulders([[-13, 9, 1.0], [-15, 11, 0.6], [16, -9, 1.2], [11, 17, 0.8], [27, 14, 1.4], [-26, -4, 1.1], [-24, 27, 0.9], [5, 30, 1.3]])
	var c := Vector3(-3.6, _base + TALL + 0.42, 1.9)
	chest(c, 5, -1.1)
	use_spot(Vector3(0, _base + TALL + 1.5, -3.6), 2.4, func() -> String:
		return "Turn the lamp out to sea" if _to_sea <= 0.0 else "", _turn)


## Where the stair's inner edge runs. It leaves the wall's side before the top and
## comes up outside the gallery: under it there is no room for a head.
func _inner(h: float) -> float:
	var r := _r(h) - 0.35 if h > 0.8 else FOOT + 0.2
	return lerpf(r, 5.95, smoothstep(TALL - 7.5, TALL - 3.2, h))


## Treads built into the wall, winding up outside to the gallery.
func _stairs() -> void:
	var n := 116
	for i in n:
		var f := float(i) / (n - 1)
		var h := lerpf(0.25, TALL + 0.16, f)
		var a := -0.35 + TURNS * TAU * f
		var inner := _r(h) - 0.35 if h > 0.8 else FOOT + 0.2       # every tread is let into the wall
		var stand := _inner(h) - inner
		var wide := 2.05 + stand
		var d := Vector3(sin(a), 0, -cos(a))
		var lean := Vector3(0.5, 0, 0.3) * pow(h / TALL, 2.0)
		var mid := Vector3(0, _base + h, 0) + lean + d * (inner + wide * 0.5)
		tm.push(Transform3D(Basis(Vector3.UP, -a), mid))
		var deep := TAU * TURNS * (inner + wide) / n + 0.16
		tm.box(Vector3(0, -0.11 + rng.randf_range(-0.012, 0.012), 0), Vector3(deep * 0.98, 0.22, wide + rng.randf_range(-0.08, 0.05)), "light_step", Vector3(0, rng.randf_range(-2.0, 2.0), rng.randf_range(-0.8, 0.8)), false)
		if h < 3.4:                        # the first ones stand on a footing
			tm.box(Vector3(0, -0.22 - (h + 0.6) * 0.5, 0), Vector3(deep * 0.98, h + 0.6, wide - 0.12), "light_stone", Vector3.ZERO, false)
		elif i % 2 == 0:                   # a stone bracket under every other one
			tm.push_at(Vector3(0, -0.22, wide * 0.5 - 0.87))
			tm.lathe(Vector3(0, -0.62, 0.45), [Vector2(0.0, 0.0), Vector2(0.10, 0.02), Vector2(0.20, 0.30), Vector2(0.26, 0.62)], 8, "light_step", Vector3(0, 0, -0.3))
			tm.pop()
			if stand > 0.25:               # and a raking timber where they reach far out
				beam([Vector3(0, -0.24, -wide * 0.5 + 0.35), Vector3(0, -1.0 - stand * 0.8, wide * 0.5 - 0.42)], 0.20, 0.20, "wreck_rib", Vector3.RIGHT)
		tm.pop()
		if i % 24 == 23:
			await breathe()
	# One smooth ramp to walk on, and a rail to keep you on it.
	var faces := PackedVector3Array()
	var rail: Array = []
	var thick: Array = []
	var last: Array = []
	for i in n + 1:
		var f := float(i) / n
		var h := lerpf(0.05, TALL + 0.42, f)
		var a := -0.40 + TURNS * TAU * f
		var inner := _inner(h)
		var lean := Vector3(0.5, 0, 0.3) * pow(h / TALL, 2.0)
		var d := Vector3(sin(a), 0, -cos(a))
		var p := Vector3(0, _base + h, 0) + lean + d * (minf(inner, _r(h)) - 0.3)
		var q := Vector3(0, _base + h, 0) + lean + d * (inner + 2.05)
		if not last.is_empty():
			for v: Vector3 in [last[0], last[1], q, last[0], q, p]:
				faces.append(v)
			for v: Vector3 in [last[1], last[1] + Vector3(0, 1.0, 0), q + Vector3(0, 1.0, 0), last[1], q + Vector3(0, 1.0, 0), q]:
				faces.append(v)
		last = [p, q]
		if i % 5 == 0 and i > 2:
			var post := q - d * 0.10
			beam([post - Vector3(0, 0.35, 0), post + Vector3(0, 0.95, 0)], 0.09, 0.09, "wreck_rib", d)
			rail.append(post + Vector3(0, 0.90 + rng.randf_range(-0.03, 0.03), 0))
			rail.append(post + Vector3(sin(a + 0.07) * 0.02, 0.80, 0) + Vector3(cos(a), 0, sin(a)) * 0.55 + Vector3(0, 0.28 * TALL / 50.0, 0))
			thick.append(0.03)
			thick.append(0.03)
	for v: Vector3 in [last[0], last[1], last[1] + Vector3.UP, last[0], last[1] + Vector3.UP, last[0] + Vector3.UP]:
		faces.append(v)                    # and nothing beyond the last tread
	beam([last[0].lerp(last[1], 0.15) + Vector3(0, 0.92, 0), last[1] + Vector3(0, 0.95, 0)], 0.10, 0.10, "wreck_rib")
	beam([last[0].lerp(last[1], 0.15) - Vector3(0, 0.2, 0), last[0].lerp(last[1], 0.15) + Vector3(0, 1.0, 0)], 0.10, 0.10, "wreck_rib", Vector3.RIGHT)
	tm.tube(rail, thick, "wreck_rope", 6)
	var ramp := ConcavePolygonShape3D.new()
	ramp.backface_collision = true
	ramp.set_faces(faces)
	tm.add_shape(ramp, Transform3D(), "stone")


## A door nobody has opened for years, and three small windows, one still lit.
func _door() -> void:
	tm.push(Transform3D(Basis(Vector3.UP, 0.62), Vector3(0, _base, 0)))
	var z := -FOOT - 0.02
	for i in 5:
		beam([Vector3(-0.52 + i * 0.26, 0.35, z), Vector3(-0.52 + i * 0.26, 2.5 - 0.10 * absf(i - 2.0), z + 0.12)], 0.245, 0.09, "wreck_wood", Vector3.FORWARD)
	for h: float in [0.8, 1.9]:
		beam([Vector3(-0.6, h, z - 0.07), Vector3(0.6, h, z - 0.07)], 0.05, 0.11, "wreck_iron")
	for i in 9:                         # its arch of rough stones
		var a := PI * i / 8.0
		tm.push(Transform3D(Basis(Vector3.BACK, a - PI * 0.5), Vector3(cos(a) * 0.88, 1.95 + sin(a) * 0.78, z + 0.05)))
		tm.box(Vector3.ZERO, Vector3(0.36, 0.34, 0.42), "light_step", Vector3(0, 0, rng.randf_range(-3, 3)), false)
		tm.pop()
	for sd: float in [-0.9, 0.9]:
		for k in 4:
			tm.box(Vector3(sd, 0.25 + k * 0.46, z + 0.05), Vector3(0.36 + 0.05 * (k % 2), 0.44, 0.42), "light_step", Vector3(0, rng.randf_range(-3, 3), 0), false)
	tm.pop()
	for w: Array in [[8.5, 2.2, true], [14.5, 4.4, false], [19.0, 0.7, true]]:
		var h: float = w[0]
		var r := _r(h)
		tm.push(Transform3D(Basis(Vector3.UP, w[1]), Vector3(0, _base + h, 0) + Vector3(0.5, 0, 0.3) * pow(h / TALL, 2.0)))
		for sd: float in [-1.0, 1.0]:
			tm.box(Vector3(sd * 0.40, 0, -r), Vector3(0.20, 1.15, 0.34), "light_step", Vector3.ZERO, false)
			tm.box(Vector3(0, sd * 0.62, -r), Vector3(1.05, 0.20, 0.38), "light_step", Vector3.ZERO, false)
		tm.box(Vector3(0, 0, -r + 0.05), Vector3(0.60, 1.05, 0.12), "lantern" if w[2] else "obsidian", Vector3.ZERO, false)
		tm.box(Vector3(0, 0, -r - 0.04), Vector3(0.05, 1.05, 0.05), "wreck_rib", Vector3.ZERO, false)
		tm.box(Vector3(0, 0.08, -r - 0.04), Vector3(0.60, 0.05, 0.05), "wreck_rib", Vector3.ZERO, false)
		tm.pop()


## The gallery, its railing, and the lamp house of driftwood and iron.
func _gallery() -> void:
	var at := Vector3(0.5, _base + TALL, 0.3)
	tm.lathe(at, [Vector2(TOP - 0.1, -1.0), Vector2(TOP + 0.5, -0.45), Vector2(5.7, 0.0), Vector2(5.8, 0.10), Vector2(5.75, 0.38), Vector2(5.5, 0.42), Vector2(0.0, 0.42)], 34, "light_step")
	var floor_ := CylinderShape3D.new()
	floor_.radius = 5.75
	floor_.height = 0.42
	tm.add_shape(floor_, Transform3D(Basis(), at + Vector3(0, 0.21, 0)), "stone")
	var opening := -0.40 + TURNS * TAU
	var posts := 22
	for i in posts:
		var a := TAU * i / posts
		if absf(wrapf(a - opening + 0.12, -PI, PI)) < 0.36:
			continue
		var d := Vector3(sin(a), 0, -cos(a))
		var foot := at + d * 5.45 + Vector3(0, 0.40, 0)
		beam([foot, foot + Vector3(0, 0.6, 0) + d * 0.03, foot + Vector3(0, 1.12, 0)], 0.10, 0.10, "wreck_rib", d)
		var b := TAU * (i + 1) / posts
		if absf(wrapf(b - opening + 0.12, -PI, PI)) >= 0.36:
			var e := Vector3(sin(b), 0, -cos(b))
			for h: float in [0.62, 1.12]:
				beam([foot + Vector3(0, h, 0), at + e * 5.45 + Vector3(0, 0.40 + h, 0)], 0.09, 0.08, "wreck_rib")
			var s := BoxShape3D.new()
			s.size = Vector3(1.65, 1.2, 0.12)
			tm.add_shape(s, Transform3D(Basis(Vector3.UP, -(a + b) * 0.5), at + (d + e).normalized() * 5.45 + Vector3(0, 1.0, 0)), "wood")
	await breathe()
	for i in 8:                              # the lamp house: open between its posts
		var a := TAU * (i + 0.5) / 8.0
		var d := Vector3(sin(a), 0, -cos(a))
		beam([at + d * 2.35 + Vector3(0, 0.4, 0), at + d * 2.30 + Vector3(0, 2.2, 0), at + d * 2.38 + Vector3(0, 4.0, 0)], 0.17, 0.17, "wreck_iron", d)
		var e := Vector3(sin(a + TAU / 8.0), 0, -cos(a + TAU / 8.0))
		for h: float in [0.95, 3.9]:
			beam([at + d * 2.34 + Vector3(0, h, 0), at + e * 2.34 + Vector3(0, h, 0)], 0.10, 0.12, "wreck_iron")
	tm.lathe(at + Vector3(0, 3.95, 0), [Vector2(2.9, -0.08), Vector2(3.0, 0.0), Vector2(2.4, 0.55), Vector2(1.5, 1.25), Vector2(0.75, 1.75), Vector2(0.42, 1.95), Vector2(0.45, 2.15), Vector2(0.30, 2.4), Vector2(0.07, 2.65), Vector2(0.05, 3.9), Vector2(0.0, 3.95)], 16, "roof_lead")
	tm.lathe(at + Vector3(0, 3.95, 0), [Vector2(2.9, -0.08), Vector2(1.5, 0.9), Vector2(0.0, 1.2)], 16, "wreck_wood")
	# The lamp's table, its bowl of oil.
	tm.lathe(at + Vector3(0, 0.4, 0), [Vector2(0.85, 0.0), Vector2(0.8, 0.14), Vector2(0.34, 0.26), Vector2(0.28, 0.9), Vector2(0.55, 1.2), Vector2(0.75, 1.34), Vector2(0.76, 1.42), Vector2(0.6, 1.38), Vector2(0.0, 1.30)], 18, "wreck_bronze", Vector3.ZERO, true)
	tm.flame(at + Vector3(0, 1.66, 0), 0.75, 1.35)


func _light() -> void:
	add_child(_beam)
	_beam.position = Vector3(0.5, _base + TALL + 2.35, 0.3)
	_spot = SpotLight3D.new()
	_spot.light_color = LAMP
	_spot.light_energy = 9.0
	_spot.spot_range = 190.0
	_spot.spot_angle = 9.0
	_spot.spot_attenuation = 0.6
	_spot.rotation.x = -0.10
	_beam.add_child(_spot)
	# The beam in the sea air: two crossed fans that fade with distance and at their edges.
	var m := ImmediateMesh.new()
	m.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for turn: float in [0.0, PI * 0.5]:
		var b := Basis(Vector3.FORWARD, turn)
		for q: Array in [[Vector3(-0.5, 0, -1.4), Vector2(0, 0)], [Vector3(-9.0, 0, -150), Vector2(0, 1)], [Vector3(9.0, 0, -150), Vector2(1, 1)], [Vector3(-0.5, 0, -1.4), Vector2(0, 0)], [Vector3(9.0, 0, -150), Vector2(1, 1)], [Vector3(0.5, 0, -1.4), Vector2(1, 0)]]:
			m.surface_set_uv(q[1])
			m.surface_add_vertex(b * (q[0] as Vector3))
	m.surface_end()
	_haze = ShaderMaterial.new()
	_haze.shader = load("res://art/shaders/lamp_beam.gdshader")
	_haze.set_shader_parameter("tint", LAMP)
	var fan := MeshInstance3D.new()
	fan.mesh = m
	fan.material_override = _haze
	fan.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fan.rotation.x = -0.02
	_beam.add_child(fan)
	_core = lamp(_beam.position + Vector3(0, 0.2, 0), LAMP, 2.0, 16.0)
	_core.distance_fade_begin = 400.0
	# The one that answers, out where there is no land.
	_far = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(26, 26)
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	fm.disable_fog = true
	fm.albedo_texture = mote()
	fm.albedo_color = Color(0.75, 1.0, 0.80)
	q.material = fm
	_far.mesh = q
	_far.visible = false
	add_child(_far)
	_far.global_position = global_position + Vector3(160, 16, -1500)         # north, over open water


## A bench, a table laid for two, nets, a boat that was never finished.
func _yard() -> void:
	var p := Vector3(-8.5, 0, 6.0)
	p.y = g(p.x, p.z)
	tm.push(Transform3D(Basis(Vector3.UP, 0.7), p))
	for k in 3:
		beam([Vector3(-1.1, 0.78, -0.26 + k * 0.26), Vector3(1.1, 0.79, -0.26 + k * 0.26)], 0.25, 0.06, "wreck_wood")
	for sd: float in [-0.85, 0.85]:
		beam([Vector3(sd, -0.2, -0.22), Vector3(sd, 0.75, 0.0)], 0.10, 0.10, "wreck_rib", Vector3.RIGHT)
		beam([Vector3(sd, -0.2, 0.22), Vector3(sd, 0.75, 0.0)], 0.10, 0.10, "wreck_rib", Vector3.RIGHT)
	for sd: float in [-1.0, 1.0]:
		beam([Vector3(-0.9, 0.44, sd * 0.85), Vector3(0.9, 0.44, sd * 0.85)], 0.30, 0.07, "wreck_wood")
		for x: float in [-0.7, 0.7]:
			beam([Vector3(x, -0.2, sd * 0.85), Vector3(x, 0.42, sd * 0.85)], 0.10, 0.10, "wreck_rib", Vector3.RIGHT)
	for sd: float in [-0.18, 0.18]:         # two bowls; one is used
		tm.pot("bowl", Vector3(sd * 2.2, 0.82, sd), 610 + int(sd * 100.0), 0.5, {"plant": "", "collide": false})
	var s := BoxShape3D.new()
	s.size = Vector3(2.2, 0.8, 0.8)
	tm.add_shape(s, Transform3D(Basis(), Vector3(0, 0.4, 0)), "wood")
	tm.pop()
	for i in 5:                              # sticks with nets hung to dry
		var a := 2.0 + i * 0.16
		var q := Vector3(sin(a) * 15.0, 0, -cos(a) * 15.0)
		q.y = g(q.x, q.z)
		beam([q - Vector3(0, 0.4, 0), q + Vector3(0.05, 1.9, 0.04)], 0.09, 0.09, "wreck_rib", Vector3.RIGHT)
		if i > 0:
			var b := 2.0 + (i - 1) * 0.16
			var o := Vector3(sin(b) * 15.0, 0, -cos(b) * 15.0)
			o.y = g(o.x, o.z)
			for k in 6:
				var h := 1.8 - k * 0.24
				var pts: Array = []
				for f in 5:
					pts.append(o.lerp(q, f / 4.0) + Vector3(0, h - sin(f / 4.0 * PI) * (0.18 + 0.02 * k), 0))
				tm.tube(pts, [0.012, 0.012, 0.012, 0.012, 0.012], "wreck_rope", 4)
			for f in 7:
				var top := o.lerp(q, f / 6.0)
				tm.tube([top + Vector3(0, 1.8 - sin(f / 6.0 * PI) * 0.18, 0), top + Vector3(rng.randf_range(-0.08, 0.08), 0.6 - sin(f / 6.0 * PI) * 0.28, 0)], [0.012, 0.012], "wreck_rope", 4)


func _put_widow(i: int) -> void:
	_stand = i
	var at := _stands[i]
	# On the gallery she looks out to sea, elsewhere at you.
	var to := Vector3(0, 0, 1) if i == 0 else (you() - at) * Vector3(1, 0, 1)
	_widow.transform = Transform3D(Basis.looking_at(to.normalized() if to.length() > 0.5 else Vector3.FORWARD, Vector3.UP), at)


func _turn() -> void:
	_to_sea = 22.0
	sound("chain_groan", _beam.position, -4.0, 1.2, 60.0)


func tick(delta: float, d: float) -> void:
	var dark := maxf(night(), 0.0)
	var sea := global_transform.basis.inverse() * Vector3(160, 0, -1500)
	var to := atan2(-sea.x, -sea.z)
	if _to_sea > 0.0:
		var was := _to_sea
		_to_sea -= delta
		_yaw = lerp_angle(_yaw, to, 1.0 - exp(-delta * 1.4))
		if was > 13.0 and _to_sea <= 13.0:
			hear("sea_answer", Vector3(sea.x, 0, sea.z).normalized() * 60.0 + Vector3(0, 20, 0), 3.0, 1.12, 400.0)
		var on := _to_sea < 14.0 and _to_sea > 3.0
		_blink += delta
		_far.visible = on and fposmod(_blink, 2.6) < 1.5
		if was > 2.5 and _to_sea <= 2.5:
			_far.visible = false
			if not keepsake(&"place_widow_ring"):
				say("Out there, a light went on. It was not nearer than last time.", 6.0)
	else:
		_yaw = wrapf(_yaw - delta * 0.38, -PI, PI)
		_far.visible = false
	_beam.rotation.y = _yaw
	_spot.light_energy = lerpf(1.5, 9.0, dark)
	_haze.set_shader_parameter("strength", lerpf(0.05, 0.30, dark))
	_core.light_energy = lerpf(0.8, 2.4, dark) * (0.94 + 0.06 * sin(Time.get_ticks_msec() * 0.009))
	# She is never where you are, and never moves while you look.
	if not in_view(_widow.global_position + Vector3(0, 1, 0), 1.6):
		var p := you()
		if p.distance_to(_widow.position) < 13.0 or (_stand == 0 and p.y > _base + 4.0 and d < 12.0):
			var best := 0
			for i in _stands.size():
				if p.distance_to(_stands[i]) > p.distance_to(_stands[best]):
					best = i
			_put_widow(best)
		elif _stand != 0 and d > 60.0:
			_put_widow(0)
	elif you().distance_to(_widow.position) < 4.5 and _widow.visible:
		_widow.visible = false                 # nobody has ever got that close
		sound("table_hush", _widow.position, 2.0, 0.7, 40.0)
	if not _widow.visible and not in_view(_widow.global_position + Vector3(0, 1, 0), 1.6):
		_widow.visible = true
		_put_widow((_stand + 1) % _stands.size())


func rest() -> void:
	_to_sea = 0.0
	_widow.visible = true
	_put_widow(0)
