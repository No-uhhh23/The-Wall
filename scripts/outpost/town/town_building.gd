@tool
class_name TownBuilding
extends RefCounted
## One enterable building, generated from a spec. Every building has a real
## doorway on its local +Z face (no collider in it), a furnished interior
## with its own warm light, and its own little personality: jettied upper
## floors, sagging roofs with flared eaves, crooked chimneys, a turret with a
## drooping witch-hat roof, shutters, flower boxes, ivy, a hanging sign.
##
## build(parent, spec) adds a Node3D named spec.name at spec.pos facing
## spec.yaw (degrees; door faces local +Z) and returns
## { node, door: Vector3 (global, just outside), markers: {name: global Vector3} }.
##
## Spec keys (all optional except name/pos):
##   w, d            footprint (m)          floors   1..3
##   h1, hu          ground / upper floor heights
##   wall, upper     wall materials (TownMats keys)   timber  bool (frame on upper floors)
##   roof            roof material          pitch   rise per half-depth
##   kind            interior (home, shop, tavern, inn, smithy, armory, runesmith,
##                   apothecary, bunkhouse, bath, cartographer, vault, stash,
##                   chapel, cathedral, warden, exchange, bakery, tailor, stable, mill)
##   goods           shelf contents for shops (books, potions, goods, jars)
##   title           text on the hanging sign ("" = no sign)
##   turret          -1 left, 1 right, 0 none          chimney  bool
##   porch           bool                              stairs   bool: false leaves the upper floors shut (they are walked on otherwise)
##   stairs_side     bool: the stair climbs along the right (+X) wall, front to back, instead of
##                   along the back wall (for houses with a back door in the way)
##   roof_walk       bool: a round tower's stair goes on up to its open top
##   door_x          door offset along the front       jetty    overhang per upper floor
##   ivy, flowers    bool                              seed     int
##   back_door       bool: a second doorway in the middle of the back (-Z) wall
##   trade_look      who works or lives here: what TownCharacter adds (a baker's oven, a keep for the armourer...)
##   roof_form       "gable" (default), "flat" (battlements), "hip", "terrace" (hip cut off flat), "steps"
##   gable_front     bool: turn the ridge so a gable faces the street
##   stack           how stout the chimney is (1 = ordinary)
##   yard            depth of the yard on yard_side() (TownBuilder keeps that ground free)

const TownDressing := preload("res://scripts/outpost/town/town_dressing.gd")
const TownWares := preload("res://scripts/outpost/town/town_wares.gd")
const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const Carving := preload("res://scripts/polish/carving.gd")
const DoorDesigns := preload("res://scripts/outpost/town/doors/door_designs.gd")
const Hours := preload("res://scripts/outpost/town/town_hours.gd")
const Great := preload("res://scripts/outpost/town/great_rooms.gd")
const Fittings := preload("res://scripts/outpost/town/room_fittings.gd")
const Stairs := preload("res://scripts/outpost/town/town_stairs.gd")
const UpperRooms := preload("res://scripts/outpost/town/upper_rooms.gd")
const Cathedral := preload("res://scripts/outpost/town/cathedral.gd")
const Trade := preload("res://scripts/outpost/town/trade_furniture.gd")
const J := preload("res://scripts/outpost/town/joinery.gd")
const StreetArt := preload("res://scripts/outpost/town/street_art.gd")
const Pieces := preload("res://scripts/outpost/town/room_pieces.gd")
const TownCharacter := preload("res://scripts/outpost/town/town_character.gd")
## These hang something big on the wall over the door (TownCharacter), so no window there.
const OVER_DOOR := ["armourer", "wardens", "fisher", "woodcutter", "beekeeper", "stargazer", "cider", "adventurer", "carver", "hunter", "clocks"]
## The things that give a house its character are drawn this far off, without shadows.
const TRADE_RANGE := 150.0
const T := 0.35          # wall thickness
const FLOOR_TOP := 0.06  # interior floor height (low enough to walk onto)
const GooseYard := preload("res://scripts/outpost/stores/goose_yard.gd")
const Stones := preload("res://scripts/outpost/town/stones.gd")
const DW := 1.9          # doorway width
const DH := 2.75         # doorway height
const STAIR_RUN := 5.8

var tm := TownMesh.new()
var upper := TownMesh.new()       # what is inside the upper floors: a mesh of its own, seen from near by only
var flights: Array = []           # one stair for every upper floor (TownStairs.plan)
var trade := TownMesh.new()       # TownCharacter's props
var far_panes := TownMesh.new()   # what stands in the open windows from afar
var _open := false                # spec "rooms": its inside is made elsewhere (Lily's: LilyRooms; the stores': StoreRooms), and its windows are holes
var turret_top := 0.0
var rng := RandomNumberGenerator.new()
var drng: RandomNumberGenerator   # details only (TownDetails), so they never reshuffle the rest
var spec: Dictionary
var node: Node3D
var markers := {}
var _night := RandomNumberGenerator.new()      # its own dice for who sleeps when
var lights: Array = []        # [local pos, colour, energy, range]
var smoke_points: Array = []  # local positions of chimney tops
var labels: Array = []        # [local pos, yaw, text, size]

var w: float
var d: float
var hw: float
var hd: float
var h1: float
var hu: float
var floors: int
var jetty: float
var door_x: float
var top_y: float
var top_hw: float
var top_hd: float


## Every window's middle and the way it faces, for tests (building space).
var window_spots: Array = []
var inner_windows: Array = []      # [frame, x, middle height, width, height] of those with a room behind (Fittings.windows)
var wall_ends: Array[Vector3] = []      # where a partition meets an outer wall: no curtain hangs through it
var upper_windows := {}            # floor -> the same, upstairs


const INSIDE_RANGE := 48.0
const UPPER_RANGE := 6.0       # past the house's own corners: upstairs shows through the stairwell only
const ROOMS_LAYER := 1 << 14   # the walls round an "open" house's rooms, and everything in them
const ROOMS_RANGE := 34.0      # nearer than this you look in through an "open" house's windows


static func build(parent: Node3D, s: Dictionary) -> Dictionary:
	var b := TownBuilding.new()
	return await b._build(parent, s)


func _build(parent: Node3D, s: Dictionary) -> Dictionary:
	spec = s
	_open = s.has("rooms")
	rng.seed = int(s.get("seed", hash(s.name)))
	drng = TownDetails.rng_for(s)
	w = s.get("w", 8.0)
	d = s.get("d", 7.0)
	hw = w / 2
	hd = d / 2
	floors = s.get("floors", 1)
	h1 = s.get("h1", 3.8)
	hu = s.get("hu", 3.0)
	jetty = s.get("jetty", 0.45 if floors > 1 else 0.0)
	spec["stairs"] = floors > 1 and s.get("stairs", true)
	door_x = s.get("door_x", 0.0)
	_night.seed = hash(s.name) + 41
	light_window(false)
	var kind: String = s.get("kind", "home")
	node = Node3D.new()
	node.name = s.name
	node.position = s.pos
	node.rotation_degrees.y = s.get("yaw", 0.0)
	parent.add_child(node)

	if s.get("round", false):
		_round_tower()
	elif kind == "cathedral":
		await Cathedral.shell(self)
		_sign_post(spec.title)
	else:
		await _shell()
	await Pace.rest("house: shell")
	if kind != "cathedral":
		TownCharacter.build(self)
	await Pace.rest("house: character")
	tm.one_shadow = true
	await tm.commit_paced(node, "Mesh", true, TRADE_RANGE if spec.has("trade_look") else 45.0)
	var extra := trade.commit(node, "Trade", false)
	if extra:
		extra.visibility_range_end = TRADE_RANGE
	await Pace.rest("house: commit character")
	if kind == "cathedral":
		await Cathedral.inside(self)
	else:
		await _interior()
	await Pace.rest("house: inside (%s)" % kind)
	_hang_doors()
	# Furniture, floors and wares are their own mesh: they cast no sun shadow
	# (the walls and roof already do) and are not drawn from further than
	# INSIDE_RANGE, where nobody can make them out through a door or window.
	# About a third of a house's draw calls, in every shadow split.
	var inside := await tm.commit_paced(node, "MeshInside", false, 25.0)
	if inside:
		inside.visibility_range_end = INSIDE_RANGE if kind != "cathedral" else 44.0      # (from its middle: nobody sees in from further)
	var above := await upper.commit_paced(node, "MeshUpper", false, 12.0)
	if above:
		above.visibility_range_end = Vector2(w, d).length() * 0.5 + UPPER_RANGE
	var panes := far_panes.commit(node, "FarPanes", false)
	if panes:
		panes.visibility_range_begin = ROOMS_RANGE
	await Pace.rest("house: commit")
	await _finish()
	var door_local := Vector3(door_x, 0, hd + 1.2)
	if s.get("round", false):
		door_local = Vector3(0, 0, hd + 1.2)
	var gm := {}
	for k in markers:
		gm[k] = node.to_global(markers[k])
	var door := node.to_global(door_local)
	# kept on the node so a town loaded from the build cache can rebuild this result
	node.set_meta("town_door", door)
	node.set_meta("town_markers", gm)
	if not flights.is_empty() or spec.get("hall", false):
		node.set_meta("house", _house_facts())
	var ws := []
	for e: Array in window_spots:
		ws.append([node.to_global(e[0]), node.global_basis * (e[1] as Vector3)])
	node.set_meta("town_windows", ws)
	var bed: Array = Hours.bedtime(s.get("trade_look", ""))
	if not bed.is_empty():
		node.set_meta("town_bed", bed)      # DayNight turns the lamps inside down
	return {"node": node, "door": door, "markers": gm}


var private_rooms: Array = []     # [floor, Rect2] of rooms let or lived in, in houses where the rest is open to all
var _inner_doors: Array = []     # [name, local spot, yaw, design] of doors between rooms


## The doors that open and shut (doors/town_door.gd), each in its own design.
## After the furniture, so they know how far they can swing.
func _hang_doors() -> void:
	if spec.get("rooms", "") == "lily":      # they bring their own (LilyDoors)
		return
	var key: String = spec.get("trade_look", "")
	var solids: Array = tm._shapes
	var room := Rect2(-hw + T, -hd + T, (hw - T) * 2.0, (hd - T) * 2.0)
	if spec.get("kind", "") == "cathedral":
		var o: Array = Cathedral.DOOR
		TownDoor.make(node, "Door", Transform3D(Basis.IDENTITY, Vector3(0, 0, o[0])), DoorDesigns.look(key, spec.name),
			{"c": o[1], "h": o[2], "outer": o[3], "top": o[4], "pair": true, "solids": solids, "room": room})
		return
	if spec.get("round", false):
		# a tower's wall is thin at the sides of the gap: a pair, hung well forward
		var c := minf(0.82, (hd - T) * sin(TAU / 18.0) - 0.01)
		TownDoor.make(node, "Door", Transform3D(Basis.IDENTITY, Vector3(0, 0, hd)), DoorDesigns.look(key, spec.name),
			{"c": c, "outer": 0.99, "hang": -0.1, "back": -0.16, "front": 0.07, "pair": true, "swing": 95.0, "solids": solids})
		return
	TownDoor.make(node, "Door", Transform3D(Basis.IDENTITY, Vector3(door_x, 0, hd)), DoorDesigns.look(key, spec.name), {"solids": solids, "room": room})
	if spec.get("back_door", false):
		TownDoor.make(node, "BackDoor", Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, -hd)), DoorDesigns.look("", spec.name + " back"), {"solids": solids, "room": room})
	for d: Array in _inner_doors:
		TownDoor.make(node, d[0], Transform3D(Basis(Vector3.UP, deg_to_rad(d[2])), d[1]), DoorDesigns.look(d[3], d[0]),
			{"c": 0.53, "h": 2.2, "outer": 0.6, "top": 2.35, "hang": -0.13, "back": -0.19, "front": 0.01, "solids": solids, "swing": 110.0})


# ---------------------------------------------------------------- shell

## Where the turret and the chimney stand, decided before anything goes on the
## walls, so no window, post or sign ends up half inside them.
var _turret_at := Vector3.ZERO      # centre x, centre z, radius (0 = none)
var _stack_at := Vector3.ZERO       # chimney: x, z, half width (0 = none)


func _plan_towers() -> void:
	var out_hw := hw + jetty * (floors - 1)
	var side := int(spec.get("turret", 0))
	if side != 0:
		_turret_at = Vector3(side * (out_hw - 0.2), hd - 0.2, rng.randf_range(1.5, 1.9))
	if spec.get("chimney", true):
		var cs := 1.0 if rng.randf() < 0.5 else -1.0
		if side != 0:
			cs = -float(side)
		var k: float = spec.get("stack", 1.0)
		_stack_at = Vector3(cs * (out_hw + 0.45 + (k - 1.0) * 0.5), rng.randf_range(-hd * 0.4, hd * 0.2), 0.72 * k)


## The next window belongs to another room: roll its hours.
func light_window(ground: bool) -> void:
	tm.glass = Hours.window(spec.get("trade_look", ""), ground, _night)


## The side wall with neither chimney nor turret on it: where the yard goes.
func yard_side() -> float:
	if _stack_at.z > 0.0:
		return -signf(_stack_at.x)
	return -signf(_turret_at.x) if _turret_at.z > 0.0 else 1.0


## The same answer before the house is built, from its spec (the first roll in _plan_towers).
static func yard_side_of(s: Dictionary) -> float:
	var t := float(s.get("turret", 0))
	if not s.get("chimney", true):
		return -t if t != 0.0 else 1.0
	if t != 0.0:
		return t
	var dice := RandomNumberGenerator.new()
	dice.seed = int(s.get("seed", hash(s.name)))
	return -1.0 if dice.randf() < 0.5 else 1.0


## A point on the roof: x along the ridge, t from eave (0) to ridge (1), side +1 front, -1 back.
func on_roof(x: float, t: float, side: float) -> Vector3:
	var ridge: Vector3 = markers._ridge
	var sag: Vector3 = markers._sag
	var half := top_hw + 0.6
	var tx := clampf((x + half) / (2.0 * half), 0.0, 1.0)
	var foot: float = top_y + markers.get("_dip", 0.0)
	var pitch := (ridge.y - foot) / top_hd
	var top := ridge.y - sag.x * sin(PI * tx)
	var eave := foot - 0.6 * pitch
	return Vector3(x, lerpf(eave, top, t * t * 0.35 + t * 0.65) + sin(deg_to_rad(sag.y)) * x, side * (top_hd + 0.6) * (1.0 - t))


## Is there room on a wall? `p` is the middle (building space), `along` the
## wall's direction, `half` how far it reaches to each side.
func _free(p: Vector3, along: Vector3, half: float) -> bool:
	for k in 5:
		var q := p + along * half * (k / 2.0 - 1.0)
		if _turret_at.z > 0.0 and Vector2(q.x - _turret_at.x, q.z - _turret_at.y).length() < _turret_at.z + 0.2:
			return false
		if _stack_at.z > 0.0 and absf(q.x - _stack_at.x) < _stack_at.z + 0.25 and absf(q.z - _stack_at.y) < _stack_at.z + 0.08:
			return false
	return true


