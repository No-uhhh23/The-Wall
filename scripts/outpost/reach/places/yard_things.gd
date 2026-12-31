extends RefCounted
## What lies about in a shipyard, no two of a kind alike: felled trunks as they were rolled up, sawn stuff drying on
## laths, sawing horses, a scaffold of poles, barrels and crates as people leave them, sails out to dry.
## Everything draws at the TownMesh's own frame, y 0 the ground.

const Kit := preload("res://scripts/outpost/town/places/kit.gd")
const J := Kit.J
const F := preload("res://scripts/outpost/town/town_furniture.gd")
const W := preload("res://scripts/outpost/town/town_wares.gd")


# ---------------------------------------------------------------- timber

## Trunks along z, rolled up between stakes: the lowest on two bearers, every other one in the hollow between two.
## low: how many lie at the bottom. big: how thick they are, more or less.
static func logs(tm: TownMesh, at: Vector3, yaw: float, low: int, rows: int, big: float, long: float, seed_value: int) -> void:
	var r := J.dice(seed_value)
	tm.push_at(at, yaw)
	var row: Array = []      # [x, y, radius]
	var x := 0.0
	for k in low:
		var rad := big * r.randf_range(0.8, 1.2)
		if k > 0:
			x += 2.0 * sqrt(float(row[-1][2]) * rad) + 0.01      # circles on one floor that touch
		row.append([x, 0.16 + rad, rad])
	for e: Array in row:
		e[0] -= x * 0.5
	var wide := x * 0.5 + big * 1.2
	for z: float in [-long * 0.3, long * 0.29]:
		J.beam(tm, Vector3(-wide - 0.25, 0.08, z), Vector3(wide + r.randf_range(0.1, 0.4), 0.08, z + r.randfn(0, 0.12)), 0.2, 0.17, "timber_old", seed_value + int(z * 3.0) + 40, {"arris": 0.03})
	var n := 0
	var top := 0.0
	for level in rows:
		for e: Array in row:
			var l := long * r.randf_range(0.86, 1.06)
			var mid := r.randfn(0, long * 0.03)
			var thin := r.randf_range(0.80, 0.9)      # the same through the middle, whichever end the butt is
			var butt := float(e[2]) * 2.0 / (1.0 + thin)
			var ends := [Vector3(e[0], e[1], mid - l * 0.5), Vector3(e[0], e[1], mid + l * 0.5)]
			if r.randf() < 0.45:
				ends.reverse()
			var roll := r.randf()
			Kit.trunk(tm, ends[0], ends[1], butt, butt * thin, "bark_felled" if roll < 0.8 else ("timber_fresh" if roll < 0.92 else "timber_old"), seed_value * 7 + n)
			top = maxf(top, float(e[1]) + float(e[2]))
			n += 1
		var next: Array = []
		for k in row.size() - 1:
			var a: Array = row[k]
			var b: Array = row[k + 1]
			if level >= 1 and k == row.size() - 2 and r.randf() < 0.45:
				continue      # some have been taken off the top already
			var rad := big * r.randf_range(0.82, 1.14)
			var c := Vector2.ZERO
			for turn in 4:
				c = _on_two(a, b, rad)
				if next.is_empty() or c.distance_to(Vector2(next[-1][0], next[-1][1])) >= rad + float(next[-1][2]) - 0.012:
					break
				rad *= 0.9
			next.append([c.x, c.y, rad])
		row = next
		if row.is_empty():
			break
	for s: float in [-1.0, 1.0]:
		for z: float in [-long * 0.3, long * 0.29]:
			var foot := Vector3(s * (wide + 0.10), -0.35, z + 0.22)
			var head := foot + Vector3(s * r.randf_range(0.1, 0.3), 0.35 + big * r.randf_range(3.0, 4.6), r.randfn(0, 0.06))
			Kit.limb(tm, [foot, foot.lerp(head, 0.5), head], 0.075, 0.05, "timber_old", seed_value + int(s * 3.0 + z) + 60, 8, 0.08, 0.2)
	tm.add_shape(TownMesh.box_shape(Vector3(wide * 1.7, top, long * 0.98)), Transform3D(Basis(), Vector3(0, top * 0.5, 0)), "timber")
	tm.pop()


