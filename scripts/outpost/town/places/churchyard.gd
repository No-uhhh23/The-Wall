extends RefCounted
## West of the cathedral: the yard of those who did not come back. Hardly anyone lies in it. Who goes through
## the Wall and stays there gets a mound all the same, with nothing under it, and at its head a door of stone
## standing a hand's breadth open; what they left at the inn is laid there. Some who came late to it have
## something else: a cairn, a post with a coat, a cradle-board, a boat. One mound is dug and not filled.
## A yew older than the cathedral has the middle, its trunk split wide enough to sit in, bells in its boughs.

const Strewn := preload("res://scripts/outpost/town/strewn.gd")
const Kit := preload("res://scripts/outpost/town/places/kit.gd")
const J := Kit.J
const Stones := Kit.Stones
const W := preload("res://scripts/outpost/town/town_wares.gd")
const F := preload("res://scripts/outpost/town/town_furniture.gd")
const Stall := preload("res://scripts/outpost/town/market_stall.gd")
const Towers := preload("res://scripts/outpost/town/places/watchtowers.gd")

const AT := Vector2(-119.5, -168)
const YAW := 9.0
const HALF := Vector2(9.2, 9.6)
const GATE := 2.4      # x of the gate in the south wall
const YEW := Vector2(-1.2, -1.4)

## x, z, turn, what stands at the head
const GRAVES := [
	[-6.6, 6.0, 6.0, "door"], [-3.9, 6.5, -4.0, "boots"], [6.6, 6.2, -8.0, "door"], [-6.9, 2.4, 9.0, "helm"], [6.9, 2.6, -5.0, "wheel"], [-6.6, -1.4, 3.0, "door"], [5.6, -1.2, -12.0, "hood"],
	[-7.0, -5.2, 8.0, "coat"], [-3.6, -6.6, -3.0, "door"], [0.4, -7.0, 4.0, "boat"], [3.6, -6.2, -6.0, "door"], [6.9, -5.4, -9.0, "cairn"], [3.0, 1.6, -14.0, "small"], [-4.2, 2.2, 7.0, "hood"]]


static func draw(tm: TownMesh, h: Callable) -> void:
	var low := Towers._in(tm, h, AT, YAW)
	var r := J.dice(4600)
	_wall(tm, low, r)
	_lychgate(tm, low, r)
	_path(tm, low, r)
	_yew(tm, low, r)
	for k in GRAVES.size():
		var g: Array = GRAVES[k]
		tm.push_at(Kit.on(low, g[0], g[1]), g[2])
		_mound(tm, r, 0.72 if g[3] == "small" else 1.0, k)
		tm.push_at(Vector3(0, 0, -1.05 if g[3] != "small" else -0.75))
		_marker(tm, g[3], k, r)
		tm.pop()
		tm.pop()
	_open(tm, low, r)
	for k in 70:      # nobody mows here
		var p := Vector2(r.randf_range(-1, 1) * (HALF.x - 0.5), r.randf_range(-1, 1) * (HALF.y - 0.5))
		if absf(p.x - GATE) < 1.1 and p.y > -1.0 or p.distance_to(YEW) < 2.4:
			continue
		var kind: String = ["meadow", "daisy", "bells", "meadow", "spikes"][r.randi() % 5]
		tm.herb(kind, Kit.on(low, p.x, p.y, -0.02), r.randf_range(0.6, 1.1), r.randf() * TAU, [Color(0.93, 0.92, 0.86), Color(0.62, 0.56, 0.85), Color(0.9, 0.8, 0.5)][r.randi() % 3])
	tm.pop()


