extends RefCounted
## The gate over the climb: two battered piers built from the old city's stones, a steep shake roof on
## crooked timbers between them, a beast's head at each end of the ridge, and the hoist that has brought
## up everything the town could not grow. cliff_guard.gd puts it up, climb_gate.gd hangs the leaves.
## Frame: the middle of the threshold, +Z out over the drop. No class_name on purpose: preload it.

const Kit := preload("res://scripts/outpost/town/places/kit.gd")
const J := Kit.J
const Stones := Kit.Stones
const StreetArt := preload("res://scripts/outpost/town/street_art.gd")
const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const PIER := 2.46       # middle of a pier from the middle of the gate
const PLATE := 3.02      # height the roof's feet stand at
const RIDGE := 5.95
const EAVE := 3.45       # how far out the roof reaches
const DEEP := 1.55       # and forward and back


static func raise(tm: TownMesh, at: Vector3) -> void:
	tm.push_at(at)
	for sx: float in [-1.0, 1.0]:
		_pier(tm, sx)
	await Pace.rest("gatehouse: piers")
	_frame(tm)
	await Pace.rest("gatehouse: frame")
	_roof(tm)
	await Pace.rest("gatehouse: roof")
	_hoist(tm)
	tm.pop()


## Broad at the foot, leaning in as it rises; a niche with a light in it toward the town.
static func _pier(tm: TownMesh, sx: float) -> void:
	var r := J.dice(700 + int(sx))
	var y := -0.25
	var row := 0
	while y < PLATE - 0.42:
		var ch := r.randf_range(0.3, 0.46) if y > 0.2 else 0.5
		ch = minf(ch, PLATE - 0.4 - y)
		var niche := y > 1.1 and y < 1.85
		if niche:
			ch = 0.38
		elif y < 1.15 and y + ch > 0.95:
			ch = 1.15 - y      # so that the niche begins on a joint
		var t := clampf(y / PLATE, 0.0, 1.0)
		var w := lerpf(1.62, 1.34, t)
		var d := lerpf(1.72, 1.36, t)
		var inner := sx * (PIER - 0.79)      # the side toward the way through stays upright
		var x0 := inner
		var parts := 2 if row % 2 else 1
		for q in parts:
			for s in 2:
				var ww := w / parts
				var dd := d * (0.56 if (s + row) % 2 else 0.44)
				var zz := (-d * 0.5 + dd * 0.5) if s == 0 else (d * 0.5 - dd * 0.5)
				var x := x0 + sx * (ww * (q + 0.5))
				if niche and s == 0:
					if q == 0:
						for e: float in [-1.0, 1.0]:
							Stones.block(tm, Vector3(x0 + sx * w * 0.5 + e * (w * 0.25 + 0.135), y + ch * 0.5, -d * 0.24), Vector3(w * 0.5 - 0.27, ch - 0.012, d * 0.5), "ancient_cut", Vector3(0, r.randfn(0, 1.0), 0), 5, 0.05)
					continue
				Stones.block(tm, Vector3(x, y + ch * 0.5, zz), Vector3(ww - 0.014, ch - 0.012, dd - 0.012 + r.randf_range(0.0, 0.05)), "ancient_cut" if r.randf() < 0.75 else "stone_dark_cut",
					Vector3(r.randfn(0, 0.7), r.randfn(0, 1.0), r.randfn(0, 0.7)), 5, 0.055)
		y += ch
		row += 1
	# the niche: a back, a sill, two stones leaning together over it, a lamp that is never let out
	var c := Vector3(sx * (PIER - 0.05), 0, -0.44)
	tm.box(c + Vector3(0, 1.53, 0.3), Vector3(0.62, 0.8, 0.3), "ancient_cut", Vector3.ZERO, false)
	Stones.block(tm, c + Vector3(0, 1.17, -0.22), Vector3(0.84, 0.13, 0.7), "ancient_cut", Vector3(0, 1.5 * sx, 0), 5, 0.05)
	for e: float in [-1.0, 1.0]:
		Stones.block(tm, c + Vector3(e * 0.27, 1.98, -0.2), Vector3(0.66, 0.17, 0.68), "ancient_cut", Vector3(0, 0, e * -34.0), 5, 0.06)
	tm.lathe(c + Vector3(0, 1.265, -0.2), [Vector2(0.05, 0), Vector2(0.11, 0.02), Vector2(0.135, 0.07), Vector2(0.12, 0.085), Vector2(0, 0.06)], 12, "clay")
	tm.flame(c + Vector3(0, 1.32, -0.2), 0.16, 0.24)
	for k in 5:      # wax and stubs from other nights
		tm.cyl(c + Vector3(-0.2 + k * 0.09 + (0.05 if k > 2 else 0.0), 1.26, -0.34 + 0.05 * (k % 2)), 0.02, 0.03 + 0.03 * (k % 3), "wax", 7, 0.018)
	# the cap the timbers stand on, and a kicker stone at the foot where the carts turn
	Stones.block(tm, Vector3(sx * (PIER + 0.0), PLATE - 0.22, 0), Vector3(1.62, 0.26, 1.72), "ancient_cut", Vector3(0, 1.2 * sx, 0), 6, 0.05)
	Stones.block(tm, Vector3(sx * (PIER - 0.72), 0.2, -0.86), Vector3(0.36, 0.62, 0.36), "ancient_cut", Vector3(5, 12, sx * -9.0), 5, 0.12)
	tm.add_shape(TownMesh.box_shape(Vector3(1.6, 3.2, 1.75)), Transform3D(Basis(), Vector3(sx * (PIER + 0.02), 1.4, 0)), "stone")


