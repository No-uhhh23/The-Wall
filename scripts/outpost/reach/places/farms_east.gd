extends RefCounted
## The farms of the east: poor people who live off the wind and what the old ships left behind. Four of them, each round
## one crop nobody grows elsewhere (FarmCrops), fenced with ribs and oars, guarded by figureheads, held down by anchors.
##   0 Pennon Farm     grain with ribbons for ears: stooks that stream, ricks roped to anchors
##   1 Tether Farm     gourds that float: a cart that would leave, a hen-house out of the fox's reach, a clothes line with no posts
##   2 Reefleaf Farm   leaves like sails, cured on the rigging of a mast that stands in the yard
##   3 Farthing Farm   roots like boats, washed in a real one
## What is picked and lies about is drawn with the crop's own shader, so draw() only notes where (`_later`) and finish() lays it.

const Kit := preload("res://scripts/outpost/town/places/kit.gd")
const J := Kit.J
const Stones := Kit.Stones
const Farm := preload("res://scripts/outpost/reach/places/farm_things.gd")
const Crops := preload("res://scripts/outpost/reach/places/farm_crops.gd")
const W := preload("res://scripts/outpost/town/town_wares.gd")
const F := preload("res://scripts/outpost/town/town_furniture.gd")
const Stall := preload("res://scripts/outpost/town/market_stall.gd")
const Yard := preload("res://scripts/outpost/reach/places/yard_things.gd")
const HullHome := preload("res://scripts/outpost/reach/places/hull_home.gd")
const DeckHome := preload("res://scripts/outpost/reach/places/deck_home.gd")
const HomeBits := preload("res://scripts/outpost/reach/places/home_bits.gd")
const Things := preload("res://scripts/outpost/reach/places/yard_things.gd")
const Sway := preload("res://scripts/outpost/reach/places/farm_sway.gd")

## what grows on ReachPlaces.FIELDS[k], how it is set, and its fence: kind, metres off the field, where the gate is (FarmThings.round_field).
## "reaped": the corner that is in already, [side, end, metres]; "lean": how much of one long side is missing at its far end, a share of the field
const SOWN := [
	["pennon", {"row": 0.80, "step": 0.62, "bald": 0.11, "rank": 1.0, "size": Vector2(0.70, 1.18), "laid": 0.34, "reaped": [-1, -1, 7.5], "lean": 0.16}, "rib", 1.5, [1, -0.62, 2.9]],
	["keelroot", {"rim": 0.98, "row": 1.0, "step": 0.92, "turn": 9.0, "reaped": [1, 1, 4.0], "lean": -0.15}, "wattle", 1.1, [0, 0.0, 2.4]],
	["liftgourd", {"row": 1.75, "step": 1.30, "bald": 0.10, "reaped": [1, -1, 5.5], "lean": -0.12, "rocks": [Vector3(4.2, 3.4, 2.5), Vector3(-6.0, -4.5, 1.5)]}, "rib", 1.6, [0, 0.55, 2.9]],
	["keelroot", {"rim": 0.98, "row": 1.0, "step": 0.92, "turn": 9.0, "reaped": [-1, -1, 4.5], "lean": -0.34}, "stone", 1.1, [1, 0.10, 2.3]],
	["sailleaf", {"row": 2.15, "step": 1.80, "turn": 7.0, "bald": 0.03, "reaped": [-1, 1, 5.0], "lean": 0.14}, "rib", 1.7, [0, 0.50, 3.0]],
	["liftgourd", {"row": 1.75, "step": 1.30, "bald": 0.12, "reaped": [-1, -1, 5.0], "lean": 0.38}, "rib", 1.5, [0, 0.45, 2.8]],
	["pennon", {"row": 0.80, "step": 0.62, "bald": 0.12, "rank": 1.0, "size": Vector2(0.70, 1.18), "laid": 0.34, "reaped": [1, -1, 6.0], "lean": -0.16}, "oars", 1.2, [0, 0.0, 2.4]],
	["keelroot", {"rim": 0.98, "row": 1.0, "step": 0.86, "turn": 9.0, "lean": 0.10}, "wattle", 0.8, [0, 0.10, 1.9]],
]
const DYES := ["cloth_oat", "cloth_rust", "cloth_slate", "cloth_cream", "cloth_moss", "cloth_wine"]

const ROOM_SEEN := 46.0      ## metres from which a home is more than its outside

static var _rooms := {}      ## farm -> what is inside its home
static var _later := {}      ## farm -> [[kind, [Transform3D...]], ...]


static func _plots(k: int) -> Array:      ## -> [[crop, plot, its line in SOWN], ...] of farm k
	var out := []
	for i in SOWN.size():
		if ReachPlaces.FIELDS[i][0] == "farm_e%d" % k:
			out.append([SOWN[i][0], ReachPlaces.plot(i, SOWN[i][1]), i])
	return out


static var _sown := []

## How much of this is ploughed, 0 to 1: a field is no square, one side was never broken quite so far (`lean`).
static func soil(p: Vector2) -> float:
	if not ReachPlaces.in_field(p, 1.5):
		return 0.0
	if _sown.is_empty():
		_sown = range(SOWN.size()).map(func(i: int) -> Dictionary: return ReachPlaces.plot(i, SOWN[i][1]))
	var most := 0.0
	for plot: Dictionary in _sown:
		var d: Vector2 = p - plot.at
		if d.length_squared() < 700.0:
			most = maxf(most, Farm._inside(plot, d.rotated(plot.yaw)))
	return most


## The ground at x, z metres from the middle of farm k.
static func _at(h: Callable, k: int, x: float, z: float, up := 0.0) -> Vector3:
	var c := ReachPlaces.at("farm_e%d" % k)
	return Kit.on(h, c.x + x, c.y + z, up)


static func _note(k: int, kind: String, t: Transform3D) -> void:
	for e: Array in _later[k]:
		if e[0] == kind:
			e[1].append(t)
			return
	_later[k].append([kind, [t]])


static func _turned(p: Vector3, yaw: float, s := 1.0, tip := Vector2.ZERO) -> Transform3D:
	return Transform3D(Basis.from_euler(Vector3(deg_to_rad(tip.x), deg_to_rad(yaw), deg_to_rad(tip.y))).scaled(Vector3.ONE * s), p)


static func _homes(k: int) -> Array:      ## -> [[where, degrees, seed, kind], ...]
	return ReachPlaces.HOMES.filter(func(e: Array) -> bool: return e[0] == "farm_e%d" % k).map(func(e: Array) -> Array: return [ReachPlaces.at(e[0]) + (e[1] as Vector2), e[2], e[3], e[4]])


static func draw(tm: TownMesh, h: Callable, k: int) -> void:
	_later[k] = []
	_rooms[k] = TownMesh.new()
	_rooms[k].plants = []
	for t: TownMesh in [tm, _rooms[k]]:
		t.set_meta("kept", true)
	Farm.weather(tm)
	for e: Array in _plots(k):
		Farm.field_soil(tm, h, e[1])
		Crops.meshes(e[0])
		Crops.stubs(e[0])
		if e[0] == "sailleaf":
			Farm.masts(tm, h, e[1])
		var how: Array = SOWN[e[2]]
		var round_: Array = Farm.round_field(e[1], how[3], how[4])
		{"rib": Farm.rib_fence, "wattle": Farm.wattle_fence, "stone": Farm.stone_fence, "oars": Farm.oar_fence}[how[2]].call(tm, h, round_[0], 5200 + e[2] * 1000)
		Farm.weeds(tm, h, round_[0], 5300 + e[2] * 1000, TURF[k][0])
		Farm.gate(tm, h, round_[1], round_[2], 5900 + e[2] * 1000, float(how[4][2]) - 0.35, [62.0, 8.0, 70.0, 0.0, 48.0, 12.0, 74.0, 66.0][e[2]])
	_edges(k, h)
	Crops.meshes("wild_tuft")
	Crops.meshes("shingle")
	for e: Array in _homes(k):
		if e[3] == "hull":
			HullHome.draw(tm, _rooms[k], h, e[0], e[1], e[2], {"porch": k == 3})
			_by_the_fire(_rooms[k], h, e[0], e[1], e[2])
		else:
			for w: Array in DeckHome.draw(tm, _rooms[k], h, e[0], e[1], e[2], {"afloat": e[3] == "afloat", "loft": k == 2}):
				_note(k, w[0], w[1])
	Farm.weather(tm)
	[_pennon_farm, _tether_farm, _reefleaf_farm, _farthing_farm][k].call(tm, h)
	_yard(tm, h, k)
	_dry_feet(tm, h, k)
	for e: Array in _later[k]:
		Crops.meshes(e[0])
	tm.weather(false)
	HomeBits.handle(tm)      # the inner boards of the cabins
	HomeBits.handle(_rooms[k])


static func finish(root: Node3D, k: int) -> void:
	for e: Array in _plots(k):
		Farm.plant(root, e[1], Crops.meshes(e[0]), 260.0, {"mat": Crops.material(e[0]), "dyes": Crops.dyes(e[0]), "stubs": Crops.stubs(e[0]), "from": {"pennon": 27.0, "keelroot": 18.0, "liftgourd": 28.0}.get(e[0], 34.0)})
	for e: Array in _later.get(k, []):
		var small: bool = e[0] in ["wild_tuft", "shingle", "wisp", "clod"]
		Farm.set_out(root, e[1], Crops.meshes(e[0]), 66.0 if small else 160.0, {"mat": Crops.material(e[0]), "dyes": TURF[k] if e[0] == "wild_tuft" else Crops.dyes(e[0]), "from": 15.0 if small else 34.0, "cell": 16.0 if small else Farm.CELL}, 77 + k)
	_later.erase(k)
	for e: Array in _homes(k):
		if e[3] == "hull":
			HullHome.finish(root, ReachShape.ground, e[0], e[1], e[2])
		else:
			DeckHome.finish(root, ReachShape.ground, e[0], e[1], {"afloat": e[3] == "afloat"})
	if k == 1 and not _hen.is_empty():
		_hang_hen_house(root)
	var room: TownMesh = _rooms.get(k)
	_rooms.erase(k)
	if room:
		HomeBits.glaze(root, room.get_meta("panes", []))
	if room and not room.is_empty():
		var inside := Node3D.new()
		inside.name = "Inside"
		root.add_child(inside)
		await room.commit_paced(inside, "Room", false)
		for mi: GeometryInstance3D in inside.find_children("*", "GeometryInstance3D", true, false):
			mi.visibility_range_end = minf(ROOM_SEEN, mi.visibility_range_end) if mi.visibility_range_end > 0.0 else ROOM_SEEN


# ---------------------------------------------------------------- what they share

## A split log: two faces torn along the grain, the third still in its bark.
static func _billet(tm: TownMesh, at: Vector3, yaw: float, tip: float, half: float, rad: float, roll: float, r: RandomNumberGenerator, fine := true, half_round := false) -> void:
	var fresh := fine
	tm.push(Transform3D(Basis.from_euler(Vector3(0, -yaw, tip)) * Basis(Vector3.RIGHT, roll), at + Vector3(0, rad * 0.35, 0)))
	var wide := 2.95 if half_round else r.randf_range(1.8, 2.9)      # a half or a third of the log
	var page := Vector2(16.0 * r.randi_range(1, 50), 0.0)
	var old := tm.aged
	tm.aged = {}      # split this week: the wood is still pale
	var long := 6 if fine else 2
	var thin := r.randf_range(0.72, 1.0)      # the axe never runs true: one end is stouter
	var bend := Vector3(0, r.randfn(0, 0.02), r.randfn(0, 0.03)) * rad
	var ph := r.randf() * TAU
	var rows := []
	var slant := [Vector2(r.randf_range(-0.16, 0.16), r.randf_range(-0.16, 0.16)), Vector2(r.randf_range(-0.16, 0.16), r.randf_range(-0.16, 0.16))]      # no saw cut is square
	for q in long + 1:
		var t := float(q) / long
		var fat := lerpf(1.0, thin, t)
		var mid := Vector3(lerpf(-half, half, t), 0, 0) + bend * sin(t * PI)
		var row := [mid + Vector3(0, -rad * (0.55 + 0.05 * sin(t * 4.0 + ph)) * fat, rad * 0.06 * sin(t * 4.0 + ph * 2.0))]
		for i in 9:
			var a := (i / 8.0 - 0.5) * wide
			var own := rad * fat * (1.0 + 0.07 * sin(i * 1.4 + ph) + 0.05 * sin(t * 9.0 + i * 1.1 + ph)) * (1.0 - 0.20 * pow(absf(i - 4.0) / 4.0, 5.0))      # its edges knocked off
			row.append(mid + Vector3(r.randfn(0, 0.013) if q in [0, long] else 0.0, cos(a) * own - rad * 0.55, sin(a) * own))
		if q in [0, long]:
			var cut: Vector2 = slant[0 if q == 0 else 1]
			for i in row.size():
				row[i] += Vector3((row[i] as Vector3).y * cut.x + (row[i] as Vector3).z * cut.y, 0, 0)
		rows.append(row)
	for q in long:
		for i in range(1, 9):
			var face: Array = [rows[q][i], rows[q][i + 1], rows[q + 1][i + 1], rows[q + 1][i]]
			tm.quad(face[0], face[1], face[2], face[3], "log_bark", face.map(func(p: Vector3) -> Vector2: return page + Vector2(atan2(p.z, p.y + rad * 0.55) * rad, p.x)), face.map(func(p: Vector3) -> Vector3: return (Vector3(0, p.y + rad * 0.55, p.z)).normalized()))
	for end: int in [0, long]:
		var n := Vector3(-1.0 if end == 0 else 1.0, 0, 0)
		var hub: Vector3 = rows[end][0]
		for i in range(1, 9):
			var p: Vector3 = rows[end][i]
			var p2: Vector3 = rows[end][i + 1]
			tm.tri(hub, p, p2, "log_end_split" if fresh else "log_end_stack", [page, page + Vector2(p.z - hub.z, p.y - hub.y), page + Vector2(p2.z - hub.z, p2.y - hub.y)], [n, n, n])
	for side: Array in [[1, -1.0], [9, 1.0]]:      # the two split faces: torn along the grain, splinters standing off
		var away: Vector3 = ((rows[0][side[0]] as Vector3) - (rows[0][0] as Vector3)).cross(Vector3.RIGHT).normalized()
		if away.z * float(side[1]) < 0.0:
			away = -away
		J.sheet(tm, 18 if fine else 9, 8 if fine else 5, "log_cleft", away, Vector2(half * 2.0, rad), func(u: float, v: float) -> Vector3:
			var x := u * long
			var q := mini(int(x), long - 1)
			var a: Vector3 = (rows[q][0] as Vector3).lerp(rows[q + 1][0], x - q)
			var b: Vector3 = (rows[q][side[0]] as Vector3).lerp(rows[q + 1][side[0]], x - q)
			var torn := 0.55 * sin(v * 17.0 + 2.5 * sin(u * 2.2 + ph)) + 0.45 * sin(v * 31.0 + u * 2.0 + ph * 3.0)
			return a.lerp(b, v) + away * rad * (0.03 * sin(u * 3.0 + ph) + 0.085 * torn + 0.05 * sin(u * 23.0 + v * 9.0 + ph) * sin(u * 7.0 + ph * 2.0)) * sin(v * PI) * smoothstep(0.0, 0.07, u) * smoothstep(1.0, 0.93, u))
	tm.aged = old
	tm.pop()


