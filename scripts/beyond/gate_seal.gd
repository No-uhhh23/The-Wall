class_name GateSeal
extends Node3D
## A glowing ward across a sealed shaft mouth (GateLocks). It blocks the way
## and says why when touched. break_seal() dissolves it and frees it.
## worn: the old, dull kind in the cave (main.gd).
## Local frame: the mouth's floor centre, +z out of the gate, the tunnel to -z.

signal touched

const SHADER := preload("res://scenes/beyond/materials/gate_seal.gdshader")

const CRACK := preload("res://audio/wonders/stones_down.ogg")

var _mat: ShaderMaterial
var _light: OmniLight3D
var _body: StaticBody3D


func build(width: float, height: float, tint := Color(0.45, 0.75, 1.0), worn := false) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(width, height)
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mat.set_shader_parameter("tint", tint)
	_mat.set_shader_parameter("aspect", width / height)
	if worn:
		_mat.set_shader_parameter("worn", 1.0)
		_mat.set_shader_parameter("old_ward", load("res://art/cave/ward.webp"))
	var mi := MeshInstance3D.new()
	mi.mesh = quad
	mi.material_override = _mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position.y = height * 0.5
	add_child(mi)
	_light = OmniLight3D.new()
	_light.light_color = tint
	_light.light_energy = 0.0 if worn else 1.4
	_light.omni_range = width * 1.2
	_light.position = Vector3(0, height * 0.4, 1.2)
	_light.distance_fade_enabled = true
	_light.distance_fade_begin = 90.0
	_light.distance_fade_length = 30.0
	add_child(_light)
	# Solid: you can't walk through a ward.
	_body = StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(width, height, 0.6)
	cs.shape = box
	cs.position.y = height * 0.5
	_body.add_child(cs)
	add_child(_body)
	# Touch zone just in front of it.
	var area := Area3D.new()
	var acs := CollisionShape3D.new()
	var abox := BoxShape3D.new()
	abox.size = Vector3(width, height, 2.4)
	acs.shape = abox
	acs.position = Vector3(0, height * 0.5, 1.2)
	area.add_child(acs)
	Adventurer.watch_for_people(area)
	add_child(area)
	area.body_entered.connect(func(b: Node3D) -> void:
		if b is Adventurer and b.has_node("PlayerController"):
			touched.emit())


## Dissolve (a few seconds), then remove.
func break_seal() -> void:
	if _body:
		_body.queue_free()
		_body = null
	var crack := AudioStreamPlayer3D.new()       # stone gives way, at the gate itself
	crack.stream = CRACK
	crack.bus = &"SFX" if AudioServer.get_bus_index("SFX") >= 0 else &"Master"
	crack.unit_size = 12.0
	crack.max_distance = 80.0
	crack.pitch_scale = 0.8
	add_child(crack)
	crack.play()
	var tw := create_tween().set_parallel(true)
	tw.tween_method(func(v: float) -> void: _mat.set_shader_parameter("strength", v), 1.0, 0.0, 2.2)
	tw.tween_property(_light, "light_energy", 4.0, 0.3)
	tw.tween_property(_light, "light_energy", 0.0, 1.8).set_delay(0.4)
	tw.chain().tween_callback(queue_free)
