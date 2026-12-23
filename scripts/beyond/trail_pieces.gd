extends "res://scripts/beyond/place_kit.gd"
## What BeyondTrailProps sets down beside the trails, made with the kit of the
## small places: bridges, fords, cairns, milestones, signposts, carts and wheels
## that got no further, way-poles and camps nobody came back to. shape() may
## run on a worker thread; finish() (place_kit.gd) makes the nodes.

const RuinStones := preload("res://scripts/outpost/town/ruin_stones.gd")
const J := preload("res://scripts/outpost/town/joinery.gd")
const Street := preload("res://scripts/outpost/town/street_art.gd")
const B := BeyondWorldGen.Biome
const GREEN := [B.VALE, B.DEEPWOOD, B.MIREFEN, B.HIGHLANDS, B.EVERFALL, B.SHORE]
## Dyes for a strip of cloth somebody tied on.
const DYES := ["old_cloth_rust", "old_cloth_slate", "old_cloth_oat", "old_cloth_moss", "old_cloth_cream", "old_cloth_wine", "old_cloth_brown"]

var finds: Array = []      # as in small_places.gd: camps and carts are worth a look
var words: Array = []      # signpost lettering, cut by the caller: [transform, text, size]


static func plan(world: BeyondWorldGen, where: Transform3D, region: int, region_look: Array, seed_value: int) -> RefCounted:
	var p := new()
	p.gen = world
	p.at = where
	p.biome = region
	p.look = region_look
	p.rng.seed = seed_value
	return p


func shape(p: Dictionary) -> void:
	match String(p.kind):
		"bridge": _bridge(p)
		"ford": _ford(p)
		"cairn": _cairn()
		"milestone": _milestone()
		"wheel": _wreckage()
		"cart": _broken_cart()
		"pole": _way_pole()
		"camp": _old_camp()
		"signpost": _signpost(p)


func _grow(c: Vector3, span: float, count: int) -> void:
	if biome in GREEN:
		weeds(c, span, count, ["bush", "flowers", "spikes", "meadow"] if biome != B.MIREFEN else ["bush", "spikes"])


# --- Over water --------------------------------------------------------------------

## Split logs from bank to bank on crooked posts, boards of every width laid
## across, one side with a rail, the other with only a rope left.
func _bridge(p: Dictionary) -> void:
	var half: float = p.from.distance_to(p.to) * 0.5 + 1.2
	var y0 := _g(0, half)          # `from` is behind (+Z)
	var y1 := _g(0, -half)
	var floor_y := maxf(BeyondWorldGen.SEA_LEVEL + 0.75 - at.origin.y, minf(y0, y1) + 0.05)
	var deck := func(z: float) -> float:
		var t := (half - z) / (half * 2.0)
		var y := lerpf(y0, y1, t) + 0.06
		# Level over the water, easing down to both banks.
		return lerpf(y, maxf(floor_y, y), smoothstep(0.0, 0.14, minf(t, 1.0 - t)))
	var z := half
	var gone := rng.randf_range(-half * 0.5, half * 0.5)
	while z > -half:
		var w := rng.randf_range(0.2, 0.42)
		var zc := z - w * 0.5
		z -= w + rng.randf_range(0.02, 0.06)
		if absf(zc - gone) < 0.22 or rng.randf() < 0.03:
			continue
		var y := float(deck.call(zc)) + rng.randfn(0, 0.012)
		var turn := rng.randfn(0, 0.035)
		var reach := rng.randf_range(1.12, 1.34)
		board(Vector3(-reach, y + rng.randfn(0, 0.015), zc - turn), Vector3(rng.randf_range(1.12, 1.34), y + rng.randfn(0, 0.015), zc + turn), w, 0.07, Vector3.UP, "boards_grey" if rng.randf() < 0.75 else "boards")
		for sx: float in [-0.9, 0.9]:      # the pegs that hold it
			fine.tube([Vector3(sx + rng.randfn(0, 0.03), y, zc), Vector3(sx, y + 0.05, zc)], [0.022, 0.018], "pole_grey", 6)
	# Walkable slabs, logs under the boards, posts and rails at the sides.
	var bays := maxi(2, int(ceil(half * 2.0 / 4.0)))
	var heads := {-1.0: [], 1.0: []}
	for k in bays + 1:
		var za := half - k * half * 2.0 / bays
		var ya: float = deck.call(za)
		for sx: float in [-1.0, 1.0]:
			var bed := minf(_g(sx * 1.25, za), ya)
			var tall := rng.randf_range(0.98, 1.22) if rng.randf() < 0.87 else 0.3
			var top := Vector3(sx * 1.32 + rng.randfn(0, 0.04), ya + tall, za + rng.randfn(0, 0.06))
			pole(Vector3(sx * 1.24, bed - 0.7, za), top, 0.115, 0.08, "pole_grey", null, 9)
			lashing(Vector3(sx * 1.27, ya - 0.12, za), Vector3.UP, 0.115)
			heads[sx].append(top if tall > 0.6 else Vector3.INF)
		if k == bays:
			break
		var zb := half - (k + 1) * half * 2.0 / bays
		var yb: float = deck.call(zb)
		var run := za - zb
		var slab := BoxShape3D.new()
		slab.size = Vector3(2.5, 0.3, sqrt(run * run + (yb - ya) * (yb - ya)) + 0.1)
		tm.add_shape(slab, Transform3D(Basis(Vector3.RIGHT, atan2(yb - ya, run)), Vector3(0, (ya + yb) * 0.5 - 0.11, (za + zb) * 0.5)), "=bridge")
		for sx: float in [-0.9, 0.9]:
			trunk(Vector3(sx, ya - 0.18, za + 0.25), Vector3(sx, yb - 0.18, zb - 0.25), 0.14, 0.88)
	var roped := -1.0 if rng.randf() < 0.5 else 1.0
	for sx: float in [-1.0, 1.0]:
		for k in bays:
			var a: Vector3 = heads[sx][k]
			var b: Vector3 = heads[sx][k + 1]
			if a == Vector3.INF or b == Vector3.INF:
				continue
			if sx == roped:
				var pts := []
				var rad := []
				for q in 9:
					pts.append(a.lerp(b, q / 8.0) - Vector3(0, 0.12 + sin(q / 8.0 * PI) * 0.26, 0))
					rad.append(0.024)
				tm.tube(pts, rad, "rope", 6)
				lashing(a - Vector3(0, 0.12, 0), Vector3.UP, 0.09)
				lashing(b - Vector3(0, 0.12, 0), Vector3.UP, 0.09)
			elif rng.randf() < 0.85:
				var d := (b - a).normalized() * 0.18
				pole(a - Vector3(sx * 0.02, 0.1, 0) - d, b - Vector3(sx * 0.02, 0.1, 0) + d, 0.055, 0.045, "pole_grey", null, 7)
				lashing(a - Vector3(0, 0.1, 0), Vector3.UP, 0.1)
			else:      # this one has let go at the far end
				pole(a - Vector3(0, 0.1, 0), Vector3(b.x + sx * 0.3, b.y - 1.0, b.z), 0.055, 0.045, "pole_grey", null, 7)


