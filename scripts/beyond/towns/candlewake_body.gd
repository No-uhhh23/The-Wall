extends "res://scripts/beyond/towns/town_body.gd"
## Candlewake, awake: the Long Candle's great flame and what becomes of it, the
## house that was bricked up.

var _great := 1.0               # how bright the Long Candle burns
var _white := 0.0               # its "bright" ending burns white
var _flame: MeshInstance3D


func _dress() -> void:
	great_flame = ShaderMaterial.new()
	great_flame.shader = preload("res://art/shaders/candle_flame.gdshader")
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_flame_card(st, Vector3.ZERO, 2.7)
	_flame = card(st.commit(), great_flame)
	_flame.name = "GreatFlame"
	_flame.position = v(plan.spots.great_flame[0])
	add_child(_flame)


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


func _levels(_hour: float, night: float) -> void:
	var beat := 1.0 + 0.05 * sin(Time.get_ticks_msec() * 0.0013)
	lamp_level = Vector3(1.0, 0.97, 0.93) * lerpf(0.55, 1.0, night)
	great_level = Vector3(1.0, 0.70, 0.40).lerp(Vector3(0.95, 0.95, 1.0), _white) * _great * lerpf(0.30, 1.0, night) * beat
	if great_flame:
		great_flame.set_shader_parameter("level", lerpf(0.85, 1.15, night) * (1.0 + _white * 0.5))
