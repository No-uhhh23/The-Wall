extends RefCounted
## The rail round the stairwell upstairs, made by whoever lives there out of what they had to hand.
## (It was the same thin turned one in twenty-one houses.) build() goes from a to b on a floor, as high as
## the shape that stops people there: 0.98 m. Everything stays within a hand of that line.

const J := preload("res://scripts/outpost/town/joinery.gd")
const W := preload("res://scripts/outpost/town/town_wares.gd")
const Fittings := preload("res://scripts/outpost/town/room_fittings.gd")

## trade_look -> what the rail is made of. The rest have sawn boards, each house with its own cut.
const MADE := {
	"woodcutter": "branches", "birds": "nests", "gardener": "withies", "beekeeper": "combs", "scribe": "books", "adventurer": "rope",
	"tavern": "rope", "smith": "iron", "armourer": "iron", "wardens": "spears", "quilter": "quilts", "tailor": "quilts", "musician": "harp", "clocks": "gears",
	"cider": "staves", "baker": "pretzels", "potter": "pots", "stargazer": "orbits", "lamplighter": "lamps", "runes": "stones", "runesmith": "stones",
	"fisher": "oars", "cats": "cats",
}


static func build(tm: TownMesh, a: Vector3, b: Vector3, look: String, n: int) -> void:
	var long := a.distance_to(b)
	if long < 0.05:
		return
	var way := (b - a) / long
	tm.push(Transform3D(Basis(way, Vector3.UP, way.cross(Vector3.UP)), a))
	var r := J.dice(n * 31 + int(long * 100.0))
	var made: String = MADE.get(look, "boards")
	var odd := made in ["branches", "nests", "rope", "iron", "oars"]
	if not odd:
		J.beam(tm, Vector3(0, 0.955, 0), Vector3(long, 0.955, 0), 0.085, 0.06, "wood", 21 + n % 9, {"arris": 0.022})
		J.beam(tm, Vector3(0, 0.07, 0), Vector3(long, 0.07, 0), 0.055, 0.06, "wood_dark", 22 + n % 9)
	match made:
		"branches", "nests": _branches(tm, long, r, made == "nests")
		"withies": _withies(tm, long, r)
		"combs": _combs(tm, long, r)
		"books": _books(tm, long, r)
		"rope": _rope(tm, long, r)
		"iron": _iron(tm, long)
		"spears": _spears(tm, long)
		"quilts": _quilts(tm, long, r, n)
		"harp": _harp(tm, long)
		"gears": _gears(tm, long, r)
		"staves": _staves(tm, long)
		"pretzels": _pretzels(tm, long)
		"pots": _pots(tm, long, r)
		"orbits": _orbits(tm, long, r)
		"lamps": _lamps(tm, long)
		"stones": _stones(tm, long, r)
		"oars": _oars(tm, long, r)
		"cats": _boards(tm, long, 5)
		_: _boards(tm, long, n)
	if not odd and made != "lamps":
		for x: float in [0.0, long]:
			Fittings.newel(tm, Vector3(x, 0, 0), 1.05)
	tm.pop()


