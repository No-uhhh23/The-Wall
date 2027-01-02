@tool
class_name ReachPlaces
extends RefCounted
## Where everything stands on the long ground to both sides of the town: the graveyards in the west (x < 0), the
## Moorings, the old harbour of Aster's sky-ships, in the east. ReachShape levels the ground for it, the tool paints
## the paths, Reach builds each place when the player comes near.

## name -> [x, metres from the Long Walk (+ toward the brink), radius kept free of trees, script]
const SPOTS := {
	# west
	"lychgate": [-318.0, 0.0, 9.0], "lodge": [-366.0, 27.0, 15.0],
	"rows_a": [-480.0, 38.0, 33.0], "rows_b": [-575.0, -44.0, 32.0], "kindled": [-655.0, 46.0, 24.0],
	"cairns": [-930.0, 74.0, 44.0], "vigil": [-1010.0, -62.0, 44.0],
	"barrow_0": [-1150.0, 46.0, 26.0], "barrow_1": [-1208.0, -44.0, 26.0], "barrow_2": [-1272.0, 44.0, 26.0], "barrow_3": [-1330.0, -46.0, 26.0], "barrow_4": [-1392.0, 40.0, 26.0],
	"willows": [-1690.0, 28.0, 38.0], "farm_wicks": [-792.0, 44.0, 27.0], "farm_ears": [-1540.0, -44.0, 27.0], "farm_bones": [-1758.0, 41.0, 28.0], "last_bell": [-2126.0, 6.0, 10.0],
	# east
	"harbour_gate": [322.0, 0.0, 10.0], "ropewalk": [395.0, -34.0, 24.0], "sail_loft": [455.0, 40.0, 17.0],
	"shipyard": [655.0, 54.0, 56.0], "kites": [940.0, 48.0, 30.0],
	"wreck_a": [1200.0, 52.0, 27.0], "wreck_b": [1330.0, -52.0, 26.0],
	"mill_a": [1545.0, 34.0, 30.0], "mill_b": [1625.0, -34.0, 30.0], "mill_c": [1700.0, 34.0, 30.0], "beacon": [2118.0, 6.0, 9.0],
	# farms (FarmsEast)
	"farm_e0": [545.0, 76.0, 36.0], "farm_e1": [815.0, 58.0, 34.0], "farm_e2": [1065.0, 47.0, 30.0], "farm_e3": [1450.0, 46.0, 33.0],
	# wagons (ReachWorks.STOPS)
	"wagon_w0": [-292.0, 5.6, 5.0], "wagon_w1": [-1238.0, 5.6, 5.0], "wagon_w2": [-2098.0, 6.2, 5.0],
	"wagon_e0": [292.0, 5.6, 5.0], "wagon_e1": [706.0, 5.6, 5.0], "wagon_e2": [2090.0, 6.2, 5.0],
}
## What the map calls them, what they are, and their sign there (MapSigns).
const NAMES := {
	"lychgate": ["The Long Rest", "graveyards", ""], "lodge": ["Gravekeeper's Lodge", "Ivo Sallow", "warden"], "kindled": ["Kindled's Row", "a stone for each time you fell", "shrine"],
	"cairns": ["Climbers' Cairns", "", "lookout"], "vigil": ["The Kneeling Keeper", "", ""], "barrow_2": ["The Five Crowns", "royal barrows", ""],
	"farm_wicks": ["Wick Garth", "lanterns for the graves, grown here", ""], "farm_ears": ["The Listening Acre", "every leaf turned to the Wall", ""], "farm_bones": ["Knucklefield", "bonegrain, and those who thresh it", ""],
	"willows": ["The Lantern Willows", "", ""], "last_bell": ["Land's End, west", "the last bell", ""],
	"harbour_gate": ["The Moorings", "the old sky-ship harbour", ""], "ropewalk": ["The Ropewalk", "", ""], "sail_loft": ["The Sail Loft", "", ""],
	"shipyard": ["The Last Shipyard", "Marit Keel, shipwright", "yard"], "kites": ["Kite Meadow", "", ""], "wreck_a": ["Wreck Orchard", "", ""],
	"mill_b": ["The Cloth Mills", "", ""],
	"farm_e0": ["Pennon Farm", "", ""], "farm_e1": ["Tether Farm", "", ""], "farm_e2": ["Reefleaf Farm", "", ""], "farm_e3": ["Farthing Farm", "", ""], "beacon": ["The Far Beacon", "Land's End, east", "warden"],
}
## name -> [radius of the level part, how softly it runs out, how much higher]
const LEVEL := {
	"lychgate": [6.0, 10.0], "lodge": [9.0, 12.0], "rows_a": [24.0, 13.0], "rows_b": [24.0, 13.0], "kindled": [15.0, 34.0], "vigil": [12.0, 34.0],
	"barrow_0": [4.5, 12.5, 9.4], "barrow_1": [4.5, 12.5, 8.6], "barrow_2": [5.0, 13.5, 11.5], "barrow_3": [4.5, 12.5, 8.2], "barrow_4": [4.5, 12.5, 9.0],
	"farm_wicks": [20.0, 20.0], "farm_ears": [20.0, 20.0], "farm_bones": [21.0, 20.0],
	"willows": [16.0, 20.0, -1.0], "last_bell": [6.0, 8.0], "harbour_gate": [7.0, 10.0], "ropewalk": [14.0, 16.0], "sail_loft": [11.0, 12.0],
	"shipyard": [31.0, 55.0], "wreck_a": [14.0, 18.0], "wreck_b": [14.0, 18.0], "mill_a": [8.0, 17.0, 2.6], "mill_b": [8.0, 17.0, 2.6], "mill_c": [8.0, 17.0, 2.6], "beacon": [6.0, 8.0],
	"farm_e0": [30.0, 42.0], "farm_e1": [28.0, 42.0], "farm_e2": [24.0, 36.0], "farm_e3": [27.0, 40.0],
}
## Ways off the Long Walk: from the walk beside the place to its edge, [name, how near its middle, half width]
const WAYS := [["lodge", 8.0, 0.9], ["rows_a", 0.0, 0.9], ["rows_b", 0.0, 0.9], ["kindled", 5.0, 1.0], ["cairns", 12.0, 0.7], ["vigil", 4.0, 0.9],
	["barrow_0", 22.0, 0.9], ["barrow_1", 22.0, 0.9], ["barrow_2", 22.0, 0.9], ["barrow_3", 22.0, 0.9], ["barrow_4", 22.0, 0.9], ["farm_wicks", 10.0, 1.1], ["farm_ears", 9.0, 1.1], ["farm_bones", 10.0, 1.1], ["willows", 19.0, 0.8], ["last_bell", 0.0, 0.8, [Vector2(11, 0), Vector2(3, -5.6), Vector2(-6, -5.0), Vector2(-13, -3.2), Vector2(-17.5, -3.4)]],
	["ropewalk", 8.0, 1.1], ["sail_loft", 9.0, 1.3], ["shipyard", 0.0, 1.7, [Vector2(-104, 0), Vector2(-74, -22), Vector2(-52, 4), Vector2(-33, 20), Vector2(-20, 9)]], ["kites", 4.0, 0.7], ["wreck_a", 13.0, 0.7], ["wreck_b", 13.0, 0.7],
	["mill_a", 6.0, 0.9], ["mill_b", 6.0, 0.9], ["mill_c", 6.0, 0.9],
	["farm_e0", 17.0, 1.0], ["farm_e1", 15.0, 1.0], ["farm_e2", 13.0, 1.0], ["farm_e3", 14.0, 1.0]]

