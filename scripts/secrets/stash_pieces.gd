extends "res://scripts/beyond/trail_pieces.gd"
## The nine hiding places of HiddenStashes, made with the kit of the small
## places and the carts of the trails. The opening faces +Z. shape_stash() is
## only geometry and may run on a worker; finish() (place_kit.gd) makes the
## nodes. `chest` is where the chest stands, on a flat stone of its own, so it
## never hangs over a slope.

const Shapes := preload("res://scripts/secrets/secret_shapes.gd")
const CrystalPalettes := ["violet", "teal"]

var chest := Vector3.ZERO


static func plan(world: BeyondWorldGen, where: Transform3D, region: int, region_look: Array, seed_value: int) -> RefCounted:
	var p := new()
	p.gen = world
	p.at = where
	p.biome = region
	p.look = region_look
	p.rng.seed = seed_value
	return p


func shape_stash(kind: String) -> void:
	match kind:
		"boulders": _boulders()
		"log": _hollow_log()
		"roots": _great_stump()
		"ledge": _ledge()
		"ruin": _corner()
		"wreck": _overturned()
		"cairn": _marked_cairn()
		"ice": _crevice()
		"crystals": _druse()


## The flat stone a chest stands on: level, its top at the highest ground under
## it, deep enough to reach the lowest.
func _slab(x: float, z: float, w := 1.75, d := 1.3) -> void:
	var s := _span(Vector3(x, 0, z), w, d)
	var top := s.y + 0.05
	var deep := top - s.x + 0.22
	BeyondRocks._stone(rocks, rng, 3, BeyondRocks.Cut.SLAB, Transform3D(Basis(Vector3.UP, rng.randfn(0, 0.1)) * Basis.from_scale(Vector3(w * 0.64, deep * 0.62, d * 0.66)), Vector3(x, top - deep * 0.5, z)))
	var sh := BoxShape3D.new()
	sh.size = Vector3(w, deep, d)
	tm.add_shape(sh, Transform3D(Basis(), Vector3(x, top - deep * 0.5, z)), "stone")
	chest = Vector3(x, top, z)


## A natural stone with its foot well under the lowest ground beneath it.
func _bedded(x: float, z: float, s: Vector3, detail := 3, cut := BeyondRocks.Cut.SPLIT, solid := true) -> void:
	var low := _span(Vector3(x, 0, z), s.x * 1.5, s.z * 1.5).x
	var p := Vector3(x, low + s.y * 0.62, z)
	# lies the way it was measured: turned any way, a long one behind the chest swallowed it
	var turn := Basis.from_euler(Vector3(rng.randfn(0, 0.12), (PI if rng.randf() < 0.5 else 0.0) + rng.randfn(0, 0.1), rng.randfn(0, 0.12)))
	BeyondRocks._stone(rocks, rng, detail, cut, Transform3D(turn * Basis.from_scale(s), p))
	if solid:
		_block(p, s * 1.5)


func _block(p: Vector3, size: Vector3, turn := Basis()) -> void:
	var sh := BoxShape3D.new()
	sh.size = size
	tm.add_shape(sh, Transform3D(turn, p), "stone")


## What the region lets grow, or lie, at the foot of things.
func _tuft(x: float, z: float, span := 0.7, count := 5) -> void:
	if biome in GREEN:
		weeds(Vector3(x, 0, z), span, count, ["bush", "spikes", "flowers"] if biome != B.MIREFEN else ["bush", "spikes"])
		return
	for k in 3:
		var s := rng.randf_range(0.1, 0.3)
		loose(_at(x + rng.randfn(0, span * 0.6), z + rng.randfn(0, span * 0.6), s * 0.1), Vector3(s, s * 0.7, s * 0.8), 1, BeyondRocks.Cut.WORN if biome != B.ASHEN else BeyondRocks.Cut.SPLIT)
	if biome == B.SHIMMER:
		CrystalCluster.into_town_mesh(tm, _at(x, z, -0.05), Vector3(rng.randfn(0, 0.25), 1, rng.randfn(0, 0.25)), 0.13, 0.8, "violet", rng.randi())
	elif biome == B.BADLANDS:
		weeds(Vector3(x, 0, z), span, 2, ["spikes"])


