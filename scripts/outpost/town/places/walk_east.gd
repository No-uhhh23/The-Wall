extends RefCounted
## Along the cliff walk east of the Lookout, where the town puts the wind to work: harps that it plays, the
## bathhouse's washing, and the nets that comb water out of the clouds.

const Kit := preload("res://scripts/outpost/town/places/kit.gd")
const J := Kit.J
const Stones := Kit.Stones
const TownWares := preload("res://scripts/outpost/town/town_wares.gd")
const HARPS := Vector2(58.0, 34.6)
const LINES := Vector2(97.0, 34.4)
const NETS := Vector2(204.0, 34.8)


static func draw(tm: TownMesh, h: Callable) -> void:
	_harps(tm, h)
	_lines(tm, h)
	_nets(tm, h)


## Five masts bent like ribs over a ring of stones, strung with gut and hung with pipes. No two sound alike.
static func _harps(tm: TownMesh, h: Callable) -> void:
	var r := J.dice(6100)
	for k in 5:
		var x := HARPS.x + (k - 2) * 2.1
		var tall: float = [3.9, 5.0, 6.2, 5.3, 4.1][k]
		var foot := Kit.on(h, x, HARPS.y + 1.1 - 0.35 * absf(k - 2), -0.2)
		var mast := Kit.limb(tm, [foot, foot + Vector3(0.03, tall * 0.35, 0.28), foot + Vector3(0, tall * 0.7, 0.05), foot + Vector3(-0.02, tall * 0.93, -0.75), foot + Vector3(0, tall, -1.75)], 0.13, 0.035, "timber_old", 600 + k, 10, 0.1, 0.5, 0.25)
		# stones wedged round the foot, a carved collar over them
		for q in 7:
			var a := TAU * q / 7.0
			Stones.block(tm, foot + Vector3(cos(a) * 0.3, 0.28, sin(a) * 0.3), Vector3(0.3, r.randf_range(0.26, 0.4), 0.24), "ancient_cut", Vector3(r.randfn(0, 7), 90 - rad_to_deg(a), r.randfn(0, 7)), 4, 0.12)
		for q in 5:
			var i := 4 + q
			var ring := []
			for e in 11:
				ring.append(mast[i] + Vector3(cos(TAU * e / 10.0), 0.02 * q, sin(TAU * e / 10.0)) * 0.15)
			var th := []
			th.resize(11)
			th.fill(0.02)
			tm.tube(ring, th, ["rope", "cloth_rust", "rope", "cloth_slate", "rope"][q], 4)
		# the bow it makes: strings from the crook down to a sill stone in front
		var tip := mast[mast.size() - 1]
		var sill := Kit.on(h, x, foot.z - 1.5, 0.0)
		Stones.block(tm, sill + Vector3(0, 0.16, 0), Vector3(0.75, 0.44, 0.42), "ancient_cut", Vector3(r.randfn(0, 3), r.randfn(0, 6), r.randfn(0, 3)), 5, 0.09)
		for q in 7:
			var top := mast[mast.size() - 2 - q]
			var low := sill + Vector3(-0.21 + q * 0.07, 0.38, 0.02 * (q % 2))
			tm.tube([top, low], [0.006, 0.006], "bone", 3)
			tm.tube([low - Vector3(0, 0.05, 0), low + Vector3(0, 0.07, 0)], [0.016, 0.012], "wood_dark", 5)
		# pipes of bone and clay hung from the tip, long to short, with a paddle that swings between them
		for q in 6:
			var a := TAU * q / 6.0
			var p := tip + Vector3(cos(a) * 0.12, -0.3, sin(a) * 0.12)
			var long := 0.7 - q * 0.08
			tm.tube([tip, p], [0.004, 0.004], "rope", 3)
			tm.lathe(p - Vector3(0, long, 0), [Vector2(0.018, 0), Vector2(0.03, 0.0), Vector2(0.027, 0.04), Vector2(0.024, long * 0.5), Vector2(0.028, long - 0.03), Vector2(0.018, long)], 9, ["bone", "clay", "verdigris"][k % 3])
		tm.tube([tip, tip - Vector3(0, 1.25, 0)], [0.005, 0.005], "rope", 3)
		J.turned(tm, tip - Vector3(0, 0.62, 0), [Vector2(0, 0), Vector2(0.05, 0.005), Vector2(0.05, 0.02), Vector2(0, 0.025)], 10, "wood")
		var f := tip - Vector3(0, 1.25, 0)
		J.cloth(tm, 2, 9, ["cloth_rust", "cloth_oat", "cloth_crimson", "cloth_slate", "cloth_moss"][k], [1, 0, 5, 1, 0][k], Vector2(0.24, 1.7), func(u: float, v: float) -> Vector3:
			return f + Vector3((u - 0.5) * 0.24 * (1.0 - 0.5 * v * v) + 0.1 * sin(v * 5.0 + k), -1.35 * v + 0.45 * v * v, -0.9 * v * v + 0.07 * sin(v * 9.0 + u * 2.0)), "lrb")
		tm.add_shape(TownMesh.cyl_shape(0.38, 2.4), Transform3D(Basis(), foot + Vector3(0, 1.1, 0)), "timber")
	# somewhere to listen from
	var b := Kit.on(h, HARPS.x, HARPS.y - 2.4)
	tm.push_at(b, 180.0)
	for sx: float in [-0.8, 0.8]:
		Stones.block(tm, Vector3(sx, 0.17, 0), Vector3(0.34, 0.44, 0.42), "ancient_cut", Vector3(0, r.randfn(0, 5), 0), 5, 0.09)
	Kit.limb(tm, [Vector3(-1.25, 0.46, 0), Vector3(-0.4, 0.49, 0.03), Vector3(0.5, 0.47, -0.02), Vector3(1.3, 0.49, 0.02)], 0.2, 0.17, "timber_old", 640, 10, 0.07, 0.2)
	tm.add_shape(TownMesh.box_shape(Vector3(2.6, 0.7, 0.45)), Transform3D(Basis(), Vector3(0, 0.3, 0)), "timber")
	tm.pop()