## Firewood too thin to split: a round of a branch.
static func _round(tm: TownMesh, at: Vector3, yaw: float, tip: float, half: float, rad: float, r: RandomNumberGenerator, fresh := true) -> void:
	tm.push(Transform3D(Basis.from_euler(Vector3(0, -yaw, tip)), at + Vector3(0, rad * 0.55, 0)))
	var page := Vector2(16.0 * r.randi_range(1, 50), 0.0)
	var ph := r.randf() * TAU
	var bend := r.randfn(0, 0.12) * rad
	var rows := []
	for q in 4:
		var t := q / 3.0
		var row := []
		for i in 11:
			var a := TAU * i / 10.0
			var own := rad * lerpf(1.0, 0.88, t) * (1.0 + 0.06 * sin(a * 2.0 + ph) + 0.04 * sin(a * 3.0 + t * 4.0))
			row.append(Vector3(lerpf(-half, half, t), cos(a) * own + bend * sin(t * PI), sin(a) * own))
		rows.append(row)
	for q in 3:
		for i in 10:
			var face: Array = [rows[q][i], rows[q][i + 1], rows[q + 1][i + 1], rows[q + 1][i]]
			tm.quad(face[0], face[1], face[2], face[3], "log_bark", [[i, q], [i + 1, q], [i + 1, q + 1], [i, q + 1]].map(func(w: Array) -> Vector2: return page + Vector2(w[0] * 0.628 * rad, lerpf(-half, half, w[1] / 3.0))), face.map(func(p: Vector3) -> Vector3: return Vector3(0, p.y, p.z).normalized()))
	for end: int in [0, 3]:
		var n := Vector3(-1.0 if end == 0 else 1.0, 0, 0)
		var hub := Vector3(lerpf(-half, half, end / 3.0), 0, 0)
		for i in 10:
			var p: Vector3 = rows[end][i]
			var p2: Vector3 = rows[end][i + 1]
			tm.tri(hub, p, p2, "log_end_split" if fresh else "log_end_stack", [page, page + Vector2(p.z, p.y), page + Vector2(p2.z, p2.y)], [n, n, n])
	tm.pop()


## Wood for tonight, beside the hearth of an upturned ship: split and round, as it came in.
static func _by_the_fire(room: TownMesh, h: Callable, at: Vector2, yaw: float, seed_value: int) -> void:
	var r := J.dice(seed_value + 590)
	room.push_at(Kit.on(h, at.x, at.y), yaw)
	for q in 9:
		var row: int = [0, 0, 0, 0, 1, 1, 1, 2, 2][q]
		var p := Vector3(-0.84 + r.randfn(0, 0.02), HullHome.FLOOR + 0.05 + 0.098 * row, -1.84 + [0.0, 0.17, 0.34, 0.51, 0.08, 0.25, 0.42, 0.17, 0.33][q])
		if q in [1, 4, 8]:
			_round(room, p + Vector3(0, 0.015, 0), r.randfn(0, 0.06), 0.0, r.randf_range(0.19, 0.24), 0.070, r, q == 4)
		else:
			_billet(room, p, r.randfn(0, 0.07), r.randfn(0, 0.02), r.randf_range(0.19, 0.25), r.randf_range(0.095, 0.115), r.randfn(0, 0.10) + (PI if q == 6 else 0.0), r)
	room.pop()