## Where a third circle rests on two others.
static func _on_two(a: Array, b: Array, rad: float) -> Vector2:
	var p := Vector2(a[0], a[1])
	var q := Vector2(b[0], b[1])
	var ra := float(a[2]) + rad
	var rb := float(b[2]) + rad
	var d := p.distance_to(q)
	var along := (ra * ra - rb * rb + d * d) / (2.0 * d)
	var way := (q - p) / d
	return p + way * along + Vector2(-way.y, way.x) * sqrt(maxf(ra * ra - along * along, 0.0))


## One trunk lying by itself, a wedge kicked under it on either side.
static func loose_log(tm: TownMesh, at: Vector3, yaw: float, rad: float, long: float, mat: String, seed_value: int) -> void:
	var r := J.dice(seed_value)
	tm.push_at(at, yaw)
	Kit.trunk(tm, Vector3(0, rad * 0.96, -long * 0.5), Vector3(0, rad * 0.86, long * 0.5), rad, rad * 0.86, mat, seed_value)
	for s: float in [-1.0, 1.0]:
		var z := s * long * r.randf_range(0.2, 0.36)
		J.beam(tm, Vector3(s * rad * 0.75, 0.06, z), Vector3(s * (rad + 0.3), 0.04, z + r.randfn(0, 0.05)), 0.14, 0.13, "timber_old", seed_value + int(s) + 5, {"arris": 0.03, "taper": 0.6})
	tm.add_shape(TownMesh.box_shape(Vector3(rad * 1.6, rad * 1.8, long)), Transform3D(Basis(), Vector3(0, rad * 0.9, 0)), "timber")
	tm.pop()


## Sawn planks along z, laid up in layers with laths between them so that the wind gets through.
static func boards(tm: TownMesh, at: Vector3, yaw: float, wide: float, layers: int, long: float, seed_value: int) -> void:
	var r := J.dice(seed_value)
	tm.push_at(at, yaw)
	for z: float in [-long * 0.36, 0.0, long * 0.36]:
		J.beam(tm, Vector3(-wide * 0.5 - 0.1, 0.09, z), Vector3(wide * 0.5 + 0.1, 0.09, z + r.randfn(0, 0.05)), 0.2, 0.2, "timber_old", seed_value + int(z * 5.0) + 30, {"arris": 0.03})
	var y := 0.19
	var n := 0
	for layer in layers:
		var thick := r.randf_range(0.055, 0.085)
		var x := -wide * 0.5 + r.randfn(0, 0.03)
		var full := wide * (1.0 if layer < layers - 2 else r.randf_range(0.35, 0.8))
		var old := layer < layers / 2 or r.randf() < 0.2
		while x < -wide * 0.5 + full - 0.12:
			var w := r.randf_range(0.2, 0.42)
			var l := long * r.randf_range(0.82, 1.05)
			var z := r.randfn(0, 0.12)
			var turn := r.randfn(0, 0.012)
			J.beam(tm, Vector3(x + w * 0.5 - turn * l, y + thick * 0.5, z - l * 0.5), Vector3(x + w * 0.5 + turn * l, y + thick * 0.5, z + l * 0.5), w, thick,
				"timber" if old and n % 3 else "timber_fresh", seed_value * 5 + n, {"arris": 0.01, "parts": 3})
			x += w + r.randf_range(0.015, 0.07)
			n += 1
		y += thick
		if layer < layers - 1:
			for z: float in [-long * 0.36, 0.0, long * 0.36]:
				J.beam(tm, Vector3(-wide * 0.5, y + 0.016, z), Vector3(wide * 0.5, y + 0.016, z + r.randfn(0, 0.04)), 0.05, 0.034, "timber_old", seed_value + layer * 3 + int(z), {"arris": 0.006, "parts": 1})
			y += 0.034
	if r.randf() < 0.8:      # one leaning against its side
		var z := r.randf_range(-0.25, 0.1) * long
		J.beam(tm, Vector3(wide * 0.5 + 0.55, 0.03, z), Vector3(wide * 0.5 + 0.07, y + 0.25, z + long * 0.42), 0.28, 0.06, "timber_fresh", seed_value + 91, {"arris": 0.01, "up": Vector3.RIGHT})
	tm.add_shape(TownMesh.box_shape(Vector3(wide, y, long * 0.96)), Transform3D(Basis(), Vector3(0, y * 0.5, 0)), "timber")
	tm.pop()