## Washing day at the bathhouse, every day. The wind does it for nothing.
static func _lines(tm: TownMesh, h: Callable) -> void:
	var r := J.dice(6200)
	var tops := []
	for k in 4:
		var x := LINES.x - 5.4 + k * 3.6
		var z := LINES.y + (0.7 if k % 2 else -0.5)
		var foot := Kit.on(h, x, z, -0.2)
		# forked poles, cut where a branch divided so the line has somewhere to lie
		var top := foot + Vector3(0.06 * sin(k * 2.0), 2.45 + 0.12 * (k % 2), 0.05)
		Kit.limb(tm, [foot, foot.lerp(top, 0.5) + Vector3(0.05, 0, 0.02), top], 0.062, 0.045, "bark", 650 + k, 8, 0.09, 0.5)
		for s: float in [-1.0, 1.0]:
			Kit.limb(tm, [top - Vector3(0, 0.05, 0), top + Vector3(0.02, 0.14, s * 0.1), top + Vector3(0.0, 0.36, s * 0.14)], 0.04, 0.022, "bark", 660 + k * 2 + int(s), 6, 0.08, 0.4)
		for q in 5:
			var a := TAU * q / 5.0
			Stones.block(tm, foot + Vector3(cos(a) * 0.2, 0.22, sin(a) * 0.2), Vector3(0.24, 0.2, 0.19), "ancient_cut", Vector3(r.randfn(0, 8), 90 - rad_to_deg(a), 0), 4, 0.12)
		tm.add_shape(TownMesh.cyl_shape(0.14, 2.4), Transform3D(Basis(), foot + Vector3(0, 1.2, 0)), "timber")
		tops.append(top + Vector3(0, 0.03, 0))
	for k in 3:
		var a: Vector3 = tops[k]
		var b: Vector3 = tops[k + 1]
		var line := Kit.rope(tm, a, b, 0.2, 0.009, "rope", 14)
		var on := func(t: float) -> Vector3:
			var i := clampi(int(t * 14.0), 0, 13)
			return line[i].lerp(line[i + 1], t * 14.0 - i)
		var t := 0.07
		var n := 0
		while t < 0.86:
			var kind: int = [0, 1, 0, 2, 1, 0][(k * 2 + n) % 6]
			var wide: float = [0.32, 0.17, 0.11][kind]      # share of the line
			var long: float = [1.55, 0.95, 0.6][kind]
			var t0 := t
			var gust := r.randf_range(0.5, 1.0)
			var ph := r.randf() * TAU
			var size := Vector2(a.distance_to(b) * wide, long)
			J.cloth(tm, 9 if kind == 0 else 5, 9, ["fresh_gauze", "fresh_teal", "fresh_gauze", "fresh_rose", "fresh_gold", "fresh_blue"][(k * 3 + n) % 6], [0, 5, 1, 0, 4][(n + k) % 5], size, func(u: float, v: float) -> Vector3:
				var p: Vector3 = on.call(t0 + u * wide)
				var belly := sin(PI * u) * sin(minf(v, 1.0) * PI * 0.62) * 0.42 * gust
				return p + Vector3(0.05 * sin(v * 4.0 + ph) * v, -long * v * (1.0 - 0.13 * gust * v), -(belly + 0.35 * gust * v * v + 0.05 * sin(u * 9.0 + v * 5.0 + ph) * v)), "lrb")
			for u: float in ([0.03, 0.5, 0.97] if kind == 0 else [0.06, 0.94]):      # pegs
				var p: Vector3 = on.call(t0 + u * wide)
				tm.tube([p + Vector3(0, 0.05, 0), p - Vector3(0, 0.06, 0)], [0.012, 0.015], "wood", 5)
			t += wide + r.randf_range(0.03, 0.08)
			n += 1
	var s := Kit.on(h, LINES.x + 2.1, LINES.y - 1.5)
	TownWares.basket(tm, s, "wool", r, 1.6)
	TownWares.bucket(tm, s + Vector3(-0.8, 0, 0.3))
	# the slab they beat it on, worn to a dish, with the bat left lying
	tm.push_at(Kit.on(h, LINES.x - 1.7, LINES.y - 1.6), 12.0)
	Stones.block(tm, Vector3(0, 0.34, 0), Vector3(1.5, 0.2, 0.8), "ancient_cut", Vector3(6, 0, 1), 7, 0.05)
	for x: float in [-0.5, 0.52]:
		Stones.block(tm, Vector3(x, 0.12, 0), Vector3(0.34, 0.32, 0.6), "stone_dark_cut", Vector3(0, x * 9.0, 0), 4, 0.1)
	J.beam(tm, Vector3(-0.4, 0.47, -0.05), Vector3(0.05, 0.47, 0.1), 0.13, 0.03, "wood", 690, {"arris": 0.01})
	J.beam(tm, Vector3(0.04, 0.47, 0.095), Vector3(0.26, 0.475, 0.17), 0.04, 0.03, "wood", 691, {"arris": 0.01})
	tm.add_shape(TownMesh.box_shape(Vector3(1.5, 0.45, 0.8)), Transform3D(Basis(), Vector3(0, 0.22, 0)), "stone")
	tm.pop()