## What lies about in every yard and is never cleared away: a chopping block and its wood, a wheel nobody has mended, a coil of rope.
const YARD := [[Vector2(5.2, -17.6), Vector2(7.6, -17.7)], [Vector2(5.6, -16.4), Vector2(8.3, -16.6)], [Vector2(8.0, -12.8), Vector2(10.6, -12.5)], [Vector2(3.4, -18.6), Vector2(6.0, -18.9)]]
static func _yard(tm: TownMesh, h: Callable, k: int) -> void:
	var r := J.dice(4900 + k)
	var c: Vector2 = YARD[k][0]
	var at := _at(h, k, c.x, c.y)
	if k == 3:      # the root-washers: two stones a day go through that field, so the wheel stands out all summer and the hoes wait their turn
		tm.push_at(at, 24.0)
		_grindstone(tm, r)
		for s: float in [-1.0, 1.0]:      # a rail to lean things on, and he sits on the plank
			Kit.limb(tm, [Vector3(s * 0.62, -0.3, -0.92), Vector3(s * 0.60, 0.4, -0.90), Vector3(s * 0.63, 0.86, -0.92)], 0.050, 0.038, "timber_old", 4960 + int(s), 9, 0.14, 0.4)
			for z: float in [0.66, 0.90]:
				Kit.limb(tm, [Vector3(s * 0.40, -0.1, z + s * 0.02), Vector3(s * 0.34, 0.42, z)], 0.030, 0.026, "timber_old", 4964 + int(s * 2.0 + z * 9.0), 7, 0.1)
		Kit.limb(tm, [Vector3(-0.80, 0.80, -0.88), Vector3(0, 0.77, -0.87), Vector3(0.84, 0.81, -0.88)], 0.034, 0.028, "timber_old", 4970, 8, 0.1, 0.2)
		J.beam(tm, Vector3(-0.56, 0.44, 0.78), Vector3(0.58, 0.45, 0.78), 0.30, 0.045, "timber_old", 4971, {"arris": 0.012})
		for q in 4:      # hoes and a root-fork, every handle another length of driftwood
			var x := -0.48 + q * 0.31 + r.randfn(0, 0.03)
			var foot := Vector3(x + r.randfn(0, 0.05), 0.02, -0.48 + r.randfn(0, 0.05))
			var head := foot + (Vector3(x, 0.86, -0.83) - foot) * r.randf_range(1.45, 1.75)
			Kit.limb(tm, [foot, foot.lerp(head, 0.5) + Vector3(r.randfn(0, 0.015), 0.012, 0), head], 0.019, 0.015, "timber_old", 4974 + q, 7, 0.08)
			var run := (head - foot).normalized()
			tm.tube([foot - run * 0.01, foot + run * 0.13], [0.026, 0.021], "iron_rust", 9)
			if q == 2:
				for w: float in [-0.055, 0.0, 0.055]:
					tm.tube([foot + run * 0.03, foot + Vector3(w, 0.015, 0.05), foot + Vector3(w * 1.15, -0.012, 0.21)], [0.011, 0.010, 0.004], "iron_rust", 6)
			else:
				var wide := r.randf_range(0.055, 0.085)
				var blade := func(u: float, v: float, up: float) -> Vector3:      # forged: a back as thick as a finger, thinner to the edge, dished, one corner gone
					var half := lerpf(0.024, wide, smoothstep(0.0, 0.45, v)) * (1.0 - 0.10 * v * v)
					var thick := lerpf(0.013, 0.0035, v)
					return foot + Vector3((u - 0.5) * 2.0 * half, 0.060 - 0.066 * v * v - 0.022 * pow(absf(u - 0.5) * 2.0, 2.0) * v + up * thick, 0.20 * v - 0.030 * pow(absf(u - 0.5) * 2.0, 2.0) * v - 0.030 * smoothstep(0.75, 1.0, u) * v)
				for s: float in [1.0, -1.0]:
					J.sheet(tm, 8, 6, "tyre_rust" if s > 0.0 else "iron_rust", Vector3(0, s, 0), Vector2(0.2, 0.2), func(u: float, v: float) -> Vector3: return blade.call(u, v, s))
				var rim := []
				for i in 19:
					rim.append(blade.call(0.0, i / 6.0, 0.0) if i < 6 else blade.call((i - 6) / 6.0, 1.0, 0.0) if i < 13 else blade.call(1.0, (18 - i) / 6.0, 0.0))
				tm.tube(rim, rim.map(func(_p: Vector3) -> float: return 0.0048), "iron", 5)
		W.bucket(tm, Vector3(0.86, 0.0, 0.42), true)
		tm.pop()
	elif k == 0:
		tm.push_at(at, r.randf() * 360.0)
		var feet := []      # where its roots run out
		for q in 5:
			feet.append([TAU * q / 5.0 + r.randfn(0, 0.25), r.randf_range(0.13, 0.27), r.randf_range(0.22, 0.34)])
		var ph := r.randf() * TAU
		var girth := func(a: float, v: float) -> float:
			var out := 0.240 + 0.03 * (1.0 - v) + 0.010 * sin(a * 2.0 + ph) + 0.007 * sin(a * 5.0 - ph + v * 2.0)
			for f: Array in feet:
				out += f[1] * pow(1.0 - v, 2.6) * exp(-pow(wrapf(a - f[0], -PI, PI) / f[2], 2.0))
			return out
		var nicks := [[r.randf() * TAU, 0.060, 0.34], [r.randf() * TAU, 0.038, 0.20], [r.randf() * TAU, 0.025, 0.55]]      # blows that missed have split its rim
		var brim := func(a: float) -> float:
			var y := 0.462 + 0.006 * sin(a * 9.0 + ph)
			for f: Array in nicks:
				y -= f[1] * maxf(0.0, 1.0 - absf(wrapf(a - f[0], -PI, PI)) / f[2])
			return y
		J.sheet(tm, 48, 12, "log_bark", Vector3.LEFT, Vector2(1.60, 0.52), func(u: float, v: float) -> Vector3:
			return Vector3(cos(u * TAU), 0, sin(u * TAU)) * float(girth.call(u * TAU, v)) + Vector3(0, lerpf(-0.07, float(brim.call(u * TAU)), v), 0))
		var page := Vector2(16.0 * (7 + k), 0)
		for q in 48:
			var ring := func(i: int, t: float) -> Vector3:
				var g := TAU * i / 48.0
				return Vector3(cos(g), 0, sin(g)) * float(girth.call(g, 1.0)) * t + Vector3(0, lerpf(0.462, float(brim.call(g)), 1.0 if t > 0.9 else 0.0), 0)
			var e := [ring.call(q, 0.72), ring.call(q + 1, 0.72), ring.call(q + 1, 1.0), ring.call(q, 1.0)]
			var uv := e.map(func(p: Vector3) -> Vector2: return page + Vector2(p.x, p.z))
			tm.tri(Vector3(0, 0.462, 0), e[0], e[1], "log_end", [page, uv[0], uv[1]], [Vector3.UP, Vector3.UP, Vector3.UP])
			var n: Vector3 = ((e[3] as Vector3) - e[0]).cross((e[1] as Vector3) - e[0]).normalized()
			n *= signf(n.y)
			tm.quad(e[0], e[3], e[2], e[1], "log_end", [uv[0], uv[3], uv[2], uv[1]], [n, n, n, n])
		for q in 9:      # the axe has gone in here before
			var a := r.randfn(0.4, 0.5)
			var p := Vector3(r.randfn(0, 0.07), 0.462, r.randfn(0, 0.07))
			var d := Vector3(cos(a), 0, sin(a)) * r.randf_range(0.03, 0.07)
			J.beam(tm, p - d, p + d, r.randf_range(0.006, 0.014), 0.008, "wood_dark", 4700 + q, {"arris": 0.001})
		W.axe(tm, Vector3(-0.66, 0.772, 0.02), 0.0, Vector3(0, 0, -110.0))      # left standing in it
		var lain := []
		for q in 7:      # most of it thrown on a heap to one side
			var up_ := [0, 0, 0, 0, 1, 1, 2][q] as int
			var along := (q - 1.5) * 0.205 if q < 4 else (q - 4.5) * 0.215 if q < 6 else 0.02
			_billet(tm, Vector3(1.05 + r.randfn(0, 0.05), 0.012 + 0.100 * up_, along), r.randfn(0, 0.10), r.randfn(0, 0.015), r.randf_range(0.19, 0.26), r.randf_range(0.108, 0.116), r.randfn(0, 0.04), r, true, true)
		for q in 40:      # the rest left where it fell, none of it inside another
			var a := r.randf_range(1.3, 5.2)
			var d := 0.42 + 1.2 * pow(r.randf(), 1.3)
			var free := Vector2(cos(a), sin(a)) * d
			if lain.size() > 4 or lain.any(func(o: Vector2) -> bool: return o.distance_to(free) < 0.36):
				continue
			lain.append(free)
			var p := Vector3(cos(a) * d, 0.04, sin(a) * d)
			var b := r.randf() * TAU
			var l := r.randf_range(0.17, 0.26)
			_billet(tm, p, b, r.randfn(0, 0.12), l, r.randf_range(0.085, 0.13), [0.0, 0.0, PI][r.randi() % 3] + r.randfn(0, 0.12), r)
		tm.add_shape(TownMesh.cyl_shape(0.25, 0.45), Transform3D(Basis(), Vector3(0, 0.22, 0)), "timber")
		tm.pop()
		for q in 90:      # chips, thickest round the block
			var a := r.randf() * TAU
			var d := Vector3(cos(a), 0, sin(a)) * (0.30 + absf(r.randfn(0, 0.34)))
			var b := r.randf() * TAU
			var l := r.randf_range(0.014, 0.05) if q % 5 else r.randf_range(0.05, 0.11)      # every so often a long splinter
			var p := Kit.on(h, at.x + d.x, at.z + d.z, 0.010)
			J.beam(tm, p - Vector3(cos(b), 0, sin(b)) * l, p + Vector3(cos(b), r.randfn(0, 0.3), sin(b)) * l, r.randf_range(0.010, 0.036) if q % 5 else r.randf_range(0.004, 0.009), r.randf_range(0.003, 0.012), "log_cleft", 4930 + q, {"arris": 0.002, "parts": 1})
	elif k == 1:      # a winter's wood stacked between two stakes, and not yet finished
		tm.push_at(at, 62.0)
		for s: float in [-1.0, 1.0]:
			Kit.limb(tm, [Vector3(s * 0.98, -0.3, 0), Vector3(s * 1.10, 0.5, 0.03), Vector3(s * 1.10, 1.02, 0)], 0.062, 0.046, "timber_old", 4970 + int(s), 11, 0.20, 0.5, 0.0, 0.5)
		for row in 8:      # laid close, bark up and bark down by turns, lower where they have been taking from it
			for q in 9:
				if float(row) > 7.6 - 3.4 * smoothstep(6.5, 2.0, q + r.randfn(0, 0.5)):
					continue
				var p := Vector3((q - 4.0 + 0.5 * (row % 2) - 0.25) * 0.212 + r.randfn(0, 0.012), 0.05 + row * 0.100 + r.randfn(0, 0.006), r.randfn(0, 0.055))
				if r.randf() < 0.34:
					for two: float in [-1.0, 1.0] if r.randf() < 0.4 else [0.0]:
						_round(tm, p + Vector3(two * 0.052, 0, 0), PI * 0.5 + r.randfn(0, 0.05), r.randfn(0, 0.03), r.randf_range(0.18, 0.31), 0.050 if two else r.randf_range(0.062, 0.086), r, false)
				else:
					_billet(tm, p, PI * 0.5 + r.randfn(0, 0.07), r.randfn(0, 0.04), r.randf_range(0.19, 0.30), r.randf_range(0.095, 0.14), r.randfn(0, 0.14) + (PI if r.randf() < 0.42 else 0.0), r, false)
		for row in 5:      # a second rank behind it, slumped at the end nobody propped
			for q in 8:
				if float(row) > 4.6 - 0.75 * maxf(q - 3.0, 0.0) + r.randfn(0, 0.3):
					continue
				var p := Vector3((q - 3.6 + 0.5 * (row % 2)) * 0.216 + 0.05 * row + r.randfn(0, 0.02), 0.05 + row * 0.098, 0.60 + r.randfn(0, 0.07))
				if r.randf() < 0.4:
					_round(tm, p, PI * 0.5 + r.randfn(0, 0.07), r.randfn(0, 0.04), r.randf_range(0.20, 0.34), r.randf_range(0.062, 0.092), r, false)
				else:
					_billet(tm, p, PI * 0.5 + r.randfn(0, 0.11), r.randfn(0, 0.05), r.randf_range(0.19, 0.32), r.randf_range(0.095, 0.14), r.randfn(0, 0.2) + (PI if r.randf() < 0.4 else 0.0), r, false)
		for e: Array in [[1.50, 0.62, 0.5], [1.72, 0.20, 2.3], [1.38, 1.05, 1.2], [-1.30, 0.50, 1.9], [0.45, -0.66, 0.3], [-0.55, -0.72, 2.7]]:      # rolled off
			_billet(tm, Vector3(e[0], 0.04, e[1]), float(e[2]) + r.randfn(0, 0.2), r.randfn(0, 0.05), r.randf_range(0.18, 0.27), r.randf_range(0.09, 0.13), r.randfn(0, 0.2) + (PI if e[0] > 1.4 else 0.0), r)
		tm.add_shape(TownMesh.box_shape(Vector3(2.0, 0.85, 0.5)), Transform3D(Basis(), Vector3(0, 0.42, 0)), "timber")
		tm.pop()
	c = YARD[k][1]
	at = _at(h, k, c.x, c.y)
	match k:
		0:
			W.bucket(tm, at + Vector3(-0.5, 0, -0.35), false)
		1:
			F.barrel(tm, at, false)
			W.rope_coil(tm, at + Vector3(1.0, 0, -0.5), 0.22, 4)
		2:
			W.basket(tm, at, "herbs", r, 1.3)
			W.sack(tm, at + Vector3(0.7, 0, 0.25), 30.0, "hessian", 0.9)
		3:
			W.bucket(tm, at, false)
			W.basket(tm, at + Vector3(0.7, 0, -0.3), "cloth", r, 1.2)
	_nook(tm, h, k)
	if k == 0:
		_sawhorse(tm, h, k, (YARD[k][0] as Vector2).lerp(YARD[k][1], 0.5) + [Vector2(0.3, 1.9), Vector2(-0.2, 1.7), Vector2(-0.6, 1.5), Vector2(0.5, 2.0)][k], 4990 + k * 20)
		# last winter's poles, waiting for the saw; what is cut goes to the block, what is split to the hurdle
		Yard.logs(tm, _at(h, 0, 9.5, -15.9), 52.0, 5, 3, 0.085, 1.9, 4985)
		F.crate(tm, _at(h, 0, 9.7, -18.3), 0.62, 16.0)
		F.crate(tm, _at(h, 0, 9.66, -18.34, 0.60), 0.46, 41.0)
		F.barrel(tm, _at(h, 0, 10.5, -18.0), true)
	elif k == 3:
		# this morning's load, still to be washed: backed up to the wheel, its shafts in the dirt
		Farm.cart(tm, _at(h, 3, 9.3, -17.9), 28.0, 4986, func(t: TownMesh, q: RandomNumberGenerator) -> void:
			for i in 16:
				_note(3, "keel", t.xf * _turned(Vector3(-0.78 + 0.22 * (i % 8), 0.86 + 0.20 * (i / 8), 0.24 * (1.0 if i % 2 else -1.0) * (1.0 - 0.4 * (i / 8))), q.randf() * 360.0, q.randf_range(0.55, 0.75), Vector2(q.randfn(0, 14), q.randfn(0, 14)))), 9.0)
		F.crate(tm, _at(h, 3, 8.1, -19.3), 0.58, 24.0)
		W.basket(tm, _at(h, 3, 3.7, -16.7), "cloth", r, 1.25)
		for q in 9:      # and what has been done since daybreak, in a row along the boards
			_note(3, "keel", _turned(_at(h, 3, 4.3 + 0.24 * q, -16.15 + 0.10 * q + r.randfn(0, 0.05), 0.07), r.randf() * 360.0, r.randf_range(0.5, 0.72), Vector2(r.randfn(0, 14), r.randfn(0, 14))))
	for q in 4:      # stones and sticks the plough or a boot turned up
		var p := _at(h, k, r.randf_range(-6.0, 8.0), r.randf_range(-19.0, -9.0), 0.02)
		var d := Vector3.RIGHT.rotated(Vector3.UP, r.randf() * TAU) * r.randf_range(0.35, 0.75)
		Kit.limb(tm, [p, p + d * 0.5 + Vector3(d.z, 0.03, -d.x) * r.randfn(0, 0.12), p + d], 0.030, 0.014, "timber_old", 4950 + k * 10 + q, 6, 0.2)


## The corner they work in: hurdles against the wind, and what gets leaned, stacked and dropped there.
const NOOK := [[Vector2(3.6, -19.5), Vector2(5.9, -20.0), Vector2(8.7, -19.5)], [Vector2(8.2, -19.2), Vector2(10.4, -18.9), Vector2(12.2, -17.5)],
	[Vector2(7.0, -14.7), Vector2(9.4, -15.2), Vector2(12.0, -14.6)], [Vector2(1.9, -20.0), Vector2(4.3, -20.6), Vector2(7.0, -20.2)]]
static func _nook(tm: TownMesh, h: Callable, k: int) -> void:
	var r := J.dice(5900 + k)
	var c := ReachPlaces.at("farm_e%d" % k)
	var line: Array = NOOK[k].map(func(p: Vector2) -> Vector2: return c + p)
	match k:
		0:
			Farm.wattle_fence(tm, h, line, 5910, 1.25)
		1:
			Farm.stone_fence(tm, h, line, 5911)
		2:
			_leaf_screen(tm, h, line)
		3:
			_sail_screen(tm, h, line)
	Farm.weeds(tm, h, line.map(func(p: Vector2) -> Vector2: return p + Vector2(0, -0.35)), 5920 + k, TURF[k][0])
	var on := func(t: float, out: float, up := 0.0) -> Vector3:      # t 0..2 along the hurdles, metres out from them on the yard's side
		var a: Vector2 = line[mini(int(t), 1)]
		var b: Vector2 = line[mini(int(t), 1) + 1]
		var p := a.lerp(b, t - mini(int(t), 1))
		var n := -(b - a).normalized().orthogonal()
		return Kit.on(h, p.x + n.x * out, p.y + n.y * out, up)
	# long things lean where there is something to lean on
	for q in ([4, 0, 0, 4][k] as int):
		var t := 0.16 + 0.10 * q + r.randfn(0, 0.02)
		var foot: Vector3 = on.call(t, 0.55 + r.randfn(0, 0.06), -0.02)
		var head: Vector3 = on.call(t + r.randfn(0.05, 0.10), -0.02, r.randf_range(1.24, 1.34))
		var end := foot + (head - foot) * r.randf_range(1.15, 1.7)
		if q == 1:
			Farm.oar(tm, foot, end, 5930 + k * 9, Vector3.UP, ["", "weathered_red"][k % 2])
		else:
			Kit.limb(tm, [foot, foot.lerp(end, 0.5) + Vector3(0, -0.02, 0), end], r.randf_range(0.030, 0.042), 0.022, "timber_old", 5931 + k * 9 + q, 8, 0.10, 0.25)
	# firewood stacked dry along the foot
	var a0: Vector3 = on.call(1.2, 0.32)
	var a1: Vector3 = on.call(1.8, 0.32)
	var d := (a1 - a0).normalized()
	var yaw := atan2(-d.z, d.x) + PI * 0.5
	for row in ([5, 0, 0, 5][k] as int):
		for q in 7:
			if float(row) > 4.4 - 0.55 * absf(q - 2.5) + r.randfn(0, 0.3):
				continue
			var p: Vector3 = a0 + d * ((q + 0.5 * (row % 2)) * 0.205) + Vector3(0, 0.055 + row * 0.100, 0) + d.cross(Vector3.UP) * r.randfn(0, 0.03)
			if r.randf() < 0.35:
				_round(tm, p, yaw + r.randfn(0, 0.05), r.randfn(0, 0.03), r.randf_range(0.18, 0.26), r.randf_range(0.062, 0.086), r, false)
			else:
				_billet(tm, p, yaw + r.randfn(0, 0.06), r.randfn(0, 0.03), r.randf_range(0.18, 0.26), r.randf_range(0.095, 0.13), r.randfn(0, 0.14) + (PI if r.randf() < 0.4 else 0.0), r, false)
	match k:      # each has its own trade
		0:      # flag reeds to be split and bound
			W.sack(tm, on.call(0.66, 0.55), 20.0, "hessian", 1.0)
			W.basket(tm, on.call(0.86, 0.72), "cloth", r, 1.3)
			for q in 5:      # bundles of it stood against the hurdle to dry, one fallen over
				_note(0, "sheaf", _turned(on.call(0.96 + 0.062 * q, 0.34 + 0.16 * (q % 2)), r.randf() * 360.0, r.randf_range(0.66, 0.84), Vector2(r.randfn(0, 5), r.randfn(0, 5))))
			_note(0, "sheaf", _turned(on.call(1.02, 1.25, 0.16), rad_to_deg(yaw) + 62.0, 0.72, Vector2(84, 0)))
			W.rope_coil(tm, on.call(0.78, 1.25), 0.20, 4)
		1:      # pegs and ropes for the gourds
			var rail := [on.call(0.10, 0.62), on.call(0.78, 0.66)]      # tethers, washed and hung up by length
			for q in 2:
				Kit.limb(tm, [rail[q] - Vector3(0, 0.4, 0), rail[q] + Vector3(0.02, 0.8, 0), rail[q] + Vector3(r.randfn(0, 0.05), 1.72, 0)], 0.062, 0.046, "timber_old", 5961 + q, 10, 0.12, 0.3)
			var ra: Vector3 = rail[0] + Vector3(0, 1.50, 0.06)
			var rb: Vector3 = rail[1] + Vector3(0, 1.46, 0.06)
			Kit.limb(tm, [ra - (rb - ra) * 0.10, ra.lerp(rb, 0.5) - Vector3(0, 0.03, 0), rb + (rb - ra) * 0.10], 0.034, 0.026, "timber_old", 5963, 8, 0.08, 0.2)
			for q in 5:
				W.hanging_coil(tm, ra.lerp(rb, 0.12 + 0.19 * q) + Vector3(0, -0.02, 0.05), [0.24, 0.17, 0.21, 0.14, 0.19][q])
			W.rope_coil(tm, on.call(0.70, 0.60), 0.28, 6)
			W.rope_coil(tm, on.call(0.94, 0.72), 0.20, 4)
			for q in 9:
				var p: Vector3 = on.call(1.0 + r.randfn(0, 0.07), 1.05 + r.randfn(0, 0.14), 0.03)
				var s := Vector3.RIGHT.rotated(Vector3.UP, r.randfn(0.6, 0.5)) * 0.24
				Kit.limb(tm, [p - s, p + s], 0.022, 0.012, "timber_old", 5970 + q, 6, 0.1)
			# and a gourd being netted: pegged to a bench, half its cords tied
			var seat: Vector3 = on.call(0.30, 2.55)
			F.bench(tm, seat, rad_to_deg(yaw) + 28.0, 1.5)
			W.bucket(tm, on.call(0.10, 2.0), false)
			W.basket(tm, on.call(0.58, 2.15), "yarn", r, 1.05)
			var neck: Vector3 = seat + Vector3(0.10, 0.62, 0.0)
			_note(1, "gourd", Transform3D(Basis(Vector3.UP, 1.1).scaled(Vector3.ONE * 0.95), neck))
			Kit.rope(tm, seat + Vector3(0.10, 0.44, 0.0), neck, 0.0, 0.010, "rope", 3)
			for q in 9:
				var g := TAU * q / 9.0
				var low_ := neck + Vector3(cos(g) * (0.52 + 0.10 * (q % 3)), -0.16 - 0.05 * (q % 2), sin(g) * (0.52 + 0.10 * (q % 2)))
				Kit.rope(tm, neck + Vector3(cos(g) * 0.04, 0.02, sin(g) * 0.04), seat + (Vector3(clampf(cos(g) * 0.7, -0.62, 0.62), 0.47, signf(sin(g)) * 0.17)).rotated(Vector3.UP, deg_to_rad(rad_to_deg(yaw) + 28.0)), 0.03, 0.007, "rope", 7)
		2:      # yards for the next leaves, one of them on the trestles
			Things.horses(tm, on.call(1.30, 1.9), rad_to_deg(yaw) + 74.0, 5977)
			Things.boards(tm, on.call(0.86, 1.05), rad_to_deg(yaw) + 90.0, 0.6, 2, 1.7, 5975)
			W.rope_coil(tm, on.call(0.60, 0.62), 0.22, 5)
		3:
			F.barrel(tm, on.call(0.70, 0.55), false)
			W.sack(tm, on.call(0.95, 0.52), -14.0, "hessian", 0.95)
	Things.chips(tm, on.call(1.0, 1.5), 1.5, 70, 5980 + k)