## Two sawing horses with what is being worked on across them, and what fell off it underneath.
static func horses(tm: TownMesh, at: Vector3, yaw: float, seed_value: int) -> void:
	var r := J.dice(seed_value)
	tm.push_at(at, yaw)
	var high := r.randf_range(0.70, 0.82)
	for s: float in [-1.0, 1.0]:
		tm.push_at(Vector3(r.randfn(0, 0.08), 0, s * r.randf_range(1.1, 1.55)), r.randfn(0, 7.0))
		var half := r.randf_range(0.62, 0.8)
		J.beam(tm, Vector3(-half, high - 0.07, 0), Vector3(half, high - 0.07 + r.randfn(0, 0.012), 0), 0.13, 0.15, "timber_old", seed_value + int(s) + 3, {"arris": 0.025})
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				J.beam(tm, Vector3(sx * (half + r.randf_range(-0.02, 0.1)), -0.12, sz * r.randf_range(0.26, 0.36)), Vector3(sx * (half - 0.14), high - 0.06, sz * 0.05), 0.075, 0.085, "timber_old", seed_value + int(sx * 2.0 + sz + s * 5.0) + 20, {"arris": 0.015})
			J.beam(tm, Vector3(sx * (half - 0.05), 0.3, -0.2), Vector3(sx * (half - 0.05), 0.31, 0.2), 0.03, 0.09, "timber", seed_value + int(sx) + 31, {"arris": 0.008, "parts": 1})
		tm.pop()
	var x := -0.5
	var n := 0
	while x < 0.42 and n < 4:
		var w := r.randf_range(0.2, 0.44)
		var l := r.randf_range(3.4, 5.0)
		var z := r.randfn(0, 0.3)
		var lean := r.randfn(0, 0.06)
		var thick := r.randf_range(0.05, 0.09)
		J.beam(tm, Vector3(x + w * 0.5 - lean, high + 0.005 + thick * 0.5, z - l * 0.5), Vector3(x + w * 0.5 + lean, high + 0.005 + thick * 0.5, z + l * 0.5), w, thick, "timber_fresh" if r.randf() < 0.7 else "timber", seed_value + n + 50, {"arris": 0.012, "parts": 3})
		x += w + r.randf_range(0.1, 0.24)
		n += 1
	tm.add_shape(TownMesh.box_shape(Vector3(1.5, high + 0.1, 4.0)), Transform3D(Basis(), Vector3(0, (high + 0.1) * 0.5, 0)), "timber")
	chips(tm, Vector3(r.randfn(0, 0.3), 0, r.randf_range(-1.2, 1.2)), 0.75, 26, seed_value + 70)
	tm.pop()


## Offcuts, chips and curled shavings: thick in the middle, a few that flew.
static func chips(tm: TownMesh, at: Vector3, spread: float, many: int, seed_value: int) -> void:
	var r := J.dice(seed_value)
	for k in many:
		var p := at + Vector3(r.randfn(0, spread), 0.012, r.randfn(0, spread * 1.3))
		var a := r.randf() * TAU
		var d := Vector3(cos(a), 0, sin(a))
		if k % 7 == 0:
			var l := r.randf_range(0.14, 0.42)
			J.beam(tm, p + Vector3(0, 0.02, 0) - d * l * 0.5, p + Vector3(0, 0.02, 0) + d * l * 0.5, r.randf_range(0.07, 0.2), r.randf_range(0.04, 0.08), "timber_fresh", seed_value + k, {"arris": 0.008, "parts": 1})
		else:      # a shaving: a ribbon that rolls up as it leaves the blade
			var side := Vector3(-d.z, 0, d.x) * r.randf_range(0.012, 0.03)
			var l := r.randf_range(0.08, 0.2)
			var curl := r.randf_range(0.02, 0.05)
			var last := p
			for q in 4:
				var t := (q + 1) / 4.0
				var next := p + d * (l * t - curl * t * t) + Vector3(0, curl * 1.6 * t * t, 0)
				var up := (next - last).cross(side).normalized()
				up *= signf(up.y) if up.y != 0.0 else 1.0
				tm.quad(last - side, last + side, next + side, next - side, "timber_fresh", [], [up, up, up, up])
				tm.quad(last - side, last + side, next + side, next - side, "timber_fresh", [], [-up, -up, -up, -up])
				last = next