func _shell() -> void:
	_plan_towers()
	_plan_stairs()
	var wall: String = spec.get("wall", "plaster")
	var above: String = spec.get("upper", wall)
	# plinth band (stone) with a gap for the door
	_ring_walls(0.0, 0.55, hw + 0.08, hd + 0.08, 0.2, "stone_dark", true)
	# ground floor
	if _open:
		_floor_slab(0.0, hw - T, hd - T, spec.get("floor_mat", "floor"), false)
		var mark := window_spots.size()
		_windows(0.0, h1, hw, hd, true)
		var holes := _holes(mark, 1.25)
		if spec.get("range", false):      # the Grey Goose shoots out of its back wall
			holes.append(GooseYard.hole(hd))
			GooseYard.front(tm, far_panes, hd)
			for turn: float in [0.0, 180.0]:
				GooseYard.gable(tm, hd, turn, hw, h1, float(spec.get("pitch", 1.0)))
		_ring_walls(0.0, h1, hw, hd, T, wall, true, holes)
	else:
		_ring_walls(0.0, h1, hw, hd, T, wall, true)
		_floor_slab(0.0, hw - T, hd - T, spec.get("floor_mat", "floor_stone" if spec.get("stone_floor", false) else "floor"), false)
		_windows(0.0, h1, hw, hd, true)
	if spec.get("timber_ground", false):
		_timber(0.0, h1, hw, hd, true)
	_corner_quoins(0.0, h1, hw, hd, wall)
	_door()
	if spec.get("back_door", false):
		_back_door()
	await Pace.rest("house: ground floor")
	# upper floors
	var y := h1
	var cur_hw := hw
	var cur_hd := hd
	for f in range(1, floors):
		var nhw := cur_hw + jetty
		var nhd := cur_hd + jetty
		_joists(y, cur_hw, cur_hd, nhw, nhd)
		_floor_slab(y, nhw - 0.02, nhd - 0.02, "floor_dark", spec.get("stairs", false), f)
		if _open:
			var mark := window_spots.size()
			_windows(y + 0.15, hu, nhw, nhd, false)
			_ring_walls(y + 0.15, hu, nhw, nhd, T, above, false, _holes(mark, 1.15))
		else:
			_ring_walls(y + 0.15, hu, nhw, nhd, T, above, false)
			_windows(y + 0.15, hu, nhw, nhd, false)
		if spec.get("timber", true):
			_timber(y + 0.15, hu, nhw, nhd, false)
		y += 0.15 + hu
		cur_hw = nhw
		cur_hd = nhd
		await Pace.rest("house: upper floor")
	top_y = y
	top_hw = cur_hw
	top_hd = cur_hd
	_roof(above)
	await Pace.rest("house: roof")
	if spec.get("turret", 0) != 0:
		_turret(int(spec.turret))
	if spec.get("chimney", true):
		_chimney()
	await Pace.rest("house: turret and chimney")
	if spec.get("porch", false):
		_porch()
	if spec.get("ivy", false):
		_ivy()
	if String(spec.get("title", "")) != "":
		_sign(spec.title)
	await Pace.rest("house: porch, ivy, sign")
	_details()
	await Pace.rest("house: details")
	# interior lights
	lights.append([Vector3(0, h1 - 0.6, 0), Color(1.0, 0.74, 0.45), 0.4 if spec.get("kind", "") == "vault" else 1.5, maxf(w, d) * 0.95])


## The windows put in since `from`, as openings to leave in the walls: [middle, width, height].
func _holes(from: int, wh: float) -> Array:
	var out := []
	for e: Array in window_spots.slice(from):
		out.append([e[0], 0.95, wh])
	return out


## One stretch of wall, a box with openings left in it. What walks can't climb
## through them: each keeps its collider.
func _pierced(c: Vector3, size: Vector3, mat: String, holes: Array) -> void:
	var along := 0 if size.x > size.z else 2
	var lo := c - size / 2
	var hi := c + size / 2
	var mine := []
	for e: Array in holes:
		var p: Vector3 = e[0]
		if p[along] > lo[along] and p[along] < hi[along] and absf(p[2 - along] - c[2 - along]) < size[2 - along] / 2 + 0.3 and p.y > lo.y and p.y < hi.y:
			mine.append(e)
	if mine.is_empty():
		tm.box(c, size, mat)
		return
	mine.sort_custom(func(a: Array, b: Array) -> bool: return a[0][along] < b[0][along])
	var s := BoxShape3D.new()
	s.size = size
	tm.add_shape(s, Transform3D(Basis(), c))
	var piece := func(a0: float, a1: float, y0: float, y1: float) -> void:
		if a1 - a0 < 0.01 or y1 - y0 < 0.01:
			return
		var pc := c
		var ps := size
		pc[along] = (a0 + a1) / 2
		ps[along] = a1 - a0
		pc.y = (y0 + y1) / 2
		ps.y = y1 - y0
		if _open:      # only the outer skin: the rooms' own walls and splayed windows stand behind it
			ps[2 - along] = 0.09
			pc[2 - along] += signf(c[2 - along]) * (size[2 - along] - 0.09) / 2
		tm.box(pc, ps, mat, Vector3.ZERO, false)
	var at: float = lo[along]
	for e: Array in mine:
		var u: float = e[0][along]
		piece.call(at, u - e[1] / 2, lo.y, hi.y)
		piece.call(u - e[1] / 2, u + e[1] / 2, lo.y, e[0].y - e[2] / 2)
		piece.call(u - e[1] / 2, u + e[1] / 2, e[0].y + e[2] / 2, hi.y)
		at = u + e[1] / 2
	piece.call(at, hi[along], lo.y, hi.y)


## Four walls (outer faces at +-ohw, +-ohd). The front (+Z) wall gets the doorway.
func _ring_walls(y0: float, h: float, ohw: float, ohd: float, t: float, mat: String, with_door: bool, holes := []) -> void:
	var yc := y0 + h / 2
	# back (split around a back doorway when the spec asks for one)
	if with_door and spec.get("back_door", false):
		var bz := -ohd + t / 2
		_pierced(Vector3((-ohw - DW / 2) / 2, yc, bz), Vector3(ohw - DW / 2, h, t), mat, holes)
		_pierced(Vector3((ohw + DW / 2) / 2, yc, bz), Vector3(ohw - DW / 2, h, t), mat, holes)
		if y0 + h > DH + 0.1:
			_pierced(Vector3(0, (DH + y0 + h) / 2, bz), Vector3(DW, y0 + h - DH, t), mat, holes)
	else:
		_pierced(Vector3(0, yc, -ohd + t / 2), Vector3(ohw * 2, h, t), mat, holes)
	# sides
	_pierced(Vector3(-ohw + t / 2, yc, 0), Vector3(t, h, ohd * 2 - 2 * t), mat, holes)
	_pierced(Vector3(ohw - t / 2, yc, 0), Vector3(t, h, ohd * 2 - 2 * t), mat, holes)
	# front
	var fz := ohd - t / 2
	if not with_door:
		_pierced(Vector3(0, yc, fz), Vector3(ohw * 2, h, t), mat, holes)
		return
	var l0 := -ohw
	var l1 := door_x - DW / 2
	var r0 := door_x + DW / 2
	var r1 := ohw
	if l1 - l0 > 0.01:
		_pierced(Vector3((l0 + l1) / 2, yc, fz), Vector3(l1 - l0, h, t), mat, holes)
	if r1 - r0 > 0.01:
		_pierced(Vector3((r0 + r1) / 2, yc, fz), Vector3(r1 - r0, h, t), mat, holes)
	var top := y0 + h
	if top > DH + 0.1:
		_pierced(Vector3(door_x, (DH + top) / 2, fz), Vector3(DW, top - DH, t), mat, holes)


func _floor_slab(y: float, ihw: float, ihd: float, mat: String, stair_hole: bool, f := 1) -> void:
	if _open:
		_hidden_slab(y, ihw, ihd, mat, stair_hole)
		return
	if y == 0.0:
		tm.box(Vector3(0, FLOOR_TOP - 0.1, 0), Vector3(ihw * 2, 0.2, ihd * 2), mat)
		return
	var t := 0.15
	if not stair_hole:
		tm.box(Vector3(0, y + t / 2, 0), Vector3(ihw * 2, t, ihd * 2), mat)
		return
	# hole over the stair run (a rectangle; the floor is laid in up to four pieces round it)
	var hole: Rect2 = flights[f - 1].hole
	var x0: float = maxf(hole.position.x, -ihw)
	var x1: float = minf(hole.end.x, ihw)
	var z0: float = maxf(hole.position.y, -ihd)
	var z1: float = minf(hole.end.y, ihd)
	if z1 < ihd:
		tm.box(Vector3(0, y + t / 2, (z1 + ihd) / 2), Vector3(ihw * 2, t, ihd - z1), mat)
	if z0 > -ihd:
		tm.box(Vector3(0, y + t / 2, (-ihd + z0) / 2), Vector3(ihw * 2, t, z0 + ihd), mat)
	if x0 > -ihw:
		tm.box(Vector3((-ihw + x0) / 2, y + t / 2, (z0 + z1) / 2), Vector3(x0 + ihw, t, z1 - z0), mat)
	if x1 < ihw:
		tm.box(Vector3((x1 + ihw) / 2, y + t / 2, (z0 + z1) / 2), Vector3(ihw - x1, t, z1 - z0), mat)
	# railing along the hole's open edges
	_railing(Vector3(x0, y + t, z1 + 0.04), Vector3(x1, y + t, z1 + 0.04), f)
	var low := x0 if flights[f - 1].get("side", -1.0) < 0.0 else x1      # the end where the stair is still far below
	if flights[f - 1].form == "corner" or f > 1:
		_railing(Vector3(low, y + t, z0), Vector3(low, y + t, z1 + 0.04), f)


var _railings := {}      # floor -> [[from, to]...]


func _railing(a: Vector3, b: Vector3, f: int) -> void:
	_railings[f] = _railings.get(f, []) + [[a, b]]
	var s := BoxShape3D.new()
	s.size = (b - a).abs() + Vector3(0.08, 0.98, 0.08)
	tm.add_shape(s, Transform3D(Basis(), (a + b) * 0.5 + Vector3(0, 0.49, 0)), "wood")


## Under the boards of an "open" house (LilyRooms lays those): what one stands
## on, and upstairs a sheet that keeps the sun out of the room below.
func _hidden_slab(y: float, ihw: float, ihd: float, mat: String, stair_hole: bool) -> void:
	var t := 0.15
	var parts := [Rect2(-ihw, -ihd, ihw * 2, ihd * 2)]
	if spec.get("hall", false) and y > 0.0:      # open to the roof: only what closes the walls where they step out
		var rim := 0.40 + jetty
		parts = [Rect2(-ihw, -ihd, ihw * 2, rim), Rect2(-ihw, ihd - rim, ihw * 2, rim), Rect2(-ihw, -ihd, rim, ihd * 2), Rect2(ihw - rim, -ihd, rim, ihd * 2)]
	elif stair_hole:
		var sr := _stair_rect()
		var x1 := minf(sr.x1, ihw)
		parts = [Rect2(-ihw, sr.z1, ihw * 2, ihd - sr.z1), Rect2(-ihw, -ihd, ihw * 2, sr.z0 + ihd),
			Rect2(-ihw, sr.z0, sr.x0 + ihw, sr.z1 - sr.z0), Rect2(x1, sr.z0, ihw - x1, sr.z1 - sr.z0)]
	for r: Rect2 in parts:
		if r.size.x < 0.02 or r.size.y < 0.02:
			continue
		var c := Vector3(r.get_center().x, (FLOOR_TOP if y == 0.0 else y + t) - t / 2, r.get_center().y)
		var s := BoxShape3D.new()
		s.size = Vector3(r.size.x, t, r.size.y)
		tm.add_shape(s, Transform3D(Basis(), c), mat)
		tm.box(c - Vector3(0, 0.05, 0), Vector3(r.size.x, 0.05, r.size.y), mat, Vector3.ZERO, false)


## Which way up fits this house (needs to know where the chimney is).
## What householders.gd needs to know: floors, how wide they are, the way up each stair, private rooms.
func _house_facts() -> Dictionary:
	var ys := []
	var half := []
	for f in floors:
		ys.append(floor_y(f))
		half.append(Vector2(hw + jetty * f - T, hd + jetty * f - T))
	return {"floors": ys, "half": half, "top": top_y, "round": spec.get("round", false), "rooms": private_rooms,
		"ways": preload("res://scripts/outpost/stores/store_rooms.gd").UPSTAIRS[spec.rooms].ways if spec.get("hall", false) else flights.slice(0, floors - 1).map(func(fl: Dictionary) -> Array: return Stairs.path(self, fl))}


func _plan_stairs() -> void:
	if spec.get("stairs", false) and not _open:
		flights = Stairs.plan(self)


## How high floor f lies: 0 is the ground floor.
func floor_y(f: int) -> float:
	if f == 0:
		return FLOOR_TOP
	if spec.get("round", false):
		return h1 + (floors - 1) * hu if f == floors else h1 + 0.15 + (f - 1) * hu
	return h1 + 0.15 + (f - 1) * (hu + 0.15)


func _stair_rect() -> Dictionary:
	if not flights.is_empty():
		return Stairs.rect(self, flights[0])
	# Lily's: up the right wall from near the front (foot at z1) to the back (top at z0)
	var foot := hd - T - 0.9
	return {"x0": hw - T - 1.4, "x1": hw - T, "z0": foot - STAIR_RUN, "z1": foot, "run": STAIR_RUN, "side": true}


func _windows(y0: float, h: float, ohw: float, ohd: float, ground: bool) -> void:
	var faces := [
		[Vector3(0, 0, ohd), 0.0, ohw * 2, true],
		[Vector3(0, 0, -ohd), 180.0, ohw * 2, false],
		[Vector3(ohw, 0, 0), 90.0, ohd * 2, false],
		[Vector3(-ohw, 0, 0), -90.0, ohd * 2, false],
	]
	var shutter_mat: String = spec.get("shutters", ["shutter_slate", "shutter_clay", "shutter_bare", "shutter_moss"][rng.randi() % 4])
	var hole := absi(hash(spec.get("name", ""))) % 4      # what the joiner cut through them: one mark per house
	var wall_mat: String = spec.get("wall", "plaster") if ground else spec.get("upper", spec.get("wall", "plaster"))
	var stone_wall := wall_mat.begins_with("stone") or wall_mat == "brick"
	var barred: bool = ground and spec.get("kind", "") in ["vault", "stash"]
	for f in faces:
		var length: float = f[2]
		var n := int((length - 1.2) / 2.7)
		if n < 1:
			continue
		if ground and spec.get("blind_yard", false) and f[1] == yard_side() * 90.0:
			continue      # something hangs or is painted there
		if ground and spec.get("range", false) and f[1] == 180.0:
			continue
		tm.push_at(f[0], f[1])
		for i in n:
			var x := -length / 2 + (i + 0.5) * length / n
			if ground and f[3] and absf(x - door_x) < DW / 2 + 1.0:
				continue
			if ground and f[1] == 180.0 and spec.get("back_door", false) and absf(x) < DW / 2 + 1.0:
				continue      # the back doorway
			if not ground and f[3] and absf(x - door_x) < 1.0 and spec.get("trade_look", "") in OVER_DOOR and y0 < h1 + 0.5:
				continue      # its sign hangs here
			var wy := y0 + h * 0.52
			var ww := 0.95
			# Beside a tower or chimney: move over a little, or leave it out.
			var fb := Basis(Vector3.UP, deg_to_rad(f[1]))
			var at := func(u: float) -> Vector3: return (f[0] as Vector3) + fb * Vector3(u, 0, 0.1)
			var moved := false
			if not _free(at.call(x), fb.x, 0.72):
				var found := false
				for off: float in [0.3, -0.3, 0.55, -0.55]:
					if _free(at.call(x + off), fb.x, 0.72) and absf(x + off) < length / 2 - 0.8:
						x += off
						found = true
						moved = true
						break
				if not found:
					continue
			light_window(ground)
			window_spots.append([at.call(x) + Vector3(0, wy, 0), fb.z])
			var wh: float = spec.get("window_h", 1.25) if ground else 1.15
			var arched: bool = spec.get("arched_windows", false)
			# outside: sill, frame, pane, shutters
			tm.box(Vector3(x, wy - wh / 2 - 0.06, 0.05), Vector3(ww + 0.3, 0.1, 0.22), "wood_dark", Vector3.ZERO, false)
			tm.box(Vector3(x, wy + wh / 2 + 0.05, 0.03), Vector3(ww + 0.2, 0.12, 0.1), "wood_dark", Vector3.ZERO, false)
			for sx in [-1, 1]:
				tm.box(Vector3(x + sx * (ww / 2 + 0.04), wy, 0.03), Vector3(0.09, wh, 0.1), "wood_dark", Vector3.ZERO, false)
			if _open:       # real glass, seen into (LilyRooms); from afar a lit pane like the others
				far_panes.xf = tm.xf
				far_panes.glass = tm.glass
				far_panes.box(Vector3(x, wy, -0.05), Vector3(ww, wh, 0.02), "pane", Vector3.ZERO, false)
			else:
				tm.box(Vector3(x, wy, 0.015), Vector3(ww, wh, 0.02), "pane", Vector3.ZERO, false)
				tm.box(Vector3(x, wy, 0.04), Vector3(0.05, wh, 0.03), "wood_dark", Vector3.ZERO, false)
				tm.box(Vector3(x, wy + 0.1, 0.04), Vector3(ww, 0.05, 0.03), "wood_dark", Vector3.ZERO, false)
			if stone_wall:
				TownDetails.stone_window(tm, x, wy, ww, wh, arched)
			if barred:
				for k in 4:
					tm.box(Vector3(x - ww / 2 + (k + 0.5) * ww / 4, wy, 0.1), Vector3(0.035, wh, 0.035), "iron", Vector3.ZERO, false)
			if arched:
				_arch_head(x, wy + wh / 2 + 0.1, ww / 2, "stone_big" if stone_wall else "wood_dark")
			if rng.randf() < 0.7 and not moved:
				for sx in [-1, 1]:
					if not _free(at.call(x + sx * 0.85), fb.x, 0.28):
						continue
					var ang: float = sx * rng.randf_range(20, 70)
					if not _open:      # folded back toward the wall, never quite flat
						ang = -sx * remap(absf(ang), 20.0, 70.0, 6.0, 38.0)
					if wh > 2.0:
						continue      # nobody shutters a church window
					tm.push_at(Vector3(x + sx * (ww / 2 + 0.08), wy, 0.06), ang)
					StreetArt.shutter(tm, 0.52, wh + 0.05, sx, shutter_mat, hole, i + int(f[1]))
					tm.pop()
			if spec.get("flowers", true) and (spec.get("flowers_all", false) or rng.randf() < 0.5):
				_flower_box(Vector3(x, wy - wh / 2 - 0.2, 0.22), ww + 0.2)
			if _open:
				continue
			if y0 < h1:
				inner_windows.append([tm.xf, x, wy, ww, wh])
			elif spec.get("stairs", false):
				var up := roundi((y0 - h1 - 0.15) / (hu + 0.15)) + 1
				upper_windows[up] = upper_windows.get(up, []) + [[tm.xf, x, wy, ww, wh]]
		tm.pop()


