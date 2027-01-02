extends RefCounted
## How a manor's rooms are furnished: something to look at in the middle, corners to sit in, walls that are
## dressed. Every room may stand in any of four sizes (7.5 x 9, 11 x 7, 7.5 x 16, 7 x 7), so nothing here knows
## where it is: a book is kept of what each wall holds, and pieces ask it for a free stretch. The places for
## chests and shown things are Rooms.plan()'s and come first. Frame: the house's own. No class_name: preload it.

const J := preload("res://scripts/outpost/town/joinery.gd")
const F := preload("res://scripts/outpost/town/town_furniture.gd")
const W := preload("res://scripts/outpost/town/town_wares.gd")
const Art := preload("res://scripts/outpost/town/room_art.gd")
const Colour := preload("res://scripts/outpost/town/room_colour.gd")
const Pieces := preload("res://scripts/outpost/town/room_pieces.gd")
const Things := preload("res://scripts/outpost/town/upper_things.gd")
const StreetArt := preload("res://scripts/outpost/town/street_art.gd")
const Trade := preload("res://scripts/outpost/town/trade_furniture.gd")
const Stall := preload("res://scripts/outpost/town/market_stall.gd")
## kind -> [dye of the hangings, sign sewn on them, their size]
const HUNG := {
	"armor": ["fresh_blue", "shield", Vector2(0.95, 1.5)], "weapons": ["fresh_crimson", "tower", Vector2(0.85, 1.4)],
	"relics": ["cloth_deep_wine", "eye", Vector2(0.95, 1.6)], "trophies": ["fresh_rust", "tower", Vector2(0.8, 1.3)],
	"great_hall": ["fresh_crimson", "tower", Vector2(1.05, 1.6)], "library": ["fresh_teal", "star", Vector2(0.9, 1.45)],
	"bedchamber": ["fresh_blue", "star", Vector2(0.95, 1.5)], "garden_room": ["fresh_green", "hop", Vector2(0.9, 1.4)],
	"hall": ["fresh_blue", "tower", Vector2(0.9, 1.5)], "landing": ["fresh_teal", "star", Vector2(0.9, 1.5)],
}

var house                      # manor_house.gd at work
var tm: TownMesh
var kind: String
var p: Dictionary              # the room's plan
var rect: Rect2
var y: float
var c: Vector3                 # the middle of the floor
var long_x: bool
var long: float
var turn: float                # yaw of what lies along the room
var top: float                 # height of the ceiling over the floor
var r: RandomNumberGenerator
var walls: Array = []          # {xf: at its left end on the floor, +Z into the room; len; low, high: [from, to] taken}


func _init(p_house, slot: String, p_kind: String, plan: Dictionary, seed_value: int, on: TownMesh = null) -> void:
	house = p_house
	kind = p_kind
	p = plan
	rect = p.rect
	y = p.y
	tm = on if on else house.rooms[slot]
	c = Vector3(rect.get_center().x, y, rect.get_center().y)
	long_x = rect.size.x > rect.size.y
	long = maxf(rect.size.x, rect.size.y)
	turn = 0.0 if long_x else 90.0
	top = house.CEIL - house.UP if y > 1.0 else house.H1
	r = J.dice(seed_value)
	for n: Vector2 in [Vector2(0, 1), Vector2(0, -1), Vector2(1, 0), Vector2(-1, 0)]:
		var b := Basis(Vector3.UP, atan2(n.x, n.y))
		var l := rect.size.x if n.x == 0.0 else rect.size.y
		var foot := c - Vector3(n.x, 0, n.y) * (rect.size.y if n.x == 0.0 else rect.size.x) * 0.5
		walls.append({"xf": Transform3D(b, foot - b.x * l * 0.5), "len": l, "low": [], "high": []})
	for d: Vector2 in house._doorways(slot) + ([house._back_door()] if slot == house.back else []):
		book(Vector3(d.x, y, d.y), 1.15, true, true, 1.3)
	for v: Vector2 in house.windows.get(slot, []):
		book(Vector3(v.x, y, v.y), 0.78, false, true, 0.6)
	for t: Transform3D in p.get("chests", []):
		book(t.origin, 0.85, true, false, 1.5)
		book(t * Vector3(0, 0, 0.9), 0.95, true, false, 1.5)      # and where one stands to open it


# ---------------------------------------------------------------- the book of the walls

## Whatever stands at `at`, `half` wide to both sides, takes the walls it is nearer to than `near`.
func book(at: Vector3, half: float, low: bool, high: bool, near := 0.9) -> void:
	for w: Dictionary in walls:
		var q: Vector3 = (w.xf as Transform3D).affine_inverse() * at
		if q.z > near or q.z < -0.6:
			continue
		if low:
			w.low.append(Vector2(q.x - half, q.x + half))
		if high:
			w.high.append(Vector2(q.x - half, q.x + half))


## The best free stretch for something 2 x half wide: its middle at the wall, +Z into the room; null if none.
## score(u share of the wall 0..1, wall number) says where it would rather be.
func spot(half: float, low: bool, high: bool, score := Callable(), margin := 0.0) -> Variant:
	var best: Variant = null
	var most := -INF
	for k in walls.size():
		var w: Dictionary = walls[k]
		var x: float = half + maxf(margin, 0.6 if low else 0.12)
		while x <= w.len - half - maxf(margin, 0.6 if low else 0.12):
			var taken: Array = (w.low if low else []) + (w.high if high else [])
			if taken.all(func(t: Vector2) -> bool: return x + half < t.x or x - half > t.y):
				var s: float = score.call(x / w.len, k) if score.is_valid() else -absf(x / w.len - 0.5)
				if s > most:
					most = s
					best = [w, x]
			x += 0.1
	if best == null:
		return null
	var at := Vector2(best[1] - half, best[1] + half)
	if low:
		best[0].low.append(at)
	if high:
		best[0].high.append(at)
	return (best[0].xf as Transform3D).translated_local(Vector3(best[1], 0, 0))


## As far as may be from those before it: [Transform3D].
func _apart(from: Array) -> Callable:
	return func(u: float, k: int) -> float:
		var q: Vector3 = (walls[k].xf as Transform3D) * Vector3(u * walls[k].len, 0, 0)
		var s := 5.0 - absf(u - 0.5)
		for t: Transform3D in from:
			s = minf(s, t.origin.distance_to(q))
		return s


## Draws something against the best free stretch. False when there is none.
func against(half: float, tall: bool, draw: Callable, score := Callable()) -> bool:
	var t: Variant = spot(half, true, tall, score)
	if t == null:
		return false
	_in(t, draw)
	return true


func _in(t: Transform3D, draw: Callable) -> void:
	tm.push(t)
	draw.call()
	tm.pop()


## Near a spot of the room.
func near(at: Vector3) -> Callable:
	return func(u: float, k: int) -> float:
		return -((walls[k].xf as Transform3D) * Vector3(u * walls[k].len, 0, 0)).distance_to(at)


## A point of the room: along its length and across it, from the middle.
func at(along: float, across: float, up := 0.0) -> Vector3:
	return c + (Vector3(along, up, across) if long_x else Vector3(-across, up, along))


# ---------------------------------------------------------------- the rooms

func draw() -> void:
	if kind == "":
		_unfinished()
		return
	_cornice()
	for t: Transform3D in p.chests:      # a low stand in every corner, waiting for its chest
		_in(t, func() -> void:
			for z: float in [-0.2, 0.2]:
				tm.box(Vector3(0, 0.03, z), Vector3(1.16, 0.06, 0.1), "wood_dark", Vector3.ZERO, false)
			for k in 3:
				J.plank(tm, Vector3(0, 0.08, (k - 1) * 0.21), Vector3(1.24, 0.04, 0.2), "wood", k))
	if long > 14.0:
		_arcade(-long * 0.5 + 5.3)
	match kind:
		"armor": _armor()
		"weapons": _weapons()
		"relics": _relics()
		"trophies": _trophies()
		"great_hall": _great_hall()
		"library": _library()
		"bedchamber": _bedchamber()
		"garden_room": _garden_room()


## The builders have been, the joiners haven't.
func _unfinished() -> void:
	for k in 5:
		J.plank(tm, c + Vector3(r.randf_range(-0.1, 0.1), 0.05 + 0.055 * k, (k % 2) * 0.24 - 0.12), Vector3(2.6, 0.05, 0.22), "wood", k)
	F.crate(tm, c + Vector3(1.9, 0, 0.7), 0.6, 20.0)


func _armor() -> void:
	_lamps(["scribe"], 0.62)
	for t: Transform3D in p.places:
		_in(t, stand)
		book(t.origin, 0.42, true, false)
	F.rug(tm, c, Vector2(5.4, 4.0) if long_x else Vector2(4.0, 5.4), "rug_blue")
	tm.push_at(c, turn)
	_arms_tree()
	tm.pop()
	_hangings(5, 2.75)
	_shields(["blue", "red", "gold", "green", "cream"], 4)


