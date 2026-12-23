extends RefCounted
## The blows of a fight as paths through space, not as two pictures with a jump
## between them. A blow is a cut in a plane: the fist travels round the body, the
## blade trails behind it, whips through at the moment of contact and wraps on
## past. Hips, chest and head turn under it, a foot steps in. CombatMoves names
## the blow, PoseDriver asks here every frame where everything has to be.
##
## A cut:
##   plane   degrees: 0 cuts level from the right to the left, 90 straight down,
##           180 level from the left to the right, -90 straight up; 35 falls from
##           the right shoulder to the left hip
##   from, to  where the fist starts and ends in that plane (0 = straight ahead)
##   reach   how far the fist is from `mid` at the start, at contact, at the end
##   mid     what it turns round (metres; x right, y up, -z ahead)
##   lag     [behind, past]: how far the blade trails at the start and leads at the end
##   cock    how much the blade is lifted while it waits (level cuts would pass the neck)
## A thrust or a punch:
##   a, b    where the fist goes from and to; point = the blade's way
##   hand    "l" for the left fist
## Both:
##   yaw     [wound up, spent]: radians the body turns, + to its left
##   lean    [wound up, contact, spent]: radians forward
##   drop    [wound up, contact, spent]: metres the hips sink
##   step    "pass" the back foot comes through, "in" the front foot goes in, "" stays
##   hop     metres off the ground; spin = whole turns of the body, + to its left