func _ford(p: Dictionary) -> void:
	var pts: PackedVector2Array = p.pts
	var back := at.affine_inverse()
	for k in pts.size() - 1:
		for j in 3:
			var q := pts[k].lerp(pts[k + 1], (j + rng.randf() * 0.4) / 3.0) + Vector2(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.5, 0.5))
			var local := back * Vector3(q.x, at.origin.y, q.y)
			var r := rng.randf_range(0.45, 0.72)
			var top := maxf(BeyondWorldGen.SEA_LEVEL + 0.1 - at.origin.y, _g(local.x, local.z) + 0.1)
			loose(Vector3(local.x, top - 0.24, local.z), Vector3(r, 0.42, r * 0.85), 2, BeyondRocks.Cut.SLAB)
			if j == 1:
				loose(_at(local.x + rng.randfn(0, 0.9), local.z + rng.randfn(0, 0.9), 0.05), Vector3.ONE * rng.randf_range(0.14, 0.3), 1, BeyondRocks.Cut.WORN)
			var sh := CylinderShape3D.new()
			sh.radius = r * 0.85
			sh.height = 0.6
			tm.add_shape(sh, Transform3D(Basis(), Vector3(local.x, top - 0.3, local.z)), "stone")


# --- Stones that show the way ------------------------------------------------------

func _cairn() -> void:
	var p := _at(0, 0)
	var size := rng.randf_range(0.5, 0.8)
	var y := stack(p, size, rng.randi_range(4, 7))
	for k in 6:
		var a := rng.randf() * TAU
		loose(_at(cos(a) * size * 1.35, sin(a) * size * 1.35, 0.02), Vector3.ONE * rng.randf_range(0.1, 0.27), 1, BeyondRocks.Cut.WORN)
	if rng.randf() < 0.45:      # a traveller's strip of cloth on a stick wedged in the top
		var foot := p + Vector3(0.06, y - 0.35, 0)
		var tip := foot + Vector3(rng.randfn(0.12, 0.08), rng.randf_range(0.9, 1.3), rng.randfn(0, 0.08))
		pole(foot, tip, 0.03, 0.02, "pole_grey", null, 6, 0.05)
		_pennant(tip - Vector3(0, 0.05, 0), rng.randf_range(0.5, 0.75), DYES[rng.randi() % DYES.size()])
	_grow(p, size * 1.5, 5)


## A strip knotted on at p, blown out sideways, its tail in shreds.
func _pennant(p: Vector3, l: float, dye: String) -> void:
	var a := rng.randf() * TAU
	var d := Vector3(cos(a), 0, sin(a))
	var ph := rng.randf() * TAU
	fine.tube([p - d * 0.03 + Vector3(0, 0.02, 0), p + d * 0.02, p - d * 0.02 - Vector3(0, 0.04, 0)], [0.03, 0.036, 0.026], dye, 7)
	J.sheet(tm, 12, 6, dye, Vector3(-d.z, 0, d.x), Vector2(l, 0.24), func(u: float, v: float) -> Vector3:
		var torn := 1.0 - 0.3 * absf(sin(v * 9.0 + ph)) * smoothstep(0.55, 1.0, u)
		return p + d * u * l * torn + Vector3(0, (0.5 - v) * lerpf(0.06, 0.24, minf(u * 3.0, 1.0)) - u * u * l * 0.42, 0) + Vector3(-d.z, 0, d.x) * sin(u * 8.0 + v * 1.5 + ph) * 0.05 * u, true)