## Flat boards sawn to an outline. What you see is the hole between two of them:
## a heart, a tree, a drop, a star, a tulip or a cat.
static func _boards(tm: TownMesh, long: float, n: int) -> void:
	const HOLES := [
		[[0.0, 0.0], [0.2, 0.0], [0.3, 0.012], [0.46, 0.062], [0.55, 0.074], [0.61, 0.066], [0.65, 0.04], [0.63, 0.0], [1.0, 0.0]],      # heart
		[[0.0, 0.008], [0.14, 0.01], [0.15, 0.07], [0.34, 0.03], [0.35, 0.058], [0.54, 0.022], [0.55, 0.045], [0.78, 0.0], [1.0, 0.0]],      # fir tree
		[[0.0, 0.0], [0.14, 0.0], [0.2, 0.045], [0.28, 0.066], [0.38, 0.06], [0.52, 0.03], [0.74, 0.006], [0.8, 0.0], [1.0, 0.0]],      # drop
		[[0.0, 0.0], [0.24, 0.0], [0.5, 0.072], [0.76, 0.0], [1.0, 0.0]],      # lozenge
		[[0.0, 0.012], [0.3, 0.012], [0.36, 0.05], [0.5, 0.07], [0.62, 0.058], [0.72, 0.066], [0.64, 0.02], [0.67, 0.0], [1.0, 0.0]],      # tulip
		[[0.0, 0.0], [0.1, 0.0], [0.12, 0.062], [0.3, 0.07], [0.44, 0.042], [0.52, 0.036], [0.56, 0.05], [0.66, 0.052], [0.76, 0.046], [0.7, 0.012], [0.69, 0.0], [1.0, 0.0]],      # a cat, sitting
	]
	const Y0 := 0.1
	const HIGH := 0.83
	var hole: Array = HOLES[n % 6]
	var count := maxi(1, roundi(long / 0.175))
	var wide := long / count
	var mat: String = ["boards_blue", "boards_green", "wood", "boards_red", "boards", "boards_grey"][(n / 6 + n) % 6]
	for k in count:
		var out := PackedVector2Array()
		var x0 := k * wide
		for q: Array in hole:      # up the right edge, down the left
			out.append(Vector2(x0 + wide - 0.003 - q[1], -(Y0 + q[0] * HIGH)))
		for i in range(hole.size() - 1, -1, -1):
			out.append(Vector2(x0 + 0.003 + hole[i][1], -(Y0 + hole[i][0] * HIGH)))
		# slab() lies flat: stood up, its thickness toward the room
		tm.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3.ZERO))
		J.slab(tm, out, -0.012, 0.012, mat, 60 + k + n * 7, 0.004)
		tm.pop()


static func _limb(tm: TownMesh, a: Vector3, b: Vector3, r0: float, r1: float, r: RandomNumberGenerator, wild := 0.05) -> void:
	var pts := [a]
	for k in 3:
		pts.append(a.lerp(b, (k + 1) / 4.0) + Vector3(r.randfn(0, wild) * absf(b.y - a.y), r.randfn(0, wild) * absf(b.x - a.x), r.randfn(0, 0.012)))
	pts.append(b)
	tm.tube(pts, W._radii(5, r0, r1), "bark", 7)


static func _branches(tm: TownMesh, long: float, r: RandomNumberGenerator, nests: bool) -> void:
	_limb(tm, Vector3(-0.09, 0.95, 0), Vector3(long + 0.08, 0.96, 0), 0.046, 0.036, r, 0.012)
	for e: float in [-0.09, long + 0.08]:
		tm.tube([Vector3(e - 0.004, 0.95 + (0.01 if e > 0.0 else 0.0), 0), Vector3(e + 0.004, 0.95 + (0.01 if e > 0.0 else 0.0), 0)], [0.038, 0.038], "log", 7)
	var n := maxi(2, roundi(long / 0.3))
	for k in n + 1:
		var x := long * k / n
		var ends := k == 0 or k == n
		var foot := Vector3(x, 0, 0)
		if ends:
			_limb(tm, foot, Vector3(x, 1.06, 0), 0.052, 0.045, r, 0.012)
			tm.tube([Vector3(x, 1.056, 0), Vector3(x, 1.064, 0)], [0.045, 0.045], "log", 7)
			continue
		var fork := foot + Vector3(r.randf_range(-0.04, 0.04), r.randf_range(0.36, 0.56), 0)
		_limb(tm, foot, fork, 0.027, 0.023, r)
		_limb(tm, fork, Vector3(x - r.randf_range(0.09, 0.15), 0.94, 0), 0.021, 0.015, r)
		_limb(tm, fork, Vector3(x + r.randf_range(0.09, 0.15), 0.94, 0), 0.02, 0.014, r)
		if nests and k % 3 == 1:
			for q in 9:
				var a := TAU * q / 9.0
				tm.tube([fork + Vector3(cos(a) * 0.05, 0.02, sin(a) * 0.05), fork + Vector3(cos(a + 0.9) * 0.085, 0.055, sin(a + 0.9) * 0.085), fork + Vector3(cos(a + 1.8) * 0.09, 0.085, sin(a + 1.8) * 0.09)], [0.009, 0.011, 0.007], "straw" if q % 3 == 0 else "bark", 4)
			for q in 3:
				tm.blob(fork + Vector3(cos(q * 2.1) * 0.025, 0.06, sin(q * 2.1) * 0.025), Vector3(0.017, 0.022, 0.017), "bone", 7, 5)


