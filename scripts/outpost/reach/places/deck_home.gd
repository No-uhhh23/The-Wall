extends RefCounted
## A home that was the deck cabin of a ship: one room with a bent roof, her stern lights at one end and a window seat under
## them. On the gourd farm it never quite came down: bunches of gourds under its eaves hold it a step off the ground, four
## anchors keep it there, and one goes in over a gangplank. On the leaf farm it stands on stones under a roof of cured leaves.
##   DeckHome.draw(tm, room, h, at, yaw, seed, {"afloat": bool}) -> [[what (FarmCrops kind), Transform3D], ...] to be laid by finish
##   DeckHome.finish(root, h, at, yaw, seed, {...})         its door looks along the home's own +Z

const Kit := preload("res://scripts/outpost/town/places/kit.gd")
const J := Kit.J
const Stones := Kit.Stones
const W := preload("res://scripts/outpost/town/town_wares.gd")
const F := preload("res://scripts/outpost/town/town_furniture.gd")
const Farm := preload("res://scripts/outpost/reach/places/farm_things.gd")
const Bits := preload("res://scripts/outpost/reach/places/home_bits.gd")

const HX := 2.75
const HZ := 1.85
const EAVE := 2.12         ## over the floor
const RISE := 0.86
const DOOR := [-1.62, -0.74, 0.0, 1.92]      ## in the +Z wall: x from, to; y from, to
const STOVE := Vector3(-0.15, 0, -1.28)
const LAMP := Vector3(0.35, 1.98, 0.15)


static func lift(o: Dictionary) -> float:      ## how high its floor lies over the ground
	return 1.50 if o.get("afloat", false) else 0.30


## The underside of the roof over z.
static func _roof(z: float) -> float:
	return EAVE + RISE * (1.0 - pow(absf(z) / (HZ + 0.0), 2.2))


static func draw(tm: TownMesh, room: TownMesh, h: Callable, at: Vector2, yaw: float, seed_value: int, o := {}) -> Array:
	var laid := []
	tm.push_at(Kit.on(h, at.x, at.y, lift(o)), yaw)
	room.push_at(Kit.on(h, at.x, at.y, lift(o)), yaw)
	Farm.weather(tm)
	tm.box(Vector3(0, -0.07, 0), Vector3(HX * 2.0 - 0.16, 0.03, HZ * 2.0 - 0.16), "wood_dark", Vector3.ZERO, false)      # the underside of her floor: no daylight through it
	_frame(tm, seed_value)
	_boards(tm, seed_value)
	_roofing(tm, seed_value, o, laid)
	_windows(tm, room, seed_value)
	if o.get("afloat", false):
		_gable(tm, seed_value)
	if o.get("loft", false):
		_loft(tm, room, seed_value, lift(o))
	_door(tm, seed_value)
	_under(tm, h, at, yaw, seed_value, o, laid)
	tm.weather(false)
	tm.pop()
	_inside(room, seed_value, o, laid)
	Bits.handle(room)
	room.pop()
	return laid


static func _note(tm: TownMesh, laid: Array, kind: String, t: Transform3D) -> void:
	laid.append([kind, tm.xf * t])


# ---------------------------------------------------------------- the cabin

static func _frame(tm: TownMesh, seed_value: int) -> void:
	for x: float in [-HX, HX]:
		for z: float in [-HZ, HZ]:
			J.beam(tm, Vector3(x, -0.14, z), Vector3(x, EAVE + 0.06, z), 0.17, 0.17, "timber_old", seed_value + int(x * 3.0 + z), {"arris": 0.022})
	for z: float in [-HZ, HZ]:
		J.beam(tm, Vector3(-HX - 0.16, -0.10, z), Vector3(HX + 0.16, -0.10, z), 0.19, 0.20, "timber_old", seed_value + 10 + int(z), {"arris": 0.025})
		J.beam(tm, Vector3(-HX - 0.12, EAVE, z), Vector3(HX + 0.12, EAVE, z), 0.15, 0.14, "timber_old", seed_value + 14 + int(z), {"arris": 0.02})
	for x: float in [-HX, -0.9, 0.9, HX]:
		J.beam(tm, Vector3(x, -0.13, -HZ - 0.12), Vector3(x, -0.13, HZ + 0.12), 0.17, 0.16, "timber_old", seed_value + 20 + int(x * 2.0), {"arris": 0.02})
	# solid: walls either side of the door, ends, back, floor, roof
	for e: Array in [[Vector3((DOOR[0] - HX) * 0.5, 1.3, HZ), Vector3(HX + float(DOOR[0]), 3.0, 0.2)], [Vector3((float(DOOR[1]) + HX) * 0.5, 1.3, HZ), Vector3(HX - float(DOOR[1]), 3.0, 0.2)],
			[Vector3(0, 1.3, -HZ), Vector3(HX * 2.0, 3.0, 0.2)], [Vector3(-HX, 1.3, 0), Vector3(0.2, 3.0, HZ * 2.0)], [Vector3(HX + 0.2, 1.3, 0), Vector3(0.5, 3.0, HZ * 2.0)],
			[Vector3(0, -0.1, 0), Vector3(HX * 2.0, 0.2, HZ * 2.0)], [Vector3(0, EAVE + 0.65, 0), Vector3(HX * 2.0, 0.3, HZ * 2.0)], [Vector3(-1.18, 2.4, HZ), Vector3(0.9, 0.8, 0.2)]]:
		tm.add_shape(TownMesh.box_shape(e[1]), Transform3D(Basis(), e[0]), "wood")


const LIGHTS := [[-1.16, -0.44], [-0.36, 0.36], [0.44, 1.16]]      ## the stern's three panes: z from, to
const SIDE := [1.02, 1.72, 0.98, 1.62]                              ## a pane in the door's wall: x from, to; y from, to


## What closes the gable behind its boards: no daylight, and no indoor wood, between them and the bent roof.
static func _gable_back(tm: TownMesh) -> void:
	for s: float in [-1.0, 1.0]:
		J.sheet(tm, 24, 3, "wood_dark", Vector3(s, 0, 0), Vector2(HZ * 2.0, RISE), func(u: float, v: float) -> Vector3:
			var z := (u * 2.0 - 1.0) * (HZ - 0.01)
			var high := EAVE + RISE * (1.0 - pow(absf(z) / HZ, 2.2)) - 0.015
			return Vector3(s * (HX + 0.024), lerpf(EAVE - 0.12, maxf(high, EAVE - 0.10), v), z))


## Lapped boards outside, smooth ones inside, cut round every opening.
static func _boards(tm: TownMesh, seed_value: int) -> void:
	_gable_back(tm)
	var r := J.dice(seed_value + 1)
	for wall in 4:      # 0 +Z (door), 1 -Z, 2 -X, 3 +X (stern lights)
		var long := HX if wall < 2 else HZ
		var holes := []
		if wall == 0:
			holes = [DOOR, SIDE]
		elif wall == 3:
			holes = [[-1.24, 1.24, 0.88, 1.74]]
		var place := func(u: float, y: float, off: float) -> Vector3:
			return [Vector3(u, y, HZ + off), Vector3(u, y, -HZ - off), Vector3(-HX - off, y, u), Vector3(HX + off, y, u)][wall]
		var out: Vector3 = [Vector3.BACK, Vector3.FORWARD, Vector3.LEFT, Vector3.RIGHT][wall]
		for inner: bool in [false, true]:
			var y := -0.07 if inner else -0.02
			var row := 0
			while y < EAVE + RISE - 0.04:
				var high := r.randf_range(0.135, 0.175) if not inner else 0.19
				var mid := y + high * 0.5
				var reach_ := long - 0.02
				if mid > EAVE - 0.05:
					if wall < 2:
						break
					reach_ = HZ * pow(clampf(1.0 - (y + high - EAVE) / RISE, 0.0, 1.0), 1.0 / 2.2)      # the gable, under its bent roof
				var runs := [[-reach_, reach_]]
				for g: Array in holes:
					if mid > float(g[2]) - 0.03 and mid < float(g[3]) + 0.03:
						var cut := []
						for e: Array in runs:
							if float(g[0]) > float(e[0]):
								cut.append([e[0], minf(e[1], g[0])])
							if float(g[1]) < float(e[1]):
								cut.append([maxf(e[0], g[1]), e[1]])
						runs = cut
				for e: Array in runs:
					var parts := [e]
					if float(e[1]) - float(e[0]) > 2.6:
						var c := lerpf(e[0], e[1], r.randf_range(0.3, 0.7))
						parts = [[e[0], c - 0.004], [c + 0.004, e[1]]]
					for q: Array in parts:
						if float(q[1]) - float(q[0]) < 0.06:
							continue
						var off := 0.045 if not inner else -0.045 + r.randf_range(-0.005, 0.005)
						var mat := ("timber_old" if r.randf() < 0.52 else "timber_fresh") if not inner else ("timber_fresh" if r.randf() < 0.4 else "timber_old")
						if not inner and wall in [0, 3] and mid < 0.9 and r.randf() < 0.55:
							mat = "weathered_green" if seed_value % 2 else "paint_red"      # what is left of her paint
						if inner and not tm.aged.is_empty():      # kept dry
							tm.weather(false)
							mat = "cabin_wall" if r.randi() % 9 else "cabin_wood"
						var slope := 0.0 if inner else 0.020
						J.beam(tm, place.call(q[0], mid, off), place.call(q[1], mid + r.randfn(0, 0.004), off), high * 1.16 if not inner else high - r.randf_range(0.006, 0.014), 0.030, mat, seed_value + 100 + wall * 100 + row * 3 + int(inner) * 50, {"arris": 0.007, "up": (out + Vector3.UP * slope * 12.0).normalized()})
						if inner:
							for u: float in [float(q[0]) + 0.05, float(q[1]) - 0.05]:      # two nails at each end, their heads gone brown
								for v: float in [-0.055, 0.055]:
									var n: Vector3 = place.call(u + r.randfn(0, 0.006), mid + v + r.randfn(0, 0.006), off)
									tm.blob(n - out * 0.0155, Vector3(0.0065, 0.0065, 0.0065), "iron_rust", 6, 4)
							Farm.weather(tm)
				y += high
				row += 1