func _weapons() -> void:
	_lamps(["inn"], 0.62, Color(1.0, 0.86, 0.68), 2.3)      # steel wants light
	for i in p.places.size():
		_in(p.places[i], board.bind(i, i in p.get("loose", [])))
		book((p.places[i] as Transform3D).origin, 0.62, true, true)
	var clear: bool = p.get("loose", []).is_empty()
	F.rug(tm, c, Vector2(5.0, 2.8), "rug_red", turn)
	if clear:
		# the arming table, with a blade being seen to
		tm.push_at(c, turn)
		F.table(tm, Vector3.ZERO, 0.0, Vector2(2.3, 0.95))
		tm.pop()
		tm.push_at(c + Vector3(0, 0.79, 0), turn)
		J.stamp(tm, "manor/runner", Transform3D.IDENTITY, 0, func(t: TownMesh) -> void: Pieces.runner(t, 1.15, 0.0, 0.5, "fresh_crimson", 1))
		W.sword(tm, Vector3(-0.1, 0.035, 0.04), 12.0, Vector3(90, 0, 90), 0.95)
		W.helmet(tm, Vector3(0.78, 0.01, -0.16), 28.0)
		W.jar(tm, Vector3(-0.85, 0.0, -0.26), "clay", 0.6)
		W.candle(tm, Vector3(-0.72, 0, 0.3), 0.17)
		W.candle(tm, Vector3(0.45, 0, -0.32), 0.13)
		tm.pop()
		for s: float in [-1.0, 1.0]:
			F.stool(tm, at(s * 0.7, s * 0.95))
	var ends := long * 0.5 - 2.0
	if ends > 2.3:
		Trade.grindstone(tm, at(ends * 0.86, 0.0), turn + 90.0)
		Trade.dummy(tm, at(-ends * 0.92, 0.0), turn + 90.0, "cloth_oat", "cloth_red")
	if long > 14.0:
		Trade.dummy(tm, at(-ends * 0.62, 1.0), turn + 70.0, "cloth_oat", "cloth_blue")
	_racks(2)
	_hangings(3, 2.7)
	_sconces(4)


func _relics() -> void:
	_lamps(["scribe"], 0.62, Color(0.95, 0.8, 0.72))
	for i in p.places.size():
		_in(p.places[i], plinth.bind(i))
		book((p.places[i] as Transform3D).origin, 0.42, true, false)
	F.rug(tm, c, Vector2(minf(long - 3.0, 7.6), 4.2), "rug_red", turn)
	tm.push_at(c, turn)
	_heart_of_the_gallery()
	tm.pop()
	_hangings(6, 2.72)
	_sconces(4)


func _trophies() -> void:
	_lamps(["tavern"], 0.85)
	for t: Transform3D in p.walls:
		_in(t, _bare_shield)
		book(t.origin, 0.62, false, true)
	tm.push_at(c, turn)
	Stall.hide(tm, Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(0.4, 0.105, 0)), 2.5, "fur", r)
	tm.pop()
	F.rug(tm, c, Vector2(5.0, 3.6), "rug_red", turn)
	# where the tale is told: a low round table, antlers on it, deep chairs round it
	F.table(tm, c, 0.0, Vector2(1.15, 1.15), true)
	W.antlers(tm, c + Vector3(0, 0.82, 0), turn)
	for k in 4:
		var a := TAU * (k + 0.5) / 4.0
		var d := Vector3(cos(a), 0, sin(a))
		W.tankard(tm, c + d * 0.4 + Vector3(0, 0.79, 0), k * 80.0)
		var s := at(cos(a) * 1.95, sin(a) * 1.45)
		_chair(s, c, "cloth_deep_rust" if k % 2 else "cloth_deep_moss")
	_settles_free(2, "cloth_deep_wine")
	against(0.95, false, _sideboard_low)
	_racks(1)
	_sconces(4)


func _great_hall() -> void:
	_lamps(["scribe"], 0.8)
	var length := minf(long - 4.6, 5.4)
	var fire := _fire(2.4, Vector3.ZERO)
	F.rug(tm, c, Vector2(length + 1.8, 3.2), "rug_red", turn)
	var n := 2 if length > 3.4 else 1
	for k in n:
		var o := (k - (n - 1) * 0.5) * length / n
		F.table(tm, at(o, 0), turn, Vector2(length / n + 0.02, 1.1))
		for s: float in [-1.0, 1.0]:
			F.bench(tm, at(o, s * 0.98), turn + (0.0 if s > 0.0 else 180.0), length / n - 0.25)
	tm.push_at(c + Vector3(0, 0.79, 0), turn)
	J.stamp(tm, "manor/long_runner/%.1f" % length, Transform3D.IDENTITY, 0, func(t: TownMesh) -> void: Pieces.runner(t, length * 0.5, 0.0, 0.46, "fresh_crimson", 1))
	_feast(length)
	tm.pop()
	for s: float in [-1.0, 1.0]:      # the two who sit at the ends
		_throne(at(s * (length * 0.5 + 0.55), 0.0), c)
	_by_the_fire(fire, "cloth_deep_wine")
	against(0.95, true, _sideboard, near(at(-long * 0.5, 0)))
	if long > 8.0:
		against(0.95, true, _sideboard, near(at(long * 0.5, 0)))
	if long > 10.0:
		var e := long * 0.5 - 1.9
		_corner_table(at(-e, 0.0) if fire.origin.distance_to(at(-e, 0)) > 2.6 else at(e, 0), "cloth_deep_rust")
	_hangings(6, 2.95 if top > 3.4 else 2.75)
	_shields(["red", "gold"], 2)
	_sconces(2)


func _library() -> void:
	_lamps(["scribe"], 0.6)
	var fire := Transform3D(Basis(), Vector3.INF)
	var shelves := 0
	for i in p.walls.size():
		var t: Transform3D = p.walls[i]
		book(t.origin, 0.86, true, true)
		if shelves == 3 or shelves == 8:      # one bay of maps among the books
			_in(t, Things.scroll_rack.bind(tm, 1.5, i))
		else:
			F.shelf(tm, t.origin, rad_to_deg(t.basis.get_euler().y), 1.6, "books", r)
			tm.push(t)      # and more on top
			W.book_stack(tm, Vector3(r.randf_range(-0.5, 0.0), 2.06, 0.2), r, 3)
			tm.pop()
		shelves += 1
	if p.walls.size() > 1:
		_in(p.walls[1], _ladder)
	var o := 0.0 if long < 8.5 else -long * 0.5 + 3.3
	F.rug(tm, at(o, 0), Vector2(4.2, 3.0), "rug_green", turn)
	F.map_table(tm, at(o, 0), turn)
	tm.push_at(at(o, 0, 0.94), turn)
	W.candle(tm, Vector3(0.95, 0, 0.45), 0.2)
	W.open_book(tm, Vector3(-0.8, 0, 0.42), 14.0)
	tm.pop()
	F.chair(tm, at(o, 1.3), rad_to_deg(Basis.looking_at((at(o, 0) - at(o, 1.3)), Vector3.UP, true).get_euler().y))
	if long > 8.5:      # the reading corner: a rug of its own, two deep chairs, a globe to turn
		var q := long * 0.5 - 2.6
		F.rug(tm, at(q, 0), Vector2(3.0, 2.6), "rug_red", turn)
		_reading(at(q, 0))
		if long > 14.0:
			Trade.globe(tm, at(0.6, 0.0))
			Things.telescope(tm, at(2.2, -1.2), 40.0, 1.0)
	else:
		Trade.globe(tm, at(1.9, -1.2))
	_hangings(3, 2.7)


func _bedchamber() -> void:
	_lamps(["bakery"], 0.55, Color(1.0, 0.78, 0.5), long * 0.18 if long > 12.0 else 0.0)
	var bed: Transform3D
	var end_wall := long > 12.0
	if end_wall:      # the far end, away from the door
		bed = Transform3D(Basis(Vector3.UP, atan2(1, 0) if long_x else 0.0), at(-long * 0.5, 0))
	else:
		var t: Variant = spot(1.75, true, false, func(u: float, k: int) -> float: return -absf(u - 0.5) + (0.2 if walls[k].len > 7.8 else 0.0))
		bed = t if t != null else _facing_wall()
	book(bed.origin, 1.85, true, true, 0.5)
	p["bed"] = bed * Transform3D(Basis(), Vector3(0, 0, 1.15))
	_in(bed, _alcove)
	F.rug(tm, bed * Vector3(0, 0, 3.2), Vector2(3.2, 1.9), "rug_blue", rad_to_deg(bed.basis.get_euler().y))
	var fire := _fire(1.8, bed.origin if long < 12.0 else Vector3.ZERO)
	_by_the_fire(fire, "cloth_deep_rust", true)
	against(0.68, true, Things.wardrobe.bind(tm, 0), near(bed.origin))
	against(0.7, true, _dresser, near(bed * Vector3(2.0, 0, 4.0)))
	if long > 12.0:      # a table by the window at the other end, and a screen between
		F.rug(tm, at(long * 0.5 - 2.7, 0), Vector2(3.0, 2.4), "rug_red", turn)
		_reading(at(long * 0.5 - 2.7, 0))
		tm.push_at(at(-long * 0.5 + 3.7, -2.4 if fire.origin.distance_to(at(-long * 0.5 + 3.7, -2.4)) > 2.0 else 2.4), turn + 60.0)
		Things.folding_screen(tm, "cloth_teal")
		tm.pop()
		against(0.68, true, Things.wardrobe.bind(tm, 1))
		F.rug(tm, at(0.4, 0), Vector2(3.6, 2.6), "rug_blue", turn)
		_couch(at(0.4, 0))
	against(0.3, true, Things.long_clock.bind(tm, 1))
	_pots(4)
	_hangings(4, 2.7)


