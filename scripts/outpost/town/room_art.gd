@tool
extends RefCounted
## What people painted, hung and built into their rooms, so that no two houses
## feel like the same box: a frieze under the ceiling that tells the trade
## (wheat in the bakery, hops in the tavern, arrows at the fletcher's), a
## coloured dado with a hand-drawn line, five kinds of curtain, six kinds of
## shop counter and four hearths. Called by RoomFittings and TownFurniture.
##
## All paint is ordinary geometry in the one "wares" surface, 3 mm off the wall:
## a room's worth of it is part of a draw that is there anyway.

const J := preload("res://scripts/outpost/town/joinery.gd")
const PAINT_Z := 0.0125
const PERIOD := 0.72      # one repeat of a frieze, metres


## Trade of a house, finer than its kind: every shop has its own.
static func trade(spec: Dictionary) -> String:
	var id := String(spec.get("name", ""))
	for key: String in ["Bakery", "Scribe", "Fletcher", "Bait", "Inn", "Tavern"]:
		if id.contains(key):
			return key.to_lower()
	return String(spec.get("kind", "home"))


# ---------------------------------------------------------------- the brush

## A stroke along pts (wall plane), its width given at start, middle and end.
static func stroke(t: TownMesh, pts: Array, w: Vector3, mat: String, z := PAINT_Z) -> void:
	var n := pts.size()
	if mat.begins_with("fresco") and z == PAINT_Z:
		w *= 1.6      # read from across the room
	var left := []
	var right := []
	for i in n:
		var d: Vector2 = ((pts[mini(i + 1, n - 1)] as Vector2) - pts[maxi(i - 1, 0)]).normalized()
		var v := float(i) / (n - 1)
		var r := (lerpf(w.x, w.y, v * 2.0) if v < 0.5 else lerpf(w.y, w.z, v * 2.0 - 1.0)) * 0.5
		var o := Vector2(-d.y, d.x) * r
		left.append(Vector3(pts[i].x + o.x, pts[i].y + o.y, z))
		right.append(Vector3(pts[i].x - o.x, pts[i].y - o.y, z))
	var back := [Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK]
	for i in n - 1:
		t.quad(right[i], right[i + 1], left[i + 1], left[i], mat, [], back)


static func curve(a: Vector2, b: Vector2, c: Vector2, d: Vector2, n := 8) -> Array:
	var out := []
	for i in n + 1:
		out.append(a.bezier_interpolate(b, c, d, float(i) / n))
	return out


static func leaf(t: TownMesh, at: Vector2, dir: Vector2, l: float, w: float, mat: String, z := PAINT_Z) -> void:
	var side := Vector2(-dir.y, dir.x)
	stroke(t, curve(at, at + dir * l * 0.3 + side * l * 0.10, at + dir * l * 0.7 + side * l * 0.10, at + dir * l, 4), Vector3(w * 0.2, w, 0.0), mat, z)


static func dot(t: TownMesh, at: Vector2, r: float, mat: String, z := PAINT_Z, sides := 8) -> void:
	for i in sides:
		var a := TAU * i / sides + at.x * 9.0
		var b := TAU * (i + 1) / sides + at.x * 9.0
		t.tri(Vector3(at.x, at.y, z), Vector3(at.x + cos(a) * r, at.y + sin(a) * r, z), Vector3(at.x + cos(b) * r, at.y + sin(b) * r, z), mat, [], [Vector3.BACK, Vector3.BACK, Vector3.BACK])


# ---------------------------------------------------------------- friezes

