@tool
extends RefCounted
## The one strong colour every workroom of the town has for itself: hangings
## between the windows with the trade's sign sewn on, painted wainscot, a rug,
## bed curtains, blankets over a rail. Called by TownBuilding once the furniture
## stands, so nothing is hung behind a shelf.
##
## Hangings are "canvas" (market_cloth.gdshader) like the curtains: one draw a
## room, whatever hangs there. The dyes are the "fresh_*" ones: cloth that never
## saw the sun. Outdoors use the old "cloth_*" dyes.

const J := preload("res://scripts/outpost/town/joinery.gd")
const Art := preload("res://scripts/outpost/town/room_art.gd")

## kind -> hangings {dye, sign, thread, w, h, walls: 0 door, 1 back, 2 right, 3 left}, rug {mat, size, z: share of the depth}
const ROOMS := {
	"smithy": {"dye": "fresh_rust", "sign": "horseshoe", "thread": "fresco_black", "w": 0.95, "h": 1.5, "walls": [1]},
	"armory": {"dye": "fresh_blue", "sign": "shield", "thread": "fresco_ochre", "w": 0.85, "h": 1.75, "walls": [1, 2, 3], "rug": ["woven_blue", Vector2(3.0, 1.9)]},
	"stash": {"dye": "fresh_teal", "sign": "key", "thread": "fresco_ochre", "w": 0.95, "h": 1.5, "walls": [1, 2, 3], "rug": ["woven_green", Vector2(2.6, 1.3)]},
	"runesmith": {"dye": "fresh_purple", "sign": "eye", "thread": "fresco_ochre", "w": 0.95, "h": 1.7, "walls": [1, 2, 3]},
	"tavern": {"dye": "fresh_green", "sign": "hop", "thread": "fresco_ochre", "w": 0.8, "h": 1.15, "walls": [1, 0], "skip": 1},
	"warden": {"dye": "fresh_crimson", "sign": "tower", "thread": "fresco_ochre", "w": 0.8, "h": 1.25, "walls": [2, 3, 0], "rug": ["woven_red", Vector2(3.6, 2.4)]},
	"exchange": {"dye": "fresh_crimson", "sign": "scales", "thread": "fresco_ochre", "w": 0.95, "h": 1.5, "walls": [2, 3]},
	"cartographer": {"dye": "fresh_crimson", "sign": "star", "thread": "fresco_ochre", "w": 0.8, "h": 1.6, "walls": [], "rug": ["woven_red", Vector2(3.4, 2.6)]},
}
## Wainscot painted, and worn through where the benches rub.
const PAINTED := {"tavern": "boards_green", "exchange": "boards_red", "inn": "boards_blue"}


static func dress(b) -> void:
	var kind: String = b.spec.get("kind", "home")
	if not ROOMS.has(kind):
		return
	var tm: TownMesh = b.tm
	var plan: Dictionary = ROOMS[kind]
	var n: int = absi(hash(String(b.spec.name) + "colour"))
	var hw: float = b.hw - b.T
	var hd: float = b.hd - b.T
	var top: float = b.FLOOR_TOP + b.h1 - b.FLOOR_TOP - (0.62 if kind in ["tavern", "warden", "exchange"] else 0.42)
	if b.spec.get("round", false):
		for a: float in [225.0, 315.0] if b.flights.is_empty() else [330.0]:      # between the shelves, on the curve of the wall
			var d := Vector3(cos(deg_to_rad(a)), 0, sin(deg_to_rad(a)))
			tm.push_at(d * (hw - 0.13) + Vector3(0, top, 0), rad_to_deg(atan2(-d.x, -d.z)))
			hanging(tm, plan, n + int(a))
			tm.pop()
	for w: int in plan.walls:
		var f: Array = [[Vector3(0, 0, hd), 180.0, hw], [Vector3(0, 0, -hd), 0.0, hw], [Vector3(hw, 0, 0), -90.0, hd], [Vector3(-hw, 0, 0), 90.0, hd]][w]
		tm.push_at(f[0] + Vector3(0, top, 0), f[1])
		for x: float in _free(b, tm, f[2], plan, w):
			tm.push_at(Vector3(x, 0, 0.05), 0.0)
			hanging(tm, plan, n + w * 7 + int(x * 3.0))
			tm.pop()
		tm.pop()
	if plan.has("rug"):
		var rug: Array = plan.rug
		TownFurniture.rug(tm, Vector3(0, b.FLOOR_TOP, 0.0 if kind == "cartographer" else hd * 0.12), rug[1], rug[0], -4.0 + n % 9)