static func _roofing(tm: TownMesh, seed_value: int, o: Dictionary, laid: Array) -> void:
	var r := J.dice(seed_value + 2)
	var n := 8
	for s: float in [-1.0, 1.0]:
		for q in n:      # planks along the roof, bent over her beams
			var z0 := HZ * 1.13 * (1.0 - float(q) / n)
			var z1 := HZ * 1.13 * (1.0 - (q + 1.15) / n)
			var mat := "timber_old" if r.randf() < 0.7 else "timber_fresh"
			J.sheet(tm, 14, 3, mat, Vector3(0, 1, 0.3 * s), Vector2(HX * 2.4, 0.3), func(u: float, v: float) -> Vector3:
				var z := maxf(lerpf(z0, z1, v), 0.0)
				return Vector3((u - 0.5) * (HX * 2.0 + 0.66), _roof(z) + 0.075 + 0.034 * (1.0 - v) + 0.007 * sin(u * 19.0 + q), z * s), true)
			var edge := PackedVector3Array()
			for k in 9:
				edge.append(Vector3((k / 8.0 - 0.5) * (HX * 2.0 + 0.66), _roof(z0) + 0.090, z0 * s))
			J.sweep(tm, edge, 0.03, 0.045, "wood_dark", seed_value + 200 + q + int(s) * 10, {"arris": 0.006})
	for x: float in [-HX - 0.30, HX + 0.30]:      # the barge boards, bent the same way
		var line := PackedVector3Array()
		for k in 17:
			var z := lerpf(-HZ * 1.13, HZ * 1.13, k / 16.0)
			line.append(Vector3(x, _roof(z) + 0.03, z))
		J.sweep(tm, line, 0.05, 0.16, "timber_old", seed_value + 230 + int(x), {"arris": 0.012})
	if not o.get("afloat", false):      # cured leaves over the boards, each lapping the next, held by poles and stones on ropes
		for s: float in [-1.0, 1.0]:      # the same leaves that grow beside it, three courses, each over the next lower one
			for row in 4:
				for k in 11 + row % 2:
					var x := -HX - 0.05 + (k + (0.0 if row % 2 else 0.5)) * (HX * 2.0 + 0.1) / 11.0 + r.randfn(0, 0.04)
					var z := maxf(HZ * 1.10 - 0.66 - row * 0.52, 0.02)
					if absf(x - STOVE.x) < 0.30 and s < 0.0 and z < 1.5 and z > 0.6:
						continue
					var z2 := z + 0.42
					var down := Vector3(0, _roof(minf(z2, HZ * 1.1)) - _roof(z), z2 - z).normalized()
					var up := Vector3(0, down.z, -down.y)
					down.z *= s
					up.z *= s
					var b := Basis(up, -down, up.cross(-down))
					_note(tm, laid, "cutleaf", Transform3D((b * Basis(Vector3.RIGHT, r.randfn(0, 0.07)) * Basis(Vector3.BACK, -0.05)).scaled_local(Vector3(0.45, r.randf_range(0.56, 0.66), 0.62)), Vector3(x, _roof(z) + 0.135 + 0.022 * row + 0.006 * (k % 3), z * s)))
		for e: Vector2 in [Vector2(0.45, 0.20), Vector2(-0.45, 0.20), Vector2(1.45, 0.20), Vector2(-1.45, 0.20)]:
			Kit.limb(tm, [Vector3(-HX - 0.35, _roof(e.x) + 0.23, e.x), Vector3(0, _roof(e.x) + 0.25, e.x + 0.02), Vector3(HX + 0.38, _roof(e.x) + 0.23, e.x)], 0.032, 0.026, "timber_old", seed_value + 240 + int(e.x * 9.0), 7, 0.08, 0.1)
		for x: float in [-2.2, -0.75] if o.get("loft", false) else [-2.2, 1.0, 2.35]:
			var line := []
			for k in 23:
				var z := lerpf(-HZ * 1.16, HZ * 1.16, k / 22.0)
				line.append(Vector3(x, _roof(z) + 0.262, z))
			tm.tube(line, line.map(func(_p: Vector3) -> float: return 0.014), "rope", 5)
			for e: Vector3 in [line[0], line[-1]]:
				Kit.rope(tm, e, e - Vector3(0, 0.62, 0), 0.0, 0.012, "rope", 2)
				Stones.block(tm, e - Vector3(0, 0.74, 0), Vector3(0.23, 0.26, 0.2), "boulder", Vector3(r.randfn(0, 12), r.randf() * 90.0, r.randfn(0, 12)), 4, 0.2)
				W._hoop(tm, e - Vector3(0, 0.76, 0), 0.13, 0.02, "rope", 10)
	# the stove's pipe, out through a collar of tin, a hat on it
	var y := _roof(STOVE.z)
	tm.tube([Vector3(STOVE.x, y - 0.3, STOVE.z), Vector3(STOVE.x, y + 0.75, STOVE.z), Vector3(STOVE.x + 0.03, y + 1.25, STOVE.z)], [0.085, 0.085, 0.083], "iron", 14)
	W._hoop(tm, Vector3(STOVE.x, y + 0.13, STOVE.z), 0.16, 0.06, "iron_rust", 16)
	W._hoop(tm, Vector3(STOVE.x + 0.01, y + 0.62, STOVE.z), 0.098, 0.05, "iron_rust", 14)
	tm.lathe(Vector3(STOVE.x + 0.03, y + 1.33, STOVE.z), [Vector2(0.19, 0.0), Vector2(0.10, 0.07), Vector2(0.0, 0.11)], 14, "iron_rust")
	for k in 3:
		var a := k * TAU / 3.0
		tm.tube([Vector3(STOVE.x + 0.03 + cos(a) * 0.08, y + 1.22, STOVE.z + sin(a) * 0.08), Vector3(STOVE.x + 0.03 + cos(a) * 0.13, y + 1.36, STOVE.z + sin(a) * 0.13)], [0.009, 0.009], "iron", 4)


static func _pane(tm: TownMesh, room: TownMesh, seed_value: int, a: Vector3, b: Vector3, out: Vector3, mend := false) -> void:      # a low corner, its opposite
	var side := ((b - a) * Vector3(1, 0, 1)).normalized()
	var w := ((b - a) * Vector3(1, 0, 1)).length()
	var high := b.y - a.y
	for e: Array in [[a, a + side * w], [a + Vector3(0, high, 0), b], [a, a + Vector3(0, high, 0)], [a + side * w, b]]:
		J.beam(tm, (e[0] as Vector3) + out * 0.05, (e[1] as Vector3) + out * 0.05, 0.07, 0.13, "timber_fresh", seed_value + int((e[0] as Vector3).x * 13.0 + (e[1] as Vector3).y * 7.0), {"arris": 0.010, "up": out})
	for k in [1, 2]:
		J.beam(tm, a + side * w * k / 3.0 + out * 0.03, a + side * w * k / 3.0 + Vector3(0, high, 0) + out * 0.03, 0.022, 0.04, "timber_fresh", seed_value + 7 + k, {"arris": 0.004, "up": out})
		J.beam(tm, a + Vector3(0, high * k / 3.0, 0) + out * 0.03, a + side * w + Vector3(0, high * k / 3.0, 0) + out * 0.03, 0.022, 0.04, "timber_fresh", seed_value + 9 + k, {"arris": 0.004, "up": out})
	for k in 9:
		var c := a + side * w * ((k % 3) + 0.5) / 3.0 + Vector3(0, high * ((k / 3) + 0.5) / 3.0, 0) + out * 0.03
		Bits.pane(room, tm, c, out, Vector2(w / 3.0 - 0.012, high / 3.0 - 0.012), mend and k == 4)


static func _windows(tm: TownMesh, room: TownMesh, seed_value: int) -> void:
	for k in 3:
		_pane(tm, room, seed_value + 300 + k * 20, Vector3(HX, 0.92, LIGHTS[k][0]), Vector3(HX, 1.70, LIGHTS[k][1]), Vector3.RIGHT, k == seed_value % 3)
	for z: float in [-0.40, 0.40, -1.20, 1.20]:
		J.beam(tm, Vector3(HX + 0.06, 0.86, z), Vector3(HX + 0.06, 1.76, z), 0.10, 0.12, "timber_old", seed_value + 360 + int(z * 9.0), {"arris": 0.014, "up": Vector3.RIGHT})
	for y: float in [0.84, 1.79]:
		J.beam(tm, Vector3(HX + 0.09, y, -1.36), Vector3(HX + 0.09, y, 1.36), 0.12, 0.17, "timber_old", seed_value + 370 + int(y), {"arris": 0.02, "up": Vector3.UP})
	for s: float in [-1.0, 1.0]:      # two carved knees under the sill, as she carried them over the sea
		J.sweep(tm, Kit.curve([Vector3(HX + 0.05, 0.28, s * 1.05), Vector3(HX + 0.08, 0.52, s * 1.05), Vector3(HX + 0.20, 0.76, s * 1.05)], 4), 0.10, 0.07, "timber_old", seed_value + 375 + int(s), {"arris": 0.016, "up": Vector3.BACK})
	for off: float in [-0.020, 0.072]:      # boards round the small one, in and out: no daylight past its frame
		for y: float in [float(SIDE[2]) - 0.06, float(SIDE[3]) + 0.075]:
			J.beam(tm, Vector3(float(SIDE[0]) - 0.14, y, HZ + off), Vector3(float(SIDE[1]) + 0.14, y, HZ + off), 0.19, 0.026, "timber_old", seed_value + 383 + int(y * 9.0), {"arris": 0.007, "up": Vector3.BACK})
		for x: float in [float(SIDE[0]) - 0.045, float(SIDE[1]) + 0.045]:
			J.beam(tm, Vector3(x, float(SIDE[2]) - 0.1, HZ + off), Vector3(x, float(SIDE[3]) + 0.1, HZ + off), 0.13, 0.026, "timber_old", seed_value + 386 + int(x * 9.0), {"arris": 0.007, "up": Vector3.BACK})
	_pane(tm, room, seed_value + 380, Vector3(SIDE[0] + 0.05, float(SIDE[2]) + 0.04, HZ), Vector3(SIDE[1] - 0.05, float(SIDE[3]) - 0.03, HZ), Vector3.BACK)
	J.beam(tm, Vector3(float(SIDE[0]) - 0.1, float(SIDE[2]) - 0.02, HZ + 0.13), Vector3(float(SIDE[1]) + 0.1, float(SIDE[2]) - 0.02, HZ + 0.13), 0.19, 0.04, "timber_old", seed_value + 390, {"arris": 0.008, "up": Vector3.UP})
	for k in 3:
		tm.pot(["bowl", "planter", "jug"][k], Vector3(float(SIDE[0]) + 0.10 + 0.24 * k, float(SIDE[2]) + 0.0, HZ + 0.14), seed_value + 391 + k, 0.36)


## What a gourd-keeper hangs under the window: an old net over an oar on two pegs, floats in it, a gaff and a coil beside it.
static func _gable(tm: TownMesh, seed_value: int) -> void:
	var r := J.dice(seed_value + 640)
	var x := HX + 0.20
	for z: float in [-0.78, 0.74]:
		J.beam(tm, Vector3(HX + 0.02, 0.60, z), Vector3(HX + 0.27, 0.64, z), 0.05, 0.05, "timber_old", seed_value + 641 + int(z * 3.0), {"arris": 0.008, "up": Vector3.UP})
	var bar := func(u: float) -> Vector3: return Vector3(x, 0.665 + 0.02 * sin(u * 3.0), lerpf(-1.45, 1.30, u))
	Kit.limb(tm, [bar.call(0.0), bar.call(0.5), bar.call(1.0)], 0.030, 0.026, "timber_old", seed_value + 645, 8, 0.05, 0.1)
	J.beam(tm, Vector3(x, 0.665, -1.95), Vector3(x, 0.665, -1.40), 0.15, 0.026, "timber_fresh", seed_value + 646, {"arris": 0.010, "up": Vector3.RIGHT})
	var net := func(u: float, v: float) -> Vector3:      # bunched on the oar, hanging in three bellies, longer at one end
		var low := lerpf(0.34, 0.66, u) * (0.80 + 0.26 * absf(sin(u * PI * 2.6 + 0.4)))
		return Vector3(x + 0.035 + 0.055 * sin(v * PI) + 0.030 * sin(u * 21.0 + v * 4.0), 0.685 - v * low, lerpf(-0.98, 0.92, u) + 0.05 * sin(v * 5.0 + u * 9.0)) + Vector3(0, sin(u * 37.0 + v * 23.0), sin(u * 29.0 - v * 31.0)) * 0.010
	var nu := 24
	var nv := 9
	for way in 2:
		for q in range(-nv, nu + 1):
			var pts := []
			for e in nv + 1:
				var i := q + e if way == 0 else q + nv - e
				if i >= 0 and i <= nu and Vector2(i - 17, e - 6).length() > 1.5:      # (a hole nobody has mended yet)
					pts.append(net.call(float(i) / nu, float(e) / nv))
				elif pts.size() > 1:
					break
				else:
					pts.clear()
			if pts.size() > 1:
				tm.tube(pts, pts.map(func(_p: Vector3) -> float: return 0.0064), "sackcloth", 3)      # (bleached: tarred it was lost against the boards)
	var hem := range(25).map(func(q: int) -> Vector3: return net.call(q / 24.0, 1.0))
	tm.tube(hem, hem.map(func(_p: Vector3) -> float: return 0.010), "rope", 5)
	for q in 7:      # floats of cork along it
		var p: Vector3 = net.call((q + 0.5) / 7.0, 1.0)
		J.turned(tm, p - Vector3(0, 0.035, 0), [Vector2(0.016, 0.0), Vector2(0.036, 0.012), Vector2(0.038, 0.050), Vector2(0.018, 0.066)], 9, "timber_fresh")
	for z: float in [-0.60, 0.05, 0.62]:      # seized to the oar
		for q in 3:
			tm.tube(range(9).map(func(i: int) -> Vector3: return (bar.call((z + 1.45) / 2.75) as Vector3) + Vector3(cos(i * TAU / 8.0) * 0.038, sin(i * TAU / 8.0) * 0.038, 0.016 * q)), range(9).map(func(_i: int) -> float: return 0.008), "rope", 4)