## One repeat, x 0..PERIOD, y about 0. k tells the repeats apart.
static func _motif(t: TownMesh, kind: String, k: int) -> void:
	var r := J.dice(400 + k * 7)
	var up := 1.0 if k % 2 == 0 else -1.0
	var P := PERIOD
	match kind:
		"bakery":      # ears of wheat, bowing one to the next, a loaf between
			for e in 2:
				var x := P * (0.12 + 0.5 * e)
				var tip := Vector2(x + 0.17 + r.randf_range(-0.02, 0.02), 0.075)
				var stem := curve(Vector2(x - 0.06, -0.10), Vector2(x, -0.03), Vector2(x + 0.05, 0.06), tip, 9)
				stroke(t, stem, Vector3(0.006, 0.005, 0.003), "fresco_ochre")
				for i in range(4, 10):
					var q: Vector2 = stem[i]
					var d: Vector2 = (tip - stem[maxi(i - 1, 0)]).normalized() if i < 9 else Vector2(0.8, 0.6)
					for sx: float in [-1.0, 1.0]:
						leaf(t, q, d.rotated(sx * 0.55), 0.042, 0.015, "fresco_ochre")
						stroke(t, [q + d.rotated(sx * 0.5) * 0.04, q + d.rotated(sx * 0.35) * 0.085], Vector3(0.0025, 0.002, 0.001), "fresco_ochre")
			dot(t, Vector2(P * 0.55, -0.075), 0.013, "fresco_red")
			for i in 3:
				dot(t, Vector2(P * 0.05 + i * 0.022, -0.09 + 0.008 * (i % 2)), 0.0075, "fresco_red")
		"tavern":      # a hop bine
			_bine(t, up, "fresco_green")
			for e in 3:
				var c := Vector2(P * (0.2 + 0.3 * e), up * (-0.055 if e % 2 else 0.055))
				for i in 4:
					for j in 4 - i:
						leaf(t, c + Vector2((j - (3 - i) * 0.5) * 0.017, -i * 0.014), Vector2(0, -1), 0.024, 0.019, "fresco_ochre" if (i + j) % 2 else "fresco_green", PAINT_Z + 0.0006 * i)
		"scribe":      # one line of a pen that never leaves the wall
			for e in 2:
				var x := P * 0.5 * e
				var loop := []
				for i in 25:
					var v := i / 24.0
					loop.append(Vector2(x + v * P * 0.5 + 0.075 * sin(v * TAU), up * (0.075 * cos(v * TAU) - 0.01) * (0.8 + 0.2 * e)))
				stroke(t, loop, Vector3(0.003, 0.014, 0.003), "fresco_blue" if e == 0 else "fresco_red")
			dot(t, Vector2(P * 0.25, 0.0), 0.011, "fresco_ochre")
			dot(t, Vector2(P * 0.75, 0.0), 0.011, "fresco_ochre")
			for sx: float in [-1.0, 1.0]:
				leaf(t, Vector2(P * 0.5, 0.055 * sx), Vector2(1, sx * 0.5).normalized(), 0.075, 0.018, "fresco_black")
		"fletcher":      # arrows flown through oak leaves
			var y := r.randf_range(-0.02, 0.02)
			stroke(t, [Vector2(0.05, y - 0.02), Vector2(P * 0.45, y), Vector2(P * 0.82, y + 0.02)], Vector3(0.006, 0.006, 0.006), "fresco_black")
			var d := Vector2(1, 0.055).normalized()
			leaf(t, Vector2(P * 0.80, y + 0.019), d, 0.065, 0.034, "fresco_black")
			for i in 5:
				for sx: float in [-1.0, 1.0]:
					stroke(t, [Vector2(0.055 + i * 0.017, y - 0.02), Vector2(0.03 + i * 0.017, y - 0.02 + sx * 0.03)], Vector3(0.01, 0.009, 0.004), "fresco_red" if i % 4 else "fresco_ochre")
			for e in 2:
				var c := Vector2(P * (0.36 + 0.3 * e), y)
				var sy := 1.0 if (e + k) % 2 else -1.0
				var stem := curve(c, c + Vector2(0.02, sy * 0.03), c + Vector2(0.03, sy * 0.07), c + Vector2(0.075, sy * 0.105), 5)
				stroke(t, stem, Vector3(0.005, 0.004, 0.003), "fresco_green")
				for i in range(1, 6):
					for sx: float in [-1.0, 1.0]:
						leaf(t, stem[i], (Vector2(0.35, sy)).normalized().rotated(sx * 0.95), 0.032 + 0.006 * (i % 2), 0.024, "fresco_green")
				dot(t, c + Vector2(-0.02, -sy * 0.03), 0.012, "fresco_ochre")
		"inn":      # suns, moons and the long road between them
			var c := Vector2(P * 0.25, 0.0)
			dot(t, c, 0.045, "fresco_ochre", PAINT_Z, 14)
			for i in 12:
				var a := TAU * i / 12.0 + 0.1
				leaf(t, c + Vector2.from_angle(a) * 0.052, Vector2.from_angle(a + (0.25 if i % 2 else 0.0)), 0.05 if i % 2 else 0.034, 0.016, "fresco_red" if i % 2 else "fresco_ochre")
			stroke(t, curve(c + Vector2(-0.022, -0.012), c + Vector2(-0.008, -0.03), c + Vector2(0.008, -0.03), c + Vector2(0.022, -0.012), 5), Vector3(0.002, 0.005, 0.002), "fresco_red", PAINT_Z + 0.001)
			for sx: float in [-1.0, 1.0]:
				dot(t, c + Vector2(sx * 0.016, 0.012), 0.0045, "fresco_black", PAINT_Z + 0.001, 6)
			var m := Vector2(P * 0.75, 0.0)
			stroke(t, curve(m + Vector2(0.02, 0.055), m + Vector2(-0.065, 0.045), m + Vector2(-0.065, -0.045), m + Vector2(0.02, -0.055), 10), Vector3(0.002, 0.034, 0.002), "fresco_blue")
			for i in 4:
				var a := i * 1.9 + k
				dot(t, m + Vector2(0.03, 0) + Vector2(cos(a), sin(a)) * Vector2(0.035, 0.05), 0.006, "fresco_ochre", PAINT_Z, 5)
			for i in 5:
				stroke(t, [Vector2(P * 0.43 + i * 0.032, -0.035 + 0.018 * sin(i * 1.3 + k)), Vector2(P * 0.43 + i * 0.032 + 0.018, -0.033 + 0.018 * sin(i * 1.3 + 0.7 + k))], Vector3(0.006, 0.007, 0.004), "fresco_black")
		"exchange", "warden":      # three cords plaited
			for s in 3:
				var pts := []
				for i in 21:
					var x := P * i / 20.0
					pts.append(Vector2(x, 0.06 * sin(x / P * TAU * 2.0 + TAU * s / 3.0)))
				stroke(t, pts, Vector3(0.02, 0.02, 0.02), ["fresco_red", "fresco_ochre", "fresco_blue"][s] if kind == "exchange" else ["fresco_green", "fresco_black", "fresco_ochre"][s], PAINT_Z + 0.0006 * s)
			for e in 4:
				dot(t, Vector2(P * (e + 0.5) / 4.0, 0.095 * (1 if e % 2 else -1)), 0.008, "fresco_black")
		"home_birds":      # swallows over a hill line
			stroke(t, curve(Vector2(0, -0.06), Vector2(P * 0.3, 0.02), Vector2(P * 0.6, -0.13), Vector2(P, -0.06), 12), Vector3(0.007, 0.012, 0.007), "fresco_green")
			for e in 2:
				var c := Vector2(P * (0.24 + 0.46 * e) + r.randf_range(-0.04, 0.04), 0.03 + r.randf_range(-0.02, 0.035))
				var f := 1.0 if (e + k) % 3 else -1.0
				leaf(t, c + Vector2(-0.045 * f, -0.006), Vector2(f, 0.1), 0.085, 0.024, "fresco_blue")
				for sx: float in [-1.0, 1.0]:
					stroke(t, curve(c, c + Vector2(-0.01 * f, sx * 0.035), c + Vector2(-0.04 * f, sx * 0.05 + 0.02), c + Vector2(-0.095 * f, sx * 0.045 + 0.02), 5), Vector3(0.02, 0.014, 0.0), "fresco_blue")
					stroke(t, [c + Vector2(-0.04 * f, 0), c + Vector2(-0.09 * f, sx * 0.018 - 0.004)], Vector3(0.007, 0.005, 0.0), "fresco_blue")
				dot(t, c + Vector2(0.026 * f, -0.004), 0.007, "fresco_red", PAINT_Z + 0.001, 6)
		"home_tulips":      # a row of flowers, no two the same height
			for e in 3:
				var x := P * (e + 0.5) / 3.0 + r.randf_range(-0.02, 0.02)
				var high := r.randf_range(0.02, 0.055)
				stroke(t, curve(Vector2(x, -0.105), Vector2(x + 0.012, -0.05), Vector2(x - 0.012, 0.0), Vector2(x, high), 5), Vector3(0.005, 0.005, 0.004), "fresco_green")
				for sx: float in [-1.0, 1.0]:
					leaf(t, Vector2(x, -0.095), Vector2(sx * 0.55, 1.0).normalized(), 0.11, 0.022, "fresco_green")
					leaf(t, Vector2(x, high - 0.012), Vector2(sx * 0.42, 1.0).normalized(), 0.068, 0.03, ["fresco_red", "fresco_ochre", "fresco_blue"][(e + k) % 3])
				leaf(t, Vector2(x, high - 0.012), Vector2(0, 1), 0.06, 0.03, ["fresco_ochre", "fresco_red", "fresco_ochre"][(e + k) % 3], PAINT_Z + 0.0008)
			for e in 3:
				dot(t, Vector2(P * e / 3.0 + 0.01, -0.03 + 0.02 * (e % 2)), 0.007, "fresco_ochre", PAINT_Z, 6)
		"home_waves":      # a running wave, for people from the river
			for e in 3:
				var x := P * e / 3.0
				var w := P / 3.0
				stroke(t, curve(Vector2(x, -0.07), Vector2(x + w * 0.45, -0.07), Vector2(x + w * 0.5, 0.075), Vector2(x + w * 0.88, 0.06), 9), Vector3(0.008, 0.018, 0.012), "fresco_blue")
				stroke(t, curve(Vector2(x + w * 0.88, 0.06), Vector2(x + w * 1.22, 0.045), Vector2(x + w * 1.08, -0.035), Vector2(x + w * 0.86, 0.0), 8), Vector3(0.012, 0.009, 0.004), "fresco_blue")
				dot(t, Vector2(x + w * 0.35, 0.05), 0.008, "fresco_red", PAINT_Z, 6)
		_:      # briar: a winding stem, leaves and dog roses
			_bine(t, up, "fresco_green")
			for e in 2:
				var c := Vector2(P * (0.25 + 0.5 * e), up * (0.055 if e == 0 else -0.055))
				for i in 5:
					var a := TAU * i / 5.0 + e
					leaf(t, c, Vector2.from_angle(a), 0.034, 0.028, "fresco_red")
				dot(t, c, 0.010, "fresco_ochre", PAINT_Z + 0.001, 7)


