extends RefCounted
## The heart of Market Row: Needle & Hem and Grey Goose face each other over the street and the gem booth
## stands at the end of them. The paving runs up to their doors (Places.PAVED), and beside the street lies
## a yard where carts are unloaded and sacks are weighed. Odric stops here first (STOP).

const Kit := preload("res://scripts/outpost/town/places/kit.gd")
const J := Kit.J
const Stones := Kit.Stones
const W := preload("res://scripts/outpost/town/town_wares.gd")
const F := preload("res://scripts/outpost/town/town_furniture.gd")
const Stall := preload("res://scripts/outpost/town/market_stall.gd")
const Trade := preload("res://scripts/outpost/town/trade_furniture.gd")

## Where the guide stops, the gem booth and the boot at its end just behind him.
const STOP := Vector2(4.5, -45.6)
const CART := Vector2(-2.9, -48.7)
const BEAM := Vector2(-3.4, -52.8)
## Where people stand on an errand, what they face, and what their hands do there (TownWork.act):
## [spot, looked at, kind]. "chat" and "answer" are neighbours and face each other.
const ERRANDS := [
	[Vector2(7.35, -48.45), Vector2(9.1, -49.0), "look", "gem"], [Vector2(6.55, -50.35), Vector2(8.4, -50.9), "look", "gem"],
	[Vector2(1.3, -48.6), Vector2(2.4, -49.3), "chat", ""], [Vector2(2.4, -49.3), Vector2(1.3, -48.6), "answer", ""],
	[Vector2(-2.3, -47.6), Vector2(-2.9, -48.7), "reach", "sack"], [Vector2(-2.1, -50.85), Vector2(-2.9, -51.5), "weigh", ""],
	[Vector2(0.95, -46.65), Vector2(0.3, -46.1), "pick", "apple"], [Vector2(0.9, -42.1), Vector2(0.0, -41.8), "look", "cloth"],
	[Vector2(9.0, -36.6), Vector2(8.5, -37.8), "chat", ""], [Vector2(8.5, -37.8), Vector2(9.0, -36.6), "answer", ""],
]


static func draw(tm: TownMesh, h: Callable) -> void:
	var r := J.dice(1190)
	_cart(tm, Kit.on(h, CART.x, CART.y), 27.0, r)
	_weigh_beam(tm, Kit.on(h, BEAM.x, BEAM.y), 20.0, r)
	_by_the_tailor(tm, h, r)
	_by_the_goose(tm, h, r)
	# straw and scraps where things are carried
	for e: Array in [[-1.9, -48.0, 0.8, 0.45], [-2.4, -49.7, 0.6, 0.35], [10.2, -44.3, 0.7, 0.4]]:
		Trade.litter(tm, Kit.on(h, e[0], e[1], 0.012), Vector2(e[2], e[3]), int(e[0] * 31.0 + 90.0), 0.02)
	# two strings of pennants from eave to eave
	for e: Array in [[Vector3(1.1, 6.9, -42.0), Vector3(11.2, 5.4, -43.2), 11], [Vector3(2.6, 6.8, -36.8), Vector3(12.4, 5.5, -36.6), 12]]:
		preload("res://scripts/outpost/town/street_props.gd").bunting(tm, e[0], e[1], e[2], 0.7)