## On the leaf farm her lookout's hutch still stands on the roof, and somebody sleeps in it: a ladder goes up to its hatch.
static func _loft(tm: TownMesh, room: TownMesh, seed_value: int, up: float) -> void:
	var r := J.dice(seed_value + 9)
	var x0 := 0.55
	var x1 := 2.35
	var z := 0.88
	var foot := _roof(z) + 0.03
	var top := foot + 1.28
	for x: float in [x0, x1]:
		for s: float in [-1.0, 1.0]:
			J.beam(tm, Vector3(x, foot, z * s), Vector3(x, top + 0.05, z * s), 0.13, 0.13, "timber_old", seed_value + 800 + int(x * 3.0 + s), {"arris": 0.016})
	for s: float in [-1.0, 1.0]:
		J.beam(tm, Vector3(x0 - 0.1, top + 0.02, z * s), Vector3(x1 + 0.1, top + 0.02, z * s), 0.12, 0.12, "timber_old", seed_value + 806 + int(s), {"arris": 0.014})
	var gable := func(q: float) -> float: return top + 0.10 + 0.50 * (1.0 - absf(q) / z)
	for wall in 4:
		var n := 11 if wall < 2 else 11
		for k in n:
			var q := (k + 0.5) / n
			var wide := ((x1 - x0) if wall < 2 else z * 2.0) / n
			var mat := "timber_old" if r.randf() < 0.62 else ("timber_fresh" if r.randf() < 0.7 else "paint_ochre")
			var a := Vector3.ZERO
			var out := Vector3.ZERO
			var high := top
			if wall < 2:
				var s := 1.0 if wall == 0 else -1.0
				out = Vector3(0, 0, s)
				a = Vector3(lerpf(x0, x1, q), foot, (z + 0.02) * s)
			else:
				var s := 1.0 if wall == 2 else -1.0
				out = Vector3(s, 0, 0)
				a = Vector3((x1 + 0.02) if s > 0.0 else (x0 - 0.02), foot, lerpf(-z, z, q))
				a.y = _roof(a.z) + 0.03
				high = gable.call(a.z)
			J.beam(tm, a, Vector3(a.x, high + r.randfn(0, 0.006), a.z), wide * 1.01, 0.034, mat, seed_value + 810 + wall * 20 + k, {"arris": 0.007, "up": out})
	tm.box(Vector3((x0 + x1) * 0.5, (EAVE + RISE + 0.03 + top) * 0.5, 0), Vector3(x1 - x0 - 0.05, top - EAVE - RISE - 0.03, z * 2.0 - 0.05), "ancient_dark", Vector3.ZERO, false)
	for s: float in [-1.0, 1.0]:      # its roof, and the boards along the gables
		for k in 6:
			var t := (k + 0.5) / 6.0
			var w := (z + 0.24) * (1.0 - t)
			J.beam(tm, Vector3(x0 - 0.26 + r.randfn(0, 0.02), top + 0.20 + 0.62 * t - 0.10, w * s), Vector3(x1 + 0.26 + r.randfn(0, 0.02), top + 0.20 + 0.62 * t - 0.10 + r.randfn(0, 0.01), w * s), 0.255, 0.028, "timber_old" if k % 3 else "timber_fresh", seed_value + 900 + k + int(s) * 10, {"arris": 0.007, "up": Vector3(0, 0.875, 0.485 * s + 0.0)})
		for x: float in [x0 - 0.25, x1 + 0.25]:
			J.beam(tm, Vector3(x, top + 0.02, (z + 0.26) * s), Vector3(x, top + 0.71, 0), 0.045, 0.14, "timber_old", seed_value + 920 + int(x * 4.0 + s), {"arris": 0.01, "up": Vector3.RIGHT})
	J.beam(tm, Vector3(x0 - 0.30, top + 0.77, 0), Vector3(x1 + 0.30, top + 0.77, 0), 0.15, 0.06, "timber_old", seed_value + 930, {"arris": 0.016})
	# a window to the east, the hatch and its ladder to the south
	_pane(tm, room, seed_value + 940, Vector3(x1 + 0.02, foot + 0.50, -0.34), Vector3(x1 + 0.02, foot + 1.08, 0.34), Vector3.RIGHT, true)
	_pane(tm, room, seed_value + 950, Vector3(0.78, foot + 0.52, z + 0.02), Vector3(1.30, foot + 1.04, z + 0.02), Vector3.BACK)
	for k in 4:
		J.beam(tm, Vector3(1.62 + k * 0.155, foot + 0.20, z + 0.055), Vector3(1.62 + k * 0.155, foot + 1.14, z + 0.055), 0.150, 0.03, "timber_fresh" if k == 1 else "timber_old", seed_value + 960 + k, {"arris": 0.007, "up": Vector3.BACK})
	for y: float in [foot + 0.36, foot + 0.96]:
		J.beam(tm, Vector3(1.54, y, z + 0.082), Vector3(2.16, y, z + 0.082), 0.09, 0.026, "timber_old", seed_value + 966 + int(y * 9.0), {"arris": 0.006, "up": Vector3.BACK})
	tm.blob(Vector3(1.66, foot + 0.66, z + 0.10), Vector3(0.026, 0.026, 0.026), "brass", 8, 6)
	var a := Vector3(1.88, -up, HZ + 0.95)
	var b := Vector3(1.86, foot + 0.50, HZ * 1.13 - 0.55)
	for s: float in [-0.23, 0.23]:
		Kit.limb(tm, [a + Vector3(s * 1.15, 0, 0), a.lerp(b, 0.5) + Vector3(s * 1.05, 0.02, 0), b + Vector3(s, 0, 0)], 0.036, 0.030, "timber_fresh", seed_value + 970 + int(s * 9.0), 8, 0.06, 0.05)
	for k in 11:
		var p := a.lerp(b, 0.07 + k * 0.083)
		Kit.limb(tm, [p - Vector3(0.28, 0, 0), p + Vector3(0.28, r.randfn(0, 0.012), 0)], 0.019, 0.017, "timber_old", seed_value + 975 + k, 7, 0.08)
	for x: float in [x0, x1]:      # stays to her rail
		for s: float in [-1.0, 1.0]:
			Kit.rope(tm, Vector3(x, top, (z + 0.07) * s), Vector3(x + (0.35 if x > 1.0 else -0.35), _roof(HZ) + 0.12, (HZ + 0.10) * s), 0.02, 0.012, "rope", 5)
	tm.add_shape(TownMesh.box_shape(Vector3(x1 - x0, 1.9, z * 2.0)), Transform3D(Basis(), Vector3((x0 + x1) * 0.5, foot + 0.9, 0)), "timber")


static func _door(tm: TownMesh, seed_value: int) -> void:
	var r := J.dice(seed_value + 3)
	for x: float in [float(DOOR[0]) - 0.05, float(DOOR[1]) + 0.05]:
		J.beam(tm, Vector3(x, -0.02, HZ + 0.02), Vector3(x, float(DOOR[3]) + 0.05, HZ + 0.02), 0.12, 0.17, "timber_old", seed_value + 400 + int(x * 9.0), {"arris": 0.016, "up": Vector3.BACK})
	J.beam(tm, Vector3(float(DOOR[0]) - 0.20, float(DOOR[3]) + 0.06, HZ + 0.03), Vector3(float(DOOR[1]) + 0.20, float(DOOR[3]) + 0.06, HZ + 0.03), 0.15, 0.19, "timber_old", seed_value + 405, {"arris": 0.02, "up": Vector3.BACK})
	# in two halves, as in a stable: the lower stands ajar, the upper is hooked back
	for e: Array in [[0.03, 0.96, -118.0], [0.99, 1.88, -163.0]]:
		tm.push_at(Vector3(float(DOOR[0]) + 0.01, 0, HZ + 0.11), e[2])
		for k in 5:
			J.beam(tm, Vector3(0.085 + k * 0.17, e[0], 0), Vector3(0.085 + k * 0.17, float(e[1]) + r.randfn(0, 0.006), 0), 0.164, 0.036, "timber_old" if k != 3 else "timber_fresh", seed_value + 410 + k + int(float(e[0]) * 20.0), {"arris": 0.007, "up": Vector3.BACK})
		for y: float in [lerpf(e[0], e[1], 0.18), lerpf(e[0], e[1], 0.80)]:
			J.beam(tm, Vector3(0.03, y, 0.032), Vector3(0.84, y, 0.032), 0.10, 0.028, "timber_old", seed_value + 420 + int(y * 9.0), {"arris": 0.007, "up": Vector3.BACK})
			tm.box(Vector3(0.22, y, -0.024), Vector3(0.42, 0.045, 0.010), "iron_rust", Vector3.ZERO, false)
		tm.blob(Vector3(0.77, lerpf(e[0], e[1], 0.5), -0.05), Vector3(0.028, 0.028, 0.028), "brass", 8, 6)
		tm.add_shape(TownMesh.box_shape(Vector3(0.86, float(e[1]) - float(e[0]), 0.08)), Transform3D(Basis(), Vector3(0.43, (float(e[0]) + float(e[1])) * 0.5, 0)), "timber")
		tm.pop()
	F.lantern(tm, Vector3(-0.46, 1.44, HZ + 0.30), "lantern", 0.72)
	J.sweep(tm, Kit.curve([Vector3(-0.46, 1.86, HZ + 0.05), Vector3(-0.46, 1.92, HZ + 0.18), Vector3(-0.46, 1.84, HZ + 0.30)], 3), 0.025, 0.025, "iron", seed_value + 430, {"arris": 0.004})