const CUTS := {
	# one hand
	"down_left": {"plane": 38.0, "from": -118.0, "to": 84.0, "yaw": [-0.95, 0.8], "step": "pass"},
	"up_right": {"plane": -152.0, "from": -92.0, "to": 82.0, "yaw": [0.85, -0.75], "step": "pass", "lag": [70.0, 30.0]},
	"flat_left": {"plane": 6.0, "from": -122.0, "to": 92.0, "yaw": [-1.1, 1.0], "step": "pass", "cock": 0.7, "drop": [0.08, 0.2, 0.16], "mid": Vector3(0.05, 1.2, 0)},
	"flat_right": {"plane": 174.0, "from": -88.0, "to": 88.0, "yaw": [0.9, -0.95], "step": "pass", "cock": 0.5, "mid": Vector3(0.03, 1.2, 0)},
	"chop": {"plane": 78.0, "from": -128.0, "to": 58.0, "yaw": [-0.5, 0.45], "lean": [-0.16, 0.3, 0.42], "step": "pass", "mid": Vector3(0.08, 1.42, 0),
		"reach": [0.36, 0.62, 0.56], "lag": [75.0, -22.0], "drop": [0.02, 0.2, 0.26]},
	"leap_chop": {"plane": 80.0, "from": -135.0, "to": 60.0, "yaw": [-0.55, 0.5], "lean": [-0.24, 0.3, 0.44], "step": "pass", "hop": 0.42,
		"mid": Vector3(0.08, 1.42, 0), "reach": [0.38, 0.62, 0.55], "lag": [85.0, -24.0], "drop": [0.2, 0.2, 0.28]},
	# two hands: closer to the middle, the whole back behind it
	"great_down_left": {"plane": 40.0, "from": -98.0, "to": 72.0, "yaw": [-1.15, 1.0], "lean": [-0.08, 0.2, 0.34], "step": "pass", "mid": Vector3(0, 1.22, 0),
		"reach": [0.36, 0.52, 0.42], "lag": [80.0, 40.0], "drop": [0.08, 0.2, 0.26]},
	"great_right": {"plane": -168.0, "from": -72.0, "to": 78.0, "yaw": [1.1, -1.0], "lean": [0.0, 0.16, 0.2], "step": "pass", "mid": Vector3(0, 1.16, 0),
		"reach": [0.38, 0.5, 0.42], "lag": [85.0, 40.0], "cock": 0.35, "drop": [0.14, 0.2, 0.18]},
	"great_spin": {"plane": 8.0, "from": -60.0, "to": 62.0, "yaw": [-0.9, 0.8], "lean": [0.05, 0.16, 0.2], "step": "pass", "spin": 1.0, "mid": Vector3(0, 1.14, 0),
		"reach": [0.4, 0.52, 0.44], "lag": [70.0, 35.0], "cock": 0.3, "drop": [0.16, 0.18, 0.24]},
	"great_flat_left": {"plane": 4.0, "from": -95.0, "to": 75.0, "yaw": [-1.2, 1.05], "step": "pass", "cock": 0.5, "mid": Vector3(0, 1.12, 0),
		"reach": [0.38, 0.52, 0.42], "lag": [85.0, 40.0], "drop": [0.12, 0.22, 0.22]},
	"great_chop": {"plane": 86.0, "from": -122.0, "to": 60.0, "yaw": [-0.4, 0.3], "lean": [-0.22, 0.3, 0.45], "step": "pass", "mid": Vector3(0.02, 1.38, 0),
		"reach": [0.42, 0.56, 0.5], "lag": [70.0, -18.0], "drop": [0.04, 0.22, 0.28]},
	"great_leap": {"plane": 88.0, "from": -128.0, "to": 62.0, "yaw": [-0.45, 0.3], "lean": [-0.3, 0.32, 0.52], "step": "pass", "hop": 0.5, "mid": Vector3(0.02, 1.38, 0),
		"reach": [0.42, 0.56, 0.5], "lag": [80.0, -18.0], "drop": [0.26, 0.24, 0.32]},
	"great_up": {"plane": -62.0, "from": -58.0, "to": 96.0, "yaw": [-0.8, 0.75], "lean": [0.42, 0.12, -0.16], "step": "pass", "mid": Vector3(0, 1.18, 0),
		"reach": [0.44, 0.52, 0.44], "lag": [38.0, 30.0], "drop": [0.3, 0.14, 0.02]},
	"pole_sweep": {"plane": 12.0, "from": -80.0, "to": 66.0, "yaw": [-1.1, 0.95], "step": "pass", "mid": Vector3(0, 1.14, 0),
		"reach": [0.38, 0.46, 0.4], "lag": [60.0, 30.0], "cock": 0.2, "drop": [0.1, 0.22, 0.22]},
	"pole_back": {"plane": 172.0, "from": -62.0, "to": 70.0, "yaw": [0.95, -0.9], "step": "pass", "mid": Vector3(0, 1.16, 0),
		"reach": [0.38, 0.46, 0.4], "lag": [60.0, 30.0], "cock": 0.2, "drop": [0.1, 0.2, 0.18]},
	# fists
	"hook_left": {"plane": 4.0, "from": -88.0, "to": 48.0, "yaw": [0.6, -0.75], "step": "in", "hand": "l", "mid": Vector3(0.1, 1.42, 0),
		"reach": [0.36, 0.44, 0.36], "drop": [0.08, 0.1, 0.1]},
	"uppercut": {"bare": true, "plane": -80.0, "from": -62.0, "to": 78.0, "yaw": [-0.7, 0.75], "lean": [0.34, 0.0, -0.18], "step": "pass", "mid": Vector3(0.08, 1.22, 0),
		"reach": [0.4, 0.42, 0.46], "drop": [0.28, 0.06, 0.0]},
	"leap_uppercut": {"bare": true, "plane": -80.0, "from": -66.0, "to": 86.0, "yaw": [-0.9, 0.85], "lean": [0.42, 0.0, -0.26], "step": "pass", "hop": 0.34, "mid": Vector3(0.08, 1.22, 0),
		"reach": [0.42, 0.42, 0.48], "drop": [0.36, 0.02, 0.0]},
}
const LINES := {
	"stab": {"a": Vector3(0.3, 1.12, 0.02), "b": Vector3(0.02, 1.3, -0.64), "yaw": [-0.85, 0.65], "step": "in"},
	"stab_low": {"a": Vector3(0.32, 1.0, 0.06), "b": Vector3(-0.02, 1.08, -0.62), "yaw": [-0.9, 0.7], "step": "pass", "drop": [0.16, 0.26, 0.24], "point": Vector3(0, 0.22, -1)},
	"lunge_stab": {"a": Vector3(0.36, 1.18, 0.12), "b": Vector3(0.0, 1.3, -0.7), "yaw": [-1.15, 0.85], "lean": [-0.12, 0.3, 0.32], "step": "pass", "drop": [0.14, 0.32, 0.3]},
	"pole_stab": {"a": Vector3(0.24, 1.08, 0.12), "b": Vector3(0.06, 1.24, -0.44), "yaw": [-1.0, 0.35], "step": "in", "drop": [0.08, 0.22, 0.2]},
	"pole_stab_high": {"a": Vector3(0.26, 1.34, 0.14), "b": Vector3(0.05, 1.38, -0.44), "yaw": [-1.05, 0.4], "step": "pass", "drop": [0.04, 0.16, 0.16], "point": Vector3(0, -0.1, -1)},
	"pole_charge": {"a": Vector3(0.26, 1.08, 0.2), "b": Vector3(0.05, 1.22, -0.5), "yaw": [-1.25, 0.5], "lean": [-0.05, 0.34, 0.34], "step": "pass", "drop": [0.16, 0.34, 0.32]},
	"jab_left": {"a": Vector3(-0.16, 1.4, -0.24), "b": Vector3(-0.02, 1.4, -0.9), "yaw": [0.05, -0.55], "hand": "l", "step": "in", "drop": [0.06, 0.1, 0.1]},
	"cross_right": {"a": Vector3(0.24, 1.38, -0.1), "b": Vector3(0.0, 1.4, -0.94), "yaw": [-0.55, 0.8], "step": "in", "drop": [0.08, 0.14, 0.12], "bare": true},
}