## Willow woven between hazel uprights.
static func _withies(tm: TownMesh, long: float, r: RandomNumberGenerator) -> void:
	var n := maxi(2, roundi(long / 0.24))
	for k in range(1, n):
		_limb(tm, Vector3(long * k / n, 0.08, 0), Vector3(long * k / n, 0.94, 0), 0.016, 0.014, r, 0.01)
	for row in 15:
		var y := 0.14 + row * 0.045
		var pts := []
		for k in n * 2 + 1:
			var s := (0.021 if (k / 2 + row) % 2 == 0 else -0.021) if k % 2 == 0 else 0.0
			pts.append(Vector3(long * k / (n * 2.0), y + r.randfn(0, 0.005), s))
		tm.tube(pts, W._radii(pts.size(), 0.0125, 0.0105), ["bark", "straw", "wood"][r.randi() % 3], 5)


static func _combs(tm: TownMesh, long: float, _r: RandomNumberGenerator) -> void:
	const S := 0.115
	var cols := maxi(1, roundi(long / (S * 1.5)))
	var sx := long / (cols * S * 1.5)
	for c in cols:
		for row in 4:
			var at := Vector3((c + 0.5) * S * 1.5 * sx, 0.1 + S * 0.87 * (1.0 + row * 2.0 + (c % 2)), 0)
			if at.y > 0.9:
				continue
			var pts := []
			for k in 7:
				var a := TAU * k / 6.0
				pts.append(at + Vector3(cos(a) * S * 0.97 * sx, minf(sin(a) * S, 0.95 - at.y), 0))
			tm.tube(pts, W._radii(7, 0.012, 0.012), "wood", 5)
			if (c * 3 + row * 5) % 7 == 0:      # a pane of honey-coloured wax
				tm.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), at))
				var out := PackedVector2Array()
				for k in 6:
					out.append(Vector2(cos(TAU * k / 6.0) * S * 0.95 * sx, sin(TAU * k / 6.0) * S * 0.95))
				J.slab(tm, out, -0.006, 0.006, "wax", c + row, 0.003)
				tm.pop()


## A low shelf: what else would a scribe lean on?
static func _books(tm: TownMesh, long: float, r: RandomNumberGenerator) -> void:
	J.plank(tm, Vector3(long * 0.5, 0.52, 0), Vector3(long, 0.026, 0.17), "wood", 71)
	J.plank(tm, Vector3(long * 0.5, 0.112, 0), Vector3(long, 0.026, 0.17), "wood", 72)
	J.plank(tm, Vector3(long * 0.5, 0.93, 0), Vector3(long, 0.026, 0.17), "wood", 73)
	var bays := maxi(1, roundi(long / 0.7))
	for k in range(1, bays):
		J.plank(tm, Vector3(long * k / bays, 0.52, 0), Vector3(0.028, 0.82, 0.165), "wood_dark", 74 + k)
	for shelf: float in [0.126, 0.534]:
		var x := 0.09
		while x < long - 0.14:
			var bay := x / long * bays
			if absf(bay - roundf(bay)) * long / bays < 0.05 and roundf(bay) > 0.0:
				x += 0.05
				continue
			var thick := r.randf_range(0.025, 0.055)
			var h := r.randf_range(0.22, 0.32)
			if r.randf() < 0.1:
				x += r.randf_range(0.06, 0.14)
				continue
			var lean := r.randf_range(-0.2, 0.0) if r.randf() < 0.12 else 0.0
			tm.push(Transform3D(Basis(Vector3.BACK, lean), Vector3(x, shelf, 0)))
			var mat: String = ["book_red", "book_blue", "book_green", "leather"][r.randi() % 4]
			tm.box(Vector3(0, h * 0.5, 0), Vector3(thick, h, 0.135), mat, Vector3.ZERO, false)
			tm.box(Vector3(0, h * 0.5, 0), Vector3(thick * 0.75, h + 0.002, 0.128), "parchment", Vector3.ZERO, false)
			for q: float in [0.2, 0.78]:
				tm.box(Vector3(0, h * q, 0), Vector3(thick + 0.004, 0.008, 0.139), "brass", Vector3.ZERO, false)
			tm.pop()
			x += thick + 0.004 - lean * h * 0.4


