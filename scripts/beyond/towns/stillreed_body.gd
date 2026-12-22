extends "res://scripts/beyond/towns/town_body.gd"
## Stillreed: what lies under the water, the fireflies, and where Old Merrow is.

const WATER := -3.6             # tools/towns/stillreed.py
var _hark: MeshInstance3D
var _flies: MeshInstance3D
var _bell_lay := Transform3D()


func _dress() -> void:
	street = 9.0
	var m := ShaderMaterial.new()
	m.shader = preload("res://art/shaders/town_hark.gdshader")
	var plane := PlaneMesh.new()
	plane.size = Vector2(30, 30)
	_hark = card(plane, m)
	_hark.name = "Hark"
	add_child(_hark)
	var at := PackedVector3Array()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 90:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf_range(0.06, 1.0)) * 50.0
		at.append(Vector3(sin(a) * r, WATER + rng.randf_range(0.4, 3.6), cos(a) * r))
	_flies = motes("Fireflies", at, "glow", 0.13, Color(0.62, 1.0, 0.45), 1.4, 0.35)
	var bell := model.get_node_or_null("OldMerrow") as Node3D
	if bell:
		_bell_lay = bell.transform


func show_state(state: String) -> void:
	var bell := model.get_node_or_null("OldMerrow") as Node3D
	if bell == null:
		return
	bell.visible = state != "gone"
	if state == "hung":
		bell.transform = Transform3D(Basis(Vector3.RIGHT, PI).scaled(Vector3.ONE * 0.72), v(plan.spots.yoke[0]) - Vector3(0, 2.15, 0))
	else:
		bell.transform = _bell_lay
	_hark.set_meta("still", state == "gone")


func _levels(_hour: float, dark: float) -> void:
	lamp_level = Vector3.ONE * lerpf(0.5, 1.0, dark)
	great_level = Vector3.ZERO
	if _flies:
		(_flies.material_override as ShaderMaterial).set_shader_parameter("level", dark)
		_flies.visible = dark > 0.05
		_hark.visible = dark > 0.05 and not _hark.get_meta("still", false)
		(_hark.material_override as ShaderMaterial).set_shader_parameter("level", dark)


## Round and round under the walks, never the same way twice.
func _process(delta: float) -> void:
	super(delta)
	if _hark == null or not _hark.visible:
		return
	var t := Time.get_ticks_msec() * 0.001 * 0.02 + 1.0
	var at := func(s: float) -> Vector3: return Vector3(sin(s) * 24.0 + sin(s * 2.7) * 9.0, WATER + 0.05, cos(s * 1.3) * 24.0)
	var a: Vector3 = at.call(t)
	var d: Vector3 = (at.call(t + 0.02) as Vector3) - a
	_hark.position = a
	_hark.rotation.y = atan2(-d.z, d.x)