static func _wall(tm: TownMesh, low: Callable, r: RandomNumberGenerator) -> void:
	for run: Array in [[Vector2(-HALF.x, HALF.y), Vector2(GATE - 1.35, HALF.y)], [Vector2(GATE + 1.35, HALF.y), Vector2(HALF.x, HALF.y)], [Vector2(HALF.x, HALF.y), Vector2(HALF.x, -HALF.y)],
			[Vector2(HALF.x, -HALF.y), Vector2(-HALF.x, -HALF.y)], [Vector2(-HALF.x, -HALF.y), Vector2(-HALF.x, HALF.y)]]:
		var a: Vector2 = run[0]
		var b: Vector2 = run[1]
		var long := a.distance_to(b)
		var turn := -rad_to_deg((b - a).angle())
		var y := 0.0
		for row in 3:
			var high: float = [0.3, 0.26, 0.24][row]
			var x := -0.1 * (row % 2)
			while x < long:
				var w := r.randf_range(0.42, 0.85)
				var p := a.lerp(b, clampf((x + w * 0.5) / long, 0.0, 1.0))
				var gone := sin(p.x * 1.3 + p.y * 0.9) > 0.93 and row > 0      # where people climb over
				if not gone:
					Stones.block(tm, Kit.on(low, p.x, p.y, y + high * 0.42 - 0.05), Vector3(w * 0.98, high, 0.5 - row * 0.05), "stone_cut" if r.randf() < 0.6 else "ancient_cut", Vector3(r.randfn(0, 2.0), turn + r.randfn(0, 2.5), r.randfn(0, 2.0)), 3, 0.1)
				x += w
			y += high * 0.93
		var x := 0.1
		while x < long:      # the coping: stones on edge
			var p := a.lerp(b, x / long)
			if sin(p.x * 1.3 + p.y * 0.9) < 0.9:
				Stones.block(tm, Kit.on(low, p.x, p.y, y + 0.09), Vector3(r.randf_range(0.13, 0.22), r.randf_range(0.24, 0.34), 0.42), "ancient_cut" if r.randf() < 0.7 else "stone_dark_cut", Vector3(r.randfn(0, 3), turn + r.randfn(0, 4), r.randfn(9, 5)), 2, 0.14)
			x += 0.21
		var parts := ceili(long / 1.3)      # each at its own height: the terrace runs through under the wall
		for k in parts:
			var mid := a.lerp(b, (k + 0.5) / parts)
			tm.push_at(Kit.on(low, mid.x, mid.y), turn)
			tm.add_shape(TownMesh.box_shape(Vector3(long / parts, 1.8, 0.46)), Transform3D(Basis(), Vector3(0, 0.1, 0)), "stone")
			tm.pop()
		for k in int(long / 1.7):
			var p := a.lerp(b, r.randf()) - ((a + b) * 0.5).normalized() * 0.4
			tm.herb(["ivy", "bush", "bells", "trail", "spikes"][r.randi() % 5], Kit.on(low, p.x, p.y, -0.03), r.randf_range(0.7, 1.2), r.randf() * TAU, Color(0.8, 0.78, 0.9))


## A roof over the gate where a coffin could be set down out of the rain; here it is where you put down
## what you brought. Three lanterns hang in it, lit for whoever left last.
static func _lychgate(tm: TownMesh, low: Callable, r: RandomNumberGenerator) -> void:
	tm.push_at(Kit.on(low, GATE, HALF.y))
	for sx: float in [-1.0, 1.0]:
		Stones.block(tm, Vector3(sx * 1.2, 0.25, 0), Vector3(0.42, 0.75, 2.1), "stone_cut", Vector3(0, r.randfn(0, 1.5), 0), 5, 0.06)
		J.plank(tm, Vector3(sx * 0.93, 0.5, 0), Vector3(0.36, 0.07, 1.7), "timber_old", 6 + int(sx), {"arris": 0.012})
		for z: float in [-0.8, 0.8]:
			J.beam(tm, Vector3(sx * 1.2, 0.6, z), Vector3(sx * 1.16, 2.35, z), 0.17, 0.17, "timber_old", 9 + int(sx * 2 + z), {"arris": 0.03})
			J.beam(tm, Vector3(sx * 1.17, 1.65, z), Vector3(sx * 0.45, 2.36, z), 0.1, 0.12, "timber_old", 14 + int(sx + z), {"arris": 0.02})
		J.beam(tm, Vector3(sx * 1.17, 2.4, -1.25), Vector3(sx * 1.17, 2.4, 1.25), 0.16, 0.16, "timber_old", 20 + int(sx), {"arris": 0.03})
		tm.add_shape(TownMesh.box_shape(Vector3(0.42, 2.3, 2.0)), Transform3D(Basis(), Vector3(sx * 1.2, 1.1, 0)), "stone")
		J.sheet(tm, 18, 9, "shingle_moss", Vector3(sx, 1, 0), Vector2(3.0, 2.0), func(u: float, v: float) -> Vector3:
			var z := (u - 0.5) * (3.0 + 0.25 * (1.0 - v))
			return Vector3(sx * (0.02 + v * 1.62), 3.72 - v * 1.28 - 0.34 * v * (1.0 - v) - 0.09 * cos(z * 0.9), z), true)
		J.sheet(tm, 18, 1, "timber_old", Vector3(sx, 0, 0), Vector2(3.0, 0.1), func(u: float, v: float) -> Vector3:
			var z := (u - 0.5) * 3.0
			return Vector3(sx * (1.63 - 0.01 * v), 2.44 - 0.09 * cos(z * 0.9) - v * 0.1, z), true)
	for z: float in [-0.8, 0.8]:
		J.beam(tm, Vector3(-1.35, 2.42, z), Vector3(1.35, 2.42, z), 0.17, 0.2, "timber_old", 25 + int(z), {"arris": 0.03})
		J.beam(tm, Vector3(0, 2.4, z), Vector3(0, 3.62, z), 0.12, 0.12, "timber_old", 28 + int(z))
	tm.tube([Vector3(0, 3.66, -1.62), Vector3(0, 3.59, 0), Vector3(0, 3.66, 1.62)], [0.08, 0.075, 0.08], "timber_old", 8)
	J.beam(tm, Vector3(-1.2, 2.47, 0.05), Vector3(1.2, 2.47, 0.05), 0.09, 0.1, "timber_old", 31, {"arris": 0.02})
	for k in 3:
		F.lantern(tm, Vector3([-0.45, 0.05, 0.5][k], [2.12, 2.0, 2.16][k], 0.05), "lantern", 0.62)
		tm.tube([Vector3([-0.45, 0.05, 0.5][k], 2.5, 0.05), Vector3([-0.45, 0.05, 0.5][k], [2.12, 2.0, 2.16][k], 0.05)], [0.006, 0.006], "iron", 4)
	W.bedroll(tm, Vector3(-0.95, 0.54, -0.35), 80, "cloth_moss")
	W.vase_flowers(tm, Vector3(0.95, 0.54, 0.4), r)
	W.broom(tm, Vector3(0.86, 0.0, -0.96), 200, 9)
	# the leaf, held open against the bank by a stone, its foot in the grass since spring
	tm.push(Transform3D(Basis(Vector3.UP, 1.75), Vector3(-1.0, 0.02, -0.98)))
	for k in 5:
		J.plank(tm, Vector3(0.18 + k * 0.33, 0.52 + 0.05 * sin(k * 0.8), 0), Vector3(0.085, 0.86 + 0.1 * sin(k * 0.8), 0.03), "timber_old", 40 + k, {"arris": 0.01})
	for y: float in [0.28, 0.76]:
		J.plank(tm, Vector3(0.84, y, 0.03), Vector3(1.66, 0.09, 0.035), "timber_old", 46, {"arris": 0.01})
	tm.pop()
	tm.pop()