## Tall frames of net along the edge. When the cloud comes up the cliff it beads on the threads and runs down
## to the gutter, and the gutter fills the cistern. The town drank from these before it found the stream.
static func _nets(tm: TownMesh, h: Callable) -> void:
	var r := J.dice(6300)
	var gutter_end := Vector3.ZERO
	for k in 3:
		var c := Vector2(NETS.x + (k - 1) * 4.7, NETS.y + 1.2 - 0.45 * absf(k - 1))
		var wide := 3.9
		var tall: float = [3.5, 4.1, 3.7][k]
		var turn := (k - 1) * -0.16
		var base := Kit.on(h, c.x, c.y, 0.0)
		tm.push(Transform3D(Basis(Vector3.UP, turn), base))
		var L := Vector3(-wide * 0.5, 0, 0)
		var R := Vector3(wide * 0.5, 0, 0)
		for p: Vector3 in [L, R]:
			var s := signf(p.x)
			Kit.limb(tm, [p + Vector3(0, -0.4, 0), p + Vector3(s * 0.05, tall * 0.5, 0.03), p + Vector3(0, tall + 0.35, 0)], 0.085, 0.055, "timber_old", 700 + k * 2 + int(s), 9, 0.09, 0.4, 0.2)
			Kit.limb(tm, [p + Vector3(s * 0.1, -0.3, -1.25), p + Vector3(s * 0.05, tall * 0.4, -0.55), p + Vector3(0, tall * 0.82, -0.03)], 0.055, 0.04, "pole_grey", 710 + k * 2 + int(s), 7, 0.08, 0.4)
			for q in 4:
				var a := TAU * q / 4.0
				Stones.block(tm, p + Vector3(cos(a) * 0.23, 0.08, sin(a) * 0.23), Vector3(0.28, 0.24, 0.22), "ancient_cut", Vector3(r.randfn(0, 8), 90 - rad_to_deg(a), 0), 4, 0.12)
			tm.add_shape(TownMesh.cyl_shape(0.16, tall), Transform3D(Basis(), p + Vector3(0, tall * 0.5, 0)), "timber")
		Kit.limb(tm, [L + Vector3(-0.35, tall, 0.07), Vector3(0, tall + 0.09, 0.09), R + Vector3(0.35, tall - 0.03, 0.07)], 0.05, 0.045, "pole_grey", 720 + k, 7, 0.08, 0.3)
		for p: Vector3 in [L, R]:
			var pts := []
			for q in 13:
				pts.append(p + Vector3(cos(q * 1.57) * 0.1, tall - 0.06 + q * 0.012, 0.04 + sin(q * 1.57) * 0.1))
			var th := []
			th.resize(13)
			th.fill(0.013)
			tm.tube(pts, th, "rope", 4)
		# the net: a slack diamond mesh, torn and mended, bellying in from the drop
		var at := func(u: float, v: float) -> Vector3:
			# tied up at five places and drawn in below, so that what it catches runs together over the gutter
			var pull := sin(PI * u) * sin(PI * clampf(v, 0.0, 1.0)) * 0.62
			var hang := 0.2 * absf(sin(PI * u * 4.0)) * pow(1.0 - v, 2.0) + 0.3 * sin(PI * u) * (1.0 - v)
			var wander := Vector3(sin(u * 37.0 + v * 23.0 + k), sin(u * 29.0 - v * 41.0 + k * 2.0), 0) * 0.022
			return Vector3((u - 0.5) * (wide - 0.2) * (1.0 - 0.62 * smoothstep(0.0, 1.0, v)), lerpf(tall - 0.05, 0.98, v) - hang, 0.05 - pull) + wander
		var nu := 15
		var nv := 12
		for way in 2:
			for q in range(-nv, nu + 1):
				var pts := []
				for e in nv + 1:
					var i := q + e if way == 0 else q + nv - e
					if i >= 0 and i <= nu and not (k == 1 and Vector2(i - 11, e - 4).length() < 1.6):
						pts.append(at.call(float(i) / nu, float(e) / nv))
					elif pts.size() > 1:
						break
					else:
						pts.clear()
				if pts.size() > 1:
					var th := []
					th.resize(pts.size())
					th.fill(0.007)
					tm.tube(pts, th, "rope", 3, true)
		for q in 5:
			var tie: Vector3 = at.call(q / 4.0, 0.0)
			Kit.rope(tm, tie, Vector3(tie.x * 1.02, tall + 0.06 * (1.0 - absf(q - 2) * 0.5), 0.09), 0.01, 0.012, "rope", 3)
		var head := []
		var head_th := []
		for e in 33:      # and the head rope it is knotted to
			head.append(at.call(e / 32.0, 0.0))
			head_th.append(0.013)
		tm.tube(head, head_th, "rope", 4)
		for s: float in [0.0, 1.0]:      # its edges, roped and held off to the posts
			var edge := []
			for e in nv + 1:
				edge.append(at.call(s, float(e) / nv))
			var th := []
			th.resize(nv + 1)
			th.fill(0.013)
			tm.tube(edge, th, "rope", 4)
			for e: int in [5, 9]:
				var to := Vector3((s - 0.5) * wide, tall * (1.0 - e / 14.0), 0.02)
				Kit.rope(tm, at.call(s, float(e) / nv), to, 0.06, 0.008, "rope", 4)
				Kit.rope(tm, to + Vector3(-0.09, 0.03, 0.02), to + Vector3(0.09, 0.03, 0.02), -0.06, 0.012, "rope", 4)
		if k == 1:      # the mend, in somebody's red wool
			for q in 5:
				var a: Vector3 = at.call((9.6 + q * 0.6) / nu, 2.6 / nv)
				var b: Vector3 = at.call((10.0 + q * 0.5) / nu, 5.6 / nv)
				tm.tube([a, b], [0.008, 0.008], "cloth_crimson", 3)
				tm.tube([at.call(9.5 / nu, (2.8 + q * 0.6) / nv), at.call(12.6 / nu, (2.7 + q * 0.65) / nv)], [0.008, 0.008], "cloth_crimson", 3)
		for q in 70:      # beads of water
			var p: Vector3 = at.call(r.randi_range(0, nu) / float(nu), r.randi_range(2, nv) / float(nv))
			tm.blob(p - Vector3(0, 0.02, 0), Vector3(0.014, 0.02, 0.014), "glass_clear", 5, 4)
		# the gutter: half a hollowed trunk, hung a little out of true so that it runs
		var fall := 0.12
		var up := func(x: float) -> float: return 0.83 - fall * (x / wide)
		J.sheet(tm, 8, 7, "timber_old", Vector3.UP, Vector2(wide + 0.5, 0.5), func(u: float, v: float) -> Vector3:
			var x := (u - 0.5) * (wide + 0.5)
			var a := PI * v
			return Vector3(x, float(up.call(x)) - sin(a) * 0.12, 0.02 - cos(a) * 0.14), true)
		J.sheet(tm, 8, 7, "bark", Vector3.DOWN, Vector2(wide + 0.5, 0.6), func(u: float, v: float) -> Vector3:
			var x := (u - 0.5) * (wide + 0.5)
			var a := PI * v
			return Vector3(x, float(up.call(x)) - sin(a) * 0.165, 0.02 - cos(a) * 0.175), true)
		for s: float in [-1.0, 1.0]:
			J.beam(tm, Vector3(-wide * 0.5 - 0.25, float(up.call(-wide * 0.5 - 0.25)) + 0.004, 0.02 + s * 0.158), Vector3(wide * 0.5 + 0.25, float(up.call(wide * 0.5 + 0.25)) + 0.004, 0.02 + s * 0.158), 0.036, 0.02, "timber_old", 730 + k, {"arris": 0.006, "parts": 3})
		tm.quad(Vector3(-wide * 0.5 - 0.2, float(up.call(-wide * 0.5)) - 0.07, 0.11), Vector3(wide * 0.5 + 0.2, float(up.call(wide * 0.5)) - 0.07, 0.11), Vector3(wide * 0.5 + 0.2, float(up.call(wide * 0.5)) - 0.07, -0.08), Vector3(-wide * 0.5 - 0.2, float(up.call(-wide * 0.5)) - 0.07, -0.08), "spring")
		gutter_end = tm.xf * Vector3(wide * 0.5 + 0.25, float(up.call(wide * 0.5 + 0.25)) - 0.08, 0.02)
		tm.pop()
	# the cistern it all ends in: staves of stone, hooped with iron, its lid slid half off
	var q := Kit.on(h, gutter_end.x + 0.75, gutter_end.z)
	tm.push_at(q)
	for ring in 3:
		var n := 9
		for k in n:
			var a := TAU * (k + 0.5 * (ring % 2)) / n
			Stones.block(tm, Vector3(cos(a) * 0.72, 0.08 + ring * 0.23, sin(a) * 0.72), Vector3(0.5, 0.225, 0.24), "ancient_cut", Vector3(0, 90 - rad_to_deg(a), 0), 4, 0.06)
	tm.cyl(Vector3(0, 0.5, 0), 0.62, 0.02, "spring", 18)
	tm.push_at(Vector3(0.32, 0.72, 0.22), 24.0, Vector3(3, 0, -5))
	J.slab(tm, J.disc(0.66, 18, 0.02, 7), 0.0, 0.06, "timber_old", 740)
	tm.pop()
	TownWares.bucket(tm, Vector3(-0.5, 0.0, -1.1))
	tm.tube([Vector3(-0.72, 0.66, 0), Vector3(-0.5, 0.6, 0), Vector3(-0.42, 0.52, 0)], [0.03, 0.026, 0.012], "glass_clear", 6)
	tm.add_shape(TownMesh.cyl_shape(0.88, 0.8), Transform3D(Basis(), Vector3(0, 0.4, 0)), "stone")
	tm.pop()