## A dressed stone leaning by the way: the region's sign, and under it one
## notch for every league some road-warden counted.
func _milestone() -> void:
	var p := _at(0, 0)
	var h := rng.randf_range(1.0, 1.65)
	var seed_at := rng.randi() % 9999
	var stands := Transform3D(Basis.from_euler(Vector3(rng.randfn(0, 0.11), rng.randfn(0, 0.2) + (PI * 0.5 if rng.randf() < 0.5 else -PI * 0.5), rng.randfn(0, 0.1))), p)
	var wide := rng.randf_range(0.5, 0.66)
	var deep := rng.randf_range(0.26, 0.36)
	tm.push(stands)
	var front := RuinStones.slab(tm, h, wide, deep, 1 if rng.randf() < 0.6 else 0, seed_at, Stones.cut_key(look[0]))
	RuinStones.cut(tm, front, RuinStones.sign_of(SecretShapes.SIGNS.get(["vale", "deepwood", "frost", "badlands", "mire", "ashen", "shimmer", "highlands"][biome % 8], 9), Vector2(0, h * 0.66), 0.25), 0.026)
	var notches := []
	var n := rng.randi_range(2, 9)
	for k in n:
		var x := (k - (n - 1) * 0.5) * 0.042
		var y := h * 0.36 + rng.randfn(0, 0.008)
		notches.append([Vector2(x + rng.randfn(0, 0.004), y - 0.05), Vector2(x, y), Vector2(x + rng.randfn(0, 0.004), y + 0.05)])
	RuinStones.cut(tm, front, notches, 0.016)
	tm.pop()
	for k in 5:
		var a := rng.randf() * TAU
		loose(_at(cos(a) * 0.48, sin(a) * 0.42, 0.02), Vector3.ONE * rng.randf_range(0.1, 0.24), 1, BeyondRocks.Cut.SPLIT)
	if rng.randf() < 0.3:      # somebody still leaves something here
		TownWares.candle(fine, _at(0.3, 0.45), rng.randf_range(0.07, 0.15), false)
		TownWares.candle(fine, _at(0.42, 0.36), rng.randf_range(0.05, 0.1), false)
	# no two are kept the same way: a small beast on watch, a rope of rags, a hat of moss, or coins in a hollow
	match rng.randi() % 4:
		0:
			tm.push(stands * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0, h * 0.93, 0)))
			_little_hound(0.6)
			tm.pop()
		1:
			var ring := []
			for k in 13:
				var a := TAU * k / 12.0
				ring.append(stands * Vector3(cos(a) * (wide * 0.5 + 0.012), h * 0.44 - 0.03 * sin(a * 2.0), sin(a) * (deep * 0.66 + 0.012)))
			fine.tube(ring, [0.022, 0.026, 0.022, 0.026, 0.022, 0.026, 0.022, 0.026, 0.022, 0.026, 0.022, 0.026, 0.022], "rope", 5)
			for k in 4:
				var q: Vector3 = ring[(k * 3 + 1) % 12]
				var d := ((q - stands * Vector3(0, h * 0.44, 0)) * Vector3(1, 0, 1)).normalized()
				var s := Vector3(-d.z, 0, d.x) * 0.045
				rag(q + d * 0.02 - s, q + d * 0.02 + s, rng.randf_range(0.2, 0.42), DYES[rng.randi() % DYES.size()], 0.12)
		2:
			if biome in [0, 1, 4, 7, 8, 11]:
				for k in 3:
					tm.herb("ivy", p + Vector3(rng.randfn(0, 0.12), h * (0.25 + 0.3 * k), rng.randfn(0, 0.12)), 0.5, rng.randf() * TAU)
	_grow(p, 0.7, 4)


## A dog lying with its chin on its paws, cut from the top of the stone.
func _little_hound(s: float) -> void:
	var m := Stones.cut_key(look[0])
	tm.tube([Vector3(0, 0.12, -0.42) * s, Vector3(0, 0.17, -0.25) * s, Vector3(0, 0.19, 0.0) * s, Vector3(0, 0.22, 0.2) * s, Vector3(0, 0.27, 0.33) * s], [0.08 * s, 0.17 * s, 0.15 * s, 0.15 * s, 0.09 * s], m, 9)
	tm.tube([Vector3(0, 0.29, 0.3) * s, Vector3(0, 0.27, 0.46) * s, Vector3(0, 0.2, 0.62) * s], [0.12 * s, 0.11 * s, 0.05 * s], m, 8)
	for sx: float in [-1.0, 1.0]:
		tm.tube([Vector3(sx * 0.11, 0.1, 0.16) * s, Vector3(sx * 0.12, 0.05, 0.4) * s, Vector3(sx * 0.1, 0.05, 0.66) * s], [0.08 * s, 0.055 * s, 0.05 * s], m, 6)
		tm.tube([Vector3(sx * 0.13, 0.12, -0.3) * s, Vector3(sx * 0.19, 0.07, -0.16) * s, Vector3(sx * 0.18, 0.05, -0.02) * s], [0.1 * s, 0.08 * s, 0.05 * s], m, 6)
		tm.tube([Vector3(sx * 0.08, 0.38, 0.33) * s, Vector3(sx * 0.15, 0.32, 0.36) * s, Vector3(sx * 0.16, 0.2, 0.4) * s], [0.03 * s, 0.05 * s, 0.015 * s], m, 5)
	tm.tube([Vector3(0, 0.1, -0.42) * s, Vector3(0.18, 0.05, -0.44) * s, Vector3(0.28, 0.04, -0.24) * s], [0.05 * s, 0.045 * s, 0.02 * s], m, 5)