# ---------------------------------------------------------------- the scaffold

## Poles in two rows along z (x_out, x_in), lashed where they cross; floors at 1.9, 3.9 and 5.9 of loose planks one can
## walk on from z -14 to 14.
static func scaffold(tm: TownMesh, x_out: float, x_in: float, seed_value: int) -> void:
	var r := J.dice(seed_value)
	var posts := []
	for k in 8:
		var z := -13.9 + k * 3.97 + (r.randfn(0, 0.22) if k in [1, 2, 3, 4, 5, 6] else 0.0)
		posts.append(z)
		for x: float in [x_out, x_in]:
			var high := r.randf_range(6.9, 8.4) if x == x_out else r.randf_range(6.5, 7.3)
			var foot := Vector3(x + r.randfn(0, 0.05), -0.35, z)
			var head := Vector3(x + r.randfn(0, 0.07), high, z + r.randfn(0, 0.12))
			Kit.limb(tm, [foot, foot.lerp(head, 0.5) + Vector3(r.randfn(0, 0.03), 0, r.randfn(0, 0.05)), head], r.randf_range(0.085, 0.11), r.randf_range(0.05, 0.065), "timber_old", seed_value + k * 2 + (1 if x == x_out else 0), 8, 0.07, 0.15)
	for floor_ in 3:
		var y := 1.9 + floor_ * 2.0
		for k in 8:      # what the planks lie on, sticking out as far as it happened to be long
			var z: float = posts[k] + 0.11
			J.beam(tm, Vector3(x_out - r.randf_range(0.15, 0.6), y - 0.07, z), Vector3(x_in + r.randf_range(0.1, 0.35), y - 0.07 + r.randfn(0, 0.01), z + r.randfn(0, 0.05)), 0.11, 0.12, "timber_old", seed_value + 30 + floor_ * 8 + k, {"arris": 0.025, "parts": 3})
			for x: float in [x_out, x_in]:
				W._bound(tm, Vector3(x, y - 0.14, z - 0.11), 0.115, 3, "rope", 0.022)
		for x: float in [x_out, x_in]:      # long poles from post to post, two or three to the length
			var z := -14.5
			var n := 0
			while z < 13.0:
				var to := minf(z + r.randf_range(8.5, 11.5), 14.6)
				if 14.6 - to < 3.0:
					to = 14.5
				var side := 0.12 if x == x_out else -0.12
				var h := y - 0.19 + 0.07 * (n % 2)
				Kit.limb(tm, [Vector3(x + side, h, z), Vector3(x + side, h - r.randf_range(0.0, 0.04), (z + to) * 0.5), Vector3(x + side, h, to)], 0.06, 0.045, "timber_old", seed_value + 60 + floor_ * 9 + n * 2 + int(x), 7, 0.06, 0.1)
				z = to - 0.7 if to < 14.4 else 99.0
				n += 1
		for lane in 3:      # the floor itself, plank over plank's end
			var x := lerpf(x_out, x_in, (lane + 0.5) / 3.0)
			var z := -14.2 - r.randf_range(0.0, 0.3)
			var n := 0
			while z < 13.6:
				var l := r.randf_range(4.2, 6.4)
				var to := minf(z + l, 14.2 + r.randf_range(0.0, 0.25))
				if 14.2 - to < 1.6:
					to = 14.2 + r.randf_range(0.0, 0.25)
				var lift := y + 0.035 + 0.028 * (n % 2)
				var shade := r.randf()
				J.beam(tm, Vector3(x + r.randfn(0, 0.02), lift, z), Vector3(x + r.randfn(0, 0.02), lift + 0.004, to), r.randf_range(0.5, 0.62), 0.055, "timber" if shade < 0.5 else ("timber_old" if shade < 0.8 else "timber_fresh"), seed_value + 90 + floor_ * 24 + lane * 8 + n, {"arris": 0.012, "parts": 4})
				z = to - 0.12
				n += 1
		tm.add_shape(TownMesh.box_shape(Vector3(absf(x_in - x_out), 0.16, 28.0)), Transform3D(Basis(), Vector3((x_in + x_out) * 0.5, y, 0)), "timber")
		for k in 7:      # a rope to hold on to, tighter here and slacker there
			Kit.rope(tm, Vector3(x_out - 0.1, y + 1.05 + r.randfn(0, 0.04), posts[k]), Vector3(x_out - 0.1, y + 1.05 + r.randfn(0, 0.04), posts[k + 1]), r.randf_range(0.04, 0.2), 0.02, "rope", 6)
	for e: Array in [[0, 2, 0.2, 5.6], [5, 3, 0.3, 5.9], [7, 6, 0.1, 3.9], [3, 4, 3.8, 7.0]]:      # and what keeps it from folding up
		var a := Vector3(x_out - 0.13, e[2], posts[e[0]])
		var b := Vector3(x_out - 0.13, e[3], posts[e[1]])
		Kit.limb(tm, [a, a.lerp(b, 0.5) + Vector3(0, -0.04, 0), b], 0.065, 0.045, "timber_old", seed_value + 180 + int(e[0]), 7, 0.07, 0.1)


