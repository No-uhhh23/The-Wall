extends Node3D
## Something light on a rope: it leans downwind and turns about the spot it is tied to (the node's own origin).

var _own := randf() * TAU


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	var near := VisibleOnScreenEnabler3D.new()
	near.aabb = AABB(Vector3(-2, 0, -2), Vector3(4, 6, 4))
	near.enable_node_path = NodePath("..")
	add_child(near)


func _process(_dt: float) -> void:
	var t := Time.get_ticks_msec() * 0.001 + _own
	rotation = Vector3(0.022 * sin(t * 0.71) + 0.010 * sin(t * 1.9), 0.16 * sin(t * 0.23), -0.045 - 0.022 * sin(t * 0.53))