## From the road to the door: whoever lives here is tired of the mud. Flags out of the field at the hull and the rigged house,
## boards on sleepers at the other two, trodden in crooked, some gone.
static func _dry_feet(tm: TownMesh, h: Callable, k: int) -> void:
	var r := J.dice(5700 + k)
	var c := ReachPlaces.at("farm_e%d" % k)
	var ways := ReachPlaces.TRODDEN.filter(func(e: Array) -> bool: return e[0] == "farm_e%d" % k)
	_laid(tm, h, c, ways[0][1], k, 0.12 if k % 2 == 0 else 0.26, [0.45, 0.5, 0.6, 0.9][k], r)      # (its doorstep is there already)
	_laid(tm, h, c, ways[4 if k != 2 else 3][1], k, 0.62 if k == 0 else 0.42 if k == 3 else 0.30, 2.4 if k == 0 else 0.7 if k % 2 else 3.4, r)      # and to where they work


static func _laid(tm: TownMesh, h: Callable, c: Vector2, way: Array, k: int, t: float, gone: float, r: RandomNumberGenerator) -> void:
	var t0 := t
	var bend := func(t: float) -> Vector2:
		return c + (way[0] as Vector2).lerp(way[1], t).lerp((way[1] as Vector2).lerp(way[2], t), t)
	var long := 0.0
	for q in 20:
		long += (bend.call(q / 20.0) as Vector2).distance_to(bend.call((q + 1) / 20.0))
	var side := 1.0
	while t < 1.0 - gone / long:
		var p: Vector2 = bend.call(t)
		var d := ((bend.call(t + 0.02) as Vector2) - p).normalized()
		var n := d.orthogonal()
		var step := 0.30
		if k % 2 == 0:
			var size := Vector3(r.randf_range(0.40, 0.66), 0.24, r.randf_range(0.34, 0.52))
			p += n * (side * r.randf_range(0.05, 0.16))
			Stones.block(tm, Kit.on(h, p.x, p.y, -0.078 + r.randf_range(-0.012, 0.012)), size, "hearth_dark_cut" if r.randf() < 0.7 else "slab_stone_cut", Vector3(r.randfn(0, 1.6), rad_to_deg(atan2(-d.y, d.x)) + r.randfn(0, 16), r.randfn(0, 1.6)), 4, 0.16)
			if r.randf() < 0.45:      # a small one set beside it where the big ones left a gap
				var q := p - n * (side * r.randf_range(0.42, 0.52)) + d * r.randf_range(-0.15, 0.2)
				Stones.block(tm, Kit.on(h, q.x, q.y, -0.082), Vector3(r.randf_range(0.18, 0.30), 0.24, r.randf_range(0.16, 0.26)), "slab_stone_cut", Vector3(0, r.randf() * 90.0, 0), 3, 0.2)
			for q in 3:      # turf and dirt have crept up its edges
				var a := r.randf() * TAU
				var g := p + Vector2(cos(a) * size.x, sin(a) * size.z) * 0.58
				_note(k, "wild_tuft", Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * r.randf_range(0.4, 0.8)), Kit.on(h, g.x, g.y)))
			side = -side
			step = size.x + r.randf_range(0.04, 0.16)
		else:
			step = 0.19
			if r.randf() > 0.09:
				var wide := r.randf_range(0.40, 0.52)
				var a := p - n * wide + d * r.randfn(0, 0.025)
				var b := p + n * (wide + r.randfn(0, 0.03)) + d * r.randfn(0, 0.025)
				J.beam(tm, Kit.on(h, a.x, a.y, 0.055 + r.randfn(0, 0.004)), Kit.on(h, b.x, b.y, 0.055 + r.randfn(0, 0.004)), r.randf_range(0.145, 0.178), 0.036, ["timber_old", "timber_old", "timber_fresh", "weathered_red"][r.randi() % 4 if r.randf() < 0.5 else 0], 5720 + int(t * 900.0), {"arris": 0.008, "up": Vector3.UP})
		t += step / long
	if k % 2:
		for s: float in [-0.30, 0.30]:      # the two it lies on, half sunk
			var from := t0 - 0.02
			while from < 1.0 - gone / long - 0.03:
				var to := minf(from + 1.9 / long, 1.0 - gone / long + 0.01)
				var line := PackedVector3Array()
				for q in 5:
					var p: Vector2 = bend.call(lerpf(from, to, q / 4.0))
					var d := ((bend.call(lerpf(from, to, q / 4.0) + 0.02) as Vector2) - p).normalized().orthogonal()
					line.append(Kit.on(h, p.x + d.x * s, p.y + d.y * s, 0.0))
				J.sweep(tm, line, 0.10, 0.075, "timber_old", 5760 + int(from * 90.0 + s * 9.0), {"arris": 0.014})
				from = to


## A wheel cut from a fallen block: never quite round, hollowed along its rim by forty years of hoes, a bite out of it, wet and rusty below.
static func _grindstone(tm: TownMesh, r: RandomNumberGenerator) -> void:
	var hub := Vector3(0, 0.70, 0)
	var ph := r.randf() * TAU
	var girth := func(a: float) -> float:
		return 0.385 + 0.007 * sin(a * 2.0 + ph) + 0.004 * sin(a * 5.0 - ph) - 0.050 * exp(-pow(wrapf(a - 2.2, -PI, PI) / 0.16, 2.0)) - 0.022 * exp(-pow(wrapf(a + 0.9, -PI, PI) / 0.10, 2.0))
	# once round from the axle up one face, over the hollow rim and down the other
	var across := [[-0.066, 0.05], [-0.082, 0.34], [-0.086, 0.72], [-0.080, 0.93], [-0.064, 0.995], [-0.040, 0.972], [0.0, 0.950], [0.044, 0.975], [0.066, 1.0], [0.084, 0.94], [0.086, 0.70], [0.080, 0.34], [0.066, 0.05]]
	var on := func(u: float, v: int) -> Vector3:
		var e: Array = across[v]
		var a := u * TAU
		var far: float = float(girth.call(a)) * float(e[1]) + (0.005 * sin(a * 23.0 + ph) * sin(a * 9.0) if float(e[1]) > 0.9 else 0.0)
		var chip := 0.010 * maxf(0.0, sin(a * 13.0 + ph * 2.0 + float(e[0]) * 20.0) - 0.55) * smoothstep(0.85, 1.0, float(e[1]))
		return hub + Vector3(float(e[0]) - signf(float(e[0])) * chip + 0.006 * sin(a + ph) * float(e[1]), sin(a) * far, cos(a) * far)
	var n := 64
	var last := across.size() - 1
	for v in last:      # its faces as they were split from the block, the grit running straight through; only the rim goes round
		var flat := v < 3 or v >= last - 3
		for q in n:
			var p := []
			var uv := []
			var ns := []
			for e: Array in [[q, v], [q, v + 1], [q + 1, v + 1], [q + 1, v]]:
				var at: Vector3 = on.call(float(e[0]) / n, e[1])
				var du: Vector3 = on.call((e[0] + 1.0) / n, e[1]) - on.call((e[0] - 1.0) / n, e[1])
				var dv: Vector3 = on.call(float(e[0]) / n, mini(int(e[1]) + 1, last)) - on.call(float(e[0]) / n, maxi(int(e[1]) - 1, 0))
				var nrm := du.cross(dv).normalized()
				nrm *= signf(nrm.dot(Vector3(float(across[e[1]][0]) * 3.0, at.y - hub.y, at.z)))
				p.append(at)
				ns.append(nrm)
				uv.append(Vector2(at.z, at.y) if flat else Vector2(float(e[0]) / n * 2.4, at.x + 3.0))
			tm.quad(p[0], p[1], p[2], p[3], "slab_stone", uv, ns)
	tm.tube([hub - Vector3(0.34, 0, 0), hub + Vector3(0.38, 0, 0)], [0.022, 0.022], "iron_rust", 9)
	for s: float in [-1.0, 1.0]:      # wedged on with slips of oak
		for q in 4:
			var g := TAU * q / 4.0 + 0.4
			J.beam(tm, hub + Vector3(s * 0.07, cos(g) * 0.034, sin(g) * 0.034), hub + Vector3(s * 0.112, cos(g) * 0.030, sin(g) * 0.030), 0.034, 0.016, "timber_old", 4990 + q, {"arris": 0.003})
	tm.tube([hub + Vector3(0.37, 0, 0), hub + Vector3(0.40, 0.09, 0.02), hub + Vector3(0.39, 0.20, 0.04)], [0.016, 0.014, 0.014], "iron_rust", 8)
	tm.tube([hub + Vector3(0.38, 0.195, 0.04), hub + Vector3(0.45, 0.20, 0.04), hub + Vector3(0.53, 0.20, 0.04)], [0.018, 0.024, 0.019], "timber_old", 9)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			J.beam(tm, Vector3(sx * 0.25, -0.08, sz * 0.44), Vector3(sx * 0.215, 0.80, -sz * 0.04), 0.078, 0.060, "timber_old", 4994 + int(sx + sz * 3.0), {"up": Vector3.RIGHT, "arris": 0.013})
		J.beam(tm, Vector3(sx * 0.27, 0.27, -0.45), Vector3(sx * 0.27, 0.29, 0.45), 0.080, 0.040, "timber_old", 5002 + int(sx), {"up": Vector3.RIGHT, "arris": 0.010})
	# the trough it turns in is the end of a hollow log
	J.sheet(tm, 12, 10, "log_bark", Vector3.DOWN, Vector2(0.9, 0.7), func(u: float, v: float) -> Vector3:
		var a := lerpf(-1.75, 1.75, u)
		return Vector3(sin(a) * 0.185, 0.335 - cos(a) * 0.165, lerpf(-0.46, 0.46, v) + 0.014 * sin(a * 5.0)))
	J.sheet(tm, 12, 4, "wood_dark", Vector3.UP, Vector2(0.9, 0.7), func(u: float, v: float) -> Vector3:
		var a := lerpf(-1.75, 1.75, u)
		return Vector3(sin(a) * 0.155, 0.335 - cos(a) * 0.135, lerpf(-0.45, 0.45, v)))
	for s: float in [-1.0, 1.0]:
		J.beam(tm, Vector3(-0.155, 0.275, s * 0.43), Vector3(0.155, 0.275, s * 0.43), 0.19, 0.03, "timber_old", 5006 + int(s), {"up": Vector3.BACK, "arris": 0.006})
	tm.box(Vector3(0, 0.325, 0), Vector3(0.29, 0.008, 0.84), "still_water", Vector3.ZERO, false)
	tm.add_shape(TownMesh.box_shape(Vector3(0.6, 1.1, 0.95)), Transform3D(Basis(), Vector3(0, 0.55, 0)), "stone")