func _garden_room() -> void:
	_lamps(["bakery"], 0.5, Color(1.0, 0.85, 0.6))
	# a round bed of cut stone in the middle, green up to one's shoulders, and a seat all round it
	const R := 1.05
	for k in 14:
		var a := TAU * k / 14.0
		tm.push(Transform3D(Basis(Vector3.UP, -a), c))
		tm.hewn(Vector3(R, 0.24, 0), Vector3(0.24, 0.48, R * TAU / 14.0 - 0.012), "minster_step", Vector3.ZERO, false)
		J.plank(tm, Vector3(R + 0.12, 0.5, 0), Vector3(0.42, 0.05, (R + 0.12) * TAU / 14.0 + 0.03), "wood", k, {"arris": 0.012})
		tm.pop()
	tm.cyl(c + Vector3(0, 0.3, 0), R - 0.1, 0.1, "earth", 14)
	tm.add_shape(TownMesh.cyl_shape(R + 0.3, 0.5), Transform3D(Basis(), c + Vector3(0, 0.25, 0)), "stone")
	tm.pot("urn", c + Vector3(0, 0.38, 0), 11, 1.35, {"plant": "bush", "moss": 0.0, "collide": false, "size": 0.62})
	for k in 7:
		var a := TAU * (k + 0.3) / 7.0
		tm.herb(["pot", "flowers", "bush"][k % 3], c + Vector3(cos(a) * 0.68, 0.4, sin(a) * 0.68), 1.15, a, [Color(0.95, 0.62, 0.72), Color(0.98, 0.86, 0.5), Color(0.72, 0.62, 0.95)][k % 3])
	# benches of pots under the windows, two steps of them
	for k in 3:
		against(0.95, false, _flower_steps.bind(k))
	against(0.95, false, _potting_bench)
	for k in 2:
		against(0.7, false, func() -> void: F.bench(tm, Vector3(0, 0, 0.35), 0.0, 1.35))
	_pots(6)
	for k in 4:
		var t: Variant = spot(0.8, false, true)
		if t != null:
			_in(t, trellis.bind(tm, k))
	Things.bird_cage(tm, at(long * 0.5 - 1.9, 0.9, top - 1.35), 0.62)
	tm.tube([at(long * 0.5 - 1.9, 0.9, top - 0.72), at(long * 0.5 - 1.9, 0.9, top - 0.1)], [0.008, 0.008], "iron", 4)
	for s: float in [-1.0, 1.0]:      # baskets from the beams
		var q := at(s * (long * 0.5 - 2.0), -s * 1.1, top - 1.25)
		tm.pot("bowl", q, 31 + int(s), 0.8, {"plant": "flowers", "moss": 0.0, "collide": false, "size": 0.26})
		for k in 3:
			var d := Vector3(cos(TAU * k / 3.0), 0, sin(TAU * k / 3.0)) * 0.2
			tm.tube([q + d + Vector3(0, 0.18, 0), q + Vector3(0, 0.85, 0)], [0.006, 0.006], "rope", 4)
		tm.tube([q + Vector3(0, 0.84, 0), q + Vector3(0, 1.15, 0)], [0.008, 0.008], "iron", 4)


# ---------------------------------------------------------------- the hall and the landing

## The hall once it is more than a cottage. Its own things (bed, trunk, desk, fire) stand already.
static func hall(on_house, taken: Array) -> void:
	var y0: float = on_house.FLOOR
	var me = load("res://scripts/housing/manor_dress.gd").new(on_house, "hall", "hall", {"rect": (on_house.CELLS.hall as Rect2).grow(-on_house.T * 0.5), "y": y0}, 5, on_house.inside)
	me.book(Vector3(0, y0, 8), 1.2, true, true)      # the front door
	for t: Array in taken:
		me.book(t[0], t[1], true, t[2])
	me._cornice()
	var fire: Vector3 = Vector3(3.3, y0, 3.2)
	me._settle_at(Transform3D(Basis(Vector3.UP, PI * 0.93), Vector3(2.35, y0, 5.35)), "cloth_deep_wine")
	me.against(0.75, true, me._coats.bind(), me.near(Vector3(-1.2, y0, 7.8)))
	F.rug(me.tm, Vector3(0.1, y0, 6.3), Vector2(1.5, 2.4), "rug_red", 90.0 if on_house.upper else 0.0)
	if on_house.upper:      # the corner under the stairs is where everything ends up
		me.tm.push_at(Vector3(-2.75, y0, 5.6), 90.0)
		F.barrel(me.tm, Vector3(-0.55, 0, 0.0))
		F.crate(me.tm, Vector3(0.2, 0, 0.05), 0.62, 8.0)
		W.basket(me.tm, Vector3(0.2, 0.62, 0.05), "apples", me.r, 0.9)
		W.sack(me.tm, Vector3(0.75, 0, 0.1), 20.0)
		W.broom(me.tm, Vector3(-1.05, 0, -0.1), 0.0)
		me.tm.pop()
	else:
		me.against(0.95, true, me._sideboard)
	me._over_the_fire(Transform3D(Basis(Vector3.UP, -PI / 2), fire + Vector3(0.0, 0, 0)))
	me._hangings(3, 2.9)
	me._sconces(2)


static func landing(on_house) -> void:
	var up: float = on_house.UP
	var me = load("res://scripts/housing/manor_dress.gd").new(on_house, "landing", "landing", {"rect": (on_house.CELLS.landing as Rect2).grow(-on_house.T * 0.5), "y": up}, 6, on_house.inside)
	me.book(Vector3(0, up, 8), 1.25, true, true)      # the balcony's door
	me.book(Vector3(3.3, up, 3.2), 0.75, true, true)      # the chimney comes through
	for z: float in [3.0, 4.2, 5.4, 6.6]:      # the stairs come up along this wall
		me.book(Vector3(-3.3, up, z), 0.75, true, false)
	me._cornice()
	me.against(0.3, true, Things.long_clock.bind(me.tm, 2), me.near(Vector3(3.3, up, 6)))
	me.against(0.95, true, me._sideboard, me.near(Vector3(3.3, up, 5.6)))
	Things.telescope(me.tm, Vector3(2.3, up, 7.0), 180.0, 1.0)
	me._pots(3)
	me._hangings(5, 2.75)
	me._sconces(2)


# ---------------------------------------------------------------- what every room gets

## A moulded beam where the walls meet the ceiling.
func _cornice() -> void:
	for w: Dictionary in walls:
		_in(w.xf, func() -> void:
			tm.box(Vector3(w.len * 0.5, top - 0.09, 0.07), Vector3(w.len, 0.18, 0.14), "wood_dark", Vector3.ZERO, false)
			tm.box(Vector3(w.len * 0.5, top - 0.23, 0.035), Vector3(w.len, 0.07, 0.07), "wood_dark", Vector3.ZERO, false))


## Two posts, a beam and its braces across a long room, so that it is two rooms that belong together.
func _arcade(along: float) -> void:
	tm.push_at(at(along, 0.0), turn + 90.0)
	var half := minf(rect.size.x, rect.size.y) * 0.5
	var x := 1.75
	J.beam(tm, Vector3(-half, top - 0.2, 0), Vector3(half, top - 0.2, 0), 0.24, 0.34, "timber", 3, {"arris": 0.024})
	for s: float in [-1.0, 1.0]:
		J.plank(tm, Vector3(s * x, 0.16, 0), Vector3(0.36, 0.32, 0.36), "wood_dark", 5 + int(s), {"arris": 0.024})
		J.beam(tm, Vector3(s * x, 0, 0), Vector3(s * x, top - 0.2, 0), 0.23, 0.23, "timber", 7 + int(s), {"up": Vector3.BACK, "arris": 0.03})
		J.plank(tm, Vector3(s * x, top - 0.46, 0), Vector3(0.36, 0.14, 0.36), "wood_dark", 9 + int(s), {"arris": 0.03})
		for f: float in [-1.0, 1.0]:
			J.sweep(tm, PackedVector3Array([Vector3(s * x, top - 1.15, 0), Vector3(s * x + f * 0.2, top - 0.75, 0), Vector3(s * x + f * 0.72, top - 0.36, 0)]), 0.13, 0.15, "timber", 11 + int(f), {"arris": 0.02})
		tm.add_shape(TownMesh.box_shape(Vector3(0.36, top, 0.36)), Transform3D(Basis(), Vector3(s * x, top * 0.5, 0)), "wood")
		if kind == "bedchamber":      # and a turned rail from the posts to the walls
			J.beam(tm, Vector3(s * x, 0.95, 0), Vector3(s * half, 0.95, 0), 0.1, 0.08, "wood", 14, {"arris": 0.016})
			J.beam(tm, Vector3(s * x, 0.1, 0), Vector3(s * half, 0.1, 0), 0.1, 0.08, "wood_dark", 15)
			var n := 7
			for k in range(1, n):
				J.turned(tm, Vector3(s * lerpf(x, half, k / float(n)), 0.12, 0), [Vector2(0.022, 0), Vector2(0.036, 0.14), Vector2(0.018, 0.34), Vector2(0.033, 0.56), Vector2(0.02, 0.8)], 8, "wood")
			tm.add_shape(TownMesh.box_shape(Vector3(half - x, 1.0, 0.1)), Transform3D(Basis(), Vector3(s * (half + x) * 0.5, 0.5, 0)), "wood")
		StreetArt.gonfalon(tm, Vector3(s * x, top - 0.62, 0.2), Vector3.RIGHT, 0.42, 1.15, HUNG[kind][0], 3 + int(s))
	tm.pop()