## A two-wheeled handcart propped on its legs, its shafts toward the street; half of the load is still on it.
static func _cart(tm: TownMesh, at: Vector3, yaw: float, r: RandomNumberGenerator) -> void:
	tm.push_at(at, yaw)
	var bed := 0.74
	for s: float in [-1.0, 1.0]:
		Stall.wheel(tm, Vector3(-0.1, 0.55, s * 0.72), 0.55, r)
		J.beam(tm, Vector3(-1.05, bed - 0.09, s * 0.44), Vector3(2.15, bed + 0.07, s * 0.36), 0.075, 0.09, "timber", 40 + int(s), {"arris": 0.014})
		J.beam(tm, Vector3(0.95, bed - 0.05, s * 0.40), Vector3(1.02, 0.0, s * 0.42), 0.06, 0.06, "timber_old", 44 + int(s), {"arris": 0.012})
		for k in 2:      # the sides: two boards on three stakes
			J.plank(tm, Vector3(-0.08, bed + 0.13 + k * 0.17, s * (0.53 + k * 0.03)), Vector3(1.86, 0.15, 0.028), "boards", 50 + k + int(s) * 3, {"arris": 0.006})
		for x: float in [-0.9, -0.05, 0.8]:
			J.beam(tm, Vector3(x, bed - 0.1, s * 0.545), Vector3(x, bed + 0.42, s * 0.605), 0.045, 0.035, "timber_old", 60 + int(x * 9.0), {"arris": 0.008})
	J.beam(tm, Vector3(-0.1, 0.55, -0.66), Vector3(-0.1, 0.55, 0.66), 0.085, 0.085, "timber_old", 47, {"arris": 0.014})
	J.beam(tm, Vector3(2.02, bed + 0.065, -0.44), Vector3(2.02, bed + 0.065, 0.44), 0.045, 0.045, "timber", 48, {"arris": 0.014})
	for k in 5:
		J.plank(tm, Vector3(-0.08, bed - 0.02, (k - 2) * 0.205), Vector3(1.9, 0.032, 0.198), "boards", 70 + k, {"arris": 0.006})
	J.plank(tm, Vector3(-1.0, bed + 0.12, 0), Vector3(0.028, 0.2, 1.06), "boards", 78, {"arris": 0.006})
	tm.add_shape(TownMesh.box_shape(Vector3(2.0, 1.25, 1.35)), Transform3D(Basis(), Vector3(-0.08, 0.62, 0)), "timber")
	tm.add_shape(TownMesh.box_shape(Vector3(1.2, 0.12, 0.9)), Transform3D(Basis(), Vector3(1.5, bed + 0.03, 0)), "timber")
	# the load: rolls of cloth for the tailor under a rope, sacks, a basket
	var dyes := ["cloth_teal", "cloth_crimson", "cloth_gold", "cloth_blue", "cloth_oat", "cloth_purple"]
	for k in 6:
		var row := 0 if k < 3 else (1 if k < 5 else 2)
		var z: float = [-0.3, -0.1, 0.1, -0.2, 0.0, -0.1][k]
		W.cloth_roll(tm, Vector3(-0.42, bed + 0.005 + row * 0.15, z - 0.07), r.randf_range(-3, 3), dyes[k], 1.02)
	Kit.rope(tm, Vector3(-0.35, bed + 0.36, -0.58), Vector3(-0.35, bed + 0.36, 0.58), -0.16, 0.012)
	W.sack(tm, Vector3(0.52, bed, -0.22), 20.0, "sackcloth", 1.15)
	W.sack(tm, Vector3(0.50, bed, 0.24), 205.0, "sackcloth", 1.05, true)
	W.basket(tm, Vector3(-0.40, bed, 0.36), "wool", r, 1.0)
	tm.pop()