## Ploughed land: [place, its middle from the place's, half its width across the rows and half their length, degrees the rows are
## turned]. Nothing wild grows there (Reach.bare), the tool paints bare earth round it, FarmThings ploughs it (plot()).
const FIELDS := [
	["farm_e0", Vector2(-13.0, 5.0), Vector2(11.5, 13.0), 7.0], ["farm_e0", Vector2(16.5, 12.5), Vector2(5.4, 10.5), -37.0],
	["farm_e1", Vector2(-9.0, 7.0), Vector2(12.0, 11.0), -9.0], ["farm_e1", Vector2(14.2, 17.6), Vector2(4.6, 10.0), 80.0],
	["farm_e2", Vector2(-8.0, 4.5), Vector2(10.0, 9.5), 5.0],
	["farm_e3", Vector2(-11.0, 5.0), Vector2(10.0, 11.0), 12.0], ["farm_e3", Vector2(18.0, 12.0), Vector2(4.8, 10.6), 32.0],
	["farm_e2", Vector2(18.5, 7.2), Vector2(4.6, 3.8), 17.0],      # behind the house, for the pot
]

## The homes at the eastern farms: [place, where from its middle, degrees, seed, what it was: an upturned ship (HullHome), a deck cabin (DeckHome), afloat or not]
const HOMES := [["farm_e0", Vector2(14.5, -7.5), -30.0, 7100, "hull"], ["farm_e1", Vector2(13.5, -7.5), -143.0, 7301, "afloat"],
	["farm_e2", Vector2(17.5, -3.0), -127.0, 7402, "deck"], ["farm_e3", Vector2(13.0, -13.0), -12.0, 7203, "hull"]]