## A round top over a window: glass in the half circle, stones or wood around it.
func _arch_head(x: float, y: float, r: float, trim: String) -> void:
	var n := 8
	var c := Vector3(x, y, 0.025)
	for i in n:
		var a0 := PI * i / n
		var a1 := PI * (i + 1) / n
		tm.tri(c, c + Vector3(cos(a0) * r, sin(a0) * r, 0), c + Vector3(cos(a1) * r, sin(a1) * r, 0), "pane")
		var am := (a0 + a1) * 0.5
		tm.box(Vector3(x + cos(am) * (r + 0.07), y + sin(am) * (r + 0.07), 0.04), Vector3(0.15, PI * (r + 0.14) / n, 0.11), trim, Vector3(0, 0, rad_to_deg(am)), false)
	tm.box(Vector3(x, y + r * 0.5, 0.04), Vector3(0.04, r, 0.03), "wood_dark", Vector3.ZERO, false)


## A tower window, facing +Z in the current frame: leaded glass set back in a
## stone surround with a round top.
func _slit(ww: float, wh: float) -> void:
	tm.box(Vector3(0, 0, 0.0), Vector3(ww, wh, 0.06), "pane", Vector3.ZERO, false)
	for sx in [-1, 1]:
		for k in 3:
			tm.box(Vector3(sx * (ww / 2 + 0.07), (k - 1) * wh / 3, 0.02), Vector3(0.14 + 0.05 * (k % 2), wh / 3 - 0.015, 0.16), "stone_big", Vector3.ZERO, false)
	tm.box(Vector3(0, 0, 0.04), Vector3(0.035, wh, 0.03), "wood_dark", Vector3.ZERO, false)
	tm.box(Vector3(0, 0.05, 0.04), Vector3(ww, 0.035, 0.03), "wood_dark", Vector3.ZERO, false)
	tm.box(Vector3(0, -wh / 2 - 0.06, 0.05), Vector3(ww + 0.4, 0.1, 0.22), "stone_big", Vector3.ZERO, false)
	_arch_head(0, wh / 2, ww / 2, "stone_big")


func _flower_box(c: Vector3, width: float) -> void:
	tm.box(c, Vector3(width, 0.22, 0.26), "wood", Vector3.ZERO, false)
	var col: Color = tm.Herbs.petal(rng)
	var n := int(width / 0.27)
	for i in n:
		var x := c.x - width / 2 + (i + 0.5) * width / n
		tm.herb("box", Vector3(x, c.y + 0.1, c.z), rng.randf_range(0.95, 1.15), 0.0, col if i % 3 != 2 else Color(0.93, 0.92, 0.86))


## Exposed timber frame: sill, top plate, posts and braces on the outer faces.
func _timber(y0: float, h: float, ohw: float, ohd: float, ground: bool) -> void:
	var faces := [[Vector3(0, 0, ohd), 0.0, ohw * 2, true], [Vector3(0, 0, -ohd), 180.0, ohw * 2, false],
		[Vector3(ohw, 0, 0), 90.0, ohd * 2, false], [Vector3(-ohw, 0, 0), -90.0, ohd * 2, false]]
	for f in faces:
		var length: float = f[2]
		tm.push_at(f[0], f[1])
		tm.box(Vector3(0, y0 + 0.1, 0.03), Vector3(length + 0.1, 0.2, 0.1), "timber", Vector3.ZERO, false)
		tm.box(Vector3(0, y0 + h - 0.1, 0.03), Vector3(length + 0.1, 0.2, 0.1), "timber", Vector3.ZERO, false)
		var n := int((length - 1.2) / 2.7)
		var xs := [-length / 2 + 0.1, length / 2 - 0.1]
		for i in n + 1:
			if n >= 1:
				xs.append(-length / 2 + i * length / n)
		for x in xs:
			if ground and f[3] and absf(x - door_x) < DW / 2 + 0.2:
				continue
			var fb := Basis(Vector3.UP, deg_to_rad(f[1]))
			if not _free((f[0] as Vector3) + fb * Vector3(x, 0, 0.0), fb.x, 0.02):
				continue
			tm.box(Vector3(x, y0 + h / 2, 0.03), Vector3(0.18, h, 0.1), "timber", Vector3.ZERO, false)
		# braces in the corners, leaning in like an old frame
		if n >= 1:
			for sx in [-1, 1]:
				var bx: float = sx * (length / 2 - 0.55)
				tm.box(Vector3(bx, y0 + h * 0.3, 0.03), Vector3(0.14, h * 0.55, 0.09), "timber", Vector3(0, 0, sx * 38.0), false)
		tm.pop()


## Hewn corner stones on every masonry, brick or plaster house, over a bigger
## one in the plinth.
func _corner_quoins(y0: float, h: float, ohw: float, ohd: float, wall: String) -> void:
	var own := RandomNumberGenerator.new()   # (its own dice: the rest of the house stays as it was)
	own.seed = hash(spec.get("name", "")) + 5
	var stone := wall
	if wall.begins_with("plaster") or wall == "brick":
		stone = "stone_warm" if rng.randf() < 0.5 else "stone"
	elif not wall.begins_with("stone"):
		return
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			var out := Vector2(sx, sz)
			Stones.corner(tm, Vector3(sx * (ohw + 0.08), y0 - 0.1, sz * (ohd + 0.08)), out, y0 + 0.56, "stone_dark_cut", own, T + 0.02, 0.7)
			Stones.corner(tm, Vector3(sx * ohw, y0 + 0.56, sz * ohd), out, y0 + h - 0.05, stone + "_cut", own, T - 0.02)


func _joists(y: float, ihw: float, ihd: float, ohw: float, ohd: float) -> void:
	var x := -ihw + 0.3
	while x < ihw:
		tm.box(Vector3(x, y - 0.06, ihd + (ohd - ihd) / 2), Vector3(0.16, 0.16, ohd - ihd + 0.1), "timber", Vector3.ZERO, false)
		tm.box(Vector3(x, y - 0.06, -ihd - (ohd - ihd) / 2), Vector3(0.16, 0.16, ohd - ihd + 0.1), "timber", Vector3.ZERO, false)
		x += 0.7
	# carved brackets under the corners
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			tm.box(Vector3(sx * (ihw + 0.1), y - 0.5, sz * (ihd + 0.15)), Vector3(0.14, 0.9, 0.14), "timber", Vector3(sz * 30.0, 0, 0), false)


func _door() -> void:
	var stone_frame: bool = String(spec.get("wall", "plaster")).begins_with("stone")
	tm.push_at(Vector3(door_x, 0, hd), 0)
	if stone_frame:
		# voussoir arch around the doorway, full in the shoulders so an open door passes under it
		for i in 9:
			var a := PI * float(i) / 8.0
			var r := DW / 2 + 0.18
			tm.hewn(Vector3(cos(a) * r, DH - 0.55 + pow(maxf(sin(a), 0.0), 0.62) * 0.8, 0.05), Vector3(0.38, 0.34, 0.2), "stone_big", Vector3(0, 0, rad_to_deg(a) - 90), false)
		for sx in [-1, 1]:
			for k in 5:    # jamb stones, long and short
				var jh := (DH - 0.55) / 5.0
				var jw := 0.38 if k % 2 else 0.28
				tm.hewn(Vector3(sx * (DW / 2 + 0.01 + jw * 0.5), (k + 0.5) * jh, 0.04), Vector3(jw, jh - 0.012, 0.2), "stone_big", Vector3.ZERO, false)
	else:
		for sx in [-1, 1]:
			tm.box(Vector3(sx * (DW / 2 + 0.08), DH / 2, 0.04), Vector3(0.18, DH, 0.12), "timber", Vector3.ZERO, false)
		tm.box(Vector3(0, DH + 0.1, 0.05), Vector3(DW + 0.6, 0.24, 0.14), "timber", Vector3.ZERO, false)
	if spec.get("rooms", "") == "lily":      # an oak frame where the stone meets the rooms' own jambs
		for sx in [-1, 1]:
			tm.box(Vector3(sx * (DW / 2 + 0.005), (DH - 0.42) / 2, 0.03), Vector3(0.13, DH - 0.42, 0.13), "timber", Vector3(0, 0, sx * 0.3), false)
		tm.box(Vector3(0, 0.02, 0.02), Vector3(DW + 0.1, 0.09, 0.16), "timber", Vector3.ZERO, false)
	if not spec.has("door_mat"):
		rng.randi()      # the old leaf's colour; the rolls after it stay as they were
	# doorstep stone (dished where feet have worn it) and a little lantern by the door
	_doorstep()
	TownFurniture.lantern(tm, Vector3(DW / 2 + 0.45, DH + 0.1, 0.35), "lantern", 1.0)
	tm.box(Vector3(DW / 2 + 0.45, DH + 0.12, 0.17), Vector3(0.05, 0.05, 0.4), "iron", Vector3.ZERO, false)
	tm.pop()


## A plain timber frame round the back doorway, with a doorstep outside (the
## garden side). The doors themselves: _hang_doors().
func _back_door() -> void:
	tm.push_at(Vector3(0, 0, -hd), 180)
	for sx in [-1, 1]:
		tm.box(Vector3(sx * (DW / 2 + 0.08), DH / 2, 0.04), Vector3(0.18, DH, 0.12), "timber", Vector3.ZERO, false)
	tm.box(Vector3(0, DH + 0.1, 0.05), Vector3(DW + 0.6, 0.24, 0.14), "timber", Vector3.ZERO, false)
	_doorstep()
	tm.box(Vector3(0, FLOOR_TOP - 0.09, -T * 0.5), Vector3(DW, 0.18, T + 0.1), "timber", Vector3.ZERO, false)   # sill through the wall
	tm.pop()


## A hewn doorstep in the door's frame: one long stone, or two where the
## mason ran short, each lying a little askew, with a pinning stone beside it.
func _doorstep() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = drng.seed + int(tm.xf.origin.x * 13.0) + int(tm.xf.origin.z * 7.0)
	var w := DW + r.randf_range(0.35, 0.6)
	if r.randf() < 0.35:
		var cut := r.randf_range(0.4, 0.6) * w
		Stones.block(tm, Vector3(-w * 0.5 + cut * 0.5, 0.035, 0.5), Vector3(cut - 0.02, 0.13, r.randf_range(0.8, 0.95)), "flagstone_cut", Vector3(r.randfn(0, 0.6), r.randfn(0, 2.0), r.randfn(0, 0.6)), 3)
		Stones.block(tm, Vector3(w * 0.5 - (w - cut) * 0.5, 0.03, 0.48), Vector3(w - cut - 0.02, 0.12, r.randf_range(0.78, 0.92)), "flagstone_cut", Vector3(r.randfn(0, 0.6), r.randfn(0, 2.0), r.randfn(0, 0.6)), 3)
	else:
		Stones.block(tm, Vector3(r.randf_range(-0.06, 0.06), 0.035, 0.5), Vector3(w, 0.13, r.randf_range(0.82, 0.98)), "flagstone_cut", Vector3(r.randfn(0, 0.5), r.randfn(0, 1.5), r.randfn(0, 0.5)), 3)
	if r.randf() < 0.6:
		var sx := 1.0 if r.randf() < 0.5 else -1.0
		Stones.block(tm, Vector3(sx * (w * 0.5 + 0.2), 0.0, r.randf_range(0.3, 0.7)), Vector3(r.randf_range(0.18, 0.3), 0.1, r.randf_range(0.18, 0.3)), "flagstone_cut", Vector3(r.randf_range(-8, 8), r.randf_range(0, 90), r.randf_range(-8, 8)), 3)


func _roof(gable_mat: String) -> void:
	var roof_mat: String = spec.get("roof", "shingle_red")
	match String(spec.get("roof_form", "gable")):
		"flat":
			_battlements()
			return
		"steps":
			_stepped_roof()
			return
		"hip", "terrace":
			var cut: bool = spec.roof_form == "terrace"
			var rise: float = spec.get("pitch", 0.8) * top_hd * (0.45 if cut else 1.0)
			var rx := top_hw * 0.62 if cut else maxf(top_hw - top_hd, 0.0) + 0.35
			var rz := top_hd * 0.62 if cut else 0.0
			var hy := hip_roof(tm, top_hw, top_hd, rx, rz, top_y, rise, roof_mat, 0.6, 0.12, true)
			markers["_ridge"] = Vector3(0, hy, 0)
			markers["_sag"] = Vector3.ZERO
			return
	var pitch: float = spec.get("pitch", rng.randf_range(0.85, 1.25))
	var sag: float = spec.get("sag", rng.randf_range(0.08, 0.28))
	var flare: float = spec.get("flare", rng.randf_range(0.1, 0.35))
	var lean: float = spec.get("lean", rng.randf_range(-1.2, 1.2))
	# The slope dips below a straight line on its way up: lift the roof so the top
	# of the wall doesn't come through it, and carry the gables up to meet it.
	var along_x: bool = top_hw >= top_hd and not spec.get("gable_front", false)
	var deep := top_hd if along_x else top_hw
	var wide := top_hw if along_x else top_hd
	var s0 := 0.6 / (deep + 0.6)
	var dip := 0.35 * (s0 - s0 * s0) * (deep + 0.6) * pitch + sag * s0
	markers["_dip"] = dip
	for sx: float in [-1.0, 1.0]:
		# the roof leans, so on one side its gable starts higher: follow it, or light falls in through the slit
		var tall := dip + maxf(sx * (1.0 if along_x else -1.0) * wide * sin(deg_to_rad(lean)), 0.0)
		var at := Vector3(sx * (wide - 0.15), top_y + tall / 2, 0)
		var size := Vector3(0.3, tall + 0.02, deep * 2 - 0.5)
		if not along_x:
			at = Vector3(0, at.y, at.x)
			size = Vector3(size.z, size.y, size.x)
		tm.box(at, size, gable_mat, Vector3.ZERO, false)
	if along_x:
		tm.push_at(Vector3.ZERO, 0, Vector3(0, 0, lean))
		var ry := tm.gable_roof(Vector3.ZERO, top_hw * 2, top_hd * 2, top_y + dip, pitch, roof_mat, 0.6, sag, flare, 0.22, gable_mat)
		TownDetails.ridge(tm, top_hw + 0.6, ry, sag, roof_mat, drng)
		_rafters(top_hw, top_hd, true)
		tm.pop()
		markers["_ridge"] = Vector3(0, ry, 0)
		markers["_sag"] = Vector3(sag, lean, 0)
	else:
		tm.push_at(Vector3.ZERO, 90, Vector3(0, 0, lean))
		var ry := tm.gable_roof(Vector3.ZERO, top_hd * 2, top_hw * 2, top_y + dip, pitch, roof_mat, 0.6, sag, flare, 0.22, gable_mat)
		TownDetails.ridge(tm, top_hd + 0.6, ry, sag, roof_mat, drng)
		_rafters(top_hd, top_hw, false)
		tm.pop()
		markers["_ridge"] = Vector3(0, ry, 0)
		markers["_sag"] = Vector3(sag, lean, 1)