# ---------------------------------------------------------------- barrels and crates

## Barrels put down where there was room: list of [x, z], those with a third number lie on their side.
static func casks(tm: TownMesh, at: Vector3, list: Array) -> void:
	for e: Array in list:
		F.barrel(tm, at + Vector3(e[0], 0, e[1]), e.size() < 3)


## Crates: list of [x, y, z, size, turn].
static func crates(tm: TownMesh, at: Vector3, list: Array) -> void:
	for e: Array in list:
		F.crate(tm, at + Vector3(e[0], e[1], e[2]), e[3], e[4])


# ---------------------------------------------------------------- sails out to dry

const LINE := [Vector3(14.4, 3.45, 17.0), Vector3(20.6, 3.3, 25.4)]      ## from post to post, across the wind that blows here
const SAG := 0.20

static func _line(t: float) -> Vector3:
	return (LINE[0] as Vector3).lerp(LINE[1], t) - Vector3(0, SAG * 4.0 * t * (1.0 - t), 0)


## The posts, their stays and the rope. What hangs on it: sails().
static func drying_line(tm: TownMesh, seed_value: int) -> void:
	var r := J.dice(seed_value)
	var way: Vector3 = ((LINE[1] - LINE[0]) * Vector3(1, 0, 1)).normalized()
	for k in 2:
		var on: Vector3 = LINE[k]
		var out := way * (-1.0 if k == 0 else 1.0)
		var foot := Vector3(on.x, -0.4, on.z)
		Kit.limb(tm, [foot, foot.lerp(on, 0.5) + out * 0.02, on + out * 0.10 + Vector3(0, r.randf_range(0.2, 0.35), 0)], 0.12, 0.075, "timber_old", seed_value + k, 10, 0.08, 0.2)
		W._bound(tm, on + out * 0.06 - Vector3(0, 0.05, 0), 0.095, 4, "rope", 0.022)
		for s: float in [-1.0, 1.0]:      # stays, each to its peg
			var peg := foot + Vector3(0, 0.42, 0) + (out * r.randf_range(1.3, 1.8) + out.cross(Vector3.UP) * s * r.randf_range(0.8, 1.2))
			Kit.rope(tm, on + out * 0.06, peg + Vector3(0, 0.12, 0), 0.03, 0.013, "rope", 4)
			J.beam(tm, peg - out * 0.03 - Vector3(0, 0.2, 0), peg + out * 0.05 + Vector3(0, 0.2, 0), 0.05, 0.05, "timber_old", seed_value + 7 + k * 2 + int(s), {"arris": 0.01, "parts": 1})
	tm.tube(range(17).map(func(q: int) -> Vector3: return _line(q / 16.0)), range(17).map(func(_q: int) -> float: return 0.02), "rope", 6)


