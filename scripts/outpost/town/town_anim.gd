@tool
class_name TownAnim
extends Node
## One node that keeps the town's little machines moving: windmill sails,
## the shrine's rune rings, bobbing sky lanterns. Cheap: a handful of
## transforms per frame.

## Each entry: { node: Node3D, spin: Vector3 (rad/s, local), bob: float (m), rate: float, phase: float, base: Vector3 }
var _items: Array = []
var _t := 0.0


func spin(n: Node3D, rad_per_sec: Vector3) -> void:
	_add(n, rad_per_sec, 0.0, 0.0, 0.0)


func bob(n: Node3D, amount: float, rate: float, phase: float = 0.0, spin_y: float = 0.0) -> void:
	_add(n, Vector3(0, spin_y, 0), amount, rate, phase)


func _add(n: Node3D, s: Vector3, amount: float, rate: float, phase: float) -> void:
	_items.append({"node": n, "spin": s, "bob": amount, "rate": rate, "phase": phase, "base": n.position})
	# Remembered on the node too, so a town loaded from the build cache can
	# pick its moving parts up again (see rescan()).
	n.set_meta("town_anim", [s, amount, rate, phase])


## Finds every node under root that was registered with spin() or bob().
func rescan(root: Node) -> void:
	_items.clear()
	_scan(root)


func _scan(n: Node) -> void:
	if n is Node3D and n.has_meta("town_anim"):
		var m: Array = n.get_meta("town_anim")
		_items.append({"node": n, "spin": m[0], "bob": m[1], "rate": m[2], "phase": m[3], "base": (n as Node3D).position})
	for c in n.get_children():
		_scan(c)


func _process(delta: float) -> void:
	_t += delta
	for it in _items:
		var n: Node3D = it.node
		if not is_instance_valid(n):
			continue
		var s: Vector3 = it.spin
		if s != Vector3.ZERO:
			if s.x != 0.0:
				n.rotate_object_local(Vector3.RIGHT, s.x * delta)
			if s.y != 0.0:
				n.rotate_object_local(Vector3.UP, s.y * delta)
			if s.z != 0.0:
				n.rotate_object_local(Vector3.BACK, s.z * delta)
		if it.bob != 0.0:
			n.position = it.base + Vector3(0, sin(_t * it.rate + it.phase) * it.bob, 0)