## Boulders that rolled together, one of them lying across the others.
func _boulders() -> void:
	_slab(0, -0.4)
	var y := chest.y
	_bedded(-1.95, -0.4, Vector3(1.25, 1.55, 1.6))
	_bedded(2.0, -0.3, Vector3(1.3, 1.75, 1.45), 3, BeyondRocks.Cut.WORN)
	_bedded(0.1, -2.3, Vector3(2.0, 1.9, 1.2))
	loose(Vector3(0.1, y + 2.25, -0.95), Vector3(2.35, 0.55, 1.55), 3, BeyondRocks.Cut.SLAB)
	_block(Vector3(0.1, y + 2.25, -0.95), Vector3(3.6, 0.7, 2.3))
	_bedded(1.75, 1.45, Vector3(0.6, 0.5, 0.55), 2)
	_tuft(-1.5, 1.4)
	_tuft(1.1, 1.7, 0.4, 3)


func _skin(rings: Array, key: String, grain := 1.0) -> void:
	Shapes.skin(tm, rings, key, grain)


## What is left of a great tree. Its roots are the trunk itself, spreading and
## running down into the ground; the rot has eaten a hollow between two of
## them, and there the chest stands.
func _great_stump() -> void:
	_slab(0, -0.75, 1.5, 1.15)
	var c := _at(0, -1.3)
	const N := 72
	var roots := []        # [angle, half width, reach]
	for a: float in [0.78, 1.55, 2.35, 3.1, 3.9, 4.75, 5.5]:
		roots.append([a + rng.randfn(0, 0.08), rng.randf_range(0.17, 0.25), rng.randf_range(2.5, 3.5)])
	var ph := rng.randf() * TAU
	var tall := rng.randf_range(2.5, 3.0)
	var rows := [-0.7, -0.25, 0.0, 0.14, 0.3, 0.5, 0.75, 1.05, 1.4, 1.8, 2.2, tall]
	var rings := []
	for j in rows.size():
		var h: float = rows[j]
		var ring := []
		for k in N:
			var a := -TAU * k / N      # 0 looks along +Z, out of the hollow
			var d := Vector3(sin(a), 0, cos(a))
			var r := 1.42 + 0.16 * exp(-h * 1.4) + 0.05 * sin(a * 9.0 + ph) + 0.035 * sin(a * 17.0 + ph * 2.0 + h)
			for q: Array in roots:
				var off := absf(wrapf(a - float(q[0]) - 0.05 * sin(h * 2.0 + ph), -PI, PI))
				r += exp(-pow(off / (float(q[1]) * (1.0 + 0.4 * exp(-maxf(h, 0.0) * 2.0))), 2.0)) * (float(q[2]) - 1.5) * 0.62 * exp(-maxf(h, 0.0) * 2.3)
				r += 0.10 * exp(-pow(off / 0.2, 2.0))      # and they still show higher up
			var p := c + d * r
			p.y = lerpf(_g(p.x, p.z), c.y, smoothstep(0.0, 0.9, h)) + h
			if j == rows.size() - 1:      # broken, not sawn
				p.y += 0.28 * sin(a * 2.0 + ph) + 0.16 * sin(a * 7.0 + ph) + 0.13 * sin(a * 19.0)
			# the hollow: pushed straight in from the front, an arch at the top
			var arch := 1.0 - smoothstep(0.62, 1.0, sqrt(pow((p.x - c.x) / 1.4, 2.0) + pow(maxf(h, 0.0) / 1.95, 2.0)))
			if d.z > 0.0:
				p.z -= arch * maxf(p.z + 1.62, 0.0)
			ring.append(p)
		rings.append(ring)
	var hole := func(j: int, k: int) -> bool:      # the hollow's own walls are dark with rot
		var p: Vector3 = rings[j][k]
		return j > 0 and cos(TAU * k / N) > 0.0 and absf(p.x - c.x) < 1.05 and float(rows[j]) < 1.65 and p.z < c.z + 0.75
	Shapes.skin(tm, rings, "great_bark", 1.0, hole)
	Shapes.skin(tm, rings, "bark", 0.6, func(j: int, k: int) -> bool: return not hole.call(j, k))
	# dark wood behind the torn lip, so no chink shows the sky
	var back := [Vector3(-1.3, -0.3, -0.42), Vector3(1.3, -0.3, -0.42), Vector3(1.3, 2.1, -0.42), Vector3(-1.3, 2.1, -0.42)]
	tm.quad(c + back[0], c + back[1], c + back[2], c + back[3], "bark", [Vector2(0, 0), Vector2(1.5, 0), Vector2(1.5, 1.4), Vector2(0, 1.4)], [Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK])
	# down into the rotten heart
	var inside := [rings[-1]]
	for q: Array in [[0.86, -0.12], [0.76, -0.55], [0.45, -0.72], [0.0, -0.78]]:
		var ring := []
		for k in N:
			var o: Vector3 = (rings[-1][k] as Vector3) - c
			ring.append(c + Vector3(o.x * float(q[0]), lerpf(o.y, tall, 0.35 if q[0] > 0.8 else 0.85) + float(q[1]), o.z * float(q[0])))
		inside.append(ring)
	_skin(inside, "bark", 0.6)
	# where each root leaves the trunk it runs on, thinner, and goes under
	for q: Array in roots:
		var d := Vector3(sin(q[0]), 0, cos(q[0]))
		var side := Vector3(d.z, 0, -d.x) * rng.randf_range(-0.75, 0.75)
		var reach: float = q[2]
		var way := []
		for t: Array in [[0.24, 0.32], [0.55, 0.1], [0.85, 0.0], [1.1, -0.05], [1.32, -0.22]]:
			var p: Vector3 = c + d * reach * float(t[0]) + side * pow(float(t[0]), 2.0)
			p.y = _g(p.x, p.z) + float(t[1])
			way.append(p)
		tm.tube(way, [0.4, 0.33, 0.23, 0.14, 0.05], "great_bark", 9)
	# solid all round the hollow
	_block(c + Vector3(-1.2, 1.2, 0.35), Vector3(0.6, 2.6, 1.6))
	_block(c + Vector3(1.2, 1.2, 0.35), Vector3(0.6, 2.6, 1.6))
	_block(c + Vector3(0, 1.2, -0.75), Vector3(2.4, 2.6, 1.5))
	_block(c + Vector3(0, 2.15, 0.3), Vector3(2.4, 0.7, 1.7))
	for k in 3:
		var a: float = float(roots[[1, 5, 6][k]][0]) + 0.36
		var p := _at(c.x + sin(a) * rng.randf_range(2.0, 2.4), c.z + cos(a) * rng.randf_range(2.0, 2.4))
		Shapes.toadstools(tm, p, rng.randf_range(0.22, 0.38), "mushroom_cap", rng, _g)
	_tuft(1.75, 0.9, 0.5, 5)
	_tuft(-1.9, 0.5, 0.5, 4)
	_tuft(c.x - 1.6, c.z - 1.8, 0.9, 5)


