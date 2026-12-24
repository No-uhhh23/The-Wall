extends RefCounted
## The duel ring's floor: raked sand, and set in it, level with it, the marks a duel is fought by. Two round
## floors where the two stand, each with the hollows ten thousand boots have left; the stone between them that
## nobody may cross before the word is given; round it a band of dark and pale stones, chasing each other.
## All of it lies flat, so nobody trips over it. No class_name on purpose: preload it.

const Kit := preload("res://scripts/outpost/town/places/kit.gd")
const J := Kit.J
const Stones := Kit.Stones
const W := preload("res://scripts/outpost/town/town_wares.gd")
const Art := preload("res://scripts/outpost/town/street_art.gd")
const AT := Vector2(-58.0, -112.0)


static func draw(tm: TownMesh, h: Callable) -> void:
	var r := J.dice(8100)
	var y := 0.0
	for k in 8:
		y = maxf(y, float(h.call(AT.x + cos(k * 0.785) * 6.0, AT.y + sin(k * 0.785) * 6.0)))
	tm.push(Transform3D(Basis(Vector3.UP, 0.0), Vector3(AT.x, y, AT.y)))
	# the band: two serpents of setts, one dark, one pale, winding round each other
	for row in 5:
		var rad := 9.05 + row * 0.42
		var n := int(TAU * rad / 0.62)
		for k in n:
			var a := TAU * (k + 0.5 * (row % 2)) / n
			if r.randf() < 0.05:
				continue
			var snake := sin(a * 8.0) * 1.05
			var d := absf(row - 2.0 - snake)
			var e := absf(row - 2.0 + snake)
			var mat := "ancient_dark"
			if minf(d, e) > 0.75:
				if r.randf() < 0.22:
					continue      # the ground between is only trodden stone, much of it gone under the sand
				mat = "ancient_cut"
			else:
				mat = "stone_dark_cut" if d < e else "stone_big_cut"
			Stones.block(tm, Vector3(cos(a) * rad, -0.05 + r.randf_range(-0.012, 0.008), sin(a) * rad), Vector3(0.39, 0.16, TAU * rad / n - 0.03), mat, Vector3(r.randfn(0, 1.2), -rad_to_deg(a) + r.randfn(0, 2.0), r.randfn(0, 1.2)), 2, 0.07)
	# the middle: a round stone with a slot for the blade that is planted while the two make their vows
	for k in 9:
		var a := TAU * k / 9.0
		Stones.block(tm, Vector3(cos(a) * 0.92, -0.05, sin(a) * 0.92), Vector3(0.6, 0.17, 0.6), "ancient_cut", Vector3(0, -rad_to_deg(a), 0), 3, 0.05)
	J.slab(tm, J.disc(0.62, 22, 0.012, 3), -0.15, 0.045, "ancient_slab", 4, 0.03)
	tm.box(Vector3(0, 0.044, 0), Vector3(0.24, 0.008, 0.055), "coal", Vector3(0, 20, 0), false)
	for k in 12:
		var a := TAU * k / 12.0
		tm.tube([Vector3(cos(a) * 0.3, 0.047, sin(a) * 0.3), Vector3(cos(a) * 0.52, 0.045, sin(a) * 0.52)], [0.012, 0.007], "ancient_dark", 4)
	# the two places, seven good strides apart: a round floor each, one dark and one pale, ringed in iron, and in it
	# the two hollows where everybody has stood. Behind each its beast looks over your shoulder at the other.
	for s: float in [-1.0, 1.0]:
		tm.push(Transform3D(Basis(Vector3.UP, 0.0 if s > 0.0 else PI), Vector3(0, 0, s * 5.4)))
		var mat := "stone_big_cut" if s > 0.0 else "slate_dressed"
		for ring in 3:
			var rad: float = [0.36, 0.86, 1.32][ring]
			var n: int = [5, 11, 17][ring]
			for k in n:
				var a := TAU * (k + 0.5 * (ring % 2)) / n
				if ring < 2 and absf(cos(a) * rad) < 0.62 and absf(sin(a) * rad) < 0.44:
					continue
				Stones.block(tm, Vector3(cos(a) * rad, -0.045, sin(a) * rad), Vector3(0.45, 0.17, TAU * rad / n - 0.025), mat, Vector3(r.randfn(0, 0.8), -rad_to_deg(a), r.randfn(0, 0.8)), 2, 0.05)
		Stones.block(tm, Vector3(0, -0.04, 0), Vector3(1.3, 0.17, 0.92), "trim_stone", Vector3(0, r.randfn(0, 1), 0), 6, 0.03)
		tm.tube(W._arc_v(Vector3.ZERO, 1.6, 36).map(func(v: Vector3) -> Vector3: return Vector3(v.x, 0.03, v.y)), W._radii(37, 0.035, 0.035), "iron_rust", 6)
		for side: float in [-1.0, 1.0]:      # the feet: one forward, both turned out, worn right into it
			tm.push(Transform3D(Basis(Vector3.UP, side * -0.32), Vector3(side * 0.28, 0.046, 0.06 - side * 0.17)))
			J.slab(tm, PackedVector2Array([Vector2(-0.075, 0.07), Vector2(0.07, 0.07), Vector2(0.125, -0.12), Vector2(0.115, -0.25), Vector2(0.02, -0.35), Vector2(-0.08, -0.31), Vector2(-0.12, -0.14)]), -0.05, 0.004, "bark", 6, 0.004)
			J.slab(tm, PackedVector2Array([Vector2(-0.075, 0.11), Vector2(0.075, 0.11), Vector2(0.09, 0.22), Vector2(0.0, 0.29), Vector2(-0.09, 0.22)]), -0.05, 0.004, "bark", 7, 0.004)
			tm.pop()
		for k in 7:      # a line of pale points from here to the middle: the way you look
			J.turned(tm, Vector3(0, 0.0, -1.95 - k * 0.34), [Vector2(0.075 - 0.005 * k, 0), Vector2(0.07 - 0.005 * k, 0.03), Vector2(0, 0.036)], 9, "brass")
		# the beast, on a post outside the band, where a second holds the cloaks
		tm.push_at(Vector3(0, 0, 6.05))
		Stones.block(tm, Vector3(0, 0.12, 0), Vector3(0.8, 0.46, 0.8), "ancient_cut", Vector3(0, 4, 0), 4, 0.06)
		J.beam(tm, Vector3(0, 0.2, 0), Vector3(0, 1.75, 0), 0.34, 0.34, "timber_old", 8150 + int(s), {"arris": 0.06})
		for q: float in [0.6, 1.4]:
			tm.tube([Vector3(0, q, 0), Vector3(0, q + 0.09, 0)], [0.23, 0.23], "iron_rust", 4)
		tm.push(Transform3D(Basis(Vector3.UP, PI), Vector3(0, 1.85, 0)))
		Art._beast_head(tm, Transform3D(), 1.15, "timber_old", 0 if s > 0.0 else 2)
		tm.pop()
		for q: float in [-1.0, 1.0]:
			tm.tube([Vector3(q * 0.17, 1.25, 0), Vector3(q * 0.4, 1.31, 0)], [0.026, 0.02], "timber_old", 6)
		W.cloak_on_peg(tm, Vector3(0.36, 1.3, 0.02), 0, "cloth_wine" if s > 0.0 else "cloth_slate")
		tm.add_shape(TownMesh.box_shape(Vector3(0.5, 2.2, 0.5)), Transform3D(Basis(), Vector3(0, 1.0, 0)), "timber")
		tm.pop()
		tm.pop()
	# what was fought here: a snapped blade, a few long scars, a dark place or two that will not rake out
	tm.box(Vector3(6.9, 0.03, -3.1), Vector3(0.42, 0.008, 0.05), "iron_rust", Vector3(2, 34, 3), false)
	tm.pop()