## A stem that winds through one repeat and joins the next, with side shoots.
static func _bine(t: TownMesh, up: float, mat: String) -> void:
	var stem := []
	for i in 17:
		var v := i / 16.0
		stem.append(Vector2(v * PERIOD, up * 0.045 * sin(v * TAU)))
	stroke(t, stem, Vector3(0.007, 0.010, 0.007), mat)
	for i in [2, 4, 6, 10, 12, 14]:
		var q: Vector2 = stem[i]
		var side := -signf(q.y) if absf(q.y) > 0.02 else (1.0 if i % 4 == 0 else -1.0)
		var d := Vector2(0.65, side).normalized()
		stroke(t, curve(q, q + d * 0.02, q + d * 0.035, q + d * 0.05 + Vector2(0.012, 0), 4), Vector3(0.004, 0.003, 0.002), mat)
		leaf(t, q + d * 0.045, d.rotated(0.4 * side), 0.055, 0.026, mat)
		leaf(t, q + d * 0.02, d.rotated(-0.7 * side), 0.040, 0.020, mat)


## The painted band of a room, laid along one wall in the wall's own frame.
static func frieze(tm: TownMesh, x0: float, x1: float, y: float, spec: Dictionary, seed_value: int) -> void:
	var what := trade(spec)
	if what == "home":
		what = ["home_birds", "home_tulips", "home_waves", "briar"][absi(hash(String(spec.get("name", "")) + "brush")) % 4]
	elif what == "shop":
		what = "briar"
	var n := maxi(1, roundi((x1 - x0) / PERIOD))
	var s := (x1 - x0) / (n * PERIOD)
	for k in n:
		var twin := (k + seed_value) % 4
		J.stamp(tm, "frieze/%s/%d" % [what, twin], Transform3D(Basis.from_scale(Vector3(s, 1, 1)), Vector3(x0 + k * PERIOD * s, y, 0)), 0, _motif.bind(what, twin))
	for line: Array in [[0.135, 0.010, "fresco_red"], [-0.135, 0.010, "fresco_red"], [-0.156, 0.004, "fresco_black"]]:
		var pts := []
		var steps := maxi(3, int((x1 - x0) / 0.5))
		for i in steps + 1:
			pts.append(Vector2(lerpf(x0, x1, float(i) / steps), y + line[0] + 0.004 * sin(i * 1.7 + seed_value + line[0] * 40.0)))
		stroke(tm, pts, Vector3(line[1], line[1] * 1.25, line[1]), line[2])


# ---------------------------------------------------------------- curtains

