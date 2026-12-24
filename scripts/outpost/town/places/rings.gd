extends RefCounted
## The two stone rings at the ends of the town. In the east the listeners: hooded people of stone who lean in
## to hear something under the grass, and one who has turned round. In the west sixteen doors with no house
## behind them; fifteen stand open. No class_name on purpose: preload it.

const Kit := preload("res://scripts/outpost/town/places/kit.gd")
const Giants := preload("res://scripts/outpost/town/giants.gd")
const Old := preload("res://scripts/outpost/town/places/old_giants.gd")
const J := Kit.J
const Stones := Kit.Stones
const LISTENERS := Vector2(230, -132)
const DOORS := Vector2(-240, -128)


static func draw(tm: TownMesh, h: Callable) -> void:
	_listeners(tm, h)
	_doors(tm, h)


## Someone in a long cloak, cut from one stone and rained on for a thousand years. Faces +Z, foot at the origin.
static func hooded(tm: TownMesh, tall: float, seed_value: int, hands := 0) -> void:
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.frequency = 0.8
	var bow := 0.16 + 0.1 * noise.get_noise_1d(4.0)      # how far the head hangs forward
	# [height, half across, half deep, forward] for one a metre tall
	var rows := [[-0.12, 0.25, 0.21, 0.0], [0.0, 0.245, 0.205, 0.0], [0.2, 0.205, 0.17, 0.0], [0.45, 0.19, 0.155, 0.01], [0.62, 0.21, 0.15, 0.03], [0.7, 0.2, 0.14, 0.05], [0.755, 0.135, 0.125, 0.08], [0.8, 0.12, 0.135, 0.11], [0.87, 0.125, 0.15, 0.14], [0.94, 0.095, 0.12, 0.135], [0.99, 0.045, 0.06, 0.1], [1.0, 0.0, 0.0, 0.09]]
	var n := 40
	J.sheet(tm, 46, n, Giants.SKIN, Vector3.LEFT, Vector2(1.5, 1.1) * tall, func(u: float, v: float) -> Vector3:
		var y := lerpf(-0.12, 1.0, 1.0 - pow(1.0 - v, 1.25))
		var g := Vector3.ZERO
		for k in rows.size() - 1:
			if y <= rows[k + 1][0] + 0.0001:
				var t := smoothstep(0.0, 1.0, clampf((y - rows[k][0]) / (rows[k + 1][0] - rows[k][0]), 0.0, 1.0))
				g = Vector3(rows[k][1], rows[k][2], rows[k][3]).lerp(Vector3(rows[k + 1][1], rows[k + 1][2], rows[k + 1][3]), t)
				break
		var a := u * TAU
		var sn := sin(a)
		var c := cos(a)
		# folds from the shoulders down, deeper toward the hem
		var fold := 0.075 * smoothstep(0.68, 0.1, y) * sin(a * 11.0 + 1.6 * sin(a * 3.0 + seed_value) + y * 2.0)
		var front := maxf(c, 0.0)
		var p := Vector3(sn * g.x * (1.0 + fold), y, c * g.y * (1.0 + fold) + g.z * bow / 0.16)
		# the cloak meets in front, the hood is hollow
		p.z -= 0.035 * Giants._hump(p.x, 0.018) * smoothstep(0.7, 0.6, y) * front
		var hollow := Giants._in(Vector2(p.x * 1.15, (y - 0.862) * 0.86).length(), 0.066, 0.016) * smoothstep(0.2, 0.6, c)
		p.z -= 0.13 * hollow
		p *= 1.0 + 0.03 * noise.get_noise_3dv(p * 6.0)
		return p * tall)
	# a face far back in it, as good as gone
	tm.blob(Vector3(0, 0.853, 0.2 * bow / 0.16 - 0.055) * tall, Vector3(0.05, 0.066, 0.035) * tall, "ancient_smooth", 12, 8)
	if hands == 1:      # one hand up behind the hood
		tm.push(Transform3D(Basis(Vector3.UP, 0.5) * Basis(Vector3.BACK, 0.3), Vector3(0.17, 0.79, 0.09) * tall))
		Giants.hand(tm, 0.085 * tall, [0.4, 0.4, 0.4, 0.4], 0.1, 1.5, seed_value, [1.0, 1.0, 1.0, 1.0], -1.0)
		tm.pop()
	elif hands == 2:      # both flat on the breast
		for sx: float in [-1.0, 1.0]:
			tm.push(Transform3D(Basis(Vector3.BACK, sx * 1.05) * Basis(Vector3.UP, PI), Vector3(sx * 0.1, 0.535, 0.185) * tall))
			Giants.hand(tm, 0.08 * tall, [0.1, 0.1, 0.1, 0.1], 0.2, 0.7, seed_value + int(sx), [1.0, 1.0, 1.0, 1.0], sx)
			tm.pop()
	tm.add_shape(TownMesh.cyl_shape(0.2 * tall, tall), Transform3D(Basis(), Vector3(0, tall * 0.5, 0.01 * tall)), "stone")