static func _path(tm: TownMesh, low: Callable, r: RandomNumberGenerator) -> void:
	var way := Kit.curve([Vector3(GATE - 0.3, 0, HALF.y + 3.4), Vector3(GATE, 0, HALF.y + 1.4), Vector3(GATE, 0, HALF.y - 1.2), Vector3(GATE - 0.9, 0, 5.2), Vector3(0.1, 0, 2.8), Vector3(-0.9, 0, 1.1)], 6)
	for k in way.size():
		var p := way[k]
		var on := Kit.on(low, p.x + r.randfn(0, 0.07), p.z, -0.005)
		Stones.block(tm, on, Vector3(r.randf_range(0.62, 0.95), 0.12, r.randf_range(0.36, 0.5)), "ancient_cut" if k % 3 else "stone_warm_cut", Vector3(r.randfn(0, 1.5), r.randfn(0, 9), r.randfn(0, 1.5)), 3, 0.12)


static func _yew(tm: TownMesh, low: Callable, r: RandomNumberGenerator) -> void:
	tm.push_at(Kit.on(low, YEW.x, YEW.y))
	# two halves of one trunk, leaning apart; between them, a seat worn smooth, and candle stubs
	var tips := []
	for s: float in [-1.0, 1.0]:
		tips.append(Kit.limb(tm, [Vector3(s * 0.62, -0.1, -0.1), Vector3(s * 0.66, 0.9, -0.12), Vector3(s * 0.82, 1.9, 0.0), Vector3(s * 1.35, 2.9, 0.15 * s), Vector3(s * 2.1, 3.7, 0.4 * s)], 0.5, 0.16, "bark", 61 + int(s), 18, 0.3, 1.1, 0.55))
		tm.add_shape(TownMesh.cyl_shape(0.5, 2.6), Transform3D(Basis(Vector3.BACK, -s * 0.1), Vector3(s * 0.7, 1.2, -0.1)), "timber")
	Kit.limb(tm, [Vector3(0, -0.1, -0.62), Vector3(0.05, 0.8, -0.66), Vector3(-0.1, 1.8, -0.7), Vector3(0.1, 3.0, -0.95), Vector3(0.0, 4.2, -1.2), Vector3(0.3, 5.2, -1.1)], 0.42, 0.1, "bark", 65, 16, 0.3, 1.2, 0.5)
	J.slab(tm, PackedVector2Array([Vector2(-0.42, -0.35), Vector2(0.42, -0.35), Vector2(0.38, 0.12), Vector2(0.0, 0.2), Vector2(-0.38, 0.12)]), 0.38, 0.46, "timber_old", 3, 0.03)
	for q: Array in [[Vector3(1.8, 0, 0.7), 71], [Vector3(-1.9, 0, 0.5), 72], [Vector3(-1.1, 0, -1.7), 73], [Vector3(1.2, 0, -1.6), 74], [Vector3(0.9, 0, 1.5), 75]]:
		var out: Vector3 = q[0]
		Kit.limb(tm, [out * 0.25 + Vector3(0, 0.36, 0), out * 0.55 + Vector3(0, 0.15, 0.05), out * 0.9 + Vector3(0.05, 0.05, 0), out * 1.3 - Vector3(0, 0.14, 0)], 0.2, 0.05, "bark", q[1], 9, 0.2, 0.5)
	# the crown: dark, low and wide, one cloud of needles over the next
	var clouds := [[Vector3(2.4, 4.0, 0.5), 1.7, 1.0], [Vector3(-2.4, 3.9, -0.4), 1.75, 1.0], [Vector3(0.2, 4.6, 1.2), 1.7, 0.95], [Vector3(0.1, 4.9, -1.5), 1.9, 1.1], [Vector3(1.4, 5.7, -0.7), 1.5, 0.95], [Vector3(-1.3, 5.6, -0.5), 1.5, 1.0], [Vector3(0.1, 6.5, -0.5), 1.25, 0.95], [Vector3(-1.6, 4.2, 1.5), 1.2, 0.7], [Vector3(3.3, 3.5, -0.7), 1.0, 0.6]]
	for k in clouds.size():
		var c: Vector3 = clouds[k][0]
		Kit.limb(tm, [Vector3(signf(c.x) * 0.9, 2.4, -0.2) if absf(c.x) > 1.0 else Vector3(0, 3.0, -0.9), Vector3(c.x * 0.6, c.y * 0.78, c.z * 0.6), c], 0.13, 0.05, "bark", 80 + k, 7, 0.2, 1.0)
		for q in 34:
			var y := 1.0 - 1.5 * (q + 0.5) / 34.0
			var a := q * 2.39996
			var d := Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y))
			tm.herb("box" if q % 3 else "bush", c + d * Vector3(clouds[k][1], clouds[k][2], clouds[k][1]) * r.randf_range(0.8, 1.0) - Vector3(0, 0.3, 0), r.randf_range(1.25, 1.75), r.randf() * TAU, Color(0.75, 0.2, 0.16))
	# bells, one for each year with nobody lost; there are not many
	for k in 9:
		var a := TAU * k / 9.0 + 0.3
		var p := Vector3(cos(a) * r.randf_range(1.6, 2.5), 3.35, sin(a) * r.randf_range(1.5, 2.1))
		var drop := r.randf_range(0.35, 0.95)
		var bough := Vector3((1.0 if p.x > 0.0 else -1.0) * 1.35, 2.9, 0.0)
		Kit.limb(tm, [bough, bough.lerp(p, 0.5) + Vector3(0, 0.16, 0), p + Vector3(0, 0.01, 0), p + (p - bough) * 0.12], 0.06, 0.012, "bark", 90 + k, 6, 0.15, 0.7)
		tm.tube([p, p - Vector3(0, drop, 0)], [0.006, 0.006], "rope", 4)
		J.turned(tm, p - Vector3(0, drop + 0.17, 0), [Vector2(0.075, 0.0), Vector2(0.082, 0.005), Vector2(0.06, 0.05), Vector2(0.045, 0.11), Vector2(0.03, 0.145), Vector2(0, 0.17)], 12, ["brass", "verdigris", "copper"][k % 3])
		tm.tube([p - Vector3(0, drop + 0.03, 0), p - Vector3(0, drop + 0.22, 0)], [0.004, 0.014], "iron", 5)
	for k in 7:
		var a := r.randf() * PI
		W.candle(tm, Vector3(cos(a) * r.randf_range(0.15, 0.36), 0.46, -0.2 + 0.1 * sin(a) - 0.1), r.randf_range(0.04, 0.13), false)
	tm.pop()


