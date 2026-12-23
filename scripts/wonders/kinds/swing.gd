extends Wonder
## The Swing: a rope swing under a great red tree. From the trail it is going,
## high and steady, with nobody on it. Come close and it stops dead. Push it, and
## somebody is glad.

const LIMB := 5.5            # how high the ropes hang from
const LONG := 4.6
const WAY := Vector3(0.80, 0, -0.60)      # the limb reaches out to the open side
const AT := Vector3(5.0, 0, -3.75)

var _pivot := Node3D.new()
var _swing := 0.0            # radians, how far it goes
var _t := 0.0
var _held := false
var _pushed := -1.0
var _creak := 0.0


func build() -> void:
	var y := g(0, 0)
	TownProps.grow(self, [["spreading", Transform3D(Basis(Vector3.UP, 1.9 + PI * 0.75).scaled(Vector3.ONE * 2.0), Vector3(0, y - 0.1, 0)), Color(0.60, 0.20, 0.07)]])
	var c := CylinderShape3D.new()
	c.radius = 0.95
	c.height = 5.0
	body_of(c, Transform3D(Basis(), Vector3(0, y + 2.3, 0)))
	await breathe()
	var foot := g(AT.x, AT.z)
	# The limb it hangs from: long, bare, worn pale where the ropes have rubbed.
	var on := func(out: float, high: float, off := 0.0) -> Vector3: return WAY * out + WAY.cross(Vector3.UP) * off + Vector3(0, high, 0)
	tm.tube([on.call(-0.35, y + 2.9), on.call(1.5, y + 4.7, 0.1), on.call(3.2, foot + LIMB - 0.05, 0.12), on.call(5.0, foot + LIMB + 0.02, 0.05), on.call(6.6, foot + LIMB + 0.02), on.call(7.9, foot + LIMB + 0.45, -0.1), on.call(9.2, foot + LIMB + 1.3, 0.2)], [0.40, 0.36, 0.255, 0.215, 0.17, 0.10, 0.015], "log", 16)
	tm.tube([on.call(6.9, foot + LIMB + 0.1), on.call(7.7, foot + LIMB + 0.05, 0.7), on.call(8.5, foot + LIMB + 0.55, 1.5)], [0.11, 0.06, 0.01], "log", 9)
	tm.tube([on.call(3.6, foot + LIMB + 0.1), on.call(4.0, foot + LIMB + 0.8, -0.35), on.call(4.7, foot + LIMB + 1.7, -0.5)], [0.10, 0.055, 0.01], "log", 9)
	commit("Limb", null, 420.0).material_override = look("swing_bark", "wonder_ware", {"base": Color(0.45, 0.40, 0.33), "deep": Color(0.12, 0.10, 0.08), "high": Color(0.62, 0.56, 0.47), "spot": Color(0.21, 0.21, 0.12), "spots": 0.5, "grain": Vector3(2.0, 15.0, 15.0), "grain_amount": 0.8, "gloss": 0.1, "baked": 0.0})
	add_child(_pivot)
	_pivot.position = Vector3(AT.x, foot + LIMB - 0.14, AT.z)
	sculpt("swing", look("swing_wood", "wonder_ware", {"base": Color(0.56, 0.47, 0.33), "deep": Color(0.20, 0.145, 0.09), "high": Color(0.74, 0.66, 0.51), "spot": Color(0.42, 0.36, 0.25), "spots": 0.4, "grain": Vector3(5.0, 45.0, 45.0), "grain_amount": 0.5, "gloss": 0.22}), Transform3D(Basis(), Vector3(0, -LONG, 0)), _pivot, 300.0)
	# The hollow a great many feet have scuffed.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var along := Basis(Vector3.UP, atan2(-WAY.z, WAY.x))
	for i in 12:
		for k in 12:
			for q: Vector2 in [Vector2(i, k), Vector2(i + 1, k), Vector2(i + 1, k + 1), Vector2(i, k), Vector2(i + 1, k + 1), Vector2(i, k + 1)]:
				var uv := q / 12.0
				var p := AT + along * Vector3((uv.x - 0.5) * 3.2, 0, (uv.y - 0.5) * 6.0)
				st.set_uv(uv)
				st.set_normal(Vector3.UP)
				st.add_vertex(Vector3(p.x, g(p.x, p.z) + 0.03, p.z))
	var worn := MeshInstance3D.new()
	worn.mesh = st.commit()
	worn.material_override = look("swing_scuff", "wonder_scuff", {"soil": earth().lerp(Color(0.21, 0.145, 0.09), 0.75)})
	worn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	worn.visibility_range_end = 140.0
	add_child(worn)
	await breathe()
	use_spot(Vector3(AT.x, foot + 0.8, AT.z), 2.4, func() -> String: return "Push the swing" if _held and _pushed < 0.0 else "", func() -> void:
		_pushed = 0.0
		_held = false
		_t = 0.0
		sound("swing_child", Vector3(AT.x, foot + 1.2, AT.z), -2.0, 1.0, 40.0))
	await boulders([[-3.4, 1.6, 0.7], [-3.0, 2.6, 0.4]])
	chest(Vector3(-2.2, g(-2.2, 2.6), 2.6), 2, 0.7)


func tick(delta: float, _d: float) -> void:
	_t += delta
	var p := you()
	var near := Vector2(p.x - AT.x, p.z - AT.z).length()
	if _pushed >= 0.0:
		var was := _pushed
		_pushed += delta
		_swing = move_toward(_swing, 0.95 if _pushed < 9.0 else 0.0, delta * 0.28)
		if was < 13.0 and _pushed >= 13.0:
			sound("swing_child", _pivot.position + Vector3(0, -3, 0), -8.0, 0.86, 30.0)
			if not keepsake(&"wonder_ribbon"):
				say("\"Again.\"", 4.0)
		if _pushed > 60.0:
			_pushed = -1.0
	elif near < 7.5 and in_view(to_global(_pivot.position + Vector3(0, -2, 0)), 1.0):
		if not _held:
			_held = true                              # all at once, as if caught by the ropes
			sound("ship_creak", _pivot.position, -8.0, 1.9, 25.0)
		_swing = move_toward(_swing, 0.0, delta * 2.6)
	elif near > 12.0:
		_held = false
		_swing = move_toward(_swing, 0.62, delta * 0.16)
	_pivot.basis = Basis(Vector3.UP, atan2(-WAY.z, WAY.x)) * Basis(Vector3.RIGHT, sin(_t * 1.46) * _swing) * Basis(Vector3.BACK, sin(_t * 0.7) * 0.02)
	_creak -= delta
	if _creak < 0.0 and _swing > 0.15:
		_creak = PI / 1.46
		sound("ship_creak", _pivot.position, -15.0 + _swing * 6.0, rng.randf_range(2.0, 2.3), 45.0)


func rest() -> void:
	_pushed = -1.0
	_held = false
	_swing = 0.62