## The leaf-weaver's: a rail with great leaves hung on it to dry, edge over edge.
static func _leaf_screen(tm: TownMesh, h: Callable, line: Array) -> void:
	var r := J.dice(5941)
	var tops := []
	for p: Vector2 in line:
		var at := Kit.on(h, p.x, p.y)
		Kit.limb(tm, [at - Vector3(0, 0.4, 0), at + Vector3(0.03, 0.9, 0), at + Vector3(r.randfn(0, 0.04), 1.92, r.randfn(0, 0.04))], 0.070, 0.050, "timber_old", 5942 + tops.size(), 10, 0.10, 0.3)
		tops.append(at + Vector3(0, 1.74, 0.07))
	for k in 2:
		var a: Vector3 = tops[k]
		var b: Vector3 = tops[k + 1]
		var d := (b - a).normalized()
		Kit.limb(tm, [a - d * 0.25, a.lerp(b, 0.5) - Vector3(0, 0.05, 0), b + d * 0.25], 0.036, 0.028, "timber_old", 5946 + k, 8, 0.07, 0.2)
		for e: Vector3 in [a, b]:
			Stall.lash(tm, e - Vector3(0, 0, 0.05), Vector3.UP, 0.066, r, 3, 0.010, false)
		for q in 4:
			if k == 1 and q == 2:
				continue      # one has been taken for the loom
			var t := (q + 0.55) / 4.0
			_note(2, "cutleaf", Transform3D(Basis(Vector3.UP, -atan2(d.z, d.x) + PI * 0.5 + r.randfn(0, 0.10)).scaled(Vector3(1.0, r.randf_range(0.82, 1.0), 0.86)), a.lerp(b, t) - Vector3(0, 0.05 + 0.05 * sin(t * PI), 0)))


## The root-washers': what is left of a mainsail, tied up between ship's ribs.
static func _sail_screen(tm: TownMesh, h: Callable, line: Array) -> void:
	var r := J.dice(5951)
	var posts := []
	for k in 5:
		var t := k * 0.5
		var p := (line[mini(int(t), 1)] as Vector2).lerp(line[mini(int(t), 1) + 1], t - mini(int(t), 1))
		var at := Kit.on(h, p.x, p.y)
		var tall := r.randf_range(1.55, 2.0)
		Kit.limb(tm, [at - Vector3(0, 0.4, 0), at + Vector3(0, tall * 0.4, -0.16), at + Vector3(0, tall * 0.75, -0.14), at + Vector3(r.randfn(0, 0.05), tall, 0.0)], 0.092, 0.056, "timber_old", 5952 + k, 11, 0.13, 0.4, 0.2, 0.4)
		posts.append(at + Vector3(0, 0, -0.03))
	for face: float in [1.0]:
		J.sheet(tm, 64, 16, "old_sail", Vector3(0, 0, face), Vector2(5.3, 1.45), func(u: float, v: float) -> Vector3:
			var x := clampf(u * 4.0, 0.0, 3.999)
			var k := int(x)
			var f := x - k
			var slack := sin(f * PI)
			var low := 0.16 + 0.10 * sin(u * 17.0) + 0.06 * sin(u * 53.0) + 0.34 * smoothstep(0.80, 1.0, u)      # its foot is in rags
			return (posts[k] as Vector3).lerp(posts[k + 1], f) + Vector3(0.0, lerpf(1.48 - 0.13 * slack, low, v), 0.10 * slack * (0.4 + sin(v * PI)) + 0.02 * sin(u * 40.0 + v * 3.0)), true)
	for k in 5:
		for y: float in [1.44, 0.62] if k in [0, 4] else [1.44]:
			Stall.lash(tm, (posts[k] as Vector3) + Vector3(0, y, -0.05), Vector3.UP, 0.098, r, 2, 0.009, false)


## Two crossed pairs of legs with a pole laid in them, half sawn through; what has come off it lies underneath.
static func _sawhorse(tm: TownMesh, h: Callable, k: int, c: Vector2, seed_value: int) -> void:
	var r := J.dice(seed_value)
	var at := _at(h, k, c.x, c.y)
	tm.push_at(at, r.randf() * 360.0)
	for x: float in [-0.36, 0.36]:
		for s: float in [-1.0, 1.0]:
			J.beam(tm, Vector3(x + s * 0.022, -0.05, s * 0.33), Vector3(x + s * 0.022, 0.84, -s * 0.21), 0.075, 0.045, "timber_old", seed_value + int(x * 9.0 + s * 2.0), {"arris": 0.009, "up": Vector3.RIGHT})
		tm.tube([Vector3(x - 0.06, 0.52, 0), Vector3(x + 0.06, 0.52, 0)], [0.014, 0.014], "iron", 6)
	for s: float in [-1.0, 1.0]:
		J.beam(tm, Vector3(-0.44, 0.20, s * 0.20), Vector3(0.44, 0.22, s * 0.20), 0.06, 0.03, "timber_old", seed_value + 8 + int(s), {"arris": 0.007, "up": Vector3.UP})
	_round(tm, Vector3(0.10, 0.615, 0), 0.02, 0.02, 0.86, 0.082, r)
	J.beam(tm, Vector3(0.55, 0.755, -0.05), Vector3(0.55, 0.755, 0.05), 0.008, 0.05, "wood_dark", seed_value + 11, {"arris": 0.001})      # as far as the saw has got
	for q in 3:
		var p := Vector3(0.75 + r.randf_range(-0.12, 0.45), 0.055, r.randfn(0, 0.35))
		_round(tm, p, r.randf() * TAU, r.randfn(0, 0.04), r.randf_range(0.13, 0.20), r.randf_range(0.07, 0.085), r)
	tm.add_shape(TownMesh.box_shape(Vector3(1.0, 0.8, 0.5)), Transform3D(Basis(), Vector3(0, 0.4, 0)), "timber")
	tm.pop()
	for q in 46:      # sawdust in crumbs, and bark
		var d := Vector2.RIGHT.rotated(r.randf() * TAU) * absf(r.randfn(0, 0.42))
		var p := Kit.on(h, at.x + d.x, at.z + d.y, 0.008)
		var b := Vector3.RIGHT.rotated(Vector3.UP, r.randf() * TAU) * r.randf_range(0.012, 0.045)
		J.beam(tm, p - b, p + b + Vector3(0, r.randfn(0, 0.004), 0), r.randf_range(0.010, 0.034), r.randf_range(0.003, 0.008), "log_cleft" if q % 3 else "log_bark", seed_value + 12 + q, {"arris": 0.002, "parts": 1})


## Where the turf stops and bare earth begins (the painted land says where): tussocks across the edge, small stones in the earth.
static var _land: Image
const TURF := [[Color(0.80, 1.02, 0.68), Color(1.10, 1.05, 0.72)], [Color(0.95, 1.06, 0.66), Color(1.16, 1.05, 0.72)], [Color(1.05, 1.06, 0.70), Color(1.28, 1.08, 0.78)], [Color(1.20, 1.04, 0.66), Color(1.42, 1.14, 0.80)]]
static func _edges(k: int, h: Callable) -> void:
	if _land == null:
		_land = load(ReachShape.LAND + "east_paint.res")
	var r := J.dice(5050 + k)
	var c := ReachPlaces.at("farm_e%d" % k)
	var drift := FastNoiseLite.new()
	drift.seed = 77 + k
	drift.frequency = 0.16
	var n := [0, 0, 0, 0]
	for q in 46000:
		var p := c + Vector2(r.randf_range(-29.0, 29.0), r.randf_range(-27.0, 27.0))
		var i := clampi(roundi(p.x - ReachShape.FROM), 1, _land.get_width() - 2)
		var j := clampi(roundi(p.y - ReachShape.BACK), 1, _land.get_height() - 2)
		var bare := _land.get_pixel(i, j).r
		if (bare < 0.04 and not ReachPlaces.in_field(p, 4.6)) or soil(p) > 0.0 or ReachPlaces.in_home(p):
			continue
		var thick := drift.get_noise_2d(p.x, p.y)
		var at := Vector3(p.x, h.call(p.x, p.y), p.y)
		var tilt := Basis.from_euler(Vector3(r.randfn(0, 0.06), r.randf() * TAU, r.randfn(0, 0.06)))
		var headland := ReachPlaces.in_field(p, 4.6)      # nobody hoes the strip the beast is turned on
		if headland and n[3] < 2500 and r.randf() < 0.10 + smoothstep(-0.12, 0.16, drift.get_noise_2d(p.x * 1.9 - 50.0, p.y * 1.9)):
			n[3] += 1
			_note(k, "wild_tuft", Transform3D(tilt.scaled(Vector3.ONE * r.randf_range(0.7, 1.5)), at))
		elif bare < 0.62 and n[0] < 3400 and r.randf() < 0.72 + 1.4 * thick:
			n[0] += 1
			_note(k, "wild_tuft", Transform3D(tilt.scaled(Vector3.ONE * r.randf_range(0.6, 1.25) * (1.15 - 0.6 * bare)), at))
		elif bare > 0.08 and n[2] < 560 and r.randf() < (0.30 if NOOK[k].any(func(w: Vector2) -> bool: return (c + w + Vector2(0, 1.6)).distance_squared_to(p) < 5.0) else 0.004) + 0.9 * smoothstep(0.22, 0.36, drift.get_noise_2d(p.x * 1.7 + 90.0, p.y * 1.7)):      # straw blown together, twigs, rags of flags
			n[2] += 1
			_note(k, "wisp", Transform3D(tilt.scaled(Vector3.ONE * r.randf_range(0.35, 1.1)), at + Vector3(0, 0.004, 0)))
		elif bare > 0.4 and n[1] < 260 and r.randf() < 0.9 * smoothstep(0.08, 0.35, -thick):
			n[1] += 1
			_note(k, "shingle", Transform3D(tilt.scaled(Vector3.ONE * r.randf_range(0.7, 1.5)), at - Vector3(0, 0.004, 0)))
	for e: Array in _plots(k):
		var plot: Dictionary = e[1]
		for q in 900:      # lumps the share has thrown out where it was lifted and turned
			var ends := r.randf() < 0.72
			var p := Vector2(r.randf_range(-1.0, 1.0) * (plot.half.x + 0.6), (1.0 if r.randf() < 0.5 else -1.0) * (plot.half.y + r.randf_range(-1.6, 0.9)))
			if not ends:
				p = Vector2((1.0 if r.randf() < 0.5 else -1.0) * (plot.half.x + r.randf_range(-1.2, 0.8)), r.randf_range(-1.0, 1.0) * plot.half.y)
			var in_ := Farm._inside(plot, p)
			if in_ > 0.62 or r.randf() > (0.44 if in_ > 0.14 else 0.03):
				continue
			var w := Farm._in(plot, p)
			_note(k, "clod", Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * r.randf_range(0.55, 1.35)), Vector3(w.x, h.call(w.x, w.y) - 0.006, w.y)))
		for q in 60:      # and what has seeded itself beyond the fence
			var over: float = SOWN[e[2]][3]
			var s := 1.0 if r.randf() < 0.5 else -1.0
			var p := Vector2(r.randf_range(-1.0, 1.0) * plot.half.x, s * (plot.half.y + over + r.randf_range(0.5, 1.3))) if r.randf() < 0.6 else Vector2(s * (plot.half.x + over + r.randf_range(0.4, 1.0)), r.randf_range(-0.9, 0.9) * plot.half.y)
			if e[0] == "sailleaf" or q % 6 or Farm._inside(plot, p) > 0.0:
				continue
			var w := Farm._in(plot, p)
			_note(k, e[0], Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * r.randf_range(0.42, 0.8)), Vector3(w.x, h.call(w.x, w.y) - 0.02, w.y)))


## Stones off the field, thrown on a heap at its corner year after year.
static func _clearing(tm: TownMesh, h: Callable, at: Vector3, seed_value: int) -> void:
	Kit.rubble(tm, h, Vector2(at.x, at.z), 1.5, 22, 0.34, seed_value)
	var r := J.dice(seed_value)
	for q in 9:
		var a := r.randf() * TAU
		var d := absf(r.randfn(0, 0.45))
		Stones.block(tm, at + Vector3(cos(a) * d, 0.16 + 0.34 * maxf(0.0, 1.0 - d / 0.8), sin(a) * d), Vector3(r.randf_range(0.26, 0.5), r.randf_range(0.2, 0.36), r.randf_range(0.26, 0.44)), "boulder", Vector3(r.randfn(0, 16), r.randf() * 180.0, r.randfn(0, 16)), 4, 0.2)