static func _rope(tm: TownMesh, long: float, r: RandomNumberGenerator) -> void:
	var n := maxi(1, roundi(long / 1.0))
	for k in n + 1:
		var x := long * k / n
		J.beam(tm, Vector3(x, 0, 0), Vector3(x + r.randfn(0, 0.01), 1.07, 0), 0.1, 0.1, "timber_old", 80 + k, {"arris": 0.03})
		for q in 3:
			W._hoop(tm, Vector3(x, 0.92 + q * 0.028, 0), 0.066, 0.026, "rope", 10)
	for k in n:
		var x0 := long * k / n + 0.05
		var x1 := long * (k + 1) / n - 0.05
		for y: float in [0.94, 0.12]:
			var pts := []
			for q in 9:
				var t := q / 8.0
				pts.append(Vector3(lerpf(x0, x1, t), y - 0.045 * sin(PI * t), 0))
			tm.tube(pts, W._radii(9, 0.02, 0.02), "rope", 6)
		var cells := maxi(3, roundi((x1 - x0) / 0.16))
		for d: float in [-1.0, 1.0]:      # the net
			for c in range(-4, cells + 5):
				var pts := []
				for q in 9:
					var t := q / 8.0
					var x := x0 + (x1 - x0) * (c + d * t * 4.0) / cells
					if x < x0 - 0.001 or x > x1 + 0.001:
						continue
					var u := (x - x0) / (x1 - x0)
					pts.append(Vector3(x, lerpf(0.12, 0.94, t) - 0.045 * sin(PI * u), d * 0.005))
				if pts.size() > 1:
					tm.tube(pts, W._radii(pts.size(), 0.0075, 0.0075), "rope", 4)


## Bars twisted hot, a scroll between every other pair.
static func _iron(tm: TownMesh, long: float) -> void:
	J.beam(tm, Vector3(0, 0.955, 0), Vector3(long, 0.955, 0), 0.06, 0.028, "iron", 90, {"arris": 0.008})
	J.beam(tm, Vector3(0, 0.09, 0), Vector3(long, 0.09, 0), 0.04, 0.024, "iron", 91, {"arris": 0.006})
	var n := maxi(2, roundi(long / 0.17))
	for k in n + 1:
		var x := long * k / n
		if k == 0 or k == n:
			J.beam(tm, Vector3(x, 0, 0), Vector3(x, 1.02, 0), 0.045, 0.045, "iron", 92, {"arris": 0.01})
			J.turned(tm, Vector3(x, 1.01, 0), [Vector2(0.03, 0), Vector2(0.045, 0.03), Vector2(0.04, 0.06), Vector2(0, 0.085)], 10, "brass")
			continue
		if k % 2 == 1:
			for d: float in [0.0, PI]:
				var pts := []
				for q in 17:
					var t := q / 16.0
					var a := d + t * TAU * 2.5
					var w := 0.0085 + 0.022 * smoothstep(0.32, 0.5, t) * smoothstep(0.68, 0.5, t)
					pts.append(Vector3(x + cos(a) * w, 0.09 + t * 0.86, sin(a) * w))
				tm.tube(pts, W._radii(17, 0.0085, 0.0085), "iron", 5)
		else:
			for s: float in [-1.0, 1.0]:
				var pts := []
				for q in 22:
					var a := q / 21.0 * TAU * 1.35
					var w := lerpf(0.018, 0.075, q / 21.0)
					pts.append(Vector3(x + cos(a) * w * s, 0.53 + s * (0.2 + sin(a) * w), 0))
				pts.append(Vector3(x, 0.53 - s * 0.02, 0))
				tm.tube(pts, W._radii(23, 0.009, 0.009), "iron", 5)
			tm.tube([Vector3(x, 0.09, 0), Vector3(x, 0.955, 0)], [0.007, 0.007], "iron", 5)