## The beacon-keeper's shelter, from the middle of the beacon: beside the end of the Long Walk and not across it.
const SHELTER := Vector2(-15.5, -9.8)

## Where people have left what they carried, at the very end of the land: from the last bell.
const LAST := Vector2(-20.0, -3.6)
## Name stones at the wayside: no boulder may lie before the words. [place, from its middle]
const STONES := [["cairns", Vector2(9.0, -30.0)], ["kindled", Vector2(12.0, -13.5)]]

static var _pads: Array = []


## Is this one of the four farms of the east (farms_east.gd)? The west's begin with farm_ too (farms.gd).
static func east_farm(n: String) -> bool:
	return n.begins_with("farm_e") and n.length() == 7


static func at(name: String) -> Vector2:
	var s: Array = SPOTS[name]
	return Vector2(s[0], ReachShape.road(s[0]) + float(s[1]))


## [x, z, radius of the level part, feather, how much higher]
static func pads() -> Array:
	if _pads.is_empty():
		var out: Array = []
		for n: String in LEVEL:
			var c := at(n)
			var l: Array = LEVEL[n]
			out.append([c.x, c.y, l[0], l[1], l[2] if l.size() > 2 else 0.0])
		_pads = out
	return _pads


static func pool() -> Vector2:
	return at("willows") + Vector2(0.0, -9.5)      # from the great willow toward the Long Walk


## A way as points about a metre apart.
static func way(w: Array) -> PackedVector2Array:
	var c := at(w[0])
	if w.size() > 3:      # through points of its own (from the middle), the first of them on the Long Walk
		var bend := Curve2D.new()
		var on: Array = w[3]
		for i in on.size():
			var p: Vector2 = c + on[i]
			if i == 0:
				p.y = ReachShape.road(p.x)
			var lean: Vector2 = (on[mini(i + 1, on.size() - 1)] - on[maxi(i - 1, 0)]) * 0.17
			bend.add_point(p, -lean, lean)
		return bend.tessellate_even_length(5, 1.0)
	var from := Vector2(c.x + 14.0 * (1.0 if c.x < 0.0 else -1.0), 0.0)
	from.y = ReachShape.road(from.x)
	var to := c + (from - c).normalized() * float(w[1])
	var out := PackedVector2Array()
	var n := maxi(int(from.distance_to(to)), 2)
	var side := (to - from).orthogonal() * 0.10
	for i in n + 1:
		var t := float(i) / n
		out.append(from.lerp(to, t) + side * sin(t * PI) + side * 0.3 * sin(t * 9.0))
	return out


## Free of trees and tall things here?
## How far round the nearest place is kept free of trees; 0 out in the open.
static func keep(p: Vector2) -> float:
	for n: String in SPOTS:
		if at(n).distance_to(p) < float(SPOTS[n][2]):
			return float(SPOTS[n][2])
	return 0.0