## Four slopes with a slight sweep, meeting in a ridge (rx long) or, with rz,
## cut off flat on top. Returns the height of the top.
static func hip_roof(m: TownMesh, ax: float, az: float, rx: float, rz: float, y0: float, rise: float, mat: String, over := 0.6, flare := 0.12, collide := false) -> float:
	var n := 6
	var eave := rise / maxf(az, 0.1) * over * 0.7
	var rings := []
	var up := [0.0]
	for i in n + 1:
		var t := float(i) / n
		var hx := lerpf(ax + over, rx, t)
		var hz := lerpf(az + over, rz, t)
		var y := y0 - eave + (rise + eave) * (t * t * 0.35 + t * 0.65)
		var lift := flare * (1.0 - t) * (1.0 - t)
		rings.append([Vector3(-hx, y + lift, hz), Vector3(hx, y + lift, hz), Vector3(hx, y + lift, -hz), Vector3(-hx, y + lift, -hz)])
		if i > 0:
			var q: Array = rings[i - 1]
			up.append(float(up[i - 1]) + Vector2(rings[i][0].y - q[0].y, q[0].z - rings[i][0].z).length())
	for i in n:
		for k in 4:
			var a: Vector3 = rings[i][k]
			var b: Vector3 = rings[i][(k + 1) % 4]
			var c: Vector3 = rings[i + 1][(k + 1) % 4]
			var e: Vector3 = rings[i + 1][k]
			var nn := (b - a).cross(e - a).normalized()
			if nn.y < 0.0:
				nn = -nn
			var ax2 := (b - a).normalized()
			m.quad(a, b, c, e, mat, [Vector2(a.dot(ax2), up[i]), Vector2(b.dot(ax2), up[i]), Vector2(c.dot(ax2), up[i + 1]), Vector2(e.dot(ax2), up[i + 1])], [nn, nn, nn, nn])
	for k in 4:      # capped hips, fascia, soffit
		var pts := []
		for i in n + 1:
			pts.append((rings[i][k] as Vector3) + Vector3(0, 0.03, 0))
		var thick := []
		thick.resize(n + 1)
		thick.fill(0.11)
		m.tube(pts, thick, mat, 5)
		var a: Vector3 = rings[0][k]
		var b: Vector3 = rings[0][(k + 1) % 4]
		var out := ((a + b) * Vector3(1, 0, 1)).normalized()
		var dn := Vector3(0, -0.22, 0)
		m.quad(a, b, b + dn, a + dn, "wood_dark", [], [out, out, out, out])
	var dn2 := Vector3(0, -0.2, 0)
	m.quad(rings[0][0] + dn2, rings[0][1] + dn2, rings[0][2] + dn2, rings[0][3] + dn2, "wood_dark", [], [Vector3.DOWN, Vector3.DOWN, Vector3.DOWN, Vector3.DOWN])
	var top := y0 + rise
	if rz > 0.0:
		m.box(Vector3(0, top - 0.04, 0), Vector3(rx * 2 + 0.2, 0.16, rz * 2 + 0.2), "stone_dark", Vector3.ZERO, false)
	else:
		m.tube([Vector3(-rx, top + 0.03, 0), Vector3(0, top, 0), Vector3(rx, top + 0.03, 0)], [0.13, 0.13, 0.13], mat, 6)
	if collide:
		var pts := PackedVector3Array()
		for r: Array in [rings[0], rings[n]]:
			for q: Vector3 in r:
				pts.append(q)
		var s := ConvexPolygonShape3D.new()
		s.points = pts
		m.add_shape(s, Transform3D.IDENTITY)
	return top


## A flat stone roof behind a parapet, for the armourer's keep.
func _battlements() -> void:
	var mat: String = spec.get("upper", spec.get("wall", "stone"))
	tm.box(Vector3(0, top_y + 0.1, 0), Vector3(top_hw * 2, 0.24, top_hd * 2), "stone_dark")
	for f: Array in [[Vector3(0, 0, top_hd), 0.0, top_hw], [Vector3(0, 0, -top_hd), 180.0, top_hw], [Vector3(top_hw, 0, 0), 90.0, top_hd], [Vector3(-top_hw, 0, 0), -90.0, top_hd]]:
		tm.push_at(f[0], f[1])
		var half: float = f[2]
		tm.box(Vector3(0, top_y + 0.4, 0.05), Vector3(half * 2 + 0.6, 0.95, 0.42), mat, Vector3.ZERO, false)
		tm.box(Vector3(0, top_y - 0.12, 0.08), Vector3(half * 2 + 0.7, 0.16, 0.5), "stone_dark", Vector3.ZERO, false)
		var nb := int(half * 2 / 0.62)
		for k in nb:
			tm.box(Vector3(-half + (k + 0.5) * half * 2 / nb, top_y - 0.32, 0.12), Vector3(0.24, 0.3, 0.34), "stone_dark", Vector3.ZERO, false)
		var nm := int(half * 2 / 1.3)
		for k in nm:
			tm.box(Vector3(-half + (k + 0.5) * half * 2 / nm, top_y + 1.18, 0.05), Vector3(0.72, 0.66, 0.42), mat, Vector3.ZERO, false)
			tm.box(Vector3(-half + (k + 0.5) * half * 2 / nm, top_y + 1.54, 0.05), Vector3(0.8, 0.1, 0.52), "stone_dark", Vector3.ZERO, false)
		tm.pop()
	markers["_ridge"] = Vector3(0, top_y + 1.4, 0)
	markers["_sag"] = Vector3.ZERO


## Four great steps up to a flat top, for the vault.
func _stepped_roof() -> void:
	var y := top_y
	for k in 4:
		var t := k / 4.0
		var sx := (top_hw + 0.35) * (1.0 - t * 0.85)
		var sz := (top_hd + 0.35) * (1.0 - t * 0.85)
		tm.box(Vector3(0, y + 0.45, 0), Vector3(sx * 2, 0.9, sz * 2), "stone_dark")
		tm.box(Vector3(0, y + 0.92, 0), Vector3(sx * 2 + 0.14, 0.12, sz * 2 + 0.14), "stone_big", Vector3.ZERO, false)
		y += 0.95
	markers["_ridge"] = Vector3(0, y, 0)
	markers["_sag"] = Vector3.ZERO


func _rafters(a: float, b: float, _along_x: bool) -> void:
	# tie beams across the attic (seen from inside single-storey rooms)
	if _open:
		return
	var x := -a + 0.8
	while x < a - 0.4:
		tm.box(Vector3(x, top_y - 0.1, 0), Vector3(0.18, 0.2, b * 2 - 0.4), "timber", Vector3.ZERO, false)
		x += 1.6


func _turret(side: int) -> void:
	var r := _turret_at.z
	var c := Vector3(_turret_at.x, 0, _turret_at.y)
	var h := top_y + rng.randf_range(1.8, 3.2)
	turret_top = h
	var wall_mat := "stone" if rng.randf() < 0.6 else "plaster"
	wall_mat = spec.get("turret_wall", wall_mat)
	tm.lathe(c, [Vector2(0, 0), Vector2(r + 0.1, 0), Vector2(r, h * 0.3), Vector2(r * 0.95, h), Vector2(0, h)], 14, wall_mat, Vector3.ZERO, true, 1.0)
	# corbel ring and windows
	tm.cyl(c + Vector3(0, h - 0.3, 0), r + 0.2, 0.3, "stone_dark", 14)
	for i in 4:
		var a := TAU * i / 4.0 + 0.4
		# the wall leans in a little on its way up, and is flat between its corners
		var rr := lerpf(r, r * 0.95, 0.571) * cos(PI / 14.0) + 0.02
		var p := c + Vector3(cos(a) * rr, h * 0.7, sin(a) * rr)
		if absf(p.x) < top_hw + 0.6 and p.z < hd + jetty * (floors - 1) + 0.7 and h * 0.7 - 0.6 < top_y + 2.4:
			continue   # it would look into the house
		tm.push_at(p, rad_to_deg(atan2(cos(a), sin(a))))
		light_window(false)
		_slit(0.45, 0.85)
		tm.pop()
		window_spots.append([p, Vector3(cos(a), 0, sin(a))])
	var bend := Vector3(rng.randf_range(-0.9, 0.9), 0, rng.randf_range(-0.9, 0.9))
	var roof_mat: String = spec.get("turret_roof", spec.get("roof", "shingle_blue"))
	if roof_mat == "":
		return     # open top: TownCharacter puts something there
	tm.cone_roof(c + Vector3(0, h, 0), r + 0.1, rng.randf_range(3.2, 4.6), roof_mat, 14, bend, 0.4)
	# a little brass finial (moon or star)
	var tip := c + Vector3(0, h + 4.0, 0) + bend
	tm.blob(tip, Vector3(0.12, 0.12, 0.12), "brass", 6, 4)


func _chimney() -> void:
	var side := signf(_stack_at.x)
	var cz := _stack_at.y
	var top: float = markers.get("_ridge", Vector3(0, top_y + 3, 0)).y + rng.randf_range(0.6, 1.4)
	var stout: float = spec.get("stack", 1.0)
	var x := side * (maxf(top_hw + 0.45, hw + jetty * (floors - 1) + 0.56) + (stout - 1.0) * 0.5)   # clear of a jettied upper floor, never through a room
	# stack wider at the bottom, stepping in, a little crooked at the top
	tm.box(Vector3(x, 1.2, cz), Vector3(1.3 * stout, 2.4, 1.3 * stout), "stone")
	# a stone shoulder joining the stack to the wall, up under the jetty
	var gap := absf(x) - 0.65 * stout - hw
	if gap > 0.02:
		tm.box(Vector3(side * (hw + gap / 2 - 0.02), (h1 - 0.25) / 2, cz), Vector3(gap + 0.06, h1 - 0.25, 1.0), "stone")
		tm.hewn(Vector3(side * (hw + gap / 2), h1 - 0.25, cz), Vector3(gap + 0.12, 0.14, 1.1), "stone_dark", Vector3.ZERO, false)
	var own := RandomNumberGenerator.new()
	own.seed = hash(spec.get("name", "")) + 9
	for s in [-1.0, 1.0]:
		Stones.corner(tm, Vector3(x + side * 0.65 * stout, -0.1, cz + s * 0.65 * stout), Vector2(side, s), 2.4, "stone_cut", own, 0.34, 0.6)
	tm.box(Vector3(x - side * 0.05, (2.4 + top) / 2, cz), Vector3(0.95 * stout, top - 2.4, 0.95 * stout), "stone", Vector3(0, 0, side * rng.randf_range(0, 2.5)))
	tm.hewn(Vector3(x - side * 0.1, top + 0.1, cz), Vector3(1.2 * stout, 0.24, 1.2 * stout), "stone_dark")
	for i in rng.randi_range(1, 2):
		tm.cyl(Vector3(x - side * 0.1 + (i - 0.5) * 0.35, top + 0.2, cz), 0.14, 0.45, "brick", 8, 0.11)
	smoke_points.append(Vector3(x - side * 0.1, top + 0.8, cz))
	markers["_fire_side"] = Vector3(side, 0, cz)


func _porch() -> void:
	var px := door_x
	tm.push_at(Vector3(px, 0, hd), 0)
	var depth := 1.9
	var width := DW + 2.0
	for sx in [-1, 1]:
		tm.box(Vector3(sx * (width / 2 - 0.15), 1.5, depth - 0.15), Vector3(0.2, 3.0, 0.2), "timber")
		tm.box(Vector3(sx * (width / 2 - 0.15), 2.75, depth - 0.6), Vector3(0.12, 0.12, 0.9), "timber", Vector3(-40, 0, 0), false)
	tm.box(Vector3(0, 3.05, depth - 0.15), Vector3(width, 0.18, 0.18), "timber", Vector3.ZERO, false)
	var roof_mat: String = spec.get("roof", "shingle_red")
	tm.box(Vector3(0, 3.35, depth / 2), Vector3(width + 0.4, 0.14, depth + 0.4), roof_mat, Vector3(-14, 0, 0), false)
	# bench by the door, clear of it when it stands open
	TownFurniture.bench(tm, Vector3(-width / 2 + 0.38, 0, 0.55), 0, 1.0)
	tm.pop()


func _ivy() -> void:
	var side := 1.0 if rng.randf() < 0.5 else -1.0
	var face_x := side * (hw + 0.06)
	var z := rng.randf_range(-hd * 0.6, hd * 0.2)
	var y := 0.2
	var p := Vector3(face_x, y, z)
	for i in 34:
		if _free(p, Vector3.BACK, 0.3):
			# upper floors stick out a little: the ivy follows the wall
			var fl := clampi(int((p.y - h1) / hu) + 1, 0, floors - 1) if p.y > h1 else 0
			tm.herb("ivy", Vector3(side * (hw + jetty * fl + 0.03), p.y, p.z), rng.randf_range(1.0, 1.5), side * PI / 2)
		p += Vector3(0, rng.randf_range(0.12, 0.3), rng.randf_range(-0.35, 0.35))
		p.z = clampf(p.z, -hd + 0.3, hd - 0.3)
		if p.y > h1 + (floors - 1) * hu:
			p.y = rng.randf_range(0.3, 1.5)
			p.z = z + rng.randf_range(-1.2, 1.2)


const SIGN := Vector3(1.8, 1.1, 0.09)      # a shop's board: its name must be read from across the plaza


func _sign(text: String) -> void:
	if spec.get("trade_look", "") == "vault":
		# the pylons hide whatever hangs on the wall beside the door: over the door, under the stone eye
		var c := Vector3(door_x, 3.45, hd + 0.62)
		Carving.slab(tm, Transform3D(Basis(), c), SIGN, "sign_slab", hash(text))
		for sx: float in [-0.55, 0.55]:
			tm.box(c + Vector3(sx, 0.47, 0), Vector3(0.035, 0.22, 0.035), "iron", Vector3.ZERO, false)
		labels.append([c + Vector3(0, 0, 0.047), 0.0, text])
		return
	# Under a low eave or beside a porch there is no room on the wall: the
	# board would go through the roof. It gets its own post out front instead.
	if spec.get("porch", false) or (floors == 1 and not spec.get("round", false) and h1 - 1.0 < DH + 1.1):
		_sign_post(text)
		return
	var x := door_x + DW / 2 + 1.15
	if x > hw - 0.2:
		x = door_x - DW / 2 - 1.15
	if not _free(Vector3(x, 0, hd + 0.6), Vector3.RIGHT, 0.25):
		x = door_x - (x - door_x)
	var y := DH + 0.95
	tm.push_at(Vector3(x, y, hd), 0)
	# far enough out that awnings, ivy and what hangs on the wall don't cover the words
	# (a round tower's wall falls back beside the door: the bar goes on until it is in the stone)
	var back := hd - sqrt(maxf(hw * hw - x * x, 0.0)) + 0.12 if spec.get("round", false) else 0.0
	tm.box(Vector3(0, 0.25, 1.18 - back * 0.5), Vector3(0.06, 0.06, 2.4 + back), "iron", Vector3.ZERO, false)
	tm.box(Vector3(0, 0.55, 0.42 - back), Vector3(0.035, 0.035, 1.02), "iron", Vector3(35, 0, 0), false)
	tm.lathe(Vector3(0, 0.25, 0.0), [Vector2(0, 0), Vector2(0.09, 0), Vector2(0.09, 0.05), Vector2(0, 0.05)], 6, "iron")
	for zz in [0.8, 1.9]:
		tm.cyl(Vector3(0, 0.0, zz), 0.012, 0.25, "iron", 4, -1.0, false, false)
	Carving.slab(tm, Transform3D(Basis(Vector3.UP, PI / 2), Vector3(0, -0.5, 1.35)), SIGN, "sign_slab", hash(text))
	tm.pop()
	var pos := Vector3(x, y - 0.5, hd + 1.35)
	labels.append([pos + Vector3(0.047, 0, 0), 90.0, text])
	labels.append([pos + Vector3(-0.047, 0, 0), -90.0, text])