static func _spears(tm: TownMesh, long: float) -> void:
	var n := maxi(2, roundi(long / 0.2))
	for k in range(1, n):
		var x := long * k / n
		tm.tube([Vector3(x, 0.07, 0), Vector3(x, 0.74, 0)], [0.016, 0.014], "wood", 7)
		tm.tube([Vector3(x, 0.72, 0), Vector3(x, 0.78, 0)], [0.02, 0.015], "steel", 7)
		tm.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3.ZERO))
		J.slab(tm, PackedVector2Array([Vector2(x + 0.01, -0.77), Vector2(x + 0.036, -0.82), Vector2(x, -0.945), Vector2(x - 0.036, -0.82), Vector2(x - 0.01, -0.77)]), -0.007, 0.007, "steel", k, 0.004)
		tm.pop()
	for x: float in [long * 0.5] if long < 2.4 else [long * 0.3, long * 0.72]:
		W.round_shield(tm, Vector3(x, 0.5, 0.045), 0, "boards_green", 0.27)


static func _quilts(tm: TownMesh, long: float, r: RandomNumberGenerator, n: int) -> void:
	_boards(tm, long, 3)
	var x := 0.3
	var k := 0
	while x < long - 0.35:
		var wide := r.randf_range(0.62, 0.85)
		wide = minf(wide, long - 0.12 - x + 0.3)
		tm.push_at(Vector3(x + wide * 0.32, 0.985, 0))
		Fittings.Colour.blanket(tm, n + 40 + k * 7)
		tm.pop()
		x += wide + 0.25
		k += 1


## Strung like an instrument, low notes by the wall. It does hum when somebody runs up the stairs.
static func _harp(tm: TownMesh, long: float) -> void:
	var line := func(t: float) -> float: return 0.9 - 0.3 * sin(t * PI) - 0.2 * t
	var pts := []
	for k in 13:
		pts.append(Vector3(long * k / 12.0, float(line.call(k / 12.0)), 0))
	tm.tube(pts, W._radii(13, 0.034, 0.026), "wood", 8)
	var n := roundi(long / 0.055)
	for k in range(1, n):
		var t := float(k) / n
		var top: float = line.call(t)
		tm.tube([Vector3(long * t, 0.09, 0.028), Vector3(long * t, top, 0.036)], [0.0028, 0.0028], "brass" if k % 7 else "copper", 4)
		tm.tube([Vector3(long * t, top, 0.02), Vector3(long * t, top, 0.05)], [0.007, 0.007], "iron", 5)
	for k in range(1, 5):
		var t := k / 5.0
		tm.tube([Vector3(long * t, float(line.call(t)), 0), Vector3(long * t + 0.03, lerpf(float(line.call(t)), 0.95, 0.5), 0), Vector3(long * t, 0.95, 0)], [0.018, 0.012, 0.018], "wood_dark", 6)


static func _gears(tm: TownMesh, long: float, r: RandomNumberGenerator) -> void:
	for k in range(1, maxi(2, roundi(long / 0.5))):
		tm.tube([Vector3(long * k / roundf(maxf(long / 0.5, 2.0)), 0.07, -0.02), Vector3(long * k / roundf(maxf(long / 0.5, 2.0)), 0.95, -0.02)], [0.012, 0.012], "iron", 6)
	var x := 0.06
	var up := false
	while x < long - 0.2:
		var rad := minf(r.randf_range(0.13, 0.25), (long - x) * 0.5)
		var c := Vector3(x + rad, (0.93 - rad - 0.03) if up else (0.1 + rad + 0.03), r.randf_range(-0.008, 0.008))
		_gear(tm, c, rad, ["brass", "copper", "iron", "wood"][r.randi() % 4], r.randf() * TAU)
		if rad < 0.19:
			_gear(tm, Vector3(c.x + 0.03, 1.02 - c.y, 0.012), minf(0.5 - rad, 0.17), ["copper", "brass"][r.randi() % 2], r.randf() * TAU)
		x += rad * 1.72
		up = not up


