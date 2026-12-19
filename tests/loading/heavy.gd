## Stand-in for a scene that builds itself in _ready (loading_flow_test.gd).
extends Node3D
func _ready() -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < 1500:
		pass   # pretend to build a town
	var cam := Camera3D.new()
	add_child(cam)
	print("heavy scene built")