func _sign_post(text: String) -> void:
	var kind: String = spec.get("kind", "home")
	if spec.get("kind", "") == "bunkhouse":
		# washing lines and hammocks take up both sides: it hangs over the path from a beam
		# that lies on the two porch posts beside the door (TownCharacter's _bunk_laundry, _bunk_sod)
		var first: bool = spec.get("trade_look", "") == "bunk_laundry"
		var px := 1.9 if first else 1.7
		var c := Vector3(door_x, 2.62, hd + (1.75 if first else 1.8))
		var beam := 0.79      # above the middle of the board
		tm.box(c + Vector3(0, beam, 0), Vector3(px * 2.0 + 0.5, 0.15, 0.15), "timber", Vector3.ZERO, false)
		for sx: float in [-1.0, 1.0]:
			# the post goes on up to the beam, a brace in the corner
			tm.box(Vector3(door_x + sx * px, (2.6 + c.y + beam) * 0.5, c.z), Vector3(0.14, c.y + beam - 2.6, 0.14), "timber", Vector3.ZERO, false)
			tm.box(c + Vector3(sx * (px - 0.17), beam - 0.2, 0), Vector3(0.08, 0.46, 0.08), "timber", Vector3(0, 0, sx * 45.0), false)
			# an iron strap over the beam, down to a clamp on the board
			tm.box(c + Vector3(sx * 0.6, beam, 0), Vector3(0.05, 0.175, 0.175), "iron", Vector3.ZERO, false)
			tm.box(c + Vector3(sx * 0.6, 0.62, 0), Vector3(0.03, 0.28, 0.03), "iron", Vector3.ZERO, false)
			tm.box(c + Vector3(sx * 0.6, 0.51, 0), Vector3(0.05, 0.1, 0.115), "iron", Vector3.ZERO, false)
		Carving.slab(tm, Transform3D(Basis(), c), SIGN, "sign_slab", hash(text))
		labels.append([c + Vector3(0, 0, 0.047), 0.0, text])
		labels.append([c + Vector3(0, 0, -0.047), 180.0, text])
		return
	var porch: bool = spec.get("porch", false)
	var side := 1.0
	var off := 2.7 if porch else (3.6 if kind == "cathedral" else 1.9)
	if not _free(Vector3(door_x + off, 0, hd + 2.0), Vector3.BACK, 1.2):
		side = -1.0
	var at := Vector3(door_x + side * off, 0, hd + (2.2 if porch else 1.5))
	var top := 3.65
	tm.box(at + Vector3(0, 0.12, 0), Vector3(0.42, 0.34, 0.42), "stone_big", Vector3.ZERO, false)
	tm.box(at + Vector3(0, top / 2, 0), Vector3(0.16, top, 0.16), "timber")
	tm.box(at + Vector3(0, top - 0.2, 0.98), Vector3(0.1, 0.12, 2.1), "timber", Vector3.ZERO, false)
	tm.box(at + Vector3(0, top - 0.48, 0.28), Vector3(0.08, 0.09, 0.72), "timber", Vector3(-45, 0, 0), false)
	var pos := at + Vector3(0, top - 0.98, 1.12)
	for zz in [-0.6, 0.6]:
		tm.box(pos + Vector3(0, 0.63, zz), Vector3(0.025, 0.24, 0.025), "iron", Vector3.ZERO, false)
	Carving.slab(tm, Transform3D(Basis(Vector3.UP, PI / 2), pos), SIGN, "sign_slab", hash(text))
	if kind == "cathedral":      # its sun on the road, in place of a name
		var named := Node3D.new()      # (the map still calls it by its name)
		named.name = "Named"
		named.position = pos
		node.add_child(named)
		Carving.place(named, text, pos)
		for out: float in [-1.0, 1.0]:
			trade.push(Transform3D(Basis(Vector3.UP, out * PI / 2), pos + Vector3(out * 0.05, 0, 0)))
			Cathedral.sun(trade, Vector3(0, 0, 0), 0.32, "brass")
			trade.pop()
		return
	labels.append([pos + Vector3(0.047, 0, 0), 90.0, text])
	labels.append([pos + Vector3(-0.047, 0, 0), -90.0, text])


## A shop's name over a few lines, so the letters can be large, and under it
## what it sells, in longer ones.
static func _lines(text: String) -> String:
	var out := PackedStringArray()
	for part in text.split("\n"):
		var longest := 9 if part.left(1) == part.left(1).to_upper() else 16
		var line := ""
		for w in part.split(" "):
			if line != "" and (line + " " + w).length() > longest and w.length() > 1:
				out.append(line)
				line = w
			else:
				line = (line + " " + w).strip_edges()
		out.append(line)
	return "\n".join(out)


# ---------------------------------------------------------------- exterior details

var tables: Array[Vector3] = []      # where a taproom's round tables stand, for TownDressing
const BANNERS := {"exchange": "cloth_gold", "inn": "cloth_red", "vault": "cloth_purple", "armory": "cloth_blue",
	"tavern": "cloth_green", "chapel": "cloth_cream", "runesmith": "cloth_teal", "warden": "cloth_crimson"}


## Little things on and around the outside (see TownDetails). Uses drng only.
func _details() -> void:
	var kind: String = spec.get("kind", "home")
	var roof_mat: String = spec.get("roof", "shingle_red")
	var wall: String = spec.get("wall", "plaster")
	var porch: bool = spec.get("porch", false)
	var turret: int = spec.get("turret", 0)
	var ridge: Vector3 = markers.get("_ridge", Vector3(0, top_y + 3, 0))
	var sag_info: Vector3 = markers.get("_sag", Vector3.ZERO)
	var fire: Vector3 = markers.get("_fire_side", Vector3.ZERO)
	# --- roof top: a bell for the chapel, a weathervane on some others
	if kind == "chapel":
		var e := (top_hd - 0.6) if sag_info.z > 0.5 else 0.0
		var ex := 0.0 if sag_info.z > 0.5 else (top_hw - 0.6)
		TownDetails.bell_cote(tm, Vector3(ex, ridge.y - 0.25, e), roof_mat)
	elif spec.has("trade_look") and not spec.get("vane", false):
		pass      # its own thing stands up there
	elif kind in ["inn", "exchange", "warden", "tavern"] or drng.randf() < 0.28:
		TownDetails.weathervane(tm, Vector3(0, ridge.y - sag_info.x + 0.05, 0), drng)
	# --- door: hood, hanging basket, pots
	var green: bool = spec.get("green", true)      # pots, baskets, flower beds
	var hood: bool = spec.get("hood", true) and not porch and h1 > DH + 0.95 and drng.randf() < 0.75
	if hood:
		tm.push_at(Vector3(door_x, 0, hd), 0)
		TownDetails.door_hood(tm, DH + 0.62, DW + 0.8, roof_mat)
		tm.pop()
	var bx := door_x - DW / 2 - 0.75
	if green and not porch and bx > -hw + 0.4 and drng.randf() < 0.6:
		TownDetails.hanging_basket(tm, Vector3(bx, DH + 0.15, hd), drng)
	var pr := door_x + DW / 2 + 0.42
	if green and pr < hw - 0.3:
		TownFurniture.pot_plant(tm, Vector3(pr, 0, hd + 0.32), "hedge" if drng.randf() < 0.5 else "leaf")
	if green and not porch and door_x - DW / 2 - 0.42 > -hw + 0.3 and drng.randf() < 0.6:
		TownFurniture.pot_plant(tm, Vector3(door_x - DW / 2 - 0.42, 0, hd + 0.32), "leaf")
	# --- foundation plants along the front, away from the door and the turret
	for sx in [-1.0, 1.0]:
		var fx: float = sx * (hw - 0.9)
		if absf(fx - door_x) < (3.0 if porch else 2.0) or (turret != 0 and signf(turret) == sx):
			continue
		if green and drng.randf() < 0.7:
			TownDetails.flower_clump(tm, Vector3(fx, 0, hd + 0.5), drng)
	# --- iron anchors tying the upper floor to stone walls
	if floors > 1 and (wall.begins_with("stone") or wall == "brick"):
		for sx in [-1.0, 1.0]:
			for zz in [-hd * 0.5, hd * 0.45]:
				if not _free(Vector3(sx * (hw + 0.1), 0, zz), Vector3.BACK, 0.25):
					continue
				tm.push_at(Vector3(sx * (hw + 0.01), 0, zz), sx * 90.0)
				TownDetails.wall_anchor(tm, Vector3(0, h1 - 0.3, 0.02))
				tm.pop()
	# --- banners flanking the front of public buildings
	if BANNERS.has(kind) and w >= 8.5 and spec.get("banners", true):
		var top: float = minf(h1 - 0.3, 4.9)
		var bh: float = minf(2.6, top - 1.0)
		for sx in [-1.0, 1.0]:
			if turret != 0 and signf(turret) == sx:
				continue
			TownDetails.banner(tm, Vector3(sx * (hw - 0.45), top, hd + 0.06), 0.7, bh, BANNERS[kind])
	if kind == "apothecary":
		var x1 := door_x - DW / 2 - 0.5
		if x1 > -hw + 1.0:
			TownDetails.herb_bundles(tm, Vector3(-hw + 0.4, h1 - 0.15, hd + 0.3), Vector3(x1, h1 - 0.15, hd + 0.3), drng)
	if kind == "armory" and not spec.has("trade_look"):
		tm.push_at(Vector3(hw + 0.01, 0, -hd * 0.5), 90)
		TownDetails.shield_plaque(tm, Vector3(0, 2.3, 0.08), drng)
		tm.pop()
	# --- drainpipe and rain barrel at a back corner, away from the chimney
	var ds := -signf(fire.x) if fire.x != 0.0 else (1.0 if drng.randf() < 0.5 else -1.0)
	if spec.get("yard", 0.0) > 0.0:
		ds = -yard_side()
	if spec.get("yard", 0.0) > 0.0 and fire.x != 0.0 and hd - absf(fire.z) < 1.6:
		pass      # no room behind the chimney
	elif jetty < 0.01 or floors == 1:
		TownDetails.downspout(tm, Vector2(ds * hw, -hd + 0.25), top_y - 0.75, Vector2(ds, 0))
	else:
		TownDetails.rain_barrel(tm, Vector3(ds * (hw + 0.5), 0, -hd + 0.6))
	# --- clutter by the back and side walls, by trade
	var kinds := {
		"home": ["woodpile", "crates", "barrels", "wheel", "broom"],
		"smithy": ["grindstone", "bars", "barrels", "woodpile"],
		"bakery": ["sacks", "woodpile", "crates"],
		"tavern": ["barrels", "crates", "barrels"],
		"inn": ["barrels", "woodpile", "crates"],
		"stable": ["hay", "wheel", "barrels"],
		"bunkhouse": ["hay", "woodpile", "broom"],
		"armory": ["crates", "barrels", "bars"],
		"apothecary": ["crates", "barrels", "broom"],
		"exchange": ["crates", "barrels", "crates"],
		"warden": ["woodpile", "barrels"],
		"tailor": ["crates", "sacks"],
		"cartographer": ["crates"],
		"runesmith": ["crates", "bars"],
	}
	var items: Array = kinds.get(kind, ["crates", "barrels", "broom"]).duplicate()
	var slots := []
	# back wall (the middle stays clear of a back door)
	for t in ([-0.5, 0.5] if spec.get("back_door", false) else [-0.5, 0.0, 0.5]):
		slots.append([Vector3(t * (hw - 1.2) * 2.0, 0, -hd), Vector3(0, 0, -1), Vector3(1, 0, 0)])
	# side walls (not where the chimney stands or the turret sits)
	for sx in [-1.0, 1.0]:
		if spec.get("yard", 0.0) > 0.0 and sx == yard_side():
			continue      # TownCharacter's
		for t in [-0.45, 0.15]:
			var z: float = t * hd * 2.0
			if fire.x != 0.0 and signf(fire.x) == sx and absf(z - fire.z) < 1.6:
				continue
			if turret != 0 and signf(turret) == sx and z > hd - 2.8:
				continue
			slots.append([Vector3(sx * hw, 0, z), Vector3(sx, 0, 0), Vector3(0, 0, 1)])
	_shuffle(slots)
	var n := mini(items.size(), drng.randi_range(2, 3))
	for i in mini(n, slots.size()):
		var sl: Array = slots[i]
		var base: Vector3 = sl[0]
		var out: Vector3 = sl[1]
		var along: Vector3 = sl[2]
		var it: String = items[i]
		match it:
			"woodpile": TownDetails.woodpile(tm, base + out * 0.05, out, drng)
			"crates": TownDetails.crates(tm, base + out * 0.55 - along * 0.4, drng)
			"barrels": TownDetails.barrels(tm, base + out * 0.6 - along * 0.6, along, drng)
			"wheel": TownDetails.cart_wheel(tm, base + out * 0.25, along)
			"broom": TownDetails.broom(tm, base + out * 0.25, along)
			"sacks": TownDetails.sacks(tm, base + out * 0.5, drng)
			"hay": TownDetails.hay(tm, base + out * 0.5 - along * 0.8, along, drng)
			"grindstone": TownDetails.grindstone(tm, base + out * 0.8, rad_to_deg(atan2(along.x, along.z)))
			"bars": TownDetails.iron_bars(tm, base + out * 0.5, rad_to_deg(atan2(along.x, along.z)) + 90.0, drng)


func _shuffle(a: Array) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := drng.randi_range(0, i)
		var t = a[i]
		a[i] = a[j]
		a[j] = t


## Round towers (cartographer, windmill): plants, a barrel or two, a telescope.
func _round_details(r: float) -> void:
	for k in 3:
		var a := TAU * (k + 1) / 4.0 + drng.randf_range(-0.3, 0.3)
		var dir := Vector3(sin(a), 0, cos(a))
		if drng.randf() < 0.8:
			TownDetails.flower_clump(tm, dir * (r + 0.55), drng)
	var a2 := PI * 0.75
	var d2 := Vector3(sin(a2), 0, cos(a2))
	if spec.get("kind", "") == "cartographer":
		TownDetails.spyglass_spot(node, Transform3D(Basis(Vector3.UP, deg_to_rad(20.0)), Vector3(DW / 2 + 1.0, 0, r + 0.9)))
		TownDetails.crates(tm, d2 * (r + 0.6), drng)
	elif spec.get("trade_look", "") != "mushrooms":
		TownDetails.sacks(tm, d2 * (r + 0.6), drng)
		TownDetails.hay(tm, Vector3(sin(-a2), 0, cos(-a2)) * (r + 0.8), Vector3(cos(-a2), 0, -sin(-a2)), drng)


# ---------------------------------------------------------------- round towers