## A stone nobody could shift, with what the plough turned up thrown against it.
static func _great_stone(tm: TownMesh, h: Callable, at: Vector2, s: float, seed_value: int) -> void:
	var r := J.dice(seed_value)
	var p := Kit.on(h, at.x, at.y)
	for e: Array in [[0.0, 0.0, 1.55, 1.30, 1.25, 0.52], [0.72, 0.30, 1.05, 0.72, 0.90, 0.24], [-0.58, 0.48, 0.80, 0.55, 0.85, 0.16]]:
		Stones.block(tm, p + Vector3(e[0], e[5], e[1]) * s, Vector3(e[2], e[3], e[4]) * s, "boulder", Vector3(r.randfn(0, 9), r.randf() * 180.0, r.randfn(0, 11)), 7, 0.24)
	tm.add_shape(TownMesh.cyl_shape(0.75 * s, 1.1 * s), Transform3D(Basis(), p + Vector3(0, 0.5 * s, 0)), "stone")
	for q in 15:
		var a := r.randf() * TAU
		var d := s * r.randf_range(0.95, 1.30)
		var on := Kit.on(h, at.x + cos(a) * d, at.y + sin(a) * d, 0.05)
		Stones.block(tm, on, Vector3(r.randf_range(0.14, 0.42), r.randf_range(0.12, 0.28), r.randf_range(0.14, 0.34)), "boulder", Vector3(r.randfn(0, 14), r.randf() * 180.0, r.randfn(0, 14)), 4, 0.2)
	for q in 26:
		var a := r.randf() * TAU
		var d := s * r.randf_range(0.9, 1.5)
		tm.herb(["tussock", "meadow", "nettle", "dock", "spikes"][r.randi() % 5], Kit.on(h, at.x + cos(a) * d, at.y + sin(a) * d, -0.03), r.randf_range(0.5, 1.05), r.randf() * TAU, Color(0.84, 0.86, 0.62))


## A rope from up there to an anchor in the ground beside it.
static func _tie_down(tm: TownMesh, h: Callable, from: Vector3, x: float, z: float, seed_value: int, staked := false) -> void:
	var foot := Kit.on(h, x, z, 0.08)
	var away := rad_to_deg(atan2(-(from.z - z), from.x - x))
	var ring := Farm.anchor(tm, foot, away, 0.9, seed_value) if not staked else Farm.stake(tm, foot, away, seed_value)
	Kit.rope(tm, from, ring, 0.05, 0.016, "rope", 8)
	var back := Vector3(ring.x - from.x, 0, ring.z - from.z).normalized()
	W._bound(tm, ring, 0.022, 3, "rope", 0.014)
	var tail := [ring, ring + back * 0.04 - Vector3(0, 0.16, 0)]      # what is left over hangs down and lies in the grass
	for q in 6:
		var p := ring + back * (0.06 + 0.11 * q) + back.cross(Vector3.UP) * (0.07 * sin(q * 1.5 + seed_value))
		tail.append(Kit.on(h, p.x, p.z, 0.03))
	tm.tube(tail, tail.map(func(_p: Vector3) -> float: return 0.014), "rope", 5)


static func _stook(k: int, at: Vector3, h: Callable, r: RandomNumberGenerator) -> void:      # sheaves set up leaning on each other
	var n := r.randi_range(4, 5)
	var turn := r.randf() * 360.0
	for q in n:
		var a := deg_to_rad(turn + 360.0 * q / n)
		var d := Vector3(cos(a), 0, sin(a))
		var p := at + d * r.randf_range(0.34, 0.44)
		p.y = float(h.call(p.x, p.z)) - 0.02
		var lean := Basis(d.cross(Vector3.UP).normalized(), deg_to_rad(r.randf_range(13.0, 19.0)))
		_note(k, "sheaf", Transform3D(lean * Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * r.randf_range(0.92, 1.14)), p))


# ---------------------------------------------------------------- the four

static func _pennon_farm(tm: TownMesh, h: Callable) -> void:
	var r := J.dice(4100)
	for e: Array in [[1.6, -6.6, 1.0, 1], [5.4, -1.4, 0.82, 2]]:
		var at := _at(h, 0, e[0], e[1])
		var top := Farm.rick(tm, at, e[2], 4100 + e[3], "reed_mauve")
		_tie_down(tm, h, top, at.x + 2.5, at.z - 1.5, 4110 + e[3], e[3] == 2)
	for p: Array in [[-3.2, -12.6], [-6.4, -13.3], [-9.3, -12.2], [-12.6, -13.0], [-5.0, -15.4], [-10.8, -15.1]]:
		_stook(0, _at(h, 0, p[0] + r.randfn(0, 0.2), p[1] + r.randfn(0, 0.2)), h, r)
	Farm.cart(tm, _at(h, 0, -15.8, -14.4), 24.0, 4121, func(t: TownMesh, _r: RandomNumberGenerator) -> void:
		for q in 7:
			_note(0, "sheaf", t.xf * Transform3D(Basis(Vector3.BACK, deg_to_rad(-84.0 + 4.0 * (q % 3))) * Basis(Vector3.UP, q * 1.3), Vector3(-0.95 + 0.16 * (q % 2), 0.86 + 0.20 * (q / 4), -0.36 + 0.24 * (q % 4) + 0.10 * (q / 4)))), 9.0)
	Farm.plough(tm, _at(h, 0, 4.0, -11.2), 200.0, 4130)
	Farm.figurehead(tm, _at(h, 0, -14.0, 20.6), 168.0, 4140)
	Farm.figurehead(tm, _at(h, 0, 28.0, 2.6), 250.0, 4141)
	_clearing(tm, h, _at(h, 0, 3.2, 20.4), 4150)
	W.pitchfork(tm, _at(h, 0, 2.95, -5.95), 62.0, 27.0)


static func _tether_farm(tm: TownMesh, h: Callable) -> void:
	# the cart: shafts up, its wheels all but off the ground, a boulder in it and a rope to an anchor so that it is here tomorrow
	var at := _at(h, 1, 5.6, -7.4)
	Farm.cart(tm, at, 158.0, 4221, func(t: TownMesh, r: RandomNumberGenerator) -> void:
		Stones.block(t, Vector3(-0.55, 0.92, 0.05), Vector3(0.52, 0.34, 0.46), "boulder", Vector3(4, 30, -3), 4, 0.2)
		for q in 11:
			var x := -0.72 + 0.36 * (q % 5) + r.randfn(0, 0.05)
			var z := (-0.27 if q % 2 else 0.27) + r.randfn(0, 0.05)
			var y := 1.22 + 0.48 * (q / 5) + r.randfn(0, 0.06)
			_note(1, "gourd", t.xf * Transform3D(Basis.from_euler(Vector3(r.randfn(0, 0.2), r.randf() * TAU, r.randfn(0, 0.2))), Vector3(x, y, z)))
			Kit.rope(t, Vector3(x, y + 0.02, z), Vector3(x * 1.1, 0.78, signf(z) * 0.44), 0.0, 0.008, "rope", 3)
		for x: float in [-0.7, 0.0, 0.7]:      # the net over them
			var line := []
			for q in 17:
				var a := PI * q / 16.0
				line.append(Vector3(x + 0.05 * sin(q * 1.1), 1.0 + sin(a) * 1.42, -cos(a) * 0.72 * (1.0 + 0.10 * sin(a * 3.0))))
			t.tube(line, line.map(func(_p: Vector3) -> float: return 0.010), "rope", 4)
		for a: float in [0.55, 1.15, PI * 0.5, PI - 1.15, PI - 0.55]:
			var line := []
			for q in 9:
				var x := lerpf(-1.05, 1.05, q / 8.0)
				line.append(Vector3(x, 1.0 + sin(a) * (1.42 - 0.30 * pow(absf(x), 3.0)), -cos(a) * 0.72))
			t.tube(line, line.map(func(_p: Vector3) -> float: return 0.010), "rope", 4), -6.0)
	_tie_down(tm, h, at + Vector3(0, 0.62, 0), at.x + 1.6, at.z - 2.4, 4222)
	# the clothes line, held up by gourds
	var r := J.dice(4230)
	var a := _at(h, 1, 7.8, 1.6)
	var b := _at(h, 1, 17.6, 2.6)
	for e: Vector3 in [a, b]:
		Kit.limb(tm, [e - Vector3(0, 0.5, 0), e + Vector3(0.02, 0.45, 0), e + Vector3(0, 0.95, 0)], 0.055, 0.045, "timber_old", 4231 + int(e.x), 8, 0.08, 0.2)
	var line := []
	for q in 25:
		var t := q / 24.0
		line.append(a.lerp(b, t) + Vector3(0, 0.86 + 1.42 * pow(sin(PI * t), 0.5) - 0.10 * absf(sin(t * PI * 3.0)), 0))
	tm.tube(line, line.map(func(_p: Vector3) -> float: return 0.009), "rope", 5)
	for q: int in [4, 8, 12, 16, 20]:
		for s: float in [-1.0, 1.0]:
			var on: Vector3 = line[q]
			var g := on + Vector3(r.randfn(0, 0.08), r.randf_range(0.28, 0.75) + (0.35 if s > 0.0 else 0.0), s * r.randf_range(0.05, 0.16))
			Kit.rope(tm, on, g, 0.0, 0.006, "rope", 2)
			_note(1, "gourd", _turned(g, r.randf() * 360.0, r.randf_range(0.85, 1.1)))
	var n := 0
	for q: int in [3, 6, 9, 11, 14, 17, 21]:
		var p: Vector3 = line[q]
		var wide: float = [0.55, 0.9, 0.42, 0.75, 1.0, 0.5, 0.45][n]
		var drop: float = [0.62, 1.05, 0.8, 0.9, 1.15, 0.7, 0.5][n]
		var ph := r.randf() * TAU
		var along: Vector3 = ((line[q + 1] as Vector3) - p).normalized()
		J.cloth(tm, 8, 9, DYES[(n * 5 + 1) % DYES.size()], 0, Vector2(wide, drop), func(u: float, v: float) -> Vector3:
			return p + along * (u - 0.5) * wide * (1.0 - 0.06 * v) + Vector3(0, -v * drop, 0.0) + Vector3(0, 0, 0.05 * sin(u * 7.0 + ph) * v + 0.20 * v * v + 0.01), "lrb", 13.0 * n)
		for s: float in [-0.42, 0.42]:
			tm.box(p + along * s * wide + Vector3(0, 0.005, 0.006), Vector3(0.018, 0.085, 0.026), "timber_fresh", Vector3(0, 0, r.randfn(0, 7)), false)
		n += 1
	W.basket(tm, _at(h, 1, 11.4, 1.1), "cloth", r, 1.2)
	Farm.trough(tm, _at(h, 1, 2.9, -12.0), 12.0, 1.9, 4240)
	Farm.figurehead(tm, _at(h, 1, -22.4, 3.0), 60.0, 4250)
	_clearing(tm, h, _at(h, 1, 25.6, 9.0), 4260)
	var plot := ReachPlaces.plot(2, SOWN[2][1])
	for e: Vector3 in plot.rocks:
		_great_stone(tm, h, Farm._in(plot, Vector2(e.x, e.y)), e.z * 0.62, 4265 + int(e.z * 10.0))
	# under the hen-house: its anchor, and what falls out of it
	var foot := _hen_foot(h)
	var ring := Farm.anchor(tm, foot + Vector3(0, 0.05, 0), 30.0, 1.15, 4270)
	for q in 46:
		var d := absf(r.randfn(0, 0.9))
		var w := r.randf() * TAU
		var p := Kit.on(h, foot.x + cos(w) * d, foot.z + sin(w) * d, 0.02)
		var t := r.randf() * TAU
		tm.tube([p, p + Vector3(cos(t) * 0.09, 0.025, sin(t) * 0.09), p + Vector3(cos(t) * 0.2, 0.0, sin(t) * 0.2)], [0.006, 0.006, 0.003], "straw", 3)
	_hen_at = ring
	_hen = _hen_house()