func _lamps(style: Array, radius: float, glow := Color(1.0, 0.78, 0.5), power := 1.35) -> void:
	var before: String = tm.get_meta("trade") if tm.has_meta("trade") else "home"
	tm.set_meta("trade", style[0])
	for s: float in ([-1.0, 1.0] if long > 8.8 else [0.0]):
		var q := at(s * long * 0.25, 0, top - 0.95)
		F.candle_ring(tm, q, radius)
		house.lights.append([q + Vector3(0, 0.15, 0), glow, power, 7.5])
	tm.set_meta("trade", before)


func _hangings(most: int, height: float) -> void:
	var look: Array = HUNG[kind]
	var so_far := []
	for k in most:
		var t: Variant = spot((look[2] as Vector2).x * 0.5 + 0.14, false, true, _apart(so_far))
		if t == null:
			return
		so_far.append(t)
		_in((t as Transform3D).translated_local(Vector3(0, height, 0.015)), Colour.hanging.bind(tm, {"dye": look[0], "sign": look[1], "thread": "fresco_ochre", "w": look[2].x, "h": look[2].y}, k))


func _sconces(most: int) -> void:
	var so_far := []
	for k in most:
		var t: Variant = spot(0.17, false, true, _apart(so_far))
		if t == null:
			return
		so_far.append(t)
		_in((t as Transform3D).translated_local(Vector3(0, 1.75, 0)), func() -> void:
			J.stamp(tm, "manor/sconce", Transform3D.IDENTITY, k, func(m: TownMesh) -> void:
				J.plank(m, Vector3(0, 0, 0.012), Vector3(0.11, 0.34, 0.024), "brass", 1, {"arris": 0.01})
				m.tube([Vector3(0, -0.06, 0.02), Vector3(0, -0.11, 0.1), Vector3(0, -0.06, 0.17), Vector3(0, 0.0, 0.17)], [0.012, 0.011, 0.01, 0.012], "brass", 7)
				J.turned(m, Vector3(0, 0.0, 0.17), [Vector2(0, 0), Vector2(0.02, 0), Vector2(0.055, 0.02), Vector2(0.058, 0.03), Vector2(0, 0.022)], 12, "brass"))
			W.candle(tm, Vector3(0, 0.022, 0.17), 0.15, false))


func _shields(paints: Array, most: int) -> void:
	var so_far := []
	for k in most:
		var t: Variant = spot(0.42, false, true, _apart(so_far))
		if t == null:
			return
		so_far.append(t)
		_in((t as Transform3D).translated_local(Vector3(0, 2.05, 0.03)), func() -> void:
			W.sword(tm, Vector3(0.33, -0.42, 0.01), 0.0, Vector3(0, 0, 38), 0.95)
			W.sword(tm, Vector3(-0.33, -0.42, 0.025), 0.0, Vector3(0, 0, -38), 0.95)
			W.heater_shield(tm, Vector3(0, 0, 0.05), 0.0, paints[k % paints.size()], 1.0))


func _racks(most: int) -> void:
	for k in most:
		against(0.95, true, func() -> void: F.weapon_rack(tm, Vector3(0, 0, 0.3), 0.0, r))


func _pots(most: int) -> void:
	for k in most:
		var t: Variant = spot(0.34, true, false, func(u: float, w: int) -> float: return absf(u - 0.5) - 0.1 * absi(w - k % 4), 0.42)
		if t == null:
			return
		F.pot_plant(tm, (t as Transform3D) * Vector3(0, 0, 0.42), ["leaf", "leaf_blossom", "leaf_gold"][k % 3])


## The fire, on a long wall if it can: its place at the wall, +Z into the room.
func _fire(wide: float, away: Vector3) -> Transform3D:
	var t: Variant = spot(wide * 0.5 + 0.15, true, false, func(u: float, k: int) -> float:
		var q: Vector3 = (walls[k].xf as Transform3D) * Vector3(u * walls[k].len, 0, 0)
		var s := -absf(u - 0.5) * 3.0 + (0.5 if walls[k].len < long - 0.1 else 0.0)
		for v: Vector2 in walls[k].high:      # not under a window
			if u * walls[k].len + wide * 0.5 > v.x and u * walls[k].len - wide * 0.5 < v.y:
				s -= 2.0
		return s + (minf(q.distance_to(away), 5.0) * 0.5 if away != Vector3.ZERO else 0.0))
	if t == null:
		t = _facing_wall()
	var f: Transform3D = t
	book(f.origin, wide * 0.5 + 0.1, false, true, 0.5)
	p["fire"] = f.origin
	house.lights.append([F.fireplace(tm, f.origin, rad_to_deg(f.basis.get_euler().y), wide), Color(1.0, 0.55, 0.25), 1.7, 6.5])
	return f


func _facing_wall() -> Transform3D:
	return (walls[0].xf as Transform3D).translated_local(Vector3(walls[0].len * 0.5, 0, 0))


# ---------------------------------------------------------------- corners to be in

## Two settles across the hearth from each other, or deep chairs.
func _by_the_fire(fire: Transform3D, cloth: String, chairs := false) -> void:
	for s: float in [-1.0, 1.0]:
		var q := fire * Vector3(s * 1.55, 0, 1.05)
		if not rect.grow(-0.55).has_point(Vector2(q.x, q.z)) or p.get("chests", []).any(func(t: Transform3D) -> bool: return (t * Vector3(0, 0, 0.8)).distance_to(q) < (1.2 if chairs else 1.75)):
			continue
		if chairs:
			_chair(q, fire * Vector3(0, 0, 1.2), cloth)
		else:
			_settle_at(Transform3D(fire.basis * Basis(Vector3.UP, -s * PI / 2), fire * Vector3(s * 1.85, 0, 1.15)), cloth)
	_over_the_fire(fire)


## Crossed swords and a shield on the breast of the chimney would be too much: a wreath, or antlers.
func _over_the_fire(fire: Transform3D) -> void:
	_in(fire, func() -> void:
		W.basket(tm, Vector3(1.32 if kind != "hall" else 1.25, 0, 0.4), "wood", r, 1.1))


func _settles_free(most: int, cloth: String) -> void:
	for k in most:
		var t: Variant = spot(0.85, true, false)
		if t == null:
			return
		_settle_at(t, cloth)


## A high-backed settle with wings, a chest under its seat and a long cushion on it. Its back at z 0, faces +Z.
func _settle_at(t: Transform3D, cloth: String) -> void:
	tm.push(t)
	J.stamp(tm, "manor/settle/%s" % cloth, Transform3D.IDENTITY, int(t.origin.x * 7.0 + t.origin.z), func(m: TownMesh) -> void:
		J.plank(m, Vector3(0, 0.24, 0.32), Vector3(1.5, 0.40, 0.5), "wood_dark", 3, {"arris": 0.012})
		J.plank(m, Vector3(0, 0.455, 0.33), Vector3(1.58, 0.05, 0.58), "wood", 4, {"arris": 0.014})
		for k in 3:
			J.plank(m, Vector3((k - 1) * 0.5, 0.86, 0.05), Vector3(0.485, 0.78, 0.04), "wood", 5 + k, {"arris": 0.01})
			J.plank(m, Vector3((k - 1) * 0.48, 0.24, 0.575), Vector3(0.4, 0.26, 0.02), "wood", 9 + k, {"arris": 0.012})
		J.plank(m, Vector3(0, 1.28, 0.06), Vector3(1.6, 0.09, 0.08), "wood_dark", 12, {"arris": 0.02, "bow": Vector3(0, 0.05, 0)})
		for s: float in [-1.0, 1.0]:
			J.plank(m, Vector3(s * 0.77, 0.66, 0.07), Vector3(0.06, 1.3, 0.1), "wood_dark", 14 + int(s), {"arris": 0.012})
			J.plank(m, Vector3(s * 0.77, 0.36, 0.55), Vector3(0.06, 0.72, 0.08), "wood_dark", 17 + int(s), {"arris": 0.012})
			J.plank(m, Vector3(s * 0.77, 0.73, 0.33), Vector3(0.08, 0.05, 0.58), "wood_dark", 20 + int(s), {"arris": 0.016})
			J.plank(m, Vector3(s * 0.77, 1.05, 0.17), Vector3(0.045, 0.5, 0.24), "wood", 23 + int(s), {"arris": 0.018})
		J.cushion(m, Vector3(0, 0.52, 0.34), Vector3(1.42, 0.11, 0.46), cloth, 5)
		m.push(Transform3D(Basis(Vector3.BACK, 0.35) * Basis(Vector3.RIGHT, -0.25), Vector3(0.5, 0.72, 0.2)))
		J.cushion(m, Vector3.ZERO, Vector3(0.36, 0.34, 0.13), "cloth_gold", 7)
		m.pop())
	tm.add_shape(TownMesh.box_shape(Vector3(1.6, 0.5, 0.6)), Transform3D(Basis(), Vector3(0, 0.25, 0.32)), "wood")
	tm.add_shape(TownMesh.box_shape(Vector3(1.6, 0.85, 0.1)), Transform3D(Basis(), Vector3(0, 0.9, 0.05)), "wood")
	tm.pop()