static func _gear(tm: TownMesh, c: Vector3, rad: float, mat: String, turn: float) -> void:
	tm.push(Transform3D(Basis(Vector3.BACK, turn) * Basis(Vector3.RIGHT, PI / 2), c))
	J.turned(tm, Vector3.ZERO, [Vector2(rad * 0.78, -0.009), Vector2(rad, -0.009), Vector2(rad, 0.009), Vector2(rad * 0.78, 0.009), Vector2(rad * 0.78, -0.009)], 26, mat)
	J.turned(tm, Vector3(0, -0.016, 0), [Vector2(0, 0), Vector2(rad * 0.18, 0), Vector2(rad * 0.18, 0.032), Vector2(0, 0.032)], 10, mat)
	for k in 5:
		var d := Vector3.RIGHT.rotated(Vector3.UP, TAU * k / 5.0)
		J.beam(tm, d * rad * 0.12, d * rad * 0.82, rad * 0.12, 0.012, mat, k, {"up": Vector3.UP, "arris": 0.003, "parts": 1})
	var teeth := roundi(TAU * rad / 0.05)
	for k in teeth:
		var d := Vector3.RIGHT.rotated(Vector3.UP, TAU * k / teeth)
		tm.push(Transform3D(Basis(d, Vector3.UP, d.cross(Vector3.UP)), d * (rad + 0.01)))
		tm.box(Vector3.ZERO, Vector3(0.026, 0.016, 0.022), mat, Vector3.ZERO, false)
		tm.pop()
	tm.pop()


## Old barrels, taken apart: the staves bulge one way, two hoops hold them.
static func _staves(tm: TownMesh, long: float) -> void:
	var n := maxi(2, roundi(long / 0.115))
	for k in range(1, n):
		var x := long * k / n
		var pts := PackedVector3Array()
		for q in 6:
			var t := q / 5.0
			pts.append(Vector3(x, 0.08 + t * 0.86, 0.055 * sin(PI * t)))
		J.sweep(tm, pts, 0.082, 0.02, "timber_old" if k % 3 else "wood", 100 + k, {"up": Vector3.BACK, "arris": 0.005})
	for y: float in [0.3, 0.72]:
		J.beam(tm, Vector3(0, y, 0.062), Vector3(long, y, 0.062), 0.006, 0.034, "iron_rust", 120, {"arris": 0.002, "parts": 1})


static func _pretzels(tm: TownMesh, long: float) -> void:
	var n := maxi(1, roundi(long / 0.36))
	for k in n:
		for row in 2:
			var c := Vector3(long * (k + 0.5) / n, 0.31 + row * 0.42, 0)
			var pts := []
			for q in 25:
				var t := q / 24.0 * 2.0 - 1.0      # from one end round the bow to the other
				var a := t * PI * 1.28
				var w := 0.165 - 0.07 * smoothstep(0.62, 1.0, absf(t))
				pts.append(c + Vector3(sin(a) * w * 1.05, cos(a) * w * 1.12 + 0.02 - 0.17 * smoothstep(0.72, 1.0, absf(t)) * 0.0, signf(t) * 0.02 * smoothstep(0.6, 0.85, absf(t))))
			var radii := []
			for q in 25:
				radii.append(0.013 + 0.013 * cos((q / 24.0 - 0.5) * PI))
			tm.tube(pts, radii, "wood", 8)
			for q in 7:
				var p: Vector3 = pts[6 + q * 2]
				tm.blob(p + Vector3(0, 0, 0.024), Vector3(0.006, 0.006, 0.004), "bone", 5, 4)
		if k > 0:
			tm.tube([Vector3(long * k / n, 0.08, 0), Vector3(long * k / n, 0.94, 0)], [0.013, 0.013], "wood_dark", 6)