## How high the turf of grave k stands at q (its own frame, along -1..1 both ways). Each has settled its own way:
## one is still round, most have fallen in along the middle, one is hardly there.
static func _turf(k: int, q: Vector2) -> float:
	var h := [0.6, 0.38, 0.5, 0.26, 0.56, 0.42, 0.32][k % 7] as float
	var hem := 1.0 - smoothstep(0.5, 1.02, q.length())
	var sag := 0.42 * exp(-pow((q.y - 0.25 * sin(k * 2.3)) * 2.2, 2.0) - pow((q.x + 0.12 * cos(k * 1.7)) * 2.6, 2.0))
	var lumps := 0.13 * sin(q.x * 5.0 + k) * sin(q.y * 6.5 + k * 1.9) + 0.09 * sin(q.x * 9.0 - q.y * 8.0 + k * 0.7)
	return h * hem * (1.0 - sag + lumps + 0.18 * sin(k * 3.1) * q.y) - 0.03


static func _mound(tm: TownMesh, r: RandomNumberGenerator, s: float, k0: int) -> void:
	for k in 11:      # stones round the hem, those that have not sunk out of sight
		if (k * 7 + k0 * 3) % 11 < 3:
			continue
		var a := TAU * (k + 0.5) / 11.0
		var g := r.randf_range(0.2, 0.34) * s
		Stones.block(tm, Vector3(cos(a) * 0.56 * s, 0.01, sin(a) * 1.06 * s), Vector3(g * 1.3, g * 0.75, g), "ancient_cut" if k % 3 else "stone_warm_cut", Vector3(r.randfn(0, 7), r.randf() * 180.0, r.randfn(0, 7)), 2, 0.16)
	for k in 5:
		tm.herb(["daisy", "flowers", "meadow", "bells"][r.randi() % 4], _on_turf(k0, Vector2(r.randf_range(-0.6, 0.6), r.randf_range(-0.6, 0.75)), s), r.randf_range(0.45, 0.75), r.randf() * TAU, [Color(0.95, 0.94, 0.88), Color(0.86, 0.5, 0.45), Color(0.6, 0.55, 0.88)][r.randi() % 3])