## What it stands on, or does not.
static func _under(tm: TownMesh, h: Callable, at: Vector2, yaw: float, seed_value: int, o: Dictionary, laid: Array) -> void:
	var r := J.dice(seed_value + 4)
	var up := lift(o)
	var mid_x := (float(DOOR[0]) + float(DOOR[1])) * 0.5
	if o.get("afloat", false):
		for x: float in [-0.52, 0.72, 2.05]:      # her sides are ribbed outside, where the ropes used to chafe
			J.beam(tm, Vector3(x, -0.05, HZ + 0.095), Vector3(x + r.randfn(0, 0.01), EAVE - 0.05, HZ + 0.095), 0.10, 0.06, "timber_old", seed_value + 480 + int(x * 4.0), {"arris": 0.012, "up": Vector3.BACK})
		J.beam(tm, Vector3(-0.60, 0.60, HZ + 0.125), Vector3(HX + 0.10, 0.60, HZ + 0.125), 0.12, 0.06, "paint_ochre", seed_value + 484, {"arris": 0.014, "up": Vector3.BACK})      # the rubbing strake
		for s: float in [-1.0, 1.0]:      # shutters, hooked open
			var hinge := Vector3(float(SIDE[0]) - 0.06 if s < 0.0 else float(SIDE[1]) + 0.06, 0, HZ + 0.13)
			for k in 2:
				J.beam(tm, hinge + Vector3(s * (0.07 + k * 0.13), 0.99, 0.01 * k), hinge + Vector3(s * (0.07 + k * 0.13), 1.66, 0.01 * k), 0.126, 0.028, "paint_red" if k else "timber_old", seed_value + 486 + k + int(s) * 2, {"arris": 0.007, "up": Vector3.BACK})
			for y: float in [1.12, 1.54]:
				J.beam(tm, hinge + Vector3(0.0, y, 0.03), hinge + Vector3(s * 0.26, y, 0.035), 0.05, 0.02, "timber_old", seed_value + 490 + int(y * 9.0), {"arris": 0.005, "up": Vector3.BACK})
		for k in 3:      # what hangs on her hooks: line, a net's corks, a sieve
			tm.tube([Vector3(0.10 + k * 0.22, 1.78, HZ + 0.06), Vector3(0.10 + k * 0.22, 1.77, HZ + 0.14), Vector3(0.10 + k * 0.22, 1.81, HZ + 0.15)], [0.008, 0.008, 0.006], "iron", 5)
		for q in 4:
			W._flat(tm, Vector3(0.10, 1.60 - 0.01 * q, HZ + 0.115 + 0.012 * q), Vector3(90, 0, 0), 1.0)
			W._hoop(tm, Vector3.ZERO, 0.17 - 0.008 * (q % 2), 0.012, "rope", 22)
			tm.pop()
		var string := Kit.rope(tm, Vector3(0.32, 1.78, HZ + 0.13), Vector3(0.54, 1.78, HZ + 0.13), 0.62, 0.007, "rope", 12)
		for q in range(1, string.size() - 1):
			tm.blob(string[q], Vector3(0.034, 0.026, 0.034), "timber_fresh" if q % 3 else "paint_red", 8, 6)
		for e: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			var eave := Vector3(e.x * (HX + 0.14), EAVE + 0.02, e.y * (HZ + 0.02))
			for k in 4 + (1 if e.x > 0.0 else 0):      # its gourds: the biggest of the harvest, each on a line of its own, fanned out so that none hangs in another's way
				var fan: Vector3 = [Vector3(0, 84, 2.35), Vector3(-62, 50, 1.45), Vector3(64, 46, 1.70), Vector3(4, 34, 1.15), Vector3(-10, 60, 2.95)][k]      # degrees round the corner, degrees up, metres of rope
				var way := Vector3(e.x, 0, e.y).normalized().rotated(Vector3.UP, deg_to_rad(fan.x + r.randfn(0, 4.0)))
				var to := eave + (way * cos(deg_to_rad(fan.y)) + Vector3(0, sin(deg_to_rad(fan.y)), 0)) * (fan.z + r.randfn(0, 0.06))
				Kit.rope(tm, eave, to + Vector3(0, 0.05, 0), 0.0, 0.012, "rope", 3)
				_note(tm, laid, "gourd", Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * r.randf_range(1.55, 2.1)), to))
			W._bound(tm, eave, 0.13, 4, "rope", 0.014)
			var sill := Vector3(e.x * (HX + 0.06), -0.14, e.y * (HZ + 0.06))
			var ring := Farm.anchor(tm, Vector3(e.x * (HX + 1.05), 0.05 - up, e.y * (HZ + 0.72)), rad_to_deg(atan2(-e.y * 0.72, e.x)) + 180.0, 0.85, seed_value + 440 + int(e.x * 2.0 + e.y))
			Kit.rope(tm, sill, ring, 0.03, 0.018, "rope", 7)
			W._bound(tm, sill, 0.14, 4, "rope", 0.015)
		for k in 11:      # weed and old line trail under it
			var p := Vector3(r.randf_range(-HX, HX), -0.22, HZ * (1.0 if k % 3 else -1.0))
			if p.z > 0.0 and absf(p.x - mid_x) < 0.7:
				continue
			Kit.rope(tm, p, p - Vector3(r.randfn(0, 0.08), r.randf_range(0.30, 0.95), 0), 0.0, 0.009 + 0.004 * (k % 3), "rope", 3)
		# what keeps her from leaving: stones from the field, slung in old net under her belly
		for e: Vector3 in [Vector3(0.95, 0.62, 0.20), Vector3(1.75, 0.80, 0.15), Vector3(-0.15, 0.50, 0.14)]:
			var knot := Vector3(e.x, -0.20, HZ - 0.20)
			var low := knot - Vector3(0.02, e.y, 0)
			Kit.rope(tm, knot, low + Vector3(0, e.z * 0.9, 0), 0.0, 0.013, "rope", 3)
			Stones.block(tm, low, Vector3(e.z * 2.0, e.z * 1.7, e.z * 1.8), "field_stone", Vector3(r.randfn(0, 8), r.randf() * 180.0, r.randfn(0, 8)), 4, 0.24)
			for q in 6:
				var g := TAU * q / 6.0
				var out := Vector3(cos(g), 0, sin(g)) * (e.z * 1.10)
				tm.tube([low + Vector3(0, e.z * 1.05, 0), low + out * 0.80 + Vector3(0, e.z * 0.70, 0), low + out * 1.02, low + out * 0.72 - Vector3(0, e.z * 0.80, 0), low - Vector3(0, e.z * 1.0, 0)], [0.008, 0.008, 0.008, 0.008, 0.008], "rope", 5)
		# the gangplank, cleats across it and a rope to hold on to
		var a := Vector3(mid_x, -0.02, HZ + 0.06)
		var b := Vector3(mid_x + 0.08, -up + 0.02, HZ + 3.30)
		for s: float in [-0.19, 0.19]:
			J.beam(tm, a + Vector3(s, 0, 0), b + Vector3(s, 0, 0), 0.36, 0.05, "timber_old", seed_value + 450 + int(s * 9.0), {"arris": 0.01, "up": Vector3.UP})
		for k in 11:
			var p := a.lerp(b, 0.07 + k * 0.088) + Vector3(0, 0.035, 0)
			J.beam(tm, p - Vector3(0.33, 0, 0), p + Vector3(0.33, 0, 0), 0.05, 0.028, "timber_fresh", seed_value + 455 + k, {"arris": 0.006})
		var run := b - a
		tm.add_shape(TownMesh.box_shape(Vector3(0.95, 0.10, run.length() + 0.25)), Transform3D(Basis.looking_at(-run.normalized()), (a + b) * 0.5 - Vector3(0, 0.03, 0)), "timber")
		for s: float in [-1.0, 1.0]:
			var post := b + Vector3(s * 0.50, 0, -0.10)
			Kit.limb(tm, [post - Vector3(0, 0.4, 0), post + Vector3(0.01, 0.45, 0), post + Vector3(0, 0.92, 0.02)], 0.042, 0.034, "timber_old", seed_value + 462 + int(s), 7, 0.08)
			Kit.rope(tm, post + Vector3(0, 0.86, 0), Vector3(mid_x + s * 0.50, 0.92, HZ + 0.06), 0.12, 0.016, "rope", 9)
	else:
		for x: float in [-HX + 0.1, -0.9, 0.9, HX - 0.1]:
			for z: float in [-HZ, 0.0, HZ]:
				var g := tm.xf * Vector3(x, 0, z)
				var low := float(h.call(g.x, g.z)) - g.y - 0.12
				var y := low
				while y < -0.24:
					var high := minf(r.randf_range(0.14, 0.2), -0.22 - y + 0.02)
					Stones.block(tm, Vector3(x + r.randfn(0, 0.03), y + high * 0.5, z + r.randfn(0, 0.03)), Vector3(r.randf_range(0.42, 0.58), high * 1.04, r.randf_range(0.38, 0.52)), ["stone_cut", "ancient_cut", "stone_dark_cut"][r.randi() % 3], Vector3(r.randfn(0, 2), r.randfn(0, 14), r.randfn(0, 2)), 4, 0.14)
					y += high
		for k in 3:
			Stones.block(tm, Vector3(mid_x + [0.0, 0.10, -0.06][k], [-0.16, -0.33, -0.37][k], HZ + [0.36, 0.80, 1.40][k]), Vector3([1.15, 1.0, 0.66][k], [0.22, 0.2, 0.16][k], [0.5, 0.52, 0.44][k]), "stone_dark_cut", Vector3(r.randfn(0, 1.5), r.randfn(0, 7), 0), 5, 0.12)
		tm.add_shape(TownMesh.box_shape(Vector3(1.1, 0.10, 1.0)), Transform3D(Basis(Vector3.RIGHT, 0.34), Vector3(mid_x, -0.16, HZ + 0.50)), "stone")
		for k in 30:
			var s := 1.0 if r.randf() < 0.5 else -1.0
			var p := Vector3(r.randf_range(-HX, HX), -up - 0.03, s * (HZ + 0.10 + absf(r.randfn(0, 0.16))))
			if k % 3 == 0:
				p = Vector3(s * (HX + 0.14 + absf(r.randfn(0, 0.14))), -up - 0.03, r.randf_range(-HZ, HZ))
			if absf(p.x - mid_x) < 0.75 and p.z > 0.0:
				continue
			tm.herb(["tussock", "meadow", "nettle", "dock", "spikes", "daisy"][r.randi() % 6], p, r.randf_range(0.45, 0.95), r.randf() * TAU, Color(0.84, 0.82, 0.62))
		F.barrel(tm, Vector3(-HX - 0.55, -up, -HZ + 0.1))
	F.bench(tm, Vector3(0.45, -up, HZ + 0.62), 180.0, 1.5)
	W.bucket(tm, Vector3(-0.42, -up, HZ + 0.62), false)
	W.rope_coil(tm, Vector3(HX - 0.25, -up + 0.03, HZ + 0.75), 0.27, 5)
	Farm.oar(tm, Vector3(-HX - 0.50, -up, HZ - 0.25), Vector3(-HX - 0.14, 2.05, HZ - 0.5), seed_value + 470, Vector3.BACK, "paint_red")


# ---------------------------------------------------------------- inside

static func _inside(tm: TownMesh, seed_value: int, o: Dictionary, laid: Array) -> void:
	var r := J.dice(seed_value + 6)
	for k in 24:
		var z := lerpf(-HZ + 0.04, HZ - 0.04, k / 23.0)
		var c := r.randf_range(-1.2, 1.2)
		for e: Vector2 in [Vector2(-HX - 0.05, c - 0.004), Vector2(c + 0.004, HX + 0.05)]:
			J.beam(tm, Vector3(e.x, -0.025 + r.randfn(0, 0.002), z), Vector3(e.y, -0.025 + r.randfn(0, 0.002), z), 0.159, 0.05, ["timber_old", "wood", "timber_old", "wood_dark", "timber_old"][r.randi() % 5], seed_value + 500 + k, {"arris": 0.006, "up": Vector3.UP})
	for s: float in [-1.0, 1.0]:      # the ceiling, plank by plank, and her beams under it
		for q in 9:
			var z0 := HZ * (1.0 - q / 9.0)
			var z1 := HZ * (1.0 - (q + 1.04) / 9.0)
			J.sheet(tm, 4, 2, ["timber_old", "wood", "timber_old", "wood_dark"][r.randi() % 4], Vector3(0, -1, -0.2 * s), Vector2(HX * 2.0, 0.22), func(u: float, v: float) -> Vector3:
				var z := maxf(lerpf(z0, z1, v), 0.0)
				return Vector3((u - 0.5) * (HX * 2.0 + 0.5), _roof(z) + 0.02, z * s), false, Vector2(TownMesh.SOLID_WOOD + 64.0 * r.randi_range(1, 50), r.randf() * 20.0))
	for x: float in [-2.25, -1.1, 0.95, 2.1]:
		var line := PackedVector3Array()
		for k in 13:
			var z := lerpf(-HZ, HZ, k / 12.0)
			line.append(Vector3(x, _roof(z) - 0.05, z))
		J.sweep(tm, line, 0.10, 0.12, "timber_old", seed_value + 530 + int(x * 3.0), {"arris": 0.016})
	if o.get("loft", false):      # the leaf-weaver lives by herself and for her work
		_weaver(tm, seed_value, r, laid)
		return
	_mended(tm, seed_value)
	_stove(tm, seed_value, r)
	_seat(tm, seed_value, r)
	_hammocks(tm, seed_value, r)
	_board(tm, seed_value, r)
	_walls_inside(tm, seed_value, r, o, laid)


## Where a board gave way it was mended with what lay about: the lid of a tin, a piece of another ship.
static func _mended(tm: TownMesh, seed_value: int) -> void:
	var r := J.dice(seed_value + 21)
	for s: float in [-1.0, 1.0]:      # a bent plank under either end of the roof covers where the gable's boards were cut short
		var arch := PackedVector3Array()
		for k in 25:
			var z := lerpf(-HZ + 0.03, HZ - 0.03, k / 24.0)
			arch.append(Vector3(s * (HX - 0.085), _roof(z) - 0.115, z))
		J.sweep(tm, arch, 0.24, 0.030, "timber_old", seed_value + 1030 + int(s), {"arris": 0.008, "up": Vector3(s, 0, 0)})
	for e: Array in [[-1.05, 0.72, 0.34, 0.20, 0], [1.55, -0.30, 0.44, 0.17, 0], [-0.60, -0.42, 0.30, 0.17, 0], [0.35, 1.30, 0.50, 0.16, 0]]:
		var c := Vector3(e[0], 0.006, e[1])
		var turn := r.randfn(0, 9.0)
		tm.push_at(c, turn)
		J.beam(tm, Vector3(-float(e[2]) * 0.5, 0, 0), Vector3(float(e[2]) * 0.5, 0, 0), e[3], 0.008 if e[4] else 0.020, "iron_rust" if e[4] else "timber_fresh", seed_value + 1000 + int(float(e[0]) * 9.0), {"arris": 0.003, "up": Vector3.UP})
		for k in 6:
			tm.blob(Vector3((float(k % 3) - 1.0) * float(e[2]) * 0.42, 0.010, (-0.40 if k < 3 else 0.40) * float(e[3])), Vector3(0.007, 0.005, 0.007), "iron", 6, 4)
		tm.pop()