## Is this ploughed, or within `margin` metres of it?
static func in_field(p: Vector2, margin := 0.0) -> bool:
	for f: Array in FIELDS:
		if absf(p.x - float(SPOTS[f[0]][0])) < 60.0:
			var d := (p - at(f[0]) - (f[1] as Vector2)).rotated(deg_to_rad(f[3]))
			if absf(d.x) < f[2].x + margin and absf(d.y) < f[2].y + margin:
				return true
	return false


## Ways worn bare at the farms by going to and fro: [place, points from its middle]
const TRODDEN := [
	["farm_e0", [Vector2(0, -16), Vector2(4.5, -13.5), Vector2(9.3, -10.3)]], ["farm_e0", [Vector2(0, -16), Vector2(0.2, -10), Vector2(0.4, -4)]], ["farm_e0", [Vector2(9.3, -10.3), Vector2(8.4, -5), Vector2(17.6, -0.8), Vector2(21.0, 1.6)]],
	["farm_e1", [Vector2(0, -14), Vector2(6.0, -12.6), Vector2(11.9, -11.6)]], ["farm_e1", [Vector2(0, -14), Vector2(0.8, -9), Vector2(-3.0, -6)]], ["farm_e1", [Vector2(11.9, -11.6), Vector2(8.6, -4.6), Vector2(8.2, 4.0), Vector2(13.0, 10.2)]],
	["farm_e2", [Vector2(0, -12), Vector2(5.4, -10.2), Vector2(14.6, -7.2)]], ["farm_e2", [Vector2(0, -12), Vector2(-1.0, -9), Vector2(-3.2, -6.6)]],
	["farm_e3", [Vector2(0, -13), Vector2(3.6, -13.2), Vector2(7.6, -14.1)]], ["farm_e3", [Vector2(0, -13), Vector2(0.4, -9), Vector2(-4.6, -7.2)]], ["farm_e3", [Vector2(7.6, -14.1), Vector2(7.4, -8.2), Vector2(12.6, -6.8), Vector2(12.6, 0.6)]],
	# between the fields and out to the far land, where carts go
	["farm_e0", [Vector2(5.4, -9.0), Vector2(3.9, -3.0), Vector2(3.5, 5.0), Vector2(2.7, 13.0), Vector2(1.0, 20.0), Vector2(0.4, 29.0)]],
	["farm_e1", [Vector2(8.4, -10.0), Vector2(7.6, -3.0), Vector2(8.2, 4.0), Vector2(16.0, 8.4), Vector2(28.0, 10.2)]],
	["farm_e2", [Vector2(8.6, -9.0), Vector2(7.4, -3.0), Vector2(6.6, 5.0), Vector2(6.2, 13.0), Vector2(5.8, 20.0), Vector2(3.4, 29.0)]],
	["farm_e3", [Vector2(1.6, -12.0), Vector2(0.6, -4.0), Vector2(3.0, 4.0), Vector2(3.9, 11.0), Vector2(5.0, 18.0), Vector2(6.2, 28.0)]],
	# to where wood is cut and things are mended, close by each home
	["farm_e0", [Vector2(4.6, -18.0), Vector2(7.0, -16.6), Vector2(9.3, -10.3)]], ["farm_e1", [Vector2(5.0, -16.8), Vector2(7.6, -15.4), Vector2(11.9, -11.6)]],
	["farm_e2", [Vector2(7.4, -13.2), Vector2(10.0, -11.0), Vector2(14.6, -7.2)]], ["farm_e3", [Vector2(2.8, -19.0), Vector2(5.4, -17.6), Vector2(7.6, -14.1)]],
	["farm_e2", [Vector2(14.6, -7.2), Vector2(12.4, -3.0), Vector2(13.6, 1.0), Vector2(17.4, 2.2)]], ["farm_e2", [Vector2(13.6, 1.0), Vector2(17.4, 1.6), Vector2(22.0, 1.4)]],
]