const REACH := [0.4, 0.62, 0.5]
const MID := Vector3(0.05, 1.3, 0)
const LAG := [78.0, 36.0]
const LEAN := [-0.06, 0.16, 0.24]
const DROP := [0.06, 0.18, 0.18]
const AHEAD := Vector3(0, 0, -1)


static func has(name: String) -> bool:
	return CUTS.has(name) or LINES.has(name)


## The plane of a blow as CombatFX draws it (0 left to right, -90 downward).
static func roll_of(name: String) -> float:
	return 180.0 + float(CUTS[name].plane) if CUTS.has(name) else 170.0


## Which way the blow pushes what it hits, in the striker's space.
static func push_of(name: String) -> Vector3:
	if not CUTS.has(name):
		return AHEAD
	var c: Dictionary = CUTS[name]
	var a := deg_to_rad(float(c.plane))
	var s := Vector3(-cos(a), -sin(a), 0)
	if c.get("hand", "r") == "l":
		s.x = -s.x
	return s


## When in the stroke (0..1) the weapon crosses what is in front.
static func contact(name: String) -> float:
	if LINES.has(name):
		return 0.5
	var c: Dictionary = CUTS[name]
	return _when(-float(c.from) / (float(c.to) - float(c.from)))


static func _when(share: float) -> float:
	var lo := 0.0
	var hi := 1.0
	for i in 12:
		var m := (lo + hi) * 0.5
		if _sweep(m) < share:
			lo = m
		else:
			hi = m
	return (lo + hi) * 0.5


## How much of the way is done: slow to start, fastest about contact, dying away.
static func _sweep(s: float) -> float:
	return smoothstep(0.0, 1.0, pow(clampf(s, 0.0, 1.0), 0.85))


static func _three(v: Array, s: float, c: float) -> float:
	return lerpf(v[0], v[1], smoothstep(0.0, c, s)) if s < c else lerpf(v[1], v[2], smoothstep(c, 1.0, s))