## The leaf-weaver's room: a pot-bellied stove, a box bed across the blind end, a standing loom with the day's work on it,
## her cutting bench under the stern lights, and a ladder to the hutch on the roof.
static func _weaver(tm: TownMesh, seed_value: int, r: RandomNumberGenerator, laid: Array) -> void:
	_mended(tm, seed_value)
	# the stove: a cast belly on three feet, in a tray of sand
	tm.push_at(Vector3(STOVE.x, 0, STOVE.z))
	for e: Array in [[Vector3(-0.50, 0.03, -0.46), Vector3(0.50, 0.03, -0.46)], [Vector3(-0.50, 0.03, 0.46), Vector3(0.50, 0.03, 0.46)], [Vector3(-0.50, 0.03, -0.46), Vector3(-0.50, 0.03, 0.46)], [Vector3(0.50, 0.03, -0.46), Vector3(0.50, 0.03, 0.46)]]:
		J.beam(tm, e[0], e[1], 0.06, 0.09, "timber_old", seed_value + 1100 + int((e[0] as Vector3).x * 5.0 + (e[1] as Vector3).z * 3.0), {"arris": 0.01})
	tm.box(Vector3(0, 0.012, 0), Vector3(0.96, 0.03, 0.88), "clay_joint", Vector3.ZERO, false)
	for k in 28:      # old bricks laid on their flats, no two fired alike
		var row := k / 4
		Stones.block(tm, Vector3(-0.355 + 0.237 * (k % 4) + (0.02 if row % 2 else -0.02), 0.030 + r.randfn(0, 0.002), -0.378 + 0.126 * row), Vector3(0.24, 0.06, 0.12), "brick_worn", Vector3(0, r.randfn(0, 1.0), 0), 2, 0.05)
	J.turned(tm, Vector3(0, 0.20, 0), [Vector2(0.0, 0.0), Vector2(0.20, 0.0), Vector2(0.235, 0.02), Vector2(0.235, 0.05), Vector2(0.20, 0.07), Vector2(0.215, 0.12), Vector2(0.275, 0.22), Vector2(0.300, 0.33), Vector2(0.285, 0.44), Vector2(0.225, 0.54), Vector2(0.205, 0.58), Vector2(0.235, 0.60), Vector2(0.235, 0.63), Vector2(0.200, 0.65), Vector2(0.185, 0.72), Vector2(0.245, 0.76), Vector2(0.255, 0.785), Vector2(0.0, 0.79)], 26, "iron")
	for y: float in [0.245, 0.815, 0.965]:
		W._hoop(tm, Vector3(0, y, 0), 0.238, 0.014, "iron_rust", 26)
	for k in 8:      # ribs cast down its belly
		var a := TAU * (k + 0.5) / 8.0
		var d := Vector3(cos(a), 0, sin(a))
		tm.tube([d * 0.212 + Vector3(0, 0.30, 0), d * 0.283 + Vector3(0, 0.42, 0), d * 0.306 + Vector3(0, 0.53, 0), d * 0.290 + Vector3(0, 0.64, 0), d * 0.226 + Vector3(0, 0.75, 0)], [0.009, 0.013, 0.014, 0.013, 0.009], "iron_rust" if k % 3 == 0 else "iron", 6)
	for k in 3:
		var a := TAU * k / 3.0 + 0.5
		var d := Vector3(cos(a), 0, sin(a))
		J.sweep(tm, Kit.curve([d * 0.18 + Vector3(0, 0.22, 0), d * 0.27 + Vector3(0, 0.15, 0), d * 0.25 + Vector3(0, 0.07, 0), d * 0.32 + Vector3(0, 0.035, 0)], 3), 0.05, 0.04, "iron", seed_value + 1110 + k, {"arris": 0.01})
	tm.box(Vector3(0, 0.47, 0.290), Vector3(0.20, 0.17, 0.03), BLACK, Vector3(-4, 0, 0), false)      # its mouth, the door swung aside
	tm.flame(Vector3(0.0, 0.40, 0.262), 0.13, 0.14)
	tm.flame(Vector3(0.05, 0.40, 0.270), 0.09, 0.10)
	tm.push_at(Vector3(-0.11, 0.47, 0.305), -112.0)
	J.beam(tm, Vector3(0.0, 0, 0), Vector3(0.21, 0, 0), 0.18, 0.018, "iron", seed_value + 1115, {"arris": 0.008, "up": Vector3.BACK})
	W._flat(tm, Vector3(0.105, 0, 0.012), Vector3(90, 0, 0), 1.0)
	W._hoop(tm, Vector3.ZERO, 0.055, 0.007, "iron_rust", 16)
	tm.pop()
	tm.pop()
	tm.tube([Vector3(0, 0.98, -0.05), Vector3(0, 1.5, -0.05), Vector3(0.0, _roof(STOVE.z) + 0.1, 0.0)], [0.075, 0.075, 0.08], "iron", 16)
	for y: float in [1.10, 1.62]:
		W._hoop(tm, Vector3(0, y, -0.045), 0.088, 0.03, "iron_rust", 16)
	tm.pot("jug", Vector3(0.12, 0.99, 0.10), seed_value + 1120, 0.40)
	tm.add_shape(TownMesh.cyl_shape(0.36, 1.1), Transform3D(Basis(), Vector3(0, 0.55, 0)), "iron")
	tm.pop()
	J.sheet(tm, 12, 9, "iron_rust", Vector3.BACK, Vector2(1.3, 1.2), func(u: float, v: float) -> Vector3:
		return Vector3(STOVE.x + (u - 0.5) * 1.05, 0.12 + v * 1.25, -HZ + 0.075 + 0.007 * sin(u * 33.0)), true)
	for k in 11:      # wood under the ladder
		var q := Vector3(0.50, 0.075 + 0.118 * (k / 4), -1.64 + 0.125 * (k % 4) + 0.055 * (k / 4))
		Kit.limb(tm, [q, q + Vector3(0.36 + r.randfn(0, 0.03), 0.0, 0)], 0.060, 0.054, ["timber_old", "bark", "wood_dark"][r.randi() % 3], seed_value + 1130 + k, 7, 0.14, 0.2)
	_box_bed(tm, seed_value, r)
	_loom(tm, seed_value, r)
	_bench(tm, seed_value, r, laid)
	# up to the hutch
	var foot := Vector3(1.38, 0.0, -1.30)
	var top := Vector3(1.38, _roof(-0.42) + 0.02, -0.42)
	for s: float in [-0.21, 0.21]:
		J.beam(tm, foot + Vector3(s, 0, 0), top + Vector3(s, 0, 0), 0.055, 0.085, "timber_old", seed_value + 1150 + int(s * 9.0), {"arris": 0.012, "up": Vector3.BACK})
	for k in 9:
		var p := foot.lerp(top, 0.09 + k * 0.103)
		Kit.limb(tm, [p - Vector3(0.24, 0, 0), p + Vector3(0, -0.006, 0), p + Vector3(0.24, 0, 0)], 0.019, 0.019, "wood", seed_value + 1155 + k, 8, 0.05)
	for e: Array in [[1.05, 1.71, -0.56], [1.05, 1.71, 0.10]]:      # the hatch's frame, and the dark over it
		J.beam(tm, Vector3(e[0], _roof(e[2]) - 0.015, e[2]), Vector3(e[1], _roof(e[2]) - 0.015, e[2]), 0.08, 0.05, "timber_old", seed_value + 1165 + int(float(e[2]) * 9.0), {"arris": 0.01, "up": Vector3.UP})
	for x: float in [1.07, 1.69]:
		J.beam(tm, Vector3(x, _roof(-0.56) - 0.015, -0.56), Vector3(x, _roof(0.10) - 0.015, 0.10), 0.08, 0.05, "timber_old", seed_value + 1168 + int(x * 3.0), {"arris": 0.01, "up": Vector3.UP})
	tm.quad(Vector3(1.10, _roof(-0.52) + 0.004, -0.52), Vector3(1.66, _roof(-0.52) + 0.004, -0.52), Vector3(1.66, _roof(0.06) + 0.004, 0.06), Vector3(1.10, _roof(0.06) + 0.004, 0.06), BLACK, [], [Vector3.DOWN, Vector3.DOWN, Vector3.DOWN, Vector3.DOWN])
	tm.add_shape(TownMesh.box_shape(Vector3(0.5, 1.6, 0.75)), Transform3D(Basis(), Vector3(1.38, 0.8, -1.2)), "timber")
	# a line from wall to wall, and the small leaves of the second cut drying on it
	var line := Kit.rope(tm, Vector3(-1.55, 2.10, -HZ + 0.1), Vector3(-1.45, 2.10, HZ - 0.1), 0.12, 0.008, "rope", 14)
	for k in range(1, 13):
		_note(tm, laid, "cutleaf", Transform3D(Basis(Vector3.UP, r.randfn(0, 0.22)).scaled(Vector3.ONE * r.randf_range(0.20, 0.30)), line[k] - Vector3(0, 0.01, 0)))
	for e: Array in [[0.95, -1.05, 0], [-0.55, 0.72, 1], [-0.2, 1.05, 0]]:
		Bits.strung(tm, Vector3(e[0], _roof(e[1]) - 0.08, e[1]), r) if e[2] == 1 else W.herb_braid(tm, Vector3(e[0], _roof(e[1]) - 0.08, e[1]), r, false)
	# a round mat, plaited of leaf ribs
	var c := Vector3(-0.62, 0.012, 0.42)
	var ring := 0.05
	var k := 0
	while ring < 0.66:
		var pts := []
		var many := maxi(int(ring * 62.0), 22)
		for q in many + 1:
			var a := TAU * q / many
			pts.append(c + Vector3(cos(a) * ring, 0.004 * sin(a * 9.0 + k), sin(a) * ring))
		tm.tube(pts, pts.map(func(_p: Vector3) -> float: return 0.021), ["cloth_deep_moss", "cloth_oat", "cloth_moss", "cloth_brown", "cloth_deep_moss", "cloth_rust"][(k * 5 + k / 2) % 6], 6)
		ring += 0.039
		k += 1
	W.cloak_on_peg(tm, Vector3(-0.42, 1.70, HZ - 0.08), 180.0, "cloth_deep_rust")
	W.boots(tm, Vector3(-0.44, 0.0, HZ - 0.26), 184.0)
	W.broom(tm, Vector3(0.86, 0.0, -HZ + 0.20), 0.0, 8.0)
	Kit.rope(tm, Vector3(LAMP.x, _roof(LAMP.z) + 0.0, LAMP.z), LAMP + Vector3(0, 0.34, 0), 0.0, 0.008, "rope", 3)
	Bits.lamp(tm, LAMP + Vector3(0, -0.06, 0), 0.62)


static func _box_bed(tm: TownMesh, seed_value: int, r: RandomNumberGenerator) -> void:
	var x0 := -HX + 0.06
	var x1 := -1.80
	var high := 0.50
	J.beam(tm, Vector3(x1, 0.27, -HZ + 0.06), Vector3(x1, 0.27, HZ - 0.06), 0.42, 0.045, "timber_old", seed_value + 1200, {"arris": 0.012, "up": Vector3.RIGHT})
	for k in 3:      # three doors under it, each from a different cupboard
		var z := -1.18 + k * 1.18
		J.beam(tm, Vector3(x1 + 0.032, 0.11, z), Vector3(x1 + 0.032, 0.43, z), 0.86, 0.022, ["timber_old", "timber_fresh", "wood"][k], seed_value + 1202 + k, {"arris": 0.010, "up": Vector3.RIGHT})
		for s: float in [-0.33, 0.33]:
			J.beam(tm, Vector3(x1 + 0.050, 0.13, z + s), Vector3(x1 + 0.050, 0.41, z + s), 0.06, 0.016, "timber_old", seed_value + 1206 + k, {"arris": 0.005, "up": Vector3.RIGHT})
		tm.blob(Vector3(x1 + 0.060, 0.30, z + 0.24), Vector3(0.022, 0.022, 0.022), "iron", 8, 6)
	for z: float in [-HZ + 0.10, HZ - 0.10]:      # posts, and a carved board over it
		J.beam(tm, Vector3(x1, 0.0, z), Vector3(x1, EAVE - 0.05, z), 0.09, 0.09, "timber_old", seed_value + 1210 + int(z * 3.0), {"arris": 0.014})
	var arch := PackedVector3Array()
	for k in 21:
		var t := k / 20.0 * 2.0 - 1.0
		arch.append(Vector3(x1, 1.92 + 0.10 * (1.0 - t * t) + 0.018 * sin(t * 15.0), t * (HZ - 0.10)))
	J.sweep(tm, arch, 0.05, 0.19, "timber_fresh", seed_value + 1214, {"arris": 0.014, "up": Vector3.UP})
	var bed := func(u: float, v: float) -> Vector3:      # u across from the wall, v along it
		var e := minf(minf(1.0 - u, 1.0) * 0.9, minf(v, 1.0 - v) * 3.6) / 0.14
		e = clampf(e, 0.0, 1.0)
		return Vector3(lerpf(x0, x1 + 0.03, u), high - 0.02 + 0.13 * sqrt(1.0 - (1.0 - e) * (1.0 - e)) - 0.04 * exp(-pow((u - 0.5) / 0.22, 2.0)) * smoothstep(0.05, 0.2, v), lerpf(-HZ + 0.10, HZ - 0.10, v))
	J.sheet(tm, 12, 26, "cloth_bed", Vector3.UP, Vector2(1.0, 3.6), bed)
	for i in 5:
		for j in 13:
			var puff := r.randf_range(0.016, 0.026)
			J.sheet(tm, 4, 4, ["cloth_moss", "cloth_oat", "cloth_deep_moss", "cloth_rust", "cloth_cream", "cloth_brown", "cloth_deep_rust"][(i * 4 + j * 3 + (i * j) % 3) % 7], Vector3.UP, Vector2(0.2, 0.2), func(u: float, v: float) -> Vector3:
				var p: Vector3 = bed.call(0.03 + 0.95 * (i + u) / 5.0, 0.26 + 0.72 * (j + v) / 13.0)
				return p + Vector3(0, 0.026 + puff * pow(maxf(sin(u * PI) * sin(v * PI), 0.0), 0.45) + 0.012 * sin((j + v) * 1.9 + i), 0))
	J.sheet(tm, 26, 4, "cloth_deep_moss", Vector3.RIGHT, Vector2(2.6, 0.2), func(u: float, v: float) -> Vector3:
		var p: Vector3 = bed.call(0.98, lerpf(0.26, 0.98, u))
		return Vector3(x1 + 0.052 + 0.012 * sin(u * 41.0) * v, lerpf(p.y + 0.03, high - 0.035 - 0.012 * sin(u * 13.0), v), p.z), true)
	Bits.pad(tm, Vector3((x0 + x1) * 0.5, high + 0.15, -HZ + 0.46), Vector3(0.72, 0.17, 0.42), "cloth_cream", seed_value + 1220, 0.42)
	Bits.pad(tm, Vector3((x0 + x1) * 0.5 + 0.02, high + 0.25, -HZ + 0.36), Vector3(0.52, 0.14, 0.34), "cloth_rust", seed_value + 1221, 0.5)
	J.beam(tm, Vector3(-HX + 0.15, 1.33, -0.9), Vector3(-HX + 0.15, 1.32, 1.1), 0.22, 0.055, "timber_old", seed_value + 1224, {"arris": 0.010, "up": Vector3.UP})
	for z: float in [-0.62, 0.84]:      # on two knees of grown wood
		J.sweep(tm, PackedVector3Array([Vector3(-HX + 0.075, 1.08, z), Vector3(-HX + 0.082, 1.17, z), Vector3(-HX + 0.125, 1.255, z), Vector3(-HX + 0.225, 1.295, z)]), 0.050, 0.045, "timber_old", seed_value + 1225 + int(z * 9.0), {"arris": 0.010, "up": Vector3.BACK})
	for k in 3:      # three books, their backs to the room
		W.book(tm, Vector3(-HX + 0.16 + 0.01 * k, 1.353 + 0.045 * k, -0.62 + 0.02 * (k % 2)), 180.0 + r.randfn(0, 9.0), ["leather", "book_green", "book_red"][k], Vector3(0.17 - 0.012 * k, 0.045, 0.25 - 0.03 * k))
	W.candle(tm, Vector3(-HX + 0.16, 1.353, -0.24), 0.10)
	W.jar(tm, Vector3(-HX + 0.15, 1.353, 0.20), "clay", 0.5)
	tm.pot("bowl", Vector3(-HX + 0.15, 1.353, 0.62), seed_value + 1226, 0.4)
	for s: float in [-1.0, 1.0]:      # a curtain of old sail on either side
		J.cloth(tm, 14, 12, "cloth_oat", 0, Vector2(0.7, 1.5), func(u: float, v: float) -> Vector3:
			return Vector3(x1 - 0.045 + 0.030 * sin(u * 26.0) * (0.5 + 0.5 * v), lerpf(1.90, 0.62, v), s * (HZ - 0.14 - u * (0.20 + 0.10 * v))), "b", 41.0)
	tm.add_shape(TownMesh.box_shape(Vector3(x1 - x0 + 0.05, 0.6, HZ * 2.0 - 0.1)), Transform3D(Basis(), Vector3((x0 + x1) * 0.5, 0.3, 0)), "wood")


