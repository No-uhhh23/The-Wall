extends RefCounted
## One wing of a flying mount (MountRig): arm, forearm and hand, carrying
## feathers (griffin) or a skin on three fingers (drake). Every feather and
## finger is a bone of its own, so the wing really closes: on the ground the
## feathers slide over each other and lie flat along the flank, pointing back.
## All feathers of one kind are a single skinned mesh.
##
## Wing space: the bone runs out along x (side * x), feathers trail along +z,
## the upper side is +y.

const FORE := 1
const HAND := 2

var side := 1.0
var skel: Skeleton3D
var _shoulder: Node3D
var _open_at := Vector3.ZERO
var _fold_at := Vector3.ZERO
var _fold := Quaternion.IDENTITY
var _parts: Array = []     # [bone, open position, yaw when shut, lift when shut]
var _skin := Skin.new()
var _build := {}           # material -> arrays being gathered
var _shut := -1.0


## mats: bone, feather, covert, membrane, claw. c_*: colours for bone and claw.
func setup(shoulder: Node3D, p_side: float, membrane: bool, span: float, L: float, W: float, D: float, mats: Dictionary, c_bone: Color, c_claw: Color) -> void:
	side = p_side
	_shoulder = shoulder
	_open_at = Vector3(side * W * 0.7, D * 0.8, -L * 0.28)
	_fold_at = Vector3(side * (W * 0.93 + 0.02), D * 0.58, -L * 0.25)
	var out := Vector3(side * cos(0.2), sin(0.2), 0)        # the closed wing leans on the flank
	var back := Vector3(side * -0.03, -sin(0.3), cos(0.3))
	back = (back - out * back.dot(out)).normalized()
	_fold = Basis(back * side, out, (back * side).cross(out)).get_rotation_quaternion()

	skel = Skeleton3D.new()
	shoulder.add_child(skel)
	var a := span * 0.3
	var b := span * 0.33
	var c := span * 0.37
	var s := side
	_bone(-1, Vector3.ZERO)
	_bone(0, Vector3(s * a, 0, 0))
	_bone(FORE, Vector3(s * b, 0, 0))
	var bc := [c_bone, c_bone, c_bone]
	_add(MountMesh.tube([Vector3.ZERO, Vector3(s * a * 0.5, 0.02, 0), Vector3(s * a, 0, 0)],
		[Vector2(0.08, 0.06), Vector2(0.065, 0.05), Vector2(0.05, 0.04)], 10, bc, Vector3.UP, Callable(), 2), mats.bone, 0)
	_add(MountMesh.tube([Vector3.ZERO, Vector3(s * b, 0, 0)], [Vector2(0.05, 0.04), Vector2(0.035, 0.03)], 10, bc.slice(0, 2), Vector3.UP, Callable(), 1), mats.bone, FORE)
	_add(MountMesh.tube([Vector3.ZERO, Vector3(s * c * 0.5, 0, 0)], [Vector2(0.035, 0.03), Vector2(0.02, 0.02)], 8, bc.slice(0, 2), Vector3.UP, Callable(), 1), mats.bone, HAND)
	if membrane:
		_membrane(a, b, c, L, mats, bc, c_claw)
	else:
		# Primaries fanning from the hand, secondaries along the forearm,
		# coverts over both.
		for k in 9:
			var t := float(k) / 8.0
			_feather(HAND, MountMesh.feather(lerpf(c * 0.95, c * 0.7, t) + 0.15, 0.17, 0.06, 0.5), mats.feather,
				Vector3(s * c * 0.5 * (1.0 - t * 0.85), -0.001 * k, 0), lerpf(1.35, 0.25, t), lerpf(1.62, 1.4, t), -0.02 - 0.003 * k)
		for k in 8:
			var t := float(k) / 7.0
			_feather(FORE, MountMesh.feather(b * 0.75 + 0.1, 0.17, 0.04, 0.6), mats.feather,
				Vector3(s * b * (1.0 - t), -0.01, 0), 0.12, lerpf(-1.18, -1.42, t), 0.012 + 0.003 * k)
		for k in 7:
			var t := float(k) / 6.0
			_feather(0, MountMesh.feather(a * 0.75, 0.15, 0.04, 0.7), mats.covert, Vector3(s * a * (1.0 - t * 0.9), 0.02, 0), 0.05, lerpf(1.3, 1.1, t), 0.03 + 0.004 * k)
		for k in 7:
			var t := float(k) / 6.0
			_feather(FORE, MountMesh.feather(b * 0.4, 0.13, 0.03, 0.8), mats.covert, Vector3(s * b * (1.0 - t), 0.02, 0), 0.1, lerpf(-1.0, -1.3, t), 0.03 + 0.003 * k)
		# Small feathers over the bones themselves.
		for k in 9:
			var t := float(k) / 8.0
			for row in 2:
				var z := -0.05 + 0.05 * row
				_feather(0, MountMesh.feather(0.24, 0.13, 0.02, 0.85), mats.covert, Vector3(s * a * (0.97 - t * 0.97), 0.05 - 0.012 * row, z), 0.25, 1.25, 0.022 - 0.002 * k)
				_feather(FORE, MountMesh.feather(0.2, 0.12, 0.02, 0.85), mats.covert, Vector3(s * b * (1.0 - t * 0.97), 0.04 - 0.012 * row, z), 0.25, -1.25, 0.002 * k)
	_finish(span)