## Every one a different throw; the seconds that would not sell.
static func _pots(tm: TownMesh, long: float, r: RandomNumberGenerator) -> void:
	var n := maxi(2, roundi(long / 0.21))
	for k in range(1, n):
		var x := long * k / n
		var pr := [Vector2(0.045, 0), Vector2(0.05, 0.02)]
		var belly := r.randf_range(0.25, 0.6)
		var fat := r.randf_range(0.058, 0.082)
		for q in 7:
			var t := (q + 1) / 8.0
			pr.append(Vector2(0.026 + (fat - 0.026) * exp(-pow((t - belly) / 0.2, 2.0)) + 0.012 * exp(-pow((t - 0.86) / 0.05, 2.0)), 0.02 + t * 0.8))
		pr.append_array([Vector2(0.044, 0.83), Vector2(0.044, 0.85), Vector2(0, 0.85)])
		J.turned(tm, Vector3(x, 0.095, 0), pr, 14, ["clay", "verdigris", "parchment", "clay", "copper"][r.randi() % 5])


static func _orbits(tm: TownMesh, long: float, r: RandomNumberGenerator) -> void:
	var n := maxi(1, roundi(long / 0.78))
	for k in n:
		var c := Vector3(long * (k + 0.5) / n, 0.515, 0)
		var half := long / n * 0.5
		for q in 4:
			var pts := []
			var rx := half * (1.0 - q * 0.22)
			var ry := 0.425 * (1.0 - q * 0.22)
			for i in 29:
				pts.append(c + Vector3(cos(TAU * i / 28.0) * rx, sin(TAU * i / 28.0) * ry, 0))
			tm.tube(pts, W._radii(29, 0.0075, 0.0075), "iron" if q % 2 else "brass", 5)
			var a := r.randf() * TAU
			tm.blob(c + Vector3(cos(a) * rx, sin(a) * ry, 0), Vector3.ONE * [0.034, 0.046, 0.026, 0.03][q], ["copper", "verdigris", "stone_warm", "bone"][q], 10, 7)
		tm.blob(c, Vector3.ONE * 0.05, "brass", 12, 8)
		for i in 12:
			var d := Vector3(cos(TAU * i / 12.0), sin(TAU * i / 12.0), 0)
			tm.tube([c + d * 0.045, c + d * (0.115 if i % 2 else 0.085)], [0.009, 0.001], "brass", 4)
		if k > 0:
			tm.tube([Vector3(long * k / n, 0.07, 0), Vector3(long * k / n, 0.95, 0)], [0.012, 0.012], "iron", 6)


## A street lamp's posts, cut short, two of them still lit.
static func _lamps(tm: TownMesh, long: float) -> void:
	var n := maxi(1, roundi(long / 0.9))
	for k in n + 1:
		var x := long * k / n
		J.turned(tm, Vector3(x, 0, 0), [Vector2(0.075, 0), Vector2(0.075, 0.05), Vector2(0.045, 0.09), Vector2(0.032, 0.2), Vector2(0.026, 0.8), Vector2(0.045, 0.86), Vector2(0.05, 0.99), Vector2(0.03, 1.0), Vector2(0, 1.0)], 10, "iron")
		if k == n or k == 0:
			J.turned(tm, Vector3(x, 1.0, 0), [Vector2(0.045, 0), Vector2(0.05, 0.015), Vector2(0.03, 0.02), Vector2(0.045, 0.03), Vector2(0.062, 0.12), Vector2(0.05, 0.135)], 8, "lantern")
			J.turned(tm, Vector3(x, 1.13, 0), [Vector2(0.07, 0), Vector2(0.05, 0.03), Vector2(0.015, 0.05), Vector2(0.014, 0.07), Vector2(0, 0.075)], 8, "iron")
	for k in n:
		var x0 := long * k / n
		var x1 := long * (k + 1) / n
		for s: float in [-1.0, 1.0]:      # the brackets, back to back
			var pts := []
			for q in 9:
				var t := q / 8.0
				pts.append(Vector3(lerpf((x0 + x1) * 0.5 - s * (x1 - x0) * 0.47, (x0 + x1) * 0.5, t), 0.12 + 0.8 * pow(t, 0.55), 0))
			tm.tube(pts, W._radii(9, 0.013, 0.013), "iron", 6)
			for q in 3:
				var p: Vector3 = pts[2 + q * 2]
				tm.tube([p, Vector3(p.x, 0.08, 0)], [0.0075, 0.0075], "iron", 5)