func _round_tower() -> void:
	var r := hw
	var h := h1 + (floors - 1) * hu
	var segs := 18
	var wall: String = spec.get("wall", "stone")
	for i in segs:
		var a := TAU * (i + 0.5) / segs
		var dir := Vector3(sin(a), 0, cos(a))
		var seg_w := TAU * r / segs + 0.05
		# leave the segment facing +Z open below the lintel
		var p := dir * (r - T / 2)
		var yaw := rad_to_deg(a)
		if i == 0 or i == segs - 1:
			tm.box(p + Vector3(0, (DH + h) / 2, 0), Vector3(seg_w, h - DH, T), wall, Vector3(0, yaw, 0))
			continue
		tm.box(p + Vector3(0, h / 2, 0), Vector3(seg_w, h, T), wall, Vector3(0, yaw, 0))
		tm.box(dir * r + Vector3(0, 0.25, 0), Vector3(TAU * (r + 0.15) / segs + 0.05, 0.6, 0.3), "stone_dark", Vector3(0, yaw, 0), false)      # its foot, all round but the doorway
	# window slits
	_plan_stairs()
	for k in floors:
		for i in 5:
			var a := TAU * (i + 1.5) / 6.0 + k * 0.4
			var p := Vector3(sin(a), 0, cos(a)) * (r + 0.02)
			if k == 0 and Vector2(p.x, p.z - r).length() < 1.4:
				continue
			if not flights.is_empty():
				upper_windows[k] = upper_windows.get(k, []) + [[rad_to_deg(a), h1 * 0.55 + k * hu]]
			tm.push_at(p + Vector3(0, h1 * 0.55 + k * hu, 0), rad_to_deg(a))
			light_window(k == 0)
			_slit(0.42, 1.0)
			tm.pop()
			window_spots.append([p + Vector3(0, h1 * 0.55 + k * hu, 0), Vector3(sin(a), 0, cos(a))])
	tm.cyl(Vector3(0, FLOOR_TOP - 0.2, 0), r - T, 0.2, "floor_stone", segs, -1.0, true)
	if spec.get("roof_walk", false):      # a ring: the stair comes up through the middle
		tm.lathe(Vector3(0, h - 0.2, 0), [Vector2(r - T, 0), Vector2(r + 0.25, 0), Vector2(r + 0.25, 0.35), Vector2(r - T, 0.35), Vector2(r - T, 0)], segs, "stone_dark")
	else:
		tm.cyl(Vector3(0, h - 0.2, 0), r + 0.25, 0.35, "stone_dark", segs)
		if flights.is_empty():
			tm.cyl(Vector3(0, h - 0.6, 0), r - T, 0.12, "wood_dark", segs)   # ceiling
	var bend := Vector3(rng.randf_range(-1.2, 1.2), 0, rng.randf_range(-1.2, 1.2))
	if spec.get("roof_form", "") != "open":      # open: TownCharacter builds the top
		tm.cone_roof(Vector3(0, h, 0), r + 0.25, r * 2.2, spec.get("roof", "shingle_blue"), segs, bend, 0.5)
		tm.blob(Vector3(0, h + r * 2.2 - 0.1, 0) + bend, Vector3(0.18, 0.18, 0.18), "brass", 6, 4)
	# door frame
	tm.push_at(Vector3(0, 0, r), 0)
	for sx in [-1, 1]:
		tm.box(Vector3(sx * (DW / 2 + 0.1), DH / 2, 0.02), Vector3(0.25, DH, 0.2), "stone_big", Vector3.ZERO, false)
	tm.box(Vector3(0, DH + 0.15, 0.02), Vector3(DW + 0.6, 0.3, 0.22), "stone_big", Vector3.ZERO, false)
	TownFurniture.lantern(tm, Vector3(DW / 2 + 0.45, DH + 0.1, 0.35))
	tm.pop()
	hd = r
	top_y = h
	top_hw = r
	top_hd = r
	_round_details(r)
	if String(spec.get("title", "")) != "":
		door_x = 0.0
		_sign(spec.title)
	lights.append([Vector3(0, h1 - 0.8, 0), Color(1.0, 0.74, 0.45), 1.4, r * 2.5])


# ---------------------------------------------------------------- interiors

func _interior() -> void:
	var ix0 := -hw + T + 0.05
	var ix1 := hw - T - 0.05
	var iz0 := -hd + T + 0.05
	var iz1 := hd - T - 0.05
	if spec.get("round", false):
		ix0 = -hw * 0.6
		ix1 = hw * 0.6
		iz0 = -hw * 0.6
		iz1 = hw * 0.55
	var kind: String = spec.get("kind", "home")
	tm.set_meta("trade", preload("res://scripts/outpost/town/room_art.gd").trade(spec))
	if _open and spec.rooms != "lily":      # a store with rooms of its own (StoreRooms, which knows where its keeper stands)
		const Stores := preload("res://scripts/outpost/stores/store_rooms.gd")
		markers["Shopkeeper"] = Stores.KEEPERS[spec.rooms]
		markers.merge(Stores.UPSTAIRS.get(spec.rooms, {}).get("marks", {}))
		return
	if _open:      # furnished by LilyRooms: only what one stands on is here
		var rise := h1 + 0.15
		var ramp := BoxShape3D.new()
		ramp.size = Vector3(1.4, 0.2, sqrt(rise * rise + STAIR_RUN * STAIR_RUN))
		var st := _stair_rect()
		tm.add_shape(ramp, Transform3D(Basis(Vector3.RIGHT, atan2(rise, STAIR_RUN)), Vector3((st.x0 + st.x1) / 2, rise / 2 - 0.1, st.z1 - STAIR_RUN / 2)), "=bridge")
		markers["Shopkeeper"] = Vector3(-0.2, FLOOR_TOP, -1.0)
		return
	if not flights.is_empty():
		Stairs.build(self, flights[0])
		await Pace.rest("house: furnishing")
		if not spec.get("round", false):
			iz0 = _stair_rect().z1 + 0.2
	var fire_side: Vector3 = markers.get("_fire_side", Vector3.ZERO)
	var fire_info := {}
	if fire_side != Vector3.ZERO and not spec.get("round", false):
		var fx := fire_side.x * (hw - T)
		var fz := clampf(fire_side.z, iz0 + 1.2, iz1 - 1.6)
		fire_info = {"side": signf(fire_side.x), "z": fz}
		var fire := TownFurniture.fireplace(tm, Vector3(fx, FLOOR_TOP, fz), -90.0 * fire_side.x, 1.8)
		lights.append([fire, Color(1.0, 0.55, 0.25), 1.6, 6.0])
		if fire_side.x > 0:
			ix1 -= 1.0
		else:
			ix0 += 1.0
	if not flights.is_empty() and flights[0].form == "corner":      # room to reach the first step
		if flights[0].side < 0.0:
			ix0 += Stairs.WIDE + 0.1
		else:
			ix1 -= Stairs.WIDE + 0.1
	if spec.get("round", false) and String(spec.get("wall", "")).begins_with("shingle"):
		# shingles are for the weather side: indoors the wall is laid stone, tarred beams above
		var segs := 18
		for i in segs:
			var a := TAU * (i + 0.5) / segs
			var seg_w := TAU * (hw - T) / segs + 0.03
			var foot := DH if i == 0 or i == segs - 1 else 0.0      # over the door
			tm.box(Vector3(sin(a), 0, cos(a)) * (hw - T - 0.015) + Vector3(0, (foot + top_y) * 0.5, 0), Vector3(seg_w, top_y - foot, 0.05), "stone", Vector3(0, rad_to_deg(a), 0), false)
	await Pace.rest("house: furnishing")
	var room := Rect2(ix0, iz0, ix1 - ix0, iz1 - iz0)
	match kind:
		"home":
			if flights.is_empty():
				await _home(room)
			else:
				await UpperRooms.parlour(self, room, fire_info)
		"shop": await _shop(room, spec.get("goods", "goods"))
		"tavern": await _tavern(room, false)
		"inn": await _tavern(room, true)
		"smithy": await _smithy(room)
		"armory": await _armory(room)
		"runesmith": await _runesmith(room)
		"apothecary": await _apothecary(room)
		"bunkhouse": await _bunkhouse(room)
		"bath": await _bath(room)
		"cartographer": await _cartographer(room)
		"vault": await _vault(room)
		"stash": await _stash(room)
		"chapel": await _chapel(room)
		"warden": await _warden(room)
		"exchange": await _exchange(room)
		"bakery": await _bakery(room)
		"tailor": await _tailor(room)
		"stable": await _stable(room)
		_: await _home(room)
	await Pace.rest("house: furnishing")
	# the small things that say what this place is for (TownDressing)
	if kind != "home" or flights.is_empty():
		TownDressing.dress(self, kind, room, fire_info)
	await Pace.rest("house: furnishing")
	await _fit_rooms()
	if not flights.is_empty():
		await UpperRooms.build(self)


## Walls, ceilings, windows and railings seen from inside (after the furniture:
## no curtains go up behind a shelf).
func _fit_rooms() -> void:
	if spec.get("round", false):
		var r := hw - T
		if flights.is_empty():
			tm.cyl(Vector3(0, h1 + 0.2, 0), r, 0.12, "floor_dark", 18)
			Fittings.ceiling(self, h1 + 0.2, r - 0.02, r - 0.02, Rect2())
		else:
			Stairs.round_joists(self, floor_y(1) - 0.15, flights[0])
		Fittings.Colour.dress(self)
		return
	Fittings.walls(self, FLOOR_TOP, h1 - FLOOR_TOP, hw - T, hd - T, true)
	await Pace.rest("house: room walls")
	if floors > 1:
		Fittings.ceiling(self, h1, hw - T, hd - T, Rect2() if flights.is_empty() else flights[0].hole)
	await Pace.rest("house: ceiling")
	Fittings.windows(self)
	Fittings.Colour.dress(self)
	await Pace.rest("house: windows inside")


func _door_clear(p: Vector3, r: float = 1.6) -> bool:
	return Vector2(p.x - door_x, p.z - hd).length() > r + 1.4


func _home(room: Rect2) -> void:
	var y := FLOOR_TOP
	var blankets := ["rug_red", "rug_blue", "rug_green"]
	TownFurniture.bed(tm, Vector3(room.position.x + 0.7, y, room.position.y + 1.2), 0, blankets[rng.randi() % 3], room.size.x > 6)
	await Pace.rest("house: furnishing")
	TownFurniture.chest(tm, Vector3(room.position.x + 0.7, y, room.position.y + 2.7), 90)
	await Pace.rest("house: furnishing")
	var tc := Vector3(room.get_center().x + 0.6, y, room.get_center().y - 0.3)
	TownFurniture.rug(tm, tc, Vector2(2.6, 2.0), blankets[(rng.randi() + 1) % 3], rng.randf_range(-10, 10))
	await Pace.rest("house: furnishing")
	TownFurniture.table(tm, tc, rng.randf_range(-10, 10), Vector2(1.5, 0.9), false, rng)
	await Pace.rest("house: furnishing")
	TownFurniture.chair(tm, tc + Vector3(0, 0, -0.8), 0)
	await Pace.rest("house: furnishing")
	TownFurniture.chair(tm, tc + Vector3(0, 0, 0.8), 180)
	await Pace.rest("house: furnishing")
	TownFurniture.shelf(tm, Vector3(room.end.x - 1.0, y, room.position.y), 0, 1.6, ["jars", "books", "goods"][rng.randi() % 3], rng)
	await Pace.rest("house: furnishing")
	TownFurniture.barrel(tm, Vector3(room.end.x - 0.5, y, room.end.y - 0.6))
	await Pace.rest("house: furnishing")
	TownFurniture.pot_plant(tm, Vector3(room.position.x + 0.4, y, room.end.y - 0.4))
	await Pace.rest("house: furnishing")
	TownFurniture.candle_ring(tm, Vector3(tc.x, h1 - 0.9, tc.z), 0.45)


func _shop(room: Rect2, goods: String) -> void:
	var y := FLOOR_TOP
	var cz := room.position.y + room.size.y * 0.45
	TownFurniture.counter(tm, Vector3(room.get_center().x, y, cz), 0, minf(room.size.x - 2.0, 4.0))
	await Pace.rest("house: furnishing")
	markers["Shopkeeper"] = Vector3(room.get_center().x, y, cz - 0.9)
	await Pace.rest("house: furnishing")
	var from := room.position.x
	var to := room.end.x
	if not flights.is_empty():
		var tall := Stairs.tall_end(self, 1.95)
		from = maxf(from, tall.x)
		to = minf(to, tall.y)
	var x := from + 0.9
	while x < to - 0.8:
		TownFurniture.shelf(tm, Vector3(x, y, room.position.y), 0, 1.6, goods, rng)
		x += 1.75
	TownFurniture.bottles(tm, Vector3(room.get_center().x - 0.8, y + 1.1, cz), rng, 3)
	await Pace.rest("house: furnishing")
	Trade.bell(tm, Vector3(room.get_center().x + 1.0, y + 1.12, cz + 0.12))
	await Pace.rest("house: furnishing")
	TownFurniture.table(tm, Vector3(room.position.x + 1.2, y, room.end.y - 1.2), 15, Vector2(1.2, 0.8), false, rng)
	await Pace.rest("house: furnishing")
	TownFurniture.crate(tm, Vector3(room.end.x - 0.6, y, room.end.y - 0.7), 0.7, 20)
	await Pace.rest("house: furnishing")
	TownFurniture.rug(tm, Vector3(door_x, y, room.end.y - 1.5), Vector2(1.6, 2.4), "rug_red")


func _tavern(room: Rect2, inn: bool) -> void:
	var y := FLOOR_TOP
	# bar along one side
	var bar_x := room.end.x - 1.4
	var bz := room.get_center().y
	TownFurniture.counter(tm, Vector3(bar_x, y, bz), -90, minf(room.size.y - 1.5, 6.0))
	await Pace.rest("house: furnishing")
	markers["Barkeep" if not inn else "InnkeeperSpot"] = Vector3(bar_x + 0.9, y, bz)
	await Pace.rest("house: furnishing")
	for i in 4:
		await Pace.rest("house: furnishing")
		TownFurniture.stool(tm, Vector3(bar_x - 0.75, y, bz - 2.0 + i * 1.3))
	for i in 4:
		await Pace.rest("house: furnishing")
		TownFurniture.barrel(tm, Vector3(room.end.x - 0.45, y, room.position.y + 0.6 + i * 0.95), false)
	# tables
	var pts := []
	var xs := room.position.x + 1.5
	var zz := room.position.y + 1.6
	while zz < room.end.y - 1.6:
		var xx := xs
		while xx < bar_x - 2.2:
			pts.append(Vector3(xx + rng.randf_range(-0.3, 0.3), y, zz + rng.randf_range(-0.3, 0.3)))
			xx += 3.0
		zz += 3.0
	var foot := Vector2(_stair_rect().x0 - 0.8, _stair_rect().z1)
	var door2 := Vector2(door_x, hd)
	for p in pts:
		await Pace.rest("house: furnishing")
		if not _door_clear(p, 1.0):
			continue
		if inn and Geometry2D.get_closest_point_to_segment(Vector2(p.x, p.z), door2, foot).distance_to(Vector2(p.x, p.z)) < 2.2:
			continue
		TownFurniture.table(tm, p, 0, Vector2(1.1, 1.1), true, rng)
		tables.append(p)
		for k in 3:
			var a := TAU * k / 3.0 + rng.randf()
			TownFurniture.stool(tm, p + Vector3(cos(a), 0, sin(a)) * 0.95)
	for p in pts.slice(0, 2):
		await Pace.rest("house: furnishing")
		TownFurniture.candle_ring(tm, Vector3(p.x, h1 - 1.0, p.z), 0.5)
	TownFurniture.rug(tm, Vector3(door_x, y, room.end.y - 1.2), Vector2(2.0, 1.8), "rug_red")
	await Pace.rest("house: furnishing")
	if inn:
		_inn_upstairs()