const STUFFS := ["fresh_orange", "fresh_green", "fresh_blue", "cloth_oat", "fresh_gold", "fresh_teal", "fresh_crimson"]

## One window's worth, in a frame whose +Z is the room and whose middle is the
## window's. style: 0 tied back, 1 short ones on rings, 2 one long one swept
## aside under a valance, 3 a blanket hooked up at one corner, 4 shutters.
## They all end a finger above the windowsill, which reaches further into the
## room than they hang; the short ones hang between the casings.
static func curtains(tm: TownMesh, ww: float, wh: float, house: int, n: int, blocked := 0.0) -> void:
	var style := house % 5
	var cloth: String = STUFFS[(house / 5) % STUFFS.size()]
	var weave: int = [5, 1, 0, 2, 5, 4][(house / 35) % 6]
	J.stamp(tm, "curtain/%d/%s/%d/%.2f/%d" % [style, cloth, weave, wh, int(blocked)], Transform3D.IDENTITY, n, _draw_curtains.bind(ww, wh, style, cloth, weave, blocked))


static func _pole(t: TownMesh, reach: float, y: float, z: float, blocked := 0.0) -> void:
	t.tube([Vector3(-reach if blocked >= 0.0 else -0.6, y - 0.004, z), Vector3(-reach * 0.3, y + 0.004, z + 0.003), Vector3(reach * 0.4, y - 0.003, z), Vector3(reach if blocked <= 0.0 else 0.6, y + 0.003, z)], [0.014, 0.0155, 0.0145, 0.013], "bark", 7)
	for sx: float in [-1.0, 1.0]:
		if sx == blocked:      # it ends in the partition
			continue
		J.turned(t, Vector3(sx * reach, y - 0.026, z), [Vector2(0, 0), Vector2(0.018, 0.008), Vector2(0.025, 0.026), Vector2(0.018, 0.044), Vector2(0, 0.052)], 8, "wood_dark")
		t.tube([Vector3(sx * (reach - 0.09), y - 0.05, 0.012), Vector3(sx * (reach - 0.09), y - 0.045, z * 0.7), Vector3(sx * (reach - 0.09), y - 0.018, z)], [0.008, 0.008, 0.006], "iron", 6)