## Two posts and two beams as thick as a leg; on it strips of sailleaf woven over cord, half done.
static func _loom(tm: TownMesh, seed_value: int, r: RandomNumberGenerator) -> void:
	tm.push_at(Vector3(0.96, 0, 0.86), 24.0)
	var wide := 0.62
	for s: float in [-1.0, 1.0]:
		J.beam(tm, Vector3(s * wide, 0.0, 0.0), Vector3(s * wide, 1.66, -0.05), 0.085, 0.10, "timber_old", seed_value + 1300 + int(s), {"arris": 0.016, "up": Vector3.BACK})
		J.beam(tm, Vector3(s * wide, 0.045, -0.34), Vector3(s * wide, 0.045, 0.34), 0.09, 0.08, "timber_old", seed_value + 1303 + int(s), {"arris": 0.014})
		for z: float in [-0.26, 0.26]:
			J.beam(tm, Vector3(s * wide, 0.08, z), Vector3(s * wide, 0.42, signf(z) * 0.03), 0.05, 0.05, "timber_old", seed_value + 1306 + int(s * 2.0 + z * 9.0), {"arris": 0.008})
	for y: float in [0.34, 1.56]:      # cloth beam and warp beam, turned by pegs
		tm.push(Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(wide + 0.14, y, 0.0)))
		J.turned(tm, Vector3.ZERO, [Vector2(0.0, 0.0), Vector2(0.045, 0.0), Vector2(0.054, 0.012), Vector2(0.054, 0.07), Vector2(0.046, 0.085), Vector2(0.050, 0.14), Vector2(0.050, wide * 2.0 + 0.14), Vector2(0.046, wide * 2.0 + 0.195), Vector2(0.054, wide * 2.0 + 0.21), Vector2(0.054, wide * 2.0 + 0.27), Vector2(0.045, wide * 2.0 + 0.28), Vector2(0.0, wide * 2.0 + 0.28)], 14, "wood")
		tm.pop()
		for k in 2:
			var a := 0.6 + k * PI * 0.5
			var d := Vector3(0, sin(a), cos(a))
			tm.tube([Vector3(wide + 0.10, y, 0) - d * 0.13, Vector3(wide + 0.10, y, 0) + d * 0.13], [0.011, 0.011], "timber_old", 6)
	var n := 34
	for k in n:
		var x := lerpf(-wide + 0.10, wide - 0.10, k / (n - 1.0))
		var off := 0.012 * (1.0 if k % 2 else -1.0)
		tm.tube([Vector3(x, 0.34, 0.055), Vector3(x, 0.95, 0.050 + off), Vector3(x, 1.56, 0.050)], [0.0032, 0.0032, 0.0032], "rope", 3)
	var greens := ["cloth_moss", "cloth_deep_moss", "cloth_moss", "cloth_brown", "cloth_deep_moss", "cloth_rust", "cloth_moss", "cloth_oat"]
	for k in 21:      # the weft: leaf, torn in strips two fingers wide, a pattern of sails coming up in it
		var y := 0.385 + k * 0.030
		for part in 6:
			var x0 := lerpf(-wide + 0.08, wide - 0.08, part / 6.0)
			var x1 := lerpf(-wide + 0.08, wide - 0.08, (part + 1.0) / 6.0)
			var mat: String = greens[(k / 3) % greens.size()]
			if k % 9 > 1 and absf(part - 2.5) < 2.6 - (k % 9) * 0.34:
				mat = "cloth_cream" if k < 10 else "cloth_deep_rust"
			J.sheet(tm, 8, 2, mat, Vector3.BACK, Vector2(0.2, 0.03), func(u: float, v: float) -> Vector3:
				var x := lerpf(x0, x1, u)
				return Vector3(x, y + (v - 0.5) * 0.031 + 0.003 * sin(x * 21.0 + k), 0.055 + 0.0075 * sin(x * 84.0 + PI * k) + 0.004 * sin(v * PI)), true)
	J.beam(tm, Vector3(-wide - 0.05, 1.045, 0.075), Vector3(wide + 0.05, 1.055, 0.075), 0.045, 0.016, "wood", seed_value + 1320, {"arris": 0.006, "up": Vector3.BACK})      # the sword that beats it down
	for s: float in [-1.0, 1.0]:      # ends of leaf that are still to be worked in
		for k in 5:
			var p := Vector3(s * (wide - 0.09), 0.44 + k * 0.115 + r.randfn(0, 0.02), 0.06)
			var l := r.randf_range(0.10, 0.26)
			J.sheet(tm, 1, 5, greens[r.randi() % greens.size()], Vector3.BACK, Vector2(0.03, l), func(u: float, v: float) -> Vector3:
				return p + Vector3(s * (0.03 + 0.05 * sin(v * 2.4)) + (u - 0.5) * 0.026, -v * l, 0.02 + 0.03 * sin(v * 3.0)), true)
	tm.add_shape(TownMesh.box_shape(Vector3(1.4, 1.6, 0.4)), Transform3D(Basis(), Vector3(0, 0.8, 0)), "wood")
	tm.pop()
	F.stool(tm, Vector3(0.62, 0, 0.12))
	Bits.basket(tm, Vector3(0.18, 0.0, 1.28), "yarn", r, 1.05)


## Under the stern lights: a plank on trestles, scored by the knife, leaves rolled and sorted, her pots of stain.
static func _bench(tm: TownMesh, seed_value: int, r: RandomNumberGenerator, laid: Array) -> void:
	var x := HX - 0.38
	for k in 3:
		J.beam(tm, Vector3(x - 0.20 + k * 0.20, 0.76, -HZ + 0.14), Vector3(x - 0.20 + k * 0.20, 0.76 + r.randfn(0, 0.003), HZ - 0.16), 0.196, 0.05, ["timber_old", "wood", "timber_old"][k], seed_value + 1400 + k, {"arris": 0.010, "up": Vector3.UP})
	for z: float in [-1.25, 1.15]:
		J.beam(tm, Vector3(x - 0.26, 0.70, z), Vector3(x + 0.26, 0.70, z), 0.08, 0.07, "timber_old", seed_value + 1404 + int(z), {"arris": 0.012})
		for s: float in [-1.0, 1.0]:
			for q: float in [-1.0, 1.0]:
				J.beam(tm, Vector3(x + s * 0.20, 0.68, z + q * 0.02), Vector3(x + s * 0.24, 0.0, z + q * 0.22), 0.05, 0.05, "timber_old", seed_value + 1406 + int(s * 2.0 + q + z * 5.0), {"arris": 0.009})
	for k in 7:      # rolled leaves, tied
		var p := Vector3(x + 0.06, 0.835 + 0.088 * (k / 4), -1.42 + 0.115 * (k % 4) + 0.057 * (k / 4))
		var mat: String = ["cloth_moss", "cloth_deep_moss", "cloth_brown"][k % 3]
		tm.tube([p - Vector3(0.24, 0, 0), p, p + Vector3(0.22, 0, 0)], [0.050, 0.046, 0.052], mat, 12)
		for s: float in [-0.25, 0.23]:
			W._flat(tm, p + Vector3(s, 0, 0), Vector3(0, 0, 90), 1.0)
			for q in 3:
				W._hoop(tm, Vector3.ZERO, 0.014 + 0.014 * q, 0.006, mat, 12)
			tm.pop()
		for s: float in [-0.12, 0.12]:
			W._flat(tm, p + Vector3(s, 0, 0), Vector3(0, 0, 90), 1.0)
			W._hoop(tm, Vector3.ZERO, 0.052, 0.006, "rope", 14)
			tm.pop()
	_note(tm, laid, "cutleaf", Transform3D((Basis(Vector3.UP, 0.25) * Basis(Vector3.BACK, PI * 0.5)).scaled(Vector3.ONE * 0.36), Vector3(x - 0.26, 0.80, -0.22)))      # one laid out to be cut
	J.beam(tm, Vector3(x - 0.10, 0.795, 0.20), Vector3(x + 0.05, 0.795, 0.27), 0.034, 0.020, "wood", seed_value + 1420, {"arris": 0.006})      # her knife
	J.beam(tm, Vector3(x + 0.05, 0.795, 0.27), Vector3(x + 0.25, 0.795, 0.36), 0.036, 0.004, "steel", seed_value + 1421, {"arris": 0.001})
	for k in 4:
		tm.pot(["bowl", "jug", "bowl", "planter"][k], Vector3(x + 0.12 - 0.05 * (k % 2), 0.785, 0.56 + k * 0.20), seed_value + 1424 + k, [0.42, 0.40, 0.36, 0.34][k])
	W.candle(tm, Vector3(x - 0.16, 0.785, 0.62), 0.12)
	W.round_loaf(tm, Vector3(x - 0.14, 0.785, 1.12), 0.7)
	Bits.basket(tm, Vector3(x, 0.0, 0.20), "herbs", r, 1.1)
	W.sack(tm, Vector3(x + 0.05, 0.0, -0.55), 30.0, "hessian", 0.85, true)
	F.stool(tm, Vector3(x - 0.68, 0, -0.62))
	for s: float in [-1.0, 1.0]:
		J.cloth(tm, 16, 12, "cloth_rust" if s < 0.0 else "cloth_oat", 1, Vector2(0.42, 0.72), func(u: float, v: float) -> Vector3:      # down to the sill, not a pair
			return Vector3(HX - 0.14 + 0.024 * sin(u * 30.0) * (0.6 + 0.4 * v), lerpf(1.84, 1.10, v), s * lerpf(1.50, 1.14 - 0.05 * v * v, u)), "b", 9.0)
	Kit.limb(tm, [Vector3(HX - 0.14, 1.86, -1.58), Vector3(HX - 0.14, 1.85, 0), Vector3(HX - 0.14, 1.86, 1.58)], 0.014, 0.014, "timber_fresh", seed_value + 1430, 6, 0.05)
	tm.add_shape(TownMesh.box_shape(Vector3(0.66, 0.8, HZ * 2.0 - 0.3)), Transform3D(Basis(), Vector3(x, 0.4, 0)), "wood")


const BLACK := Bits.SOOT      ## iron gone black with soot and stove polish ("iron" and "coal" have flakes too big for this)


