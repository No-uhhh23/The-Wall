extends Wonder
## The Audience: chairs on the black sand, in rows, all turned to the sea. Every
## one is taken, somehow, but one. Sit. It is about to begin.

const FAR := 215.0
const LASTS := 17.0

var _show := -1.0
var _beast := Node3D.new()
var _foam: MeshInstance3D
var _foam_mat: ShaderMaterial
var _seat := Vector3.ZERO
var _curtain: Array = []


func build() -> void:
	var ash := look("sea_chair", "wonder_ware", {"base": Color(0.33, 0.30, 0.26), "deep": Color(0.10, 0.09, 0.08), "high": Color(0.55, 0.52, 0.47), "spot": Color(0.42, 0.42, 0.40), "spots": 0.5, "grain": Vector3(46.0, 5.0, 46.0), "grain_amount": 0.8, "gloss": 0.12})
	var at: Array = []
	for row in 5:
		for i in 7:
			if (row * 7 + i) in [3, 12, 33] or rng.randf() < 0.05:
				continue
			var x := (i - 3.0) * 0.98 + (0.34 if row % 2 else 0.0) + rng.randf_range(-0.07, 0.07) + (0.45 if i > 3 else -0.45)
			var z := 0.4 + row * 1.35 + absf(i - 3.0) * -0.10 + rng.randf_range(-0.08, 0.08)
			var b := Basis(Vector3.UP, x * 0.045 + rng.randf_range(-0.09, 0.09)) * Basis(Vector3.RIGHT, rng.randf_range(-0.03, 0.05)) * Basis(Vector3.BACK, rng.randf_range(-0.05, 0.05))
			var p := Vector3(x, g(x, z) - rng.randf_range(0.02, 0.09), z)
			if row == 2 and i == 3:
				_seat = p
			at.append(Transform3D(b, p))
	if _seat == Vector3.ZERO:
		_seat = Vector3(-0.45, g(-0.45, 3.1) - 0.03, 3.1)
		at.append(Transform3D(Basis(), _seat))
	many(load(DIR % "chair"), ash, at, 170.0)
	await breathe()
	add_child(_beast)
	_beast.visible = false
	var hide := stone("sea_beast", Color(0.022, 0.030, 0.036), Color(0.050, 0.060, 0.064), Color(0.115, 0.13, 0.12), 0.35, 0.2)
	sculpt("leviathan", hide, Transform3D(Basis.from_scale(Vector3.ONE * 9.0), Vector3.ZERO), _beast)
	var q := PlaneMesh.new()
	q.size = Vector2(170, 90)
	_foam_mat = look("sea_foam", "wonder_foam")
	_foam = MeshInstance3D.new()
	_foam.mesh = q
	_foam.material_override = _foam_mat
	_foam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_foam.position = Vector3(0, 0.3 - global_position.y, -FAR)
	_foam.visible = false
	add_child(_foam)
	use_spot(_seat + Vector3(0, 0.5, 0), 1.7, func() -> String: return "Take your seat" if _show < 0.0 else "", func() -> void:
		_show = 0.0
		sound("hush", _seat, -5.0, 1.0, 30.0))
	await boulders([[-6.4, 6.0, 0.9], [6.9, 4.2, 0.7]])
	chest(Vector3(-6.0, g(-6.0, 7.4), 7.4), 3, 0.4)


func tick(delta: float, _d: float) -> void:
	if _show < 0.0:
		return
	var was := _show
	_show += delta
	var t := (_show - 4.0) / LASTS
	_beast.visible = t > 0.0 and t < 1.0
	_foam.visible = t > 0.0 and t < 1.25
	if _beast.visible:
		# Out of the water to the waist of it, over, and down again.
		var turn := lerpf(-1.05, 1.15, smoothstep(0.0, 1.0, t))
		_beast.position = Vector3(lerpf(-34.0, 30.0, t), -global_position.y - 42.0 + sin(t * PI) * 42.0, -FAR)
		_beast.basis = Basis(Vector3.BACK, -turn * 0.55) * Basis(Vector3.UP, PI * 0.5 - 0.45)
	_foam_mat.set_shader_parameter("t", clampf(t / 1.25, 0.0, 1.0))
	_foam.position.x = lerpf(-30.0, 34.0, clampf(t, 0.0, 1.0))
	if was < 4.0 and _show >= 4.0:
		sound("sea_rise", Vector3(0, 6, -60), 4.0, 1.0, 600.0)
	if was < 4.0 + LASTS * 0.93 and _show >= 4.0 + LASTS * 0.93:
		shake(0.35, 30.0)
	if was < 5.0 + LASTS and _show >= 5.0 + LASTS:
		sound("applause", _seat + Vector3(0, 0.8, 0.8), -2.0, 1.0, 45.0)
	if was < 9.0 + LASTS and _show >= 9.0 + LASTS and not keepsake(&"wonder_programme"):
		say("They are clapping for you, too.", 5.0)
	if _show > 40.0:
		_show = -1.0


func rest() -> void:
	_show = -1.0
	_beast.visible = false
	_foam.visible = false