static func _listeners(tm: TownMesh, h: Callable) -> void:
	var low := Old.frame(tm, h, LISTENERS, 0.0)
	var r := J.dice(2525)
	for k in 10:
		var a := TAU * k / 10.0 + 0.2
		if k == 7:
			continue      # the way in, where one is missing
		var d := 5.5 + r.randf_range(-0.25, 0.25)
		var p := Vector3(sin(a) * d, 0, cos(a) * d)
		p.y = low.call(p.x, p.z)
		var tall: float = [3.3, 2.9, 3.6, 3.1, 1.75, 3.4, 3.0, 0.0, 3.5, 3.2][k]
		var turn := a + PI
		if k == 2:
			turn = a - 0.35      # this one has stopped listening, and looks out over the town
		if k == 6:      # and this one lies on its face with its ear to the ground
			tm.push(Transform3D(Basis(Vector3.UP, turn + 0.3) * Basis(Vector3.RIGHT, deg_to_rad(88)), p + Vector3(0, 0.3, 0) - Vector3(sin(turn + 0.3), 0, cos(turn + 0.3)) * 1.6))
			hooded(tm, tall, 90 + k, 0)
			tm.pop()
			continue
		tm.push(Transform3D(Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, deg_to_rad(3.0 if k == 2 else r.randf_range(7, 13))) * Basis(Vector3.BACK, r.randfn(0, 0.05)), p - Vector3(0, 0.08, 0)))
		hooded(tm, tall, 90 + k, [1, 2, 0, 1, 0, 2, 0, 0, 1, 2][k])
		tm.pop()
		for q in 4:
			var b := r.randf() * TAU
			var s := r.randf_range(0.25, 0.5)
			var e := p + Vector3(sin(b), 0, cos(b)) * tall * 0.25
			Stones.block(tm, Vector3(e.x, float(low.call(e.x, e.z)) + s * 0.1, e.z), Vector3(s * 1.2, s * 0.55, s), "ancient_cut", Vector3(r.randf_range(-14, 14), r.randf() * 360.0, r.randf_range(-14, 14)), 3, 0.12)
	# what they listen to: a round lid of stone in the grass, eight pieces, cracked, with something once let into it
	for ring: Array in [[2.15, 14, 0.62], [1.42, 9, 0.7], [0.68, 5, 0.66]]:
		for k in ring[1]:
			var a: float = TAU * (k + 0.5) / ring[1]
			var p := Vector3(sin(a) * ring[0], 0, cos(a) * ring[0])
			if ring[1] == 14 and k in [3, 4, 9]:
				tm.herb("daisy" if k == 9 else "meadow", Vector3(p.x, low.call(p.x, p.z), p.z), 0.8, a, Color(0.93, 0.92, 0.86))
				continue
			Stones.block(tm, Vector3(p.x, float(low.call(p.x, p.z)) + 0.02, p.z), Vector3(TAU * ring[0] / ring[1] - 0.05, 0.2, ring[2]), "ancient_cut", Vector3(r.randfn(0, 1.4), rad_to_deg(a), r.randfn(0, 1.4)), 4, 0.05, 0.0)
	J.turned(tm, Vector3(0, float(low.call(0, 0)) + 0.02, 0), [Vector2(0.0, 0.05), Vector2(0.12, 0.05), Vector2(0.15, 0.1), Vector2(0.27, 0.11), Vector2(0.31, 0.09), Vector2(0.33, 0.0)], 22, "verdigris")
	# somebody has been here with a cup, to hear it better
	J.turned(tm, Vector3(0.52, float(low.call(0.52, 0.2)) + 0.13, 0.2), [Vector2(0.05, 0.0), Vector2(0.052, 0.02), Vector2(0.036, 0.09), Vector2(0.03, 0.1), Vector2(0, 0.1)], 12, "clay")
	tm.pop()