## The market's own beam: a post as thick as a man, an arm on an iron pin, a pan hung on chains for what
## is weighed and a stone with a ring for what it is weighed against.
static func _weigh_beam(tm: TownMesh, at: Vector3, yaw: float, r: RandomNumberGenerator) -> void:
	tm.push_at(at, yaw)
	for k in 7:
		var a := TAU * k / 7.0 + 0.3
		Stones.block(tm, Vector3(cos(a) * 0.40, 0.07, sin(a) * 0.40), Vector3(0.34, r.randf_range(0.2, 0.3), 0.26), "ancient_cut", Vector3(r.randf_range(-4, 4), 90.0 - rad_to_deg(a), 0), 3, 0.09)
	J.beam(tm, Vector3(0, -0.2, 0), Vector3(0.02, 2.22, 0), 0.26, 0.24, "timber_old", 90, {"arris": 0.035})
	for s: float in [-1.0, 1.0]:
		J.beam(tm, Vector3(s * 0.09, 2.1, 0), Vector3(s * 0.09, 2.52, 0), 0.05, 0.2, "timber_old", 92 + int(s), {"arris": 0.01})
		J.beam(tm, Vector3(0, 0.12, s * 0.62), Vector3(0, 0.95, s * 0.09), 0.09, 0.09, "timber_old", 95 + int(s), {"arris": 0.014})
	tm.tube([Vector3(-0.2, 2.4, 0), Vector3(0.2, 2.4, 0)], [0.024, 0.024], "iron", 8)
	# the arm along Z, a little down on the side that is loaded
	var tilt := deg_to_rad(5.0)
	var arm := func(z: float, up := 0.0) -> Vector3: return Vector3(0, 2.4 - sin(tilt) * z + up, cos(tilt) * z)
	J.beam(tm, arm.call(-1.45), arm.call(1.45), 0.10, 0.15, "timber", 97, {"arris": 0.016, "parts": 6})
	for z: float in [-1.4, -0.16, 0.16, 1.4]:
		tm.box(arm.call(z), Vector3(0.115, 0.165, 0.05), "iron", Vector3(rad_to_deg(tilt), 0, 0), false)
	# the pan, with a sack and somebody's loaf on it
	var hook: Vector3 = arm.call(1.4, -0.09)
	var pan := Vector3(0, 0.62, hook.z)
	for k in 3:
		var a := TAU * k / 3.0 + 0.5
		var rim := pan + Vector3(cos(a) * 0.44, 0.02, sin(a) * 0.44)
		tm.tube([hook, hook.lerp(rim, 0.5), rim], [0.009, 0.009, 0.009], "iron", 5)
	tm.lathe(pan, [Vector2(0, -0.05), Vector2(0.42, -0.05), Vector2(0.48, 0.0), Vector2(0.48, 0.05), Vector2(0.45, 0.05), Vector2(0.42, -0.01), Vector2(0, -0.02)], 20, "boards")
	tm.lathe(pan, [Vector2(0.482, 0.005), Vector2(0.49, 0.008), Vector2(0.49, 0.042), Vector2(0.482, 0.045)], 20, "iron")
	W.sack(tm, pan + Vector3(-0.1, -0.015, 0.04), 40.0, "sackcloth", 1.2)
	W.round_loaf(tm, pan + Vector3(0.27, -0.015, -0.12), 1.2)
	# the weight: a river stone in an iron strap, two smaller ones waiting on the ground
	var other: Vector3 = arm.call(-1.4, -0.09)
	var stone := Vector3(0, 0.86, other.z)
	tm.tube([other, stone + Vector3(0, 0.36, 0)], [0.013, 0.013], "rope", 6)
	for e: Array in [[stone, 0.27], [Vector3(0.38, 0.13, other.z + 0.25), 0.17], [Vector3(-0.22, 0.10, other.z - 0.22), 0.13]]:
		var c: Vector3 = e[0]
		var s: float = e[1]
		tm.lathe(c - Vector3(0, s * 0.8, 0), [Vector2(0, 0), Vector2(s * 0.62, 0.02), Vector2(s * 0.97, s * 0.45), Vector2(s, s * 0.85), Vector2(s * 0.8, s * 1.35), Vector2(s * 0.35, s * 1.6), Vector2(0, s * 1.62)], 14, "ancient_smooth")
		tm.lathe(c, [Vector2(s * 1.0, -0.025), Vector2(s * 1.035, -0.02), Vector2(s * 1.035, 0.03), Vector2(s * 0.99, 0.035)], 14, "iron")
		var ring := []
		for k in 13:
			var a := TAU * k / 12.0
			ring.append(c + Vector3(cos(a) * s * 0.24, s * 1.0 + sin(a) * s * 0.24, 0))
		tm.tube(ring, ring.map(func(_p: Vector3) -> float: return 0.012), "iron", 5)
	tm.add_shape(TownMesh.cyl_shape(0.42, 2.3), Transform3D(Basis(), Vector3(0, 1.15, 0)), "timber")
	tm.add_shape(TownMesh.box_shape(Vector3(0.8, 0.8, 0.8)), Transform3D(Basis(), pan + Vector3(0, -0.2, 0)), "timber")
	tm.pop()