## A deep chair with arms, stuffed, standing at `q` and looking at `to`.
func _chair(q: Vector3, to: Vector3, cloth: String) -> void:
	var d := to - q
	tm.push(Transform3D(Basis(Vector3.UP, atan2(d.x, d.z)), q))
	J.stamp(tm, "manor/chair/%s" % cloth, Transform3D.IDENTITY, 0, func(m: TownMesh) -> void:
		for s: float in [-1.0, 1.0]:
			J.turned(m, Vector3(s * 0.31, 0, 0.28), [Vector2(0.02, 0), Vector2(0.035, 0.05), Vector2(0.026, 0.12), Vector2(0.04, 0.2), Vector2(0.03, 0.62)], 9, "wood_dark")
			J.beam(m, Vector3(s * 0.31, 0, -0.27), Vector3(s * 0.31, 1.16, -0.38), 0.055, 0.06, "wood_dark", 4 + int(s), {"up": Vector3.BACK, "arris": 0.012})
			J.beam(m, Vector3(s * 0.32, 0.64, -0.33), Vector3(s * 0.33, 0.65, 0.36), 0.085, 0.05, "wood", 7 + int(s), {"arris": 0.018})
			J.plank(m, Vector3(s * 0.31, 0.46, 0.0), Vector3(0.035, 0.32, 0.5), "wood_dark", 10 + int(s))
		J.plank(m, Vector3(0, 0.34, 0.0), Vector3(0.62, 0.1, 0.6), "wood_dark", 13, {"arris": 0.012})
		J.cushion(m, Vector3(0, 0.45, 0.02), Vector3(0.56, 0.16, 0.56), cloth, 3)
		m.push(Transform3D(Basis(Vector3.RIGHT, -0.12), Vector3(0, 0.84, -0.27)))
		J.cushion(m, Vector3.ZERO, Vector3(0.56, 0.62, 0.15), cloth, 4)
		m.pop()
		J.beam(m, Vector3(-0.36, 1.17, -0.38), Vector3(0.36, 1.17, -0.38), 0.07, 0.07, "wood_dark", 15, {"arris": 0.018}))
	tm.add_shape(TownMesh.box_shape(Vector3(0.7, 0.55, 0.68)), Transform3D(Basis(), Vector3(0, 0.27, 0)), "wood")
	tm.add_shape(TownMesh.box_shape(Vector3(0.7, 0.65, 0.12)), Transform3D(Basis(), Vector3(0, 0.85, -0.33)), "wood")
	tm.pop()


## The chair at the head of the table: as tall as the one who sits in it.
func _throne(q: Vector3, to: Vector3) -> void:
	var d := to - q
	tm.push(Transform3D(Basis(Vector3.UP, atan2(d.x, d.z)), q))
	J.stamp(tm, "manor/throne", Transform3D.IDENTITY, 0, func(m: TownMesh) -> void:
		for s: float in [-1.0, 1.0]:
			J.beam(m, Vector3(s * 0.31, 0, -0.26), Vector3(s * 0.31, 1.52, -0.32), 0.07, 0.07, "wood_dark", 4 + int(s), {"up": Vector3.BACK, "arris": 0.014})
			J.turned(m, Vector3(s * 0.31, 1.51, -0.32), [Vector2(0.02, 0), Vector2(0.045, 0.03), Vector2(0.05, 0.07), Vector2(0, 0.12)], 10, "brass")
			J.turned(m, Vector3(s * 0.31, 0, 0.27), [Vector2(0.03, 0), Vector2(0.042, 0.06), Vector2(0.03, 0.14), Vector2(0.045, 0.3), Vector2(0.03, 0.7)], 10, "wood_dark")
			J.beam(m, Vector3(s * 0.31, 0.7, -0.29), Vector3(s * 0.32, 0.72, 0.34), 0.08, 0.055, "wood_dark", 7 + int(s), {"arris": 0.018})
		J.plank(m, Vector3(0, 0.45, 0.0), Vector3(0.64, 0.07, 0.62), "wood", 9, {"arris": 0.014})
		J.plank(m, Vector3(0, 0.34, 0.27), Vector3(0.58, 0.14, 0.04), "wood_dark", 10)
		J.plank(m, Vector3(0, 1.0, -0.3), Vector3(0.58, 0.95, 0.05), "wood", 11, {"arris": 0.012})
		J.plank(m, Vector3(0, 1.49, -0.31), Vector3(0.72, 0.12, 0.08), "wood_dark", 12, {"arris": 0.02, "bow": Vector3(0, 0.07, 0)})
		m.push_at(Vector3(0, 1.08, -0.27))
		J.cushion(m, Vector3.ZERO, Vector3(0.46, 0.66, 0.06), "cloth_deep_wine", 3)
		m.pop()
		J.cushion(m, Vector3(0, 0.52, 0.02), Vector3(0.54, 0.1, 0.52), "cloth_deep_wine", 6))
	tm.add_shape(TownMesh.box_shape(Vector3(0.7, 1.4, 0.65)), Transform3D(Basis(), Vector3(0, 0.7, -0.05)), "wood")
	tm.pop()


## Two deep chairs and a small round table with a book lying open.
func _reading(q: Vector3) -> void:
	F.table(tm, q, 0.0, Vector2(0.8, 0.8), true)
	W.open_book(tm, q + Vector3(-0.08, 0.79, 0.05), turn + 20.0)
	W.candle(tm, q + Vector3(0.24, 0.79, -0.14), 0.2)
	W.goblet(tm, q + Vector3(0.05, 0.79, -0.27))
	for s: float in [-1.0, 1.0]:
		var o := Vector3(s * 1.15, 0, 0.25) if long_x else Vector3(0.25, 0, s * 1.15)
		_chair(q + o, q, "cloth_deep_moss" if kind == "library" else "cloth_deep_slate")
	W.book_stack(tm, q + (Vector3(-0.65, 0.0, -0.75) if long_x else Vector3(-0.75, 0, -0.65)), r, 5)


## A day bed under a throw, for afternoons. Its long side along the room.
func _couch(q: Vector3) -> void:
	tm.push_at(q, turn)
	J.stamp(tm, "manor/couch", Transform3D.IDENTITY, 0, func(m: TownMesh) -> void:
		J.plank(m, Vector3(0, 0.3, 0), Vector3(1.9, 0.12, 0.74), "wood_dark", 3, {"arris": 0.016})
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				J.turned(m, Vector3(sx * 0.86, 0, sz * 0.3), [Vector2(0.02, 0), Vector2(0.04, 0.05), Vector2(0.025, 0.12), Vector2(0.045, 0.25)], 10, "wood_dark")
		J.cushion(m, Vector3(0, 0.44, 0), Vector3(1.86, 0.19, 0.72), "cloth_deep_slate", 3, 0.3, 24, 8)
		m.push(Transform3D(Basis(Vector3.BACK, 0.3), Vector3(-0.9, 0.62, 0)))
		J.plank(m, Vector3(-0.06, 0.0, 0), Vector3(0.06, 0.62, 0.74), "wood_dark", 8, {"arris": 0.02})
		J.cushion(m, Vector3(0.05, 0.04, 0), Vector3(0.17, 0.5, 0.68), "cloth_deep_slate", 5)
		m.pop()
		m.push(Transform3D(Basis(Vector3.BACK, 0.5) * Basis(Vector3.UP, 0.2), Vector3(-0.62, 0.65, 0.08)))
		J.cushion(m, Vector3.ZERO, Vector3(0.14, 0.36, 0.4), "cloth_gold", 9)
		m.pop()
		J.cloth(m, 10, 14, "fresh_crimson", 5, Vector2(0.7, 1.3), func(u: float, v: float) -> Vector3:
			var s := (v - 0.5) * 1.3
			var over := maxf(absf(s) - 0.39, 0.0)
			return Vector3(0.5 + (u - 0.5) * 0.7 + 0.02 * sin(v * 7.0), 0.56 - over + 0.012 * sin(u * 9.0) * cos(v * 5.0), clampf(s, -0.39, 0.39) + signf(s) * 0.012 * sin(u * 11.0)), "lrtb"))
	tm.add_shape(TownMesh.box_shape(Vector3(1.95, 0.5, 0.75)), Transform3D(Basis(), Vector3(0, 0.25, 0)), "wood")
	tm.pop()


func _corner_table(q: Vector3, cloth: String) -> void:
	F.rug(tm, q, Vector2(2.6, 2.4), "rug_green", turn)
	F.table(tm, q, 0.0, Vector2(0.9, 0.9), true)
	W.dice_game(tm, q + Vector3(0, 0.79, 0), r)
	W.tankard(tm, q + Vector3(0.25, 0.79, 0.24), 40.0)
	for s: float in [-1.0, 1.0]:
		_chair(q + (Vector3(0, 0, s * 1.15) if long_x else Vector3(s * 1.15, 0, 0)), q, cloth)