static func _on_turf(k: int, q: Vector2, s: float) -> Vector3:
	return Vector3(q.x * 0.56, _turf(k, q), q.y * 1.06) * s


static func _marker(tm: TownMesh, kind: String, k: int, r: RandomNumberGenerator) -> void:
	var lean := Basis(Vector3.BACK, r.randfn(0, 0.05)) * Basis(Vector3.RIGHT, r.randf_range(-0.09, 0.03))
	tm.push(Transform3D(lean, Vector3.ZERO))
	match kind:
		"door":
			_door(tm, k, r)
		"boots":
			Stones.block(tm, Vector3(0, 0.22, 0), Vector3(0.75, 0.55, 0.42), "ancient_cut", Vector3(0, 6, 0), 5, 0.06)
			W.boots(tm, Vector3(0, 0.49, 0.02), 8)
			tm.herb("daisy", Vector3(-0.08, 0.62, 0.0), 0.35, 0.4, Color(0.95, 0.94, 0.88))
			tm.herb("bells", Vector3(0.1, 0.62, 0.02), 0.3, 1.4, Color(0.6, 0.55, 0.88))
		"helm":
			Stones.block(tm, Vector3(0, 0.12, 0), Vector3(0.6, 0.4, 0.5), "ancient_cut", Vector3(0, 20, 0), 3, 0.12)
			W.sword(tm, Vector3(0, 0.95, 0), 0, Vector3(180, 0, 0), 1.05, "iron_rust")
			W.helmet(tm, Vector3(0.02, 1.0, 0), 0, "iron_rust")
			W.round_shield(tm, Vector3(0.32, 0.36, 0.25), 12, "boards_blue", 0.34, 18)
		"wheel":
			_wheel_stone(tm, r)
		"hood":
			tm.push_at(Vector3(0, -0.05, 0))
			preload("res://scripts/outpost/town/cathedral.gd")._saint(tm, 1.35, "minster_statue_old", k % 2 == 0)
			tm.pop()
			Stones.block(tm, Vector3(0, 0.02, 0), Vector3(0.7, 0.16, 0.6), "ancient_cut", Vector3(0, 4, 0), 5, 0.06)
		"coat":
			J.beam(tm, Vector3(0, -0.1, 0), Vector3(0.03, 1.72, 0), 0.09, 0.09, "timber_old", 90, {"arris": 0.02})
			J.beam(tm, Vector3(-0.3, 1.5, 0.02), Vector3(0.34, 1.54, 0.02), 0.06, 0.06, "timber_old", 91, {"arris": 0.015})
			W.cloak_on_peg(tm, Vector3(0.02, 1.62, 0.05), 0, "cloth_rust")
			W.hat_on_peg(tm, Vector3(0.03, 1.74, 0.04), 0)
			W.backpack(tm, Vector3(0.42, 0.0, 0.1), -20, r)
		"boat":      # bow in the air, sunk to its waist; it was meant for the lakes over there
			var hull := func(u: float, v: float) -> Vector3:
				var a := (u - 0.5) * PI
				var w := 0.44 * pow(maxf(1.0 - pow(v, 2.6), 0.0), 0.7) + 0.012
				return Vector3(sin(a) * w, -0.1 + v * 1.95, -0.32 * cos(a) * (1.0 - v * 0.75) + 0.12 - v * 0.05)
			J.sheet(tm, 14, 14, "timber_old", Vector3.BACK, Vector2(1.0, 2.0), hull, true)
			for s: float in [0.0, 1.0]:
				var rim := []
				for q in 11:
					rim.append(hull.call(s, q / 10.0))
				tm.tube(rim, W._radii(11, 0.034, 0.026), "timber", 6)
			J.plank(tm, Vector3(0, 0.95, -0.02), Vector3(0.78, 0.04, 0.2), "timber", 93, {"arris": 0.01})
			F.lantern(tm, Vector3(0, 0.9, 0.0), "lantern", 0.5)
			for s: float in [-1.0, 1.0]:
				tm.tube([Vector3(s * 0.62, -0.1, 0.06), Vector3(s * 0.24, 1.6, 0.16)], [0.022, 0.018], "timber", 6)
		"cairn":
			var y := 0.0
			for q in 8:
				var g := 0.62 - q * 0.06
				Stones.block(tm, Vector3(r.randfn(0, 0.025), y + g * 0.16, r.randfn(0, 0.025)), Vector3(g * 1.2, g * 0.42, g), ["ancient_cut", "stone_dark_cut", "stone_warm_cut"][q % 3], Vector3(r.randfn(0, 3), r.randf() * 180.0, r.randfn(0, 3)), 3, 0.16)
				y += g * 0.36
			W.pickaxe(tm, Vector3(0.44, 0.5, 0.12), 20, Vector3(0, 0, 14))
			W.hanging_coil(tm, Vector3(-0.2, y * 0.8, 0.26), 0.17)
		"small":      # nobody asks about this one
			Stones.block(tm, Vector3(0, 0.14, 0), Vector3(0.4, 0.42, 0.18), "stone_warm_cut", Vector3(0, 5, 0), 5, 0.06)
			preload("res://scripts/outpost/town/upper_things.gd").toy_horse(tm, Vector3(0.02, 0.33, 0.0), 80, 0.8)
			W.wreath(tm, Vector3(0, 0.2, 0.2), 0, r)
	tm.pop()