static func _frame(tm: TownMesh) -> void:
	var o := {"arris": 0.03, "rough": 0.012}
	for sx: float in [-1.0, 1.0]:
		# plates along the piers, their ends cut and worn
		J.beam(tm, Vector3(sx * (PIER - 0.05), PLATE + 0.02, -DEEP - 0.12), Vector3(sx * (PIER - 0.05), PLATE + 0.05, DEEP + 0.1), 0.26, 0.24, "timber_old", 41 + int(sx), o)
	for z: float in [-1.12, 0.0, 1.12]:
		var n := 50 + int(z * 10.0)
		# a bent tie, king post, and crooked braces that make a pointed arch of it
		J.beam(tm, Vector3(-EAVE + 0.42, PLATE + 0.22, z), Vector3(EAVE - 0.42, PLATE + 0.24, z), 0.22, 0.26, "timber_old", n, o.merged({"bow": Vector3(0, 0.2, 0)}))
		J.beam(tm, Vector3(0.02, PLATE + 0.4, z), Vector3(0, RIDGE - 0.12, z), 0.2, 0.2, "timber_old", n + 3, {"up": Vector3.BACK, "arris": 0.03, "rough": 0.01})
		for sx: float in [-1.0, 1.0]:
			J.sweep(tm, Kit.curve([Vector3(sx * 1.6, PLATE - 0.72, z), Vector3(sx * 1.42, PLATE - 0.2, z), Vector3(sx * 0.95, PLATE + 0.2, z), Vector3(sx * 0.3, PLATE + 0.34, z)], 4), 0.13, 0.17, "timber_old", n + 6 + int(sx), {"arris": 0.022, "rough": 0.008})
			J.sweep(tm, Kit.curve([Vector3(sx * 0.06, PLATE + 1.05, z), Vector3(sx * 0.55, PLATE + 1.3, z), Vector3(sx * 0.98, PLATE + 1.72, z)], 4), 0.1, 0.13, "timber_old", n + 9 + int(sx), {"arris": 0.018, "rough": 0.006})
			var ring := J.beam(tm, _slope(sx, 1.0, z) - Vector3(0, 0.17, 0), _slope(sx, 0.02, z) - Vector3(0, 0.17, 0), 0.14, 0.16, "timber_old", n + 12 + int(sx), o)
			ring.clear()
		for sx: float in [-1.0, 1.0]:      # pegs
			tm.tube([Vector3(sx * 1.56, PLATE - 0.5, z - 0.12), Vector3(sx * 1.56, PLATE - 0.5, z + 0.12)], [0.02, 0.02], "wood_dark", 6)
	# the ridge runs out past the gables and ends in heads, one watching the sky and one the town
	J.beam(tm, Vector3(0, RIDGE - 0.02, -DEEP - 0.3), Vector3(0, RIDGE + 0.02, DEEP + 0.3), 0.2, 0.24, "timber_old", 90, o.merged({"bow": Vector3(0, -0.1, 0)}))
	StreetArt._beast_head(tm, Transform3D(Basis(Vector3.RIGHT, 0.25), Vector3(0, RIDGE + 0.05, DEEP + 0.28)), 0.92, "timber_old", 0)
	StreetArt._beast_head(tm, Transform3D(Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, 0.25), Vector3(0, RIDGE + 0.05, -DEEP - 0.28)), 0.8, "timber_old", 1)


## A point on the roof: t 0 at the ridge, 1 at the eave. It sweeps out at the foot.
static func _slope(sx: float, t: float, z: float) -> Vector3:
	var sag := -0.1 * cos(z / DEEP * PI * 0.5) + 0.05 * sin(z * 1.7 + sx)
	return Vector3(sx * EAVE * t, RIDGE + 0.12 + sag * (1.0 - t * 0.5) - (RIDGE - PLATE + 0.42) * (1.28 * t - 0.28 * t * t * t), z)