## A hollow trunk lying where it fell, the chest in its mouth, its torn root
## plate at the far end.
func _hollow_log() -> void:
	_slab(0, -0.75, 1.45, 1.1)
	const N := 40
	const LONG := 6.6
	var ph := rng.randf() * TAU
	var y0 := chest.y + 0.86
	var y1 := minf(_g(0, -LONG) + 1.0, y0 + 0.5)
	var axis := Vector3(0, y1 - y0, -LONG)
	var ring_at := func(t: float, r: float, ragged: float) -> Array:
		var ring := []
		for k in N:
			var a := TAU * k / N
			var knot := 0.05 * sin(a * 6.0 + ph + t * 1.5) + 0.03 * sin(a * 13.0 + ph * 2.0 + t * 3.0) + 0.13 * exp(-pow(wrapf(a - 2.2, -PI, PI) / 0.4, 2.0) - pow((t - 0.55) * 7.0, 2.0))
			var torn := ragged * (0.32 * sin(a * 3.0 + ph) + 0.2 * sin(a * 8.0 + ph) + 0.14 * sin(a * 17.0))
			ring.append(Vector3(0, y0, 0.15) + axis * t + Vector3(cos(a) * (r + knot), sin(a) * (r + knot) * 0.96, torn))
		return ring
	var out := []
	for q: Array in [[0.0, 1.06, 1.0], [0.06, 1.08, 0.3], [0.25, 1.1, 0.0], [0.45, 1.09, 0.0], [0.6, 1.12, 0.0], [0.8, 1.17, 0.0], [0.93, 1.34, 0.0], [1.0, 1.6, 0.0], [1.03, 1.2, 0.0], [1.02, 0.5, 0.0], [1.0, -0.12, 0.0]]:
		out.append(ring_at.call(q[0], q[1], q[2]))
	_skin(out, "great_bark")
	var hollow := []
	for q: Array in [[0.56, 0.0, 0.0], [0.55, 0.3, 0.0], [0.5, 0.78, 0.0], [0.25, 0.9, 0.0], [0.06, 0.93, 0.3], [0.0, 1.06, 1.0]]:
		hollow.append(ring_at.call(q[0], q[1], q[2]))
	_skin(hollow, "bark", 0.6)
	# the root plate, still fanned out
	var hub := Vector3(0, y0, 0.15) + axis * 0.985
	for k in 11:
		var a := TAU * k / 11.0 + rng.randfn(0, 0.13)
		var d := Vector3(cos(a), sin(a), 0)
		var turn := Vector3(-d.y, d.x, 0) * rng.randf_range(-0.7, 0.7)
		var far := rng.randf_range(1.9, 2.9)
		var way := [hub + d * 0.7, hub + d * 1.35 + Vector3(0, 0, -0.1), hub + d * lerpf(1.35, far, 0.5) + turn * 0.35 + Vector3(0, 0, rng.randfn(-0.2, 0.15)), hub + d * far + turn + Vector3(0, 0, rng.randfn(-0.25, 0.3))]
		tm.tube(way, [0.42, 0.3, 0.17, 0.035], "great_bark", 8)
	var stub := Vector3(0, y0, 0.15) + axis * 0.55
	tm.tube([stub + Vector3(-0.5, 0.75, 0), stub + Vector3(-0.85, 1.3, 0.1), stub + Vector3(-1.05, 1.95, 0.35)], [0.27, 0.2, 0.1], "great_bark", 9)
	for sx: float in [-1.0, 1.0]:
		_block(Vector3(sx * 1.02, (y0 + y1) * 0.5, -LONG * 0.5), Vector3(0.28, 1.7, LONG))
	_block(Vector3(0, (y0 + y1) * 0.5 + 1.0, -LONG * 0.5), Vector3(1.9, 0.25, LONG))
	_block(Vector3(0, (y0 + y1) * 0.5, -LONG * 0.62), Vector3(2.0, 1.9, LONG * 0.7))
	if biome in GREEN:
		for k in 3:
			var z := -1.6 - k * 1.5
			Shapes.toadstools(tm, _at([1.35, -1.4, 1.3][k], z), rng.randf_range(0.16, 0.3), "mushroom_cap", rng, _g)
	_tuft(1.5, 0.6, 0.5, 5)
	_tuft(-1.5, -2.4, 0.8, 5)
	_tuft(1.5, -4.2, 0.8, 4)