## Two jambs, a lintel, and a slab standing open on the dark; over it a sign for a name.
static func _door(tm: TownMesh, k: int, r: RandomNumberGenerator) -> void:
	var tall := r.randf_range(1.05, 1.4)
	var mat: String = ["ancient_cut", "stone_warm_cut", "stone_blue_cut", "stone_cut"][k % 4]
	for s: float in [-1.0, 1.0]:
		Stones.block(tm, Vector3(s * 0.38, tall * 0.5 - 0.1, 0), Vector3(0.21, tall + 0.2, 0.3), mat, Vector3(0, r.randfn(0, 2), s * -1.8), 7, 0.05)
	Stones.block(tm, Vector3(0, tall + 0.1, 0), Vector3(1.16, 0.24, 0.36), mat, Vector3(0, r.randfn(0, 2), r.randfn(0, 2)), 6, 0.07)
	Stones.block(tm, Vector3(0, 0.0, 0.04), Vector3(0.95, 0.12, 0.5), mat, Vector3.ZERO, 5, 0.06)
	tm.box(Vector3(0, tall * 0.5, -0.06), Vector3(0.6, tall, 0.12), "ancient_dark", Vector3.ZERO, false)
	Stones.block(tm, Vector3(0, tall * 0.5 - 0.05, -0.15), Vector3(0.66, tall + 0.1, 0.12), mat, Vector3(0, 0, 0.5), 5, 0.04)      # and its back: from behind it is a stone, not a hole
	tm.push(Transform3D(Basis(Vector3.UP, -r.randf_range(0.45, 0.8)), Vector3(-0.27, 0, 0.11)))
	J.plank(tm, Vector3(0.265, tall * 0.5 + 0.03, 0), Vector3(0.53, tall - 0.08, 0.06), "ancient_smooth", 95 + k, {"arris": 0.012})
	for q in 2:
		J.plank(tm, Vector3(0.265, tall * (0.3 + q * 0.42), 0.034), Vector3(0.37, tall * 0.33, 0.022), "ancient_statue", 97 + k + q, {"arris": 0.009})
	W._hoop(tm, Vector3(0.45, tall * 0.52, 0.07), 0.035, 0.012, "iron_rust", 10)
	tm.pop()
	# the sign: sun, moon, star, leaf or wave
	var at := Vector3(0, tall + 0.1, 0.19)
	match k % 5:
		0:
			tm.blob(at, Vector3(0.05, 0.05, 0.015), "ancient_statue", 12, 6)
			for q in 8:
				var d := Vector3(cos(TAU * q / 8.0), sin(TAU * q / 8.0), 0)
				tm.tube([at + d * 0.06, at + d * 0.095], [0.009, 0.003], "ancient_statue", 4)
		1: tm.tube([at + Vector3(0.05, 0.075, 0), at + Vector3(-0.03, 0.05, 0), at + Vector3(-0.055, 0, 0), at + Vector3(-0.03, -0.05, 0), at + Vector3(0.05, -0.075, 0)], [0.003, 0.016, 0.022, 0.016, 0.003], "ancient_statue", 6)
		2:
			for q in 5:
				var d := Vector3(sin(TAU * q / 5.0), cos(TAU * q / 5.0), 0)
				tm.tube([at, at + d * 0.09], [0.02, 0.002], "ancient_statue", 4)
		3:
			tm.tube([at - Vector3(0, 0.08, 0), at, at + Vector3(0, 0.08, 0)], [0.006, 0.03, 0.003], "ancient_statue", 6)
		_:
			for q in 3:
				tm.tube([at + Vector3(-0.13, 0.05 - q * 0.05, 0), at + Vector3(-0.06, 0.075 - q * 0.05, 0), at + Vector3(0.0, 0.05 - q * 0.05, 0), at + Vector3(0.06, 0.075 - q * 0.05, 0), at + Vector3(0.13, 0.05 - q * 0.05, 0)], W._radii(5, 0.009, 0.009), "ancient_statue", 5)
	if k % 2 == 0:
		F.lantern(tm, Vector3(0.62, 0.36, 0.16), "lantern", 0.5)
		Stones.block(tm, Vector3(0.62, 0.02, 0.16), Vector3(0.26, 0.16, 0.24), "ancient_cut", Vector3(0, 13, 0), 5, 0.06)
	tm.herb("ivy" if k % 3 else "trail", Vector3(-0.5, 0.0, 0.1), 0.9, k, Color(0.8, 0.78, 0.9))
	tm.add_shape(TownMesh.box_shape(Vector3(1.0, tall + 0.3, 0.4)), Transform3D(Basis(), Vector3(0, tall * 0.5, 0)), "stone")