static func _reefleaf_farm(tm: TownMesh, h: Callable) -> void:
	var r := J.dice(4300)
	# the curing mast
	var at := _at(h, 2, 8.6, -6.6)
	var top := 7.4
	Kit.limb(tm, [at - Vector3(0, 0.8, 0), at + Vector3(0.05, 2.6, 0.02), at + Vector3(0.02, 5.2, 0.05), at + Vector3(0.10, top, 0.04)], 0.17, 0.085, "timber_old", 4301, 14, 0.06, 0.12)
	tm.add_shape(TownMesh.cyl_shape(0.18, 4.0), Transform3D(Basis(), at + Vector3(0, 2.0, 0)), "timber")
	for q in 7:      # stones wedged round its foot
		var a := q * 0.9 + r.randfn(0, 0.1)
		Stones.block(tm, at + Vector3(cos(a) * 0.38, 0.08, sin(a) * 0.38), Vector3(0.34, 0.3, 0.28), "boulder", Vector3(r.randfn(0, 10), -rad_to_deg(a), 12), 4, 0.2)
	for y: float in [2.9, 5.4]:
		var half := 2.5 if y < 4.0 else 1.75
		var turn := Vector3(cos(0.35), 0, sin(0.35)) if y < 4.0 else Vector3(cos(0.2), 0, sin(0.2))
		var c := at + Vector3(0.0, y, 0.12)
		Kit.limb(tm, [c - turn * half + Vector3(0, r.randfn(0, 0.06), 0), c + Vector3(0, 0.03, 0), c + turn * half + Vector3(0, r.randfn(0, 0.06), 0)], 0.055, 0.045, "timber_old", 4302 + int(y), 8, 0.07, 0.15)
		W._bound(tm, at + Vector3(0.02, y, 0.05), 0.20, 5, "rope", 0.014)
		for s: float in [-1.0, 1.0]:
			Kit.rope(tm, c + turn * half * s * 0.92, at + Vector3(0.04, y + 1.25, 0.04), 0.03, 0.010, "rope", 4)
		var n := 5 if y < 4.0 else 3
		for q in n:
			var p := c + turn * half * lerpf(-0.82, 0.82, q / (n - 1.0)) - Vector3(0, 0.05, 0)
			_note(2, "cutleaf", Transform3D(Basis(Vector3.UP, -atan2(turn.z, turn.x) + PI * 0.5 + r.randfn(0, 0.20)).scaled(Vector3.ONE * r.randf_range(0.85, 1.08)), p))
	for q in 4:      # the stays, and small leaves pegged along two of them like signal flags
		var a := 0.5 + q * TAU / 4.0 + r.randfn(0, 0.12)
		var foot := Kit.on(h, at.x + cos(a) * 5.2, at.z + sin(a) * 5.2)
		var ring := foot
		if q == 1:
			ring = Farm.anchor(tm, foot + Vector3(0, 0.06, 0), -rad_to_deg(a) + 180.0, 0.85, 4310 + q)
		else:
			Kit.limb(tm, [foot + Vector3(cos(a), 0, sin(a)) * -0.10 - Vector3(0, 0.4, 0), foot + Vector3(cos(a), 0, sin(a)) * 0.12 + Vector3(0, 0.45, 0)], 0.05, 0.04, "timber_old", 4310 + q, 7, 0.08)
			ring = foot + Vector3(cos(a), 0, sin(a)) * 0.08 + Vector3(0, 0.32, 0)
		var from := at + Vector3(0.09, top - 0.5, 0.04)
		var line := Kit.rope(tm, from, ring, 0.30, 0.015, "rope", 16)
		if q % 2 == 0:
			for w in range(3, 12):
				var d := (line[w + 1] - line[w]).normalized()
				_note(2, "cutleaf", Transform3D(Basis(Vector3.UP, atan2(d.x, d.z) + r.randfn(0, 0.12)).scaled(Vector3.ONE * r.randf_range(0.36, 0.50)), line[w] - Vector3(0, 0.02, 0)))
	W._bound(tm, at + Vector3(0.09, top - 0.5, 0.04), 0.10, 6, "rope", 0.016)
	Farm.cart(tm, _at(h, 2, 3.0, -9.8), 196.0, 4321, func(t: TownMesh, q: RandomNumberGenerator) -> void:
		for n in 5:      # leaves laid flat on each other
			_note(2, "cutleaf", t.xf * Transform3D(Basis(Vector3.BACK, deg_to_rad(90.0 + q.randfn(0, 3.0))) * Basis(Vector3.UP, q.randfn(0, 0.06)).scaled(Vector3(0.9, 1.05, 0.72)), Vector3(-0.98 + q.randfn(0, 0.05), 0.80 + n * 0.045, q.randfn(0, 0.04))))
		for n in 8:      # and the last ones thrown over its sides and tail as they came, limp
			var s := 1.0 if n % 2 else -1.0
			var tip := Basis(Vector3.RIGHT, -s * q.randf_range(-0.02, 0.10)) if n < 6 else Basis(Vector3.BACK, -0.35)
			var on := Vector3(-0.66 + 0.58 * (n / 2) + q.randfn(0, 0.07), 1.24 + 0.03 * (n % 3), s * q.randf_range(0.70, 0.74)) if n < 6 else Vector3(-1.02, 1.05, -0.24 + 0.5 * (n - 6))
			_note(2, "cutleaf", t.xf * Transform3D(tip * Basis(Vector3.UP, PI * 0.5 * float(n < 6) + q.randfn(0, 0.22)).scaled(Vector3.ONE * q.randf_range(0.34, 0.50)), on)), 7.0)
	Farm.figurehead(tm, _at(h, 2, 3.8, 6.0), 250.0, 4340)
	Farm.plough(tm, _at(h, 2, -14.4, -8.8), 12.0, 4330)
	_clearing(tm, h, _at(h, 2, 3.6, 15.6), 4350)
	for q in 16:      # old leaves lie where they blew down: under the fence, round the mast, in the grass
		var p := Vector2(r.randf_range(-20.0, 6.0), r.randf_range(-7.4, -4.9)) if q < 8 else Vector2(r.randf_range(3.2, 6.4), r.randf_range(-6.0, 13.0)) if q < 12 else Vector2(r.randf_range(1.0, 9.0), r.randf_range(-13.5, -6.0))
		var flat := Kit.on(h, ReachPlaces.at("farm_e2").x + p.x, ReachPlaces.at("farm_e2").y + p.y, 0.035)
		_note(2, "cutleaf", Transform3D(Basis(Vector3.UP, r.randf() * TAU) * Basis(Vector3.BACK, PI * 0.5 + r.randfn(0, 0.05)).scaled(Vector3(0.7, 1.0, 1.0) * r.randf_range(0.34, 0.62)), flat))
	var coil := _at(h, 2, 7.4, -8.2)
	W.rope_coil(tm, coil, 0.25, 5)
	# behind the house: bees, rain off the roof, and whatever was being done when the light went
	Farm.skeps(tm, _at(h, 2, 23.4, 1.6), 196.0, 3, 4360)
	F.barrel(tm, _at(h, 2, 14.6, 0.9))
	W.basket(tm, _at(h, 2, 16.3, 1.5), "herbs", r, 1.3)
	W.bucket(tm, _at(h, 2, 19.9, 1.9), true)
	F.bench(tm, _at(h, 2, 12.2, 1.9), 70.0, 1.3)


static func _farthing_farm(tm: TownMesh, h: Callable) -> void:
	var r := J.dice(4400)
	# a ship's boat with a sprung strake, too old for the air and good enough to wash roots in
	var at := _at(h, 3, 4.6, -6.4)
	_old_boat(tm, at, 28.0, 4401)
	tm.push_at(at, 28.0)
	for q in 9:
		_note(3, "keel", tm.xf * _turned(Vector3(-1.0 + 0.27 * q + r.randfn(0, 0.05), 0.46 + r.randfn(0, 0.02), r.randfn(0, 0.16)), r.randf() * 360.0, r.randf_range(0.5, 0.68), Vector2(r.randfn(0, 14), r.randfn(0, 14))))
	tm.pop()
	# washed, they dry keel up on a rack of spars
	var rack := _at(h, 3, 9.6, -3.2)
	tm.push_at(rack, -12.0)
	for x: float in [-1.7, 1.7]:
		for s: float in [-1.0, 1.0]:
			Kit.limb(tm, [Vector3(x, -0.3, s * 0.62), Vector3(x + r.randfn(0, 0.02), 0.5, s * 0.34), Vector3(x + r.randfn(0, 0.03), 1.06, s * -0.10)], 0.042, 0.034, "timber_old", 4410 + int(x * 3.0 + s), 7, 0.08, 0.1)
		Stall.lash(tm, Vector3(x, 0.90, 0), Vector3.BACK, 0.07, r, 4, 0.011, false)
	for e: Array in [[0.36, 0.50], [0.36, 0.33], [0.36, -0.33], [0.36, -0.50], [0.68, 0.32], [0.68, 0.16], [0.68, -0.16], [0.68, -0.32]]:
		Kit.limb(tm, [Vector3(-2.0, e[0] + r.randfn(0, 0.008), e[1]), Vector3(0, e[0] - 0.012, e[1]), Vector3(2.0, e[0] + r.randfn(0, 0.008), e[1])], 0.028, 0.025, "timber_old", 4420 + int(e[0] * 50.0 + e[1] * 31.0), 7, 0.06, 0.1)
	for x: float in [-1.7, 1.7]:      # what the spars lie on
		for e: Array in [[0.325, 0.58], [0.645, 0.40]]:
			J.beam(tm, Vector3(x, e[0], -float(e[1])), Vector3(x, e[0], e[1]), 0.05, 0.05, "timber_old", 4440 + int(x + float(e[0]) * 9.0), {"arris": 0.01})
	for e: Array in [[0.36, 0.415, 6], [0.68, 0.24, 5]]:      # in pairs of spars the roots lie as in a gutter, keel up
		for q: int in e[2]:
			for s: float in [-1.0, 1.0]:
				var big := r.randf_range(0.40, 0.56)
				_note(3, "keel", tm.xf * _turned(Vector3(lerpf(-1.45, 1.45, (q + 0.5) / e[2]) + r.randfn(0, 0.05), float(e[0]) + 0.018 + 0.055 * big, s * float(e[1])), 90.0 + (180.0 if r.randf() < 0.45 else 0.0) + r.randfn(0, 7.0), big, Vector2(r.randfn(0, 2.5), r.randfn(0, 2.5))))
	tm.add_shape(TownMesh.box_shape(Vector3(4.0, 0.95, 1.1)), Transform3D(Basis(), Vector3(0, 0.48, 0)), "timber")
	tm.pop()
	for q in 26:      # and a heap as they came
		var d := absf(r.randfn(0, 0.5))
		var a := r.randf() * TAU
		var p := _at(h, 3, 1.4 + cos(a) * d, -9.0 + sin(a) * d)
		_note(3, "keel", _turned(p + Vector3(0, 0.06 + 0.42 * maxf(0.0, 1.0 - d / 0.85), 0), r.randf() * 360.0, r.randf_range(0.55, 0.8), Vector2(r.randfn(0, 16), r.randfn(0, 16))))
	var top := Farm.rick(tm, _at(h, 3, 20.0, -4.6), 0.72, 4431, "reed_mauve")
	_tie_down(tm, h, top, ReachPlaces.at("farm_e3").x + 22.0, ReachPlaces.at("farm_e3").y - 6.2, 4432)
	for p: Array in [[20.6, -9.4], [22.6, -11.0], [20.3, -12.6]]:
		_stook(3, _at(h, 3, p[0], p[1]), h, r)
	Farm.skeps(tm, _at(h, 3, -3.0, -11.6), 176.0, 4, 4440)
	Farm.figurehead(tm, _at(h, 3, 2.0, 18.6), 190.0, 4450)
	Farm.plough(tm, _at(h, 3, -12.0, -9.6), 170.0, 4460)
	_clearing(tm, h, _at(h, 3, 1.1, 6.4), 4470)
	W.bucket(tm, _at(h, 3, 5.9, -4.3), true)


# ---------------------------------------------------------------- a boat, and a hen-house