func _membrane(a: float, b: float, c: float, L: float, mats: Dictionary, bc: Array, c_claw: Color) -> void:
	var s := side
	var tips := []
	var bones := []
	for k in 3:
		var ang := lerpf(0.25, 1.15, float(k) / 2.0)
		var tip := Vector3(s * cos(ang), 0, sin(ang)) * c * lerpf(1.0, 0.75, float(k) / 2.0)
		var i := _part(HAND, Vector3.ZERO, 0.0, ang - (0.02 + 0.09 * k), -0.012 * k)
		tips.append(tip)
		bones.append(i)
		_add(MountMesh.tube([Vector3.ZERO, tip * 0.5, tip], [Vector2(0.03, 0.025), Vector2(0.022, 0.018), Vector2(0.008, 0.008)], 8, bc, Vector3.UP, Callable(), 2), mats.bone, i)
		_add(MountMesh.horn(0.08, 0.015, Vector3.ZERO, [c_claw, c_claw.lightened(0.25)]), mats.claw, i, Transform3D(Basis(Vector3.BACK, -s * PI * 0.5), tip))
	var web := _part(FORE, Vector3(s * b * 0.4, 0, 0), 0.0, -1.2, 0.0)      # the skin behind the elbow
	var flank := _part(0, Vector3.ZERO, 0.0, 1.35, -0.02)                       # and along the body
	_add_fan(mats.membrane, HAND, [Vector3(s * c * 0.1, 0, 0)] + tips + [Vector3(-s * b * 0.6, 0, b * 0.55)], [HAND] + bones + [web], 0.05)
	_add_fan(mats.membrane, 0, [Vector3(s * a, 0, 0), Vector3(s * (a + b * 0.4), -0.02, b * 0.55), Vector3(s * a * 0.4, -0.04, L * 0.5), Vector3(0, -0.03, L * 0.45)],
		[0, web, flank, flank], 0.04)


## fw: 0 shut on the ground .. 1 open. beat, amp: the wing beat.
func pose(fw: float, beat: float, amp: float, glide: float, breath: float) -> void:
	var s := side
	var open_ := Quaternion.from_euler(Vector3(0, -s * 0.12, s * (beat * 0.75 * amp + 0.12)))
	var e := smoothstep(0.0, 1.0, fw)
	_shoulder.position = _fold_at.lerp(_open_at, e)
	_shoulder.quaternion = (Quaternion(Vector3.BACK, s * breath * 0.012) * _fold).slerp(open_, e)
	skel.set_bone_pose_rotation(FORE, Quaternion.from_euler(Vector3(0, s * 2.72, 0).lerp(Vector3(0, s * 0.18 * (1.0 - glide), s * -beat * 0.25 * amp), e)))
	skel.set_bone_pose_rotation(HAND, Quaternion.from_euler(Vector3(0, -s * 3.0, 0).lerp(Vector3(0, -s * 0.12, s * -maxf(beat, 0.0) * 0.35 * amp), e)))
	if is_equal_approx(_shut, 1.0 - e):
		return
	_shut = 1.0 - e
	for p: Array in _parts:
		skel.set_bone_pose_rotation(p[0], Quaternion(Vector3.UP, s * p[2] * _shut))
		skel.set_bone_pose_position(p[0], (p[1] as Vector3) + Vector3(0, float(p[3]) * _shut, 0))


