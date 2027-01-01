extends RefCounted
## The east: the Moorings, where Aster's sky-ships came in before the Wall had a town at its foot. A gate made of two
## stems, a ropewalk, a sail loft, the yard with the one ship that may fly again (stages: ReachWorks), kites, an orchard
## grown through the wrecks, cloth mills, and at the mountain's end the beacon they steered by. Same rules as west.gd.

const Kit := preload("res://scripts/outpost/town/places/kit.gd")
const J := Kit.J
const Stones := Kit.Stones
const W := preload("res://scripts/outpost/town/town_wares.gd")
const F := preload("res://scripts/outpost/town/town_furniture.gd")
const Towers := preload("res://scripts/outpost/town/places/watchtowers.gd")
const Carving := preload("res://scripts/polish/carving.gd")
const Shipwright := preload("res://scripts/beyond/shipwright.gd")
const StreetArt := preload("res://scripts/outpost/town/street_art.gd")
const West := preload("res://scripts/outpost/reach/places/west.gd")
const Camps := preload("res://scripts/outpost/town/places/camps.gd")
const Yard := preload("res://scripts/outpost/town/places/market_yard.gd")
const Things := preload("res://scripts/outpost/reach/places/yard_things.gd")
const Street := preload("res://scripts/outpost/town/street_props.gd")
const DYES := ["cloth_oat", "cloth_rust", "cloth_oat", "cloth_slate", "cloth_cream", "cloth_moss", "cloth_wine"]


# ---------------------------------------------------------------- the farms (farms_east.gd)

const Farms := preload("res://scripts/outpost/reach/places/farms_east.gd")
static func draw_farm_e0(tm: TownMesh, h: Callable) -> void: Farms.draw(tm, h, 0)
static func draw_farm_e1(tm: TownMesh, h: Callable) -> void: Farms.draw(tm, h, 1)
static func draw_farm_e2(tm: TownMesh, h: Callable) -> void: Farms.draw(tm, h, 2)
static func draw_farm_e3(tm: TownMesh, h: Callable) -> void: Farms.draw(tm, h, 3)
static func finish_farm_e0(root: Node3D, _reach: Reach) -> void: Farms.finish(root, 0)
static func finish_farm_e1(root: Node3D, _reach: Reach) -> void: Farms.finish(root, 1)
static func finish_farm_e2(root: Node3D, _reach: Reach) -> void: Farms.finish(root, 2)
static func finish_farm_e3(root: Node3D, _reach: Reach) -> void: Farms.finish(root, 3)


# ---------------------------------------------------------------- the gate

static func draw_harbour_gate(tm: TownMesh, h: Callable) -> void:
	var c := ReachPlaces.at("harbour_gate")
	var turn := -rad_to_deg(atan2(ReachShape.road(c.x + 3.0) - ReachShape.road(c.x - 3.0), 6.0)) - 90.0
	Towers._in(tm, h, c, turn)
	var r := J.dice(5000)
	for s: float in [-1.0, 1.0]:      # two stems of ships that will not need them
		var pts := [Vector3(s * 3.3, -0.3, 0), Vector3(s * 3.9, 1.8, 0), Vector3(s * 3.8, 4.2, 0), Vector3(s * 2.9, 6.4, 0), Vector3(s * 1.5, 7.9, 0), Vector3(s * 0.35, 8.6, 0)]
		J.sweep(tm, Kit.curve(pts, 5), 0.78, 0.9, "timber_old", 5001 + int(s), {"arris": 0.07})
		tm.add_shape(TownMesh.box_shape(Vector3(0.7, 5.0, 0.8)), Transform3D(Basis(), Vector3(s * 3.75, 2.3, 0)), "timber")
		for k in 7:      # stubs of the planks they carried
			var t := (k + 1.0) / 8.5
			var p := Kit.curve(pts, 5)[int(t * 25.0)]
			for z: float in [-1.0, 1.0]:
				var out := Vector3(s * r.randf_range(0.2, 0.5), r.randfn(0, 0.06), z * r.randf_range(0.7, 1.7))
				J.beam(tm, p + Vector3(0, 0, z * 0.2), p + out, 0.24, 0.07, "timber_old", 5010 + k * 4 + int(s * 2 + z), {"arris": 0.012})
		for k in 5:
			W._hoop(tm, Vector3(s * 3.6, 0.7 + k * 0.05, 0), 0.52, 0.04, "iron_rust", 18)
		Kit.rubble(tm, h, c + Vector2(s * 4.2, s * 3.4), 1.8, 10, 0.6, 5020 + int(s))
		for k in 4:      # the quay she was tied to runs off into the grass, lower with every block
			var at := Vector3(s * (5.6 + k * 1.75), 0.0, 0.25 * sin(k * 2.0))
			for row in 4 - k:
				Stones.block(tm, at + Vector3(0.18 * row, 0.3 + row * 0.62, 0), Vector3(1.8, 0.66, 1.3 - row * 0.12), "ancient_cut" if (k + row) % 3 else "stone_dark_cut", Vector3(0, r.randfn(0, 4), r.randfn(0, 2)), 6, 0.1)
			tm.add_shape(TownMesh.box_shape(Vector3(1.8, 0.65 * (4 - k), 1.3)), Transform3D(Basis(), at + Vector3(0, 0.32 * (4 - k), 0)), "stone")
		for k in 2:      # mooring posts, and what the last crews flew
			var z := -3.2 + k * 6.4
			var x := s * (4.7 + k * 0.5)
			var tall := 5.6 + 0.8 * k
			Kit.limb(tm, [Vector3(x, -0.4, z), Vector3(x + s * 0.1, tall * 0.5, z), Vector3(x + s * 0.3, tall, z)], 0.24, 0.17, "timber_old", 5040 + k * 3 + int(s), 12, 0.05, 0.3)
			tm.add_shape(TownMesh.cyl_shape(0.25, 3.0), Transform3D(Basis(), Vector3(x, 1.4, z)), "timber")
			W.rope_coil(tm, Vector3(x + s * 0.55, 0.02, z), 0.3, 6)
			for q in 3:
				W._hoop(tm, Vector3(x, 1.0 + q * 0.07, z), 0.27, 0.035, "rope", 16)
			J.cloth(tm, 5, 14, ["cloth_teal", "cloth_gold", "cloth_crimson", "cloth_cream"][k * 2 + (1 if s > 0.0 else 0)], 0, Vector2(1.1, 3.6), func(u: float, v: float) -> Vector3:
				return Vector3(x + s * 0.3, tall - 0.25 - u * (1.15 - v * 0.5) - v * v * 1.3, z) + Vector3(s * (0.15 + v * 2.6), 0, 0.30 * sin(v * 7.0 + u + k * 2.0) * v), "rb")
	# straight on through it: a hulk laid up on the quay, stripped of all but her masts, still flying the harbour's colours
	var m: Vector3 = tm.xf.affine_inverse() * Kit.on(h, c.x + 31.0, c.y - 23.0)
	Kit.limb(tm, [m - Vector3(0, 0.5, 0), m + Vector3(0.1, 9.0, 0), m + Vector3(0.0, 19.0, 0.1), m + Vector3(0.15, 27.0, 0)], 0.62, 0.2, "timber_old", 5060, 14, 0.04, 0.4)
	tm.add_shape(TownMesh.cyl_shape(0.6, 6.0), Transform3D(Basis(), m + Vector3(0, 2.5, 0)), "timber")
	for q in 3:
		var y := 12.0 + q * 5.2
		var half := 4.6 - q * 1.1
		J.beam(tm, m + Vector3(-half, y - 0.25, 0.4), m + Vector3(half, y + 0.2, 0.4), 0.3, 0.26, "timber_old", 5064 + q, {"arris": 0.05})
		for s: float in [-1.0, 1.0]:
			Kit.rope(tm, m + Vector3(s * half, y, 0.4), m + Vector3(0.05, y + 4.4, 0), 0.1, 0.03)
			Kit.rope(tm, m + Vector3(s * half, y, 0.4), m + Vector3(s * (6.5 + q), -0.1, 3.0 - q * 3.0), 0.5, 0.03)
			J.cloth(tm, 5, 12, ["cloth_crimson", "cloth_gold", "cloth_teal"][q], 0, Vector2(1.5, 4.2), func(u: float, v: float) -> Vector3:
				return m + Vector3(s * (half - 0.4 - u * 1.5), y - 0.2 - v * 3.9, 0.45 + 0.35 * sin(v * 4.0 + q + u) * v + v * 0.8), "lrb")
	var laid := Transform3D(Basis(Vector3.UP, 0.85), m + Vector3(0, 4.9, 0))
	Shipwright.hull(tm, r, laid, 25.0, 7.0, 4.4, {"skin": "timber_old", "lining": "timber_old", "n": 15, "strakes": 8, "ribs": 9, "sheer": 2.0, "beam": "timber", "rail": 0.17})
	tm.push(laid)
	for k in 5:
		var t := -0.72 + k * 0.36
		tm.add_shape(TownMesh.box_shape(Vector3(6.2 * (1.0 - 0.4 * absf(t)), 4.4, 5.0)), Transform3D(Basis(), Vector3(0, -2.3, t * 12.5)), "timber")
	for k in 22:
		var z := -9.6 + k * 0.92
		var half := absf(Shipwright.hull_at(z / 12.5, 0.1, 1.0, 25.0, 7.0, 4.4, 2.0).x)
		J.plank(tm, Vector3(0, -0.75, z), Vector3(half * 1.96, 0.1, 0.88), "timber", 5080 + k, {"arris": 0.012})
	var stem := Vector3(0, 2.0, 12.4)
	Kit.limb(tm, [stem + Vector3(0, -2.6, -0.9), stem + Vector3(0, 0.2, 0.5), stem + Vector3(0, 2.0, 1.3), stem + Vector3(0, 3.5, 0.9), stem + Vector3(0, 4.0, 0.0)], 0.38, 0.16, "timber_old", 5110, 14, 0.09, 0.3)
	Kit.limb(tm, [Vector3(0, 0.6, 11.6), Vector3(0, 3.0, 16.6), Vector3(0, 4.6, 19.6)], 0.24, 0.1, "timber_old", 5111, 10, 0.04, 0.2)      # bowsprit
	for q in 2:      # her other two masts
		var z: float = [-7.4, 7.2][q]
		var tall: float = [15.5, 18.0][q]
		Kit.limb(tm, [Vector3(0, -3.6, z), Vector3(0.1, tall * 0.5, z), Vector3(0, tall, z - 0.3)], 0.36, 0.14, "timber_old", 5112 + q, 12, 0.04, 0.3)
		for y in 2:
			var up := tall * (0.55 + 0.3 * y)
			var half := 4.2 - y * 1.4
			J.beam(tm, Vector3(-half, up + 0.15, z + 0.3), Vector3(half, up - 0.1, z + 0.3), 0.24, 0.22, "timber_old", 5116 + q * 2 + y, {"arris": 0.04})
			if y == 0:      # one sail still bent to each lower yard, half brailed up
				J.cloth(tm, 9, 8, "cloth_cream" if q else "cloth_oat", 0, Vector2(7.6, 5.0), func(u: float, v: float) -> Vector3:
					return Vector3((u - 0.5) * half * 1.9 * (1.0 - 0.12 * v), up - 0.1 - v * (2.6 + 2.2 * absf(sin(u * PI * 1.5))), z + 0.35 + 1.1 * sin(v * PI * 0.8)), "lrb")
			for s: float in [-1.0, 1.0]:
				Kit.rope(tm, Vector3(s * half, up, z + 0.3), Vector3(0, up + 3.4, z), 0.05, 0.025)
		for s: float in [-1.0, 1.0]:
			for d in 3:
				Kit.rope(tm, Vector3(s * 3.1, 0.1, z - 1.0 + d), Vector3(0, tall * 0.84, z), 0.05, 0.03)
	Kit.rope(tm, Vector3(0, 4.6, 19.4), Vector3(0, 17.6, 6.9), 0.2, 0.035)
	Kit.rope(tm, Vector3(0, 17.6, 6.9), Vector3(0, 21.6, 0.0), 0.2, 0.03)
	Kit.rope(tm, Vector3(0, 21.6, 0.0), Vector3(0, 15.2, -7.7), 0.2, 0.03)
	for k in 7:      # shored up on both sides
		var z := -8.7 + k * 2.9
		for s: float in [-1.0, 1.0]:
			var on := Shipwright.hull_at(z / 12.5, 0.4, s, 25.0, 7.0, 4.4, 2.0)
			J.beam(tm, Vector3(on.x + s * 2.4, -5.1, z), on, 0.24, 0.24, "timber_old", 5130 + k * 2 + int(s), {"arris": 0.04})
	tm.pop()
	tm.push(Transform3D(Basis(Vector3.UP, PI), Vector3(0, 8.55, -0.35)))
	StreetArt._beast_head(tm, Transform3D(), 2.6, "timber_old", 1)
	tm.pop()
	for s: float in [-1.0, 1.0]:
		Kit.rope(tm, Vector3(s * 2.75, 6.6, 0), Vector3(s * 1.35, 5.35, 0), 0.1, 0.035)
		F.lantern(tm, Vector3(s * 2.9, 4.9, 0), "lantern", 1.2)
		tm.tube([Vector3(s * 2.9, 6.4, 0), Vector3(s * 2.9, 5.4, 0)], [0.02, 0.02], "rope", 5)
	tm.pop()


static func finish_harbour_gate(root: Node3D, _reach: Reach) -> void:
	var c := ReachPlaces.at("harbour_gate")
	var turn := -atan2(ReachShape.road(c.x + 3.0) - ReachShape.road(c.x - 3.0), 6.0) - PI * 0.5
	var y := ReachShape.ground(c.x, c.y)
	Carving.place(Carving.board(root, Transform3D(Basis(Vector3.UP, turn), Vector3(c.x, y + 5.0, c.y)), Vector3(3.4, 0.8, 0.12), "The Moorings"), "The Moorings", Vector3(c.x, y, c.y))
	TownFx.light(root, Vector3(c.x, y + 4.6, c.y), Color(1, 0.7, 0.4), 1.4, 12.0)