## Along the shop's yard wall: what came for it on the last cart.
static func _by_the_tailor(tm: TownMesh, h: Callable, r: RandomNumberGenerator) -> void:
	for e: Array in [[-2.3, -44.1, 0.72, 16.0], [-3.2, -43.8, 0.66, 24.0], [-5.1, -43.1, 0.7, 12.0]]:
		F.crate(tm, Kit.on(h, e[0], e[1]), e[2], e[3])
	F.crate(tm, Kit.on(h, -2.75, -43.95, 0.70), 0.56, 38.0)
	F.barrel(tm, Kit.on(h, -4.15, -43.75))
	W.folded_cloth(tm, Kit.on(h, -2.25, -44.1, 0.725), 30.0, r, 4)
	W.pelt_pile(tm, Kit.on(h, -5.1, -43.1, 0.705), r, 4)
	W.basket(tm, Kit.on(h, -1.55, -44.55), "wool", r, 1.25)
	W.rope_coil(tm, Kit.on(h, -3.95, -44.65), 0.24, 4)
	for e: Array in [[-0.9, -44.3, 80.0, false], [-0.55, -44.75, 210.0, true]]:
		W.sack(tm, Kit.on(h, e[0], e[1]), e[2], "sackcloth", 1.15, e[3])


## Between Grey Goose and the gem booth: staves come in by the bundle. And the fruit barrow, out in the yard.
static func _by_the_goose(tm: TownMesh, h: Callable, r: RandomNumberGenerator) -> void:
	var at := Kit.on(h, 11.6, -44.7)
	tm.push_at(at, 72.0)
	for s: float in [-0.55, 0.55]:      # two sleepers keep them off the wet
		J.beam(tm, Vector3(s, 0.05, -0.36), Vector3(s, 0.05, 0.36), 0.1, 0.1, "timber_old", 110 + int(s * 4), {"arris": 0.014})
	for k in 13:
		var row := 0 if k < 6 else (1 if k < 11 else 2)
		var i := k - [0, 6, 11][row] as int
		var z := (i - (2.5 - row * 0.5)) * 0.115 + (0.0 if row < 2 else 0.05)
		var e := r.randf_range(-0.09, 0.09)
		tm.tube([Vector3(-1.0 + e, 0.15 + row * 0.095, z), Vector3(e, 0.15 + row * 0.097, z + r.randf_range(-0.01, 0.01)), Vector3(1.0 + e, 0.15 + row * 0.095, z)], [0.046, 0.052, 0.045], ["bark", "timber", "bark"][k % 3], 7)
	for s: float in [-0.6, 0.6]:
		var band := []
		for k in 13:
			var a := TAU * k / 12.0
			band.append(Vector3(s, 0.24 + sin(a) * 0.19, cos(a) * 0.37))
		tm.tube(band, band.map(func(_p: Vector3) -> float: return 0.013), "rope", 5)
	tm.add_shape(TownMesh.box_shape(Vector3(2.0, 0.45, 0.75)), Transform3D(Basis(), Vector3(0, 0.22, 0)), "timber")
	tm.pop()
	W.wheelbarrow(tm, Kit.on(h, 0.3, -46.1), 150.0, "apples")
	W.basket(tm, Kit.on(h, 1.05, -45.3), "apples", r, 1.2)
