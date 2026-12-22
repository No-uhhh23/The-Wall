class_name BowString
extends Node3D
## The string of a bow being drawn: it runs from both tips to the drawing hand,
## with an arrow on it. At rest the bow shows the string its design was baked
## with (the parts whose name ends in "_line"). WeaponBuilder hangs one of these
## on every bow; Equipment calls draw_with() while an arrow is being drawn.

const DRAW := 3   # Combatant.State.DRAW

var _combatant: Node
var _hand: Node3D
var _line: Array[MeshInstance3D] = []    # the baked string, hidden while drawn
var _half: Array[MeshInstance3D] = []    # upper and lower half, from tip to hand
var _arrow: Node3D
var _tip := Vector3.ZERO
var _rest := Vector3.ZERO


func draw_with(combatant: Node, hand: Node3D) -> void:
	if _combatant != null or hand == null:
		return
	if _half.is_empty():
		_make()
	_combatant = combatant
	_hand = hand
	# The arms take their pose after _process: read the hand just before drawing.
	RenderingServer.frame_pre_draw.connect(_follow)


func _exit_tree() -> void:
	_let_go()


func _make() -> void:
	var bow := get_parent()
	for c in bow.get_children():
		if c is MeshInstance3D and String(c.name).ends_with("_line"):
			_line.append(c)
	_tip = (bow.get_node("Tip") as Node3D).position
	_rest = (bow.get_node("String") as Node3D).position
	var thread := CylinderMesh.new()
	thread.top_radius = 0.0025
	thread.bottom_radius = 0.0025
	thread.height = 1.0
	thread.radial_segments = 5
	thread.rings = 1
	for i in 2:
		var mi := MeshInstance3D.new()
		mi.mesh = thread
		mi.material_override = _line[0].material_override if not _line.is_empty() else ItemMaterials.weapon_mat("string")
		mi.visible = false
		add_child(mi)
		_half.append(mi)
	_arrow = Projectile.arrow_model("arrow")
	_arrow.visible = false
	add_child(_arrow)


func _follow() -> void:
	if not is_instance_valid(_combatant) or not is_instance_valid(_hand) or not _hand.is_inside_tree() \
			or not is_inside_tree() or int(_combatant.get("state")) != DRAW:
		_let_go()
		return
	# The fingers close round the string a little below the wrist.
	var grip := global_transform.affine_inverse() * (_hand.global_transform * Vector3(0, -0.065, 0))
	var reached := clampf(float(_combatant.get("draw_amount")) * 6.0, 0.0, 1.0)
	var nock := _rest.lerp(grip, reached)
	nock.z = maxf(nock.z, _rest.z)
	_span(_half[0], _tip, nock)
	_span(_half[1], _tip * Vector3(1, -1, 1), nock)
	# The arrow lies over the bow hand and points where the shot starts.
	var ahead := (Vector3(0, 0.03, -0.03) - nock).normalized()
	_arrow.transform = Transform3D(Basis.looking_at(ahead, Vector3.UP), nock + ahead * Projectile.ARROW_LENGTH * 0.5)
	_show_drawn(true)


static func _span(mi: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	var d := b - a
	var y := d.normalized()
	var x := y.cross(Vector3.BACK if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	mi.transform = Transform3D(Basis(x, d, x.cross(y)), (a + b) * 0.5)


func _show_drawn(on: bool) -> void:
	for mi in _line:
		mi.visible = not on
	for mi in _half:
		mi.visible = on
	_arrow.visible = on


func _let_go() -> void:
	if _combatant == null:
		return
	_combatant = null
	_hand = null
	RenderingServer.frame_pre_draw.disconnect(_follow)
	_show_drawn(false)