# --- Wheels -------------------------------------------------------------------------

## A cartwheel in the XY plane: six bent felloes in an iron tyre, spokes thicker
## at the hub. `lost` spokes and one felloe are gone.
func wheel(xf: Transform3D, r := 0.62, lost := 0) -> void:
	tm.push(xf)
	var out := rng.randi() % 6 if lost > 1 else -1
	var turn := rng.randf() * TAU
	for k in 6:
		if k == out:
			continue
		var pts := []
		var rad := []
		for q in 5:
			var a := turn + (k + 0.02 + q * 0.24) * TAU / 6.0
			pts.append(Vector3(cos(a), sin(a), 0) * (r - 0.05))
			rad.append(0.047 * (1.0 - 0.06 * absf(q - 2.0)))
		tm.tube(pts, rad, "timber_old", 8)
	var tyre := []
	var tr := []
	var arc := 26 if out < 0 else 21
	for k in arc + 1:
		var a := turn + ((out + 1) * TAU / 6.0 if out >= 0 else 0.0) + k * TAU / 26.0
		tyre.append(Vector3(cos(a), sin(a), 0) * r)
		tr.append(0.0)
	for z: float in [-0.028, 0.0, 0.028]:
		tm.tube(tyre.map(func(q: Vector3) -> Vector3: return q + Vector3(0, 0, z)), tr.map(func(_x: float) -> float: return 0.017), "iron", 6)
	for k in 12:
		if k < lost:
			continue
		var a := turn + (k + 0.5) * TAU / 12.0
		var d := Vector3(cos(a), sin(a), 0)
		var snapped := k == lost and lost > 0
		tm.tube([d * 0.07, d * 0.2, d * (r - 0.12 if not snapped else r * 0.5)], [0.036, 0.03, 0.021 if not snapped else 0.012], "wood", 7)
	tm.push(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO))
	tm.lathe(Vector3(0, -0.13, 0), [Vector2(0, 0), Vector2(0.06, 0), Vector2(0.075, 0.03), Vector2(0.1, 0.07), Vector2(0.115, 0.13), Vector2(0.1, 0.19), Vector2(0.075, 0.23), Vector2(0.06, 0.26), Vector2(0, 0.26)], 14, "wood_dark")
	for y: float in [-0.085, 0.07]:
		tm.lathe(Vector3(0, y, 0), [Vector2(0.09, 0), Vector2(0.108, 0), Vector2(0.108, 0.025), Vector2(0.09, 0.025)], 14, "iron")
	tm.pop()
	tm.pop()


## A two-wheeled cart, shafts toward -z, floor at 0.75 over the middle. `state`:
## 0 whole, 1 its left wheel is off.
func cart(xf: Transform3D, state := 0) -> void:
	tm.push(xf)
	if fine != tm:      # Millbrook and the farms build both into one mesh: pushed twice, the cart flew off
		fine.push(tm.xf)
	for sx: float in [-1.0, 1.0]:      # the frame runs on into the shafts
		tm.tube([Vector3(sx * 0.52, 0.68, 1.25), Vector3(sx * 0.52, 0.68, 0.0), Vector3(sx * 0.5, 0.67, -1.2), Vector3(sx * 0.42, 0.6, -2.1), Vector3(sx * 0.38, 0.64, -2.9 - rng.randf() * 0.3)], [0.055, 0.06, 0.058, 0.048, 0.034], "timber_old", 8)
	for z: float in [-1.1, 0.1, 1.15]:
		pole(Vector3(-0.72, 0.7, z), Vector3(0.72, 0.7, z), 0.045, 0.045, "timber_old", null, 7, 0.01)
	var x := -0.7
	while x < 0.66:
		var w := rng.randf_range(0.14, 0.22)
		if rng.randf() > 0.07:
			board(Vector3(x + w * 0.5, 0.765, -1.2 + rng.randfn(0, 0.03)), Vector3(x + w * 0.5, 0.765, 1.24 + rng.randfn(0, 0.04)), w, 0.035, Vector3.UP)
		x += w + 0.012
	for sx: float in [-1.0, 1.0]:
		var flare := func(y: float) -> float: return sx * (0.72 + (y - 0.75) * 0.22)
		for k in 4:
			var z := -1.08 + k * 0.73
			pole(Vector3(flare.call(0.66), 0.66, z), Vector3(flare.call(1.34) + rng.randfn(0, 0.015), 1.34 + rng.randfn(0, 0.03), z), 0.032, 0.026, "pole_grey", null, 6, 0.02)
		for q in 3:
			var y := 0.88 + q * 0.2
			if q == 2 and rng.randf() < 0.35:
				continue
			board(Vector3(flare.call(y) - sx * 0.035, y, -1.2), Vector3(flare.call(y) - sx * 0.035, y + rng.randfn(0, 0.015), 1.18), 0.17, 0.028, Vector3(sx, -0.2, 0))
	for q in 2:
		board(Vector3(-0.7, 0.88 + q * 0.2, -1.2), Vector3(0.7, 0.88 + q * 0.2 + rng.randfn(0, 0.02), -1.2), 0.18, 0.028, Vector3.FORWARD)
	if rng.randf() < 0.6:      # the tailboard hangs down
		board(Vector3(-0.66, 0.6, 1.3), Vector3(0.66, 0.58, 1.31), 0.3, 0.03, Vector3.BACK, "boards")
	pole(Vector3(-1.02, 0.6, 0.12), Vector3(1.02, 0.6, 0.12), 0.055, 0.055, "timber_old", null, 9, 0.0)
	for sx: float in [-1.0, 1.0]:
		if sx > 0.0 or state == 0:
			wheel(Transform3D(Basis(Vector3.UP, PI * 0.5) * Basis(Vector3.RIGHT, sx * 0.03), Vector3(sx * 0.93, 0.6, 0.12)), 0.62)
		fine.tube([Vector3(sx * 1.04, 0.52, 0.12), Vector3(sx * 1.04, 0.69, 0.12)], [0.012, 0.012], "iron", 5)
	fine.tube([Vector3(0.45, 0.6, -2.2), Vector3(0.1, 0.42, -2.3), Vector3(-0.3, 0.45, -2.25), Vector3(-0.42, 0.58, -2.2)], [0.014, 0.014, 0.014, 0.014], "leather_dark", 5)
	if fine != tm:
		fine.pop()
	var s := BoxShape3D.new()
	s.size = Vector3(1.7, 0.75, 2.5)
	tm.add_shape(s, Transform3D(Basis(), Vector3(0, 0.95, 0)), "wood")
	tm.pop()


