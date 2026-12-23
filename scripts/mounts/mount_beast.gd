extends Node3D
## The body of a hidden mount (MountRig, kind "beast"): the very animal you
## fought (MobRig, its sculpt and its movement), now with a saddle cut to its
## back (tools/bake_tack.gd). The griffin and the drake of the stable have their
## bodies in mount_bodies.gd. MountRig drives it once a frame and asks where the
## saddle has gone, so the rider goes with it.

const TACK := "res://models/mounts/tack_%s.res"

var rig: MobRig
var poses: MobPoses
var seat_at := Vector3.ZERO      # top of the saddle at rest, in the rig's units
var rump := 0.3
var legs: Array = []             # how a rider's leg lies over it: knee, ankle (bake_tack.gd)
var reins: Dictionary            # where they run (MountReins)
var _size := 1.0
var _seat: Node3D


func setup(look: Dictionary, mats: Dictionary) -> void:
	name = "Beast"
	_size = float(look.size)
	var def := preload("res://scripts/mounts/mount_bodies.gd").get_def(StringName(look.beast))
	def["size"] = _size
	scale = Vector3.ONE / _size          # MobRig and MountRig both bring the size
	rig = MobRig.new()
	rig.name = "Animal"
	rig.setup(def)
	rig.set_process(false)               # drive() does it
	add_child(rig)
	poses = rig.motion.poses
	poses.ridden = true
	var mesh: ArrayMesh = load(TACK % String(look.beast))
	seat_at = mesh.get_meta("seat")
	rump = float(mesh.get_meta("rump"))
	legs = mesh.get_meta("legs", [])
	reins = mesh.get_meta("reins", {})
	position.z = -seat_at.z              # the rider is always over the middle, wherever its saddle is
	var body: Node3D = rig.pivots["body"]
	var home: Vector3 = rig.sculpt.rest["body"]
	var tack := MeshInstance3D.new()
	tack.name = "Tack"
	tack.mesh = mesh
	tack.position = -home
	for i in mesh.get_surface_count():
		tack.set_surface_override_material(i, mats[mesh.surface_get_name(i)])
	body.add_child(tack)
	_seat = Node3D.new()
	_seat.name = "Seat"
	_seat.position = seat_at - home
	body.add_child(_seat)


func drive(delta: float) -> void:
	rig._process(delta)


## How the saddle has moved from where it is at rest: metres, and its tilt.
func seat_now() -> Transform3D:
	var t := (get_parent() as Node3D).global_transform.affine_inverse() * _seat.global_transform
	return Transform3D(t.basis.orthonormalized(), (t.origin - Vector3(0, seat_at.y, 0)) * _size)