# ---------------------------------------------------------------- single pieces, in their wall's frame

func _sideboard_low() -> void:
	J.stamp(tm, "manor/sideboard", Transform3D.IDENTITY, 1, _draw_sideboard.bind(false))
	W.jar(tm, Vector3(-0.55, 0.95, 0.25), "clay", 0.9)
	W.candle(tm, Vector3(0.1, 0.95, 0.3), 0.2)
	W.skull(tm, Vector3(0.55, 0.95, 0.26), -14.0)
	tm.add_shape(TownMesh.box_shape(Vector3(1.75, 0.95, 0.5)), Transform3D(Basis(), Vector3(0, 0.47, 0.26)), "wood")


## A cupboard with the good plates standing on its rack.
func _sideboard() -> void:
	J.stamp(tm, "manor/sideboard_rack", Transform3D.IDENTITY, 1, _draw_sideboard.bind(true))
	for row in 2:
		for k in 5:
			var q := Vector3((k - 2) * 0.32, 1.28 + row * 0.42, 0.09)
			if (k + row) % 4 == 3:
				W.goblet(tm, q + Vector3(0, 0.0, 0.07))
				continue
			tm.push(Transform3D(Basis(Vector3.RIGHT, 1.36), q + Vector3(0, 0.15, 0)))
			J.turned(tm, Vector3.ZERO, [Vector2(0, 0), Vector2(0.085, 0), Vector2(0.138, 0.016), Vector2(0.14, 0.022), Vector2(0.09, 0.01), Vector2(0, 0.009)], 18, ["paint_cream", "brass", "paint_blue"][(k + row * 2) % 3])
			tm.pop()
	W.pie(tm, Vector3(-0.5, 0.95, 0.28))
	W.jar(tm, Vector3(0.05, 0.95, 0.28), "stone_warm", 0.9)
	W.vase_flowers(tm, Vector3(0.58, 0.95, 0.27), r)
	tm.add_shape(TownMesh.box_shape(Vector3(1.75, 1.95, 0.5)), Transform3D(Basis(), Vector3(0, 0.97, 0.26)), "wood")


static func _draw_sideboard(m: TownMesh, rack: bool) -> void:
	J.plank(m, Vector3(0, 0.5, 0.25), Vector3(1.66, 0.78, 0.42), "wood_dark", 2, {"arris": 0.012})
	J.plank(m, Vector3(0, 0.92, 0.27), Vector3(1.78, 0.055, 0.54), "wood", 3, {"arris": 0.016})
	J.plank(m, Vector3(0, 0.07, 0.27), Vector3(1.72, 0.12, 0.48), "wood_dark", 4, {"arris": 0.016})
	for k in 3:
		var x := (k - 1) * 0.54
		J.plank(m, Vector3(x, 0.4, 0.47), Vector3(0.5, 0.46, 0.028), "wood", 6 + k, {"arris": 0.012})
		J.plank(m, Vector3(x, 0.4, 0.49), Vector3(0.32, 0.28, 0.024), "wood_dark", 10 + k, {"arris": 0.018})
		J.plank(m, Vector3(x, 0.76, 0.47), Vector3(0.5, 0.18, 0.03), "wood", 14 + k, {"arris": 0.012})
		J.turned_flat(m, Vector3(x, 0.76, 0.49), 0.02, 0.03, "brass")
		J.turned_flat(m, Vector3(x + 0.2, 0.4, 0.49), 0.016, 0.03, "brass")
	if not rack:
		return
	J.plank(m, Vector3(0, 1.47, 0.03), Vector3(1.6, 1.06, 0.03), "wood", 20, {"arris": 0.01})
	for s: float in [-1.0, 1.0]:
		J.plank(m, Vector3(s * 0.82, 1.47, 0.12), Vector3(0.05, 1.08, 0.24), "wood_dark", 21 + int(s), {"arris": 0.014})
	for h: float in [1.265, 1.685]:
		J.plank(m, Vector3(0, h, 0.12), Vector3(1.6, 0.03, 0.22), "wood_dark", 24, {"arris": 0.008})
		J.plank(m, Vector3(0, h + 0.07, 0.225), Vector3(1.6, 0.025, 0.018), "wood_dark", 26)
	J.plank(m, Vector3(0, 2.03, 0.14), Vector3(1.78, 0.09, 0.32), "wood_dark", 27, {"arris": 0.024})


## A dressing table with a round glass on it.
func _dresser() -> void:
	J.stamp(tm, "manor/dresser", Transform3D.IDENTITY, 3, func(m: TownMesh) -> void:
		J.plank(m, Vector3(0, 0.76, 0.27), Vector3(1.2, 0.05, 0.5), "wood", 3, {"arris": 0.016})
		J.plank(m, Vector3(0, 0.66, 0.27), Vector3(1.1, 0.16, 0.42), "wood_dark", 4, {"arris": 0.01})
		for s: float in [-1.0, 1.0]:
			J.plank(m, Vector3(s * 0.28, 0.66, 0.485), Vector3(0.5, 0.12, 0.022), "wood", 5 + int(s), {"arris": 0.01})
			J.turned_flat(m, Vector3(s * 0.28, 0.66, 0.5), 0.016, 0.03, "brass")
			for z: float in [0.09, 0.45]:
				J.turned(m, Vector3(s * 0.52, 0, z), [Vector2(0.018, 0), Vector2(0.034, 0.05), Vector2(0.022, 0.14), Vector2(0.036, 0.34), Vector2(0.03, 0.6)], 9, "wood_dark")
			J.beam(m, Vector3(s * 0.25, 0.78, 0.1), Vector3(s * 0.25, 1.3, 0.1), 0.035, 0.035, "wood_dark", 9 + int(s))
		J.turned_flat(m, Vector3(0, 1.22, 0.09), 0.29, 0.035, "brass")
		J.turned_flat(m, Vector3(0, 1.22, 0.1), 0.255, 0.035, "steel"))
	W.candle(tm, Vector3(-0.45, 0.785, 0.3), 0.15)
	W.bottle(tm, Vector3(0.4, 0.785, 0.24), "glass_violet" if TownMats.SURFACES.has("glass_violet") else "glass_green", 0.7)
	W.jar(tm, Vector3(0.24, 0.785, 0.34), "clay", 0.45)
	F.stool(tm, Vector3(0, 0, 0.85))
	tm.add_shape(TownMesh.box_shape(Vector3(1.2, 0.8, 0.5)), Transform3D(Basis(), Vector3(0, 0.4, 0.27)), "wood")


## Where one hangs one's cloak on coming home.
func _coats() -> void:
	J.plank(tm, Vector3(0, 1.72, 0.03), Vector3(1.4, 0.13, 0.04), "wood_dark", 3, {"arris": 0.014})
	for k in 4:
		tm.tube([Vector3((k - 1.5) * 0.36, 1.71, 0.04), Vector3((k - 1.5) * 0.36, 1.72, 0.1), Vector3((k - 1.5) * 0.36, 1.76, 0.12)], [0.014, 0.012, 0.016], "brass", 6)
	W.cloak_on_peg(tm, Vector3(-0.54, 1.72, 0.08), 0.0, "cloth_deep_wine")
	W.cloak_on_peg(tm, Vector3(0.18, 1.72, 0.08), 0.0, "cloth_deep_moss")
	W.hat_on_peg(tm, Vector3(-0.18, 1.72, 0.08), 0.0)
	W.boots(tm, Vector3(0.45, 0, 0.3), 10.0)
	F.bench(tm, Vector3(-0.25, 0, 0.32), 0.0, 0.9)


func _ladder() -> void:
	for s: float in [-1.0, 1.0]:
		J.beam(tm, Vector3(0.45 + s * 0.2, 0, 1.0), Vector3(0.45 + s * 0.2, 2.3, 0.42), 0.05, 0.07, "wood", 3 + int(s), {"arris": 0.01})
	for k in 7:
		var u := (k + 0.7) / 7.6
		J.beam(tm, Vector3(0.24, 2.3 * u, lerpf(1.0, 0.42, u)), Vector3(0.66, 2.3 * u, lerpf(1.0, 0.42, u)), 0.035, 0.035, "wood_dark", 6 + k)


