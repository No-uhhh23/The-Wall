extends Wonder
## The Night Drifter: after dark something like a ray, ninety metres from wing to
## wing, swims slowly over the land, singing. Its lights run along it. It takes no notice.

const SPAN := 46.0           # half of it, metres
const SPEED := 9.0

var _mi: MeshInstance3D
var _mat: ShaderMaterial
var _t := 0.0
var _out := false
var _way := Vector3.ZERO
var _rest_t := 6.0
var _sing := 12.0
var _met := 0.0


func build() -> void:
	_mat = look("drifter", "wonder_drifter")
	_mi = sculpt("drifter", _mat, Transform3D(Basis.from_scale(Vector3.ONE * SPAN), Vector3.ZERO))
	_mi.extra_cull_margin = 20.0
	_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false


## Comes in from far off, and will pass near the player, not right over them.
func appear(from_far := 620.0) -> void:
	var p := player.global_position
	var a := rng.randf() * TAU
	var side := Vector3(cos(a + PI * 0.5), 0, sin(a + PI * 0.5)) * rng.randf_range(50.0, 140.0) * (1.0 if rng.randf() < 0.5 else -1.0)
	global_position = p + Vector3(cos(a), 0, sin(a)) * from_far + side + Vector3(0, 95, 0)
	_way = -Vector3(cos(a), 0, sin(a))
	rotation.y = atan2(-_way.x, -_way.z)
	visible = true
	_out = true
	_t = 0.0


func tick(delta: float, d: float) -> void:
	if not _out:
		visible = false
		_rest_t -= delta
		if _rest_t < 0.0 and night() > 0.6:
			appear()
		elif night() < 0.05:
			_rest_t = minf(_rest_t, rng.randf_range(20.0, 60.0))
		return
	_t += delta
	_way = _way.rotated(Vector3.UP, sin(_t * 0.05 + 1.0) * 0.018 * delta)
	var pos := global_position + _way * SPEED * delta
	var land := 0.0
	for k in 3:
		var q := pos + _way * (k * 70.0)
		land = maxf(land, gen.height_at(q.x, q.z))
	pos.y = lerpf(pos.y, land + 72.0 + sin(_t * 0.13) * 9.0, clampf(delta * 0.16, 0.0, 1.0))
	global_position = pos
	rotation.y = atan2(-_way.x, -_way.z)
	rotation.z = sin(_t * 0.05 + 1.0) * -0.14
	_mat.set_shader_parameter("beat", _t * 0.85)
	var share := clampf(_t / 9.0, 0.0, 1.0) * clampf(night() * 2.2, 0.0, 1.0) * clampf((760.0 - d) / 90.0, 0.0, 1.0)
	_mat.set_shader_parameter("fade", share)
	_mat.set_shader_parameter("glow", 0.5 + 0.8 * share)
	_sing -= delta
	if _sing < 0.0:
		_sing = rng.randf_range(16.0, 30.0)
		sound("drifter_%d" % (rng.randi() % 3), Vector3.ZERO, 5.0, rng.randf_range(0.9, 1.06), 620.0)
	if d < float(def.find) and in_view(global_position, 30.0):
		_met += delta
		if _met > 2.0:
			(get_parent() as Wonders).found(self)
	if share <= 0.0 and _t > 12.0:
		_out = false
		_rest_t = rng.randf_range(150.0, 320.0)


func rest() -> void:
	_out = false
	visible = false
	_rest_t = 60.0