# ---------------------------------------------------------------- where rope and sail were made

static func draw_ropewalk(tm: TownMesh, h: Callable) -> void:
	var c := ReachPlaces.at("ropewalk")
	var low := Towers._in(tm, h, c, 6.0)
	var r := J.dice(5100)
	var n := 11
	for k in n:
		var x := (k - (n - 1) * 0.5) * 3.2
		for s: float in [-1.0, 1.0]:
			var y := float(low.call(x, s * 2.1))
			J.beam(tm, Vector3(x, y - 0.2, s * 2.1), Vector3(x + r.randfn(0, 0.05), 2.7, s * 2.05), 0.2, 0.2, "timber_old", 5101 + k * 2 + int(s), {"arris": 0.03})
			J.beam(tm, Vector3(x, 2.0, s * 2.06), Vector3(x, 2.75, s * 1.2), 0.1, 0.1, "timber_old", 5140 + k, {"arris": 0.02})
			tm.add_shape(TownMesh.box_shape(Vector3(0.24, 2.6, 0.24)), Transform3D(Basis(), Vector3(x, 1.3, s * 2.08)), "timber")
		J.beam(tm, Vector3(x, 2.75, -2.3), Vector3(x, 2.75, 2.3), 0.18, 0.2, "timber_old", 5160 + k, {"arris": 0.03})
		if k % 2 == 1:      # trestles with pegs keep the strands off the ground
			J.beam(tm, Vector3(x, float(low.call(x, -0.7)), -0.7), Vector3(x, 1.02, -0.62), 0.1, 0.1, "timber", 5180 + k)
			J.beam(tm, Vector3(x, float(low.call(x, 0.7)), 0.7), Vector3(x, 1.02, 0.62), 0.1, 0.1, "timber", 5190 + k)
			J.beam(tm, Vector3(x, 1.0, -0.95), Vector3(x, 1.0, 0.95), 0.12, 0.1, "timber", 5200 + k)
			for q in 6:
				tm.tube([Vector3(x, 1.03, -0.75 + q * 0.3), Vector3(x, 1.24, -0.75 + q * 0.3)], [0.018, 0.012], "wood", 5)
	for s: float in [-1.0, 1.0]:
		J.sheet(tm, 44, 8, "shingle_moss", Vector3(0, 1, s), Vector2(34.0, 2.9), func(u: float, v: float) -> Vector3:
			var x := (u - 0.5) * 34.0
			return Vector3(x, 4.15 - v * 1.6 - 0.16 * sin(v * PI) + 0.10 * sin(x * 0.42) * (1.0 - v * 0.5), s * v * 2.8), true)
	J.beam(tm, Vector3(-17, 4.05, 0), Vector3(17, 4.05, 0), 0.2, 0.22, "timber_old", 5210, {"bow": Vector3(0, -0.12, 0)})
	for q in 5:      # rope being laid, the length of the house
		var z := -0.6 + q * 0.3
		Kit.rope(tm, Vector3(-15.6, 1.05, z), Vector3(14.0, 1.12, lerpf(z, 0.0, 0.8)), 0.05, 0.022, "rope", 24)
	tm.push(Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(15.2, 1.45, 0)))      # the wheel that twists it
	W._hoop(tm, Vector3.ZERO, 1.05, 0.16, "timber", 30)
	for k in 8:
		var a := TAU * k / 8.0
		J.beam(tm, Vector3(cos(a) * 0.1, 0, sin(a) * 0.1), Vector3(cos(a) * 1.05, 0, sin(a) * 1.05), 0.07, 0.07, "timber", 5220 + k)
	tm.pop()
	for k in 6:
		W.rope_coil(tm, Vector3(-13.0 + k * 1.1, float(low.call(-13.0 + k * 1.1, 1.5)), 1.45), 0.34, 7)
	for k in 4:
		F.barrel(tm, Vector3(11.0 + 0.8 * k, float(low.call(11.0 + 0.8 * k, -1.5)), -1.5))
	F.lantern(tm, Vector3(-9.6, 2.35, 0), "lantern", 1.0)
	F.lantern(tm, Vector3(6.4, 2.35, 0), "lantern", 1.0)
	tm.pop()


static func finish_ropewalk(root: Node3D, _reach: Reach) -> void:
	var c := ReachPlaces.at("ropewalk")
	for x: float in [-9.0, 6.0]:
		TownFx.light(root, Vector3(c.x + x, ReachShape.ground(c.x, c.y) + 2.2, c.y), Color(1, 0.7, 0.4), 1.1, 9.0)


static func draw_sail_loft(tm: TownMesh, h: Callable) -> void:
	var c := ReachPlaces.at("sail_loft")
	var low := Towers._in(tm, h, c, -16.0)
	var r := J.dice(5300)
	for s: float in [-1.0, 1.0]:      # two masts stood on land, a yard between them
		var foot := Vector3(s * 7.0, float(low.call(s * 7.0, -2.0)) - 0.3, -2.0)
		Kit.limb(tm, [foot, foot + Vector3(0, 6, 0), foot + Vector3(-s * 0.1, 12.6, 0)], 0.32, 0.2, "timber", 5301 + int(s), 14, 0.05, 0.1)
		tm.add_shape(TownMesh.cyl_shape(0.34, 9.0), Transform3D(Basis(), foot + Vector3(0, 4.5, 0)), "timber")
		for q: Vector3 in [Vector3(s * 3.4, 0, -3.4), Vector3(s * 3.4, 0, 3.4)]:
			var peg := Vector3(foot.x + q.x, 0, foot.z + q.z)
			peg.y = float(low.call(peg.x, peg.z))
			Kit.rope(tm, foot + Vector3(0, 11.4, 0), peg, 0.3, 0.025)
			tm.tube([peg - Vector3(0, 0.2, 0), peg + Vector3(q.x, 1.6, q.z) * 0.12], [0.05, 0.03], "timber", 6)
	J.beam(tm, Vector3(-8.4, 11.5, -2.0), Vector3(8.4, 11.6, -2.0), 0.24, 0.24, "timber", 5305, {"arris": 0.06})
	# the great sail, half mended: whole at the head, still in strips along its foot
	for k in 9:
		var x0 := -6.0 + k * 1.34
		var long := 9.4 - (2.2 if k in [2, 5, 6] else 0.0) - r.randf() * 0.5
		var phase := r.randf() * 2.0
		J.cloth(tm, 3, 18, DYES[(k * 3) % DYES.size()], 0 if k % 3 else 5, Vector2(1.4, long), func(u: float, v: float) -> Vector3:
			var x := x0 + u * 1.38
			var belly := sin(v * 2.7) * (1.5 - 0.02 * x * x) + 0.12 * sin(v * 9.0 + phase) * v
			return Vector3(x, 11.35 - v * long + 0.02 * absf(x), -1.85 + belly), "b")
	for k in 13:
		tm.tube([Vector3(-6.0 + k, 11.62, -2.0), Vector3(-6.0 + k, 11.3, -1.84)], [0.016, 0.016], "rope", 5)
	for k in 3:      # benches of the menders, and what they work with
		var x := -4.6 + k * 4.4
		var y := float(low.call(x, 3.4))
		F.bench(tm, Vector3(x, y, 3.4), 180.0 + r.randfn(0, 6), 2.1)
		for q in 3:      # bolts of cloth
			var at := Vector3(x + 1.7 + q * 0.42, y + 0.18, 4.3)
			tm.tube([at, at + Vector3(0, 0, 1.5)], [0.19, 0.19], DYES[(k * 2 + q) % DYES.size()], 14)
		J.cloth(tm, 8, 8, DYES[(k * 5 + 1) % DYES.size()], 0, Vector2(2.2, 1.9), func(u: float, v: float) -> Vector3:
			var p := Vector2(x - 1.1 + u * 2.2, 3.0 + v * 1.7)
			var over := smoothstep(0.0, 0.35, v)
			return Vector3(p.x, lerpf(y + 0.56, float(low.call(p.x, p.y)) + 0.05 + 0.05 * sin(u * 9.0 + k) * v, over), p.y + 0.1), "lrtb")
	F.lantern(tm, Vector3(-3.0, float(low.call(-3.0, 5.0)) + 0.1, 5.0), "lantern", 1.1)
	Camps._wagon(tm, Vector3(11.5, float(low.call(11.5, 3.0)), 3.0), 70.0, "timber", "cloth_wine", 5350, false)      # the menders', and their fire
	TownProps.campfire(tm, Vector3(8.2, float(low.call(8.2, 7.0)), 7.0))
	Yard._cart(tm, Vector3(-9.5, float(low.call(-9.5, 4.5)), 4.5), -30.0, J.dice(5351))
	for k in 4:
		W.basket(tm, Vector3(-6.4 + k * 0.7, float(low.call(-6.4 + k * 0.7, 5.6)), 5.6 + 0.3 * (k % 2)), "bread" if k == 2 else "apples", r, 1.2)
	tm.pop()


# ---------------------------------------------------------------- the yard

const SHIP_LONG := 34.0
const SHIP_WIDE := 8.6
const SHIP_DEEP := 4.7
const KEEL := 1.5             ## metres under her keel in the cradle
## Where she lies: her bow to the east, one side to the road. (In her frame the cliff is -x, the Wall +x.)
static func ship_frame() -> Transform3D:
	var c := ReachPlaces.at("shipyard")
	return Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(c.x, ReachShape.ground(c.x, c.y) + KEEL + SHIP_DEEP, c.y))