## The galley's stove: an iron box on feet, its door ajar, a pot and a kettle on it, tin behind it against the heat.
static func _stove(tm: TownMesh, seed_value: int, r: RandomNumberGenerator) -> void:
	tm.box(Vector3(STOVE.x, 0.010, STOVE.z + 0.02), Vector3(1.30, 0.03, 1.16), "clay_joint", Vector3.ZERO, false)      # what shows between the slabs
	for k in 9:      # it stands on a tray of stones
		Stones.block(tm, Vector3(STOVE.x - 0.44 + 0.44 * (k % 3), 0.012, STOVE.z - 0.38 + 0.40 * (k / 3)), Vector3(0.425, 0.06, 0.385), "fieldstone_dark" if k % 2 else "fieldstone", Vector3(0, r.randfn(0, 0.8), 0), 4, 0.05)
	tm.push_at(Vector3(STOVE.x, 0.04, STOVE.z))
	for x: float in [-0.30, 0.30]:
		for z: float in [-0.20, 0.20]:
			J.sweep(tm, Kit.curve([Vector3(x * 1.15, 0.0, z * 1.2), Vector3(x * 1.08, 0.09, z * 1.1), Vector3(x, 0.20, z)], 3), 0.05, 0.05, BLACK, seed_value + 550 + int(x * 9.0 + z * 5.0), {"arris": 0.01})
	var w := 0.38
	var d := 0.27
	J.beam(tm, Vector3(-w, 0.45, -d), Vector3(w, 0.45, -d), 0.52, 0.03, "iron", seed_value + 560, {"arris": 0.008, "up": Vector3.BACK})
	for s: float in [-1.0, 1.0]:
		J.beam(tm, Vector3(s * w, 0.45, -d), Vector3(s * w, 0.45, d), 0.52, 0.03, "iron", seed_value + 561 + int(s), {"arris": 0.008, "up": Vector3.RIGHT})
		J.beam(tm, Vector3(s * 0.29, 0.19, d), Vector3(s * 0.29, 0.71, d), 0.20, 0.032, "iron", seed_value + 564 + int(s), {"arris": 0.008, "up": Vector3.BACK})
	for y: float in [0.225, 0.655]:
		J.beam(tm, Vector3(-w, y, d), Vector3(w, y, d), 0.10, 0.032, "iron", seed_value + 567 + int(y * 9.0), {"arris": 0.008, "up": Vector3.BACK})
	for s: float in [-1.0, 1.0]:      # cast edges, rivets, and the places where the black has burnt off it
		for z: float in [-d, d]:
			J.beam(tm, Vector3(s * (w + 0.004), 0.20, z * 1.01), Vector3(s * (w + 0.004), 0.71, z * 1.01), 0.05, 0.05, "iron", seed_value + 590 + int(s * 2.0 + z * 9.0), {"arris": 0.012})
			for y: float in [0.24, 0.35, 0.46, 0.57, 0.68]:
				tm.blob(Vector3(s * (w + 0.030), y, z * 1.01), Vector3(0.008, 0.011, 0.011), "iron_rust", 7, 5)
		J.beam(tm, Vector3(s * (w + 0.016), 0.45, -0.17), Vector3(s * (w + 0.016), 0.45, 0.17), 0.34, 0.016, "iron", seed_value + 594 + int(s), {"arris": 0.014, "up": Vector3.RIGHT})      # a panel, and a ship cast in it
		var ship := PackedVector3Array()
		for k in 9:
			ship.append(Vector3(s * (w + 0.028), 0.40 + 0.05 * pow((k - 4) / 4.0, 2.0), (k - 4) * 0.028))
		J.sweep(tm, ship, 0.022, 0.014, BLACK, seed_value + 596, {"arris": 0.004, "up": Vector3.RIGHT})
		tm.tri(Vector3(s * (w + 0.030), 0.43, 0.005), Vector3(s * (w + 0.030), 0.56, 0.005), Vector3(s * (w + 0.030), 0.43, 0.085), BLACK, [], [Vector3(s, 0, 0), Vector3(s, 0, 0), Vector3(s, 0, 0)])
		tm.tri(Vector3(s * (w + 0.030), 0.43, 0.085), Vector3(s * (w + 0.030), 0.56, 0.005), Vector3(s * (w + 0.030), 0.43, 0.005), BLACK, [], [Vector3(s, 0, 0), Vector3(s, 0, 0), Vector3(s, 0, 0)])
	for k in 9:
		tm.blob(Vector3(-0.34 + k * 0.085, 0.675, d + 0.020), Vector3(0.010, 0.010, 0.007), "iron_rust", 7, 5)
	J.beam(tm, Vector3(-w - 0.06, 0.700, d + 0.055), Vector3(w + 0.06, 0.700, d + 0.055), 0.028, 0.028, "iron_rust", seed_value + 598, {"arris": 0.008})      # the rail one dries a cloth on
	J.cloth(tm, 6, 7, "cloth_brown", 4, Vector2(0.24, 0.30), func(u: float, v: float) -> Vector3:
		return Vector3(-0.36 + u * 0.13 + 0.01 * sin(v * 5.0), 0.716 - v * 0.27, d + 0.074 + 0.012 * sin(u * 9.0) * v), "lrb", 5.0)
	for x: float in [-0.17, 0.17]:      # its two rings
		W._flat(tm, Vector3(x, 0.744, 0.0), Vector3(0, 0, 0), 1.0)
		W._hoop(tm, Vector3.ZERO, 0.125, 0.008, "iron_rust", 20)
		tm.pop()
	J.beam(tm, Vector3(-w - 0.05, 0.725, 0), Vector3(w + 0.05, 0.725, 0), d * 2.0 + 0.12, 0.035, "iron", seed_value + 570, {"arris": 0.012, "up": Vector3.UP})
	tm.box(Vector3(0, 0.30, 0), Vector3(0.68, 0.02, 0.48), "coal", Vector3.ZERO, false)
	for k in 9:
		tm.blob(Vector3(r.randfn(0, 0.11), 0.325, r.randf_range(-0.05, 0.20)), Vector3(0.05, 0.035, 0.045), "coal", 7, 5)
	for k in 3:      # split wood laid in, and the glow under it
		Kit.limb(tm, [Vector3(-0.17 + 0.05 * k, 0.345 + 0.045 * (k % 2), 0.20 - 0.07 * k), Vector3(0.17 - 0.03 * k, 0.35 + 0.05 * ((k + 1) % 2), 0.17 - 0.05 * k)], 0.030, 0.026, "wood_dark", seed_value + 576 + k, 7, 0.14, 0.1)
	for k in 12:
		tm.blob(Vector3(r.randfn(0, 0.10), 0.325, r.randf_range(0.02, 0.23)), Vector3(r.randf_range(0.016, 0.03), 0.016, 0.02), "fire" if k % 2 else "coal", 6, 4)
	tm.flame(Vector3(-0.05, 0.35, 0.13), 0.20, 0.23)
	tm.flame(Vector3(0.07, 0.35, 0.17), 0.15, 0.18)
	tm.push_at(Vector3(-0.19, 0.28, d + 0.02), -158.0)      # its door, thrown back
	J.beam(tm, Vector3(0.0, 0.16, 0), Vector3(0.38, 0.16, 0), 0.33, 0.026, "iron", seed_value + 572, {"arris": 0.01, "up": Vector3.BACK})
	W._flat(tm, Vector3(0.19, 0.16, 0.02), Vector3(90, 0, 0), 1.0)
	W._hoop(tm, Vector3(0, 0, 0), 0.09, 0.012, BLACK, 16)
	tm.pop()
	tm.pop()
	W.cooking_pot(tm, Vector3(-0.17, 0.745, 0.0), "stew")
	tm.pot("jug", Vector3(0.22, 0.745, -0.05), seed_value + 575, 0.42)
	tm.tube([Vector3(0.20, 0.74, -0.15), Vector3(0.20, 1.3, -0.15), Vector3(0.0, _roof(STOVE.z) + 0.1, 0.0)], [0.075, 0.075, 0.08], "iron", 14)
	W._hoop(tm, Vector3(0.20, 1.28, -0.15), 0.088, 0.04, "iron_rust", 14)
	tm.add_shape(TownMesh.box_shape(Vector3(0.9, 1.1, 0.7)), Transform3D(Basis(), Vector3(0, 0.55, 0)), "iron")
	tm.pop()
	J.sheet(tm, 10, 8, "iron_rust", Vector3.BACK, Vector2(1.2, 1.1), func(u: float, v: float) -> Vector3:
		return Vector3(STOVE.x + (u - 0.5) * 1.15, 0.18 + v * 1.05, -HZ + 0.075 + 0.006 * sin(u * 21.0) * sin(v * 13.0)), true)
	for k in 8:
		Kit.limb(tm, [Vector3(-1.02, 0.07 + 0.115 * (k / 3), -1.60 + 0.125 * (k % 3) + 0.05 * (k / 3)), Vector3(-0.72, 0.07 + 0.115 * (k / 3), -1.60 + 0.125 * (k % 3) + 0.05 * (k / 3))], 0.06, 0.055, "timber_fresh" if k % 3 else "log", seed_value + 580 + k, 7, 0.14, 0.2)
	for k in 3:
		W.pan(tm, Vector3(0.52 + k * 0.20, 1.72 - 0.04 * (k % 2), -HZ + 0.11), 0.0, 0.10 + 0.015 * (k % 2))
	W.ladle(tm, Vector3(1.10, 1.72, -HZ + 0.11), 0.0)


## Under her stern lights: a chest to sit on as long as the room is wide, cushions of every cloth there was.
static func _seat(tm: TownMesh, seed_value: int, r: RandomNumberGenerator) -> void:
	var x := HX - 0.34
	J.beam(tm, Vector3(x - 0.24, 0.20, -HZ + 0.10), Vector3(x - 0.24, 0.20, HZ - 0.10), 0.38, 0.035, "timber_old", seed_value + 600, {"arris": 0.01, "up": Vector3.RIGHT})
	for k in 4:      # its panels
		J.beam(tm, Vector3(x - 0.265, 0.07, -1.32 + k * 0.88), Vector3(x - 0.265, 0.34, -1.32 + k * 0.88), 0.72, 0.022, "wood", seed_value + 601 + k, {"arris": 0.012, "up": Vector3.RIGHT})
	J.beam(tm, Vector3(x, 0.41, -HZ + 0.08), Vector3(x, 0.41, HZ - 0.08), 0.58, 0.04, "wood", seed_value + 606, {"arris": 0.012, "up": Vector3.UP})
	for k in 4:
		Bits.pad(tm, Vector3(x + 0.0, 0.50, -1.28 + k * 0.855), Vector3(0.50, 0.14, 0.83), ["cloth_deep_rust", "cloth_moss", "cloth_oat", "cloth_deep_slate"][(k + seed_value) % 4], seed_value + 610 + k, 0.4)
	for e: Array in [[-1.45, "cloth_cream", 20.0, 0.40, -74.0], [-1.12, "cloth_deep_rust", -8.0, 0.30, -60.0], [-0.60, "cloth_wine", -14.0, 0.34, -78.0], [1.40, "cloth_slate", -24.0, 0.42, -72.0], [1.02, "cloth_oat", 12.0, 0.32, -52.0]]:
		var big: float = e[3]
		tm.push(Transform3D(Basis(Vector3.UP, deg_to_rad(e[2])) * Basis(Vector3.BACK, deg_to_rad(e[4])), Vector3(x + 0.25 - 0.10 * cos(deg_to_rad(e[4])), 0.565 + big * 0.48 * sin(-deg_to_rad(e[4])), e[0])))
		Bits.pad(tm, Vector3.ZERO, Vector3(big, 0.17 + 0.05 * (big - 0.3) * 8.0 * 0.5, big * (1.0 if e[1] != "cloth_oat" else 1.35)), e[1], seed_value + 615 + int(float(e[2])), 0.32 + big * 0.4)
		tm.pop()
	# a blanket thrown over the end of it, fringe and all
	J.cloth(tm, 12, 14, "cloth_moss", 2, Vector2(0.62, 1.1), func(u: float, v: float) -> Vector3:
		var z := 0.18 + u * 0.60 + 0.03 * sin(v * 6.0)
		var run := v * 1.05
		var in_ := 0.52
		return Vector3(x + 0.24 - minf(run, in_), 0.595 + 0.010 * sin(u * 11.0 + v * 7.0), z) if run < in_ else Vector3(x - 0.285 - 0.012 * sin(u * 13.0), 0.59 - (run - in_), z), "lrb", 21.0)
	W.open_book(tm, Vector3(x - 0.05, 0.575, -0.15), 70.0, 0.9)
	for s: float in [-1.0, 1.0]:      # curtains, and the rod they run on
		J.cloth(tm, 18, 12, "cloth_cream" if seed_value % 2 else "cloth_oat", 1, Vector2(0.5, 0.95), func(u: float, v: float) -> Vector3:
			return Vector3(HX - 0.14 + 0.028 * sin(u * 34.0) * (0.6 + 0.4 * v), lerpf(1.84, 0.86, v), s * lerpf(1.50, 1.16 + 0.05 * sin(v * 3.0), u)), "b", 9.0)
	Kit.limb(tm, [Vector3(HX - 0.14, 1.86, -1.58), Vector3(HX - 0.14, 1.85, 0), Vector3(HX - 0.14, 1.86, 1.58)], 0.014, 0.014, "timber_fresh", seed_value + 620, 6, 0.05)
	tm.add_shape(TownMesh.box_shape(Vector3(0.58, 0.55, HZ * 2.0 - 0.1)), Transform3D(Basis(), Vector3(x, 0.27, 0)), "wood")