## A wheel lying where it came off, and what the cart was carrying.
func _wreckage() -> void:
	var p := _at(0, 0, 0.09)
	wheel(Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, -PI * 0.5 + rng.randfn(0, 0.1)), p), rng.randf_range(0.56, 0.7), rng.randi_range(0, 4))
	for k in rng.randi_range(1, 3):
		_spilled(_at(rng.randf_range(-1.8, 1.8), rng.randf_range(0.9, 2.0)), k)
	for k in rng.randi_range(1, 3):      # splintered boards
		var a := rng.randf() * TAU
		var c := _at(rng.randfn(0, 0.8), rng.randfn(-0.4, 0.5), 0.04)
		var d := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.3, 0.7)
		board(c - d, c + d + Vector3(0, 0.05, 0), rng.randf_range(0.12, 0.2), 0.03, Vector3.UP)
	_grow(_at(0, 0), 1.1, 6)


## One thing off the cart: a crate, a cask, sacks, a pot, a coil of rope.
func _spilled(p: Vector3, k: int) -> void:
	match (k + rng.randi() % 5) % 5:
		0:
			tm.push(Transform3D(Basis.from_euler(Vector3(rng.randfn(0, 0.25), rng.randf() * TAU, rng.randfn(0, 0.25))), p - Vector3(0, 0.06, 0)))
			TownFurniture.crate(tm, Vector3.ZERO, rng.randf_range(0.5, 0.7), 0.0)
			tm.pop()
		1:
			tm.push(Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, PI * 0.5), p + Vector3(0, 0.3, 0)))
			TownFurniture.barrel(tm, Vector3(0, -0.4, 0))
			tm.pop()
		2: TownDetails.sacks(fine, p, rng)
		3: fine.pot(["jar", "jug", "amphora"][rng.randi() % 3], p - Vector3(0, 0.03, 0), rng.randi() % 9999, 1.0, {"broken": rng.randf_range(0.3, 0.8)} if rng.randf() < 0.6 else {})
		4: TownWares.rope_coil(fine, p + Vector3(0, 0.02, 0), 0.26, 5)


func _broken_cart() -> void:
	var p := _at(0, 0)
	var yaw := rng.randf_range(-0.45, 0.45)
	# down on the bare end of its axle
	cart(Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, rng.randf_range(-0.1, 0.06)) * Basis(Vector3.BACK, 0.42), p + Vector3(0.1, -0.02, 0)), 1)
	var off := _at(-1.9, 0.7, 0.09)
	wheel(Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, -PI * 0.5 + 0.08), off), 0.62, rng.randi_range(1, 4))
	for k in 3:
		_spilled(_at(rng.randf_range(-2.6, -0.9), rng.randf_range(1.6, 2.9)), k)
	if rng.randf() < 0.5:
		TownWares.skull(fine, _at(1.9, -1.2, 0.02), rng.randf() * 360.0, 1.0)
	finds.append([_at(1.5, 2.1, 0.02), rng.randf() * 360.0, "small" if rng.randf() < 0.5 else "hidden"])
	_grow(p, 1.7, 8)


# --- Wood and cloth -----------------------------------------------------------------