static func draw_shipyard(tm: TownMesh, h: Callable) -> void:
	var c := ReachPlaces.at("shipyard")
	var r := J.dice(5400)
	tm.weather()
	tm.push(Transform3D(Basis(Vector3.UP, PI * 0.5), Kit.on(h, c.x, c.y)))
	for k in 7:      # the cradle: blocks and shores of whatever was at hand
		var z := (k - 3) * 4.3
		var t := z / (SHIP_LONG * 0.5)
		var high := r.randf_range(0.85, 1.12)
		Stones.block(tm, Vector3(r.randfn(0, 0.06), high * 0.5 - 0.08, z), Vector3(r.randf_range(1.55, 2.1), high, r.randf_range(0.95, 1.3)), ["ancient_cut", "stone_dark_cut", "ancient_cut"][k % 3], Vector3(0, r.randfn(0, 5), 0), 4, 0.07)
		var y := high - 0.08
		while y < KEEL - 0.1:      # packed up to her keel with baulks
			var thick := minf(r.randf_range(0.16, 0.26), KEEL + 0.02 - y)
			var half := r.randf_range(0.8, 1.2)
			J.beam(tm, Vector3(-half, y + thick * 0.5, z + r.randfn(0, 0.05)), Vector3(half * r.randf_range(0.85, 1.1), y + thick * 0.5, z + r.randfn(0, 0.05)), r.randf_range(0.36, 0.52), thick, "timber_old" if r.randf() < 0.7 else "timber_fresh", 5401 + k * 5 + int(y * 10.0), {"arris": 0.04})
			y += thick
		for s: float in [-1.0, 1.0]:
			var on := Shipwright.hull_at(t, 0.45, s, SHIP_LONG, SHIP_WIDE, SHIP_DEEP, 1.3) + Vector3(s * 0.12, KEEL + SHIP_DEEP, 0)
			var far := Vector3(on.x + s * r.randf_range(2.5, 3.5), -0.25, z + r.randfn(0, 0.45))
			var short := Vector3(on.x + s * r.randf_range(1.2, 1.8), -0.25, z + r.randfn(0, 0.35))
			var seed_ := 5420 + k * 4 + int(s)
			if r.randf() < 0.5:      # a spar with the bark off, or a squared one
				Kit.limb(tm, [far, far.lerp(on, 0.5) + Vector3(0, r.randfn(0, 0.05), 0), on], r.randf_range(0.16, 0.2), 0.13, "timber_old", seed_, 10, 0.05, 0.1)
			else:
				J.beam(tm, far, on, r.randf_range(0.24, 0.33), r.randf_range(0.24, 0.32), "timber_old" if r.randf() < 0.75 else "timber", seed_, {"arris": 0.04})
			J.beam(tm, short, on - Vector3(s * 0.35, 1.0, 0), r.randf_range(0.18, 0.26), r.randf_range(0.18, 0.26), "timber_old", seed_ + 40, {"arris": 0.03})
			for foot: Vector3 in [far, short]:      # what it stands on, so that it doesn't sink
				J.beam(tm, Vector3(foot.x - 0.36, 0.05, foot.z + r.randfn(0, 0.06)), Vector3(foot.x + r.randf_range(0.3, 0.5), 0.05, foot.z + r.randfn(0, 0.06)), r.randf_range(0.34, 0.46), 0.12, "timber_old", seed_ + 80, {"arris": 0.03, "parts": 1})
			tm.add_shape(TownMesh.box_shape(Vector3(0.4, 3.4, 0.4)), Transform3D(Basis(Vector3.BACK, s * 0.75), Vector3(on.x + s * 1.6, 1.3, z)), "timber")
	# her scaffold on the side to the cliff (-x in here), three floors of it, so that the road has the whole of her
	Things.scaffold(tm, -7.0, -4.95, 5460)
	for flight in 3:      # stairs up its end: walkable, all the way to her deck
		var from := Vector3(-6.0, flight * 2.0 - (0.0 if flight else 0.1), 14.6 + (3.4 if flight % 2 == 0 else 0.0))
		var to := Vector3(-6.0, 1.95 + flight * 2.0, 14.6 + (0.0 if flight % 2 == 0 else 3.4))
		for q in 8:
			J.plank(tm, from.lerp(to, (q + 0.5) / 8.0) + Vector3(0, 0.06, 0), Vector3(1.5, 0.07, 0.42), "timber", 5560 + flight * 8 + q, {"arris": 0.012})
		for sx: float in [-0.7, 0.7]:
			J.beam(tm, from + Vector3(sx, -0.05, 0), to + Vector3(sx, -0.05, 0), 0.08, 0.24, "timber_old", 5590 + flight * 2 + int(sx * 2))
		var dir := to - from
		tm.add_shape(TownMesh.box_shape(Vector3(1.6, 0.1, dir.length())), Transform3D(Basis(Vector3.RIGHT, atan2(-dir.y, dir.z)) , (from + to) * 0.5 + Vector3(0, 0.05, 0)), "timber")
	for y: float in [1.92, 3.92, 5.92]:
		for z: float in [14.3, 18.6]:
			J.plank(tm, Vector3(-6.0, y + 0.06, z), Vector3(1.9, 0.08, 1.3), "timber", 5600 + int(y * 3 + z), {"arris": 0.012})
			tm.add_shape(TownMesh.box_shape(Vector3(1.9, 0.14, 1.4)), Transform3D(Basis(), Vector3(-6.0, y + 0.02, z)), "timber")
			for x: float in [-6.9, -5.1]:
				J.beam(tm, Vector3(x, -0.3, z), Vector3(x, y + 1.0, z), 0.13, 0.13, "timber_old", 5620 + int(x * 2 + z))
	# the yard round her: a sheer-legs crane, timber in stacks, a steam box, saw horses, a fire
	var top := Vector3(9.5, 11.5, -9.0)
	for q: Vector3 in [Vector3(12.8, -0.3, -12.5), Vector3(12.8, -0.3, -5.5), Vector3(17.0, -0.3, -9.0)]:
		Kit.limb(tm, [q, q.lerp(top, 0.5), top], 0.26, 0.17, "timber_old", 5640 + int(q.x + q.z), 12, 0.07, 0.2)
		tm.add_shape(TownMesh.cyl_shape(0.26, 4.0), Transform3D(Basis(), q + Vector3(0, 2.0, 0)), "timber")
	Kit.rope(tm, top - Vector3(0, 0.2, 0), top - Vector3(0, 6.4, 0), 0.0, 0.035)
	J.beam(tm, top + Vector3(-0.2, -6.6, -2.6), top + Vector3(0.1, -6.5, 2.8), 0.42, 0.36, "timber", 5650, {"arris": 0.05})
	for s: float in [-1.0, 1.0]:
		Kit.rope(tm, top - Vector3(0, 5.6, 0), top + Vector3(0, -6.35, s * 1.8), 0.0, 0.025)
	W._bound(tm, top - Vector3(0, 0.75, 0), 0.34, 5, "rope", 0.04)
	Things.logs(tm, Vector3(13.0, 0, 6.0), 12.0, 6, 4, 0.27, 6.4, 5660)
	Things.logs(tm, Vector3(-15.0, 0, -9.0), -8.0, 4, 3, 0.33, 5.6, 5680)
	Things.boards(tm, Vector3(13.4, 0, 14.2), 74.0, 2.0, 7, 5.6, 5690)
	Things.loose_log(tm, Vector3(9.9, 0, 8.6), 31.0, 0.29, 4.7, "bark_felled", 5696)
	Things.loose_log(tm, Vector3(-12.0, 0, -6.2), -31.0, 0.24, 5.2, "timber_fresh", 5697)      # being peeled
	Things.chips(tm, Vector3(-11.5, 0, -6.2), 0.9, 40, 5698)
	for e: Array in [[-13.2, -0.4, 4.0], [-15.1, 4.5, -13.0], [-11.2, 14.6, 21.0]]:      # planks waiting on horses
		Things.horses(tm, Vector3(e[0], 0, e[1]), e[2], 5700 + int(e[1] * 9.0))
	TownProps.campfire(tm, Vector3(-14.5, 0.0, 9.6))
	# along the track by which everything comes to her: a sledge of timber, chocks, rollers, a hawser paid out to a post
	var by := func(wx: float, wz: float) -> Vector3:      # (from how far east and south of her middle)
		return tm.xf.affine_inverse() * Kit.on(h, c.x + wx, c.y + wz)
	tm.push(Transform3D(Basis(Vector3.UP, 0.75), by.call(-21.0, 16.2)))
	for s: float in [-1.0, 1.0]:
		J.sweep(tm, Kit.curve([Vector3(s * 0.9, 0.12, -3.2), Vector3(s * 0.9, 0.12, 1.8), Vector3(s * 0.9, 0.25, 2.9), Vector3(s * 0.9, 0.85, 3.6)], 4), 0.24, 0.24, "timber_old", 5800 + int(s), {"arris": 0.04})
	for q in 3:
		J.beam(tm, Vector3(-1.15, 0.36, -2.4 + q * 2.0), Vector3(1.15, 0.36, -2.4 + q * 2.0), 0.24, 0.22, "timber_old", 5803 + q, {"arris": 0.03})
	for q in 7:
		var x := -0.8 + (q % 4) * 0.52 + 0.26 * (q / 4)
		J.beam(tm, Vector3(x, 0.66 + 0.42 * (q / 4), -3.0 + r.randfn(0, 0.25)), Vector3(x, 0.66 + 0.42 * (q / 4), 2.7 + r.randfn(0, 0.3)), r.randf_range(0.36, 0.46), r.randf_range(0.34, 0.4), "timber_fresh" if q % 3 else "timber", 5806 + q, {"arris": 0.04})
	for z: float in [-1.5, 1.4]:
		tm.tube([Vector3(-1.1, 0.4, z), Vector3(-1.05, 1.0, z), Vector3(-0.5, 1.36, z), Vector3(0.6, 1.36, z), Vector3(1.05, 0.9, z), Vector3(1.1, 0.4, z)], [0.03, 0.03, 0.03, 0.03, 0.03, 0.03], "rope", 6)
	tm.add_shape(TownMesh.box_shape(Vector3(2.4, 1.5, 6.4)), Transform3D(Basis(), Vector3(0, 0.7, 0)), "timber")
	tm.pop()
	for q in 6:      # rollers and chocks thrown to the side
		var on: Vector3 = by.call(-33.5 + q * 1.1, 14.6 - q * 0.9 + r.randfn(0, 0.3))
		if q < 3:
			Kit.limb(tm, [on + Vector3(-1.1, 0.17, 0.2 * q), on + Vector3(0, 0.18, 0), on + Vector3(1.2, 0.17, r.randfn(0, 0.4))], 0.19, 0.18, "timber_old", 5815 + q, 10, 0.05, 0.1)
		else:
			J.beam(tm, on + Vector3(-0.45, 0.17, 0), on + Vector3(0.45, 0.17, r.randfn(0, 0.3)), 0.4, 0.34, "timber", 5815 + q, {"arris": 0.06})
	# the next one: a keel laid and her ribs stood up, shored, under a crane of her own
	tm.push(Transform3D(Basis(Vector3.UP, 0.5), by.call(-35.0, -27.0) + Vector3(0, 5.1, 0)))
	Shipwright.hull(tm, r, Transform3D(), 24.0, 7.4, 4.4, {"skin": "", "lining": "", "n": 14, "strakes": 8, "ribs": 15, "sheer": 1.7, "beam": "timber_fresh", "rail": 0.17, "beams": ["timber_fresh", "timber_fresh", "timber", "timber_fresh"]})
	for q in 6:
		var z := -8.5 + q * 3.4
		for s: float in [-1.0, 1.0]:
			var on := Shipwright.hull_at(z / 12.0, 0.4, s, 24.0, 7.4, 4.4, 1.7)
			J.beam(tm, Vector3(on.x + s * r.randf_range(2.0, 3.1), -5.4, z + r.randfn(0, 0.4)), on, r.randf_range(0.18, 0.28), r.randf_range(0.18, 0.28), "timber_old" if r.randf() < 0.7 else "timber", 5830 + q * 2 + int(s), {"arris": 0.04})
		Stones.block(tm, Vector3(0, -4.85, z), Vector3(1.3, 0.9, 0.9), "ancient_cut", Vector3(0, q * 3.0, 0), 4, 0.08)
		tm.add_shape(TownMesh.box_shape(Vector3(4.6, 4.6, 0.5)), Transform3D(Basis(), Vector3(0, -2.6, z)), "timber")
	for q in 2:      # her first two planks a side
		for s: float in [-1.0, 1.0]:
			for n in 8:
				J.beam(tm, Shipwright.hull_at(-0.84 + n * 0.21, 0.78 - q * 0.12, s, 24.0, 7.6, 4.5, 1.7), Shipwright.hull_at(-0.63 + n * 0.21, 0.78 - q * 0.12, s, 24.0, 7.6, 4.5, 1.7), 0.5, 0.08, "timber_fresh", 5845 + n, {"arris": 0.012})
	var peak := Vector3(1.0, 8.5, 3.0)
	for q: Vector3 in [Vector3(8.0, -5.4, -1.0), Vector3(8.0, -5.4, 7.0), Vector3(-7.4, -5.4, 3.0)]:
		Kit.limb(tm, [q, q.lerp(peak, 0.5), peak], 0.24, 0.15, "timber_old", 5860 + int(q.z), 10, 0.07, 0.2)
	Kit.rope(tm, peak, peak - Vector3(0, 6.6, 0), 0.0, 0.035)
	J.beam(tm, peak + Vector3(-1.6, -6.8, 0), peak + Vector3(1.8, -6.7, 0.2), 0.36, 0.3, "timber", 5866, {"arris": 0.05})
	tm.pop()
	for q: Vector2 in [Vector2(-46.0, 5.0), Vector2(-16.0, 24.0)]:      # work going on: horses with planks over them, a barrel, a fire with a pitch pot
		tm.push(Transform3D(Basis(Vector3.UP, q.x), by.call(q.x, q.y)))
		Things.horses(tm, Vector3(), 0.0, 5870 + int(q.x))
		F.barrel(tm, Vector3(2.1, 0, 0.6))
		F.crate(tm, Vector3(2.4, 0, -0.7), 0.8, 20.0)
		TownProps.campfire(tm, Vector3(-3.4, 0, 0.4))
		tm.pop()
	var post: Vector3 = by.call(-27.0, 21.5)
	Kit.limb(tm, [post - Vector3(0, 0.4, 0), post + Vector3(0, 0.7, 0), post + Vector3(0.05, 1.35, 0)], 0.24, 0.2, "timber_old", 5822, 12, 0.05, 0.2)
	for q in 4:
		W._hoop(tm, post + Vector3(0, 0.75 + q * 0.08, 0), 0.27, 0.045, "rope", 16)
	var line: Array = []
	for q in 15:
		var p: Vector3 = by.call(lerpf(-27.0, -15.5, q / 14.0), 21.5 - 13.0 * pow(q / 14.0, 1.5) + 0.7 * sin(q * 1.1))
		line.append(p + Vector3(0, 0.9 if q == 0 else 0.06, 0))
	tm.tube(line, line.map(func(_p: Vector3) -> float: return 0.055), "rope", 7)
	W.rope_coil(tm, by.call(-28.2, 20.4), 0.42, 5)
	# where Marit lives, and what a yard gathers round itself (roadside: +x)
	Camps._wagon(tm, Vector3(17.5, 0, -19.0), 200.0, "timber", "cloth_rust", 5760, true)
	Camps._patch_awning(tm, Vector3(16.0, 0, -13.0), J.dice(5761))
	TownProps.campfire(tm, Vector3(12.5, 0, -17.5))
	F.bench(tm, Vector3(10.6, 0, -18.8), 60.0, 1.8)
	Yard._cart(tm, Vector3(19.5, 0, -2.0), 25.0, J.dice(5762))
	Things.casks(tm, Vector3(19.7, 0, -5.6), [[0.0, 0.0], [0.93, 0.28], [0.35, -0.92], [-1.3, -0.5, 1]])
	Things.crates(tm, Vector3(18.6, 0, 9.6), [[0.0, 0.0, 0.0, 1.0, 6.0], [1.2, 0.0, 0.25, 0.85, -17.0], [0.12, 1.0, 0.05, 0.7, 31.0], [0.4, 0.0, 1.35, 0.72, 48.0]])
	for k in 3:      # new ribs, shaped and stood ready, one against the other
		var z := 1.2 + k * 0.42 + r.randfn(0, 0.05)
		var tall := r.randf_range(0.88, 1.08)
		J.sweep(tm, Kit.curve([Vector3(20.5, 0.12, z), Vector3(22.6, 0.75, z), Vector3(20.5 + 3.1 * tall, 2.6 * tall, z + 0.1), Vector3(20.5 + 2.9 * tall, 4.4 * tall, z + 0.25)], 5), r.randf_range(0.22, 0.28), r.randf_range(0.26, 0.32), "timber_fresh", 5770 + k, {"arris": 0.03})
	Things.drying_line(tm, 5790)
	Things.casks(tm, Vector3(8.6, 0, 13.4), [[0.0, 0.0], [0.95, -0.2], [0.5, 0.82], [2.3, 0.5], [-1.5, 0.6, 1]])
	Things.crates(tm, Vector3(-10.6, 0, -15.4), [[0.0, 0.0, 0.0, 0.95, 12.0], [0.15, 0.0, 1.3, 0.8, -9.0], [-0.05, 0.95, 0.1, 0.62, 40.0], [-1.25, 0.0, 0.5, 0.7, 63.0]])
	W.rope_coil(tm, Vector3(-9.6, 0, -8.0), 0.5, 8)
	W.rope_coil(tm, Vector3(-9.0, 0, -10.3), 0.42, 6)
	tm.weather(false)
	tm.pop()