static func _draw_curtains(t: TownMesh, ww: float, wh: float, style: int, cloth: String, weave: int, blocked: float) -> void:
	var top := wh * 0.5 + 0.22
	var foot := -wh * 0.5 + 0.016
	var reach := ww * 0.5 + 0.3
	match style:
		0:
			_pole(t, reach, top, 0.19, blocked)
			for sx: float in [-1.0, 1.0]:
				if sx == blocked:
					continue
				var low := foot + (0.012 if sx > 0.0 else 0.0)
				var at_v := 0.60 if sx > 0.0 else 0.66
				J.cloth(t, 18, 7, cloth, weave, Vector2(0.95, top - low), func(u: float, v: float) -> Vector3:
					var y := lerpf(top + 0.012, low, v)
					var tie := exp(-pow((v - at_v) / 0.17, 2.0))
					var wide := lerpf(0.36 + 0.05 * v, 0.11, tie)
					var a := (u if sx > 0.0 else 1.0 - u)
					var x := reach - 0.05 - a * wide
					var fold := sin(a * 21.0 + sin(v * 3.0 + sx) * 0.9) + 0.45 * sin(a * 47.0 + v * 2.0)
					return Vector3(sx * x, y - 0.05 * a * smoothstep(0.1, 0.5, v) * (1.0 - tie) - 0.012 * sin(a * PI * 5.0) * (1.0 - v) * (1.0 if v < 0.1 else 0.0), 0.19 + lerpf(0.017, 0.028, tie) * fold + 0.03 * tie))
				var ty := lerpf(top, low, at_v)
				t.tube([Vector3(sx * (reach - 0.03), ty + 0.06, 0.02), Vector3(sx * (reach - 0.03), ty + 0.02, 0.2), Vector3(sx * (reach - 0.10), ty - 0.004, 0.262), Vector3(sx * (reach - 0.175), ty + 0.014, 0.21), Vector3(sx * (reach - 0.17), ty + 0.03, 0.15)], [0.008, 0.0105, 0.0115, 0.0105, 0.008], "rope", 6)
				for k in 5:      # the tassel
					t.tube([Vector3(sx * (reach - 0.10), ty - 0.01, 0.268), Vector3(sx * (reach - 0.10) + (k - 2) * 0.005, ty - 0.06, 0.274), Vector3(sx * (reach - 0.10) + (k - 2) * 0.009, ty - 0.115, 0.268)], [0.006, 0.0045, 0.003], "rope", 4)
		1:      # half the window, so that light still comes in over it
			var y0 := 0.10
			var z0 := 0.084
			var end := ww * 0.5 + 0.01
			t.tube([Vector3(-end, y0, z0), Vector3(-end * 0.3, y0 + 0.003, z0), Vector3(end * 0.4, y0 - 0.002, z0), Vector3(end, y0, z0)], [0.0105, 0.0115, 0.011, 0.0105], "bark", 7)
			for sx: float in [-1.0, 1.0]:
				var w := ww * (0.46 if sx > 0.0 else 0.38)
				var x0 := ww * 0.5 - 0.012
				J.cloth(t, 18, 4, cloth, weave, Vector2(w * 1.7, y0 - foot), func(u: float, v: float) -> Vector3:
					var a := (u if sx > 0.0 else 1.0 - u)
					return Vector3(sx * (x0 - a * w), lerpf(y0 - 0.03, foot, v) - 0.012 * absf(sin(a * PI * 5.0)) * (1.0 - v), z0 + 0.004 + (0.011 + 0.008 * v) * sin(a * PI * 10.0 + v * 1.4) + 0.004 * sin(a * 9.0)))
				for k in 6:
					var x := sx * (x0 - (k + 0.02) / 5.0 * w)
					var ring := []
					for i in 9:
						ring.append(Vector3(x, y0 + sin(TAU * i / 8.0) * 0.022 - 0.006, z0 + cos(TAU * i / 8.0) * 0.022))
					t.tube(ring, [0.003, 0.003, 0.003, 0.003, 0.003, 0.003, 0.003, 0.003, 0.003], "brass", 5)
		2:      # one long one swept aside, a scalloped valance over it
			_pole(t, reach, top, 0.17)
			J.cloth(t, 30, 8, cloth, weave, Vector2(1.5, top - foot), func(u: float, v: float) -> Vector3:
				var tie := exp(-pow((v - 0.7) / 0.22, 2.0))
				var wide := lerpf(ww + 0.42, 0.16, smoothstep(0.0, 0.7, v) * 0.75 + tie * 0.25)
				if v > 0.7:
					wide = lerpf(0.16, 0.34, smoothstep(0.7, 1.0, v))
				var x := -reach + 0.06 + u * wide
				return Vector3(x, lerpf(top, foot, v) - 0.10 * u * sin(v * PI) * (1.0 - smoothstep(0.6, 1.0, v)), 0.175 + 0.018 * sin(u * 30.0 + v * 2.0) + 0.02 * sin(u * 11.0) * v))
			J.cloth(t, 36, 3, "cloth_oat" if cloth != "cloth_oat" else "cloth_rust", 0, Vector2(1.7, 0.24), func(u: float, v: float) -> Vector3:
				var x := lerpf(-reach + 0.03, reach - 0.03, u)
				var scallop := 0.17 + 0.055 * absf(sin(u * PI * 5.0))
				return Vector3(x, top + 0.02 - v * scallop, 0.205 + 0.012 * sin(u * PI * 20.0) * (0.4 + v)), "b")
			t.tube([Vector3(-reach - 0.01, lerpf(top, foot, 0.7) + 0.05, 0.02), Vector3(-reach + 0.02, lerpf(top, foot, 0.7), 0.21), Vector3(-reach + 0.13, lerpf(top, foot, 0.7) - 0.02, 0.24), Vector3(-reach + 0.24, lerpf(top, foot, 0.7) + 0.01, 0.19)], [0.009, 0.0105, 0.011, 0.008], "rope", 6)
		3:      # a blanket on nails, one corner hooked out of the way
			for k in 5:
				t.blob(Vector3(lerpf(-ww * 0.5 - 0.12, ww * 0.5 + 0.12, k / 4.0), top - 0.02 - 0.02 * (k % 2), 0.075), Vector3(0.012, 0.012, 0.012), "iron", 7, 4)
			J.cloth(t, 18, 12, cloth, weave if weave != 0 else 4, Vector2(ww + 0.3, top - foot), func(u: float, v: float) -> Vector3:
				# the free corner is drawn up toward the left-hand nail
				var x := lerpf(-ww * 0.5 - 0.14, ww * 0.5 + 0.14, u)
				var y := lerpf(top - 0.01, foot, v)
				var sag := 0.03 * absf(sin(u * PI * 4.0)) * (1.0 - v)
				var pull := smoothstep(0.0, 1.0, u) * smoothstep(0.12, 1.0, v)
				var to := Vector3(-ww * 0.5 - 0.02, -0.12, 0.22)
				var p := Vector3(x, y - sag, 0.125 + 0.016 * sin(u * 16.0 + v * 5.0))
				p = p.lerp(to, pull * 0.88)
				p.z += 0.05 * sin((u - v) * 14.0) * pull * (1.0 - pull) * 2.0 + 0.06 * pull * (1.0 - pull)
				p.z = maxf(p.z, 0.128)      # clear of the casing
				return p, "lrtb")
			t.tube([Vector3(-ww * 0.5 - 0.06, -0.07, 0.03), Vector3(-ww * 0.5 - 0.05, -0.09, 0.2), Vector3(-ww * 0.5 + 0.0, -0.12, 0.27), Vector3(-ww * 0.5 + 0.03, -0.08, 0.25)], [0.007, 0.008, 0.008, 0.004], "iron", 6)
		4:      # painted boards folded back against the wall
			var paint: String = {"cloth_moss": "paint_green", "cloth_slate": "paint_blue", "cloth_rust": "paint_red", "cloth_wine": "paint_red", "cloth_gold": "paint_ochre"}.get(cloth, "paint_cream")
			var trim := "paint_cream" if paint != "paint_cream" else "paint_red"
			for sx: float in [-1.0, 1.0]:
				t.push(Transform3D(Basis(Vector3.UP, sx * -0.16), Vector3(sx * (ww * 0.5 + 0.11), 0, 0.09)))
				var w := minf(ww * 0.5, 0.42)
				for k in 3:
					J.plank(t, Vector3(sx * w * (k + 0.5) / 3.0, 0, 0.012), Vector3(w / 3.0 - 0.004, wh + 0.06 - 0.008 * (k % 2), 0.024), paint, 80 + k, {"arris": 0.005})
				for y: float in [-0.34, 0.34]:
					J.plank(t, Vector3(sx * w * 0.5, y * wh, 0.032), Vector3(w * 0.94, 0.07, 0.018), paint, 84, {"arris": 0.006})
					t.tube([Vector3(0, y * wh, 0.03), Vector3(sx * w * 0.5, y * wh, 0.045), Vector3(sx * w * 0.62, y * wh + 0.02, 0.046)], [0.009, 0.007, 0.003], "iron", 6)
				# a folk flower on each
				var o := Vector2(sx * w * 0.5, 0.0)
				for i in 6:
					leaf(t, o + Vector2(0, 0.02), Vector2.from_angle(TAU * i / 6.0 + 0.5), 0.07, 0.034, trim, 0.0265)
				dot(t, o + Vector2(0, 0.02), 0.018, "paint_ochre", 0.028)
				stroke(t, curve(o + Vector2(0, -0.03), o + Vector2(0.02, -0.09), o + Vector2(-0.02, -0.13), o + Vector2(0, -0.19), 5), Vector3(0.006, 0.008, 0.003), trim, 0.0265)
				for e: float in [-1.0, 1.0]:
					leaf(t, o + Vector2(0, -0.10), Vector2(e, 0.7).normalized(), 0.07, 0.022, trim, 0.0265)
				t.pop()