static func _wheel_stone(tm: TownMesh, r: RandomNumberGenerator) -> void:
	Stones.block(tm, Vector3(0, 0.45, 0), Vector3(0.3, 1.15, 0.2), "ancient_cut", Vector3(0, 0, 0), 6, 0.05, 0.12)
	var c := Vector3(0, 1.22, 0)
	for k in 14:
		var a := TAU * k / 14.0
		Stones.block(tm, c + Vector3(cos(a), sin(a), 0) * 0.33, Vector3(0.16, 0.13, 0.17), "ancient_cut", Vector3(0, 0, rad_to_deg(a) + 90.0 + r.randfn(0, 2)), 2, 0.05)
	for k in 4:
		var d := Vector3(cos(PI * 0.5 * k), sin(PI * 0.5 * k), 0)
		tm.hewn(c + d * 0.2, Vector3(0.13, 0.36, 0.15) if k % 2 else Vector3(0.36, 0.13, 0.15), "ancient_statue", Vector3.ZERO, false)
	tm.blob(c + Vector3(0, 0, 0.05), Vector3(0.09, 0.09, 0.07), "ancient_statue", 14, 8)
	W.wreath(tm, c + Vector3(0.0, -0.02, 0.13), 0, r)
	tm.add_shape(TownMesh.box_shape(Vector3(0.7, 1.7, 0.3)), Transform3D(Basis(), Vector3(0, 0.8, 0)), "stone")


## Dug this morning. The mound beside it, the spade in the mound, a coat on the spade.
static func _open(tm: TownMesh, low: Callable, r: RandomNumberGenerator) -> void:
	tm.push_at(Kit.on(low, 6.2, -8.0), 84)
	tm.box(Vector3(0, 0.012, 0), Vector3(0.86, 0.02, 1.9), "ancient_dark", Vector3(0, 0, 0), false)
	for k in 22:      # sods laid along the edge
		var a := TAU * k / 22.0
		var p := Vector3(clampf(cos(a) * 0.75, -0.52, 0.52), 0.03, clampf(sin(a) * 1.5, -1.05, 1.05))
		Stones.block(tm, p, Vector3(r.randf_range(0.24, 0.34), 0.12, r.randf_range(0.2, 0.3)), "earth", Vector3(r.randfn(0, 6), r.randf() * 180.0, r.randfn(0, 6)), 2, 0.2)
	J.sheet(tm, 26, 8, "earth", Vector3.UP, Vector2(2.6, 1.3), func(u: float, v: float) -> Vector3:
		var a := u * TAU
		var q := v * (1.0 + 0.1 * sin(a * 3.0) + 0.05 * sin(a * 7.0))
		return Vector3(-1.25 + cos(a) * 0.62 * q, 0.5 * pow(1.0 - v, 0.85) - 0.03 + 0.02 * sin(a * 9.0 + v * 12.0) * (1.0 - v), sin(a) * 1.05 * q))
	tm.tube([Vector3(-1.2, 0.35, 0.3), Vector3(-1.08, 1.42, 0.36)], [0.018, 0.018], "wood", 7)
	tm.tube([Vector3(-1.08, 1.42, 0.24), Vector3(-1.08, 1.43, 0.48)], [0.018, 0.018], "wood", 6)
	W.cloak_on_peg(tm, Vector3(-1.06, 1.44, 0.4), 90, "cloth_oat")
	W.bucket(tm, Vector3(-0.72, 0.02, -1.1), false)
	tm.add_shape(TownMesh.box_shape(Vector3(1.0, 0.6, 1.8)), Transform3D(Basis(), Vector3(-1.25, 0.1, 0)), "earth")
	tm.pop()