## Where a hanging fits along this wall, clear of windows, the door and whatever is tall: at most three, spread out.
static func _free(b, tm: TownMesh, half: float, plan: Dictionary, wall: int) -> Array:
	var here := tm.xf.affine_inverse()
	var taken := []      # [from, to]
	for e: Array in b.inner_windows:
		var at: Vector3 = here * ((e[0] as Transform3D) * Vector3(e[1], e[2], -b.T))
		if absf(at.z) < 0.5 and absf(at.y) < 2.4:
			taken.append(Vector2(at.x - float(e[3]) * 0.5 - 0.16, at.x + float(e[3]) * 0.5 + 0.16))
	for p: Vector3 in tm.tall:
		var at := here * p
		if at.z > -0.3 and at.z < 0.9 and at.y > -3.0 and at.y < 1.0:
			taken.append(Vector2(at.x - 0.85, at.x + 0.85))
	if wall == 0:
		taken.append(Vector2(-b.door_x - b.DW * 0.5 - 0.35, -b.door_x + b.DW * 0.5 + 0.35))
	var out := []
	var room: float = plan.w * 0.5 + 0.02
	var x: float = -half + room + 0.25
	while x <= half - room - 0.25:
		var ok := true
		for t: Vector2 in taken:
			ok = ok and (x + room < t.x or x - room > t.y)
		if ok:
			out.append(x)
		x += 0.1
	# the middle of every free stretch
	var mids := []
	var from := 0
	for i in out.size():
		if i == out.size() - 1 or out[i + 1] - out[i] > 0.15:
			mids.append((out[from] + out[i]) * 0.5)
			from = i + 1
	if wall == 1 and mids.size() > 1:
		mids = mids.slice(plan.get("skip", 0))      # the notice board hangs there
	while mids.size() > 3:
		mids.remove_at(mids.size() / 2 if mids.size() % 2 == 0 else 1)
	return mids


## Cloth on a pole, its foot cut in points and weighted with tassels, a border and the sign sewn on. Top at the origin, faces +Z.
static func hanging(tm: TownMesh, plan: Dictionary, n: int) -> void:
	var w: float = plan.w
	var h: float = plan.h
	J.stamp(tm, "hanging/%s/%s/%d" % [plan.sign, plan.dye, n % 3], Transform3D(Basis(Vector3.BACK, 0.012 * (n % 3 - 1)), Vector3.ZERO), n, func(t: TownMesh) -> void:
		var ph := float(n % 3) * 2.1
		var points: int = [3, 1, 2][n % 3]
		var at := func(u: float, v: float) -> Vector3:
			var foot := h * (1.0 - 0.13 * absf(cos(PI * u * points)) * v * v)
			return Vector3((u - 0.5) * w * (1.0 - 0.03 * sin(v * PI)), -foot * v, 0.012 + 0.014 * sin(u * 9.0 + ph) * (0.3 + v) + 0.02 * v)
		J.cloth(t, 12, 8, plan.dye, 5, Vector2(w, h), at)
		t.tube([Vector3(-w * 0.58, 0.02, 0.02), Vector3(0, 0.035, 0.022), Vector3(w * 0.58, 0.02, 0.02)], [0.018, 0.02, 0.018], "bark", 7)
		for k in 6:
			var x := (k / 5.0 - 0.5) * w * 0.94
			t.tube([Vector3(x, -0.03, 0.045), Vector3(x, 0.05, 0.022), Vector3(x, -0.03, 0.0)], [0.012, 0.013, 0.012], "rope", 4)
		t.tube([Vector3(-w * 0.5, 0.03, 0.02), Vector3(0, 0.2, 0.0), Vector3(w * 0.5, 0.03, 0.02)], [0.006, 0.006, 0.006], "rope", 4)
		for k in points * 2 + 1:      # tassels where the cloth hangs lowest
			if points > 0 and k % 2:
				var p: Vector3 = at.call(float(k) / (points * 2), 1.0)
				t.tube([p, p - Vector3(0, 0.03, 0), p - Vector3(0, 0.05, 0), p - Vector3(0, 0.14, 0)], [0.006, 0.016, 0.011, 0.018], "sackcloth", 6)
		var thread: String = plan.thread
		for sx: float in [-1.0, 1.0]:
			Art.stroke(t, [Vector2(sx * w * 0.43, -0.08), Vector2(sx * w * 0.425, -h * 0.4), Vector2(sx * w * 0.43, -h * 0.80)], Vector3(0.012, 0.015, 0.012), thread, 0.062)
		t.push(Transform3D(Basis.from_scale(Vector3(w * 0.42, w * 0.42, 1.0)), Vector3(0, -h * 0.43, 0)))
		_sign(t, plan.sign, thread)
		t.pop())