static func _doors(tm: TownMesh, h: Callable) -> void:
	var low := Old.frame(tm, h, DOORS, 0.0)
	var r := J.dice(2626)
	for k in 16:
		var a := TAU * (k + 0.5) / 16.0
		var d := 6.6
		var p := Vector3(sin(a) * d, 0, cos(a) * d)
		p.y = low.call(p.x, p.z)
		var sink := 0.0
		# 0 whole, 1 lintel down on one side, 2 one jamb left, 3 lying in the grass, 4 walled up, 5 the one that is shut
		var fate: int = [0, 0, 1, 0, 2, 0, 5, 0, 0, 3, 0, 4, 0, 2, 0, 1][k]
		tm.push(Transform3D(Basis(Vector3.UP, a) * Basis(Vector3.BACK, r.randfn(0, 0.025)) * Basis(Vector3.RIGHT, r.randfn(0, 0.03)), p))
		var tall := 2.35 + r.randf_range(-0.1, 0.2)
		# the threshold, hollowed by feet
		J.sheet(tm, 14, 8, "ancient_smooth", Vector3.UP, Vector2(1.5, 0.9), func(u: float, v: float) -> Vector3:
			var x := lerpf(-0.78, 0.78, u)
			var rim := smoothstep(0.0, 0.16, minf(minf(u, 1.0 - u) * 1.6, minf(v, 1.0 - v)))
			return Vector3(x, 0.14 * rim - 0.06 - 0.055 * exp(-x * x / 0.09) * rim, lerpf(-0.4, 0.4, v)))
		for sx: float in [-1.0, 1.0]:
			if fate == 2 and sx > 0.0:
				# snapped at the knee; the rest leans on its neighbour's shadow
				Stones.block(tm, Vector3(0.82, 0.2, 0), Vector3(0.44, 0.8, 0.52), "ancient_cut", Vector3(0, 3, 4), 5, 0.09)
				Stones.block(tm, Vector3(1.25, 0.16, 0.95), Vector3(0.42, 0.46, 1.5), "ancient_cut", Vector3(6, 24, 8), 5, 0.07)
				continue
			if fate == 3:
				tm.push(Transform3D(Basis(Vector3.RIGHT, deg_to_rad(82)), Vector3(sx * 0.8, 0.12, 0.3)))
				_jamb(tm, sx, tall, k, r)
				tm.pop()
				continue
			tm.push(Transform3D(Basis(Vector3.UP, 0), Vector3(sx * 0.8, 0, 0)))
			_jamb(tm, sx, tall, k, r)
			tm.add_shape(TownMesh.box_shape(Vector3(0.44, tall, 0.52)), Transform3D(Basis(), Vector3(0, tall * 0.5, 0)), "stone")
			tm.pop()
		match fate:
			1:
				Stones.block(tm, Vector3(0.42, tall * 0.62, 0.16), Vector3(2.2, 0.44, 0.58), "ancient_cut", Vector3(4, 5, -48), 6, 0.05)
			2:
				pass
			3:
				Stones.block(tm, Vector3(0.1, 0.16, tall + 0.65), Vector3(2.2, 0.42, 0.56), "ancient_cut", Vector3(3, 7, 2), 6, 0.05)
			_:
				_lintel(tm, tall, k, r)
		if fate == 4:      # somebody took no chances
			var y := 0.1
			while y < tall - 0.05:
				var c := minf(r.randf_range(0.24, 0.36), tall - y)
				var x := -0.58
				while x < 0.56:
					var l := minf(r.randf_range(0.3, 0.55), 0.58 - x)
					Stones.block(tm, Vector3(x + l * 0.5, y + c * 0.5, r.randfn(0, 0.02)), Vector3(l, c, 0.42), "ancient_cut", Vector3(r.randfn(0, 2), r.randfn(0, 2), r.randfn(0, 2)), 3, 0.09)
					x += l
				y += c
			tm.add_shape(TownMesh.box_shape(Vector3(1.2, tall, 0.4)), Transform3D(Basis(), Vector3(0, tall * 0.5, 0)), "stone")
		if fate == 5:
			_shut(tm, tall, r)
		tm.pop()
		if k % 3 == 0:
			var q := p * 1.16
			tm.herb(["meadow", "bells", "spikes"][(k / 3) % 3], Vector3(q.x, low.call(q.x, q.z), q.z), r.randf_range(0.8, 1.1), a, Color(0.62, 0.5, 0.86))
	# worn stones from the way in to the door that is shut
	var to := TAU * 6.5 / 16.0
	for k in 7:
		var d := 5.4 - k * 1.35
		var p := Vector3(sin(to) * d + r.randfn(0, 0.12), 0, cos(to) * d + r.randfn(0, 0.12))
		Stones.block(tm, Vector3(p.x, float(low.call(p.x, p.z)) + 0.0, p.z), Vector3(0.72, 0.14, 0.56), "ancient_cut", Vector3(r.randfn(0, 2), rad_to_deg(to) + r.randfn(0, 10), r.randfn(0, 2)), 4, 0.12)
	tm.pop()