## Clinker built, four metres, water in her: x runs from stern to stem.
static func _old_boat(tm: TownMesh, at: Vector3, yaw: float, seed_value: int) -> void:
	var r := J.dice(seed_value)
	tm.push_at(at, yaw, Vector3(4.0, 0, 1.5))
	var half := 2.05
	# a point on her side: a from the keel 0 to the gunwale 1, t from stern -1 to stem 1
	var hull := func(a: float, t: float) -> Vector3:
		var full := pow(maxf(1.0 - pow(absf(t), 2.6) * (1.0 if t > 0.0 else 0.55), 0.0), 0.62)
		var wide := 0.70 * full * pow(sin(a * PI * 0.5), 0.72)
		var y := 0.06 + 0.58 * pow(a, 1.55) + 0.20 * pow(absf(t), 2.5) * (0.35 + 0.65 * a)
		return Vector3(t * half + 0.10 * a * signf(t) * absf(t), y, wide)
	var strakes := 6
	for s: float in [-1.0, 1.0]:
		for q in strakes:
			var a0 := float(q) / strakes
			var a1 := (q + 1.18) / strakes
			var sprung := 1.0 if (q == 4 and s > 0.0) else 0.0      # one has sprung: its end stands off
			for face: float in [1.0, -1.0]:
				J.sheet(tm, 18, 2, "timber_old" if q % 3 else "timber_fresh", Vector3(0, -0.3, s) * face, Vector2(half * 2.0, 0.16), func(u: float, v: float) -> Vector3:
					var t := lerpf(-1.0, 1.0, u)
					var p: Vector3 = hull.call(lerpf(a0, minf(a1, 1.02), v), t)
					var off := 0.040 * (1.0 - v) + (0.011 if face > 0.0 else -0.005)
					off += sprung * 0.085 * smoothstep(0.80, 1.0, u)
					return Vector3(p.x, p.y, s * (p.z + off)))
	for s: float in [-1.0, 1.0]:      # the lap of each strake over the next lower one, and its rivets
		for q in range(1, strakes):
			var lap := PackedVector3Array()
			for k in 17:
				var p: Vector3 = hull.call(float(q) / strakes, lerpf(-0.985, 0.985, k / 16.0))
				lap.append(Vector3(p.x, p.y, s * (p.z + 0.038)))
			J.sweep(tm, lap, 0.020, 0.026, "wood_dark", seed_value + 50 + q + int(s) * 8, {"arris": 0.004})
			for k in 15:
				var p: Vector3 = hull.call((q + 0.16) / strakes, lerpf(-0.94, 0.94, k / 14.0))
				tm.blob(Vector3(p.x, p.y, s * (p.z + 0.044)), Vector3(0.009, 0.009, 0.007), "iron_rust", 5, 4)
	for s: float in [-1.0, 1.0]:      # gunwales
		var rail := PackedVector3Array()
		for q in 15:
			var p: Vector3 = hull.call(1.0, lerpf(-1.0, 1.0, q / 14.0))
			rail.append(Vector3(p.x, p.y + 0.015, s * (p.z + 0.01)))
		J.sweep(tm, rail, 0.055, 0.045, "timber_old", seed_value + int(s), {"arris": 0.008})
	var spine := PackedVector3Array([Vector3(-half - 0.10, 0.92, 0), Vector3(-half + 0.02, 0.45, 0), Vector3(-half + 0.35, 0.09, 0), Vector3(0, 0.03, 0), Vector3(half - 0.4, 0.10, 0), Vector3(half, 0.45, 0), Vector3(half + 0.14, 1.06, 0)])
	J.sweep(tm, Kit.curve(Array(spine), 4), 0.075, 0.10, "timber_old", seed_value + 5, {"arris": 0.014, "up": Vector3.BACK})
	for t: float in [-0.62, -0.25, 0.14, 0.52]:      # ribs, and two thwarts
		var rib := PackedVector3Array()
		for q in 13:
			var a := q / 6.0 - 1.0
			var p: Vector3 = hull.call(absf(a), t)
			rib.append(Vector3(p.x, p.y + 0.035, signf(a) * maxf(p.z - 0.03, 0.0)))
		J.sweep(tm, rib, 0.045, 0.035, "timber_old", seed_value + 9 + int(t * 20.0), {"arris": 0.008})
	for t: float in [-0.42, 0.34]:
		var p: Vector3 = hull.call(0.80, t)
		J.beam(tm, Vector3(p.x, p.y, -p.z), Vector3(p.x, p.y, p.z), 0.20, 0.032, "timber_old", seed_value + 20 + int(t * 9.0), {"arris": 0.008})
	for q in 5:      # her transom
		var a0 := q / 5.0
		var p: Vector3 = hull.call(a0 + 0.10, -0.985)
		var p2: Vector3 = hull.call(a0 + 0.10, 0.955)
		J.beam(tm, Vector3(p.x, p.y, -p.z), Vector3(p.x, p.y, p.z), 0.155, 0.032, "timber_old", seed_value + 60 + q, {"arris": 0.006, "up": Vector3.RIGHT})
		J.beam(tm, Vector3(p2.x, p2.y, -p2.z + 0.01), Vector3(p2.x, p2.y, p2.z - 0.01), 0.155, 0.032, "timber_old", seed_value + 66 + q, {"arris": 0.006, "up": Vector3.RIGHT})
	var pool := []
	for q in 17:      # the water, out to her sides
		var t := lerpf(-0.90, 0.90, q / 16.0)
		var p: Vector3 = hull.call(0.80, t)
		pool.append(Vector3(p.x, 0.47, p.z * 0.98))
	for q in 16:
		var a: Vector3 = pool[q]
		var b: Vector3 = pool[q + 1]
		tm.quad(a * Vector3(1, 1, -1), b * Vector3(1, 1, -1), b, a, "water", [], [Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP])
	for x: float in [-1.12, 1.02]:      # she sits in two cradles knocked together from wreck timber
		J.beam(tm, Vector3(x, -0.045, -1.02 + r.randfn(0, 0.05)), Vector3(x + r.randfn(0, 0.03), -0.045, 1.02 + r.randfn(0, 0.05)), 0.20, 0.17, "timber_old", seed_value + 80 + int(x * 3.0), {"arris": 0.016, "up": Vector3.UP})
		var at_side: Vector3 = hull.call(0.62, x / half)
		for s: float in [-1.0, 1.0]:
			J.beam(tm, Vector3(x, 0.02, s * (at_side.z + 0.24)), Vector3(x + r.randfn(0, 0.02), at_side.y + 0.20, s * (at_side.z + 0.10)), 0.15, 0.11, "timber_old", seed_value + 90 + int(x * 5.0 + s), {"arris": 0.014, "up": Vector3.RIGHT})
			J.beam(tm, Vector3(x + 0.07, 0.05, s * (at_side.z - 0.26)), Vector3(x + 0.07, at_side.y - 0.04, s * (at_side.z + 0.13)), 0.10, 0.06, "timber_fresh", seed_value + 96 + int(x * 5.0 + s), {"arris": 0.01, "up": Vector3.RIGHT})
			tm.blob(Vector3(x + 0.085, at_side.y - 0.07, s * (at_side.z + 0.11)), Vector3(0.018, 0.016, 0.016), "iron_rust", 6, 4)
	for x: float in [-0.1, 1.75]:
		Stones.block(tm, Vector3(x, -0.05, 0), Vector3(0.45, 0.24, 0.62), "boulder", Vector3(0, r.randf() * 30.0, 0), 4, 0.18)
	tm.add_shape(TownMesh.box_shape(Vector3(4.0, 0.8, 1.35)), Transform3D(Basis(), Vector3(0, 0.4, 0)), "timber")
	tm.pop()


static var _hen_at := Vector3.ZERO
static var _hen := []


static func _hen_foot(h: Callable) -> Vector3:
	return _at(h, 1, 20.6, -6.0)


## Two metres up, where no fox comes: half a ship's cask with a roof on, under eight gourds, on one rope. It turns in the wind.
static func _hen_house() -> Array:      # drawn on the worker: [its mesh, where its gourds are]
	var r := J.dice(4280)
	var tm := TownMesh.new()
	Farm.weather(tm)
	var floor_ := 1.45      # over the ring of its anchor
	Kit.rope(tm, Vector3(0, -0.05, 0), Vector3(0, floor_ - 0.34, 0), 0.0, 0.019, "rope", 5)
	for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:      # the sling under it
		Kit.rope(tm, Vector3(0, floor_ - 0.36, 0), Vector3(s.x * 0.62, floor_, s.y * 0.44), 0.0, 0.012, "rope", 4)
	W._bound(tm, Vector3(0, floor_ - 0.36, 0), 0.035, 4, "rope", 0.012)
	tm.push_at(Vector3(0, floor_, 0), 0.0, Vector3(1.5, 0, -2.0))
	for q in 6:
		J.beam(tm, Vector3(-0.74 + r.randfn(0, 0.02), 0.0, -0.42 + q * 0.168), Vector3(0.74 + r.randfn(0, 0.02), 0.0, -0.42 + q * 0.168), 0.160, 0.032, "timber_old", 4281 + q, {"arris": 0.007, "up": Vector3.UP})
	for s: float in [-1.0, 1.0]:
		for q in 9:      # boards of the long sides; on one of them the little door stands open
			var x := -0.64 + q * 0.16
			if s > 0.0 and (q == 3 or q == 4):
				J.beam(tm, Vector3(x, 0.46, s * 0.48), Vector3(x, 0.66, s * 0.50), 0.152, 0.022, "timber_old", 4290 + q, {"arris": 0.006, "up": Vector3.BACK})
				continue
			J.beam(tm, Vector3(x, 0.02, s * 0.47), Vector3(x + r.randfn(0, 0.006), 0.66 + r.randfn(0, 0.012), s * 0.50), r.randf_range(0.145, 0.156), 0.022, "timber_old" if q % 4 else "timber_fresh", 4290 + q + int(s) * 20, {"arris": 0.006, "up": Vector3.BACK})
		for q in 6:      # and of the gables, cut to the roof
			var z := -0.40 + q * 0.16
			J.beam(tm, Vector3(s * 0.71, 0.02, z), Vector3(s * 0.72, 0.66 + 0.40 * (1.0 - absf(z) / 0.5), z), 0.152, 0.022, "timber_old", 4330 + q + int(s) * 20, {"arris": 0.006, "up": Vector3.RIGHT})
		for q in 5:      # the roof: boards lapped over each other, a sod or two of old thatch on top
			var t := q / 5.0
			var y := 1.14 - 0.50 * (t + 0.1)
			var z := s * (0.66 * (t + 0.12))
			J.beam(tm, Vector3(-0.90 + r.randfn(0, 0.03), y + 0.02, z), Vector3(0.90 + r.randfn(0, 0.03), y + 0.02 + r.randfn(0, 0.012), z), 0.19, 0.022, "timber_old", 4370 + q + int(s) * 20, {"arris": 0.006, "up": Vector3(0, 0.80, s * 0.60)})
	J.beam(tm, Vector3(-0.94, 1.165, 0), Vector3(0.94, 1.165, 0), 0.10, 0.05, "timber_old", 4399, {"arris": 0.014})
	tm.box(Vector3(-0.08, 0.24, 0.47), Vector3(0.30, 0.44, 0.02), "coal", Vector3.ZERO, false)
	J.beam(tm, Vector3(-0.32, 0.03, 0.50), Vector3(-0.50, 0.03, 0.76), 0.02, 0.44, "timber_old", 4400, {"arris": 0.005})      # the door, hooked back
	J.beam(tm, Vector3(-0.45, 0.02, 0.62), Vector3(0.35, 0.02, 0.62), 0.30, 0.028, "timber_old", 4401, {"arris": 0.006, "up": Vector3.UP})      # and its step
	for q in 26:
		var p := Vector3(r.randf_range(-0.22, 0.08), 0.045, r.randf_range(0.42, 0.72))
		var a := r.randf() * TAU
		tm.tube([p, p + Vector3(cos(a) * 0.12, r.randf_range(-0.03, 0.03), sin(a) * 0.12)], [0.005, 0.002], "straw", 3)
	_bird(tm, Vector3(0.20, 0.035, 0.63), 40.0, "feather")
	for s: float in [-0.55, 0.0, 0.55]:      # ropes over the roof, where the gourds are made fast
		Kit.rope(tm, Vector3(s, 0.66, -0.66), Vector3(s, 1.20, 0), 0.0, 0.011, "rope", 2)
		Kit.rope(tm, Vector3(s, 1.20, 0), Vector3(s, 0.66, 0.66), 0.0, 0.011, "rope", 2)
		for side: float in [-1.0, 1.0]:
			Kit.rope(tm, Vector3(s, 0.66, side * 0.66), Vector3(s * 1.1, 0.0, side * 0.50), 0.0, 0.011, "rope", 3)
	var at: Array = []
	for q in 9:
		var from := Vector3([-0.55, 0.0, 0.55][q % 3], 1.21, 0)
		var a := q * 2.4
		var to := from + Vector3(cos(a) * 0.34, 0.62 + 0.42 * (q / 3) + r.randfn(0, 0.06), sin(a) * 0.40)
		Kit.rope(tm, from, to, 0.0, 0.009, "rope", 3)
		at.append(tm.xf * Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * r.randf_range(1.15, 1.5)), to))
	for q in 7:      # the ladder for whoever fetches the eggs
		var y := -0.14 - q * 0.255
		Kit.limb(tm, [Vector3(0.44, y, 0.72 + q * 0.03), Vector3(0.80, y + r.randfn(0, 0.015), 0.72 + q * 0.03)], 0.016, 0.014, "timber_fresh", 4410 + q, 6, 0.06)
	for x: float in [0.46, 0.78]:
		Kit.rope(tm, Vector3(x, 0.02, 0.56), Vector3(x, -1.74, 0.91), 0.0, 0.010, "rope", 6)
	tm.pop()
	tm.weather(false)
	return [tm, at]


static func _hang_hen_house(root: Node3D) -> void:
	var all := Node3D.new()
	all.name = "HenHouse"
	all.set_script(Sway)
	all.position = _hen_at
	root.add_child(all)
	(_hen[0] as TownMesh).commit(all, "HenHouse").visibility_range_end = 200.0
	Farm.set_out(all, _hen[1], Crops.meshes("gourd"), 160.0, {"mat": Crops.material("gourd"), "dyes": Crops.dyes("gourd")}, 4288)
	_hen = []


## A small hen, sitting: breast, back, tail, comb, beak.
static func _bird(tm: TownMesh, at: Vector3, yaw: float, mat: String) -> void:
	tm.push_at(at, yaw)
	var ring := func(a: float, t: float) -> Vector3:
		var body := pow(maxf(sin(PI * pow(t, 0.85)), 0.0), 0.62)
		var x := lerpf(-0.17, 0.14, t)
		var lift := 0.115 * smoothstep(0.62, 0.0, t) * (1.0 - t) + 0.13 * smoothstep(0.62, 1.0, t)
		var wide := 0.088 * body * (1.0 - 0.42 * smoothstep(0.62, 1.0, t))
		return Vector3(x, 0.082 + lift + sin(a) * wide * 1.02, cos(a) * wide)
	J.sheet(tm, 16, 14, mat, Vector3.ZERO, Vector2(0.5, 0.35), func(u: float, v: float) -> Vector3: return ring.call(u * TAU, v), true)
	tm.blob(Vector3(0.155, 0.252, 0), Vector3(0.036, 0.034, 0.028), mat, 10, 7)
	tm.tube([Vector3(0.184, 0.252, 0), Vector3(0.212, 0.243, 0)], [0.011, 0.002], "straw", 5)
	for q in 4:
		tm.blob(Vector3(0.128 + q * 0.017, 0.288 + 0.004 * (q % 2), 0), Vector3(0.010, 0.014, 0.005), "cloth_red", 6, 4)
	tm.blob(Vector3(0.184, 0.226, 0), Vector3(0.007, 0.014, 0.008), "cloth_red", 6, 4)
	for s: float in [-1.0, 1.0]:
		tm.blob(Vector3(0.168, 0.258, s * 0.025), Vector3(0.0045, 0.0045, 0.003), "coal", 6, 4)
		tm.blob(Vector3(-0.03, 0.120, s * 0.078), Vector3(0.088, 0.046, 0.018), mat, 10, 6)
	for q in 5:
		var a := (q - 2) * 0.20
		tm.tube([Vector3(-0.13, 0.165, a * 0.10), Vector3(-0.20, 0.24, a * 0.18), Vector3(-0.235, 0.285 - absf(a) * 0.08, a * 0.24)], [0.020, 0.015, 0.004], mat, 5)
	tm.pop()
