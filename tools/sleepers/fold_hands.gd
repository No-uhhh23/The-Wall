extends SceneTree
## Works out how each of the twelve sleepers holds their arms (SleeperBed), body by body, and writes
## scripts/story/sleeper_arms.gd: the shape of the body under the quilt, and the turns of shoulder, elbow and hand that
## lay both palms down, one over the other. Run again after the bodies, their clothes or the bed change:
##   godot --headless --path . --script res://tools/sleepers/fold_hands.gd        (about a minute)

const APART := {"shoulder_l": Vector3(0.1, 0, -1.2), "shoulder_r": Vector3(0.1, 0, 1.2), "elbow_l": Vector3.ZERO, "elbow_r": Vector3.ZERO, "hand_l": Vector3.ZERO, "hand_r": Vector3.ZERO}
const PALM := 0.030          # m, from the wrist's middle down to what the palm lies on
const OVER := 0.026          # the upper hand on the lower one

var bed: Node3D
var skel: Skeleton3D
var vb: Node
var look: Node3D
var d: Node


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	var cam := Camera3D.new()
	cam.position = Vector3(0, 2, 1)
	world.add_child(cam)
	cam.make_current()
	var out := "extends RefCounted\n## Made by tools/sleepers/fold_hands.gd, not by hand: how each of those who don't wake holds their arms, and how high\n## they are under the quilt every 10 cm from z = -0.20 on.\n\nconst OF := {\n"
	for key: String in PeopleRoster.REGULARS:
		bed = load("res://scripts/story/sleeper_bed.gd").new()
		world.add_child(bed)
		await bed.build(key, null)
		bed.close = true
		look = bed.body.look
		d = look.get_driver()
		vb = look.get_node("VrmBody")
		skel = vb.skel
		var base: Dictionary = bed.LIE
		await _lie(base.merged(APART, true))
		var tops := _tops()
		bed.tops = tops
		_over_hems(tops)
		var pose := {}
		for round_ in 3:                 # the wrists move a little with everything above them
			for side: String in ["l", "r"]:
				pose.merge(_arm(key, side, pose), true)
			await _lie(base.merged(pose, true))
		var off := []
		for side: String in ["l", "r"]:
			off.append("%.3f" % _at("hand_" + side).distance_to(_goal(key, side)[0]))
		print("ARMS %s tops %s wrists off %s elbows %s %s" % [key, tops, off, _at("elbow_l").snapped(Vector3.ONE * 0.01), _at("elbow_r").snapped(Vector3.ONE * 0.01)])
		tops = _round(tops)
		out += "\t\"%s\": {\"tops\": %s,\n" % [key, tops]
		for s: String in pose:
			var v: Vector3 = pose[s]
			out += "\t\t\"%s\": Vector3(%.3f, %.3f, %.3f),%s" % [s, v.x, v.y, v.z, "\n" if s.begins_with("hand") else ""]
		out += "\t},\n"
		bed.queue_free()
		await process_frame
	var f := FileAccess.open("res://scripts/story/sleeper_arms.gd", FileAccess.WRITE)
	f.store_string(out + "}\n")
	f.close()
	print("ARMS written")
	OS.kill(OS.get_process_id())


func _lie(pose: Dictionary) -> void:
	d.lie = pose
	for i in 6:
		await process_frame
	d._step(0.01)
	vb._apply()


## A bone's place in the bed's frame.
func _at(slot: String) -> Vector3:
	return bed.to_local(skel.global_transform * skel.get_bone_global_pose(vb.bone_of(slot)).origin)


func _reach(side: String) -> float:
	return _at("shoulder_" + side).distance_to(_at("elbow_" + side)) + _at("elbow_" + side).distance_to(_at("hand_" + side))