static func _stones(tm: TownMesh, long: float, r: RandomNumberGenerator) -> void:
	var n := maxi(1, roundi(long / 0.3))
	for k in n:
		var x := long * (k + 0.5) / n
		var h := 0.8
		tm.hewn(Vector3(x, 0.1 + h * 0.5, 0), Vector3(long / n - 0.075, h, 0.075), ["slab_stone", "stone_warm", "stone_dark"][r.randi() % 3], Vector3(0, r.randfn(0, 2), r.randfn(0, 0.8)), false)
		for side: float in [-1.0, 1.0]:      # one sign on each face, cut and rubbed with chalk
			var at := Vector3(x, 0.55, side * 0.041)
			tm.tube([at + Vector3(0, -0.17, 0), at + Vector3(0, 0.17, 0)], [0.007, 0.007], "bone", 4)
			for q in 2 + r.randi() % 2:
				var s := 1.0 if r.randf() < 0.5 else -1.0
				var y := r.randf_range(-0.12, 0.14)
				tm.tube([at + Vector3(0, y, 0), at + Vector3(s * 0.055, y + r.randf_range(-0.07, 0.07), 0)], [0.007, 0.007], "bone", 4)


static func _oars(tm: TownMesh, long: float, r: RandomNumberGenerator) -> void:
	for e: Array in [[0.95, 1.0, "wood"], [0.52, -1.0, "boards_blue"], [0.2, 1.0, "wood"]]:
		var s: float = e[1]
		var x0 := -0.06 if s > 0.0 else long + 0.06
		var x1 := long + 0.06 if s > 0.0 else -0.06
		var y: float = e[0]
		tm.tube([Vector3(x0, y, 0), Vector3(x1 - s * 0.5, y, 0)], [0.026, 0.021], "wood", 8)
		tm.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3.ZERO))
		J.slab(tm, PackedVector2Array([Vector2(x1 - s * 0.55, -y - 0.018), Vector2(x1 - s * 0.4, -y - 0.055), Vector2(x1, -y - 0.05), Vector2(x1, -y + 0.05), Vector2(x1 - s * 0.4, -y + 0.055), Vector2(x1 - s * 0.55, -y + 0.018)]), -0.011, 0.011, e[2], int(y * 100.0), 0.006)
		tm.pop()
	var n := maxi(1, roundi(long / 0.8))
	for k in n + 1:
		var x := long * k / n
		J.beam(tm, Vector3(x, 0, -0.03), Vector3(x, 1.03, -0.03), 0.075, 0.05, "timber_old", 130 + k, {"arris": 0.015})
		for y: float in [0.95, 0.52, 0.2]:
			tm.tube([Vector3(x - 0.03, y - 0.04, 0.0), Vector3(x, y, 0.032), Vector3(x + 0.03, y + 0.04, 0.0)], [0.011, 0.011, 0.011], "rope", 5)
	for k in n * 3:      # floats and shells on a line
		var x := long * (k + 0.5) / (n * 3)
		tm.tube([Vector3(x, 0.95, 0.02), Vector3(x, 0.72, 0.02)], [0.004, 0.004], "rope", 4)
		if r.randf() < 0.6:
			J.turned(tm, Vector3(x, 0.66, 0.02), [Vector2(0.01, 0), Vector2(0.032, 0.02), Vector2(0.032, 0.055), Vector2(0.01, 0.075)], 9, ["boards_red", "wood", "bone"][r.randi() % 3])
		else:
			tm.blob(Vector3(x, 0.7, 0.02), Vector3(0.03, 0.026, 0.014), "bone", 8, 5)