## The sails: each cut and sewn differently, laced to the rope through eyes along its head. In a mesh of their own,
## for the wind is in their material (market_cloth.gdshader, `billow`).
static func sails(tm: TownMesh, seed_value: int) -> void:
	var r := J.dice(seed_value)
	var span: float = (LINE[0] as Vector3).distance_to(LINE[1])
	var at := 0.45
	# width, drop, dye, weave, how much narrower at the foot (a jib runs out to a point)
	for e: Array in [[1.75, 2.35, "cloth_cream", 0, 0.05], [1.25, 1.65, "cloth_rust", 0, 0.0], [2.15, 2.5, "cloth_oat", 1, 0.72], [1.45, 2.05, "cloth_slate", 0, -0.08], [1.75, 2.45, "cloth_oat", 0, 0.12]]:
		var wide: float = e[0]
		var drop: float = e[1]
		var from := at
		var eyes := maxi(roundi(wide / 0.36), 3)
		var k := int(at * 7.0)
		var slack := r.randf_range(0.02, 0.05)
		var way: Vector3 = ((LINE[1] - LINE[0]) * Vector3(1, 0, 1)).normalized()
		var off := way.cross(Vector3.UP)
		var fold := r.randf() * TAU
		var place := func(u: float, v: float) -> Vector3:
			var w := lerpf(u, u * (1.0 - float(e[4])), v)
			var p := _line((from + w * wide) / span)
			var low := absf(sin(u * eyes * PI)) * slack * (1.0 - v)
			var hem := 0.05 * sin(u * 5.0 + fold) * v      # cut by eye
			return p + Vector3(0, -0.075 - low - v * drop + hem, 0) + off * (0.035 * sin(u * wide * 6.5 + fold) * (0.25 + 0.75 * v) + 0.02 * sin(u * wide * 13.0 + fold * 2.0) * (1.0 - v))
		J.cloth(tm, maxi(roundi(wide / 0.15), 8), 16, e[2], e[3], Vector2(wide, drop), place, "lrtb", 16.0 * (k + 2) + r.randf_range(1.0, 9.0))
		for q in eyes + 1:
			var u := clampf(float(q) / eyes, 0.025, 0.975)
			var eye: Vector3 = place.call(u, 0.018)
			var on := _line((from + u * wide) / span)
			var a := way * r.randfn(0.0, 0.012)
			tm.tube([eye + off * 0.008, on + off * 0.024 + a, on + Vector3(0, 0.025, 0) + a, on - off * 0.024 + a, eye - off * 0.008], [0.006, 0.006, 0.006, 0.006, 0.006], "rope", 4, true)
		at += wide + r.randf_range(0.1, 0.34)


static var _airy: ShaderMaterial

## Hangs sails() under `root`, whose way to the TownMesh's frame is `at`.
static func hang(root: Node3D, at: Transform3D, seed_value: int) -> void:
	var tm := TownMesh.new()
	tm.push(at)
	sails(tm, seed_value)
	tm.pop()
	if _airy == null:
		_airy = (TownMats.get_mat("canvas") as ShaderMaterial).duplicate()
		_airy.set_shader_parameter("billow", 1.35)
		_airy.set_shader_parameter("through", 1.0)      # or every ripple that turns from the sun goes black
		_airy.set_shader_parameter("fresh", 0.45)      # washed: fainter stains
	_airy.set_shader_parameter("billow_line", (at.basis * (((LINE[1] - LINE[0]) as Vector3) * Vector3(1, 0, 1))).normalized())
	var mi := tm.commit(root, "Sails")
	mi.extra_cull_margin = 2.0
	mi.visibility_range_end = 260.0
	for i in mi.mesh.get_surface_count():
		if mi.get_active_material(i) == TownMats.get_mat("canvas"):
			mi.set_surface_override_material(i, _airy)