## A pole with a crosspiece, a beast's skull and strips of cloth, wedged in stones.
static func _all(n: int, r: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(n)
	out.fill(r)
	return out


func _way_pole() -> void:
	var p := _at(0, 0)
	var top := p + Vector3(rng.randfn(0, 0.15), rng.randf_range(2.8, 3.4), rng.randfn(0, 0.15))
	pole(p - Vector3(0, 0.5, 0), top, 0.085, 0.055, "pole_grey", null, 9, 0.05)
	pole_shape(p, top, 0.11)
	var c := p.lerp(top, 0.84)
	var a := rng.randf() * TAU
	var d := Vector3(cos(a), rng.randfn(0, 0.07), sin(a))
	pole(c - d * 0.55, c + d * rng.randf_range(0.5, 0.7), 0.042, 0.032, "pole_grey", null, 7, 0.06)
	lashing(c, Vector3.UP, 0.085)
	match rng.randi() % 4:
		0:
			TownWares.skull(tm, top - Vector3(0, 0.08, 0), rad_to_deg(a) + 90.0, 1.35)
		1:      # a sun plaited from hazel and straw
			var out := Vector3(-d.z, 0, d.x).normalized()
			var hub := top + Vector3(0, 0.36, 0)
			for ring: Array in [[0.32, 0.024, "pole_grey"], [0.29, 0.018, "straw"], [0.13, 0.016, "straw"]]:
				var pts := []
				for k in 15:
					var b := TAU * k / 14.0
					pts.append(hub + (d * cos(b) + Vector3.UP * sin(b)) * float(ring[0]) * (1.0 + 0.03 * sin(b * 5.0)) + out * 0.012 * sin(b * 7.0))
				fine.tube(pts, _all(15, ring[1]), ring[2], 5)
			for k in 9:
				var b := TAU * k / 9.0 + rng.randfn(0, 0.06)
				var ray := d * cos(b) + Vector3.UP * sin(b)
				fine.tube([hub + ray * 0.1, hub + ray * 0.3, hub + ray * rng.randf_range(0.38, 0.5)], [0.011, 0.013, 0.004], "straw", 4)
		2:      # antlers
			for sx: float in [-1.0, 1.0]:
				var beam := [top - Vector3(0, 0.05, 0), top + d * sx * 0.22 + Vector3(0, 0.16, 0), top + d * sx * 0.38 + Vector3(0, 0.42, 0), top + d * sx * 0.30 + Vector3(0, 0.74, 0)]
				tm.tube(beam, [0.035, 0.030, 0.022, 0.005], "bone", 6)
				for k in 3:
					var q: Vector3 = (beam[k] as Vector3).lerp(beam[k + 1], 0.75)
					tm.tube([q, q + Vector3(-d.z, 0.5, d.x) * 0.12, q + Vector3(-d.z * 0.12, 0.24, d.x * 0.12) + d * sx * 0.05], [0.018, 0.014, 0.003], "bone", 5)
		_:      # whoever cut the pole gave it a head
			Street._beast_head(tm, Transform3D(Basis(Vector3.UP, a), top - Vector3(0, 0.05, 0)), 0.52, "timber_old", rng.randi() % 2)
	var dye: String = "old_" + String(look[1])
	for k in 3:
		var q := c + d * lerpf(-0.48, 0.5, k / 2.0)
		if k == 1:
			_pennant(q - Vector3(0, 0.12, 0), 0.8, dye)
			continue
		fine.tube([q + Vector3(0, 0.03, 0), q - Vector3(0, 0.05, 0)], [0.05, 0.05], dye, 8)
		rag(q - d * 0.1 - Vector3(0, 0.04, 0), q + d * 0.1 - Vector3(0, 0.04, 0), rng.randf_range(0.4, 0.75), dye if k == 0 else DYES[rng.randi() % DYES.size()], 0.35)
	fine.tube([c - d * 0.3, c - d * 0.3 - Vector3(0, 0.34, 0)], [0.008, 0.008], "rope", 4)      # bones that knock in the wind
	for k in 3:
		var q := c - d * (0.3 + (k - 1) * 0.05) - Vector3(0, 0.34 + k * 0.03, 0)
		fine.tube([q, q - Vector3(0, 0.05, 0), q - Vector3(rng.randfn(0, 0.02), 0.2, 0)], [0.018, 0.011, 0.016], "bone", 6)
	for k in 7:
		var b := k * TAU / 7.0
		loose(p + Vector3(cos(b) * 0.27, 0.05, sin(b) * 0.27), Vector3.ONE * rng.randf_range(0.14, 0.24), 1, BeyondRocks.Cut.WORN)
	_grow(p, 0.6, 3)


## A cold fire with its logs, a lean-to with one side down, what was left behind.
## The fire stays clear in the middle: squads light it when they stop here.
func _old_camp() -> void:
	campfire(_at(0, 0), false)
	for a: float in [2.2, 4.0]:
		log_seat(_at(cos(a) * 2.3, sin(a) * 2.3), a + PI * 0.5 + rng.randfn(0, 0.12), rng.randf_range(1.5, 2.1), rng.randf_range(0.22, 0.28))
	# the lean-to at the back (+Z)
	var fl := _at(-1.6, 3.4)
	var fr := _at(1.6, 3.4)
	var hl := fl + Vector3(0.05, 1.8, 0)
	var hr := fr + Vector3(-0.05, rng.randf_range(0.75, 1.2), 0.05)
	pole(fl - Vector3(0, 0.3, 0), hl + Vector3(0, 0.22, 0), 0.07, 0.05)
	pole(fr - Vector3(0, 0.3, 0), hr + Vector3(0.12, 0.2, 0), 0.07, 0.05)
	pole(hl - Vector3(0.3, 0, 0), hr + Vector3(0.3, 0, 0), 0.05, 0.04, "pole_grey", null, 7)
	lashing(hl, Vector3.UP, 0.08)
	lashing(hr, Vector3.UP, 0.08)
	var bl := _at(-1.8, 5.6, 0.04)
	var br := _at(1.8, 5.6, 0.04)
	var ph := rng.randf() * TAU
	var hole := Vector2(rng.randf_range(0.55, 0.8), rng.randf_range(0.3, 0.6))
	var dye: String = "old_" + String(look[1])
	J.sheet(tm, 22, 16, dye, Vector3(0, 0.7, -0.4), Vector2(3.4, 2.8), func(u: float, v: float) -> Vector3:
		var q := hl.lerp(hr, u).lerp(bl.lerp(br, u), v)
		var sag := sin(u * PI) * sin(v * PI)
		var w := 0.16 * exp(-Vector2(u, v).distance_squared_to(hole) * 30.0)      # where the rain gathered
		var hem := 0.12 * absf(sin(u * 17.0 + ph)) * smoothstep(0.85, 1.0, v)
		return q - Vector3(0, sag * 0.2 + w, 0) + Vector3(0, 0.025 * sin(u * 23.0 + v * 4.0 + ph) + 0.03, -hem), true)
	for e: Vector3 in [bl, br]:
		pole(e + Vector3(0, 0.12, -0.05), e + Vector3(0, -0.2, 0.12), 0.025, 0.012, "pole_grey", null, 6)
		loose(e + Vector3(rng.randfn(0, 0.2), 0.05, -0.1), Vector3.ONE * 0.2, 1, BeyondRocks.Cut.WORN)
	var bed := _at(-0.75, 4.3, 0.03)
	tm.push(Transform3D(Basis(Vector3.UP, 0.15), bed))
	TownWares.bedroll(tm, Vector3.ZERO, 80.0, ["cloth_green", "cloth_red", "cloth_blue"][rng.randi() % 3])
	tm.pop()
	TownWares.bucket(fine, _at(1.3, 1.3), rng.randf() < 0.3)
	for k in 2:
		_spilled(_at(3.3 + rng.randfn(0, 0.2), 0.8 + k * 1.3), k)
	# a rack with a hide still on it
	var e0 := _at(-3.3, 0.6)
	var e1 := _at(-3.1, 2.4)
	var hi := maxf(e0.y, e1.y) + 1.35
	for e: Vector3 in [e0, e1]:
		for s: float in [-0.35, 0.35]:
			pole(e + Vector3(s, -0.15, 0), Vector3(e.x - s * 0.2, hi + 0.18, e.z), 0.04, 0.03, "pole_grey", null, 6)
		lashing(Vector3(e.x, hi, e.z), Vector3.UP, 0.075)
	pole(Vector3(e0.x, hi, e0.z - 0.25), Vector3(e1.x, hi, e1.z + 0.25), 0.04, 0.035, "pole_grey", null, 6)
	TownWares.pelt(tm, Vector3((e0.x + e1.x) * 0.5, hi - 0.5, (e0.z + e1.z) * 0.5), 90.0, ["fur", "fur_dark", "fur_pale"][rng.randi() % 3], 1.05, rng)
	finds.append([_at(0.45, 4.5, 0.03), rng.randf() * 360.0, "small"] if rng.randf() < 0.6 else [_at(-2.5, 5.2, 0.03), 200.0, "hidden"])
	if rng.randf() < 0.5:
		SecretShapes.bone(fine, _at(0.9, -1.1, 0.03), rng.randf() * PI, 0.3)
		SecretShapes.bone(fine, _at(1.1, -1.0, 0.03), rng.randf() * PI, 0.22)
	_grow(_at(0, 0), 4.6, 9)


## One worn slab per place, its end cut to a point down the trail it names.
func _signpost(p: Dictionary) -> void:
	var lean := Vector3(rng.randf_range(-0.15, 0.15), 0, rng.randf_range(-0.15, 0.15))
	var top := _at(0, 0, 2.85) + lean
	pole(_at(0, 0, -0.6), top, 0.115, 0.08, "timber_old", null, 10, 0.02)
	pole_shape(_at(0, 0), top, 0.14)
	# a head for the post, and sometimes a light for whoever comes late
	match rng.randi() % 4:
		0: Street._owl(tm, top - Vector3(0, 0.06, 0), 0.42)
		1: Street._beast_head(tm, Transform3D(Basis(Vector3.UP, rng.randf() * TAU), top - Vector3(0, 0.02, 0)), 0.42, "timber_old", rng.randi() % 2)
		2: Street._bud(tm, top - Vector3(0, 0.05, 0), 0.3)
		_: TownWares.skull(tm, top - Vector3(0, 0.05, 0), rng.randf() * 360.0, 1.0)
	var on := fine.on_pole(top.lerp(_at(0, 0), 0.53), Vector3.UP)
	if not on.is_empty():
		fine.push(Transform3D(_aim(on[1]), on[0]))
		fine.tube(_coil(Vector3.ZERO, float(on[2]) + 0.009, 4), _all(33, 0.013), "rope", 4)
		fine.pop()
	var y := 2.5
	var arms: Array = p.arms
	var fallen := rng.randi() % maxi(arms.size(), 1) if rng.randf() < 0.5 else -1
	for k in arms.size():
		var dir: Vector2 = arms[k][0]
		var title: String = arms[k][1]
		var length := clampf(0.5 + title.length() * 0.075, 1.0, 2.1)
		var yaw := atan2(-dir.y, dir.x)        # local +X points down the trail
		var xf: Transform3D
		if k == fallen:
			xf = Transform3D(Basis(Vector3.UP, yaw + 0.5) * Basis(Vector3.RIGHT, -1.35), _at(0.7, 0.6, 0.1))
		else:
			xf = Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.FORWARD, rng.randf_range(-0.12, 0.15)), _at(0, 0, y) + lean * (y / 2.85))
			y -= 0.37
			fine.push(xf)
			for sx: float in [-0.02, 0.04]:      # two hand-made nails
				fine.push(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(sx, 0.05 if sx < 0.0 else -0.06, 0.128)))
				fine.lathe(Vector3.ZERO, [Vector2(0, -0.01), Vector2(0.014, -0.008), Vector2(0.01, 0.004), Vector2(0, 0.007)], 6, "iron")
				fine.pop()
			fine.pop()
		_arm(xf, length)
		for face in ([0.128, 0.072] if k != fallen else [0.128]):
			var flip := Basis() if face > 0.1 else Basis(Vector3.UP, PI)
			words.append([xf * Transform3D(flip, Vector3(length * 0.5, 0, face)), title, Vector2(length - 0.2, 0.15)])
	for k in 6:
		var a := k * TAU / 6.0
		loose(_at(cos(a) * 0.26, sin(a) * 0.26, 0.04), Vector3.ONE * rng.randf_range(0.13, 0.22), 1, BeyondRocks.Cut.WORN)
	_grow(_at(0, 0), 0.6, 4)