## Old hedges over the stones somebody once carried off the land: they hold the farms to the road and to each other.
const HEDGES := [
	["farm_e0", [Vector2(-44, -40), Vector2(-16, -37), Vector2(10, -42), Vector2(38, -38)]], ["farm_e0", [Vector2(10, -42), Vector2(16, -62), Vector2(13, -88)]], ["farm_e0", [Vector2(31, -24), Vector2(34, 0), Vector2(31, 27)]],
	["farm_e1", [Vector2(-33, -30), Vector2(-36, -6), Vector2(-32, 24)]], ["farm_e1", [Vector2(-50, -44), Vector2(-22, -49), Vector2(6, -46)]], ["farm_e1", [Vector2(30, -34), Vector2(54, -48), Vector2(70, -74)]],
	["farm_e2", [Vector2(-36, -46), Vector2(-20, -66), Vector2(-24, -92)]], ["farm_e2", [Vector2(30, -20), Vector2(37, 2), Vector2(33, 26)]], ["farm_e2", [Vector2(-20, -66), Vector2(16, -58), Vector2(44, -64)]],
	["farm_e3", [Vector2(-56, -34), Vector2(-26, -40), Vector2(0, -50), Vector2(30, -46)]], ["farm_e3", [Vector2(-32, -24), Vector2(-35, 4), Vector2(-30, 26)]], ["farm_e3", [Vector2(0, -50), Vector2(-8, -78)]],
]

## Is this under a roof of HOMES?
static func in_home(p: Vector2) -> bool:
	for e: Array in HOMES:
		if absf(p.x - float(SPOTS[e[0]][0])) < 40.0:
			var d := (p - at(e[0]) - (e[1] as Vector2)).rotated(deg_to_rad(e[2]))
			if e[4] != "hull":
				if absf(d.x) < 2.7 and absf(d.y) < 1.8:
					return true
			elif d.x > -4.5 and d.x < 4.4 and absf(d.y) < 2.2 * minf(1.0, (4.6 - d.x) / 2.2):
				return true
	return false


## The carts that stand at the farms: nothing grows through their wheels.
static func at_cart(p: Vector2) -> bool:
	for e: Array in [["farm_e0", Vector2(-15.8, -14.4)], ["farm_e1", Vector2(5.6, -7.4)], ["farm_e2", Vector2(3.0, -9.8)]]:
		if p.distance_to(at(e[0]) + e[1]) < 2.6:
			return true
	return false


## Is this where a farm is worked: in or beside its fields, round its home, on its ways? No rocks or bushes there.
static func worked(p: Vector2) -> bool:
	if in_field(p, 3.4):
		return true
	for e: Array in HOMES:
		if p.distance_to(at(e[0]) + e[1]) < 7.5:
			return true
	if at_cart(p):
		return true
	for e: Array in TRODDEN:
		if absf(p.x - float(SPOTS[e[0]][0])) < 40.0:
			for q: Vector2 in e[1]:
				if p.distance_to(at(e[0]) + q) < 4.4:
					return true
	return false


## FIELDS[k] as the plot FarmThings wants: its middle, turn and size. Row, step and seed are the farm's to say.
static func plot(k: int, more: Dictionary) -> Dictionary:
	var f: Array = FIELDS[k]
	var out := {"at": at(f[0]) + (f[1] as Vector2), "half": f[2], "yaw": deg_to_rad(f[3]), "seed": 8100 + k}
	out.merge(more, true)
	return out


static func clears(p: Vector2, margin := 0.0) -> bool:
	var gate := at("harbour_gate")      # the hulk behind the harbour gate, and the view of it
	if absf(p.x - gate.x - 20.0) < 24.0 and p.y > gate.y - 28.0 - margin and p.y < gate.y + 3.0:
		return true
	if p.x > 2080.0 and p.distance_to(at("beacon") + SHELTER) < 6.5 + margin:
		return true
	if p.x < -2130.0 and p.distance_to(at("last_bell") + LAST) < 7.5 + margin:
		return true
	for s: Array in STONES:
		if p.distance_to(at(s[0]) + s[1]) < 5.0:
			return true
	for n: String in SPOTS:
		if absf(p.x - float(SPOTS[n][0])) < 60.0 and p.distance_to(at(n)) < float(SPOTS[n][2]) + margin:
			return true
	return false
