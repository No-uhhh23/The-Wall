extends RefCounted
## Where the joints of what hangs in Moonfall sit in its sculpts (tools/sculpt/hatch.py, forward is -Z) and which point
## of the trunk and of a hand hangs on which. Used by the bake (bake_mother.sh --hatch) and by hatch_body.gd.

const S := 5.0                       # metres to a unit of the trunk
const HEAD := 2.9
const HAND := 1.7
const SIZE := {"trunk": S, "skull": HEAD, "jaw": HEAD, "hand": HAND, "heart": 1.0}

const TRUNK := [
	["hip", -1, Vector3(0, 0.02, 0.02)], ["belly", 0, Vector3(0, 0.45, 0.03)], ["breast", 1, Vector3(0, 0.90, 0.04)],
	["neck", 2, Vector3(0, 1.64, 0.08)], ["nape", 3, Vector3(0, 2.00, -0.04)],
	["arm_l", 2, Vector3(0.50, 1.57, 0.03)], ["fore_l", 5, Vector3(1.00, 0.70, 0.12)],
	["arm_r", 2, Vector3(-0.50, 1.57, 0.03)], ["fore_r", 7, Vector3(-1.00, 0.70, 0.12)],
	["tail", 0, Vector3(0, -0.45, 0.10)],
]
const ARM_0 := 5                     # the first of them that is an arm
const WRIST := Vector3(0.80, -0.28, -0.32)
const TIP := Vector3(0, -1.22, 0.26)     # where the cord takes over
const NAPE := Vector3(0, 2.30, -0.22)    # where the skull sits
const ARM := [[0.44, 1.60, 0.02, 0.135], [0.60, 1.47, 0.05, 0.135], [0.76, 1.18, 0.10, 0.098], [0.93, 0.86, 0.13, 0.078], [1.00, 0.72, 0.13, 0.098],
	[1.00, 0.58, 0.06, 0.092], [0.94, 0.28, -0.08, 0.078], [0.86, -0.05, -0.22, 0.060], [0.80, -0.28, -0.32, 0.056]]

const FINGERS := [[-0.25, 0.30, 1.20], [-0.085, 0.38, 1.48], [0.095, 0.37, 1.40], [0.26, 0.27, 1.05]]
const JOINTS := [0.0, 0.42, 0.74]
const THUMB := [Vector3(-0.36, 0.04, 0.22), Vector3(-0.64, 0.09, -0.16)]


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
	var arm := smoothstep(0.40, 0.60, q.x + (1.62 - clampf(q.y, 1.3, 1.62)) * 0.35) * (1.0 if near < 0.10 else 0.0)
	if along > 2.2 and near < 0.09 and q.x > 0.5 or q.x > 0.60 and near < 0.45:      # its thorns go with it
		arm = 1.0
	if arm > 0.0:
		var fore := smoothstep(3.2, 4.8, along)
		out[ARM_0 + sd] = arm * (1.0 - fore)
		out[ARM_0 + 1 + sd] = arm * fore
	var b := 1.0 - arm
	var nape := smoothstep(1.86, 2.14, p.y)
	var neck := smoothstep(1.54, 1.80, p.y)
	var breast := smoothstep(0.72, 1.06, p.y)
	var belly := smoothstep(0.24, 0.66, p.y)
	var tail := smoothstep(-0.20, -0.70, p.y)
	out[4] = b * nape
	out[3] = b * neck * (1.0 - nape)
	out[2] = b * breast * (1.0 - neck)
	out[1] = b * belly * (1.0 - breast)
	out[0] = b * (1.0 - belly) * (1.0 - tail)
	out[9] = b * tail
	return out


static func hand_weights(p: Vector3) -> Dictionary:
	if p.x < -0.30 and p.z > -0.95 and p.z < 0.34 or p.x < -0.44:
		var t := smoothstep(-0.28, -0.46, p.x + (p.z + 0.02) * 0.35)
		var tip := smoothstep(-0.06, -0.26, p.z) * t
		return {0: 1.0 - t, 13: t * (1.0 - tip), 14: t * tip}
	var best := 0
	var off := INF
	for f in 4:
		var q: Array = FINGERS[f]
		var k := clampf((-p.z - float(q[1])) / float(q[2]), 0.0, 1.2)
		var d := absf(p.x - float(q[0]) * (1.0 + 0.18 * k))
		if d < off:
			off = d
			best = f
	var q: Array = FINGERS[best]
	var t: float = (-p.z - float(q[1])) / float(q[2])
	var a := smoothstep(-0.07, 0.07, t)
	var b := smoothstep(0.37, 0.47, t)
	var c := smoothstep(0.69, 0.79, t)
	return {0: 1.0 - a, 1 + best * 3: a * (1.0 - b), 2 + best * 3: a * b * (1.0 - c), 3 + best * 3: a * b * c}