static func finish_shipyard(root: Node3D, reach: Reach) -> void:
	var yard := ReachPlaces.at("shipyard")
	for mi: GeometryInstance3D in root.find_children("*", "MeshInstance3D", true, false):      # mud and moss from here up
		mi.set_instance_shader_parameter("ground_y", ReachShape.ground(yard.x, yard.y))
	Things.hang(root, Transform3D(Basis(Vector3.UP, PI * 0.5), Kit.on(ReachShape.ground, yard.x, yard.y)), 5795)
	for q: Vector2 in [Vector2(-46.0, 5.0), Vector2(9.6, 14.5)]:
		var on := ReachPlaces.at("shipyard") + q
		root.add_child(TownFx.smoke(Vector3(on.x, ReachShape.ground(on.x, on.y) + 1.2, on.y)))
	var c := ReachPlaces.at("shipyard")
	var gate := Vector2(c.x - 15.0, ReachShape.road(c.x - 15.0) + 5.0)
	Carving.place(Carving.post(root, Vector3(gate.x, ReachShape.ground(gate.x, gate.y) - 0.05, gate.y), 150.0, "The Last Shipyard", 0.0, true), "The Last Shipyard", Vector3(c.x, 0, c.y))
	for q: Vector2 in [Vector2(-9.6, 14.5), Vector2(0, -8.0), Vector2(14.0, -8.0)]:
		TownFx.light(root, Vector3(c.x + q.x, ReachShape.ground(c.x, c.y) + 2.6, c.y + q.y), Color(1, 0.68, 0.38), 1.5, 13.0)
	for q: Vector3 in [Vector3(-15.0, 5.0, 15.0), Vector3(-14.0, 5.0, -9.0), Vector3(15.0, 5.0, 14.0)]:      # what the bright grass and the Wall throw back at her sides
		var o := OmniLight3D.new()
		o.position = Vector3(c.x + q.x, ReachShape.ground(c.x, c.y) + q.y, c.y + q.z)
		o.light_color = Color(1.0, 0.82, 0.58)
		o.light_energy = 3.0
		o.omni_range = 22.0
		o.light_specular = 0.1
		o.distance_fade_enabled = true
		o.distance_fade_begin = 140.0
		root.add_child(o)


## The ship as far as she has come. Origin amidships at her gunwale, bow to +z.
## 0 keel and ribs, a few strakes left on her; 1 planked; 2 decked, railed, a cabin aft; 3 masts, wings and rigging; 4 her cloud-bag up, lanterns lit.
static func ship(tm: TownMesh, stage: int) -> void:
	var r := J.dice(5800)
	tm.weather()
	var o := {"skin": "", "lining": "", "n": 20, "strakes": 11, "ribs": 19, "sheer": 1.3, "beam": "timber_old", "rail": 0.15,
		"beams": ["timber_old", "timber_old", "timber", "timber_old", "timber_fresh"]}      # Marit puts new ribs in where the old ones went
	if stage >= 1:
		o.merge({"skin": "timber", "lining": "timber_old"}, true)
	Shipwright.hull(tm, J.dice(5801), Transform3D(), SHIP_LONG, SHIP_WIDE, SHIP_DEEP, o)
	var skin := func(t: float, s: float, side: float) -> Vector3: return Shipwright.hull_at(t, s, side, SHIP_LONG, SHIP_WIDE, SHIP_DEEP, 1.3)
	if stage == 0:      # what is left of her planking
		for k in 26:
			var side := -1.0 if k % 2 else 1.0
			var t0 := r.randf_range(-0.85, 0.55)
			var s0 := r.randf_range(0.12, 0.9)
			var t1 := t0 + r.randf_range(0.15, 0.36)
			var prev: Vector3 = skin.call(t0, s0, side)
			for q in 4:
				var next: Vector3 = skin.call(lerpf(t0, t1, (q + 1) / 4.0), s0, side)
				J.beam(tm, prev + Vector3(side * 0.12, 0, 0), next + Vector3(side * 0.12, 0, 0), 0.08, 0.34 + 0.05 * (k % 4), ["timber_old", "timber_old", "timber"][k % 3], 5810 + k, {"arris": 0.015})
				prev = next
	# her solid side, whatever stage
	for k in 8:
		var t := -0.88 + k * 0.25
		var w := absf((skin.call(t, 0.35, 1.0) as Vector3).x)
		tm.add_shape(TownMesh.box_shape(Vector3(w * 2.0, SHIP_DEEP * 0.8, SHIP_LONG * 0.125)), Transform3D(Basis(), Vector3(0, -SHIP_DEEP * 0.52 + absf(t) * 0.4, t * SHIP_LONG * 0.5)), "timber")
	# stem and stern: a heron's neck, looking back to see whether everybody is aboard
	var bow: Vector3 = skin.call(1.0, 0.0, 1.0)
	Kit.limb(tm, [bow + Vector3(0, -1.6, -0.5), bow + Vector3(0, 0.3, 0.7), bow + Vector3(0, 2.4, 1.5), bow + Vector3(0, 4.0, 1.0), bow + Vector3(0, 4.7, 0.1), bow + Vector3(0, 4.45, -0.6)], 0.5, 0.2, "timber_old", 5840, 16, 0.10, 0.3)
	tm.push(Transform3D(Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, -0.25), bow + Vector3(0, 4.45, -0.55)))
	tm.lathe(Vector3.ZERO, [Vector2(0.0, -0.3), Vector2(0.24, -0.2), Vector2(0.34, 0.05), Vector2(0.26, 0.3), Vector2(0.0, 0.42)], 14, "timber_old")
	tm.tube([Vector3(0, 0.05, 0.2), Vector3(0, -0.02, 0.8), Vector3(0, -0.12, 1.5)], [0.17, 0.09, 0.015], "brass", 10)
	tm.tube([Vector3(0, 0.3, -0.05), Vector3(0, 0.55, -0.6), Vector3(0, 0.5, -1.3)], [0.08, 0.05, 0.01], "brass", 7)
	tm.pop()
	var stern: Vector3 = skin.call(-1.0, 0.0, 1.0)
	Kit.limb(tm, [stern + Vector3(0, -1.6, 0.5), stern + Vector3(0, 0.6, -0.8), stern + Vector3(0, 2.6, -1.0), stern + Vector3(0, 4.2, 0.1)], 0.42, 0.12, "timber_old", 5841, 14, 0.1, 0.3)
	if stage < 2:
		return
	const DECK := -0.95
	for k in 34:      # the deck, laid across
		var z := -14.4 + k * 0.87
		var w := absf((skin.call(z / (SHIP_LONG * 0.5), 0.10, 1.0) as Vector3).x) * 0.99
		J.plank(tm, Vector3(0, DECK, z), Vector3(w * 2.0, 0.1, 0.84), "timber", 5850 + k, {"arris": 0.012})
	for k in 6:
		var z := -12.2 + k * 4.9
		var w := absf((skin.call(z / (SHIP_LONG * 0.5), 0.10, 1.0) as Vector3).x)
		tm.add_shape(TownMesh.box_shape(Vector3(w * 2.0, 0.24, 5.0)), Transform3D(Basis(), Vector3(0, DECK - 0.06, z)), "timber")
	for side: float in [-1.0, 1.0]:      # rails
		var last := Vector3.INF
		for k in 21:
			var t := -0.9 + k * 0.09
			var p: Vector3 = skin.call(t, 0.0, side)
			J.beam(tm, p + Vector3(0, -0.1, 0), p + Vector3(0, 0.82, 0), 0.1, 0.1, "timber", 5890 + k)
			if last.is_finite() and not (side < 0.0 and k in [16, 17]):      # (the way aboard, from the scaffold)
				J.beam(tm, last + Vector3(0, 0.85, 0), p + Vector3(0, 0.85, 0), 0.16, 0.12, "timber_old", 5920 + k, {"arris": 0.02})
				tm.add_shape(TownMesh.box_shape(Vector3(0.2, 1.9, 1.6)), Transform3D(Basis(), (last + p) * 0.5 + Vector3(0, 0.0, 0)), "timber")
			last = p
	# the cabin aft: a bowed roof, a door, two windows with light in them
	tm.push_at(Vector3(0, DECK + 0.05, -10.6))
	for s: float in [-1.0, 1.0]:
		for k in 5:
			J.plank(tm, Vector3(s * (2.05 - 0.02 * k), 0.24 + k * 0.46, 0), Vector3(0.12, 0.45, 4.6 - 0.02 * k), "timber", 5940 + k + int(s) * 5, {"arris": 0.015})
		for k in 8:
			J.plank(tm, Vector3(-1.8 + k * 0.51, 1.15, s * 2.28), Vector3(0.48, 2.3 + 0.35 * sin((k + 0.5) / 8.0 * PI), 0.1), "timber", 5950 + k + int(s) * 8, {"arris": 0.015})
		tm.box(Vector3(s * 2.12, 1.35, 0.0), Vector3(0.06, 0.8, 1.1), "window" if stage >= 4 else "ancient_dark", Vector3.ZERO, false)
		J.beam(tm, Vector3(s * 2.16, 0.9, -0.65), Vector3(s * 2.16, 0.9, 0.65), 0.1, 0.12, "timber_old", 5970)
		J.beam(tm, Vector3(s * 2.16, 1.8, -0.65), Vector3(s * 2.16, 1.8, 0.65), 0.1, 0.12, "timber_old", 5971)
	J.sheet(tm, 14, 10, "shingle_moss", Vector3.UP, Vector2(4.8, 5.4), func(u: float, v: float) -> Vector3:
		var a := (u - 0.5) * 2.0
		return Vector3(a * 2.5, 2.95 - a * a * 0.62, (v - 0.5) * 5.4), true)
	tm.box(Vector3(0.0, 0.98, 2.34), Vector3(0.95, 1.95, 0.1), "timber_old", Vector3.ZERO, false)
	W._hoop(tm, Vector3(0.32, 1.0, 2.42), 0.06, 0.02, "brass", 12)
	tm.add_shape(TownMesh.box_shape(Vector3(4.4, 2.8, 4.7)), Transform3D(Basis(), Vector3(0, 1.4, 0)), "timber")
	tm.pop()
	F.barrel(tm, Vector3(1.6, DECK + 0.05, 7.4))
	F.crate(tm, Vector3(-1.4, DECK + 0.05, 6.6), 0.8, 20.0)
	W.rope_coil(tm, Vector3(0.2, DECK + 0.06, 9.6), 0.4, 6)
	if stage < 3:
		return
	for z: float in [-4.0, 5.6]:      # masts that hold her to the bag, not to the wind
		Kit.limb(tm, [Vector3(0, -4.0, z), Vector3(0, 3.0, z), Vector3(0, 8.4, z)], 0.3, 0.2, "timber", 6000 + int(z), 14, 0.04, 0.1)
		tm.add_shape(TownMesh.cyl_shape(0.3, 4.0), Transform3D(Basis(), Vector3(0, 1.0, z)), "timber")
		J.beam(tm, Vector3(-3.2, 6.6, z), Vector3(3.2, 6.6, z), 0.2, 0.2, "timber", 6010 + int(z), {"arris": 0.05})
		for s: float in [-1.0, 1.0]:
			var on: Vector3 = skin.call(z / (SHIP_LONG * 0.5), 0.0, s)
			for q in 3:
				Kit.rope(tm, on + Vector3(0, 0.8, (q - 1) * 1.2), Vector3(s * 0.2, 7.6, z), 0.0, 0.03)
			for q in 6:
				var a := on + Vector3(0, 0.8, -1.2)
				var b := on + Vector3(0, 0.8, 1.2)
				var up := Vector3(s * 0.2, 7.6, z)
				var t := 0.12 + q * 0.12
				tm.tube([a.lerp(up, t), b.lerp(up, t)], [0.015, 0.015], "rope", 4)
	for s: float in [-1.0, 1.0]:      # wings to steer by: five long fingers of ash, cloth between them
		var root: Vector3 = skin.call(-0.18, 0.12, s)
		var tips: Array = []
		for k in 6:
			var a := -0.5 + k * 0.30
			var tip := root + Vector3(s * (8.4 * cos(a * 0.8) + 0.3), 1.2 + 1.8 * cos(a), -8.0 * sin(a) - 0.6 * k + 1.0)
			tips.append(tip)
			Kit.limb(tm, [root + Vector3(0, 0, 0.8 - k * 0.3), root.lerp(tip, 0.5) + Vector3(0, 0.7, 0), tip], 0.15, 0.04, "timber_old", 6030 + k + int(s) * 7, 9, 0.08, 0.2)
		for k in 5:
			var a0: Vector3 = root + Vector3(0, 0, 0.8 - k * 0.3)
			var a1: Vector3 = root + Vector3(0, 0, 0.5 - k * 0.3)
			var b0: Vector3 = tips[k]
			var b1: Vector3 = tips[k + 1]
			J.cloth(tm, 6, 12, ["cloth_rust", "cloth_oat", "cloth_rust", "cloth_oat", "cloth_wine"][k], 0, Vector2(3.0, 8.0), func(u: float, v: float) -> Vector3:
				var m0 := a0.lerp(b0, v) + Vector3(0, 0.7 * sin(v * PI), 0)
				var m1 := a1.lerp(b1, v) + Vector3(0, 0.7 * sin(v * PI), 0)
				return m0.lerp(m1, u) + Vector3(0, -0.45 * sin(u * PI) * v, 0) - (root.direction_to(b0.lerp(b1, 0.5))) * 0.9 * sin(u * PI) * v, "b")
	if stage < 4:
		return
	bag(tm, Vector3(0, 13.2, 0.6))
	for s: float in [-1.0, 1.0]:
		for k in 7:
			var t := -0.78 + k * 0.26
			Kit.rope(tm, (skin.call(t, 0.0, s) as Vector3) + Vector3(0, 0.8, 0), Vector3(s * 3.9 * sqrt(1.0 - t * t * 0.75), 11.4, t * 17.0 + 0.6), 0.15, 0.035)
	for k in 6:
		F.lantern(tm, Vector3(-2.2 if k % 2 else 2.2, 1.5, -6.0 + k * 3.2), "lantern", 1.1)
	tm.push_at(Vector3(0, 6.4, 0.8))      # the fire that fills her
	J.turned(tm, Vector3(0, 0, 0), [Vector2(0.0, 0.0), Vector2(0.5, 0.05), Vector2(0.85, 0.5), Vector2(0.95, 0.9), Vector2(0.86, 0.88), Vector2(0.0, 0.5)], 24, "brass")
	tm.flame(Vector3(0, 0.55, 0), 0.8, 1.5)
	tm.pop()