## A few turns of cord round a post.
static func _coil(c: Vector3, r: float, turns: int) -> Array:
	var out := []
	for k in turns * 8 + 1:
		var a := k * TAU / 8.0
		out.append(c + Vector3(cos(a) * r, k * 0.0035, sin(a) * r))
	return out


## The slab: x from -0.12 to its point, edges waney, faces flat for the letters.
func _arm(xf: Transform3D, l: float) -> void:
	var upper := []
	var n := 14
	var ph := rng.randf() * 90.0
	for k in n + 1:
		var x := lerpf(-0.14, l + 0.17, float(k) / n)
		var h := 0.145 + 0.012 * sin(x * 5.0 + ph) + 0.006 * sin(x * 17.0 + ph)
		h *= clampf((l + 0.17 - x) / 0.2, 0.06, 1.0)
		upper.append([x, h, h * (1.0 + 0.05 * sin(x * 7.0 + ph * 2.0))])
	tm.push(xf)
	var shift := TownMesh.SOLID_WOOD + rng.randf_range(0.0, 200.0)
	for k in n:
		var a: Array = upper[k]
		var b: Array = upper[k + 1]
		for z: float in [0.125, 0.075]:
			var f := Vector3(0, 0, 1.0 if z > 0.1 else -1.0)
			var q := [Vector3(a[0], a[1], z), Vector3(b[0], b[1], z), Vector3(b[0], -b[2], z), Vector3(a[0], -a[2], z)]
			if z < 0.1:
				q.reverse()
			tm.quad(q[0], q[1], q[2], q[3], "signboard", q.map(func(v: Vector3) -> Vector2: return Vector2(v.x + shift, v.y)), [f, f, f, f])
		for s: float in [1.0, -1.0]:
			var ya: float = a[1] if s > 0.0 else -a[2]
			var yb: float = b[1] if s > 0.0 else -b[2]
			var up := Vector3(-(yb - ya), b[0] - a[0], 0).normalized() * s
			var q := [Vector3(a[0], ya, 0.075), Vector3(b[0], yb, 0.075), Vector3(b[0], yb, 0.125), Vector3(a[0], ya, 0.125)]
			if s < 0.0:
				q.reverse()
			tm.quad(q[0], q[1], q[2], q[3], "signboard", q.map(func(v: Vector3) -> Vector2: return Vector2(v.x + shift, v.z)), [up, up, up, up])
	var e: Array = upper[0]
	tm.quad(Vector3(e[0], e[1], 0.075), Vector3(e[0], e[1], 0.125), Vector3(e[0], -e[2], 0.125), Vector3(e[0], -e[2], 0.075), "signboard", [Vector2(shift, 0), Vector2(shift + 0.05, 0), Vector2(shift + 0.05, 0.28), Vector2(shift, 0.28)], [Vector3.LEFT, Vector3.LEFT, Vector3.LEFT, Vector3.LEFT])
	tm.pop()