# ---------------------------------------------------------------- shop counters

## Front and ends of a counter length metres long, 1.03 high, 0.7 deep, facing
## +Z; its boards for the keeper's shelf too. Returns nothing of the top.
const COUNTERS := {"bakery": 0, "scribe": 1, "fletcher": 2, "tavern": 3, "inn": 3, "smithy": 4, "armory": 4, "stash": 4, "warden": 2, "exchange": 1, "home": 0, "shop": 5, "bait": 5}


static func counter(t: TownMesh, length: float, style: int) -> void:
	var hl := length * 0.5
	var shelf := func() -> void:
		J.plank(t, Vector3(0, 0.5, -0.06), Vector3(length - 0.16, 0.035, 0.5), "wood", 46)
		J.plank(t, Vector3(0, 0.12, -0.06), Vector3(length - 0.16, 0.035, 0.5), "wood_dark", 47)
		for sx: float in [-1.0, 1.0]:
			J.plank(t, Vector3(sx * (hl - 0.06), 0.52, -0.29), Vector3(0.09, 1.02, 0.08), "wood_dark", 48 + int(sx))
	match style:
		0:      # the baker's: a trough of clay on river stones, tiles let into the front
			var r := J.dice(91)
			for row in 5:
				var y := 0.06 + row * 0.115
				var x := -hl
				while x < hl - 0.04:
					var w := minf(r.randf_range(0.10, 0.32), hl - x)
					t.push(Transform3D(Basis(Vector3.BACK, r.randf_range(-0.2, 0.2)), Vector3(x + w * 0.5, y + r.randf_range(-0.012, 0.012), 0.26)))
					t.blob(Vector3.ZERO, Vector3(w * 0.54, 0.068 * r.randf_range(0.95, 1.2), 0.095), ["river_stone", "boulder", "slab_stone"][r.randi() % 3], 10, 6)
					t.pop()
					x += w
			t.box(Vector3(0, 0.3, 0.2), Vector3(length - 0.03, 0.6, 0.14), "ancient_bed", Vector3.ZERO, false)
			J.plank(t, Vector3(0, 0.80, 0.23), Vector3(length, 0.42, 0.2), "limewash", 5, {"arris": 0.03, "rough": 0.012})
			var tiles := roundi(length / 0.24)
			for k in tiles:
				var c := Vector2(-hl + (k + 0.5) * length / tiles, 0.80)
				var glaze: String = ["paint_blue", "paint_green", "paint_cream", "paint_ochre"][(k * 3 + k / 3) % 4]
				J.plank(t, Vector3(c.x, c.y, 0.335), Vector3(0.185, 0.185, 0.02), glaze, 60 + k, {"arris": 0.007})
				var ink := "paint_cream" if glaze != "paint_cream" else "paint_blue"
				match k % 3:
					0:
						for i in 4:
							leaf(t, c, Vector2.from_angle(TAU * i / 4.0 + PI / 4), 0.085, 0.036, ink, 0.3465)
					1:
						for i in 3:
							stroke(t, curve(c + Vector2(-0.07, -0.045 + i * 0.045), c + Vector2(-0.02, 0.0 + i * 0.045), c + Vector2(0.02, -0.09 + i * 0.045), c + Vector2(0.07, -0.045 + i * 0.045), 6), Vector3(0.006, 0.012, 0.006), ink, 0.3465)
					2:
						leaf(t, c + Vector2(0, -0.075), Vector2(0, 1), 0.15, 0.02, ink, 0.3465)
						for i in 3:
							for sx: float in [-1.0, 1.0]:
								leaf(t, c + Vector2(0, -0.035 + i * 0.032), Vector2(sx * 0.7, 0.7), 0.04, 0.016, ink, 0.3465)
			for sx: float in [-1.0, 1.0]:
				t.box(Vector3(sx * (hl - 0.04), 0.52, -0.04), Vector3(0.07, 1.0, 0.44), "limewash", Vector3.ZERO, false)
			shelf.call()
		1:      # the scribe's: little drawers, every one lettered by its pull
			var cols := roundi(length / 0.30)
			var w := (length - 0.1) / cols
			t.box(Vector3(0, 0.55, 0.27), Vector3(length - 0.02, 0.92, 0.08), "wood_dark", Vector3.ZERO, false)
			for row in 4:
				var high: float = [0.27, 0.22, 0.18, 0.15][row]
				var y: float = [0.25, 0.505, 0.715, 0.89][row]
				for k in cols:
					var out := 0.03 if (row * 5 + k * 3) % 11 == 4 else 0.0
					var c := Vector3(-hl + 0.05 + (k + 0.5) * w, y, 0.318 + out)
					J.plank(t, c, Vector3(w - 0.018, high - 0.018, 0.024 + out), "wood", 70 + row * 7 + k, {"arris": 0.007})
					t.box(c + Vector3(0, 0.0, 0.0165 + out * 0.5), Vector3(0.075, 0.034, 0.003), "parchment", Vector3(0, 0, 3.0 * sin(k * 5.0 + row)), false)
					stroke(t, [Vector2(c.x - 0.025, c.y + 0.004), Vector2(c.x, c.y - 0.002), Vector2(c.x + 0.024, c.y + 0.005)], Vector3(0.002, 0.005, 0.002), "ink", c.z + 0.0195 + out * 0.5)
					t.tube([c + Vector3(-0.022, -0.036, 0.012 + out * 0.5), c + Vector3(-0.018, -0.044, 0.032 + out * 0.5), c + Vector3(0.018, -0.044, 0.032 + out * 0.5), c + Vector3(0.022, -0.036, 0.012 + out * 0.5)], [0.004, 0.0045, 0.0045, 0.004], "brass", 6)
			J.plank(t, Vector3(0, 0.06, 0.3), Vector3(length + 0.03, 0.12, 0.1), "wood_dark", 3, {"arris": 0.02})
			J.plank(t, Vector3(0, 1.0, 0.3), Vector3(length + 0.02, 0.06, 0.11), "wood_dark", 4, {"arris": 0.015})
			for sx: float in [-1.0, 1.0]:
				J.plank(t, Vector3(sx * (hl - 0.02), 0.52, 0.0), Vector3(0.045, 1.02, 0.6), "wood_dark", 5 + int(sx), {"arris": 0.012})
			shelf.call()
		2:      # the fletcher's: hazel rods woven between ash posts
			var posts := roundi(length / 0.62)
			for k in posts + 1:
				var x := -hl + 0.04 + (length - 0.08) * k / posts
				t.tube([Vector3(x, 0, 0.29), Vector3(x + 0.008, 0.5, 0.3), Vector3(x - 0.004, 1.03, 0.29)], [0.047, 0.041, 0.043], "bark", 9)
			t.box(Vector3(0, 0.52, 0.225), Vector3(length - 0.06, 1.0, 0.02), "wood_dark", Vector3.ZERO, false)
			for row in 30:
				var y := 0.085 + row * 0.0305
				var pts := []
				var rad := []
				for i in posts * 6 + 1:
					var x := -hl + 0.02 + (length - 0.04) * i / (posts * 6.0)
					var over := cos(PI * i / 6.0) * (1.0 if row % 2 else -1.0)
					pts.append(Vector3(x, y + 0.004 * sin(i * 1.3 + row * 2.1), 0.296 + over * 0.046))
					rad.append(0.0185 + 0.003 * sin(i * 0.9 + row))
				t.tube(pts, rad, "bark" if row % 5 else "wood", 6)
			for sx: float in [-1.0, 1.0]:
				t.tube([Vector3(sx * (hl - 0.04), 0, -0.28), Vector3(sx * (hl - 0.04), 1.03, -0.28)], [0.046, 0.042], "bark", 9)
				for k in 4:
					t.tube([Vector3(sx * (hl - 0.04), 0.16 + k * 0.25, -0.33), Vector3(sx * (hl - 0.03), 0.17 + k * 0.25, 0.33)], [0.024, 0.021], "bark", 7)
			shelf.call()
		3:      # the bar: coopered from old casks, hoops and all, a boot rail
			var casks := maxi(2, roundi(length / 0.78))
			var w := length / casks
			for k in casks:
				var cx := -hl + (k + 0.5) * w
				var staves := 9
				for i in staves:
					var a0 := PI * i / staves
					var a1 := PI * (i + 1) / staves
					var rows := [[0.04, 0.80], [0.30, 0.93], [0.53, 0.97], [0.76, 0.93], [1.02, 0.80]]
					var o := J.SOLID + k * 7.3 + i * 1.9
					for j in 4:
						var at := func(a: float, q: Array, shrink: float) -> Vector3: return Vector3(cx + cos(a) * w * 0.5 * float(q[1]) * shrink, q[0], 0.16 + sin(a) * 0.21 * float(q[1]) * shrink)
						var am := (a0 + a1) * 0.5
						var nn := Vector3(cos(am) * 0.45, 0, sin(am)).normalized()
						t.quad(at.call(a1 - 0.012, rows[j], 1.0), at.call(a0 + 0.012, rows[j], 1.0), at.call(a0 + 0.012, rows[j + 1], 1.0), at.call(a1 - 0.012, rows[j + 1], 1.0), "wood" if (i + k) % 4 else "wood_dark",
							[Vector2(o + rows[j][0], 0), Vector2(o + rows[j][0], 0.12), Vector2(o + rows[j + 1][0], 0.12), Vector2(o + rows[j + 1][0], 0)], [nn, nn, nn, nn])
				for y: float in [0.13, 0.33, 0.73, 0.92]:
					var swell := 0.835 + 0.14 * sin((y - 0.04) / 0.98 * PI)
					var hoop := []
					for i in 13:
						var a := PI * i / 12.0
						hoop.append(Vector3(cx + cos(a) * w * 0.5 * swell, y, 0.16 + sin(a) * 0.21 * swell + 0.004))
					for i in 12:
						var h := Vector3(0, 0.018, 0)
						var nn := Vector3((hoop[i].x + hoop[i + 1].x) * 0.5 - cx, 0, 0.35).normalized()
						t.quad(hoop[i + 1] - h, hoop[i] - h, hoop[i] + h, hoop[i + 1] + h, "iron", [], [nn, nn, nn, nn])
			t.box(Vector3(0, 0.52, 0.12), Vector3(length - 0.04, 1.0, 0.06), "wood_dark", Vector3.ZERO, false)
			t.tube([Vector3(-hl + 0.02, 0.17, 0.5), Vector3(0, 0.165, 0.505), Vector3(hl - 0.02, 0.17, 0.5)], [0.021, 0.023, 0.021], "brass", 9)
			for k in casks + 1:
				var x := clampf(-hl + k * w, -hl + 0.08, hl - 0.08)
				t.tube([Vector3(x, 0.03, 0.34), Vector3(x, 0.09, 0.42), Vector3(x, 0.17, 0.5)], [0.015, 0.012, 0.014], "iron", 7)
			for sx: float in [-1.0, 1.0]:
				J.plank(t, Vector3(sx * (hl - 0.03), 0.52, -0.08), Vector3(0.05, 1.02, 0.5), "wood_dark", 7 + int(sx), {"arris": 0.012})
			shelf.call()
		4:      # smith and armourer: beams dogged together, iron corners, an ox hide of tools
			for k in 4:
				J.beam(t, Vector3(-hl, 0.14 + k * 0.245, 0.24), Vector3(hl, 0.14 + k * 0.245, 0.24), 0.19, 0.235, "wood_dark" if k % 2 else "wood", 30 + k, {"arris": 0.028, "rough": 0.01})
				for sx: float in [-1.0, 1.0]:
					J.beam(t, Vector3(sx * (hl - 0.09), 0.14 + k * 0.245, -0.33), Vector3(sx * (hl - 0.09), 0.14 + k * 0.245, 0.16), 0.17, 0.225, "wood", 36 + k + int(sx), {"arris": 0.028})
			for x: float in [-hl + 0.13, hl - 0.13, -length * 0.14, length * 0.17]:
				t.box(Vector3(x, 0.52, 0.343), Vector3(0.062, 1.0, 0.012), "iron", Vector3.ZERO, false)
				for k in 5:
					t.blob(Vector3(x, 0.1 + k * 0.21, 0.35), Vector3(0.014, 0.014, 0.009), "iron", 7, 4)
			for k in 3:
				var x := length * (0.02 + 0.04 * k)
				t.tube([Vector3(x - 0.05, 0.62 + k * 0.12, 0.35), Vector3(x - 0.045, 0.63 + k * 0.12, 0.40), Vector3(x + 0.045, 0.63 + k * 0.12, 0.40), Vector3(x + 0.05, 0.62 + k * 0.12, 0.35)], [0.008, 0.009, 0.009, 0.008], "iron", 6)
			shelf.call()
		_:      # a painted dower chest of a counter: panels under arches, folk flowers
			var bays := maxi(2, roundi(length / 0.82))
			var w := length / bays
			var ground: String = ["paint_green", "paint_blue", "paint_red"][int(length * 10.0) % 3]
			t.box(Vector3(0, 0.55, 0.26), Vector3(length - 0.02, 0.9, 0.06), ground, Vector3.ZERO, false)
			for k in bays:
				var c := Vector2(-hl + (k + 0.5) * w, 0.50)
				var arch := [Vector2(c.x - w * 0.36, 0.20)]
				for i in 9:
					arch.append(Vector2(c.x - cos(PI * i / 8.0) * w * 0.36, 0.66 + sin(PI * i / 8.0) * 0.17))
				arch.append(Vector2(c.x + w * 0.36, 0.20))
				stroke(t, arch, Vector3(0.022, 0.022, 0.022), "paint_ochre", 0.2915)
				stroke(t, curve(c + Vector2(0, -0.26), c + Vector2(0.03, -0.12), c + Vector2(-0.03, 0.02), c + Vector2(0, 0.14), 8), Vector3(0.014, 0.011, 0.007), "paint_cream", 0.2915)
				for i in 8:
					leaf(t, c + Vector2(0, 0.17), Vector2.from_angle(TAU * i / 8.0), 0.085, 0.042, "paint_red" if ground != "paint_red" else "paint_cream", 0.2922)
				dot(t, c + Vector2(0, 0.17), 0.027, "paint_ochre", 0.294)
				for e: float in [-1.0, 1.0]:
					for i in 3:
						var q := c + Vector2(0.0, -0.17 + i * 0.09)
						leaf(t, q, Vector2(e, 0.55 + 0.2 * i).normalized(), 0.17 - i * 0.03, 0.046, "paint_cream", 0.292)
					for i in 5:
						leaf(t, c + Vector2(e * w * 0.22, 0.02 + 0.05 * (k % 2)), Vector2.from_angle(TAU * i / 5.0 + 0.3), 0.04, 0.026, "paint_ochre", 0.293)
				for sx: float in [-0.5, 0.5]:
					J.turned(t, Vector3(c.x + sx * w, 0.13, 0.315), [Vector2(0.034, 0), Vector2(0.042, 0.03), Vector2(0.026, 0.06), Vector2(0.034, 0.14), Vector2(0.040, 0.32), Vector2(0.030, 0.55), Vector2(0.024, 0.7), Vector2(0.040, 0.74), Vector2(0.040, 0.82)], 10, "wood")
			J.plank(t, Vector3(0, 0.065, 0.3), Vector3(length + 0.04, 0.13, 0.12), "wood_dark", 3, {"arris": 0.022})
			J.plank(t, Vector3(0, 0.985, 0.3), Vector3(length + 0.03, 0.09, 0.12), "wood_dark", 4, {"arris": 0.018})
			for sx: float in [-1.0, 1.0]:
				J.plank(t, Vector3(sx * (hl - 0.02), 0.52, 0.0), Vector3(0.05, 1.02, 0.6), "wood_dark", 5 + int(sx), {"arris": 0.012})
			shelf.call()


## The top: one slab split from a great tree, its wavy edge left on in front.
static func counter_top(tm: TownMesh, length: float, n: int) -> void:
	var h := length * 0.5 + 0.09
	var line := PackedVector2Array()
	for i in 15:
		var x := lerpf(-h, h, i / 14.0)
		line.append(Vector2(x, -0.40 + 0.008 * sin(x * 2.0 + n)))
	line.append(Vector2(h + 0.012, 0.0))
	for i in 25:
		var x := lerpf(h, -h, i / 24.0)
		line.append(Vector2(x, 0.415 + 0.020 * sin(x * 3.1 + n) + 0.011 * sin(x * 8.7 + n * 2.0) - (0.03 if i == 0 or i == 24 else 0.0)))
	line.append(Vector2(-h - 0.01, 0.02))
	J.slab(tm, line, 1.035, 1.12, "wood", n, 0.016)
