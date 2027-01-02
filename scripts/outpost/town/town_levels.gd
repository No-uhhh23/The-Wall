@tool
extends RefCounted
## The lie of the old city under the outpost: raised terraces that the town
## was built on long after whoever cut them had gone.
##
## Each plateau is a wobbly rounded rectangle with a height. Two surfaces come
## out of it: smooth() is what roads, plazas and buildings stand on (long
## walkable ramps through the edge), sharp() is everywhere else (the edge drops
## in stone terraces, see town_terraces.gd). TownGround blends the two by its
## "flat" mask, so a street climbs gently while the ground beside it steps.
##
## Kept at 0: the cliff edge (z > 5), the stream valley south of the plaza, the
## homestead row. North of the plaza all of it climbs to the Wall (rise.gd). To tune: change h / c / r / ramp here; everything placed on
## the ground follows, and the town cache rebuilds itself.

const PLATEAUS := [
	# the middle town, up from Lantern Way's first stalls
	{"name": "midtown", "c": Vector2(-4, -93), "r": Vector2(64, 60), "h": 2.6, "ramp": 24.0, "wob": 2.0, "terr": [[0.0, 1.0]]},
	# the high plaza: shrine, Heart Tree, Loot Exchange, inn
	{"name": "acropolis", "c": Vector2(13, -106), "r": Vector2(47, 37), "h": 3.2, "ramp": 22.0, "wob": 1.2, "terr": [[0.0, 1.0]]},
	# forge quarter hamlet and the western camp
	{"name": "west_rise", "c": Vector2(-178, -94), "r": Vector2(75, 71), "h": 5.2, "ramp": 30.0, "wob": 3.0, "terr": [[-4.5, 0.5], [4.5, 0.5]]},
	# the far east hamlet and camp
	{"name": "east_rise", "c": Vector2(207, -94), "r": Vector2(47, 71), "h": 5.8, "ramp": 30.0, "wob": 3.0, "terr": [[-4.5, 0.5], [4.5, 0.5]]},
]
## Sunken places: round pits with stone sides (depth below the land around).
## stairs: where they lead down, in turns round the centre.
const PITS := [
	{"name": "SunkenCourt", "c": Vector2(-72, 0), "r": 11.5, "depth": 3.1, "stairs": [0.16, 0.66]},
]
const PIT_STONE := 1.6      # length of one piece of a pit's wall
const TABLE := 256
const POWER := 3.2

static var _radii := {}


static func _radius_table(i: int) -> PackedFloat32Array:
	if _radii.has(i):
		return _radii[i]
	var p: Dictionary = PLATEAUS[i]
	var out := PackedFloat32Array()
	out.resize(TABLE + 1)
	for k in TABLE + 1:
		var a := TAU * k / TABLE
		var rho := pow(pow(absf(cos(a)) / p.r.x, POWER) + pow(absf(sin(a)) / p.r.y, POWER), 1.0 / POWER)
		out[k] = 1.0 / rho + float(p.wob) * (sin(a * 5.0 + i * 2.1) * 0.6 + sin(a * 11.0 + i) * 0.4)
	_radii[i] = out
	return out


## Distance from the centre to the edge of plateau i in direction a (x = cos, z = sin).
static func radius(i: int, a: float) -> float:
	var t := _radius_table(i)
	var f := fposmod(a, TAU) / TAU * TABLE
	var k := int(f)
	return lerpf(t[k], t[mini(k + 1, TABLE)], f - k)


## > 0 inside plateau i, < 0 outside (metres, along the ray from its centre).
static func inside(i: int, x: float, z: float) -> float:
	var c: Vector2 = PLATEAUS[i].c
	var dx := x - c.x
	var dz := z - c.y
	return radius(i, atan2(dz, dx)) - sqrt(dx * dx + dz * dz)


## Ground level streets and buildings stand on.
static func smooth(x: float, z: float, climb := true) -> float:
	var h := 0.0
	for i in PLATEAUS.size():
		var p: Dictionary = PLATEAUS[i]
		if absf(x - p.c.x) > p.r.x + 30.0 or absf(z - p.c.y) > p.r.y + 30.0:
			continue
		var t := clampf(inside(i, x, z) / float(p.ramp) + 0.5, 0.0, 1.0)
		h += float(p.h) * lerpf(t, t * t * (3.0 - 2.0 * t), 0.6)
	return Rise.over(h, z) if climb else h


## Ground level away from the streets: flat terraces with stone edges.
static func sharp(x: float, z: float, climb := true) -> float:
	var h := 0.0
	for i in PLATEAUS.size():
		var p: Dictionary = PLATEAUS[i]
		if absf(x - p.c.x) > p.r.x + 30.0 or absf(z - p.c.y) > p.r.y + 30.0:
			continue
		var d := inside(i, x, z)
		for t in p.terr:
			h += float(p.h) * float(t[1]) * clampf(d - float(t[0]) + 0.5, 0.0, 1.0)
	return Rise.over(h, z) if climb else h


## Pieces of wall round pit p.
static func pit_pieces(p: Dictionary) -> int:
	return int(TAU * float(p.r) / PIT_STONE)


## The way from pit p's middle to one of its stairs (a stair takes up one piece of the wall).
static func pit_stair(p: Dictionary, turn: float) -> Vector2:
	var n := pit_pieces(p)
	return Vector2.from_angle(TAU * int(n * turn) / n)


## The pit this spot lies in, or an empty dictionary.
static func pit_at(at: Vector2, margin := 0.0) -> Dictionary:
	for p in PITS:
		if at.distance_to(p.c) < float(p.r) + margin:
			return p
	return {}


## How far below the land around a point sits (inside a sunken place).
static func pit(x: float, z: float) -> float:
	for p in PITS:
		var d := Vector2(x, z).distance_to(p.c)
		if d < float(p.r) + 1.0:
			return float(p.depth) * clampf(float(p.r) - d + 0.5, 0.0, 1.0)
	return bowl(Vector2(x, z))


## The Duel Ring's hollow: deeper than its floor (duel_arena.gd), which covers it to the rim.
static func bowl(at: Vector2) -> float:
	return clampf((12.9 - at.distance_to(Vector2(-58, -112))) * 0.9, 0.0, 1.15)
