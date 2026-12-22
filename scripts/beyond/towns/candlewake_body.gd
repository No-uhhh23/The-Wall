extends "res://scripts/beyond/towns/town_body.gd"
## Candlewake, awake: the Long Candle's great flame and what becomes of it, the
## house that was bricked up.

var _great := 1.0               # how bright the Long Candle burns
var _white := 0.0               # its "bright" ending burns white
var _flame: MeshInstance3D
var _eyes: MeshInstance3D
var _bees: MeshInstance3D
var _shut: StaticBody3D            # keeps you out of the walled-up house


func _dress() -> void:
	for m in mats:
		m.set_shader_parameter("room_light", Vector3(0.34, 0.21, 0.14))
	great_flame = ShaderMaterial.new()
	great_flame.shader = preload("res://art/shaders/candle_flame.gdshader")
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_flame_card(st, Vector3.ZERO, 2.7)
	_flame = card(st.commit(), great_flame)
	_flame.name = "GreatFlame"
	_flame.position = v(plan.spots.great_flame[0])
	add_child(_flame)
	var at := PackedVector3Array()
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in 46:
		var a := rng.randf() * TAU
		var r := rng.randf_range(54.0, 72.0)
		at.append(Vector3(sin(a) * r, rng.randf_range(0.5, 2.3), cos(a) * r))
	_eyes = motes("Eyes", at, "eyes", 0.26, Color(0.95, 0.92, 0.78), 0.05, 0.3, 0.0)
	at = PackedVector3Array()
	for h: Array in plan.spots.get("hive", []):
		for i in 9:
			at.append(v(h) + Vector3(rng.randf_range(-0.8, 0.8), rng.randf_range(0.2, 1.2), rng.randf_range(-0.8, 0.8)))
	if not at.is_empty():
		_bees = motes("Bees", at, "bee", 0.035, Color(0.95, 0.62, 0.16), 0.9, 2.2, 26.0)
	for d: Dictionary in plan.doors:
		if d.name == "bricked_b":
			_shut = StaticBody3D.new()
			var cs := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(float(d.half) * 2.0 + 0.4, float(d.h) + 0.2, 0.3)
			cs.shape = box
			_shut.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(d.yaw)), v(d.p) + Vector3(0, float(d.h) * 0.5, 0))
			_shut.add_child(cs)
			add_child(_shut)


func show_state(state: String) -> void:
	_great = {"lit": 1.0, "dark": 0.0, "bright": 2.1}.get(state, 1.0)
	_white = 1.0 if state == "bright" else 0.0
	_flame.visible = _great > 0.0
	_flame.scale = Vector3.ONE * (1.35 if state == "bright" else 1.0)
	open_house(BeyondTowns.is_house_given(id))


## The walled-up house, once it is somebody's home.
func open_house(yes: bool) -> void:
	var wall := model.get_node_or_null("Walled") as Node3D
	if wall:
		wall.visible = not yes
	if _shut and yes:
		_shut.queue_free()
		_shut = null
		_open_door("bricked_b")


func keep_shut(door: String) -> bool:
	return door == "bricked_b"


func _levels(_hour: float, dark: float) -> void:
	var beat := 1.0 + 0.05 * sin(Time.get_ticks_msec() * 0.0013)
	lamp_level = Vector3(1.0, 0.97, 0.93) * lerpf(0.55, 1.0, dark)
	great_level = Vector3(1.0, 0.70, 0.40).lerp(Vector3(0.95, 0.95, 1.0), _white) * _great * lerpf(0.30, 1.0, dark) * beat
	if great_flame:
		great_flame.set_shader_parameter("level", lerpf(0.85, 1.15, dark) * (1.0 + _white * 0.5))
	if _eyes:
		_eyes.visible = dark > 0.1 and _white < 0.5
		(_eyes.material_override as ShaderMaterial).set_shader_parameter("level", smoothstep(0.3, 1.0, dark))
	if _bees:
		_bees.visible = dark < 0.6
