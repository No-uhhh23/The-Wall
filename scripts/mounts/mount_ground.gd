extends RefCounted
## The ground under a mount: Mount asks for its height below each of the four feet, lays the animal along it and tells
## every leg how much higher or lower its own spot is (MountRig.stand_on), so that feet touch on slopes, steps and
## stones. In the air it levels out again, its nose a little up on the way up and down on the way down.

const EASE := 11.0            # how quickly the back takes a new slope
const MOST := 1.45            # the steepest it lies: 55 degrees
const SIDE := 0.6             # across a slope the back stays more level than the ground; the legs make up for it
const ODD := 0.38             # the most one foot stands off the plane of the others, metres (more for the big ones)

var basis := Basis()          # the tilt, in the mount's own frame
var pitch := 0.0              # nose up
var roll := 0.0
var lift := 0.0               # how much higher the saddle is than on level ground, metres
var origin := Vector3.ZERO    # where the rig goes, so that the saddle stays over the middle

var _c := 0.0                 # the plane: height at the middle, per metre to the right, per metre back
var _a := 0.0
var _b := 0.0
var _new := true
var _was: Array[Vector3] = []      # the feet a picture ago, in the mount's own frame
var _still := Transform3D(Basis(), Vector3.INF)      # where it stood when it last looked, and needn't look again
var _calm := 0


func reset() -> void:
	_new = true
	_still.origin = Vector3.INF


## `weight` 1 on its feet .. 0 off the ground; `rise` metres a second upward then; `seat` height of the saddle.
func step(mount: Mount, weight: float, rise: float, seat: float, delta: float) -> void:
	var rig := mount.rig
	var here := mount.global_transform
	if weight >= 1.0 and here.is_equal_approx(_still):
		_calm += 1
		if _calm > 40 and _calm % 30 != 0:
			return
	else:
		_calm = 0
		_still = here
	var feet := rig.feet_at()
	var h := PackedFloat32Array()
	h.resize(4)
	var c := 0.0
	var a := 0.0
	var b := clampf(-rise * 0.028, -0.28, 0.24) * (1.0 - weight)
	if weight > 0.0:
		var got := 0
		var mean := 0.0
		for i in 4:
			var f: Vector3 = feet[i]
			var y := mount.floor_under(here * Vector3(f.x, 0.0, f.z), 0.55 + Vector2(f.x, f.z).length() * 1.5)
			h[i] = y - here.origin.y
			if is_finite(h[i]):
				got += 1
				mean += h[i]
		mean /= maxf(got, 1.0)
		for i in 4:                       # nothing there (the edge of a cliff): the leg stands as its neighbour does
			if not is_finite(h[i]):
				h[i] = h[i ^ 1] if is_finite(h[i ^ 1]) else (0.0 if got == 0 else mean)
		var fore: float = (feet[0].z + feet[1].z) * 0.5
		var hind: float = (feet[2].z + feet[3].z) * 0.5
		var wide: float = maxf(absf(feet[1].x - feet[0].x) + absf(feet[3].x - feet[2].x), 0.2) * signf(feet[1].x - feet[0].x)
		var b1 := clampf((h[2] + h[3] - h[0] - h[1]) * 0.5 / maxf(hind - fore, 0.2), -MOST, MOST)
		var a1 := clampf((h[1] - h[0] + h[3] - h[2]) / wide, -0.8, 0.8)
		b = lerpf(b, b1, weight)
		a = a1 * weight
		c = ((h[0] + h[1]) * 0.5 - b1 * fore + (h[2] + h[3]) * 0.5 - b1 * hind) * 0.5 * weight
	var k := 1.0 if _new else 1.0 - exp(-(EASE if weight > 0.0 else 5.0) * delta)
	_new = false
	_a = lerpf(_a, a * SIDE, k)
	_b = lerpf(_b, b, k)
	_c = lerpf(_c, c, k)
	var up := Vector3(-_a, 1.0, -_b).normalized()
	var back := (Vector3(0, 0, 1) - up * up.z).normalized()
	basis = Basis(up.cross(back), up, back)
	pitch = atan(-_b)
	roll = atan(_a)
	var s := Vector3(0, seat, 0)
	origin = s - basis * s
	var over := origin.y
	origin.y = _c + _a * origin.x + _b * origin.z
	lift = origin.y - over
	var big := maxf(rig.size, 1.0)
	var more := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	if weight > 0.0:
		# What counts for a leg is the ground where its foot is in the stride just now.
		var soles := rig.soles()
		var back_to := here.affine_inverse()
		for i in 4:
			var at: Vector3 = origin + basis * (feet[i] as Vector3)
			var y: float = h[i] + a * (at.x - feet[i].x) + b * (at.z - feet[i].z)
			if soles.size() == 4:
				var now: Vector3 = back_to * (soles[i] as Vector3)
				var next := now + (now - _was[i]) if _was.size() == 4 and now.distance_to(_was[i]) < 0.6 else now
				if _was.size() < 4:
					_was.resize(4)
				_was[i] = now
				var there := mount.floor_under(here * Vector3(next.x, 0.0, next.z), 0.55 + Vector2(next.x, next.z).length() * 1.5)
				if is_finite(there):
					at = next
					y = there - here.origin.y
			more[i] = clampf((y - (_c + _a * at.x + _b * at.z)) * up.y, -ODD * big, ODD * big) * weight
	rig.stand_on(more, pitch)
