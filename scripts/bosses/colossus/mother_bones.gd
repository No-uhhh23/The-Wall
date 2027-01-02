extends RefCounted
## Where the Leafmother's joints sit in her sculpts (tools/sculpt/mother.py, forward is -Z) and which
## point of the trunk and of a hand hangs on which. Used by the bake and by mother_body.gd.

const S := 7.4                       # metres to a unit of seat, trunk, ribs
const HEAD := 3.6
const HAND := 3.4
const SIZE := {"seat": S, "trunk": S, "ribs": S, "skull": HEAD, "face_l": HEAD, "face_r": HEAD, "hand": HAND, "heart": 1.0}

## The trunk: name, parent, joint (units).
const TRUNK := [
	["hip", -1, Vector3(0, 0.80, 0.24)], ["belly", 0, Vector3(0, 1.30, 0.22)], ["breast", 1, Vector3(0, 1.72, 0.20)],
	["neck", 2, Vector3(0, 2.80, 0.24)],
	["arm_l", 2, Vector3(0.64, 2.50, 0.21)], ["fore_l", 4, Vector3(1.02, 1.46, -0.18)],
	["arm_r", 2, Vector3(-0.64, 2.50, 0.21)], ["fore_r", 6, Vector3(-1.02, 1.46, -0.18)],
]
const WRIST := Vector3(0.50, 0.40, -1.38)
const ARM := [[0.62, 2.53, 0.21, 0.19], [0.78, 2.26, 0.15, 0.17], [0.92, 1.92, 0.02, 0.15], [1.01, 1.60, -0.10, 0.13], [1.02, 1.44, -0.20, 0.13],
	[0.96, 1.18, -0.46, 0.15], [0.84, 0.88, -0.78, 0.135], [0.68, 0.62, -1.08, 0.115], [0.56, 0.48, -1.26, 0.105], [0.50, 0.40, -1.38, 0.10]]
const WAIST := [[0.3, 0.58], [0.8, 0.56], [1.22, 0.47], [1.68, 0.41], [2.18, 0.55], [2.56, 0.50], [2.8, 0.24], [3.5, 0.16]]

## The hand: a finger's x, root, length (as in mother.py; forward is -Z here).
const FINGERS := [[-0.32, 0.33, 0.86], [-0.11, 0.43, 1.04], [0.12, 0.42, 0.98], [0.33, 0.28, 0.78]]
const JOINTS := [0.0, 0.42, 0.74]
const THUMB := [Vector3(-0.42, 0.05, 0.16), Vector3(-0.64, 0.09, -0.16)]


## The way along the skin the paint is laid by, for a normal at rest.
static func lie_of(n: Vector3) -> Vector3:
	return (Vector3.UP if absf(n.y) < 0.9 else Vector3.BACK).cross(n).normalized()


static func hand_joints() -> Array:      # [name, parent, joint]
	var out := [["palm", -1, Vector3.ZERO]]
	for f in 4:
		for j in 3:
			var q: Array = FINGERS[f]
			out.append(["f%d%d" % [f, j], 0 if j == 0 else 1 + f * 3 + j - 1, Vector3(q[0] * (1.0 + 0.18 * JOINTS[j]), 0, -q[1] - q[2] * JOINTS[j])])
	out.append(["t0", 0, THUMB[0]])
	out.append(["t1", 13, THUMB[1]])
	return out


static func _row(table: Array, y: float) -> float:
	for i in range(1, table.size()):
		if y < float(table[i][0]):
			return lerpf(table[i - 1][1], table[i][1], clampf(inverse_lerp(table[i - 1][0], table[i][0], y), 0.0, 1.0))
	return table[-1][1]


static func trunk_weights(p: Vector3) -> Dictionary:
	var out := {}
	var sd := 0 if p.x >= 0.0 else 2
	var q := Vector3(absf(p.x), p.y, p.z)
	var near := INF
	var along := 0.0
	for i in ARM.size() - 1:
		var a := Vector3(ARM[i][0], ARM[i][1], ARM[i][2])
		var b := Vector3(ARM[i + 1][0], ARM[i + 1][1], ARM[i + 1][2])
		var f := clampf((q - a).dot(b - a) / (b - a).length_squared(), 0.0, 1.0)
		var d := q.distance_to(a.lerp(b, f)) - lerpf(ARM[i][3], ARM[i + 1][3], f)
		if d < near:
			near = d
			along = i + f
	var body := Vector2(q.x / _row(WAIST, p.y), (p.z - 0.22) / 0.40).length()
	var to_body := (body - 1.0) * 0.40
	var arm := smoothstep(-0.10, 0.10, to_body - near) * smoothstep(-0.05, 0.75, along + smoothstep(0.56, 0.74, q.x) * 0.5)
	if along > 2.6 and near < 0.05 and q.x > 0.3 and p.z < -0.35:
		arm = 1.0
	if arm > 0.0:
		var fore := smoothstep(2.9, 4.6, along)
		out[4 + sd] = arm * (1.0 - fore)
		out[5 + sd] = arm * fore
	var b := 1.0 - arm
	var neck := smoothstep(2.62, 3.00, p.y)
	var breast := smoothstep(1.48, 1.96, p.y)
	var belly := smoothstep(1.02, 1.55, p.y)
	out[3] = b * neck
	out[2] = b * breast * (1.0 - neck)
	out[1] = b * belly * (1.0 - breast)
	out[0] = b * (1.0 - belly)
	return out


static func hand_weights(p: Vector3) -> Dictionary:
	if p.x < -0.36 and p.z > -0.75 and p.z < 0.30 or p.x < -0.50:
		var t := smoothstep(-0.34, -0.50, p.x + (p.z + 0.02) * 0.35)
		var tip := smoothstep(-0.06, -0.26, p.z) * t
		return {0: 1.0 - t, 13: t * (1.0 - tip), 14: t * tip}
	var best := 0
	var off := INF
	for f in 4:
		var q: Array = FINGERS[f]
		var k := clampf((-p.z - float(q[1])) / float(q[2]), 0.0, 1.0)
		var d := absf(p.x - float(q[0]) * (1.0 + 0.18 * k))
		if d < off:
			off = d
			best = f
	var q: Array = FINGERS[best]
	var t: float = (-p.z - float(q[1])) / float(q[2])
	var a := smoothstep(-0.12, 0.10, t)
	var b := smoothstep(0.34, 0.50, t)
	var c := smoothstep(0.66, 0.82, t)
	return {0: 1.0 - a, 1 + best * 3: a * (1.0 - b), 2 + best * 3: a * b * (1.0 - c), 3 + best * 3: a * b * c}