static func _jamb(tm: TownMesh, sx: float, tall: float, k: int, r: RandomNumberGenerator) -> void:
	Stones.block(tm, Vector3(0, tall * 0.5 - 0.12, 0), Vector3(0.44, tall + 0.24, 0.52), "ancient_cut", Vector3(0, r.randfn(0, 1.0), 0), 9, 0.05)
	# a cut line down the inner edge, both sides, and one sign on the front at eye height
	for z: float in [-1.0, 1.0]:
		tm.push(Transform3D(Basis(Vector3.UP, 0.0 if z > 0.0 else PI), Vector3.ZERO))
		var front := func(x: float, y: float) -> Vector3: return Vector3(x, y, 0.268)
		var e := -sx * 0.12 * z
		Old.Carved.cut(tm, front, [[Vector2(e, 0.5), Vector2(e, 1.2), Vector2(e, tall - 0.3)]], 0.013)
		if (k + int(sx)) % 3 == 0:
			Old.Carved.cut(tm, front, Old.Carved.sign_of([0, 3, 8, 9, 10, 1][k % 6], Vector2(sx * 0.05 * z, 1.62), 0.2), 0.02)
		tm.pop()


static func _lintel(tm: TownMesh, tall: float, k: int, r: RandomNumberGenerator) -> void:
	Stones.block(tm, Vector3(r.randfn(0, 0.04), tall + 0.21, 0), Vector3(2.24, 0.44, 0.6), "ancient_cut", Vector3(0, r.randfn(0, 1.2), r.randfn(0, 0.9)), 7, 0.045)
	tm.add_shape(TownMesh.box_shape(Vector3(2.2, 0.44, 0.6)), Transform3D(Basis(), Vector3(0, tall + 0.21, 0)), "stone")
	# its number: that many notches
	for z: float in [-1.0, 1.0]:
		tm.push(Transform3D(Basis(Vector3.UP, 0.0 if z > 0.0 else PI), Vector3.ZERO))
		var many := k + 1
		var lines := []
		for q in many:
			var x := (q - (many - 1) * 0.5) * 0.09
			lines.append([Vector2(x, tall + 0.14), Vector2(x + 0.008, tall + 0.3)])
		Old.Carved.cut(tm, func(x: float, y: float) -> Vector3: return Vector3(x, y, 0.312), lines, 0.022)
		tm.pop()


## The seventh: planks gone silver, three iron straps, a knocker worn bright, and light under it.
static func _shut(tm: TownMesh, tall: float, r: RandomNumberGenerator) -> void:
	var x := -0.57
	var k := 0
	while x < 0.55:
		var w := minf(r.randf_range(0.17, 0.24), 0.57 - x)
		J.beam(tm, Vector3(x + w * 0.5, 0.13, 0.0), Vector3(x + w * 0.5, tall - 0.02, 0.0), w - 0.008, 0.07, "timber_old", 70 + k)
		x += w
		k += 1
	for y: float in [0.5, 1.25, 2.0]:
		for z: float in [0.042, -0.042]:
			var strap := []
			var thick := []
			for q in 9:
				strap.append(Vector3(lerpf(-0.56, 0.46, q / 8.0), y + 0.012 * sin(q * 1.7), z))
				thick.append(0.03 if q < 8 else 0.008)
			tm.tube(strap, thick, "iron_rust", 6)
	var ring := []
	var thick2 := []
	for q in 17:
		var a := TAU * q / 16.0
		ring.append(Vector3(0.24 + 0.085 * cos(a), 1.1 + 0.085 * sin(a), 0.085))
		thick2.append(0.014)
	tm.tube(ring, thick2, "brass", 8)
	tm.blob(Vector3(0.24, 1.19, 0.07), Vector3(0.035, 0.035, 0.03), "iron", 10, 6)
	tm.box(Vector3(0, 0.115, 0), Vector3(1.08, 0.022, 0.05), "lantern", Vector3.ZERO, false)
	tm.add_shape(TownMesh.box_shape(Vector3(1.2, tall, 0.12)), Transform3D(Basis(), Vector3(0, tall * 0.5, 0)), "wood")
	# left on the step: milk, bread, a note under a stone. It is always gone in the morning
	J.turned(tm, Vector3(-0.42, 0.06, 0.62), [Vector2(0, 0.01), Vector2(0.09, 0), Vector2(0.13, 0.05), Vector2(0.135, 0.07), Vector2(0.12, 0.065), Vector2(0.07, 0.03), Vector2(0, 0.045)], 16, "clay")
	tm.blob(Vector3(0.1, 0.1, 0.66), Vector3(0.13, 0.065, 0.09), "crust", 12, 7)


static func finish(root: Node3D, h: Callable) -> void:
	var a := TAU * 6.5 / 16.0
	TownFx.light(root, Kit.on(h, DOORS.x + sin(a) * 6.0, DOORS.y + cos(a) * 6.0, 0.35), Color(1.0, 0.72, 0.4), 0.7, 3.2)