## The cloud-bag: twelve gores of old sails, sewn by whoever had a needle.
static func bag(tm: TownMesh, c: Vector3) -> void:
	const LONG := 19.0
	const FAT := 5.4
	var at := func(a: float, t: float) -> Vector3:      # t -1..1 along
		var rad := FAT * pow(maxf(1.0 - pow(absf(t), 2.4), 0.0), 0.62) * (1.0 - 0.14 * t)
		var rib := 1.0 - 0.045 * pow(absf(sin(a * 6.0)), 6.0)
		return c + Vector3(cos(a) * rad * rib * 1.02, sin(a) * rad * rib * 0.9 + 0.8 * t * t, t * LONG)
	for g in 12:
		var a0 := TAU * (g + 0.25) / 12.0
		for part in 4:
			var t0 := -1.0 + part * 0.5
			var dye: String = ["cloth_cream", "cloth_oat", "cloth_rust", "cloth_oat", "cloth_cream", "cloth_slate", "cloth_oat"][(g * 5 + part * 3) % 7]
			J.cloth(tm, 5, 9, dye, 1 if (g + part) % 5 == 0 else 0, Vector2(2.8, 9.6), func(u: float, v: float) -> Vector3:
				return at.call(a0 + u * TAU / 12.0, t0 + v * 0.5), "")
	for k in 7:
		var t := -0.78 + k * 0.26
		var ring: Array = []
		for q in 25:
			ring.append((at.call(TAU * q / 24.0, t) as Vector3 - c) * Vector3(1.012, 1.012, 1.0) + c)
		tm.tube(ring, W._radii(25, 0.05, 0.05), "rope", 5)
	for s: float in [-1.0, 1.0]:      # a tail to keep her straight
		J.cloth(tm, 5, 6, "cloth_rust", 0, Vector2(3.0, 5.0), func(u: float, v: float) -> Vector3:
			return c + Vector3(s * (0.4 + v * 5.0), 0.8 + 0.6 * sin(v * 2.0), -LONG * 0.82 - u * (3.4 - v * 1.2) - v * 1.4), "rb")
	J.cloth(tm, 5, 6, "cloth_rust", 0, Vector2(3.0, 5.0), func(u: float, v: float) -> Vector3:
		return c + Vector3(0.0, 1.0 + v * 5.4, -LONG * 0.82 - u * (3.4 - v * 1.2) - v * 1.4), "rb")


## The plank from the scaffold to her deck, in her frame; pulled in when she flies.
static func gangplank(tm: TownMesh) -> void:
	for k in 3:
		J.beam(tm, Vector3(-5.3, -0.2, 8.75 + k * 0.42), Vector3(-2.6, -0.86, 8.75 + k * 0.42), 0.4, 0.07, "timber", 6080 + k, {"arris": 0.012})
	var a := Vector3(-5.4, -0.2, 9.17)
	var b := Vector3(-2.5, -0.88, 9.17)
	tm.add_shape(TownMesh.box_shape(Vector3(a.distance_to(b), 0.1, 1.3)), Transform3D(Basis(Vector3.BACK, atan2(b.y - a.y, b.x - a.x)), (a + b) * 0.5), "timber")


# ---------------------------------------------------------------- the wagons that run the length of the walk

static func draw_wagon_e0(tm: TownMesh, h: Callable) -> void: West.wagon(tm, h, "wagon_e0", 7000)
static func draw_wagon_e1(tm: TownMesh, h: Callable) -> void: West.wagon(tm, h, "wagon_e1", 7001)
static func draw_wagon_e2(tm: TownMesh, h: Callable) -> void: West.wagon(tm, h, "wagon_e2", 7002)


# ---------------------------------------------------------------- the kite meadow

static func draw_kites(tm: TownMesh, h: Callable) -> void:
	var c := ReachPlaces.at("kites")
	var r := J.dice(6100)
	for k in 7:
		var p := kite_peg(k)
		var at := Kit.on(h, p.x, p.y)
		# a winch: two trestles pegged into the turf, a drum of line between them, a crank each side
		tm.push(Transform3D(Basis(Vector3.UP, k * 0.5 - 1.2), at))
		for s: float in [-1.0, 1.0]:
			for q: float in [-1.0, 1.0]:
				J.beam(tm, Vector3(s * 0.62, -0.2, q * 0.55), Vector3(s * 0.55, 1.12, q * -0.08), 0.13, 0.11, "timber_old", 6110 + k * 8 + int(s * 2 + q), {"arris": 0.02})
			J.beam(tm, Vector3(s * 0.6, 0.12, -0.95), Vector3(s * 0.6, 0.12, 0.95), 0.16, 0.14, "timber_old", 6170 + k * 2 + int(s), {"arris": 0.02})
			tm.tube([Vector3(s * 0.6, 0.98, 0), Vector3(s * 0.86, 0.98, 0), Vector3(s * 0.86, 0.72, 0.22), Vector3(s * 1.12, 0.72, 0.22)], [0.035, 0.035, 0.035, 0.045], "iron_rust", 7)
		tm.tube([Vector3(-0.62, 0.98, 0), Vector3(0.62, 0.98, 0)], [0.11, 0.11], "timber", 12)
		for q in 9:
			tm.push(Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(-0.36 + q * 0.09, 0.98, 0)))
			W._hoop(tm, Vector3.ZERO, 0.17 + 0.02 * (q % 2), 0.05, "rope", 14)
			tm.pop()
		J.beam(tm, Vector3(-0.7, 0.14, 0.85), Vector3(0.7, 0.14, 0.85), 0.14, 0.12, "timber_old", 6190 + k, {"arris": 0.02})
		tm.pop()
		W.rope_coil(tm, at + Vector3(1.2, 0.0, 0.7), 0.3, 6)
		if k % 2 == 0:
			W.basket(tm, at + Vector3(-1.3, 0.0, 0.8), "cloth", r, 1.2)
		for q in 3:      # weights on the feet
			Stones.block(tm, at + Vector3(r.randfn(0, 0.8), 0.12, r.randfn(0, 0.8)), Vector3(0.42, 0.3, 0.36), "boulder", Vector3(0, r.randf() * 180.0, 0), 4, 0.15)
		tm.add_shape(TownMesh.cyl_shape(0.75, 1.1), Transform3D(Basis(), at + Vector3(0, 0.5, 0)), "timber")
	# a tent, a cart of cane and cloth, a fire: people come out here for the day
	Camps._patch_awning(tm, Kit.on(h, c.x + 11.0, c.y + 2.0), J.dice(6101))
	Yard._cart(tm, Kit.on(h, c.x + 14.5, c.y + 7.5), 40.0, J.dice(6102))
	TownProps.campfire(tm, Kit.on(h, c.x + 7.5, c.y + 0.5))
	# a line of kites waiting to be mended, between the winches
	for s: float in [-1.0, 1.0]:
		var p := Kit.on(h, c.x + s * 3.4, c.y + 5.0, -0.3)
		Kit.limb(tm, [p, p + Vector3(0, 1.4, 0), p + Vector3(s * 0.1, 2.7, 0)], 0.09, 0.06, "timber_old", 6195 + int(s), 9, 0.03, 0.2)
	var a0 := Kit.on(h, c.x - 3.4, c.y + 5.0, 2.3)
	var a1 := Kit.on(h, c.x + 3.4, c.y + 5.0, 2.3)
	Kit.rope(tm, a0, a1, 0.35, 0.02)
	for q in 5:
		var on := a0.lerp(a1, (q + 0.7) / 5.4) - Vector3(0, 0.33, 0)
		J.cloth(tm, 4, 8, ["fresh_red", "fresh_gold", "fresh_teal", "fresh_orange", "fresh_crimson"][q], 0, Vector2(0.9, 1.4), func(u: float, v: float) -> Vector3:
			return on + Vector3((u - 0.5) * 0.95 * (1.0 - absf(v - 0.35) * 1.1), -v * 1.35, 0.10 * sin(v * 5.0 + q)), "lrb")
	F.bench(tm, Kit.on(h, c.x - 6.0, c.y + 8.0), 160.0, 2.2)
	F.bench(tm, Kit.on(h, c.x + 7.0, c.y + 6.0), 200.0, 2.2)


static func kite_peg(k: int) -> Vector2:
	return ReachPlaces.at("kites") + Vector2.from_angle(k * 2.39996) * (5.0 + k * 1.9)


static func finish_kites(root: Node3D, reach: Reach) -> void:
	var c := ReachPlaces.at("kites")
	for k in 7:
		var p := kite_peg(k)
		var tm := TownMesh.new()
		var up := Vector3((k - 3) * 5.0, 15.0 + 5.5 * ((k * 2) % 5), -12.0 - 2.5 * (k % 3))
		Kit.rope(tm, Vector3.ZERO, up, 1.6, 0.028, "rope", 14)
		var face := Basis.looking_at(up.normalized(), Vector3.UP)
		tm.push(Transform3D((face * Basis(Vector3.RIGHT, 0.5)).scaled_local(Vector3.ONE * (2.5 + 0.35 * (k % 3))), up))
		_kite(tm, k)
		var dyes := ["fresh_red", "fresh_gold", "fresh_teal", "fresh_cream", "fresh_orange"]
		for s in 2:      # and streamers, three times as long as it is wide
			J.cloth(tm, 2, 26, dyes[(k + s * 2) % 5], 0, Vector2(0.4, 9.0), func(u: float, v: float) -> Vector3:
				return Vector3((s - 0.5) * 0.5 + (u - 0.5) * 0.34 * (1.0 - 0.5 * v) + 0.7 * sin(v * 6.0 + s + k) * v, -1.2 - v * 7.5, 0.5 + 0.6 * sin(v * 9.0 + k + s * 1.3) * v + v * 1.6), "lrb")
		tm.pop()
		var n := Node3D.new()
		n.name = "Kite%d" % k
		n.position = Vector3(p.x, ReachShape.ground(p.x, p.y) + 1.0, p.y)
		root.add_child(n)
		tm.commit(n, "Kite", false)
		sunlit(n)
		reach.sway(n, 0.07 + 0.02 * (k % 3), 0.35 + 0.06 * k)
	var s := Vector2(c.x - 13.0, ReachShape.road(c.x - 13.0) + 4.5)
	Carving.place(Carving.post(root, Vector3(s.x, ReachShape.ground(s.x, s.y) - 0.05, s.y), 160.0, "Kite Meadow", 0.0, true), "Kite Meadow", Vector3(c.x, 0, c.y))


## Thin new cloth in the wind: the sun comes through it, and no weather has bleached it yet.
static var _sunlit: ShaderMaterial
static func sunlit(n: Node) -> void:
	if _sunlit == null:
		_sunlit = (TownMats.get_mat("canvas") as ShaderMaterial).duplicate()
		_sunlit.set_shader_parameter("fresh", 1.0)
		_sunlit.set_shader_parameter("translucency", 2.0)
		_sunlit.set_shader_parameter("translucency_color", Color(1.0, 0.95, 0.85))
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			if mi.get_active_material(i) == TownMats.get_mat("canvas"):
				mi.set_surface_override_material(i, _sunlit)


static func _kite(tm: TownMesh, k: int) -> void:
	var a: String = ["fresh_cream", "fresh_gold", "fresh_orange", "fresh_red", "fresh_cream", "fresh_gold", "fresh_orange"][k]
	var b: String = ["fresh_red", "fresh_red", "fresh_teal", "fresh_gold", "fresh_orange", "fresh_crimson", "fresh_cream"][k]
	match k % 3:
		0:      # a bird
			for s: float in [-1.0, 1.0]:
				J.cloth(tm, 8, 4, a, 0, Vector2(3.0, 1.4), func(u: float, v: float) -> Vector3:
					return Vector3(s * u * 3.0, 0.5 * sin(u * 2.6) + (0.55 - v) * 1.5 * (1.0 - u * 0.72) + 0.1, 0.35 * sin(u * PI) * v - u * u * 0.5), "b")
			J.cloth(tm, 3, 10, b, 1, Vector2(0.6, 3.4), func(u: float, v: float) -> Vector3:
				return Vector3((u - 0.5) * (0.35 + v * 1.2), -0.6 - v * 3.2, 0.3 * sin(v * 7.0) * v), "lrb")
		1:      # a lozenge with a long tail
			for s: float in [-1.0, 1.0]:
				J.cloth(tm, 5, 8, a if s > 0.0 else b, 0, Vector2(1.2, 3.0), func(u: float, v: float) -> Vector3:
					var w := 1.25 * (v / 0.35 if v < 0.35 else (1.0 - v) / 0.65)
					return Vector3(s * u * w, 1.2 - v * 3.0, 0.22 * sin(u * PI) + u * 0.2), "r")
			for q in 9:
				tm.tube([Vector3(0.35 * sin(q * 0.7), -1.8 - q * 0.55, 0.1 * q), Vector3(0.35 * sin(q * 0.7 + 0.7), -2.35 - q * 0.55, 0.1 * q + 0.1)], [0.01, 0.01], "rope", 4)
				var on := Vector3(0.35 * sin(q * 0.7), -1.8 - q * 0.55, 0.1 * q)
				J.cloth(tm, 2, 1, b, 0, Vector2(0.5, 0.16), func(u: float, v: float) -> Vector3: return on + Vector3((u - 0.5) * 0.55, (v - 0.5) * 0.18 * (0.3 + 2.0 * absf(u - 0.5)), 0), "lrtb")
		2:      # a fish that swallows the wind
			J.cloth(tm, 12, 10, a, 1, Vector2(2.6, 4.0), func(u: float, v: float) -> Vector3:
				var g := TAU * u
				var rad := 0.62 * (1.0 - 0.72 * v) + 0.12 * sin(v * PI)
				return Vector3(cos(g) * rad, sin(g) * rad + 0.25 * sin(v * 5.0), v * 3.6 - 1.2), "b")
			J.cloth(tm, 4, 4, b, 0, Vector2(1.6, 1.2), func(u: float, v: float) -> Vector3:
				return Vector3(0.05 * sin(v * 8.0), (u - 0.5) * (0.4 + v * 1.7) - 0.24, 2.4 + v * 1.2), "lrb")