## Nobody here sleeps in a bed: two hammocks of old sail, quilts in them, one over the other at the blind end.
static func _hammocks(tm: TownMesh, seed_value: int, r: RandomNumberGenerator) -> void:
	for e: Array in [[0.98, -2.28, 0.36], [1.66, -2.34, 0.30]]:
		var y: float = e[0]
		var x: float = e[1]
		var half: float = e[2]
		var bed := func(u: float, v: float) -> Vector3:      # u along z, v across
			var s := u * 2.0 - 1.0
			var c := v * 2.0 - 1.0
			var open := pow(maxf(cos(s * PI * 0.5), 0.0), 0.45)
			return Vector3(x + c * half * (0.18 + 0.82 * open), y - 0.44 * (1.0 - s * s) + (0.20 * c * c) * open + 0.010 * sin(u * 21.0 + v * 9.0) * open, s * 1.28)
		J.sheet(tm, 26, 12, "hessian", Vector3.UP, Vector2(2.6, 0.9), bed, true)
		for i in 7:      # the quilt
			for j in 5:
				var lift_ := r.randf_range(0.020, 0.030)
				J.sheet(tm, 4, 4, QUILT[(i * 3 + j * 5 + (i * j) % 3 + int(y * 7.0) + seed_value) % QUILT.size()], Vector3.UP, Vector2(0.24, 0.2), func(u: float, v: float) -> Vector3:
					var p: Vector3 = bed.call(lerpf(0.17, 0.74, (i + u) / 7.0), lerpf(0.03, 0.97, (j + v) / 5.0))
					return p + Vector3(0, 0.030 + lift_ * pow(maxf(sin(u * PI) * sin(v * PI), 0.0), 0.45) + 0.05 * sin(PI * (j + v) / 5.0), 0))
		var pillow: Vector3 = bed.call(0.81, 0.5)
		tm.push(Transform3D(Basis(Vector3.RIGHT, -0.34), pillow + Vector3(0, 0.07, 0)))
		Bits.pad(tm, Vector3(0, 0.035, 0), Vector3(0.34, 0.12, 0.26), "cloth_cream", seed_value + 640 + int(y * 9.0), 0.45)
		tm.pop()
		for s: float in [-1.0, 1.0]:      # gathered on a ring, hung from a hook in her side
			var ring := Vector3(x, y + 0.30, s * (HZ - 0.12))
			for k in 7:
				var p: Vector3 = bed.call(0.5 + 0.5 * s, k / 6.0)
				Kit.rope(tm, p, ring, 0.0, 0.006, "rope", 2)
			tm.tube([ring, ring + Vector3(0, 0.03, s * 0.08)], [0.014, 0.014], "iron", 6)
			tm.blob(ring, Vector3(0.024, 0.024, 0.024), "iron", 7, 5)


const QUILT := ["cloth_oat", "cloth_deep_rust", "cloth_cream", "cloth_slate", "cloth_moss", "cloth_wine", "cloth_deep_slate", "cloth_brown", "cloth_cream"]


## The table hangs from the beams on four ropes, as it did at sea: it is swung up when the day is over.
static func _board(tm: TownMesh, seed_value: int, r: RandomNumberGenerator) -> void:
	var at := Vector3(0.72, 0.74, 0.62)
	for k in 4:
		J.beam(tm, at + Vector3(-0.58, 0, -0.27 + k * 0.18), at + Vector3(0.58, 0, -0.27 + k * 0.18), 0.178, 0.036, "wood" if k != 2 else "timber_fresh", seed_value + 660 + k, {"arris": 0.009, "up": Vector3.UP})
	for x: float in [-0.42, 0.42]:
		J.beam(tm, at + Vector3(x, -0.035, -0.37), at + Vector3(x, -0.035, 0.37), 0.06, 0.04, "timber_old", seed_value + 665 + int(x * 5.0), {"arris": 0.008, "up": Vector3.UP})
	for x: float in [-0.50, 0.50]:
		for z: float in [-0.31, 0.31]:
			var p := at + Vector3(x, 0.02, z)
			Kit.rope(tm, p, Vector3(at.x + x * 1.0, _roof(at.z + z) + 0.0, at.z + z * 0.9), 0.0, 0.010, "rope", 3)
			tm.blob(p - Vector3(0, 0.05, 0), Vector3(0.022, 0.022, 0.022), "rope", 7, 5)
	tm.add_shape(TownMesh.box_shape(Vector3(1.16, 0.10, 0.74)), Transform3D(Basis(), at), "wood")
	var y := at.y + 0.02
	W.plate(tm, Vector3(at.x - 0.30, y, at.z + 0.12), "cheese", r)
	W.plate(tm, Vector3(at.x + 0.32, y, at.z - 0.10), "bread", r)
	W.jar(tm, Vector3(at.x + 0.02, y, at.z + 0.18), "clay", 0.72, false)
	W.candle(tm, Vector3(at.x + 0.04, y, at.z - 0.14), 0.10)
	W.tankard(tm, Vector3(at.x - 0.40, y, at.z - 0.16), 150.0)
	F.stool(tm, Vector3(at.x - 0.36, 0, at.z - 0.62))
	F.stool(tm, Vector3(at.x + 0.42, 0, at.z - 0.64))
	# a plaited mat of cured leaf
	for k in 17:
		for s in 2:
			var c := Vector3(-0.55, 0.012, 0.30)
			var u := (k - 8) * 0.086
			var line := []
			for q in range(-1, 18):
				var v := (q - 8) * 0.086 + (r.randfn(0, 0.014) if q in [-1, 17] else 0.0)
				var over := 0.0055 * (1.0 if (k + q + s) % 2 else -1.0)
				line.append(c + (Vector3(v, over, u) if s == 0 else Vector3(u, over, v)))
			J.sweep(tm, PackedVector3Array(line), 0.077, 0.004, ["cloth_moss", "cloth_brown", "cloth_deep_moss"][(k * 2) % 3] if s == 0 else ["cloth_oat", "cloth_moss"][k % 2], seed_value + 680 + k * 2 + s, {"arris": 0.001, "rough": 0.0005, "up": Vector3.UP})


static func _walls_inside(tm: TownMesh, seed_value: int, r: RandomNumberGenerator, o: Dictionary, laid: Array) -> void:
	# a dresser of ship's planks between stove and stern: plates on edge, jars, what they eat from
	for y: float in [0.86, 1.22, 1.58]:
		J.beam(tm, Vector3(1.28, y, -HZ + 0.19), Vector3(2.06, y, -HZ + 0.19), 0.24, 0.028, "wood", seed_value + 700 + int(y * 9.0), {"arris": 0.006, "up": Vector3.UP})
		J.beam(tm, Vector3(1.28, y + 0.05, -HZ + 0.30), Vector3(2.06, y + 0.05, -HZ + 0.30), 0.03, 0.014, "timber_fresh", seed_value + 705 + int(y * 9.0), {"arris": 0.004, "up": Vector3.BACK})      # the fiddle that kept them there in a swell
		for k in 4:
			if k == 3 and y > 1.0:
				continue
			var p := Vector3(1.38 + k * (0.19 if y < 1.0 else 0.29), y + 0.015, -HZ + 0.17)
			if y > 1.5:
				W.jar(tm, p, "clay" if k % 2 else "stone_warm", r.randf_range(0.60, 0.74), k % 2 == 0)
			elif y > 1.0:
				tm.push(Transform3D(Basis(Vector3.RIGHT, 1.30), p + Vector3(0, 0.145, -0.055)))
				J.turned(tm, Vector3.ZERO, [Vector2(0, 0), Vector2(0.07, 0), Vector2(0.10, 0.008), Vector2(0.135, 0.020), Vector2(0.134, 0.025), Vector2(0.10, 0.014), Vector2(0, 0.011)], 20, "clay" if k % 3 else "wood")
				tm.pop()
			else:
				[W.round_loaf.bind(tm, p, 0.62), W.bottle.bind(tm, p, "glass_green", 0.8), W.cheese.bind(tm, p, 0.085, true), W.goblet.bind(tm, p, "clay")][(k + seed_value) % 4].call()
	for x: float in [1.24, 2.10]:
		J.beam(tm, Vector3(x, 0.0, -HZ + 0.19), Vector3(x, 1.86, -HZ + 0.19), 0.25, 0.032, "timber_old", seed_value + 715 + int(x), {"arris": 0.008, "up": Vector3.RIGHT})
	W.sack(tm, Vector3(1.50, 0.0, -HZ + 0.30), 15.0, "hessian", 0.85, true)
	Bits.basket(tm, Vector3(1.88, 0.0, -HZ + 0.34), "yarn", r, 0.85)
	F.chest(tm, Vector3(-1.72, 0.0, -1.48), 0.0)
	W.cloak_on_peg(tm, Vector3(-0.34, 1.70, HZ - 0.08), 180.0, "cloth_deep_moss")
	W.boots(tm, Vector3(-0.30, 0.0, HZ - 0.28), 176.0)
	W.broom(tm, Vector3(0.30, 0.0, HZ - 0.22), 180.0, 8.0)
	# a frame on the wall with the leaf she weaves: warp, weft, a shuttle left in it
	var c := Vector3(-1.72, 1.52, -HZ + 0.12)
	for s: float in [-1.0, 1.0]:
		Kit.limb(tm, [c + Vector3(s * 0.40, -0.46, 0), c + Vector3(s * 0.40, 0.46, 0)], 0.020, 0.018, "timber_fresh", seed_value + 730 + int(s), 7, 0.06)
		Kit.limb(tm, [c + Vector3(-0.47, s * 0.42, 0.02), c + Vector3(0.47, s * 0.42, 0.02)], 0.020, 0.018, "timber_fresh", seed_value + 733 + int(s), 7, 0.06)
	for k in 25:
		var x := lerpf(-0.36, 0.36, k / 24.0)
		tm.tube([c + Vector3(x, -0.42, 0.025), c + Vector3(x, 0.42, 0.025)], [0.0028, 0.0028], "rope", 3)
	for k in 26:
		var y := -0.40 + k * 0.0165
		var line := []
		for q in 13:
			line.append(c + Vector3(lerpf(-0.37, 0.37, q / 12.0), y + 0.003 * sin(q * 2.0 + k), 0.025 + 0.006 * (1.0 if (q + k) % 2 else -1.0)))
		tm.tube(line, line.map(func(_p: Vector3) -> float: return 0.0085), ["cloth_deep_rust", "cloth_oat", "cloth_moss", "cloth_oat", "cloth_deep_slate"][(k / 3) % 5], 4)
	tm.tube([c + Vector3(-0.10, 0.06, 0.04), c + Vector3(0.0, 0.065, 0.045), c + Vector3(0.10, 0.06, 0.04)], [0.004, 0.018, 0.004], "wood", 7)
	# from the beams
	for e: Array in [[-1.1, -0.75, 0], [-1.1, -0.35, 1], [0.95, -0.55, 0], [0.95, -0.95, 2], [-1.1, 0.95, 1]]:
		var p := Vector3(e[0], _roof(e[1]) - 0.11, e[1])
		match int(e[2]):
			0: W.herb_braid(tm, p, r, false)
			1: Bits.strung(tm, p, r)
			_: W.hanging_ham(tm, p, 0.62)
	if o.get("afloat", false):      # a few gourds against the ceiling, for a lamp's hook and because the children like it
		for k in 3:
			var p := Vector3([1.7, 1.45, -0.25][k], [2.10, 2.22, 2.18][k], [-0.55, 0.75, 0.55][k])
			_note(tm, laid, "gourd", Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * 0.62), p))
			Kit.rope(tm, p, p - Vector3(0.02, 0.65, 0.01), 0.0, 0.005, "rope", 3)
			tm.blob(p - Vector3(0.02, 0.67, 0.01), Vector3(0.022, 0.03, 0.022), "timber_fresh", 7, 5)
	else:
		for k in 3:
			_note(tm, laid, "cutleaf", Transform3D(Basis(Vector3.UP, 0.4 * k + 0.2).scaled(Vector3.ONE * 0.30), Vector3([-1.1, 0.95, 2.1][k], _roof(0.1) - 0.13, [0.35, -0.15, -0.9][k])))
	Kit.rope(tm, Vector3(LAMP.x, _roof(LAMP.z) + 0.0, LAMP.z), LAMP + Vector3(0, 0.34, 0), 0.0, 0.008, "rope", 3)
	Bits.lamp(tm, LAMP, 0.74)


# ---------------------------------------------------------------- the main thread's part

static func finish(root: Node3D, h: Callable, at: Vector2, yaw: float, o := {}) -> void:
	var xf := Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), Kit.on(h, at.x, at.y, lift(o)))
	Bits.light(root, xf * (STOVE + Vector3(0, 0.55, 0.75)), Color(1.0, 0.63, 0.35), 1.1, 3.6)
	Bits.light(root, xf * (LAMP + Vector3(0, -0.34, 0)), Color(1.0, 0.82, 0.60), 1.5, 4.6)
	# what is indoors casts no shadow: nothing else keeps the lamplight from the ground under the floor
	var dark := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(HX * 2.0 + 0.12, 0.05, HZ * 2.0 + 0.12)
	box.subdivide_width = 22      # (the shadow of such a light is drawn bent, corner by corner)
	box.subdivide_depth = 15
	dark.mesh = box
	dark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	dark.transform = xf.translated_local(Vector3(0, -0.07, 0))
	dark.visibility_range_end = 120.0
	root.add_child(dark)
	Bits.smoke(root, xf * Vector3(STOVE.x, _roof(STOVE.z) + 1.5, STOVE.z))