## The sign of a trade, about -0.8..0.8 each way.
static func _sign(t: TownMesh, what: String, m: String) -> void:
	const Z := 0.064
	var ring := func(c: Vector2, r: float, a0: float, a1: float, w: float, squash := 1.0) -> void:
		var pts := []
		for k in 17:
			var a := lerpf(a0, a1, k / 16.0)
			pts.append(c + Vector2(cos(a), sin(a) * squash) * r)
		Art.stroke(t, pts, Vector3(w, w * 1.15, w), m, Z)
	var line := func(a: Vector2, b: Vector2, w: float) -> void:
		Art.stroke(t, [a, a.lerp(b, 0.5), b], Vector3(w, w * 1.1, w * 0.9), m, Z)
	match what:
		"horseshoe":
			ring.call(Vector2(0, 0.05), 0.55, -PI * 0.30, PI * 1.30, 0.26, 1.15)
			for sx: float in [-1.0, 1.0]:
				line.call(Vector2(sx * 0.22, -0.44), Vector2(sx * 0.50, -0.46), 0.12)
		"shield":
			Art.stroke(t, Art.curve(Vector2(-0.6, 0.65), Vector2(-0.62, -0.2), Vector2(-0.35, -0.6), Vector2(0, -0.85)), Vector3(0.08, 0.10, 0.08), m, Z)
			Art.stroke(t, Art.curve(Vector2(0.6, 0.65), Vector2(0.62, -0.2), Vector2(0.35, -0.6), Vector2(0, -0.85)), Vector3(0.08, 0.10, 0.08), m, Z)
			line.call(Vector2(-0.62, 0.65), Vector2(0.62, 0.65), 0.1)
			line.call(Vector2(0, 0.62), Vector2(0, -0.75), 0.16)
			line.call(Vector2(-0.55, 0.12), Vector2(0.55, 0.12), 0.16)
		"key":
			ring.call(Vector2(0, 0.52), 0.27, 0.0, TAU, 0.12)
			line.call(Vector2(0, 0.26), Vector2(0, -0.8), 0.13)
			line.call(Vector2(0, -0.72), Vector2(0.34, -0.72), 0.13)
			line.call(Vector2(0, -0.46), Vector2(0.24, -0.46), 0.12)
		"eye":      # a rune ring with an open eye in it
			ring.call(Vector2.ZERO, 0.72, 0.0, TAU, 0.06)
			Art.stroke(t, Art.curve(Vector2(-0.52, 0), Vector2(-0.2, 0.42), Vector2(0.2, 0.42), Vector2(0.52, 0)), Vector3(0.03, 0.09, 0.03), m, Z)
			Art.stroke(t, Art.curve(Vector2(-0.52, 0), Vector2(-0.2, -0.42), Vector2(0.2, -0.42), Vector2(0.52, 0)), Vector3(0.03, 0.09, 0.03), m, Z)
			Art.dot(t, Vector2.ZERO, 0.16, m, Z, 12)
			for k in 8:
				var d := Vector2.from_angle(TAU * k / 8.0 + PI / 8)
				line.call(d * 0.80, d * 0.98, 0.05)
		"hop":
			for row in 4:
				for k in 4 - row:
					var at := Vector2((k - (3 - row) * 0.5) * 0.30, 0.22 - row * 0.27)
					Art.leaf(t, at + Vector2(0, 0.14), Vector2.DOWN, 0.36, 0.24, m, Z + row * 0.0006)
			line.call(Vector2(0, 0.40), Vector2(0.08, 0.85), 0.06)
			Art.leaf(t, Vector2(0.03, 0.55), Vector2(-0.9, 0.35).normalized(), 0.6, 0.26, m, Z)
			Art.leaf(t, Vector2(0.05, 0.55), Vector2(0.9, 0.25).normalized(), 0.6, 0.26, m, Z)
		"tower":
			for sx: float in [-1.0, 1.0]:
				line.call(Vector2(sx * 0.42, -0.8), Vector2(sx * 0.34, 0.36), 0.1)
				line.call(Vector2(sx * 0.46, 0.36), Vector2(sx * 0.46, 0.72), 0.2)
			line.call(Vector2(-0.56, 0.36), Vector2(0.56, 0.36), 0.12)
			line.call(Vector2(0, 0.36), Vector2(0, 0.72), 0.2)
			ring.call(Vector2(0, -0.8), 0.17, 0.0, PI, 0.09, 2.0)
			line.call(Vector2(0, -0.1), Vector2(0, 0.14), 0.1)
		"scales":
			line.call(Vector2(0, 0.75), Vector2(0, -0.7), 0.09)
			line.call(Vector2(-0.3, -0.72), Vector2(0.3, -0.72), 0.12)
			line.call(Vector2(-0.68, 0.48), Vector2(0.68, 0.56), 0.08)
			for sx: float in [-1.0, 1.0]:
				var hook := Vector2(sx * 0.62, 0.52 + sx * 0.04)
				line.call(hook, hook + Vector2(-0.2, -0.62), 0.03)
				line.call(hook, hook + Vector2(0.2, -0.62), 0.03)
				ring.call(hook + Vector2(0, -0.62), 0.24, PI, TAU, 0.09, 0.7)
		"star":      # a compass rose
			for k in 8:
				var d := Vector2.from_angle(TAU * k / 8.0 + PI / 2)
				Art.leaf(t, d * 0.06, d, 0.86 if k % 2 == 0 else 0.5, 0.22 if k % 2 == 0 else 0.13, m, Z + (k % 2) * 0.0006)
			ring.call(Vector2.ZERO, 0.42, 0.0, TAU, 0.035)