# ------------------------------------------------------------------ building

func _bone(parent: int, at: Vector3) -> int:
	var i := skel.get_bone_count()
	skel.add_bone("b%d" % i)
	if parent >= 0:
		skel.set_bone_parent(i, parent)
	var t := Transform3D(Basis(), at)
	skel.set_bone_rest(i, t)
	skel.set_bone_pose_position(i, at)
	_skin.add_bind(i, skel.get_bone_global_rest(i).affine_inverse())
	return i


func _part(parent: int, at: Vector3, yaw: float, turn: float, lift: float) -> int:
	var i := _bone(parent, at)
	_parts.append([i, at, turn - yaw, lift])
	return i


func _feather(parent: int, mesh: ArrayMesh, mat: Material, at: Vector3, yaw: float, shut_yaw: float, lift: float) -> void:
	_add(mesh, mat, _part(parent, at, yaw, shut_yaw, lift), Transform3D(Basis(Vector3.UP, side * yaw), Vector3.ZERO))


func _group(mat: Material) -> Dictionary:
	if not _build.has(mat):
		_build[mat] = {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "u": PackedVector2Array(),
			"i": PackedInt32Array(), "b": PackedInt32Array(), "w": PackedFloat32Array()}
	return _build[mat]


## Adds a mesh made in a bone's own space.
func _add(mesh: ArrayMesh, mat: Material, bone: int, at := Transform3D(), ids: Array = []) -> void:
	var g := _group(mat)
	var a := mesh.surface_get_arrays(0)
	var x := skel.get_bone_global_rest(bone) * at
	var off: int = g.v.size()
	var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	g.v.append_array(x * vs)
	g.n.append_array(Transform3D(x.basis, Vector3.ZERO) * (a[Mesh.ARRAY_NORMAL] as PackedVector3Array))
	g.c.append_array(a[Mesh.ARRAY_COLOR])
	g.u.append_array(a[Mesh.ARRAY_TEX_UV])
	for i: int in a[Mesh.ARRAY_INDEX]:
		g.i.append(off + i)
	for i in vs.size():
		var two: Array = ids[i] if not ids.is_empty() else [bone, bone]
		g.b.append_array([two[0], two[1], 0, 0])
		g.w.append_array([0.5, 0.5, 0.0, 0.0])


## A membrane whose rim points each follow their own bone.
func _add_fan(mat: Material, bone: int, rim: Array, follow: Array, sag: float) -> void:
	var ids := [[bone, bone]]        # as MountMesh.membrane orders them
	for i in rim.size():
		ids.append([follow[i], follow[i]])
		if i < rim.size() - 1:
			ids.append([follow[i], follow[i + 1]])
	_add(MountMesh.membrane(Vector3.ZERO, rim, sag), mat, bone, Transform3D(), ids)


func _finish(span: float) -> void:
	for mat: Material in _build:
		var g: Dictionary = _build[mat]
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = g.v
		a[Mesh.ARRAY_NORMAL] = g.n
		a[Mesh.ARRAY_COLOR] = g.c
		a[Mesh.ARRAY_TEX_UV] = g.u
		a[Mesh.ARRAY_INDEX] = g.i
		a[Mesh.ARRAY_BONES] = g.b
		a[Mesh.ARRAY_WEIGHTS] = g.w
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.material_override = mat
		mi.skin = _skin
		skel.add_child(mi)
		mi.skeleton = NodePath("..")
		mi.custom_aabb = AABB(Vector3.ONE * -span, Vector3.ONE * span * 2.0)
	_build.clear()