## The Last Hearth upstairs: a corridor over the stairs, rooms along the front.
## One small room is the newcomer's free first night (markers for the intro).
func _inn_upstairs() -> void:
	var down := tm      # drawn with the upper floors
	tm = upper
	var y := h1 + 0.15
	var ohw := hw + jetty
	var ohd := hd + jetty
	var sr := _stair_rect()
	var corridor_z: float = sr.z1 + 1.3
	var rooms := 3
	var wash := Fittings.wash(self)
	var ix0 := -ohw + T
	var ix1 := ohw - T
	var room_w := (ix1 - ix0) / rooms
	# wall between corridor and rooms, with doorways
	var wall_z := corridor_z + 0.1
	var h := hu
	for i in rooms:
		var x0 := ix0 + i * room_w
		var dxc := x0 + 1.4
		var a := x0
		var b := dxc - 0.6
		var c := dxc + 0.6
		var e := x0 + room_w
		if b - a > 0.05:
			tm.box(Vector3((a + b) / 2, y + h / 2, wall_z), Vector3(b - a, h, 0.18), wash)
		tm.box(Vector3((c + e) / 2, y + h / 2, wall_z), Vector3(e - c, h, 0.18), wash)
		tm.box(Vector3(dxc, y + 2.35 + (h - 2.35) / 2, wall_z), Vector3(1.2, h - 2.35, 0.18), wash)
		tm.box(Vector3(dxc, y + 2.4, wall_z + 0.1), Vector3(1.4, 0.12, 0.06), "timber", Vector3.ZERO, false)
		_inner_doors.append(["Room%d" % (i + 1), Vector3(dxc, y, wall_z - 0.09), 180.0, "room_%d" % (i + 1)])
		# partition between rooms
		if i > 0:
			tm.box(Vector3(x0, y + h / 2, (wall_z + ohd - T) / 2), Vector3(0.16, h, ohd - T - wall_z), wash)
			wall_ends.append(Vector3(x0, y + h / 2, ohd - T))
		# furniture
		var rz0 := wall_z + 0.2
		var rz1 := ohd - T
		var first := i == 0
		var bed_pos := Vector3(x0 + room_w - 0.75, y, rz1 - 1.42)      # its head clear of the windowsill
		TownFurniture.bed(tm, bed_pos, 180, "rug_blue" if first else ["rug_red", "rug_green"][i % 2])
		TownFurniture.chest(tm, Vector3(x0 + room_w - 2.0, y, rz1 - 0.45), 180, false)
		TownFurniture.rug(tm, Vector3(x0 + room_w / 2, y, (rz0 + rz1) / 2), Vector2(1.6, 1.4), "rug_green")
		TownFurniture.chair(tm, Vector3(x0 + 0.6, y, rz1 - 0.8), 90)
		# a night table, a little lower than the others
		J.stamp(tm, "table/0.60/0.50/%d" % (i % 3), Transform3D(Basis(Vector3.UP, PI / 2), Vector3(x0 + 0.38, y - 0.07, rz1 - 1.6)), i * 7, TownFurniture._draw_table.bind(Vector2(0.6, 0.5), i % 3))
		TownWares.candle(tm, Vector3(x0 + 0.35, y + 0.73, rz1 - 1.6), 0.14)
		lights.append([Vector3(x0 + room_w / 2, y + h - 0.5, (rz0 + rz1) / 2), Color(1.0, 0.72, 0.42), 0.9, 4.5, 5.5])
		if not first:
			private_rooms.append([1, Rect2(x0 + 0.1, wall_z + 0.15, room_w - 0.2, ohd - T - wall_z)])
		if first:
			markers["FirstNightRoomDoor"] = Vector3(dxc, y, wall_z - 0.6)
			markers["FirstNightBed"] = bed_pos + Vector3(-0.9, 0, 0)
			labels.append([Vector3(dxc, y + 2.62, wall_z - 0.12), 180.0, "Room 1\nfor newcomers", "plaque"])
	markers["InnUpstairs"] = Vector3(sr.x1 + 0.8, y, (sr.z0 + sr.z1) / 2)
	markers["InnStairsFoot"] = Vector3(sr.x0 - 0.8, FLOOR_TOP, (sr.z0 + sr.z1) / 2)
	tm = down


func _smithy(room: Rect2) -> void:
	var y := FLOOR_TOP
	# forge: stone hearth with glowing coals and a hood going up
	var fp := Vector3(room.position.x + 1.6, y, room.position.y + 1.2)
	Trade.forge(tm, fp, h1)
	await Pace.rest("house: furnishing")
	lights.append([fp + Vector3(0, 1.6, 0.6), Color(1.0, 0.45, 0.15), 2.6, 8.0])
	await Pace.rest("house: furnishing")
	TownFurniture.anvil(tm, fp + Vector3(2.4, 0, 1.4), 20)
	await Pace.rest("house: furnishing")
	TownFurniture.barrel(tm, fp + Vector3(-0.6, 0, 2.2))
	await Pace.rest("house: furnishing")
	TownFurniture.weapon_rack(tm, Vector3(room.end.x - 0.2, y, room.get_center().y), -90, rng)
	await Pace.rest("house: furnishing")
	TownFurniture.weapon_rack(tm, Vector3(room.get_center().x + 1.0, y, room.position.y + 0.1), 0, rng)
	await Pace.rest("house: furnishing")
	TownFurniture.counter(tm, Vector3(room.get_center().x + 0.5, y, room.end.y - 2.2), 0, 2.6)
	await Pace.rest("house: furnishing")
	markers["Shopkeeper"] = Vector3(room.get_center().x + 0.5, y, room.end.y - 3.0)
	await Pace.rest("house: furnishing")
	Trade.grindstone(tm, Vector3(room.end.x - 1.2, y, room.end.y - 0.9), 90)

func _armory(room: Rect2) -> void:
	var y := FLOOR_TOP
	var x := room.position.x + 1.0
	var i := 0
	while x < room.end.x - 0.8:
		Trade.armour_stand(tm, Vector3(x, y, room.position.y + 0.8), [4.0, -6.0, 8.0, -3.0][i % 4], i, ["cloth_crimson", "cloth_blue"][(i / 2) % 2])
		x += 1.5
		i += 1
	# shields on the side walls
	for k in 4:
		await Pace.rest("house: furnishing")
		var z := room.position.y + 1.2 + k * 1.3
		if z > room.end.y - 1.5:
			break
		TownWares.round_shield(tm, Vector3(room.position.x + 0.04, y + 1.8, z), 90, ["boards_red", "boards_blue", "iron"][k % 3], 0.42)
	TownFurniture.counter(tm, Vector3(room.get_center().x, y, room.get_center().y + 0.6), 0, 2.8)
	await Pace.rest("house: furnishing")
	markers["Shopkeeper"] = Vector3(room.get_center().x, y, room.get_center().y - 0.3)
	await Pace.rest("house: furnishing")
	TownFurniture.weapon_rack(tm, Vector3(room.end.x - 0.1, y, room.end.y - 2.0), -90, rng)


func _runesmith(room: Rect2) -> void:
	var y := FLOOR_TOP
	var c := room.get_center()
	# a great round stone let into the floor, two rings of brass and the signs
	# between them; what glows in them glows like embers do, from underneath
	var mid := Vector3(c.x, 0, c.y)
	tm.push(Transform3D(Basis(), mid))
	J.slab(tm, J.disc(1.66, 44, 0.02, 3), y, y + 0.032, "slab_stone", 5, 0.02)
	for ring: float in [1.52, 1.12, 0.52]:
		tm.lathe(Vector3(0, y + 0.03, 0), [Vector2(ring, 0.0), Vector2(ring - 0.004, 0.006), Vector2(ring - 0.026, 0.006), Vector2(ring - 0.03, 0.0)], 48, "brass")
	await Pace.rest("house: furnishing")
	for k in 12:
		tm.push_at(Vector3(0, y + 0.046, 0), k * 30.0 + 4.0 * sin(k * 2.0))
		_sign_cut(k, 1.31, 0.13)
		tm.pop()
		var d := Vector3.BACK.rotated(Vector3.UP, TAU * (k + 0.5) / 12.0)
		tm.tube([d * 0.56 + Vector3(0, y + 0.032, 0), d * 1.08 + Vector3(0, y + 0.032, 0)], [0.009, 0.004], "brass", 4)
	tm.pop()
	TownFurniture.anvil(tm, Vector3(c.x, y, c.y), 0)
	await Pace.rest("house: furnishing")
	for k in 5:
		await Pace.rest("house: furnishing")
		var a := TAU * k / 5.0
		var p := Vector3(c.x + cos(a) * 1.9, y, c.y + sin(a) * 1.9)
		Trade.crystal_post(tm, p, a)
	lights.append([Vector3(c.x, y + 1.0, c.y), Color(0.72, 0.84, 1.0), 0.9, 5.0])
	await Pace.rest("house: furnishing")
	TownFurniture.shelf(tm, Vector3(room.position.x + 1.0, y, room.position.y), 0, 1.6, "books", rng)
	await Pace.rest("house: furnishing")
	TownFurniture.shelf(tm, Vector3(room.position.x + 2.8, y, room.position.y), 0, 1.6, "potions", rng)
	await Pace.rest("house: furnishing")
	TownFurniture.counter(tm, Vector3(room.end.x - 1.6, y, room.end.y - 2.0), 0, 2.2, "stone_dark")
	await Pace.rest("house: furnishing")
	markers["Shopkeeper"] = Vector3(room.end.x - 1.6, y, room.end.y - 2.8)
	await Pace.rest("house: furnishing")
	# proof tablets on the left wall, each with the sign its smith was working on
	for k in 5:
		await Pace.rest("house: furnishing")
		var p := Vector3(room.position.x + 0.05, y + 1.62 + 0.10 * sin(k * 2.4), c.y - 1.35 + k * 0.62)
		tm.push(Transform3D(Basis(Vector3.UP, PI / 2) * Basis(Vector3.BACK, 0.05 * sin(k * 3.1)), p))
		J.plank(tm, Vector3(0, 0, 0), Vector3(0.36, 0.50 - 0.05 * (k % 3), 0.07), ["slab_stone", "slab_stone", "stone_dark"][k % 3], 30 + k, {"arris": 0.03, "rough": 0.02})
		tm.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0, 0.054)))
		_sign_cut(k * 5 + 2, 0.0, 0.15)
		tm.pop()
		tm.tube([Vector3(-0.1, 0.22, 0.02), Vector3(0, 0.36, -0.02), Vector3(0.1, 0.22, 0.02)], [0.008, 0.008, 0.008], "leather_dark", 5)
		tm.pop()


## A rune as a smith cuts one: a stave and two or three twigs, wider where the
## chisel went in. Lies flat, its middle `out` along +Z, r tall each way.
func _sign_cut(k: int, out: float, r: float) -> void:
	var cut := func(a: Vector2, b: Vector2) -> void:
		var q := (b - a).normalized()
		var s := Vector2(-q.y, q.x) * r * 0.115
		var p := func(v: Vector2) -> Vector3: return Vector3(v.x, 0.0, out - v.y)
		var up := [Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP]
		var m := a.lerp(b, 0.4)
		tm.quad(p.call(a), p.call(m + s), p.call(b), p.call(m - s), "rune_lit", [], up)
		tm.quad(p.call(m - s), p.call(b), p.call(m + s), p.call(a), "rune_lit", [], up)
	cut.call(Vector2(0, -r), Vector2(0, r))
	var h := absi(hash(k * 7 + 3))
	for q in 2 + h % 2:
		var y0 := r * (0.75 - 0.55 * q)
		var side := 1.0 if (h >> (q + 2)) % 2 else -1.0
		cut.call(Vector2(0, y0), Vector2(side * r * 0.55, y0 + r * (0.38 if (h >> (q + 6)) % 2 else -0.38)))


func _apothecary(room: Rect2) -> void:
	var y := FLOOR_TOP
	var x := room.position.x + 0.9
	while x < room.end.x - 0.9:
		if not (spec.get("back_door", false) and absf(x) < DW / 2 + 0.9):
			TownFurniture.shelf(tm, Vector3(x, y, room.position.y), 0, 1.6, "potions", rng)
		x += 1.75
	TownFurniture.counter(tm, Vector3(room.get_center().x, y, room.get_center().y), 0, 2.6)
	await Pace.rest("house: furnishing")
	TownFurniture.bottles(tm, Vector3(room.get_center().x, y + 1.12, room.get_center().y), rng, 6)
	await Pace.rest("house: furnishing")
	markers["Shopkeeper"] = Vector3(room.get_center().x, y, room.get_center().y - 0.9)
	await Pace.rest("house: furnishing")
	TownFurniture.cauldron(tm, Vector3(room.position.x + 1.2, y, room.end.y - 1.4), "potion_green")
	await Pace.rest("house: furnishing")
	lights.append([Vector3(room.position.x + 1.2, y + 1.2, room.end.y - 1.4), Color(0.4, 1.0, 0.5), 1.0, 4.0])
	await Pace.rest("house: furnishing")
	# herbs drying from a beam
	var bx := room.position.x + 0.5
	while bx < room.end.x - 0.5:
		var hy := h1 - 0.5 - rng.randf_range(0.1, 0.5)
		tm.cyl(Vector3(bx, hy, room.get_center().y + 1.2), 0.01, h1 - hy, "straw", 3, -1.0, false, false)
		tm.herb("bundle", Vector3(bx, hy + 0.1, room.get_center().y + 1.2), 1.1, bx * 5.0, tm.Herbs.petal(rng))
		bx += 0.45


func _bunkhouse(room: Rect2) -> void:
	var y := FLOOR_TOP
	var cols := ["rug_red", "rug_blue", "rug_green"]
	var x := room.position.x + 0.7
	var k := 0
	while x < room.end.x - 0.6:
		TownFurniture.bunk(tm, Vector3(x, y, room.position.y + 1.1), 0, cols[k % 3])
		tm.push_at(Vector3(x, y, room.position.y + 1.1), 0)
		Fittings.Colour.bunk_curtain(tm, k)
		tm.pop()
		if room.size.y > 6.5:
			TownFurniture.bunk(tm, Vector3(x, y, room.end.y - 1.1), 180, cols[(k + 1) % 3])
			tm.push_at(Vector3(x, y, room.end.y - 1.1), 180)
			Fittings.Colour.bunk_curtain(tm, k + 3)
			tm.pop()
		TownFurniture.chest(tm, Vector3(x, y, room.position.y + 2.6), 0)
		x += 1.6
		k += 1
	TownFurniture.table(tm, Vector3(room.get_center().x, y, room.get_center().y + 0.4), 90, Vector2(2.4, 0.9), false, rng)


func _bath(room: Rect2) -> void:
	var y := FLOOR_TOP
	var c := room.get_center()
	var pw := room.size.x - 3.0
	var pd := room.size.y - 3.4
	Trade.pool(tm, Vector3(c.x, y, c.y), pw, pd)
	await Pace.rest("house: furnishing")
	Great.bath(self, Vector3(c.x, y, c.y), pw, pd)
	await Pace.rest("house: furnishing")
	TownFurniture.bench(tm, Vector3(room.position.x + 0.5, y, c.y), 90, 2.6)
	await Pace.rest("house: furnishing")
	TownFurniture.bench(tm, Vector3(room.end.x - 0.5, y, c.y), -90, 2.6)
	await Pace.rest("house: furnishing")
	Trade.towel_rail(tm, Vector3(room.position.x + 1.6, y + 1.75, room.position.y - 0.05), 1.7, ["cloth_cream", "cloth_teal", "cloth_cream"])
	await Pace.rest("house: furnishing")
	Trade.towel_rail(tm, Vector3(room.end.x - 1.6, y + 1.75, room.position.y - 0.05), 1.7, ["cloth_cream", "cloth_rose", "cloth_cream"])

func _cartographer(room: Rect2) -> void:
	var y := FLOOR_TOP
	var c := room.get_center()
	TownFurniture.map_table(tm, Vector3(c.x, y, c.y), rng.randf_range(-8, 8), 0.8)
	await Pace.rest("house: furnishing")
	markers["Shopkeeper"] = Vector3(c.x, y, c.y - 1.2)
	await Pace.rest("house: furnishing")
	for k in 3:
		await Pace.rest("house: furnishing")
		var a := deg_to_rad(([352.0, 188.0, 270.0] if flights.is_empty() else [245.0, 200.0, 132.0])[k])      # clear of the door, and where the stair is high
		var r := hw - T - 0.36
		TownFurniture.shelf(tm, Vector3(c.x + cos(a) * r, y, c.y + sin(a) * r), rad_to_deg(-a) - 90, 1.4, "books", rng)
	Trade.globe(tm, Vector3(c.x + 1.55, y, c.y + 1.25) if flights.is_empty() else Vector3(0.65, y, -1.85))

func _vault(room: Rect2) -> void:
	var y := FLOOR_TOP
	var c := room.get_center()
	var n := 0
	for sx in [-1, 1]:
		await Pace.rest("house: furnishing")
		for k in 3:
			var p := Vector3(c.x + sx * room.size.x * 0.3, y, room.position.y + 1.2 + k * (room.size.y - 3.0) / 2.0)
			Trade.pedestal(tm, p)
			TownWares.pedestal_relic(tm, p + Vector3(0, 1.0, 0), n, rng)
			n += 1
	Great.vault(self, room)
	await Pace.rest("house: furnishing")
	TownFurniture.chest(tm, Vector3(c.x - 1.7, y, room.position.y + 0.5), 12, true)
	await Pace.rest("house: furnishing")
	TownFurniture.chest(tm, Vector3(c.x + 1.7, y, room.position.y + 0.5), 0, true)
	await Pace.rest("house: furnishing")
	TownFurniture.counter(tm, Vector3(c.x, y, room.end.y - 2.0), 0, 2.4, "stone_dark")
	await Pace.rest("house: furnishing")
	markers["Shopkeeper"] = Vector3(c.x, y, room.end.y - 2.8)