# ---------------------------------------------------------------- the orchard of wrecks

static func _wreck(tm: TownMesh, h: Callable, name: String, lean: float, turn: float, seed_value: int) -> void:
	var c := ReachPlaces.at(name)
	var r := J.dice(seed_value)
	var y := float(h.call(c.x, c.y))
	# she lies as she came down: her bow and her shoulders whole, high out of the grass, and aft of the tear only ribs
	var at := Transform3D(Basis(Vector3.UP, turn) * Basis(Vector3.BACK, lean) * Basis(Vector3.RIGHT, -0.11), Vector3(c.x, y + 2.9, c.y))
	const LONG := 28.0
	const WIDE := 8.2
	const DEEP := 4.9
	const SHEER := 2.3
	Shipwright.hull(tm, r, at, LONG, WIDE, DEEP, {"skin": "timber_old", "lining": "timber_old", "n": 16, "strakes": 9, "ribs": 17, "sheer": SHEER, "beam": "timber_old", "rail": 0.16, "torn": -0.02})
	tm.push(at)
	var bow := Shipwright.hull_at(1.0, 0.0, 1.0, LONG, WIDE, DEEP, SHEER)
	bow.x = 0.0      # her stem: a swan's neck, its head long gone for firewood
	Kit.limb(tm, [bow + Vector3(0, -2.4, -1.0), bow + Vector3(0, -0.4, 0.2), bow + Vector3(0, 1.4, 1.1), bow + Vector3(0, 2.9, 1.0), bow + Vector3(0, 3.8, 0.2)], 0.42, 0.2, "timber_old", seed_value + 1, 14, 0.09, 0.3)
	for k in 9:      # what is left of her deck, broken off over nothing
		var z := 1.2 + k * 1.05
		var half := absf(Shipwright.hull_at(z / (LONG * 0.5), 0.08, 1.0, LONG, WIDE, DEEP, SHEER).x)
		J.plank(tm, Vector3(r.randfn(0, 0.1), -0.55 + 0.012 * z * z, z), Vector3(half * 1.95, 0.12, 0.98), "timber", seed_value + 40 + k, {"arris": 0.02})
	for k in 70:      # the orchard is taking her: ivy up her side from the grass, in tongues
		var s := -1.0 if k % 2 else 1.0
		var t := 0.04 + 0.86 * fposmod((k / 14) * 0.618 + 0.13, 1.0) + r.randfn(0, 0.022)
		var v := 0.86
		var top := clampf(0.10 + 0.13 * (k / 14 % 3) + absf(r.randfn(0, 0.2)), 0.05, 0.8)
		while v > top:
			v -= r.randf_range(0.010, 0.022)
			t += r.randfn(0, 0.0035)
			var on := Shipwright.hull_at(clampf(t, -0.05, 0.96), v, s, LONG, WIDE, DEEP, SHEER)
			for n in 4:
				var m := on + Vector3(s * r.randf_range(0.04, 0.14), r.randfn(0, 0.08), r.randfn(0, 0.20))
				var w := r.randf_range(0.05, 0.11)
				var dye := "ivy_old" if (n + k) % 5 else "ivy"
				var out := Vector3(s * 0.08, 0, 0)
				tm.tri(m - Vector3(0, 0, w), m + Vector3(0, w * 0.9, 0) + out, m + Vector3(0, 0, w), dye, [], [])
				tm.tri(m - Vector3(0, 0, w), m + Vector3(0, 0, w), m - Vector3(0, w * 1.3, 0) + out, dye, [], [])
	for k in 12:      # torn planks, sprung out from her side
		var s := -1.0 if k % 2 else 1.0
		var on := Shipwright.hull_at(-0.02 - 0.03 * (k % 3), 0.12 + 0.13 * (k / 2), s, LONG, WIDE, DEEP, SHEER)
		var off := on + Vector3(s * r.randf_range(0.2, 1.3), r.randf_range(-0.7, 0.3), -r.randf_range(1.6, 3.8))
		J.beam(tm, on + Vector3(0, 0, 1.6), off, 0.46, 0.08, "timber" if k % 3 == 0 else "timber_old", seed_value + 60 + k, {"arris": 0.012})
	Kit.limb(tm, [Vector3(0, -4.0, 4.6), Vector3(0.2, 1.5, 4.4), Vector3(0.7, 5.6, 4.0)], 0.34, 0.24, "timber_old", seed_value + 2, 12, 0.05, 0.2)      # the stump of her mast
	for q in 5:
		tm.tube([Vector3(0.7 + r.randfn(0, 0.12), 5.4, 4.0 + r.randfn(0, 0.12)), Vector3(0.8 + r.randfn(0, 0.25), 6.1 + 0.3 * q, 4.0 + r.randfn(0, 0.2))], [0.09, 0.012], "timber", 5)
	for s: float in [-1.0, 1.0]:
		var hold := Shipwright.hull_at(0.32, 0.0, s, LONG, WIDE, DEEP, SHEER)
		Kit.rope(tm, hold, Vector3(0.7, 5.2, 4.0), 0.5, 0.03)
	for k in 5:
		var t := -0.7 + k * 0.35
		tm.add_shape(TownMesh.box_shape(Vector3(6.6 * (1.0 - 0.35 * absf(t)), 3.6, 5.2)), Transform3D(Basis(), Vector3(0, -2.4, t * LONG * 0.5)), "timber")
	tm.pop()
	# her mast, broken off, lies where it fell, and what is left of the bag is caught on her ribs
	var away := Basis(Vector3.UP, turn) * Vector3(signf(lean) * -9.0, 0, 2.0)
	var butt := Kit.on(h, c.x + away.x, c.y + away.z, 0.3)
	var tip := Kit.on(h, c.x + away.x * 1.15 + 7.0 * cos(turn), c.y + away.z - 9.0, 0.35)
	Kit.limb(tm, [butt, butt.lerp(tip, 0.5), tip], 0.3, 0.16, "timber_old", seed_value + 3, 12, 0.05, 0.2)
	for k in 3:
		var z0 := -11.5 + k * 3.3
		J.cloth(tm, 6, 12, DYES[(k * 2 + seed_value) % DYES.size()], 0, Vector2(2.4, 7.0), func(u: float, v: float) -> Vector3:
			var x := (v - 0.15) * 7.6
			var p := at * Vector3(x, 0.35 - 0.5 * sin(clampf(v * 1.4, 0.0, 1.0) * PI) * (0.4 + 0.6 * sin(u * PI)), z0 + u * 2.5)
			var g := float(h.call(p.x, p.z)) + 0.06
			p.y = maxf(lerpf(p.y, g, smoothstep(3.6, 5.2, absf(x))) + 0.10 * sin(v * 11.0 + u * 3.0), g)
			return p, "lrb")
	for k in 9:      # apple trees where her cargo went into the ground
		var a := k * 2.39996
		var p := Vector2(c.x, c.y) + Vector2.from_angle(a) * (11.0 + k * 1.5)
		if ReachShape.edge(p.x) - p.y < 7.0 or absf(p.y - ReachShape.road(p.x)) < 4.5 or absf(angle_difference((p - Vector2(c.x, c.y)).angle(), PI * 0.5 * signf(ReachShape.road(c.x) - c.y))) < 1.2:      # (none before her on the side one comes from)
			continue
		TownProps.tree(tm, Kit.on(h, p.x, p.y, -0.05), r, "blossom", r.randf_range(0.85, 1.3))
	var by := Vector2(c.x + 0.8, c.y + 15.0 * signf(ReachShape.road(c.x) - c.y))      # an old one beside the path in
	TownProps.tree(tm, Kit.on(h, by.x, by.y, -0.05), r, "blossom", 1.3)
	TownProps.tree(tm, at * Vector3(0.4, -3.9, -7.0), r, "blossom", 1.35)      # and one up through her ribs
	for k in 3600:      # fallen blossom, in drifts where the wind leaves it
		var heap := k % 30
		var p := Vector2(c.x, c.y) + Vector2.from_angle(heap * 2.39996) * (3.5 + heap * 0.72) + Vector2(r.randfn(0, 1.9), r.randfn(0, 1.1))
		var g := Kit.on(h, p.x, p.y, 0.06 + 0.16 * r.randf())
		var e := Vector2.from_angle(r.randf() * TAU) * r.randf_range(0.035, 0.075)
		var f := Vector3(e.x, r.randfn(0, 0.02), e.y)
		var q := Vector3(-e.y, r.randfn(0, 0.02), e.x) * 0.75
		tm.tri(g - f, g + q, g + f, "leaf_blossom", [], [])
		tm.tri(g - f, g + f, g - q, "leaf_blossom", [], [])
	for k in 7:
		var p := Vector2(c.x, c.y) + Vector2.from_angle(r.randf() * TAU) * r.randf_range(5.0, 11.0)
		if k % 2:
			F.crate(tm, Kit.on(h, p.x, p.y, -0.15), 0.8, r.randf() * 90.0)
		else:
			W.basket(tm, Kit.on(h, p.x, p.y), "apples", r, 1.3)
	Kit.rubble(tm, h, c, 11.0, 14, 0.6, seed_value + 5)


static func draw_wreck_a(tm: TownMesh, h: Callable) -> void: _wreck(tm, h, "wreck_a", -0.16, 2.24, 6200)
static func draw_wreck_b(tm: TownMesh, h: Callable) -> void: _wreck(tm, h, "wreck_b", 0.17, -1.3, 6210)


static func finish_wreck_a(root: Node3D, _reach: Reach) -> void:
	var c := ReachPlaces.at("wreck_a")
	var s := Vector2(c.x - 14.0, ReachShape.road(c.x - 14.0) + 4.6)
	Carving.place(Carving.post(root, Vector3(s.x, ReachShape.ground(s.x, s.y) - 0.05, s.y), 160.0, "Wreck Orchard", 0.0, true), "Wreck Orchard", Vector3(c.x, 0, c.y))


# ---------------------------------------------------------------- the cloth mills

const MILL := 2.3