## A shelf in a slope, rock over it, broken steps up from below.
func _ledge() -> void:
	_slab(0, -0.55, 2.6, 1.9)
	var y := chest.y
	var low := _span(Vector3(0, 0, 0), 3.4, 2.6).x
	loose(Vector3(0, (y + low) * 0.5 - 0.45, 0.05), Vector3(2.3, (y - low) * 0.5 + 0.42, 1.55), 3, BeyondRocks.Cut.SPLIT)      # what the shelf rests on
	_bedded(0, -2.7, Vector3(2.5, maxf(2.0, y - _g(0, -2.7) + 1.6), 1.2))
	_bedded(-2.35, -1.1, Vector3(1.0, y - low + 1.0, 1.5))
	_bedded(2.4, -0.9, Vector3(1.05, y - low + 0.8, 1.6), 3, BeyondRocks.Cut.WORN)
	loose(Vector3(0.0, y + 2.45, -1.35), Vector3(2.7, 0.6, 1.7), 3, BeyondRocks.Cut.SLAB)
	_block(Vector3(0, y + 2.45, -1.35), Vector3(4.0, 0.7, 2.4))
	var foot := 3.4 + maxf(y - _g(0, 3.6), 0.0) * 0.6
	var gz := _g(0, foot)
	if gz < y - 0.3:
		var n := clampi(int((y - gz) / 0.32), 2, 12)
		for k in n:
			var t := (k + 0.5) / n
			var p := Vector3(rng.randfn(0, 0.08), lerpf(y, gz, t) - 0.02, lerpf(0.75, foot, t))
			var deep := maxf(p.y - _span(p, 1.6, 0.8).x + 0.25, 0.3)
			stone(Transform3D(Basis(Vector3.UP, rng.randfn(0, 0.09)), p - Vector3(0, deep * 0.5, 0)), Vector3(rng.randf_range(1.3, 1.7), deep, (foot - 0.75) / n + 0.2), Stones.cut_key(look[1] if look[1] in ["stone", "stone_dark", "stone_mire", "stone_moss", "stone_sand"] else look[0]), 0.09)
		var a := Vector3(0, y, 0.4)
		var b := Vector3(0, gz, foot + 0.2)
		var dir := (b - a).normalized()
		var turn := Basis(Vector3.RIGHT, dir.cross(Vector3.RIGHT).normalized() * -1.0, dir)
		if turn.y.y < 0.0:
			turn = Basis(-turn.x, -turn.y, turn.z)
		_block((a + b) * 0.5 - turn.y * 0.1, Vector3(1.6, 0.2, a.distance_to(b)), turn)
	_tuft(-1.7, 1.3, 0.5, 4)
	_tuft(1.9, 1.2, 0.5, 4)


