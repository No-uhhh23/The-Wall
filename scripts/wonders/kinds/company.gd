extends Wonder
## The Company: a sheet of water no deeper than a coin, and so still that it holds
## the whole sky. You are not alone in it. Look up and there is nobody there.
## Look down again, and they have come closer.

const R := 9.0
const MANY := 9

var _mat: ShaderMaterial
var _who: Array = []                      # {node, at: Vector2, tall, turn}
var _water := 0.0
var _rest_t := 0.0
var _whisper := 0.0
var _met := false


func build() -> void:
	var y := g(0, 0)
	for i in 48:
		var a := TAU * i / 16.0
		var r: float = R * [0.35, 0.7, 1.0][i / 16]
		y = maxf(y, g(cos(a) * r, sin(a) * r))
	_mat = look("company", "wonder_company")
	var q := PlaneMesh.new()
	q.size = Vector2(R * 2.3, R * 2.3)
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = _mat
	mi.position.y = y + 0.03
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 260.0
	add_child(mi)
	_mat.set_shader_parameter("radius", R)
	_water = y + 0.03
	for i in MANY:
		# The Onlookers' bodies, in cloth: they hang by the feet from the under side of the water.
		var mat := look("mirrored%d" % (i % 3), "wonder_mirrored", {"cloth": [Color(0.050, 0.050, 0.060), Color(0.085, 0.050, 0.042), Color(0.060, 0.066, 0.050)][i % 3]})
		mat.render_priority = -1
		var body := sculpt("onlooker%d" % (i % 4), mat, Transform3D(), null, 120.0)
		body.mesh = mirrored("onlooker%d" % (i % 4))
		body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_who.append({"node": body, "at": Vector2.ZERO, "tall": rng.randf_range(0.94, 1.10), "turn": 0.0})
		await breathe()
	_place(R * 0.98)
	# Somebody's shoes, side by side at the edge, as you leave them at a door.
	var hide := look("boots_b", "wonder_ware", {"base": Color(0.115, 0.095, 0.080), "deep": Color(0.045, 0.030, 0.020), "high": Color(0.36, 0.27, 0.18), "spot": Color(0.17, 0.155, 0.10), "spots": 0.6, "grain": Vector3.ONE * 55.0, "grain_amount": 0.45, "gloss": 0.30})
	for s: float in [-1.0, 1.0]:
		sculpt("boot_low", hide, Transform3D(Basis(Vector3.UP, PI + 0.1) * Basis.from_scale(Vector3(s, 1, 1)), Vector3(1.6 + s * 0.12, g(1.6, -R - 0.7) - 0.01, -R - 0.7)), null, 60.0)
	use_spot(Vector3(0, y + 0.2, 0), 2.2, func() -> String: return "Kneel and look" if _met and not memory().get("kept", false) else "", func() -> void: keepsake(&"wonder_glass"))
	chest(Vector3(-2.4, g(-2.4, R + 2.2), R + 2.2), 2, 0.3)


func _place(r: float) -> void:
	for i in MANY:
		var a := TAU * (i + rng.randf_range(-0.25, 0.25)) / MANY
		_who[i].at = Vector2(cos(a), sin(a)) * r
		_who[i].turn = atan2(cos(a), sin(a))              # facing the middle
	_hang()


## Upside down is a half turn about their own front-to-back line, in a mesh already mirrored.
func _hang() -> void:
	for w: Dictionary in _who:
		(w.node as Node3D).transform = Transform3D(Basis(Vector3.UP, w.turn) * Basis(Vector3.BACK, PI) * Basis.from_scale(Vector3.ONE * float(w.tall)), Vector3(w.at.x, _water + 0.02, w.at.y))


func tick(delta: float, d: float) -> void:
	_mat.set_shader_parameter("dark", night())
	for w: Dictionary in _who:
		var m := (w.node as MeshInstance3D).material_override as ShaderMaterial
		m.set_shader_parameter("dark", night())
		m.set_shader_parameter("water", to_global(Vector3(0, _water, 0)).y)
		m.set_shader_parameter("pool", Vector3(global_position.x, global_position.z, R))
	var c := camera()
	var p := you()
	if c == null or d > R + 14.0:
		return
	# You see them only by looking down; whenever you do not, they walk.
	var down := -c.global_basis.z.y
	var watching := down < -0.10 and in_view(global_position, R * 0.7)
	if not watching and d < R + 6.0:
		for i in _who.size():
			var w: Dictionary = _who[i]
			var to: Vector2 = Vector2(p.x, p.z) - w.at
			var stop := 1.3 + 0.35 * (i % 3)
			if to.length() > stop:
				w.at += to.normalized() * minf(delta * 1.5, to.length() - stop)
			w.turn = atan2(-to.x, -to.y)
		_hang()
	elif watching and not _met:
		for w: Dictionary in _who:
			if (w.at as Vector2).distance_to(Vector2(p.x, p.z)) < 2.2:
				_met = true
				sound("near_breath", p + Vector3(0, 1.6, 0.4), -6.0, 0.9, 12.0)
				break
	_whisper -= delta
	if _whisper < 0.0 and d < R:
		_whisper = rng.randf_range(9.0, 16.0)
		sound("table_murmur", Vector3(0, -0.5, 0), -19.0, 0.7, 25.0)


func rest() -> void:
	_met = false
	_place(R * 0.98)