static func _mill(tm: TownMesh, h: Callable, k: int) -> void:
	var c := ReachPlaces.at(["mill_a", "mill_b", "mill_c"][k])
	Towers._in(tm, h, c, mill_turn(k))
	tm.add_shape(TownMesh.cyl_shape(2.7 * MILL, 5.4), Transform3D(Basis(), Vector3(0, 2.3, 0)), "stone")
	tm.push(Transform3D(Basis.from_scale(Vector3.ONE * MILL), Vector3.ZERO))
	Towers._drum(tm, -0.4, 3.2, 2.7, 2.4, 22, "stone_cut", 6300 + k, 0.24, 2.2)
	for q in 8:
		var a := TAU * (q + 0.5) / 8.0
		J.beam(tm, Vector3(cos(a) * 2.25, 3.0, sin(a) * 2.25), Vector3(cos(a) * 1.5, 8.6, sin(a) * 1.5), 0.24, 0.24, "timber_old", 6310 + q, {"arris": 0.04})
	for q in 8:      # boarded in, a gap here and there
		var a := TAU * q / 8.0
		var out := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-sin(a), 0, cos(a))
		for b in 5:
			var x := (b - 2) * 0.33
			J.beam(tm, out * 2.1 + side * x * 1.05 + Vector3(0, 3.05, 0), out * 1.42 + side * x * 0.7 + Vector3(0, 8.6 - (0.7 if (q * 5 + b + k) % 11 == 0 else 0.0), 0), 0.33, 0.06, "timber", 6330 + q * 5 + b, {"arris": 0.012})
	tm.cone_roof(Vector3(0, 8.5, 0), 2.35, 2.5, "shingle_moss", 16, Vector3(0.1, 0, 0.1), 0.3)
	tm.tube([Vector3(0, 7.6, 0), Vector3(0, 7.75, 3.0)], [0.22, 0.2], "timber_old", 10)
	tm.pop()
	# a gallery round her shoulders, where the miller walks to turn the cloth in; a door and lit windows to size her by
	for q in 28:
		var a := TAU * (q + 0.5) / 28.0
		var d := Vector3(cos(a), 0, sin(a))
		J.beam(tm, d * 5.2 + Vector3(0, 6.95, 0), d * 7.7 + Vector3(0, 6.95, 0), 1.45, 0.1, "timber_old" if q % 3 else "timber", 6600 + q, {"arris": 0.02})
		if q % 2:
			continue
		J.beam(tm, d * 5.6 + Vector3(0, 5.0, 0), d * 7.4 + Vector3(0, 6.85, 0), 0.2, 0.2, "timber_old", 6640 + q, {"arris": 0.03})
		J.beam(tm, d * 7.55 + Vector3(0, 6.9, 0), d * 7.6 + Vector3(0, 8.1, 0), 0.14, 0.14, "timber_old", 6670 + q, {"arris": 0.02})
		var a2 := TAU * (q + 2.5) / 28.0
		for y: float in [7.5, 8.05]:
			J.beam(tm, d * 7.6 + Vector3(0, y, 0), Vector3(cos(a2), 0, sin(a2)) * 7.6 + Vector3(0, y, 0), 0.1, 0.12, "timber_old", 6700 + q + int(y), {"arris": 0.015})
	tm.push(Transform3D(Basis(), Vector3(0, 0.0, 6.0)))
	for s: float in [-1.0, 1.0]:
		Stones.block(tm, Vector3(s * 0.95, 1.2, 0.1), Vector3(0.5, 2.6, 0.7), "stone_warm_cut", Vector3.ZERO, 6, 0.08)
	Stones.block(tm, Vector3(0, 2.7, 0.1), Vector3(2.7, 0.55, 0.8), "stone_warm_cut", Vector3.ZERO, 6, 0.08)
	for q in 5:
		J.beam(tm, Vector3(-0.56 + q * 0.28, -0.05, 0.2), Vector3(-0.56 + q * 0.28, 2.45, 0.16), 0.27, 0.09, "timber", 6740 + q, {"arris": 0.012})
	tm.pop()
	for q in 3:
		var a: float = [0.6, 2.5, 4.3][q]
		tm.push(Transform3D(Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, -0.13), Basis(Vector3.UP, a) * Vector3(0, 11.0 + 2.4 * (q % 2), 4.55 - 0.3 * (q % 2))))
		tm.box(Vector3.ZERO, Vector3(0.8, 1.3, 0.16), "window", Vector3.ZERO, false)
		for s: float in [-1.0, 1.0]:
			J.beam(tm, Vector3(s * 0.48, -0.75, 0.06), Vector3(s * 0.48, 0.75, 0.06), 0.18, 0.2, "timber_old", 6750 + q, {"arris": 0.02})
			J.beam(tm, Vector3(-0.6, s * 0.72, 0.08), Vector3(0.6, s * 0.72, 0.08), 0.18, 0.22, "timber_old", 6756 + q, {"arris": 0.02})
		J.beam(tm, Vector3(0, -0.7, 0.1), Vector3(0, 0.7, 0.1), 0.07, 0.07, "timber_old", 6760 + q)
		tm.pop()
	F.barrel(tm, Vector3(3.4, 0.0, 6.6))
	W.sack(tm, Vector3(-2.4, 0, 6.8), 20.0)
	tm.pop()


## What the mills grind: a strip of rye beside each, sheaves stood up where it is cut, a fence against the deer.
static func _field(tm: TownMesh, h: Callable, k: int) -> void:
	var c := ReachPlaces.at(["mill_a", "mill_b", "mill_c"][k])
	var r := J.dice(6440 + k)
	var mid := c + Vector2(-25.0, -14.0 * signf(float(ReachPlaces.SPOTS[["mill_a", "mill_b", "mill_c"][k]][1])))      # beside the way up
	var half := Vector2(11.0, 8.0)
	for row in 26:
		for i in 34:
			var p := mid + Vector2((row / 25.0 - 0.5) * 2.0 * half.x + r.randfn(0, 0.05), (i / 33.0 - 0.5) * 2.0 * half.y + r.randfn(0, 0.1))
			if row < 9 + 2 * sin(i * 0.4):
				continue
			var at := Kit.on(h, p.x, p.y)
			var tall := r.randf_range(0.85, 1.25)
			for s in 2:      # a tuft: two crossed leaves of stalks, heavy at the head
				var d := Vector3(cos(r.randf() * PI), 0, sin(r.randf() * PI)) * 0.2
				var lean := Vector3(0.10, 0, 0.16) + Vector3(r.randfn(0, 0.05), 0, r.randfn(0, 0.05))
				tm.tube([at + d * 0.4, at + d * 0.8 + Vector3(0, tall * 0.7, 0) + lean * 0.4, at + d + Vector3(0, tall, 0) + lean, at + d + Vector3(0, tall * 1.02, 0) + lean * 1.9], [0.012, 0.012, 0.045, 0.008], "straw", 4)
	for q in 7:      # sheaves
		var p := mid + Vector2(-half.x + 0.8 + (q % 3) * 2.2, -half.y + 1.6 + q * 2.1)
		var at := Kit.on(h, p.x, p.y)
		for b in 5:
			var d := Vector3(cos(TAU * b / 5.0), 0, sin(TAU * b / 5.0))
			tm.tube([at + d * 0.42, at + d * 0.12 + Vector3(0, 0.75, 0), at + d * 0.34 + Vector3(0, 1.35, 0)], [0.17, 0.10, 0.20], "straw", 8)
	var o := half + Vector2(1.4, 1.4)
	Street.fence(tm, [mid + Vector2(-o.x, -o.y), mid + Vector2(o.x, -o.y), mid + Vector2(o.x, o.y), mid + Vector2(-o.x, o.y), mid + Vector2(-o.x, 2.0)], h, true)
	var cart := mid + Vector2(-o.x - 3.2, 5.0)
	Yard._cart(tm, Kit.on(h, cart.x, cart.y), 60.0 + 40.0 * k, r)
	for q in 5:
		W.sack(tm, Kit.on(h, c.x + 7.2 + 0.5 * (q % 3), c.y - 1.0 + 0.6 * (q / 3)), q * 50.0)


static func mill_turn(k: int) -> float:
	return [12.0, 18.0, 5.0][k]      # they all look down the wind, over the cliff


static func draw_mill_a(tm: TownMesh, h: Callable) -> void:
	_mill(tm, h, 0)
	_field(tm, h, 0)
static func draw_mill_b(tm: TownMesh, h: Callable) -> void:
	_mill(tm, h, 1)
	_field(tm, h, 1)
static func draw_mill_c(tm: TownMesh, h: Callable) -> void:
	_mill(tm, h, 2)
	_field(tm, h, 2)


static func _sails(root: Node3D, reach: Reach, k: int) -> void:
	var c := ReachPlaces.at(["mill_a", "mill_b", "mill_c"][k])
	var tm := TownMesh.new()
	tm.tube([Vector3(0, 0, -0.3), Vector3(0, 0, 0.6)], [0.42, 0.3], "timber_old", 12)
	for q in 8:
		var a := TAU * q / 8.0
		var d := Vector3(cos(a), sin(a), 0)
		var n := Vector3(cos(a + TAU / 8.0), sin(a + TAU / 8.0), 0)
		J.beam(tm, d * 0.2, d * 5.6, 0.12, 0.12, "timber_old", 6400 + q, {"arris": 0.03})
		Kit.rope(tm, d * 5.5, n * 5.5, 0.0, 0.02)
		J.cloth(tm, 5, 8, [["fresh_red", "fresh_cream"], ["fresh_crimson", "fresh_cream"], ["fresh_gold", "fresh_cream"]][k][q % 2], 0, Vector2(2.0, 4.6), func(u: float, v: float) -> Vector3:
			return d * lerpf(1.0, 5.4, v) + (n * 5.0 * v * 0.42 + d * 0.0) * u * 0.9 - d * u * v * 1.0 + Vector3(0, 0, 0.55 * sin(u * PI * 0.8) * v + 0.06), "rb")
	Kit.limb(tm, [Vector3(0, 0, 0.5), Vector3(0, 0, 0.9), Vector3(0, 0, 1.6)], 0.2, 0.05, "timber_old", 6420, 9, 0.05, 0.0)
	for q in 8:
		var a := TAU * q / 8.0
		Kit.rope(tm, Vector3(0, 0, 1.55), Vector3(cos(a), sin(a), 0) * 4.6, 0.0, 0.015)
	var hub := Node3D.new()
	hub.name = "Sails"
	hub.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(mill_turn(k))), Vector3(c.x, ReachShape.ground(c.x, c.y) + 7.75 * MILL, c.y)) * Transform3D(Basis.from_scale(Vector3.ONE * MILL), Vector3(0, 0, 3.0 * MILL))
	root.add_child(hub)
	tm.commit(hub, "Rotor")
	sunlit(hub)
	reach.anim.spin(hub, Vector3(0, 0, -0.35 - 0.05 * k))


static func finish_mill_a(root: Node3D, reach: Reach) -> void:
	_sails(root, reach, 0)
	var c := ReachPlaces.at("mill_a")
	var s := Vector2(c.x - 14.0, ReachShape.road(c.x - 14.0) + 4.6)
	Carving.place(Carving.post(root, Vector3(s.x, ReachShape.ground(s.x, s.y) - 0.05, s.y), 160.0, "The Cloth Mills", 0.0, true), "The Cloth Mills", Vector3(c.x + 75.0, 0, c.y))
static func finish_mill_b(root: Node3D, reach: Reach) -> void: _sails(root, reach, 1)
static func finish_mill_c(root: Node3D, reach: Reach) -> void: _sails(root, reach, 2)


# ---------------------------------------------------------------- the beacon

## How far out the face of the tower's stones lies at a height over its foot (as Towers._drum lays them).
static func beacon_face(y: float) -> float:
	return lerpf(3.5, 2.4, pow(clampf((y + 0.6) / 14.1, 0.0, 1.0), 0.8)) + 0.03


## Stands at the tower's face, y up along it, z out of it. a = PI / 2 is the door's side, 0 the brink's, PI the Wall's.
static func _on_face(a: float, y: float, out := 0.0) -> Transform3D:
	var rad := beacon_face(y) + out
	return Transform3D(Basis(Vector3.UP, PI * 0.5 - a), Vector3(cos(a) * rad, y, sin(a) * rad))


static func _ring(tm: TownMesh, c: Vector3, rad: float, thick: float, flat: bool, sides := 20) -> void:
	var pts := []
	for k in sides + 1:
		var a := TAU * k / sides
		pts.append(c + (Vector3(cos(a), 0, sin(a)) if flat else Vector3(cos(a), sin(a), 0)) * rad)
	tm.tube(pts, W._radii(sides + 1, thick, thick), "iron_rust", 8)