## The bed in an alcove of its own: panelled wings, a carved beam across, curtains caught up at both sides.
func _alcove() -> void:
	const HALF := 1.62
	const DEEP := 2.35
	var h := minf(top - 0.3, 2.72)
	J.stamp(tm, "manor/alcove/%.2f" % h, Transform3D.IDENTITY, 0, func(m: TownMesh) -> void:
		for s: float in [-1.0, 1.0]:
			for k in 5:
				J.plank(m, Vector3(s * HALF, h * 0.5, 0.24 + k * 0.46), Vector3(0.05, h, 0.45), "wood", 3 + k + int(s) * 5, {"arris": 0.01})
			for hy: float in [0.12, 1.05, h - 0.12]:
				for f: float in [-1.0, 1.0]:
					J.plank(m, Vector3(s * HALF + f * 0.035, hy, DEEP * 0.5), Vector3(0.03, 0.11, DEEP), "wood_dark", 9 + int(hy * 3), {"arris": 0.01})
			J.plank(m, Vector3(s * HALF, h * 0.5, DEEP), Vector3(0.17, h, 0.17), "wood_dark", 14 + int(s), {"arris": 0.024})
			J.turned(m, Vector3(s * HALF, h + 0.1, DEEP), [Vector2(0.05, 0), Vector2(0.08, 0.04), Vector2(0.03, 0.1), Vector2(0.05, 0.15), Vector2(0, 0.2)], 10, "brass")
			# the beam rises to the middle
			J.beam(m, Vector3(s * HALF, h - 0.12, DEEP), Vector3(0, h + 0.06, DEEP), 0.12, 0.3, "wood_dark", 16 + int(s), {"arris": 0.024})
			J.beam(m, Vector3(s * (HALF - 0.05), h - 0.62, DEEP), Vector3(s * (HALF - 0.62), h - 0.12, DEEP), 0.09, 0.13, "wood_dark", 18 + int(s), {"arris": 0.02})
			# curtains, gathered in to a cord at hip height
			for face: float in [1.0, -1.0]:
				J.sheet(m, 26, 9, "cloth_deep_slate", Vector3(0, 0, face), Vector2(1.0, 2.3), func(u: float, v: float) -> Vector3:
					var tie := exp(-pow((v - 0.6) * 3.6, 2.0))
					var wide := lerpf(1.05, 0.2, tie) * lerpf(1.0, 0.62, smoothstep(0.62, 1.0, v))
					return Vector3(s * (HALF - 0.12 - u * wide), h - 0.2 - v * (h - 0.27), DEEP - 0.15 + 0.045 * sin(u * TAU * 4.0) * lerpf(1.0, 0.45, tie) + face * 0.004))
			m.tube([Vector3(s * (HALF - 0.08), 1.12, DEEP - 0.06), Vector3(s * (HALF - 0.22), 1.05, DEEP - 0.03), Vector3(s * (HALF - 0.34), 1.1, DEEP - 0.1)], [0.017, 0.02, 0.017], "rope", 6)
		# a star over the head, and the panelling behind it
		for k in 6:
			J.plank(m, Vector3((k - 2.5) * 0.53, 0.98, 0.025), Vector3(0.52, 1.9, 0.03), "wood_dark", 24 + k, {"arris": 0.014})
		m.push_at(Vector3(0, 1.62, 0.0))
		for k in 8:
			var d := Vector2.from_angle(TAU * k / 8.0 + PI / 2)
			Art.leaf(m, d * 0.03, d, 0.26 if k % 2 == 0 else 0.15, 0.07, "brass", 0.05)
		m.pop())
	for s: float in [-1.0, 1.0]:
		tm.add_shape(TownMesh.box_shape(Vector3(0.12, h, DEEP + 0.1)), Transform3D(Basis(), Vector3(s * HALF, h * 0.5, DEEP * 0.5)), "wood")
		# a small table at either side of the head
		J.turned(tm, Vector3(s * 1.2, 0, 0.36), [Vector2(0, 0), Vector2(0.17, 0), Vector2(0.17, 0.03), Vector2(0.04, 0.07), Vector2(0.035, 0.3), Vector2(0.05, 0.42), Vector2(0.03, 0.52), Vector2(0.24, 0.54), Vector2(0.25, 0.57), Vector2(0, 0.575)], 18, "wood")
	W.candle(tm, Vector3(-1.2, 0.575, 0.36), 0.18)
	W.book_stack(tm, Vector3(1.2, 0.575, 0.36), r, 3)
	F.bed(tm, Vector3(0, 0, 1.15), 0.0, "rug_blue", true)
	house.lights.append([tm.xf * Vector3(0, 1.9, 1.7), Color(1.0, 0.7, 0.42), 0.55, 3.2])


func _flower_steps(k: int) -> void:
	for s in 2:
		J.plank(tm, Vector3(0, 0.36 + s * 0.36, 0.56 - s * 0.32), Vector3(1.8, 0.045, 0.32), "wood", 3 + s, {"arris": 0.012})
		for e: float in [-0.8, 0.8]:
			J.plank(tm, Vector3(e, 0.17 + s * 0.18, 0.56 - s * 0.32), Vector3(0.05, 0.34 + s * 0.36, 0.26), "wood_dark", 6 + s)
		for i in 3 + s:
			var x := (i - (2 + s) * 0.5) * 0.52
			tm.pot(["planter", "bowl", "planter"][(i + k) % 3], Vector3(x, 0.385 + s * 0.36, 0.56 - s * 0.32), 40 + k * 7 + i + s * 3, 1.0, {"size": 0.19 + 0.02 * ((i + k) % 3), "plant": ["flowers", "pot", "flowers"][(i + s + k) % 3], "moss": 0.0, "collide": false}, i)
	tm.add_shape(TownMesh.box_shape(Vector3(1.8, 0.75, 0.62)), Transform3D(Basis(), Vector3(0, 0.37, 0.4)), "wood")


func _potting_bench() -> void:
	F.table(tm, Vector3(0, 0, 0.5), 0.0, Vector2(1.75, 0.75))
	tm.pot("planter", Vector3(-0.6, 0.79, 0.45), 77, 1.0, {"size": 0.22, "plant": "flowers", "moss": 0.0, "collide": false})
	tm.pot("jug", Vector3(0.65, 0.79, 0.35), 78, 1.0, {"size": 0.3, "moss": 0.0, "collide": false})
	tm.blob(Vector3(0.05, 0.8, 0.5), Vector3(0.26, 0.07, 0.18), "earth", 12, 6)
	W.basket(tm, Vector3(0.35, 0.79, 0.62), "herbs", r, 0.8)
	W.bucket(tm, Vector3(1.15, 0, 0.45))


## Laths against the wall and something that has climbed them.
static func trellis(tm: TownMesh, k: int) -> void:
	J.stamp(tm, "manor/trellis/%d" % (k % 2), Transform3D.IDENTITY, k, func(m: TownMesh) -> void:
		for i in 4:
			J.plank(m, Vector3((i - 1.5) * 0.42, 1.95, 0.03), Vector3(0.035, 1.75, 0.02), "wood", 3 + i)
		for i in 5:
			J.plank(m, Vector3(0, 1.2 + i * 0.38, 0.045), Vector3(1.45, 0.035, 0.018), "wood", 8 + i)
		for i in 3:
			var x := (i - 1) * 0.45
			var stem := []
			for j in 12:
				stem.append(Vector2(x + 0.17 * sin(j * 0.9 + i * 2.0 + k), 1.03 + j * 0.155))
			Art.stroke(m, stem, Vector3(0.014, 0.011, 0.004), "paint_green", 0.066)
			for j in range(1, 12):
				for s: float in [-1.0, 1.0]:
					Art.leaf(m, stem[j], Vector2(s, 0.45 + 0.4 * sin(j * 2.3)).normalized(), 0.23 + 0.04 * sin(j * 1.7), 0.12, "paint_green", 0.07 + 0.012 * (j % 3))
				if (j + i + k) % 4 == 0:
					for q in 5:
						Art.leaf(m, (stem[j] as Vector2) + Vector2(0.05, 0.04), Vector2.from_angle(TAU * q / 5.0), 0.075, 0.05, "paint_cream" if k % 2 else "paint_red", 0.092))


func _feast(length: float) -> void:
	var n := roundi(length / 0.62)
	for k in n:
		var x := (k - (n - 1) * 0.5) * length / n
		for s: float in [-1.0, 1.0]:
			if (k * 3 + int(s)) % 5 == 0:
				W.tankard(tm, Vector3(x, 0, s * 0.36), r.randf() * 360.0)
			else:
				W.plate(tm, Vector3(x, 0, s * 0.38), ["bread", "", "stew"][(k + int(s) + 1) % 3], r)
				W.goblet(tm, Vector3(x + 0.2, 0, s * 0.27))
		match k % 4:
			0: W.candle(tm, Vector3(x, 0.012, 0), 0.24)
			1: W.round_loaf(tm, Vector3(x, 0.012, 0.03))
			2: W.vase_flowers(tm, Vector3(x, 0.012, 0), r)
			3: W.ham_leg(tm, Vector3(x, 0.03, 0), 30.0)


## The middle of the armor room: a post with the house's shields on it, spears round its foot, a banner over all.
func _arms_tree() -> void:
	J.turned(tm, Vector3.ZERO, [Vector2(0, 0), Vector2(0.62, 0), Vector2(0.64, 0.06), Vector2(0.6, 0.13), Vector2(0.48, 0.15), Vector2(0.46, 0.27), Vector2(0.4, 0.3), Vector2(0.12, 0.33), Vector2(0.09, 0.5), Vector2(0.075, 1.6), Vector2(0.11, 1.66), Vector2(0.06, 1.75), Vector2(0.05, 2.25), Vector2(0.08, 2.3), Vector2(0, 2.38)], 20, "wood_dark")
	for k in 4:
		tm.push(Transform3D(Basis(Vector3.UP, TAU * k / 4.0 + PI / 4), Vector3.ZERO))
		W.heater_shield(tm, Vector3(0, 1.34, 0.13), 0.0, ["blue", "red", "gold", "green"][k], 1.05)
		J.beam(tm, Vector3(0.2, 0.3, 0.3), Vector3(0.05, 2.1, 0.08), 0.028, 0.028, "wood", 5 + k)
		tm.lathe(Vector3(0.05, 2.08, 0.08), [Vector2(0.016, 0), Vector2(0.034, 0.05), Vector2(0.0, 0.24)], 6, "steel")
		tm.pop()
	W.helmet(tm, Vector3(0, 2.34, 0), 20.0, "steel", "cloth_red")
	tm.add_shape(TownMesh.cyl_shape(0.5, 2.3), Transform3D(Basis(), Vector3(0, 1.15, 0)), "wood")