## A curtain tied half back at the open end of a bunk, one dye to a sleeper. In the bunk's own frame.
static func bunk_curtain(tm: TownMesh, k: int) -> void:
	var dye: String = ["fresh_crimson", "fresh_gold", "fresh_teal", "fresh_blue", "fresh_orange", "fresh_green"][k % 6]
	J.stamp(tm, "bunk_curtain/%d" % (k % 6), Transform3D.IDENTITY, k, func(t: TownMesh) -> void:
		var sx := 1.0 if k % 2 else -1.0
		t.tube([Vector3(-0.5, 1.95, 1.035), Vector3(0, 1.94, 1.04), Vector3(0.5, 1.95, 1.035)], [0.011, 0.012, 0.011], "iron", 5)
		J.cloth(t, 14, 9, dye, [1, 5, 0][k % 3], Vector2(0.8, 1.75), func(u: float, v: float) -> Vector3:
			var tie := exp(-pow((v - 0.58) * 4.2, 2.0))      # the cord it is caught up with
			var wide := lerpf(0.50, 0.13, tie) * lerpf(1.0, 0.72, smoothstep(0.6, 1.0, v))
			return Vector3(sx * (0.47 - u * wide), 1.94 - v * (1.72 + 0.03 * sin(u * 5.0)), 1.045 + 0.028 * sin(u * 26.0 + k) * lerpf(1.0, 0.5, tie)))
		t.tube([Vector3(sx * 0.49, 0.95, 1.03), Vector3(sx * 0.41, 0.93, 1.09), Vector3(sx * 0.33, 0.95, 1.05)], [0.012, 0.013, 0.012], "rope", 5))


## A horse blanket thrown over a rail that runs along Z, its top at the origin.
static func blanket(tm: TownMesh, k: int) -> void:
	var dye: String = ["fresh_crimson", "fresh_gold", "fresh_blue", "fresh_green"][k % 4]
	J.stamp(tm, "horse_blanket/%d" % (k % 4), Transform3D.IDENTITY, k, func(t: TownMesh) -> void:
		var long := 0.62
		J.cloth(t, 8, 14, dye, [5, 4, 1][k % 3], Vector2(1.1, long * 2.0), func(u: float, v: float) -> Vector3:
			var s := (v - 0.5) * 2.0      # -1 one side, 1 the other
			var down := maxf(absf(s) - 0.10, 0.0) * long * (1.0 + 0.12 * signf(s)) * (1.0 + 0.05 * sin(u * 6.0 + k))
			var x := signf(s) * minf(absf(s) * 0.8, 0.078) + 0.014 * sin(u * 11.0 + k) * absf(s)
			return Vector3(x, 0.008 - down, (0.5 - u) * 1.1), "lrtb"))