## Split shakes, every one by itself: they curl and slip, and a few have gone.
static func _roof(tm: TownMesh) -> void:
	var r := J.dice(808)
	var rows := 15
	for sx: float in [-1.0, 1.0]:
		# boards under them, so no light comes through
		J.sheet(tm, 6, 8, "wood_dark", Vector3.UP, Vector2(3.0, 4.0), func(u: float, v: float) -> Vector3: return _slope(sx, v * 0.985, lerpf(-DEEP, DEEP, u)) - Vector3(0, 0.05, 0), true)
		for k in rows:
			var t1 := 1.0 - float(k) / rows
			var t0 := maxf(t1 - 1.0 / rows * 1.9, 0.0)
			var z := -DEEP - 0.1 - r.randf_range(0.0, 0.1)
			while z < DEEP + 0.06:
				var w := r.randf_range(0.17, 0.34)
				var m := z + w * 0.5
				z += w
				if r.randf() < 0.02:
					continue
				var a := _slope(sx, minf(t1 + r.randf_range(-0.012, 0.014), 1.02), m)
				var b := _slope(sx, t0, m + r.randf_range(-0.012, 0.012))
				var nrm := Vector3(sx * 0.8, 0.6, 0)
				J.beam(tm, a + nrm * (0.055 + r.randf_range(0.0, 0.022)), b + nrm * 0.008, w - 0.008, 0.026, ["boards_grey", "pole_grey", "timber_old", "boards_grey"][r.randi() % 4], r.randi_range(0, 400),
					{"up": nrm, "arris": 0.007, "rough": 0.004, "parts": 1})
	# ridge caps
	var z := -DEEP - 0.12
	while z < DEEP + 0.1:
		var l := r.randf_range(0.4, 0.6)
		var s := -0.1 * cos((z + l * 0.5) / DEEP * PI * 0.5)
		for sx: float in [-1.0, 1.0]:
			J.beam(tm, Vector3(sx * 0.13, RIDGE + 0.1 + s, z), Vector3(sx * 0.13, RIDGE + 0.1 + s + r.randf_range(-0.01, 0.02), z + l + 0.05), 0.3, 0.035, "boards_grey", r.randi_range(0, 400), {"up": Vector3(sx * 0.75, 0.65, 0), "arris": 0.008, "rough": 0.004, "parts": 1})
		z += l


