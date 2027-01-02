class_name MobParts
extends RefCounted
## What a shot can touch of a monster: head, neck, legs, wings and tail, each where the pose has it now.
## The collision capsule is only the trunk, for walking about; anything that aims or flies also asks here.
##
## Boxes round the sculpted skin, hung on the pivots that bend it. They are measured from the meshes by
## tests/mob_parts.gd --bake into FILE; run that after a body is new or changed. Nothing is worked out
## until a shot or the hero's aim passes close by, so a creature nobody shoots at costs nothing.

## The corners and edges of a box are cut off along these, as far as the skin lets them: bodies are round.
static var CUTS := PackedVector3Array([
	Vector3(1, 1, 0).normalized(), Vector3(1, -1, 0).normalized(), Vector3(1, 0, 1).normalized(),
	Vector3(1, 0, -1).normalized(), Vector3(0, 1, 1).normalized(), Vector3(0, 1, -1).normalized(),
	Vector3(1, 1, 1).normalized(), Vector3(1, 1, -1).normalized(), Vector3(1, -1, 1).normalized(), Vector3(-1, 1, 1).normalized()])
const FILE := "res://models/mobs/hit_parts.res"

static var _baked := {}      # model id -> {pivot: [[Transform3D box to pivot, half size, from and to along each of CUTS], ...]}

var rig: MobRig
var _boxes := {}             # Node3D -> those of its pivot
var _far := 0.0              # no part is ever further than this from the rig's origin (size 1)


func _init(of: MobRig) -> void:
	rig = of
	if rig.sculpt == null:
		_from_meshes()
		return
	if _baked.is_empty():
		_baked = load(FILE).get_meta("parts")
	var mine: Dictionary = _baked.get(MobBody.path_of(rig.def).get_file().get_basename(), {})
	for key: String in mine:
		var on := rig.pivots.get(key) as Node3D
		if on:
			_add(on, mine[key])


## A body built from parts: a box round each.
func _from_meshes() -> void:
	for mi: MeshInstance3D in rig.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh and mi.skin == null:
			var b := mi.mesh.get_aabb()
			_add(mi, [[Transform3D(Basis(), b.get_center()), b.size * 0.5]])


func _add(on: Node3D, boxes: Array) -> void:
	_boxes[on] = boxes
	var chain := 0.0
	var n := on
	while n and n != rig:
		chain += n.position.length()
		n = n.get_parent() as Node3D
	for b: Array in boxes:
		_far = maxf(_far, (chain + (b[0] as Transform3D).origin.length() + (b[1] as Vector3).length()) * 1.1)


## The first part that something `wide` metres thick touches on its way from `a` to `b`:
## {"at": where, "on": the pivot it belongs to}, or {} when it passes.
func touched(a: Vector3, b: Vector3, wide := 0.0) -> Dictionary:
	if not rig.is_inside_tree():
		return {}
	var mid := rig.global_position
	if Geometry3D.get_closest_point_to_segment(mid, a, b).distance_squared_to(mid) > pow(_far * rig.size + wide, 2.0):
		return {}
	var best := 2.0
	var on: Node3D
	for n: Node3D in _boxes:
		if not is_instance_valid(n) or not n.is_visible_in_tree():
			continue
		var at := n.global_transform
		var big := at.basis.get_scale().x
		if big < 0.001:
			continue
		for box: Array in _boxes[n]:
			var inv := (at * (box[0] as Transform3D)).affine_inverse()
			var t := _enter(inv * a, inv * b, box, wide / big)
			if t < best:
				best = t
				on = n
	return {"at": a.lerp(b, best), "on": on} if on else {}


## How far along a..b (0 to 1) this box, grown by `wide`, begins; 2 when it is missed.
static func _enter(a: Vector3, b: Vector3, box: Array, wide: float) -> float:
	var half: Vector3 = (box[1] as Vector3) + Vector3.ONE * wide
	var d := b - a
	var t0 := 0.0
	var t1 := 1.0
	for i in 3:
		if absf(d[i]) < 0.000001:
			if absf(a[i]) > half[i]:
				return 2.0
			continue
		var u := (-half[i] - a[i]) / d[i]
		var v := (half[i] - a[i]) / d[i]
		t0 = maxf(t0, minf(u, v))
		t1 = minf(t1, maxf(u, v))
		if t0 > t1:
			return 2.0
	if box.size() < 3:
		return t0
	var cut: PackedFloat32Array = box[2]
	for i in CUTS.size():
		var along := d.dot(CUTS[i])
		var at := a.dot(CUTS[i])
		var lo := cut[i * 2] - wide - at
		var hi := cut[i * 2 + 1] + wide - at
		if absf(along) < 0.000001:
			if lo > 0.0 or hi < 0.0:
				return 2.0
			continue
		t0 = maxf(t0, minf(lo / along, hi / along))
		t1 = minf(t1, maxf(lo / along, hi / along))
		if t0 > t1:
			return 2.0
	return t0