## The middle of the gallery: a great crystal on a pedestal inside three brass hoops.
func _heart_of_the_gallery() -> void:
	Trade.pedestal(tm, Vector3.ZERO)
	W.crystal_cluster(tm, Vector3(0, 1.0, 0), r, 2.1, "crystal")
	for k in 3:
		tm.push(Transform3D(Basis.from_euler(Vector3([0.5, -0.7, 1.45][k], k * 1.1, 0)), Vector3(0, 1.36, 0)))
		tm.lathe(Vector3.ZERO, [Vector2(0.50 + k * 0.035, -0.012), Vector2(0.525 + k * 0.035, -0.012), Vector2(0.525 + k * 0.035, 0.012), Vector2(0.50 + k * 0.035, 0.012), Vector2(0.50 + k * 0.035, -0.012)], 36, "brass")
		tm.pop()
	house.lights.append([tm.xf * Vector3(0, 1.5, 0), Color(0.7, 0.75, 1.0), 0.8, 3.6])


# ---------------------------------------------------------------- what things are shown on

## A turned stand with shoulders and a padded chest, so that it is somebody even when it is bare.
func stand() -> void:
	draw_stand(tm)


## The same, wherever it is wanted (show_pick.gd).
static func draw_stand(tm: TownMesh) -> void:
	J.stamp(tm, "manor/stand", Transform3D.IDENTITY, 0, func(m: TownMesh) -> void:
		J.turned(m, Vector3.ZERO, [Vector2(0, 0), Vector2(0.36, 0), Vector2(0.37, 0.05), Vector2(0.32, 0.08), Vector2(0.3, 0.12), Vector2(0.11, 0.14), Vector2(0.045, 0.18), Vector2(0.034, 0.5), Vector2(0.034, 0.95)], 18, "wood_dark")
		J.turned(m, Vector3(0, 0.93, 0), [Vector2(0, 0), Vector2(0.075, 0.01), Vector2(0.085, 0.1), Vector2(0.1, 0.3), Vector2(0.105, 0.4), Vector2(0.07, 0.48), Vector2(0.035, 0.52), Vector2(0.032, 0.6)], 14, "cloth_deep_brown")
		J.turned(m, Vector3(0, 1.52, 0), [Vector2(0.034, 0), Vector2(0.05, 0.03), Vector2(0.075, 0.1), Vector2(0.078, 0.17), Vector2(0.05, 0.24), Vector2(0, 0.26)], 14, "wood")
		J.beam(m, Vector3(-0.19, 1.36, 0), Vector3(0.19, 1.36, 0), 0.055, 0.055, "wood_dark", 3, {"arris": 0.014})
		J.plank(m, Vector3(0, 0.065, 0.36), Vector3(0.2, 0.055, 0.012), "brass", 4))
	tm.add_shape(TownMesh.cyl_shape(0.3, 1.8), Transform3D(Basis(), Vector3(0, 0.9, 0)), "wood")


## A felt-backed board on the wall with two pegs; a loose one stands on feet.
func board(i: int, loose := false) -> void:
	draw_board(tm, i, loose)


## The same, wherever it is wanted (show_pick.gd).
static func draw_board(tm: TownMesh, i: int, loose := false) -> void:
	J.stamp(tm, "manor/board/%d" % (i % 2), Transform3D.IDENTITY, i, func(m: TownMesh) -> void:
		m.box(Vector3(0, 1.62, 0.05), Vector3(1.08, 1.9, 0.05), "felt_sand" if i % 2 else "felt_sage", Vector3.ZERO, false)
		for s: float in [-1.0, 1.0]:
			J.plank(m, Vector3(s * 0.55, 1.62, 0.06), Vector3(0.075, 2.02, 0.085), "wood_dark", 3 + int(s), {"arris": 0.014})
			J.plank(m, Vector3(0, 1.62 + s * 0.97, 0.062), Vector3(1.22, 0.09, 0.1), "wood_dark", 6 + int(s), {"arris": 0.018})
			J.turned_flat(m, Vector3(s * 0.12, 1.66, 0.08), 0.016, 0.06, "brass")
			for q: float in [-1.0, 1.0]:
				J.turned_flat(m, Vector3(s * 0.55, 1.62 + q * 0.97, 0.11), 0.026, 0.016, "brass"))
	if loose:
		J.plank(tm, Vector3(0, 1.62, 0.015), Vector3(1.1, 1.95, 0.02), "wood", 9)
		for s: float in [-1.0, 1.0]:
			J.beam(tm, Vector3(s * 0.55, 0.05, 0.05), Vector3(s * 0.55, 0.7, 0.05), 0.08, 0.08, "wood_dark", 10 + int(s))
			J.beam(tm, Vector3(s * 0.55, 0.05, -0.32), Vector3(s * 0.55, 0.05, 0.42), 0.09, 0.09, "wood_dark", 12 + int(s))
		tm.add_shape(TownMesh.box_shape(Vector3(1.2, 2.5, 0.16)), Transform3D(Basis(), Vector3(0, 1.3, 0.05)), "wood")


## Three makes of plinth in turns: cut stone, a turned column, a chest-high box under a cloth. All 1.02 m.
func plinth(i: int) -> void:
	draw_plinth(tm, i)


## The same, wherever it is wanted (show_pick.gd).
static func draw_plinth(tm: TownMesh, i: int) -> void:
	J.stamp(tm, "manor/plinth/%d" % (i % 3), Transform3D.IDENTITY, 0, func(m: TownMesh) -> void:
		match i % 3:
			0:
				m.hewn(Vector3(0, 0.07, 0), Vector3(0.62, 0.14, 0.62), "minster_step", Vector3.ZERO, false)
				m.hewn(Vector3(0, 0.52, 0), Vector3(0.44, 0.78, 0.44), "minster_in", Vector3.ZERO, false)
				m.hewn(Vector3(0, 0.95, 0), Vector3(0.58, 0.1, 0.58), "minster_step", Vector3.ZERO, false)
			1:
				J.turned(m, Vector3.ZERO, [Vector2(0, 0), Vector2(0.33, 0), Vector2(0.34, 0.07), Vector2(0.27, 0.11), Vector2(0.24, 0.17), Vector2(0.18, 0.21), Vector2(0.16, 0.5), Vector2(0.18, 0.78), Vector2(0.25, 0.85), Vector2(0.31, 0.92), Vector2(0.31, 0.99), Vector2(0, 1.0)], 22, "wood_dark")
			2:
				m.box(Vector3(0, 0.5, 0), Vector3(0.42, 0.98, 0.42), "wood_dark", Vector3.ZERO, false)
				J.cloth(m, 24, 7, "cloth_deep_wine", 5, Vector2(2.2, 0.8), func(u: float, v: float) -> Vector3:
					var a := u * TAU
					var q := 1.0 / maxf(absf(cos(a)), absf(sin(a)))
					var out := 0.232 * minf(q, 1.28) * (1.0 + v * (0.10 + 0.07 * sin(a * 8.0)))
					return Vector3(-cos(a) * out, 1.0 - v * (0.62 + 0.1 * absf(sin(a * 2.0))), sin(a) * out), "b")
				m.box(Vector3(0, 0.995, 0), Vector3(0.462, 0.012, 0.462), "cloth_deep_brown", Vector3.ZERO, false)
		J.cushion(m, Vector3(0, 1.0, 0), Vector3(0.4, 0.05, 0.4), "cloth_gold", 4, 0.3, 12, 6))
	tm.add_shape(TownMesh.box_shape(Vector3(0.6, 1.0, 0.6)), Transform3D(Basis(), Vector3(0, 0.5, 0)), "stone")


## A board that waits for its head, a little smaller than the one it will get.
func _bare_shield() -> void:
	tm.push(Transform3D(Basis.from_scale(Vector3(1.4, 1.4, 1.0)), Vector3(0, 2.02, 0.0)))
	J.stamp(tm, "manor/bare_shield", Transform3D.IDENTITY, 0, func(m: TownMesh) -> void:
		for layer: Array in [[1.0, 0.012, 0.024, "wood_dark"], [0.84, 0.02, 0.034, "wood"]]:
			var line := PackedVector2Array()
			for e: float in [1.0, -1.0]:
				for k in 9:
					var u := k / 8.0 if e > 0.0 else 1.0 - k / 8.0      # 0 the top, 1 the point
					line.append(Vector2(e * 0.27 * sqrt(maxf(0.0, 1.0 - pow(u, 2.6))), 0.32 - 0.74 * u) * float(layer[0]))
			m.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3.ZERO))
			J.slab(m, line, layer[1], layer[2], layer[3], 5)
			m.pop()
		J.plank(m, Vector3(0, -0.2, 0.038), Vector3(0.18, 0.05, 0.008), "brass", 3))
	tm.pop()