func _finger(side: String) -> Vector3:
	var hand: int = vb.bone_of("hand_" + side)
	for b in skel.get_bone_children(hand):
		if skel.get_bone_name(b).contains("Middle"):
			for last in 2:                 # to the end of the finger: the hand as a whole lies level
				if not skel.get_bone_children(b).is_empty():
					b = skel.get_bone_children(b)[0]
			return bed.to_local(skel.global_transform * skel.get_bone_global_pose(b).origin)
	return _at("hand_" + side)


## Every other point of the body and its clothes, in the bed's frame.
func _points() -> PackedVector3Array:
	var all := PackedVector3Array()
	for m: MeshInstance3D in look.find_children("*", "MeshInstance3D", true, false):
		if not m.is_visible_in_tree() or m.mesh == null or m.skin == null:
			continue
		var sk := m.get_node_or_null(m.skeleton) as Skeleton3D
		if sk == null:
			continue
		var to: Transform3D = bed.global_transform.affine_inverse() * sk.global_transform
		var binds: Array[Transform3D] = []
		for i in m.skin.get_bind_count():
			var bone := m.skin.get_bind_bone(i)
			if bone < 0:
				bone = sk.find_bone(m.skin.get_bind_name(i))
			binds.append(to * sk.get_bone_global_pose(bone) * m.skin.get_bind_pose(i))
		for surface in m.mesh.get_surface_count():
			var arrays := m.mesh.surface_get_arrays(surface)
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			var per := bones.size() / maxi(points.size(), 1)
			for n in range(0, points.size(), 2):
				var p := Vector3.ZERO
				for j in per:
					var w := weights[n * per + j]
					if w > 0.0:
						p += binds[bones[n * per + j]] * points[n] * w
				all.append(p)
	return all