## The one corner of a house that still stands, and the column that fell.
func _corner() -> void:
	_slab(-0.45, -0.6)
	var back := Vector3(-2.35, _span(Vector3(0, 0, -1.7), 4.6, 0.6).x, -1.75)
	var left := Vector3(-2.35, _span(Vector3(-2.3, 0, 0), 0.6, 3.6).x, -1.75)
	lay(4.4, along(back, back + Vector3(4.4, 0, 0)), 0.55, broken(4.4, [3.1, 2.7, 1.7, 0.8], 0.35), [[1.75, 0.3, 1.25, 2.1, true]], {"course": 0.4})
	lay(3.3, along(left, left + Vector3(0, 0, 3.3)), 0.55, broken(3.3, [3.0, 1.9, 1.3, 0.5], 0.35), [], {"course": 0.4})
	# drums of the column, still nearly in line
	const key := "ancient_smooth"
	var p := Vector3(1.35, 0, 1.75)
	var d := Vector3(1, 0, -0.55).normalized()
	for k in 3:
		var l: float = [1.15, 0.95, 0.75][k]
		var r := 0.36 - k * 0.012
		var m := p + d * l * 0.5
		var low := minf(_g(p.x, p.z), _g(p.x + d.x * l, p.z + d.z * l))
		var turn := Basis(Vector3.UP, atan2(-d.z, d.x) + rng.randfn(0, 0.12)) * Basis(Vector3.BACK, -PI * 0.5)
		var mid := Vector3(m.x, low + r * 0.72, m.z)
		tm.push(Transform3D(turn, mid - turn.y * l * 0.5))
		tm.lathe(Vector3.ZERO, [Vector2(0, 0), Vector2(r - 0.05, 0), Vector2(r, 0.05), Vector2(r * 1.02, l * 0.5), Vector2(r, l - 0.05), Vector2(r - 0.05, l), Vector2(0, l)], 18, key)
		tm.pop()
		pole_shape(mid - turn.y * l * 0.5, mid + turn.y * l * 0.5, r)
		p += d * (l + rng.randf_range(0.1, 0.28))
	rubble(Vector3(1.7, 0, -1.4), 0.9, 7, 0.25)
	rubble(Vector3(-2.3, 0, 1.9), 0.6, 4, 0.15)
	_tuft(-1.6, 1.5)
	_tuft(1.0, -2.6, 0.7, 4)


## A cart that went over, its load spilled, the chest in the lee of its bed.
func _overturned() -> void:
	_slab(-0.35, -0.6, 1.6, 1.2)
	var foot := _span(Vector3(1.0, 0, -0.6), 1.6, 2.6).x
	cart(Transform3D(Basis(Vector3.UP, rng.randfn(0, 0.06)) * Basis(Vector3.BACK, 1.2), Vector3(1.75, foot + 0.78, -0.7)), 1)
	wheel(Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, -PI * 0.5 + 0.07), _at(-1.9, 1.25, 0.09)), 0.62, rng.randi_range(1, 4))
	for k in 2:
		_spilled(_at([-1.95, 1.35][k] + rng.randfn(0, 0.15), [-1.5, 1.5][k]), k)
	for k in 3:
		var c := _at(-1.4 + rng.randfn(0, 0.4), 0.3 + rng.randfn(0, 0.5), 0.04)
		var a := rng.randf() * TAU
		var d := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.3, 0.55)
		board(c - d, c + d + Vector3(0, 0.04, 0), rng.randf_range(0.13, 0.2), 0.03, Vector3.UP)
	_tuft(-1.0, 1.9)
	_tuft(2.4, -1.6, 0.8, 4)