func _stash(room: Rect2) -> void:
	var y := FLOOR_TOP
	var x := room.position.x + 0.7
	while x < room.end.x - 0.6:
		for row in [room.position.y + 0.4, room.get_center().y - 0.3]:
			TownFurniture.chest(tm, Vector3(x, y, row), 0)
			TownFurniture.chest(tm, Vector3(x, y + 0.62, row), 0)
		x += 1.2
	TownFurniture.counter(tm, Vector3(room.get_center().x, y, room.end.y - 2.0), 0, 2.4)
	await Pace.rest("house: furnishing")
	markers["Shopkeeper"] = Vector3(room.get_center().x, y, room.end.y - 2.8)
	await Pace.rest("house: furnishing")
	Trade.bell(tm, Vector3(room.get_center().x + 0.7, y + 1.12, room.end.y - 1.9))


func _chapel(room: Rect2) -> void:
	var y := FLOOR_TOP
	var c := room.get_center()
	var z := room.end.y - 2.2
	while z > room.position.y + 2.6:
		for sx in [-1, 1]:
			TownFurniture.pew(tm, Vector3(c.x + sx * room.size.x * 0.24, y, z), 180, room.size.x * 0.36)      # a pew looks along its +Z; the altar is at -Z
		z -= 1.3
	# altar with a floating rune stone
	var ap := Vector3(c.x, y, room.position.y + 1.0)
	for sx: float in [-1.0, 1.0]:
		await Pace.rest("house: furnishing")
		tm.hewn(ap + Vector3(sx * 0.72, 0.44, 0), Vector3(0.5, 0.88, 0.7), "stone", Vector3.ZERO, false)
	tm.hewn(ap + Vector3(0, 0.44, -0.12), Vector3(0.96, 0.86, 0.36), "stone_dark", Vector3.ZERO, false)
	await Pace.rest("house: furnishing")
	J.slab(tm, PackedVector2Array([Vector2(ap.x - 1.12, ap.z - 0.46), Vector2(ap.x + 1.1, ap.z - 0.47), Vector2(ap.x + 1.13, ap.z + 0.44), Vector2(ap.x - 1.1, ap.z + 0.46)]), y + 0.87, y + 1.0, "slab_stone", 5, 0.02)
	await Pace.rest("house: furnishing")
	J.sheet(tm, 24, 16, "cloth_crimson", Vector3.UP, Vector2(1.2, 1.0), func(u: float, v: float) -> Vector3:
		var s := v * 1.25
		var x := (u - 0.5) * 1.25
		if s < 0.62:      # over the stone, then down in front in folds
			return ap + Vector3(x, 1.012, -0.14 + s)
		var fall := s - 0.62
		return ap + Vector3(x, 1.012 - fall, 0.49 + 0.02 * sin(u * 30.0) * minf(fall * 3.0, 1.0)))
	var solid := BoxShape3D.new()
	solid.size = Vector3(2.2, 1.0, 0.9)
	await Pace.rest("house: furnishing")
	tm.add_shape(solid, Transform3D(Basis(), ap + Vector3(0, 0.5, 0)), "stone")
	await Pace.rest("house: furnishing")
	tm.lathe(ap + Vector3(0, 1.67, -0.42), [Vector2(0, 0), Vector2(0.22, 0.3), Vector2(0, 0.9)], 6, "rune")
	await Pace.rest("house: furnishing")
	lights.append([ap + Vector3(0, 2.0, 0.6), Color(0.5, 0.75, 1.0), 1.8, 7.0])
	await Pace.rest("house: furnishing")
	for k in 7:
		await Pace.rest("house: furnishing")
		var p := ap + Vector3(-1.0 + k * 0.33, 1.05, -0.25)
		TownWares.candle(tm, p - Vector3(0, 0.04, 0), 0.16 + 0.09 * (k % 3), k % 2 == 0)
	Great.chapel(self, room)


func _warden(room: Rect2) -> void:
	var y := FLOOR_TOP
	TownFurniture.map_table(tm, Vector3(room.get_center().x, y, room.get_center().y), 0)
	await Pace.rest("house: furnishing")
	markers["Warden"] = Vector3(room.get_center().x, y, room.get_center().y - 1.2)
	await Pace.rest("house: furnishing")
	TownFurniture.bed(tm, Vector3(room.end.x - 0.7, y, room.position.y + 1.2), 0, "rug_green")
	await Pace.rest("house: furnishing")
	Great.warden(self, room)


func _exchange(room: Rect2) -> void:
	var y := FLOOR_TOP
	var c := room.get_center()
	# long counter with scales, the guide's "sell your loot here" spot
	var cz := room.position.y + 2.2
	TownFurniture.counter(tm, Vector3(c.x, y, cz), 0, room.size.x - 3.0)
	await Pace.rest("house: furnishing")
	markers["Appraiser"] = Vector3(c.x, y, cz - 0.9)
	await Pace.rest("house: furnishing")
	markers["TourExchange"] = Vector3(c.x, y, cz + 1.3)
	await Pace.rest("house: furnishing")
	for sx in [-1, 1]:
		await Pace.rest("house: furnishing")
		var sp := Vector3(c.x + sx * 1.4, y + 1.12, cz)
		TownWares.balance_scale(tm, sp, 1.75)
	for k in 6:
		await Pace.rest("house: furnishing")
		TownFurniture.chest(tm, Vector3(room.position.x + 1.0 + k * 1.4, y, room.position.y + 0.5), 0, k % 2 == 0)
	# loot piles on tables for browsing
	for k in 3:
		await Pace.rest("house: furnishing")
		var p := Vector3(room.position.x + 2.0 + k * (room.size.x - 4.0) / 2.0, y, room.end.y - 2.4)
		TownFurniture.table(tm, p, rng.randf_range(-10, 10), Vector2(2.0, 1.0), false, rng)
		if k == 1:
			TownFurniture.weapon_rack(tm, p + Vector3(0, 0, -1.2), 0, rng)
		else:
			TownFurniture.chest(tm, p + Vector3(0, 0.8, 0), 0, true)
	for k in 2:
		await Pace.rest("house: furnishing")
		TownFurniture.candle_ring(tm, Vector3(c.x - 3.4 + k * 6.8, h1 - 1.4, c.y), 0.7)
	Great.exchange(self, room)


func _bakery(room: Rect2) -> void:
	var y := FLOOR_TOP
	# domed bread oven
	var op := Vector3(room.position.x + 1.4, y, room.position.y + 1.4)
	Trade.oven(tm, op)
	await Pace.rest("house: furnishing")
	lights.append([op + Vector3(0, 1.2, 1.3), Color(1.0, 0.55, 0.25), 1.6, 5.0])
	await Pace.rest("house: furnishing")
	TownFurniture.counter(tm, Vector3(room.get_center().x + 0.5, y, room.get_center().y), 0, 2.6)
	await Pace.rest("house: furnishing")
	markers["Shopkeeper"] = Vector3(room.get_center().x + 0.5, y, room.get_center().y - 0.9)
	await Pace.rest("house: furnishing")
	for k in 5:
		await Pace.rest("house: furnishing")
		TownWares.loaf(tm, Vector3(room.get_center().x - 0.45 + k * 0.27, y + 1.12, room.get_center().y + 0.03 * sin(k * 2.0)), k * 13 % 25 - 10, 1.05)
	# (the jar shelf hangs where TownDressing finds a wall)
	# a bread rack: three wicker trays of round loaves
	var rp := Vector3(room.end.x - 0.6, y, room.end.y - 1.0)
	for sx: float in [-1.0, 1.0]:
		await Pace.rest("house: furnishing")
		for sz: float in [-1.0, 1.0]:
			J.beam(tm, rp + Vector3(sx * 0.33, 0, sz * 0.28), rp + Vector3(sx * 0.33, 1.5, sz * 0.28), 0.045, 0.045, "wood_dark", 4 + int(sx + sz * 3.0), {"up": Vector3.BACK})
		for k in 3:
			J.plank(tm, rp + Vector3(sx * 0.33, 0.27 + k * 0.45, 0), Vector3(0.03, 0.045, 0.6), "wood_dark", 9 + k)
	for k in 3:
		await Pace.rest("house: furnishing")
		for q in 5:
			J.plank(tm, rp + Vector3(0, 0.302 + k * 0.45, -0.25 + q * 0.125), Vector3(0.68, 0.02, 0.1), "wood", 14 + q, {"parts": 1})
		for q in 4:
			TownWares.round_loaf(tm, rp + Vector3(-0.16 + (q % 2) * 0.32, 0.32 + k * 0.45, -0.14 + (q / 2) * 0.28), 0.95)


func _tailor(room: Rect2) -> void:
	var y := FLOOR_TOP
	var cloth := ["cloth_red", "cloth_blue", "cloth_green", "cloth_purple", "cloth_gold", "cloth_teal", "cloth_rose"]
	var x := room.position.x + 0.9
	while x < room.end.x - 0.9:
		for k in 8:
			rng.randi()      # (the rolls after it stay as they were)
		Trade.bolt_shelf(tm, Vector3(x, y, room.position.y), 1.6, cloth)
		x += 1.75
	for k in 2:
		await Pace.rest("house: furnishing")
		var p := Vector3(room.get_center().x - 1.0 + k * 2.0, y, room.end.y - 1.8)
		Trade.dummy(tm, p, [18.0, -24.0][k], cloth[(k * 3) % cloth.size()], ["cloth_gold", "rope"][k])
	TownFurniture.table(tm, Vector3(room.get_center().x, y, room.get_center().y), 0, Vector2(2.4, 1.1), false, rng)
	await Pace.rest("house: furnishing")
	markers["Shopkeeper"] = Vector3(room.get_center().x, y, room.get_center().y - 1.0)


## The windmill's ground floor.
func _mill(room: Rect2) -> void:
	var y := FLOOR_TOP
	# boards as high as a sack is dragged, all the way round but for the door
	for k in 30:
		var a := TAU * (k + 0.5) / 30.0
		if absf(angle_difference(a, 0.0)) < 0.36:
			continue
		var r := hw - T - 0.05
		tm.push(Transform3D(Basis(Vector3.UP, a), Vector3(sin(a) * r, y, cos(a) * r)))
		J.plank(tm, Vector3(0, 0.62 + 0.04 * sin(k * 2.7), 0), Vector3(TAU * r / 30.0 + 0.01, 1.24 + 0.08 * sin(k * 2.7), 0.04), "wood", 40 + k)
		tm.pop()
	await Pace.rest("house: furnishing")
	var c := Vector3(0, y, 0)
	J.stamp(tm, "mill", Transform3D(Basis(), c), 0, Pieces.mill)
	var s := CylinderShape3D.new()
	s.radius = 0.8
	s.height = 1.4
	tm.add_shape(s, Transform3D(Basis(), c + Vector3(0, 0.7, 0)), "wood")
	await Pace.rest("house: furnishing")
	TownWares.sack(tm, c + Vector3(0.02, 0, 1.0), 20, "sackcloth", 1.0, true)
	for k in 6:
		var a: float = [3.5, 3.85, 4.2, 4.55, 5.25, 5.55][k]      # under the high end of the stair and beside the door
		TownWares.sack(tm, Vector3(sin(a) * (hw - T - 0.42), y, cos(a) * (hw - T - 0.42)), k * 71.0, "sackcloth", 1.0 + 0.12 * (k % 3))
	TownFurniture.barrel(tm, Vector3(sin(2.5) * (hw - T - 0.5), y, cos(2.5) * (hw - T - 0.5)))


func _stable(room: Rect2) -> void:
	if spec.get("name", "") == "Windmill":
		markers["OwnerDown"] = Vector3(-1.9, FLOOR_TOP, 1.1)
		await _mill(room)
		return
	var y := FLOOR_TOP
	var x := room.position.x + 1.4
	while x < room.end.x - 1.0:
		# a partition: boards between a wall post and a stout one with a ball on it
		var pz := room.position.y + 1.2
		for k in 6:
			J.plank(tm, Vector3(x, y + 0.17 + k * 0.215, pz), Vector3(0.045, 0.205, 2.3), "wood", 5 + k + int(x * 3.0), {"arris": 0.012})
		J.plank(tm, Vector3(x, y + 1.42, pz), Vector3(0.12, 0.08, 2.4), "wood_dark", 12, {"arris": 0.024})
		Fittings.newel(tm, Vector3(x, y, pz + 1.2), 1.55)
		tm.push_at(Vector3(x, y + 1.465, pz + 0.35), 0)
		Fittings.Colour.blanket(tm, roundi(x * 2.0) + 40)
		tm.pop()
		J.plank(tm, Vector3(x, y + 0.75, pz - 1.17), Vector3(0.1, 1.5, 0.1), "wood_dark", 14)
		var s := BoxShape3D.new()
		s.size = Vector3(0.12, 1.4, 2.4)
		tm.add_shape(s, Transform3D(Basis(), Vector3(x, y + 0.7, pz)), "wood")
		# a manger along the back, hay in it, bedding on the floor
		if x + 2.4 < room.end.x:
			for sz: float in [0.18, 0.72]:
				J.plank(tm, Vector3(x + 1.3, y + 0.56, room.position.y + sz), Vector3(2.4, 0.3, 0.04), "wood", 15 + int(sz * 10.0))
			J.plank(tm, Vector3(x + 1.3, y + 0.43, room.position.y + 0.45), Vector3(2.4, 0.04, 0.54), "wood_dark", 18)
			for q: float in [0.4, 2.2]:
				for sz: float in [0.22, 0.68]:
					J.plank(tm, Vector3(x + q, y + 0.21, room.position.y + sz), Vector3(0.08, 0.42, 0.08), "wood_dark", 19)
			Trade.litter(tm, Vector3(x + 1.3, y + 0.52, room.position.y + 0.45), Vector2(2.3, 0.5), int(x * 10.0), 0.24)
			Trade.litter(tm, Vector3(x + 1.3, y + 0.004, room.position.y + 1.7), Vector2(2.3, 1.7), int(x * 7.0), 0.05)
		x += 2.6
	for k in 4:
		await Pace.rest("house: furnishing")
		Trade.bale(tm, Vector3(room.end.x - 0.8, y + (k % 2) * 0.55, room.end.y - 1.0 - (k / 2) * 1.1), k * 15.0 + 4.0, Vector3(1.05, 0.56, 0.8))
	TownFurniture.barrel(tm, Vector3(room.position.x + 0.6, y, room.end.y - 0.8))


# ---------------------------------------------------------------- nodes

func _finish() -> void:
	if _open:       # lit by its rooms, whose lamps are for people only and leave these walls alone
		lights.clear()
		(node.get_node("Mesh") as MeshInstance3D).layers = ROOMS_LAYER
		if node.has_node("Mesh/Shadow"):
			(node.get_node("Mesh/Shadow") as MeshInstance3D).layers = ROOMS_LAYER
	for l in lights:
		var ol := OmniLight3D.new()
		ol.position = l[0]
		ol.light_color = l[1]
		ol.light_energy = l[2]
		ol.omni_range = l[3]
		ol.omni_attenuation = 1.2
		ol.shadow_enabled = false
		ol.distance_fade_enabled = true
		ol.distance_fade_begin = l[4] if l.size() > 4 else 70.0
		ol.distance_fade_length = 6.0 if l.size() > 4 else 20.0
		node.add_child(ol)
	for lb in labels:
		var b := Basis(Vector3.UP, deg_to_rad(float(lb[1])))
		var made: Node3D
		if lb.size() > 3:     # a plaque on an inside wall
			made = Carving.board(node, Transform3D(b, lb[0]), Vector3(1.0, 0.36, 0.05), lb[2], false, "wood", "sign_slab_dark", 24.0)
		else:
			made = await Carving.cut_paced(node, Transform3D(b, lb[0]), _lines(lb[2]), Carving.room_on(Vector2(SIGN.x, SIGN.y)))
			Carving.place(made, lb[2], lb[0])
	for p in smoke_points:
		node.add_child(TownFx.smoke(p))
	for k in markers.keys():
		if String(k).begins_with("_"):
			markers.erase(k)
