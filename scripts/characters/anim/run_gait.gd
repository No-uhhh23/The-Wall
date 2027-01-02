extends RefCounted
## The legs and arms of somebody running on foot, by where they are in the stride.
##
## u runs 0..1 over one leg's stride: it touches down at 0, pushes off at `down(k)`, and swings
## forward for the rest, so for a moment both feet are off the ground. On the ground the foot
## follows the floor (two-bone reach from the hip), in the swing hip and knee go through KEYS:
## heel up behind, knee driven forward, shin reaching out and drawn back under the body.
## k: 0 = an easy jog, 1 = a sprint. Look at it with tests/run_shots.gd.

const TOUCH := 0.62 * PI            # CharacterLook's phase at which a running foot comes down
## Where in the swing, then thigh (forward +) and knee (bent -) of a jog and of a sprint, in radians.
const KEYS := [
	[0.24, Vector2(-0.24, -1.12), Vector2(-0.28, -1.50)],
	[0.48, Vector2(0.28, -1.50), Vector2(0.42, -2.05)],
	[0.72, Vector2(0.70, -1.12), Vector2(1.08, -1.62)],
	[0.89, Vector2(0.66, -0.62), Vector2(0.92, -0.78)],
]
## The sole against the floor through the swing (toe down -), same moments, after the push-off.
const PUSH := Vector2(-0.80, -0.95)
const SOLE := [[0.24, -1.15, -1.35], [0.48, -0.85, -0.95], [0.72, -0.30, -0.25], [0.89, 0.08, 0.10]]
const BALL := 0.15            # ankle to the ball of the foot, as a share of the leg


## The share of a stride one foot is on the ground.
static func down(k: float) -> float:
	return lerpf(0.36, 0.25, k)


## How far the hips hang below a straight leg, as a share of the leg, and how much of it goes up and down.
static func sink(k: float) -> float:
	return lerpf(0.070, 0.085, k)


## Hips below standing height (share of the leg) at this moment of the whole body's stride: lowest as
## the weight is on one leg, highest between steps.
static func drop(u: float, k: float) -> float:
	return sink(k) + lerpf(0.020, 0.010, k) * cos((u - down(k) * 0.5) * 2.0 * TAU)


## Thigh, knee and the sole's tilt for a leg of bones l1 + l2. `reach`: how much ground passes under one
## foot while it is down, as a share of the leg.
static func leg(u: float, k: float, reach: float, l1: float, l2: float) -> Vector3:
	var s := down(k)
	if u < s:
		return _grounded(u / s, u, k, reach, l1, l2)
	var w := (u - s) / (1.0 - s)
	var at: Array[float] = [0.0]
	var go: Array[Vector3] = [_grounded(1.0, s, k, reach, l1, l2)]
	for i in KEYS.size():
		var key: Array = KEYS[i]
		var a: Vector2 = (key[1] as Vector2).lerp(key[2], k)
		at.append(key[0])
		go.append(Vector3(a.x, a.y, lerpf(SOLE[i][1], SOLE[i][2], k)))
	at.append(1.0)
	go.append(_grounded(0.0, 1.0, k, reach, l1, l2))
	var i := 0
	while i < at.size() - 2 and w > at[i + 1]:
		i += 1
	var span := at[i + 1] - at[i]
	var t := (w - at[i]) / span
	return _hermite(go[i], go[i + 1], _slope(at, go, i) * span, _slope(at, go, i + 1) * span, t)


static func _slope(at: Array[float], go: Array[Vector3], i: int) -> Vector3:
	var a := maxi(i - 1, 0)
	var b := mini(i + 1, at.size() - 1)
	return (go[b] - go[a]) / (at[b] - at[a]) * (0.6 if a == i or b == i else 1.0)


static func _hermite(a: Vector3, b: Vector3, ma: Vector3, mb: Vector3, t: float) -> Vector3:
	var t2 := t * t
	var t3 := t2 * t
	return a * (2.0 * t3 - 3.0 * t2 + 1.0) + ma * (t3 - 2.0 * t2 + t) + b * (3.0 * t2 - 2.0 * t3) + mb * (t3 - t2)


## p: 0..1 through the time on the ground. The heel leaves it halfway, the ball of the foot pushes off.
static func _grounded(p: float, u: float, k: float, reach: float, l1: float, l2: float) -> Vector3:
	var L := l1 + l2
	var sole := lerpf(0.10, 0.0, smoothstep(0.0, 0.25, p)) + lerpf(PUSH.x, PUSH.y, k) * pow(smoothstep(0.45, 1.0, p), 1.3)
	var x := reach * lerpf(0.36, -0.64, p) * L
	var up := maxf(-sin(sole), 0.0) * BALL * L
	x += (1.0 - cos(sole)) * BALL * L * (1.0 if sole < 0.0 else 0.0)
	var y := L * (1.0 - drop(u, k)) - up
	var far := clampf(Vector2(x, y).length(), absf(l1 - l2) + 0.02, L * 0.992)
	var knee := -acos(clampf((far * far - l1 * l1 - l2 * l2) / (2.0 * l1 * l2), -1.0, 1.0))
	var thigh := atan2(x, y) - atan2(l2 * sin(knee), l1 + l2 * cos(knee))
	return Vector3(thigh, knee, sole)


## One arm: shoulder forward, shoulder turned in, shoulder out, elbow, for swing -1 (elbow driven back) .. 1 (hand at the chest).
static func arm(swing: float, k: float) -> Vector4:
	var f := swing * 0.5 + 0.5
	return Vector4(
		lerpf(lerpf(-0.95, -1.25, k), lerpf(0.22, 0.58, k), f),
		lerpf(0.05, 0.42, f),
		lerpf(0.24, 0.10, f),
		lerpf(lerpf(1.50, 1.45, k), lerpf(1.95, 2.05, k), f) - 0.18 * (1.0 - swing * swing))