## A jib on the outer pier with a basket hanging over nothing, and the drum its rope winds onto, behind the wall.
static func _hoist(tm: TownMesh) -> void:
	var x := PIER + 1.3
	var r := J.dice(909)
	var post := J.beam(tm, Vector3(x, -0.4, 0.75), Vector3(x, 4.1, 0.75), 0.24, 0.24, "timber", 71, {"up": Vector3.BACK, "arris": 0.035, "rough": 0.012, "taper": 0.86})
	J.wind(tm, post, 2.55, 5, 0.02)
	J.wind(tm, post, 3.6, 6, 0.02)
	J.beam(tm, Vector3(x, 3.75, -0.75), Vector3(x + 0.05, 4.35, 3.5), 0.18, 0.2, "timber", 72, {"arris": 0.03, "rough": 0.01})
	J.beam(tm, Vector3(x, 2.5, 0.8), Vector3(x + 0.03, 4.05, 2.5), 0.13, 0.15, "timber", 73, {"arris": 0.022, "rough": 0.008, "bow": Vector3(0, -0.12, 0.05)})
	# the wheel at its end, in a cheek of two boards
	var w := Vector3(x + 0.05, 4.02, 3.3)
	for sx: float in [-0.075, 0.075]:
		J.beam(tm, w + Vector3(sx, -0.24, 0), w + Vector3(sx, 0.42, 0), 0.2, 0.035, "wood_dark", 75, {"up": Vector3.RIGHT, "arris": 0.008, "parts": 2})
	tm.push(Transform3D(Basis(Vector3.BACK, PI / 2), w + Vector3(0.045, 0, 0)))
	J.turned(tm, Vector3.ZERO, [Vector2(0, 0), Vector2(0.17, 0), Vector2(0.18, 0.012), Vector2(0.135, 0.045), Vector2(0.18, 0.078), Vector2(0.17, 0.09), Vector2(0, 0.09)], 16, "wood")
	tm.pop()
	tm.tube([w + Vector3(-0.13, 0, 0), w + Vector3(0.13, 0, 0)], [0.022, 0.022], "iron", 7)
	# down to the basket
	var b := w + Vector3(0, -1.75, 0.15)
	Kit.rope(tm, w + Vector3(0, 0, 0.15), b + Vector3(0, 0.62, 0), 0.0, 0.017, "rope", 3)
	for k in 4:
		var a := TAU * k / 4.0 + 0.6
		tm.tube([b + Vector3(0, 0.62, 0), b + Vector3(cos(a) * 0.42, 0.03, sin(a) * 0.42)], [0.012, 0.012], "rope", 4)
	tm.push_at(b + Vector3(0, -0.62, 0))
	tm.lathe(Vector3.ZERO, [Vector2(0, 0.0), Vector2(0.34, 0.0), Vector2(0.42, 0.2), Vector2(0.455, 0.45), Vector2(0.45, 0.62), Vector2(0.41, 0.62), Vector2(0.41, 0.42), Vector2(0.3, 0.1), Vector2(0, 0.08)], 20, "wicker")
	for y: float in [0.04, 0.33, 0.63]:
		var pts := []
		var rr := lerpf(0.36, 0.45, minf(y * 1.8, 1.0))
		for k in 21:
			pts.append(Vector3(cos(TAU * k / 20.0) * rr, y + 0.012 * sin(k * 2.5), sin(TAU * k / 20.0) * rr))
		var rad := []
		rad.resize(21)
		rad.fill(0.03)
		tm.tube(pts, rad, "wicker", 5)
	J.cushion(tm, Vector3(-0.05, 0.56, 0.04), Vector3(0.62, 0.36, 0.56), "sackcloth", 5, 0.55, 14, 7)
	J.cushion(tm, Vector3(0.16, 0.72, -0.1), Vector3(0.36, 0.26, 0.42), "cloth_moss", 9, 0.6, 12, 6)
	tm.pop()
	# the drum, on the town side where someone can put their back into it
	var c := Vector3(x, 0.95, -0.95)
	for sx: float in [-0.62, 0.62]:
		J.beam(tm, c + Vector3(sx, -1.2, -0.42), c + Vector3(sx, 0.16, 0.03), 0.13, 0.12, "timber", 80, {"up": Vector3.RIGHT, "arris": 0.02, "rough": 0.008})
		J.beam(tm, c + Vector3(sx, -1.2, 0.48), c + Vector3(sx, 0.16, -0.03), 0.13, 0.12, "timber", 81, {"up": Vector3.RIGHT, "arris": 0.02, "rough": 0.008})
	tm.push(Transform3D(Basis(Vector3.BACK, PI / 2), c + Vector3(0.52, 0, 0)))
	J.turned(tm, Vector3.ZERO, [Vector2(0, 0), Vector2(0.26, 0), Vector2(0.27, 0.05), Vector2(0.16, 0.07), Vector2(0.155, 0.97), Vector2(0.27, 0.99), Vector2(0.26, 1.04), Vector2(0, 1.04)], 16, "timber")
	tm.pop()
	var coil := []
	for k in 9 * 12 + 1:
		var a := TAU * k / 12.0
		coil.append(c + Vector3(-0.36 + k * 0.0048, cos(a) * 0.178, sin(a) * 0.178))
	coil.append(c + Vector3(0.1, 1.2, 0.2))
	coil.append(Vector3(x + 0.1, 4.12, 0.6))
	coil.append(w + Vector3(0, 0.16, -0.05))
	var rad := []
	rad.resize(coil.size())
	rad.fill(0.018)
	tm.tube(coil, rad, "rope", 4)
	tm.tube([c + Vector3(-0.74, 0, 0), c + Vector3(0.78, 0, 0)], [0.035, 0.035], "iron", 8)
	for sx: float in [-1.0, 1.0]:
		tm.tube([c + Vector3(sx * 0.76, 0, 0), c + Vector3(sx * 0.78, 0.4 * sx, 0.1), c + Vector3(sx * 0.8, 0.41 * sx, 0.1), c + Vector3(sx * 1.06, 0.42 * sx, 0.1)], [0.026, 0.024, 0.024, 0.03], "iron", 7)
	for k in 5:      # stones that hold its feet down
		Stones.block(tm, c + Vector3(r.randf_range(-0.75, 0.75), -0.9, r.randf_range(-0.6, 0.6)), Vector3(0.34, 0.24, 0.28), "ancient_cut", Vector3(r.randf_range(-8, 8), r.randf() * 360, 6), 4, 0.13)
	tm.add_shape(TownMesh.box_shape(Vector3(1.5, 1.4, 1.1)), Transform3D(Basis(), c + Vector3(0, -0.3, 0)), "timber")
