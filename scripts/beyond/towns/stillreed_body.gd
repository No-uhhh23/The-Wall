extends "res://scripts/beyond/towns/town_body.gd"
## Stillreed: what lies under the water, the fireflies, and where Old Merrow is.

const WATER := -3.6             # tools/towns/stillreed.py
var _hark: MeshInstance3D
var _flies: MeshInstance3D
var _mist: MeshInstance3D
var _bell_lay := Transform3D()


func _dress() -> void:
	street = 7.0
	var m := ShaderMaterial.new()
	m.shader = preload("res://art/shaders/town_hark.gdshader")
	var plane := PlaneMesh.new()
	plane.size = Vector2(30, 30)
	_hark = card(plane, m)
	_hark.name = "Hark"
	add_child(_hark)
	_fen()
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


## Peat water, and mist in thin sheets over it.
func _fen() -> void:
	var disc := PlaneMesh.new()
	disc.size = Vector2(116, 116)
	var m := ShaderMaterial.new()
	m.shader = preload("res://art/shaders/town_fen.gdshader")
	m.render_priority = 1
	var water := card(disc, m)
	water.name = "Fen"
	water.position.y = WATER + 0.04
	add_child(water)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for h: float in [0.35, 0.75, 1.25, 1.9]:
		for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(c.x * 60.0, h, c.y * 60.0))
	var air := ShaderMaterial.new()
	air.shader = preload("res://art/shaders/town_mist.gdshader")
	air.render_priority = 2
	_mist = card(st.commit(), air)
	_mist.name = "Mist"
	_mist.position.y = WATER
	add_child(_mist)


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


func _levels(hour: float, dark: float) -> void:
	lamp_level = Vector3.ONE * lerpf(0.5, 1.0, dark)
	great_level = Vector3.ZERO
	if _mist:                                # thickest around dawn, never quite gone
		var air := _mist.material_override as ShaderMaterial
		air.set_shader_parameter("level", 0.22 + 0.30 * smoothstep(3.0, 0.0, absf(hour - 6.5)) + 0.12 * dark)
		air.set_shader_parameter("tint", Color(0.72, 0.77, 0.70).lerp(Color(0.055, 0.085, 0.085), dark))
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