## How high the body is along its middle, arms out of the way.
func _tops() -> Array:
	var tops := [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
	for p in _points():
		var k := floori((p.z + 0.25) / 0.1)
		if absf(p.x) < 0.14 and k >= 0 and k < tops.size() and p.y < 1.3:
			tops[k] = maxf(tops[k], p.y)
	for k in range(tops.size() - 1, 0, -1):       # the quilt falls a hand past their toes, not on them
		if tops[k] < tops[k - 1] and (k == tops.size() - 1 or tops[k] < 0.5):
			tops[k] = tops[k - 1]
	return _round(tops)


## Coat tails and skirts spread wider than the body: where one comes through, the quilt lies a little fuller there.
func _over_hems(tops: Array) -> void:
	var all := _points()
	for again in 6:
		var through := []
		through.resize(tops.size() + 1)
		through.fill(0.0)
		for p in all:
			if p.z > 0.15 and p.z < 1.2 and absf(p.x) < 0.42:
				var k := floori((p.z + 0.2) / 0.1)
				var over: float = p.y + 0.008 - bed.quilt_at(p.x, p.z).y
				through[k] = maxf(through[k], over)
				through[k + 1] = maxf(through[k + 1], over)
		if through.max() < 0.001:
			return
		for k in tops.size():
			tops[k] = tops[k] + through[k]
	print("ARMS  still through the quilt somewhere")


func _round(tops: Array) -> Array:
	return tops.map(func(y: float) -> float: return snappedf(y, 0.001))


## Where the wrist goes, which way the fingers point, and which way is up from what the palm lies on.
func _goal(key: String, side: String) -> Array:
	var s := signf(_at("shoulder_" + side).x)
	var back := 0.0                        # short arms fold theirs a little higher up
	while back < 0.16 and _at("shoulder_" + side).distance_to(bed.quilt_at(s * (0.17 if key == "kes" else 0.085), 0.08 - back) + Vector3(0, PALM + OVER, 0)) > _reach(side) * 0.93:
		back += 0.01
	if key == "kes":                       # both in plain sight, flat on the quilt
		var x := s * 0.17
		var z := 0.08 - back
		var up: Vector3 = bed.quilt_up(x, z)
		var on: Vector3 = bed.quilt_at(x, z)
		return [on + up * PALM, Vector3(-s * 0.18, 0, 1).slide(up).normalized(), up]
	var upper := side == "r"
	var z := (0.06 if upper else 0.08) - back
	var up := Vector3(0, 1, 0)
	var on: Vector3 = bed.quilt_at(0, z)
	var to := Vector3(-s, 0.22 if upper else 0.10, 1.25).normalized()
	return [Vector3(s * 0.066, on.y + PALM + (OVER if upper else 0.0), z), to, up]


## The turns of shoulder, elbow and hand for one arm.
func _arm(key: String, side: String, _so_far: Dictionary) -> Dictionary:
	var goal := _goal(key, side)
	var a := _at("shoulder_" + side)
	var b := _at("elbow_" + side)
	var c := _at("hand_" + side)
	var tip := _finger(side)
	var l1 := a.distance_to(b)
	var l2 := b.distance_to(c)
	var wrist: Vector3 = goal[0]
	var way := wrist - a
	if way.length() > (l1 + l2) * 0.985:
		way = way.normalized() * (l1 + l2) * 0.985
		wrist = a + way
	var along := way.normalized()
	var x := (l1 * l1 - l2 * l2 + way.length_squared()) / (2.0 * way.length())
	var out := sqrt(maxf(l1 * l1 - x * x, 0.0))
	var s := signf(a.x)
	var elbow := Vector3.ZERO
	for turn in 40:                        # from hanging down out to the side, until the forearm lies nearly level
		var pole := Vector3(s * sin(turn * 0.05), -cos(turn * 0.05), 0.0).slide(along).normalized()
		elbow = a + along * x + pole * out
		if elbow.y > maxf(bed.BED + 0.045, wrist.y - 0.095):
			break
	var up_arm := (elbow - a).normalized()
	var fore := (wrist - elbow).normalized()
	var hinge := up_arm.cross(fore).normalized()
	var res := {}
	var b1 := _turned("shoulder_" + side, (b - a).normalized(), up_arm, hinge, Vector3.ZERO)
	var parent: Basis = look.get_slot("shoulder_" + side).get_parent().global_basis.orthonormalized()
	res["shoulder_" + side] = (parent.inverse() * b1).get_euler()
	# the palm: down on the quilt; half of that turn is already in the forearm
	var palm: Vector3 = -(goal[2] as Vector3)
	var hand := _turned("hand_" + side, (tip - c).normalized(), goal[1], Vector3.ZERO, palm)
	var e1 := _turned("elbow_" + side, (c - b).normalized(), fore, hinge, Vector3.ZERO)
	var e2 := _turned("elbow_" + side, (c - b).normalized(), fore, Vector3.ZERO, palm)
	var turn := (e2 * e1.inverse()).get_rotation_quaternion()
	var b2 := Basis(Quaternion.IDENTITY.slerp(turn, 0.6)) * e1
	res["elbow_" + side] = (b1.inverse() * b2).get_euler()
	res["hand_" + side] = (b2.inverse() * hand).get_euler()
	return res


## The pivot's basis in the world that points its bone along `to` (bed frame), with its hinge or its palm (one of them
## given) as asked. How the bone lies in the pivot is read off the pose it has now.
func _turned(slot: String, now: Vector3, to: Vector3, hinge: Vector3, palm: Vector3) -> Basis:
	var piv: Node3D = look.get_slot(slot)
	var w := bed.global_basis.orthonormalized()
	var bone := (piv.global_basis.orthonormalized().inverse() * (w * now)).normalized()      # in the pivot
	var side := -1.0 if slot.ends_with("_l") else 1.0         # their left is -X, and the palms face each other
	var own := (Vector3(1, 0, 0) if hinge != Vector3.ZERO else Vector3(-side, 0, 0)).slide(bone).normalized()
	var want := (w * (hinge if hinge != Vector3.ZERO else palm)).slide(w * to).normalized()
	var from := Basis(own, bone, own.cross(bone))
	var goal := Basis(want, w * to, want.cross(w * to))
	return goal * from.inverse()