## Everything at moment `s` of the stroke: below 0 wound up (-1 just starting to
## coil, 0 fully coiled), 0..1 the blow, above 1 it drifts on and settles.
## Keys as in PoseLibrary, but the fist is "at" (metres) and the blade "rb"/"re".
static func sample(name: String, s: float, shield: bool) -> Dictionary:
	var line := LINES.has(name)
	var m: Dictionary = LINES[name] if line else CUTS[name]
	var left: bool = m.get("hand", "r") == "l"
	var c := contact(name)
	var go := clampf(s, 0.0, 1.0)
	var past := 1.0 - exp(-maxf(s - 1.0, 0.0) * 1.6)      # the last of the swing runs out
	var coil := clampf(-s, 0.0, 1.0)                       # 1 = has only begun to wind up
	var out := {"_hand": "l" if left else "r"}
	var at: Vector3
	if line:
		var k := 1.0 - pow(1.0 - go, 3.0)
		at = (m.a as Vector3).lerp(m.b, k) + (m.b as Vector3 - (m.a as Vector3)) * 0.05 * (coil - past * 2.4)
		out["rb"] = (m.get("point", AHEAD) as Vector3).normalized()
		out["re"] = Vector3(0, -1, 0)
	else:
		var ang := lerpf(m.from, m.to, _sweep(go)) + 7.0 * past + 16.0 * coil
		var reach: Array = m.get("reach", REACH)
		var lag: Array = m.get("lag", LAG)
		var trail := -float(lag[0]) * (1.0 - smoothstep(0.0, c * 1.12, go)) * (1.0 - coil * 0.5) + float(lag[1]) * smoothstep(c, 1.0, go) + 10.0 * past
		var p := deg_to_rad(float(m.plane))
		var side := Vector3(-cos(p), -sin(p), 0)
		var mid: Vector3 = m.get("mid", MID)
		if left:
			side.x = -side.x
			mid.x = -mid.x
		at = mid + _in_plane(side, deg_to_rad(ang)) * _three(reach, go, c)
		var b := deg_to_rad(ang + trail)
		var blade := _in_plane(side, b)
		var edge := AHEAD * -sin(b) + side * cos(b)
		blade += Vector3.UP * float(m.get("cock", 0.0)) * (1.0 - smoothstep(0.0, c * 0.9, go))
		out["rb"] = blade.normalized()
		out["re"] = edge
	out["at"] = at
	# the body leads the arm
	var lead := _sweep(minf(go * 1.18 + (0.06 if s >= 0.0 else 0.0), 1.0))
	var yaw: Array = m.get("yaw", [-0.8, 0.7])
	var y := lerpf(yaw[0], yaw[1], lead) * (1.0 - coil * 0.35) + float(yaw[1]) * 0.1 * past
	var lean := _three(m.get("lean", LEAN), go, c)
	var tip := clampf(-y, -1.0, 1.0) * 0.12                # the shoulder that comes forward dips
	out["hips"] = Vector3(-lean * 0.25, y * 0.34, 0)
	out["spine"] = Vector3(-lean * 0.5, y * 0.36, tip)
	out["chest"] = Vector3(-lean * 0.25, y * 0.3, tip)
	out["head"] = Vector3(lean * 0.75, -y * 0.8, -tip)
	out["_drop"] = _three(m.get("drop", DROP), go, c) * (1.0 - coil * 0.6)
	out["_step"] = m.get("step", "")
	out["_hop"] = float(m.get("hop", 0.0))
	out["_spin"] = float(m.get("spin", 0.0)) * TAU * smoothstep(0.0, 1.0, clampf(go * 1.06, 0.0, 1.0))
	# the free arm: a shield stays up, an empty hand balances
	if left:
		out["rh_free"] = Vector3(0.2, 1.4, -0.26)
	elif m.get("bare", false):                             # boxing: the other fist guards the chin
		out["rh_free"] = Vector3(-0.17, 1.42, -0.26)
	elif shield:
		out["shoulder_l"] = Vector3(0.75, -0.2 - y * 0.25, -0.25)
		out["elbow_l"] = Vector3(1.35, 0, 0)
	else:
		var open := smoothstep(0.0, 1.0, lead)
		out["shoulder_l"] = Vector3(lerpf(0.95, -0.4, open), 0, lerpf(-0.35, -0.75, open))
		out["elbow_l"] = Vector3(lerpf(0.9, 0.75, open), 0, 0)
		out["hand_l"] = Vector3(-0.2, 0, 0)
	return out


static func _in_plane(side: Vector3, a: float) -> Vector3:
	return AHEAD * cos(a) + side * sin(a)