static func finish(root: Node3D, h: Callable) -> void:
	var turn := Basis(Vector3.UP, deg_to_rad(YAW))
	for q: Array in [[Vector3(GATE, 1.8, HALF.y), 1.1, 6.0], [Vector3(YEW.x, 1.0, YEW.y + 0.4), 0.8, 4.5]]:
		var w: Vector3 = turn * (q[0] as Vector3)
		TownFx.light(root, Kit.on(h, AT.x + w.x, AT.y + w.z, w.y), Color(1, 0.68, 0.36), q[1], q[2])
	_grow(root, h)


## No tall meadow on a grave or right round it: that grass is cut, or walked down.
static func on_grave(p: Vector2) -> bool:
	if p.distance_to(AT) > 13.0:
		return false
	var q := (p - AT).rotated(deg_to_rad(YAW))      # into the yard's own frame
	for g: Array in GRAVES:
		var d := (q - Vector2(g[0], g[1])).rotated(deg_to_rad(g[2]))
		if Vector2(d.x / 1.25, d.y / 1.75).length() < 1.0:
			return true
	return false


## The graves themselves: the meadow's own ground humped over them, and the meadow's own grass on it.
static func _grow(root: Node3D, h: Callable) -> void:
	var town: Node3D = root.get_parent()
	var turn := Basis(Vector3.UP, deg_to_rad(YAW))
	var mid := Kit.on(h, AT.x, AT.y)
	var r := J.dice(4700)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tufts: Array[Transform3D] = []
	var first := 0
	for k in GRAVES.size():
		var g: Array = GRAVES[k]
		var s := 0.72 if g[3] == "small" else 1.0
		var own := turn * Basis(Vector3.UP, deg_to_rad(g[2]))
		var c := turn * Vector3(g[0], 0, g[1])
		var at := func(q: Vector2) -> Vector3:
			var p := own * _on_turf(k, q, s) + Vector3(AT.x + c.x, 0, AT.y + c.z)
			return Vector3(p.x, float(h.call(p.x, p.z)) + p.y, p.z) - mid
		const RINGS := 9
		const ROUND := 26
		for i in RINGS + 1:
			for j in ROUND:
				var a := TAU * j / ROUND
				st.add_vertex(at.call(Vector2(cos(a), sin(a)) * 1.06 * i / RINGS))
		for i in RINGS:
			for j in ROUND:
				var n := (j + 1) % ROUND
				var a0 := first + i * ROUND
				for e: int in [a0 + j, a0 + ROUND + j, a0 + ROUND + n, a0 + j, a0 + ROUND + n, a0 + n]:
					st.add_index(e)
		first += (RINGS + 1) * ROUND
		for i in 13:
			var a := i * 2.39996
			var q := Vector2(cos(a), sin(a)) * sqrt((i + 0.5) / 13.0) * 0.88
			var p: Vector3 = at.call(q)
			var dx: Vector3 = at.call(q + Vector2(0.15, 0)) - at.call(q - Vector2(0.15, 0))
			var dz: Vector3 = at.call(q + Vector2(0, 0.08)) - at.call(q - Vector2(0, 0.08))
			var up := dz.cross(dx).normalized()
			var side := up.cross(Vector3.FORWARD).normalized()
			tufts.append(Transform3D(Basis(side, up, side.cross(up)) * Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * r.randf_range(0.7, 1.05)), p - up * 0.02))
	st.generate_normals()
	var turf := MeshInstance3D.new()
	turf.name = "Graves"
	turf.mesh = st.commit()
	turf.material_override = town.ground_mat
	turf.position = mid
	turf.visibility_range_end = 120.0
	turf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(turf)
	var patch: ArrayMesh = preload("res://scripts/plants/turf_mesh.gd").patch(40, 40, 0.5, 0.07, 0.17, 1, 4711)
	patch.surface_set_material(0, town.grass_material(0.3))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = patch
	mm.instance_count = tufts.size()
	for i in tufts.size():
		Strewn.at(mm, i, tufts[i])
	var grass := MultiMeshInstance3D.new()
	grass.name = "GraveGrass"
	grass.multimesh = mm
	grass.position = mid
	grass.visibility_range_end = 60.0
	grass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(grass)
