extends BeyondPlace
## The Mirror Door: two figures of salt lean their heads together over a door
## that stands alone on the pan. In it the sky is the other half of the day's,
## and somebody stands far back in it who is not reflected from here. Go
## through and it is that other time.

const HIGH := 1.55                 # the figures are this much larger than a person

var _glass: ShaderMaterial
var _cross := -1.0
var _veil: ColorRect
var _come := 0.0
var _hum := 2.0


func build() -> void:
	wake = 110.0
	var salt := stone("salt_figures", Color(0.74, 0.70, 0.69), Color(0.62, 0.55, 0.55), Color(0.84, 0.83, 0.84), 0.5, 1.2)
	salt.set_shader_parameter("cracked", 0.25)
	var y := g(0, 0)
	figure("door_frame", salt, Transform3D(Basis.from_scale(Vector3.ONE * HIGH), Vector3(0, y + 0.12, 0)))
	await breathe()
	var q := QuadMesh.new()
	q.size = Vector2(2.75, 4.75) * HIGH
	q.subdivide_width = 1
	var pane := MeshInstance3D.new()
	pane.name = "Glass"
	pane.mesh = q
	pane.position = Vector3(0, y + 2.18 * HIGH, 0)
	pane.rotation.y = PI
	_glass = ShaderMaterial.new()
	_glass.shader = load("res://art/shaders/mirror_door.gdshader")
	pane.material_override = _glass
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pane.visibility_range_end = 700.0
	add_child(pane)
	# Those who waited too long on this side: salt has begun with them.
	for w: Array in [[0, -5.4, -7.6], [2, 6.1, -6.4], [3, 4.7, -11.8], [1, -7.6, -12.4], [0, -3.1, 8.2], [2, 7.0, 5.9]]:
		var at := Vector3(w[1], 0, w[2])
		at.y = g(at.x, at.z) - rng.randf_range(0.05, 0.35)
		var to := Vector3(0, 0, 0) - at
		var xf := Transform3D(Basis(Vector3.UP, atan2(-to.x, -to.z) + rng.randf_range(-0.15, 0.15)), at)
		sculpt("onlooker%d" % int(w[0]), salt, xf, null, 300.0)
		solid("onlooker%d" % int(w[0]), xf)
		_crust(Vector3(at.x, g(at.x, at.z), at.z), 0.7)
		await breathe()
	for sd: float in [-1.0, 1.0]:
		_crust(Vector3(sd * 2.7, y, 0.3), 1.6)
	for i in 14:
		var a := rng.randf() * TAU
		var r := rng.randf_range(9.0, 26.0)
		if absf(sin(a) * r) > 2.5:
			_crust(Vector3(sin(a) * r, g(sin(a) * r, -cos(a) * r), -cos(a) * r), rng.randf_range(0.4, 1.1))
	put("Salt", 260.0)
	var c := Vector3(0.0, 0, 13.5)
	c.y = g(c.x, c.z)
	chest(c, 4, PI)
	lamp(Vector3(0, y + 3.0, -1.6), Color(0.62, 0.76, 1.0), 1.3, 10.0)
	use_spot(Vector3(0, y + 1.3, -1.4), 2.6, func() -> String:
		return "Go through" if _cross < 0.0 else "", _through)


## Cubes of salt grown into each other, as salt grows.
func _crust(at: Vector3, size: float) -> void:
	for i in 9:
		var a := rng.randf() * TAU
		var r := rng.randf() * size * 0.7
		var s := size * rng.randf_range(0.10, 0.34) * (1.15 - r / size)
		var p := at + Vector3(sin(a) * r, s * 0.18, cos(a) * r)
		tm.push(Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.5, 0.5), rng.randf() * TAU, rng.randf_range(-0.5, 0.5))), p))
		tm.box(Vector3.ZERO, Vector3(s, s, s), "salt_cube", Vector3.ZERO, false)
		tm.box(Vector3(s * 0.32, s * 0.30, s * 0.1), Vector3(s, s, s) * 0.62, "salt_cube", Vector3(0, 0, 0), false)
		tm.pop()


func _through() -> void:
	_cross = 0.0
	sound("table_hush", Vector3(0, 2, 0), 3.0, 0.5, 60.0)
	if _veil == null:
		var layer := CanvasLayer.new()
		layer.layer = 90
		_veil = ColorRect.new()
		_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
		_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(_veil)
		add_child(layer)


func tick(delta: float, d: float) -> void:
	var dark := night()
	_glass.set_shader_parameter("other_night", 1.0 - dark)
	# The one inside comes to the glass as you do, and is always a little behind.
	_come = move_toward(_come, clampf(1.0 - (d - 2.0) / 26.0, 0.0, 1.0), delta * 0.16)
	_glass.set_shader_parameter("near", _come)
	_hum -= delta
	if _hum < 0.0 and d < 30.0:
		_hum = rng.randf_range(6.0, 11.0)
		sound("breath_in", Vector3(0, 3, 1), -9.0, 1.3, 30.0)
	if _cross < 0.0:
		return
	var was := _cross
	_cross += delta
	var a := clampf(_cross / 0.9, 0.0, 1.0) * clampf((3.2 - _cross) / 1.3, 0.0, 1.0)
	_veil.color = Color(0.86, 0.90, 1.0, a) if dark > 0.5 else Color(0.02, 0.03, 0.09, a)
	if was < 1.3 and _cross >= 1.3:
		WorldTime.advance_to_hour(fposmod(WorldTime.hour() + 12.0, 24.0))
		if is_instance_valid(player):
			var out := Vector3(0, 0, 3.4)
			out.y = g(out.x, out.z) + 0.3
			if "velocity" in player:
				player.set("velocity", Vector3.ZERO)
			player.global_position = to_global(out)
		_come = 0.0
	if _cross > 3.4:
		_cross = -1.0
		_veil.color.a = 0.0
		if not keepsake(&"place_mirror_salt"):
			say("Half a day has gone. You do not feel any older. Somebody does.")


func rest() -> void:
	_cross = -1.0
	if _veil:
		_veil.color.a = 0.0
