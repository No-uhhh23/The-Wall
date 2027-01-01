extends RefCounted
## The ground under a mount: Mount asks for its height below each of the four feet, lays the animal along it and tells
## every leg how much higher or lower its own spot is (MountRig.stand_on), so that feet touch on slopes, steps and
## stones. In the air it levels out again, its nose a little up on the way up and down on the way down.

const EASE := 11.0            # how quickly the back takes a new slope
const MOST := 1.45            # the steepest it lies: 55 degrees
const AHEAD := 0.085           # seconds it looks ahead: what EASE would lag behind
const GIVE := 0.13             # the most the legs take up where a slope begins or ends, metres
const LOW := 0.085             # how much lower it goes on a steep hill, metres for a mount of size 1
const SIDE := 0.6             # across a slope the back stays more level than the ground; the legs make up for it
const ODD := 0.5              # the most one foot stands off the plane of the others, metres (more for the big ones)

var basis := Basis()          # the tilt, in the mount's own frame
var pitch := 0.0              # nose up
var roll := 0.0
var lift := 0.0               # how much higher the saddle is than on level ground, metres
var origin := Vector3.ZERO    # where the rig goes, so that the saddle stays over the middle

var _c := 0.0                 # the plane: height at the middle, per metre to the right, per metre back
var _a := 0.0
var _b := 0.0
var _new := true
var _low := 0.0
var _vy := 0.0                 # how fast it goes up, smoothed: the body's own weight
var _give := 0.0               # how far the body is off the line of its feet because of that, metres
var _was := Vector3.INF
var _more := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])      # metres each foot's ground is off that plane
var _weight := 0.0
var _spots := PackedVector3Array([Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO])      # the ground under each foot
var _shade: Node3D
var _mount: Mount
var _big := 1.0
var _up := Vector3.UP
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
	var went := (here.origin - _was) / maxf(delta, 0.001) if _was.is_finite() else Vector3.ZERO
	_was = here.origin
	if weight < 1.0 or _new or went.length() > 80.0:
		_vy = went.y
		_give = move_toward(_give, 0.0, delta)
	else:
		_vy = lerpf(_vy, went.y, 1.0 - exp(-16.0 * delta))
		_give = clampf(_give * exp(-7.0 * delta) + (_vy - went.y) * delta, -GIVE * rig.size, GIVE * rig.size)
	var on := here.basis.inverse() * Vector3(went.x, 0.0, went.z) * AHEAD
	if on.length() > 2.5:
		on *= 2.5 / on.length()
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
			var y := mount.floor_under(here * Vector3(f.x + on.x, 0.0, f.z + on.z), 0.55 + Vector2(f.x + on.x, f.z + on.z).length() * 1.5)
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
		c = ((h[0] + h[1]) * 0.5 - b1 * fore + (h[2] + h[3]) * 0.5 - b1 * hind) * 0.5 * weight - (a1 * on.x + b1 * on.z) * weight
	var k := 1.0 if _new else 1.0 - exp(-(EASE if weight > 0.0 else 5.0) * delta)
	_new = false
	_a = lerpf(_a, a * SIDE, k)
	_b = lerpf(_b, b, k)
	_c = lerpf(_c, c, k)
	# on a hill it goes lower, its legs bent, and downhill the croup sinks: the back is less steep than the ground
	_low = lerpf(_low, smoothstep(0.12, 0.5, absf(_b)) * LOW * rig.size if weight > 0.0 else 0.0, 1.0 - exp(-6.0 * delta))
	var b2 := _b * (0.86 if _b > 0.0 else 1.0)
	var up := Vector3(-_a, 1.0, -b2).normalized()
	var back := (Vector3(0, 0, 1) - up * up.z).normalized()
	basis = Basis(up.cross(back), up, back)
	pitch = atan(-b2)
	roll = atan(_a)
	var s := Vector3(0, seat, 0)
	origin = s - basis * s
	var over := origin.y
	origin.y = _c + _give - _low + _a * origin.x + b2 * origin.z
	lift = origin.y - over
	_weight = weight
	_mount = mount
	_big = maxf(rig.size, 1.0)
	_up = (here.basis * up).normalized()
	rig.stand_on(self, pitch)
	if not is_instance_valid(_shade):
		_shade = preload("res://scripts/mounts/hoof_shade.gd").new()
		mount.add_child(_shade)
	_shade.press(rig, self, weight)


## For HoofShade: the ground near each foot, and up.
func spots() -> Array:
	return [_spots, _up]


## How much higher the ground is where foot `i` is in its stride than the plane the animal lies on, metres along its own
## up. `p` is the foot's place on that plane, in the world: the legs ask while they step, so it is never a picture late.
func under(i: int, p: Vector3) -> float:
	if _weight <= 0.0 or not is_instance_valid(_mount):
		return 0.0
	if _calm <= 40 or _calm % 30 == 0:
		var hit := _mount.floor_hit(p + _up * 0.9 * _big, p - _up * 0.7 * _big)
		if hit.is_empty() or (hit.normal as Vector3).y < 0.35:      # the edge of a cliff, a wall: as it last stood
			_more[i] *= 0.9
		else:
			_more[i] = clampf(((hit.position as Vector3) - p).dot(_up), -ODD * _big, ODD * _big)
	_spots[i] = p + _up * _more[i]
	return _more[i] * _weight