static func draw_beacon(tm: TownMesh, h: Callable) -> void:
	var c := ReachPlaces.at("beacon")
	tm.weather()
	West.hut(tm, h, c + ReachPlaces.SHELTER, 8.0, false)
	var low := Towers._in(tm, h, c, -90.0)
	var r := J.dice(6501)
	Towers._drum(tm, -0.6, 13.5, 3.5, 2.4, 26, "ancient_cut", 6500, 0.0, 0.0, [], 4)
	tm.add_shape(TownMesh.cyl_shape(3.4, 14.0), Transform3D(Basis(), Vector3(0, 6.5, 0)), "stone")
	for q in 16:
		var a := TAU * q / 16.0
		Stones.block(tm, Vector3(cos(a) * 2.75, 13.4, sin(a) * 2.75), Vector3(1.15, 0.5, 1.0), "ancient_cut", Vector3(0, 90.0 - rad_to_deg(a), 0), 4, 0.05)
	for q in 6:
		var a := TAU * q / 6.0
		var d := Vector3(cos(a), 0, sin(a))
		tm.tube([d * 1.0 + Vector3(0, 13.6, 0), d * 1.75 + Vector3(0, 14.6, 0), d * 1.7 + Vector3(0, 16.0, 0), d * 0.7 + Vector3(0, 17.4, 0), Vector3(0, 17.9, 0)], [0.10, 0.09, 0.08, 0.07, 0.05], "iron_rust", 8)
	for y: float in [14.65, 15.85]:
		_ring(tm, Vector3(0, y, 0), 1.76, 0.055, true, 30)
	Stones.block(tm, Vector3(0, 13.6, 0), Vector3(2.0, 0.5, 2.0), "ancient_cut", Vector3.ZERO, 4, 0.1)
	for q in 9:      # a fire laid with whole logs
		var a := q * 0.7
		tm.tube([Vector3(cos(a) * 1.1, 13.9, sin(a) * 1.1), Vector3(-cos(a) * 0.2, 15.0, -sin(a) * 0.2)], [0.14, 0.09], "timber_old", 8)
	for q in 3:
		tm.flame(Vector3(cos(q * 2.1) * 0.5, 14.1, sin(q * 2.1) * 0.5), 1.5, 2.8 + q * 0.5)
	_beacon_foot(tm, low, r)
	_beacon_shed(tm)
	# what the keeper has to hand, beside the door
	F.barrel(tm, Vector3(-3.1, 0.05, 3.4))
	F.crate(tm, Vector3(-3.9, 0.05, 2.55), 0.8, 24.0)
	# the keeper's door, deep in the stone, and slits up the stair behind it
	for f: float in [0.0, PI * 0.5]:      # one side looks at the Long Walk, one at the land it lights
		tm.push(Transform3D(Basis(Vector3.UP, f), Vector3.ZERO))
		if f == 0.0:
			for s: float in [-1.0, 1.0]:
				Stones.block(tm, Vector3(s * 0.95, 1.25, 3.42), Vector3(0.55, 2.7, 0.7), "ancient_cut", Vector3(0, 0, s * 1.5), 6, 0.05)
			Stones.block(tm, Vector3(0, 2.8, 3.4), Vector3(2.7, 0.6, 0.85), "ancient_cut", Vector3.ZERO, 6, 0.06)
			for q in 5:
				J.beam(tm, Vector3(-0.56 + q * 0.28, -0.05, 3.5), Vector3(-0.56 + q * 0.28, 2.5, 3.44), 0.27, 0.09, "timber_old", 6530 + q, {"arris": 0.012})
			for y: float in [0.6, 1.9]:
				J.beam(tm, Vector3(-0.68, y, 3.58), Vector3(0.6, y, 3.56), 0.1, 0.03, "iron_rust", 6540 + int(y * 2), {"arris": 0.008})
			_ring(tm, Vector3(0.42, 1.16, 3.58), 0.09, 0.013, false, 12)
			Stones.block(tm, Vector3(0, 0.04, 4.0), Vector3(2.2, 0.3, 0.9), "ancient_cut", Vector3.ZERO, 4, 0.06)
		for q in 3:
			var y := 4.6 + q * 2.9
			var z := beacon_face(y) - 0.08
			for s: float in [-1.0, 1.0]:
				Stones.block(tm, Vector3(s * 0.42, y, z), Vector3(0.3, 1.3, 0.4), "ancient_cut", Vector3.ZERO, 4, 0.06)
			for s: float in [-1.0, 1.0]:
				Stones.block(tm, Vector3(0, y + s * 0.75, z), Vector3(1.3, 0.28, 0.46), "ancient_cut", Vector3.ZERO, 4, 0.06)
			tm.box(Vector3(0, y, z + 0.09), Vector3(0.56, 1.3, 0.1), "glass_amber", Vector3.ZERO, false)
			tm.tube([Vector3(0, y - 0.64, z + 0.16), Vector3(0, y + 0.64, z + 0.16)], [0.02, 0.02], "iron_rust", 6)
			for k in 3:
				tm.tube([Vector3(-0.28, y - 0.34 + k * 0.34, z + 0.16), Vector3(0.28, y - 0.33 + k * 0.34, z + 0.16)], [0.016, 0.016], "iron_rust", 6)
		tm.pop()
	for q in 58:      # ivy up the side the weather leaves alone, between the door and the wood
		var t := pow(r.randf(), 1.5)
		var y := 0.35 + t * 8.6
		var a := 2.36 + sin(y * 0.8) * 0.10 + r.randfn(0.0, 0.17) * (1.0 - t * 0.6)
		var at := _on_face(clampf(a, 2.02, 2.72), y, 0.02)
		tm.herb("ivy", at.origin, r.randf_range(1.0, 1.5) * (1.0 - t * 0.25), PI * 0.5 - clampf(a, 2.02, 2.72))
	for q in 7:      # and where it has only begun
		var a: float = [0.62, 0.8, -0.75, -0.95, -1.9, -2.05, -2.2][q]
		tm.herb("ivy", _on_face(a, 0.4 + 0.35 * (q % 3), 0.02).origin, r.randf_range(0.8, 1.15), PI * 0.5 - a)
	J.turned(tm, Vector3(0, 17.8, 0), [Vector2(0.0, 0.0), Vector2(0.22, 0.05), Vector2(0.28, 0.25), Vector2(0.1, 0.5), Vector2(0.03, 1.1), Vector2(0.0, 1.15)], 14, "brass")
	# mooring rings as thick as a wrist, each hanging from an eye let into the stone, and the last rope
	for q in 5:
		var a: float = [1.02, 0.42, -0.45, -1.25, -2.1][q]
		var y := 1.75 + 0.4 * (q % 2)
		tm.push(_on_face(a, y))
		Stones.block(tm, Vector3(0, 0, 0.0), Vector3(0.34, 0.34, 0.16), "ancient_cut", Vector3(0, 0, r.randfn(0, 4)), 3, 0.06)
		tm.tube([Vector3(0, -0.07, 0.04), Vector3(0, -0.05, 0.15), Vector3(0, 0.02, 0.19), Vector3(0, 0.07, 0.14), Vector3(0, 0.07, 0.04)], W._radii(5, 0.028, 0.028), "iron_rust", 8)
		tm.push(Transform3D(Basis(Vector3.RIGHT, 0.10) * Basis(Vector3.UP, r.randfn(0, 0.16)), Vector3(0, -0.02, 0.15)))
		_ring(tm, Vector3(0, -0.24, 0), 0.25, 0.036, false)
		if q == 0:
			tm.tube([Vector3(0, -0.42, 0.0), Vector3(0.03, -0.55, 0.06), Vector3(0.02, -1.1, 0.10), Vector3(0.10, -1.62, 0.22)], [0.03, 0.026, 0.026, 0.026], "rope", 7)
			W._bound(tm, Vector3(0.02, -0.62, 0.065), 0.03, 4, "rope", 0.02)
		tm.pop()
		tm.pop()
	W.rope_coil(tm, Vector3(cos(1.02) * 4.0, 0.08, sin(1.02) * 4.0), 0.36, 6)
	tm.pop()
	tm.weather(false)


## What the tower stands on: flags worn hollow all round it, and at its back the rock the hill is made of, coming through.
## Every one of those can be stood on and none walked through.
static func _beacon_foot(tm: TownMesh, low: Callable, r: RandomNumberGenerator) -> void:
	for ring in 2:
		var n := 19 + ring * 5
		for q in n:
			var a := TAU * (q + 0.5 * ring + r.randfn(0, 0.07)) / n
			var rad := 3.92 + ring * 0.98 + r.randfn(0, 0.04)
			if ring == 1 and r.randf() < 0.24 and absf(angle_difference(a, PI * 0.5)) > 0.4:
				continue      # the grass has had this one
			var at := Vector3(cos(a) * rad, 0, sin(a) * rad)
			at.y = float(low.call(at.x, at.z)) - 0.085 - ring * 0.03 + r.randfn(0, 0.014)
			Stones.block(tm, at, Vector3(TAU * rad / n * r.randf_range(0.9, 1.0), 0.3, r.randf_range(0.88, 1.0)), "ancient_cut" if q % 4 else "stone_dark_cut",
				Vector3(r.randfn(0, 1.4), 90.0 - rad_to_deg(a) + r.randfn(0, 3), r.randfn(0, 1.4)), 5, 0.06)
	tm.add_shape(TownMesh.cyl_shape(4.4, 1.0), Transform3D(Basis(), Vector3(0, -0.45, 0)), "stone")
	# [angle, how far out, how big]
	for e: Array in [[-0.05, 5.2, 1.5], [-0.42, 5.7, 1.05], [-0.78, 5.0, 1.9], [-1.18, 5.8, 1.3], [-1.45, 4.9, 1.6], [-1.80, 5.7, 2.1], [-2.12, 4.9, 1.0], [0.30, 5.9, 0.9], [-0.95, 6.6, 0.8], [-1.55, 6.7, 0.95]]:
		var s := float(e[2])
		var at := Vector3(cos(e[0]) * float(e[1]), 0, sin(e[0]) * float(e[1]))
		at.y = float(low.call(at.x, at.z)) + s * 0.04
		var skin := Kit.block_skin(tm, at, Vector3(s, s * r.randf_range(0.66, 0.84), s * r.randf_range(0.7, 0.92)), "boulder",
			Vector3(r.randf_range(-24, 24), r.randf() * 360.0, r.randf_range(-24, 24)), 6, 0.26)
		var seen := {}
		for p in skin:
			seen[p.snappedf(0.02)] = true
		tm.add_shape(TownMesh.hull_shape(PackedVector3Array(seen.keys())), Transform3D(), "stone")
	for q in 26:      # chips of it in the grass between
		var a := r.randf_range(-2.5, 0.6)
		var rad := r.randf_range(4.6, 7.4)
		var s := r.randf_range(0.12, 0.34)
		Stones.block(tm, Vector3(cos(a) * rad, float(low.call(cos(a) * rad, sin(a) * rad)) + s * 0.08, sin(a) * rad), Vector3(s, s * 0.6, s * 0.8), "boulder", Vector3(r.randf_range(-12, 12), r.randf() * 360.0, r.randf_range(-12, 12)), 3, 0.12)


## Wood for the fire, more than one winter of it, under a lean-to against the drum: its boards run up to the round wall.
static func _beacon_shed(tm: TownMesh) -> void:
	tm.push(Transform3D(Basis(Vector3.UP, -0.40), Vector3.ZERO))      # local -x is out from the tower
	var roof := func(x: float) -> float: return 2.14 + (x + 6.1) * 0.37
	for z: float in [-1.55, 1.55]:
		var k := int(z * 3.0)
		J.beam(tm, Vector3(-5.8, -0.4, z), Vector3(-5.78, float(roof.call(-5.8)) - 0.32, z), 0.19, 0.18, "timber_old", 6560 + k, {"arris": 0.03})
		J.beam(tm, Vector3(-6.15, float(roof.call(-6.15)) - 0.25, z), Vector3(-2.7, float(roof.call(-2.7)) - 0.25, z), 0.15, 0.14, "timber_old", 6570 + k, {"arris": 0.03})
		J.beam(tm, Vector3(-5.75, 1.25, z), Vector3(-5.0, float(roof.call(-5.0)) - 0.31, z), 0.1, 0.09, "timber_old", 6580 + k, {"arris": 0.02})
		tm.add_shape(TownMesh.box_shape(Vector3(0.2, 2.2, 0.2)), Transform3D(Basis(), Vector3(-5.8, 0.9, z)), "timber")
	for x: float in [-5.85, -4.6, -3.5]:
		J.beam(tm, Vector3(x, float(roof.call(x)) - 0.12, -1.95), Vector3(x, float(roof.call(x)) - 0.12, 1.95), 0.12, 0.12, "timber_old", 6590 + int(x * 4.0), {"arris": 0.02})
	var r := J.dice(6555)
	var z := -1.92
	var n := 0
	while z < 1.8:
		var w := r.randf_range(0.24, 0.4)
		var m := z + w * 0.5
		var head := -sqrt(maxf(3.12 * 3.12 - m * m, 0.0)) + 0.06
		var eave := -6.3 + r.randfn(0, 0.05)
		J.beam(tm, Vector3(eave, float(roof.call(eave)) + 0.012 * (n % 2), m), Vector3(head, float(roof.call(head)) + 0.012 * (n % 2), m + r.randfn(0, 0.012)), w + 0.02, 0.05, "timber_old", 6600 + n, {"arris": 0.01})
		z += w
		n += 1
	var pitch := atan(0.37)
	tm.add_shape(TownMesh.box_shape(Vector3(3.6, 0.1, 4.16)), Transform3D(Basis(Vector3.BACK, pitch), Vector3(-4.65, float(roof.call(-4.65)), 0.06)), "timber")
	Things.logs(tm, Vector3(-4.62, 0.04, 0), 90.0, 8, 5, 0.125, 1.5, 6610)
	tm.pop()


static func finish_beacon(root: Node3D, reach: Reach) -> void:
	var c := ReachPlaces.at("beacon")
	var y := ReachShape.ground(c.x, c.y)
	TownFx.light(root, Vector3(c.x, y + 15.6, c.y), Color(1, 0.60, 0.28), 9.0, 34.0)
	# its shine, seen from the far end of the Long Walk
	var halo := MeshInstance3D.new()
	halo.name = "Halo"
	var quad := QuadMesh.new()
	quad.size = Vector2(17.0, 17.0)
	halo.mesh = quad
	var fall := Gradient.new()
	fall.offsets = PackedFloat32Array([0.0, 0.12, 0.35, 0.68, 1.0])
	fall.colors = PackedColorArray([Color(1.0, 0.86, 0.58), Color(0.95, 0.55, 0.22), Color(0.36, 0.16, 0.05), Color(0.08, 0.03, 0.01), Color(0, 0, 0)])
	var tex := GradientTexture2D.new()
	tex.gradient = fall
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 128
	tex.height = 128
	var shine := StandardMaterial3D.new()
	shine.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shine.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shine.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	shine.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	shine.albedo_texture = tex
	shine.disable_fog = true
	halo.material_override = shine
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	halo.position = Vector3(c.x, y + 15.5, c.y)
	root.add_child(halo)
	# and its beam: a mirror of old brass goes round behind the fire, once in a minute and a half
	var turn := Node3D.new()
	turn.name = "Mirror"
	turn.position = Vector3(c.x, y + 15.7, c.y)
	turn.rotation.y = -2.0
	root.add_child(turn)
	var tm := TownMesh.new()
	tm.push(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0, -1.35)))
	J.turned(tm, Vector3.ZERO, [Vector2(0.0, 0.0), Vector2(0.5, 0.08), Vector2(0.95, 0.32), Vector2(1.0, 0.36), Vector2(0.93, 0.26), Vector2(0.5, 0.0), Vector2(0.0, -0.08)], 24, "brass")
	tm.pop()
	tm.commit(turn, "Dish", false)
	var ray := MeshInstance3D.new()
	ray.name = "Beam"
	var cone := CylinderMesh.new()
	cone.top_radius = 11.0
	cone.bottom_radius = 0.8
	cone.height = 120.0
	cone.radial_segments = 32
	cone.rings = 6
	cone.cap_top = false
	cone.cap_bottom = false
	ray.mesh = cone
	var air := ShaderMaterial.new()
	air.shader = preload("res://art/shaders/light_beam.gdshader")
	ray.material_override = air
	ray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ray.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5 + 0.05), Vector3(0, -3.0, 60.0))
	turn.add_child(ray)
	var spot := SpotLight3D.new()
	spot.rotation = Vector3(-0.10, PI, 0)
	spot.light_color = Color(1, 0.68, 0.36)
	spot.light_energy = 26.0
	spot.spot_range = 110.0
	spot.spot_angle = 9.0
	spot.spot_attenuation = 0.6
	spot.distance_fade_enabled = true
	spot.distance_fade_begin = 260.0
	turn.add_child(spot)
	reach.anim.spin(turn, Vector3(0, 0.07, 0))
	var s := Vector2(c.x - 12.5, c.y + 3.2)      # beside the end of the road
	Carving.place(Carving.post(root, Vector3(s.x, ReachShape.ground(s.x, s.y) - 0.05, s.y), -90.0, "The Far Beacon", 0.0, true), "The Far Beacon", Vector3(c.x, 0, c.y))