## A tall cairn somebody built to find the place again.
func _marked_cairn() -> void:
	_slab(0, 0, 1.5, 1.1)
	var p := _at(0, -1.5)
	var y := stack(p, 1.15, 8)
	for k in 9:
		var a := TAU * k / 9.0 + rng.randfn(0, 0.2)
		var s := rng.randf_range(0.2, 0.46)
		var q := _at(cos(a) * rng.randf_range(1.35, 1.8), -1.5 + sin(a) * rng.randf_range(1.2, 1.6), s * 0.15)
		if q.z > -0.75 and absf(q.x) < 1.0:
			continue
		loose(q, Vector3(s, s * 0.75, s * 0.85), 2, BeyondRocks.Cut.WORN, true)
	var foot := p + Vector3(0.5, minf(y * 0.55, 1.4), 0.15)
	var tip := foot + Vector3(0.25, 1.5, 0.1)
	pole(foot, tip, 0.035, 0.022, "pole_grey", null, 7, 0.05)
	_pennant(tip - Vector3(0, 0.05, 0), 0.75, "old_cloth_red")
	_tuft(-1.3, 0.3, 0.4, 4)


## A crevice between frozen rocks, drifted half shut.
func _crevice() -> void:
	_slab(0, -0.7)
	var y := chest.y
	_bedded(-2.05, -0.9, Vector3(1.35, 2.3, 1.9))
	_bedded(2.05, -0.8, Vector3(1.3, 2.05, 1.9))
	_bedded(0, -2.9, Vector3(2.3, 2.2, 1.1))
	loose(Vector3(0, y + 2.35, -1.2), Vector3(2.4, 0.6, 1.7), 3, BeyondRocks.Cut.SLAB)
	_block(Vector3(0, y + 2.35, -1.2), Vector3(3.6, 0.8, 2.4))
	for k in 5:      # ice grown at the mouth
		var sx := -1.0 if k % 2 else 1.0
		var x := sx * rng.randf_range(1.15, 1.75)
		var z := rng.randf_range(0.5, 1.15)
		CrystalCluster.into_town_mesh(tm, _at(x, z, -0.1), Vector3(sx * rng.randf_range(0.1, 0.4), 1, rng.randf_range(0.0, 0.3)), rng.randf_range(0.12, 0.24), rng.randf_range(0.7, 1.9), "ice", rng.randi())
	for k in 9:
		var x := -1.0 + k * 0.25 + rng.randfn(0, 0.05)
		Shapes.drip(tm, Vector3(x, y + 2.2, -0.45 + rng.randfn(0, 0.08)), rng.randf_range(0.2, 0.7), -1.0, "ice_block", rng)


## Crystals grown together over the chest.
func _druse() -> void:
	_slab(0, -0.4)
	_bedded(0, -2.35, Vector3(1.7, 1.1, 0.95))
	for k in 9:
		var a := PI + (k - 4) * 0.56
		var d := Vector3(sin(a), 0, cos(a))
		var out := rng.randf_range(1.7, 2.2)
		var h := lerpf(3.6, 1.6, absf(k - 4) / 4.0) * rng.randf_range(0.85, 1.15)
		CrystalCluster.into_town_mesh(tm, _at(d.x * out, -0.5 + d.z * out, -0.3), (Vector3.UP - d * rng.randf_range(0.05, 0.5)).normalized(), h * rng.randf_range(0.11, 0.15), h, CrystalPalettes[1 if k % 4 == 1 else 0], rng.randi())
		var sh := CylinderShape3D.new()
		sh.radius = 0.4
		sh.height = 2.2
		tm.add_shape(sh, Transform3D(Basis(), _at(d.x * out, -0.5 + d.z * out, 0.9)), "stone")
	for k in 8:
		var a := rng.randf() * TAU
		var s := rng.randf_range(0.1, 0.28)
		loose(_at(cos(a) * 2.5, -0.4 + sin(a) * 2.3, s * 0.1), Vector3(s, s * 0.7, s), 1)
	lights.append([Vector3(0, chest.y + 1.6, -0.6), Color(0.75, 0.6, 1.0), 6.0, 0.9])
