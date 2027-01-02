@tool
extends RefCounted
## The rooms over the shops and homes of the town: walls, floor, the next stair
## up, and furniture that says who lives there. One room (or a few) for every
## storey the outside shows. Everything goes into TownBuilding.upper, a mesh
## only drawn from near by. Also the kitchens of the homes that sleep upstairs
## (parlour()).
##
## Things are placed by asking for a free stretch of wall (wall()) or of floor
## (middle()): both keep off windows, stairs, their landings and what already
## stands there, and leave room to walk in front of it. What does not fit is
## left out, so a small house simply has less in it.
##
## Who may be up there, and what they say to visitors: householders.gd. It finds
## the markers this leaves: OwnerBed, OwnerSpot (beside the bed), Upstairs.

const W := preload("res://scripts/outpost/town/town_wares.gd")
const J := preload("res://scripts/outpost/town/joinery.gd")
const F := preload("res://scripts/outpost/town/town_furniture.gd")
const Trade := preload("res://scripts/outpost/town/trade_furniture.gd")
const Pieces := preload("res://scripts/outpost/town/room_pieces.gd")
const Fittings := preload("res://scripts/outpost/town/room_fittings.gd")
const Tower := preload("res://scripts/outpost/town/tower_things.gd")
const Rails := preload("res://scripts/outpost/town/rails.gd")
const Stairs := preload("res://scripts/outpost/town/town_stairs.gd")
const Things := preload("res://scripts/outpost/town/upper_things.gd")
const Char := preload("res://scripts/outpost/town/town_character.gd")
const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const LAMP_RANGE := 14.0      # lamps upstairs burn for whoever is in the house
const WARM := Color(1.0, 0.72, 0.42)

var b                       # the TownBuilding
var tm: TownMesh
var f := 1                  # which floor
var y := 0.0                # its height
var high := 3.0             # and how far up the ceiling is
var area: Rect2             # the room, wall to wall
var rng := RandomNumberGenerator.new()
var solid: Array[Rect2] = []      # what stands on the floor
var soft: Array[Rect2] = []       # what must stay clear to walk
var hung := {}              # wall -> [[from, to]...]
var tall := {}              # wall -> [[from, to]...] of what reaches higher than a hanging
var windows := {}           # wall -> [u...]
var tower := Vector3.ZERO   # a turret in the corner: x, z, radius


static func build(b_) -> void:
	var down: TownMesh = b_.tm
	b_.upper.set_meta("trade", down.get_meta("trade", ""))
	for k in range(1, int(b_.floors)):
		b_.tm = b_.upper
		var u = new()
		u._start(b_, k)
		if b_.spec.get("round", false):
			u._round_shell()
			await u._tower_room()
		else:
			await u._shell()
			await u._furnish()
		await Pace.rest("house: upstairs")
	b_.tm = down


func _start(b_, k: int) -> void:
	b = b_
	tm = b.tm
	f = k
	y = b.floor_y(k)
	high = b.hu if k > 0 else b.h1 - b.FLOOR_TOP
	rng.seed = int(b.spec.get("seed", hash(b.spec.name))) * 13 + 5 + k
	var hw: float = b.hw + b.jetty * k - b.T
	var hd: float = b.hd + b.jetty * k - b.T
	area = Rect2(-hw, -hd, hw * 2.0, hd * 2.0)
	if b._turret_at.z > 0.0:
		tower = Vector3(b._turret_at.x, b._turret_at.y, b._turret_at.z + 0.08)
	for e: Array in b.window_spots:
		var p: Vector3 = e[0]
		var n: Vector3 = e[1]
		if p.y < y or p.y > y + high:
			continue
		var side: String = "back" if n.z < -0.7 else ("front" if n.z > 0.7 else ("left" if n.x < 0.0 else "right"))
		windows[side] = windows.get(side, []) + [p.x if side in ["back", "front"] else p.z]
	if k > 0 and not b.spec.get("round", false):
		var up: Dictionary = b.flights[k - 1]
		solid.append((up.hole as Rect2).grow(0.06))
		soft.append(Stairs.head(b, up))
		var hole: Rect2 = up.hole      # and the way on from there, along the front of the stairwell
		soft.append(Rect2(hole.position.x - 1.3, hole.end.y, hole.size.x + 2.6, 1.0))
		if up.form == "corner" and b.jetty > 0.2:      # the ledge behind the stairwell
			solid.append(Rect2(up.hole.position.x, area.position.y, up.hole.size.x, 0.6))


# ---------------------------------------------------------------- walls and stairs

func _shell() -> void:
	Fittings.walls(b, y, high, area.size.x * 0.5, area.size.y * 0.5, false)
	await Pace.rest("house: room walls")
	if f < b.floors - 1:
		Fittings.ceiling(b, y + high, area.size.x * 0.5, area.size.y * 0.5, b.flights[f].hole)
		Stairs.build(b, b.flights[f])
		var r := Stairs.rect(b, b.flights[f])
		solid.append(Rect2(r.x0, r.z0, r.x1 - r.x0, r.z1 - r.z0))
		soft.append(Stairs.foot(b, b.flights[f]))
	else:
		_under_the_roof()
	for e: Array in b._railings.get(f, []):
		if b.spec.get("kind", "") == "inn":
			Fittings.railing(tm, e[0], e[1])
		else:
			var trade: String = b.spec.get("trade_look", "")
			Rails.build(tm, e[0], e[1], "baker" if trade == "" and b.spec.get("kind", "") == "bakery" else trade, absi(hash(String(b.spec.name))) % 97)
	var up: Dictionary = b.flights[f - 1]
	var shelf := Rect2()
	if b.jetty > 0.2 and f == 1:
		_ledge(up.hole)
		shelf = Rect2(up.hole.position.x - 0.03, area.position.y, up.hole.size.x + 0.06, up.hole.position.y - area.position.y)
	if f == 2 and b.spec.get("kind", "") == "inn":      # where _inn_top will put its partitions
		for k in [1, 2]:
			b.wall_ends.append(Vector3(area.position.x + k * area.size.x / 3.0, y + high * 0.5, area.end.y))
	_windows(shelf)
	await Pace.rest("house: windows inside")


## The top room is open to the roof boards: its walls go on up into the gables.
## Where the roof has windows of its own (the inn) there are boards overhead.
func _under_the_roof() -> void:
	if b.spec.get("kind", "") == "inn":
		tm.box(Vector3(0, y + high + 0.012, 0), Vector3(area.size.x, 0.02, area.size.y), "wood_dark", Vector3.ZERO, false)
		Fittings.ceiling(b, y + high, area.size.x * 0.5, area.size.y * 0.5, Rect2())
		return
	if not (b.spec.get("roof_form", "gable") == "gable") or not b.markers.has("_ridge"):
		return
	var bend: Vector3 = b.markers._sag      # sag, lean, and 1 when the ridge runs front to back
	var turned := bend.z > 0.5
	var wide: float = (area.size.y if turned else area.size.x) * 0.5
	var deep: float = b.top_hw if turned else b.top_hd
	var ridge: float = (b.markers._ridge as Vector3).y
	var base: float = b.top_y + float(b.markers._dip)
	var pitch: float = (ridge - base) / deep
	var wash := Fittings.wash(b)
	if wash == "":
		return
	tm.push_at(Vector3.ZERO, 90.0 if turned else 0.0)
	for sx: float in [-1.0, 1.0]:
		var sway := maxf(sx * ridge * sin(deg_to_rad(bend.y)) - 0.045, 0.0)      # the gable of a leaning roof leans in
		var x := sx * (wide - Fittings.LINING - sway)
		var lift := x * tan(deg_to_rad(bend.y)) - 0.12
		var n := Vector3(-sx, 0, 0)
		for sz: float in [-1.0, 1.0]:
			var last := Vector3.INF
			for k in 6:
				var s := lerpf(0.75 / (deep + 0.6), 1.0, k / 5.0)
				var p := Vector3(x, maxf(lerpf(base - 0.6 * pitch, ridge, s * s * 0.35 + s * 0.65) + lift, b.top_y), sz * (deep + 0.6) * (1.0 - s))
				if last != Vector3.INF:
					tm.quad(Vector3(x, b.top_y - 0.02, last.z), Vector3(x, b.top_y - 0.02, p.z), p, last, wash, [], [n, n, n, n])
				last = p
	tm.pop()


## Behind the stairwell the jetty leaves a strip nobody can reach: boxed in as high as the
## windowsills, its top the sill of the windows over it, with things on it between them.
func _ledge(hole: Rect2) -> void:
	var z0 := area.position.y
	var deep := hole.position.y - z0
	if deep < 0.15:
		return
	var h := 0.945      # its top level with a sill, and up to the rail of a panelled wall
	var n := roundi(hole.size.x / 0.24)
	for k in n:
		J.plank(tm, Vector3(hole.position.x + (k + 0.5) * hole.size.x / n, y - 0.06 + h * 0.5, hole.position.y - 0.014), Vector3(hole.size.x / n - 0.004, h + 0.12, 0.026), "wood", 300 + k, {"arris": 0.006, "parts": 2})
	J.plank(tm, Vector3(hole.get_center().x, y + h + 0.02, z0 + deep * 0.5 + 0.015), Vector3(hole.size.x + 0.06, 0.045, deep + 0.05), "wood_dark", 320, {"arris": 0.014})
	for sx: float in [hole.position.x, hole.end.x]:
		J.plank(tm, Vector3(sx, y + h * 0.5, z0 + deep * 0.5), Vector3(0.05, h, deep), "wood_dark", 321 + int(sx))
	tm.add_shape(TownMesh.box_shape(Vector3(hole.size.x + 0.06, h + 1.0, deep)), Transform3D(Basis(), Vector3(hole.get_center().x, y + h * 0.5 + 0.5, z0 + deep * 0.5)), "wood")
	var x := hole.position.x + 0.35
	while x < hole.end.x - 0.25:
		var clear := true
		for wx: float in windows.get("back", []):
			if absf(x - wx) < 0.97:      # its curtains, and what stands on its sill
				x = wx + 0.98
				clear = false
				break
		if not clear:
			continue
		var at := Vector3(x, y + h + 0.043, z0 + deep * 0.55)
		match rng.randi() % 5:
			0: W.jar(tm, at, ["clay", "stone_warm"][rng.randi() % 2], rng.randf_range(0.8, 1.2))
			1: W.book_stack(tm, at, rng, 3)
			2: W.candle(tm, at, 0.15)
			3: W.basket(tm, at, ["yarn", "apples", "scrolls"][rng.randi() % 3], rng, 0.8)
		x += rng.randf_range(0.55, 0.9)


## Fittings.windows draws b.inner_windows: lent this floor's for a moment.
func _windows(shelf: Rect2) -> void:
	var kept: Array = b.inner_windows
	b.inner_windows = b.upper_windows.get(f, [])
	Fittings.windows(b, shelf)
	b.inner_windows = kept


# ---------------------------------------------------------------- where things may go

## A place along a wall in the wall's own frame: origin at the skirting, +Z into the room.
func frame(side: String, u: float, h := 0.0) -> Transform3D:
	match side:
		"back": return Transform3D(Basis(), Vector3(u, y + h, area.position.y))
		"front": return Transform3D(Basis(Vector3.UP, PI), Vector3(u, y + h, area.end.y))
		"left": return Transform3D(Basis(Vector3.UP, PI / 2), Vector3(area.position.x, y + h, u))
	return Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(area.end.x, y + h, u))


func _on_wall(side: String, u: float, half: float, near: float, far: float) -> Rect2:
	match side:
		"back": return Rect2(u - half, area.position.y + near, half * 2.0, far - near)
		"front": return Rect2(u - half, area.end.y - far, half * 2.0, far - near)
		"left": return Rect2(area.position.x + near, u - half, far - near, half * 2.0)
	return Rect2(area.end.x - far, u - half, far - near, half * 2.0)


func _span(side: String) -> Vector2:
	return Vector2(area.position.x, area.end.x) if side in ["back", "front"] else Vector2(area.position.y, area.end.y)


func _hits(r: Rect2, list: Array[Rect2]) -> bool:
	for q in list:
		if r.intersects(q):
			return true
	return false


func _in_tower(r: Rect2) -> bool:
	if tower == Vector3.ZERO:
		return false
	var c := Vector2(tower.x, tower.y)
	return c.clamp(r.position, r.end).distance_to(c) < tower.z


func _shaded(side: String, u: float, half: float) -> bool:
	for w: float in windows.get(side, []):
		if absf(w - u) < half + 0.62:
			return true
	return false


## The first free stretch of wall for something `half` to each side and `deep`,
## with `walk` clear in front of it. o.sides: walls in order of liking; o.high: it
## would cover a window; o.at: "end" or "mid" to look from there first.
## Marks it taken and gives its frame, or null.
func wall(half: float, deep: float, o := {}) -> Variant:
	var walk: float = o.get("walk", 0.7)
	for side: String in o.get("sides", ["left", "right", "front", "back"]):
		var s := _span(side)
		var us := []
		var u := s.x + half + 0.05
		while u <= s.y - half - 0.05:
			us.append(u)
			u += 0.12
		match o.get("at", ""):
			"end": us.reverse()
			"mid":
				var m := (s.x + s.y) * 0.5
				us.sort_custom(func(p: float, q: float) -> bool: return absf(p - m) < absf(q - m))
		for v: float in us:
			var r := _on_wall(side, v, half, 0.0, deep)
			if o.get("high", false) and (_shaded(side, v, half) or _taken(hung, side, v, half)):
				continue
			if _hits(r, solid) or _hits(r, soft) or _in_tower(r):
				continue
			var front := _on_wall(side, v, half - 0.05, deep, deep + walk)
			if _hits(front, solid) or not area.encloses(front):
				continue
			solid.append(r)
			soft.append(front)
			if o.get("high", false):
				tall[side] = tall.get(side, []) + [[v - half, v + half]]
			return frame(side, v)
	return null


func _taken(list: Dictionary, side: String, u: float, half: float) -> bool:
	for e: Array in list.get(side, []):
		if u + half > e[0] and u - half < e[1]:
			return true
	return false


## Free wall at eye height, clear of windows and of what stands tall. Its frame at height h, or null.
func hang(half: float, h: float, o := {}) -> Variant:
	for side: String in o.get("sides", ["left", "right", "front", "back"]):
		var s := _span(side)
		var u := s.x + half + 0.2
		while u <= s.y - half - 0.2:
			var skip: bool = _shaded(side, u, half) or _taken(tall, side, u, half) or _taken(hung, side, u, half) or _in_tower(_on_wall(side, u, half, 0.0, 0.2))
			if not skip and f < b.floors - 1 or not skip and f == 0:      # the next stair goes up in front of it
				var fl: Dictionary = b.flights[f]
				if not b.spec.get("round", false):
					skip = _on_wall(side, u, half, 0.0, 0.3).intersects(_stair_box(fl))
			if not skip:
				hung[side] = hung.get(side, []) + [[u - half - 0.1, u + half + 0.1]]
				return frame(side, u, h)
			u += 0.15
	return null


func _stair_box(fl: Dictionary) -> Rect2:
	var r := Stairs.rect(b, fl)
	var box := Rect2(r.x0, r.z0, r.x1 - r.x0, r.z1 - r.z0)
	return box.merge(Stairs.foot(b, fl).grow_side(SIDE_BOTTOM, -0.9)) if fl.form == "corner" else box


## Free floor for something `size` big, as near to `near` as it goes, with room to walk round it.
func middle(size: Vector2, near: Vector2, walk := 0.62) -> Variant:
	var best := INF
	var at := Vector2.ZERO
	var x := area.position.x + size.x * 0.5
	while x <= area.end.x - size.x * 0.5:
		var z := area.position.y + size.y * 0.5
		while z <= area.end.y - size.y * 0.5:
			var r := Rect2(Vector2(x, z) - size * 0.5, size)
			var d := Vector2(x, z).distance_to(near)
			if d < best and not _hits(r.grow(walk), solid) and not _hits(r, soft) and not _in_tower(r.grow(walk)) and area.encloses(r.grow(walk * 0.9)):
				best = d
				at = Vector2(x, z)
			z += 0.15
		x += 0.15
	if best == INF:
		return null
	solid.append(Rect2(at - size * 0.5, size))
	return Vector3(at.x, y, at.y)


func _in(at: Variant, draw: Callable) -> bool:
	if at == null:
		return false
	tm.push(at)
	draw.call()
	tm.pop()
	return true


# ---------------------------------------------------------------- pieces most rooms have

const SILL := 0.27      # how far a windowsill reaches past the head of a bed against the wall

## Its head to the wall, beside the windows where there is room, or else drawn out
## clear of the sill (SILL). o.under: under the window in any case. The first one is the owner's.
func bed(blanket: String, wide := false, o := {}) -> bool:
	var half := 0.83 if wide else 0.58
	if o.has("curtains"):
		half += 0.06
		o["high"] = true
	o.merge({"sides": ["front", "right", "left"], "at": ["", "end"][rng.randi() % 2], "walk": 0.55})
	var at = null if o.get("under", false) else wall(half, 2.2, o.merged({"high": true}, true))
	if at == null and not o.has("curtains"):
		at = wall(half, 2.2 + SILL, o)
		if at != null:
			at = (at as Transform3D).translated_local(Vector3(0, 0, SILL))
	if at == null and o.has("curtains"):      # no wall is free of windows
		o.erase("curtains")
		o.erase("high")
		return bed(blanket, wide, o)
	if at == null and wide:
		return bed(blanket, false, o)
	if at == null:
		return false
	tm.push(at)
	F.bed(tm, Vector3(0, 0, 1.12), 0, blanket, wide)
	if o.has("curtains"):
		Things.bed_curtains(tm, 1.5 if wide else 1.0, o.curtains)
	tm.pop()
	if not b.markers.has("OwnerBed"):
		b.markers["OwnerBed"] = (at as Transform3D) * Vector3(0, 0, 1.1)
		b.markers["OwnerBedHead"] = (at as Transform3D) * Vector3(0, 0, 0.1)
		var beside: Vector3 = (at as Transform3D) * Vector3(half + 0.55, 0, 1.3)
		var other: Vector3 = (at as Transform3D) * Vector3(-half - 0.55, 0, 1.3)
		var c := area.get_center()
		b.markers["OwnerSpot"] = beside if Vector2(beside.x, beside.z).distance_to(c) < Vector2(other.x, other.z).distance_to(c) else other
	# a small table where a hand reaches from the pillow
	for sx: float in [1.0, -1.0]:
		var q := (at as Transform3D) * Vector3(sx * (half + 0.32), 0, 0.35)
		var r := Rect2(q.x - 0.28, q.z - 0.28, 0.56, 0.56)
		if area.encloses(r) and not _hits(r, solid) and not _in_tower(r):
			solid.append(r)
			tm.push(Transform3D((at as Transform3D).basis, q))
			F.stool(tm, Vector3.ZERO)
			W.candle(tm, Vector3(0.05, 0.5, -0.03), 0.14)
			tm.pop()
			break
	return true


func chest(glint := false) -> void:
	_in(wall(0.5, 0.62), func() -> void: F.chest(tm, Vector3(0, 0, 0.36), 0, glint))


func shelf(kind: String, width := 1.4) -> bool:
	return _in(wall(width * 0.5 + 0.03, 0.46, {"high": true}), func() -> void: F.shelf(tm, Vector3.ZERO, 0, width, kind, rng))


func wardrobe() -> void:
	_in(wall(0.62, 0.6, {"high": true, "at": "end"}), func() -> void: Things.wardrobe(tm, rng.randi()))


## A table against the wall under a window, a chair drawn up, `top` to put things on it (the table's frame, y 0 its top).
func desk(top: Callable, width := 1.3) -> bool:
	return _in(wall(width * 0.5, 0.75, {"at": "mid", "walk": 0.85}), func() -> void:
		F.table(tm, Vector3(0, 0, 0.42), 0, Vector2(width, 0.68))
		F.chair(tm, Vector3(0.05, 0, 1.12), 180 + rng.randf_range(-14, 14))
		tm.push_at(Vector3(0, 0.79, 0.42))
		top.call()
		tm.pop())


func pegs(cloths: Array) -> void:
	_in(hang(0.3 * cloths.size(), 1.75), func() -> void:
		J.plank(tm, Vector3(0, 0.02, 0.015), Vector3(0.6 * cloths.size(), 0.1, 0.03), "wood_dark", rng.randi() % 90)
		for k in cloths.size():
			var at := Vector3((k - (cloths.size() - 1) * 0.5) * 0.55, 0, 0.02)
			if cloths[k] == "hat":
				W.hat_on_peg(tm, at, 0, "leather")
			else:
				W.cloak_on_peg(tm, at, 0, cloths[k]))


func washstand() -> void:
	_in(wall(0.3, 0.55, {"walk": 0.6}), func() -> void:
		F.stool(tm, Vector3(0, 0, 0.3))
		tm.lathe(Vector3(0, 0.5, 0.3), [Vector2(0, 0), Vector2(0.08, 0), Vector2(0.17, 0.09), Vector2(0.18, 0.1), Vector2(0.15, 0.07), Vector2(0, 0.06)], 16, "clay")
		W.jar(tm, Vector3(-0.24, 0, 0.42), "clay", 1.2, false))


## Something loose against a wall: draw() in the wall's frame.
func corner(half: float, deep: float, draw: Callable, o := {}) -> bool:
	o.merge({"walk": 0.5})
	return _in(wall(half, deep, o), draw)


func picture(half: float, h: float, draw: Callable) -> bool:
	return _in(hang(half, h), draw)


func rug(mat: String, size := Vector2(2.4, 1.7)) -> void:
	var c := area.get_center()
	var hole: Rect2 = b.flights[f - 1].hole if f > 0 else Rect2()
	F.rug(tm, Vector3(c.x + 0.2, y, lerpf(hole.end.y if f > 0 and not b.spec.get("round", false) else c.y, area.end.y, 0.5)), size, mat, rng.randf_range(-7, 7))


## What the room is about, in the middle of it: draw() round the middle, on a rug.
func centre(size: Vector2, mat: String, draw: Callable) -> bool:
	var hole: Rect2 = b.flights[f - 1].hole
	var t = middle(size, Vector2(area.get_center().x + 0.3, lerpf(hole.end.y, area.end.y, 0.48)), 0.72)
	if t == null:
		if mat != "":
			rug(mat)
		return false
	if mat != "":
		F.rug(tm, t, size + Vector2(1.1, 0.9), mat, rng.randf_range(-6, 6))
	tm.push_at(t)
	draw.call()
	tm.pop()
	return true


## A small round table and somebody to share it with.
func tea(mat: String, top: Callable) -> void:
	centre(Vector2(2.0, 1.1), mat, func() -> void:
		F.table(tm, Vector3.ZERO, 0, Vector2(0.85, 0.85), true)
		F.chair(tm, Vector3(-0.78, 0, 0.08), 84)
		F.chair(tm, Vector3(0.76, 0, -0.12), -102)
		tm.push_at(Vector3(0, 0.79, 0))
		top.call()
		tm.pop())


## A folding screen between the bed and the rest of the room.
func screen(cloth: String) -> void:
	var by: Vector3 = b.markers.get("OwnerSpot", Vector3(area.get_center().x, y, area.get_center().y))
	var c := area.get_center()
	var near := Vector2(by.x, by.z).lerp(c, 0.35)
	var t = middle(Vector2(1.6, 0.4), near, 0.6)
	if t != null:
		tm.push_at(t, 0)
		Things.folding_screen(tm, cloth)
		tm.pop()


## A hide laid on the floor, following it.
func _hide(at: Vector3, yaw: float, mat: String, s: float) -> void:
	W._market().hide(tm, Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)) * Basis(Vector3.RIGHT, -PI / 2), at + Vector3(0, 0.006, 0)), s, mat, rng)


func lamp(at: Vector3, energy := 1.0, reach := 6.5) -> void:
	b.lights.append([at, WARM, energy, reach, LAMP_RANGE])


## One light for the room, hung from the beams where nobody hits it.
func room_light() -> void:
	var hole: Rect2 = b.flights[f - 1].hole if f > 0 else Rect2()
	var at := Vector3(area.get_center().x, y + high - 0.62, lerpf(hole.end.y, area.end.y, 0.5) if f > 0 else area.get_center().y)
	tm.tube([at + Vector3(0, 0.62, 0), at + Vector3(0, 0.12, 0)], [0.008, 0.008], "iron", 4)
	F.lantern(tm, at, "lantern", 0.8)
	lamp(at - Vector3(0, 0.25, 0), 1.3, maxf(area.size.x, area.size.y) * 0.95)


# ---------------------------------------------------------------- who lives here

func _furnish() -> void:
	var kind: String = b.spec.get("kind", "home")
	if kind == "inn":
		if f == 2:
			_inn_top()
		return
	b.markers["Upstairs"] = Stairs.path(b, b.flights[0])[-1]
	room_light()
	var look: String = b.spec.get("trade_look", "")
	if look == "" and kind == "bakery":
		look = "baker"
	if has_method("_up_" + look):
		await call("_up_" + look)
	elif kind == "home" or kind == "shop":
		_up_anybody()
	else:
		_up_anybody()
	await Pace.rest("house: upstairs")


func _up_anybody() -> void:
	bed(["rug_red", "rug_blue", "rug_green"][rng.randi() % 3])
	tea("rug_green", func() -> void:
		W.tankard(tm, Vector3(-0.2, 0, 0.05), 40, "clay")
		W.tankard(tm, Vector3(0.2, 0, -0.08), 200, "clay")
		W.candle(tm, Vector3(0.02, 0, -0.2), 0.16))
	desk(func() -> void:
		W.open_book(tm, Vector3(-0.1, 0, 0), 8, 0.9, "book_green")
		W.candle(tm, Vector3(0.45, 0, -0.1), 0.18))
	wardrobe()
	chest()
	pegs(["cloth_blue", "hat"])
	washstand()


## Asleep by eight, up at three: a deep bed, tomorrow's flour where it stays dry.
func _up_baker() -> void:
	bed("rug_red", true, {"curtains": "cloth_cream"})
	tea("rug_red", func() -> void:      # tomorrow's loaf is judged up here first
		W.round_loaf(tm, Vector3(-0.05, 0, 0.02), 1.1)
		W.tankard(tm, Vector3(0.25, 0, 0.1), 60, "clay")
		W.jar(tm, Vector3(0.05, 0, -0.26), "clay", 0.7))
	corner(0.95, 0.95, func() -> void:
		for k in 4:
			W.sack(tm, Vector3(-0.68 + k * 0.44, 0, 0.36 + 0.26 * (k % 2)), k * 47.0, "sackcloth", 1.0 + 0.1 * (k % 3), k == 1)
		W.basket(tm, Vector3(0.62, 0, 0.75), "eggs", rng))
	desk(func() -> void:
		W.open_book(tm, Vector3(-0.25, 0, 0), 5, 1.0, "book_red")      # her grandmother's receipts
		W.candle(tm, Vector3(0.5, 0, -0.15), 0.2)
		W.round_loaf(tm, Vector3(0.2, 0, 0.05), 0.9)
		W.jar(tm, Vector3(-0.52, 0, -0.18), "clay", 0.8))
	shelf("jars")
	wardrobe()
	pegs(["cloth_cream", "cloth_cream", "hat"])
	for k in 3:
		picture(0.12, 1.9, func() -> void: W.herb_braid(tm, Vector3(0, 0.25, 0.03), rng, k % 2 == 0))
	chest()
	washstand()



## Open to whoever wants to read: books along every wall, two chairs and a
## table. Oswin sleeps on a cot behind the stairwell among the ones not yet shelved.
func _up_scribe() -> void:
	bed("rug_blue", false, {"sides": ["left", "right"], "at": ""})
	for k in 4:
		shelf("books", 1.4)
	var t = middle(Vector2(1.7, 1.0), Vector2(0.3, 1.4), 0.85)
	if t != null:
		F.rug(tm, t, Vector2(3.0, 2.2), "rug_blue", 4)
		F.table(tm, t, 0, Vector2(1.7, 1.0))
		F.chair(tm, t + Vector3(-0.35, 0, 0.82), 180)
		F.chair(tm, t + Vector3(0.4, 0, -0.82), 8)
		tm.push_at(t + Vector3(0, 0.79, 0))
		W.open_book(tm, Vector3(-0.35, 0, 0.18), 176, 1.0, "book_blue")
		W.open_book(tm, Vector3(0.38, 0, -0.16), 10, 0.9, "leather")
		W.candle(tm, Vector3(0.02, 0, 0.02), 0.22)
		W.book_stack(tm, Vector3(0.68, 0, 0.25), rng, 4)
		tm.pop()
	for k in 3:
		corner(0.3, 0.4, func() -> void: W.book_stack(tm, Vector3(0, 0, 0.22), rng, 9 - k * 2))
	corner(0.35, 0.55, func() -> void: W.basket(tm, Vector3(0, 0, 0.3), "scrolls", rng, 1.3))
	for k in 2:
		picture(0.42, 1.6, func() -> void: W.wall_sheet(tm, Vector3(0, 0, 0.012), 0, Vector2(0.75, 0.55), "parchment", true, rng))


## Vell's own study: the work that is not for sale.
func _up_runesmith() -> void:
	bed("rug_blue", false, {"sides": ["left", "right", "front"]})
	desk(func() -> void:
		W.crystal_cluster(tm, Vector3(-0.55, 0, -0.12), rng, 0.6)
		W.open_book(tm, Vector3(-0.1, 0, 0.02), -6, 1.0, "book_blue")
		W.skull(tm, Vector3(0.52, 0, -0.1), -24)
		W.candle(tm, Vector3(0.28, 0, -0.2), 0.2)
		W.inkwell(tm, Vector3(0.28, 0, 0.12)), 1.5)
	shelf("books")
	shelf("potions")
	var t = middle(Vector2(1.1, 1.1), Vector2(0.4, 1.2), 0.75)
	if t != null:      # a stone still being cut, under a lens
		F.table(tm, t, 0, Vector2(1.1, 1.1), true)
		tm.push_at(t + Vector3(0, 0.79, 0))
		J.slab(tm, J.disc(0.34, 26, 0.01, 4), 0.0, 0.05, "slab_stone", 8, 0.012)
		tm.push_at(Vector3(0, 0.056, 0))
		b.tm = tm
		b._sign_cut(4, 0.0, 0.17)
		tm.pop()
		Things.lens(tm, Vector3(0.36, 0, -0.16))
		W.hammer(tm, Vector3(-0.38, 0.03, 0.1), 40, Vector3(-90, 0, 0), 0.3, 0.04)
		tm.pop()
	screen("cloth_purple")
	corner(0.4, 0.7, func() -> void: W.crystal_cluster(tm, Vector3(0, 0, 0.38), rng, 1.3))
	corner(0.35, 0.55, func() -> void: W.book_stack(tm, Vector3(0, 0, 0.28), rng, 7))
	wardrobe()
	for k in 2:
		picture(0.38, 1.65, func() -> void: W.wall_sheet(tm, Vector3(0, 0, 0.012), 0, Vector2(0.65, 0.55), "parchment", true, rng))
	pegs(["cloth_purple"])
	rug("rug_blue")


## A hall of arms: harness on stands down both sides, open by day.
func _up_armourer() -> void:
	bed("rug_blue", false, {"sides": ["left"], "at": "end"})
	var cloths := ["cloth_crimson", "cloth_blue"]
	for k in 5:
		corner(0.42, 0.9, func() -> void: Trade.armour_stand(tm, Vector3(0, 0, 0.5), [6.0, -5.0, 3.0][k % 3], k + 2, cloths[k % 2]), {"sides": ["right", "front", "left"], "walk": 0.8})
	var t = middle(Vector2(2.0, 1.0), Vector2(0.6, 1.2), 0.85)
	if t != null:      # a hauberk being mended, and what it is mended with
		F.rug(tm, t, Vector2(3.6, 2.4), "rug_blue", 0)
		F.table(tm, t, 0, Vector2(2.0, 1.0))
		F.stool(tm, t + Vector3(-0.3, 0, 0.85))
		tm.push_at(t + Vector3(0, 0.79, 0))
		W.helmet(tm, Vector3(-0.65, 0, 0.05), 24, "steel", "cloth_blue")
		W.cuirass(tm, Vector3(0.1, 0, -0.05), 12)
		W.hammer(tm, Vector3(0.62, 0.03, 0.2), 60, Vector3(-90, 0, 0), 0.35, 0.05)
		W.tongs(tm, Vector3(0.75, 0.02, -0.1), 20, Vector3(-90, 0, 0))
		W.candle(tm, Vector3(-0.25, 0, -0.32), 0.2)
		tm.pop()
	for k in 5:
		picture(0.42, 1.85, func() -> void:
			if k % 2 == 0:
				W.sword(tm, Vector3(-0.27, -0.27, 0.04), 0, Vector3(0, 0, -45), 0.85)
				W.sword(tm, Vector3(0.27, -0.27, 0.05), 0, Vector3(0, 0, 45), 0.85)
				W.round_shield(tm, Vector3(0, 0.05, 0.08), 0, ["boards_red", "boards_blue"][(k / 2) % 2], 0.32)
			else:
				W.heater_shield(tm, Vector3(0, -0.1, 0.03), 0, ["boards_blue", "cloth_crimson"][(k / 2) % 2]))
	corner(0.55, 0.7, func() -> void: W.strongbox(tm, Vector3(0, 0, 0.36), 0, 1.1))


## A long table for private parties and cards; behind a door, Dunstan's own bed.
func _up_tavern() -> void:
	var px := maxf(area.end.x - 3.5, (b.flights[0].hole as Rect2).end.x + 1.4)      # the wall between, leaving a landing
	var door_z := area.position.y + 1.15
	_partition_x(px, door_z, "DunstanDoor", "room_2")
	var whole := area
	# the room for guests
	area = Rect2(whole.position, Vector2(px - 0.09 - whole.position.x, whole.size.y))
	soft.append(Rect2(px - 1.3, door_z - 0.7, 1.3, 1.4))
	var t = middle(Vector2(2.6, 1.0), Vector2(area.position.x + 2.5, 1.9), 1.0)
	if t != null:
		F.rug(tm, t, Vector2(3.9, 2.5), "rug_green", 0)
		F.table(tm, t, 0, Vector2(2.6, 1.0))
		for sz: float in [-1.0, 1.0]:
			F.bench(tm, t + Vector3(0, 0, sz * 0.8), 0, 2.3)
		tm.push_at(t + Vector3(0, 0.79, 0))
		W.dice_game(tm, Vector3(0.05, 0, 0.0), rng)
		for k in 5:
			W.tankard(tm, Vector3(-1.05 + k * 0.5, 0, (k % 2) * 0.5 - 0.25), k * 70.0, ["wood", "brass", "clay"][k % 3])
		W.coins(tm, Vector3(-0.35, 0, 0.18), rng, 3)
		W.candle(tm, Vector3(0.7, 0, 0.0), 0.2)
		tm.pop()
		F.candle_ring(tm, t + Vector3(0, high - 1.0, 0), 0.5)
	var u = middle(Vector2(1.7, 1.7), Vector2(px - 2.0, area.end.y - 1.6), 0.6)
	if u != null:      # and a smaller one, for cards nobody should see
		F.table(tm, u, 0, Vector2(0.95, 0.95), true)
		for k in 3:
			F.stool(tm, u + Vector3(cos(k * 2.1), 0, sin(k * 2.1)) * 0.74)
		W.tankard(tm, u + Vector3(0.2, 0.79, 0.1), 30)
		W.coins(tm, u + Vector3(-0.15, 0.79, 0.12), rng, 3)
		W.candle(tm, u + Vector3(0, 0.79, -0.2), 0.14)
	var cut = middle(Vector2(1.6, 0.4), Vector2(px - 3.2, area.end.y - 2.2), 0.55)
	if cut != null:
		tm.push_at(cut, 0)
		Things.folding_screen(tm, "cloth_wine")
		tm.pop()
	corner(0.55, 0.75, func() -> void: F.barrel(tm, Vector3(0, 0, 0.42)))
	shelf("jars", 1.4)
	for k in 2:
		corner(0.75, 0.5, func() -> void: F.bench(tm, Vector3(0, 0, 0.26), 0, 1.4))
	for k in 3:
		picture(0.42, 1.9, func() -> void:
			if k == 1:
				W.antlers(tm, Vector3(0, 0, 0.02), 0)
			else:
				W.round_shield(tm, Vector3(0, -0.1, 0.05), 0, ["boards_green", "boards_red"][k / 2], 0.36))
	# his own room
	area = Rect2(Vector2(px + 0.09, whole.position.y), Vector2(whole.end.x - px - 0.09, whole.size.y))
	b.private_rooms.append([f, area])
	soft.append(Rect2(px, door_z - 0.7, 1.2, 1.4))
	bed("rug_green", true, {"sides": ["front"], "under": true})      # a narrow room: along it, not across
	desk(func() -> void:
		W.ledger(tm, Vector3(-0.2, 0, 0), 5, rng)
		W.coins(tm, Vector3(0.3, 0, -0.1), rng, 4)
		W.candle(tm, Vector3(0.5, 0, 0.12), 0.16), 1.2)
	wardrobe()
	chest(true)
	pegs(["cloth_green", "hat"])
	corner(0.4, 0.6, func() -> void:
		for k in 4:
			W.bottle(tm, Vector3(-0.24 + k * 0.16, 0, 0.25 + 0.1 * (k % 2)), ["glass_green", "glass_amber"][k % 2]))
	F.rug(tm, Vector3(area.get_center().x, y, 0.9), Vector2(2.0, 1.5), "rug_red", 5)
	lamp(Vector3(area.get_center().x, y + 2.1, 1.0), 0.9, 5.0)
	area = whole


## A wall across the room at x, with a doorway in it.
func _partition_x(px: float, door_z: float, door: String, design: String) -> void:
	var wash := Fittings.wash(b)
	var z0 := area.position.y
	var z1 := area.end.y
	for e: Vector2 in [Vector2(z0, door_z - 0.6), Vector2(door_z + 0.6, z1)]:
		if e.y - e.x > 0.04:
			tm.box(Vector3(px, y + high * 0.5, (e.x + e.y) * 0.5), Vector3(0.18, high, e.y - e.x), wash)
	tm.box(Vector3(px, y + 2.35 + (high - 2.35) * 0.5, door_z), Vector3(0.18, high - 2.35, 1.2), wash)
	for sx: float in [-0.1, 0.1]:
		tm.box(Vector3(px + sx, y + 2.4, door_z), Vector3(0.06, 0.12, 1.4), "timber", Vector3.ZERO, false)
	b._inner_doors.append([door, Vector3(px - 0.09, y, door_z), -90.0, design])


## Whoever is off watch sleeps here, boots on.
func _up_wardens() -> void:
	for k in 3:
		corner(0.62, 2.25, func() -> void: F.bunk(tm, Vector3(0, 0, 1.12), 0, ["rug_green", "rug_red", "rug_blue"][k]), {"sides": ["front", "right", "left"], "walk": 0.6, "at": ["", "end", ""][k], "high": true})
	var t = middle(Vector2(1.1, 1.1), Vector2(0.4, 0.8), 0.7)
	if t != null:
		F.table(tm, t, 0, Vector2(1.1, 1.1), true)
		W.dice_game(tm, t + Vector3(0, 0.8, 0), rng)
		for k in 3:
			var d := Vector3(cos(k * 2.1), 0, sin(k * 2.1))
			F.stool(tm, t + d * 0.85)
			W.tankard(tm, t + d * 0.38 + Vector3(0, 0.8, 0), k * 80.0)
	chest()
	chest()
	pegs(["cloth_green", "cloth_green", "cloth_green"])
	corner(0.5, 0.55, func() -> void:
		W.backpack(tm, Vector3(-0.22, 0, 0.26), 0, rng)
		W.rope_coil(tm, Vector3(0.28, 0, 0.28), 0.2))
	corner(0.3, 0.5, func() -> void: W.spear_bundle(tm, Vector3(0, 0, 0.28), rng))
	picture(0.5, 1.6, func() -> void: W.wall_sheet(tm, Vector3(0, 0, 0.012), 0, Vector2(0.9, 0.65), "parchment", true, rng))
	_owner_at_door()


## No bed of one's own up here: the one who minds the place stands by the stair.
func _owner_at_door() -> void:
	if not b.markers.has("OwnerSpot"):
		b.markers["OwnerSpot"] = b.markers.get("Upstairs", Vector3(0, y, 0))


## Every lantern ever taken down off a post, mended or about to be.
func _up_lamplighter() -> void:
	bed("rug_blue", false, {"sides": ["left", "right", "front"]})
	desk(func() -> void:
		F.lantern(tm, Vector3(-0.4, 0.42, 0), "lantern", 0.7)
		W.tongs(tm, Vector3(0.05, 0.02, 0.1), 60, Vector3(-90, 0, 0))
		W.jar(tm, Vector3(0.35, 0, -0.12), "glass_amber", 0.8, false)
		W.candle(tm, Vector3(0.55, 0, 0.12), 0.1), 1.5)
	var c := Vector3(area.get_center().x, y + high, area.end.y - 1.9)
	for k in 9:
		var a := k * 2.4
		var top := c + Vector3(cos(a) * 0.42 * sqrt(k + 0.6) * 1.3, 0, sin(a) * 0.36 * sqrt(k + 0.6))
		if not area.grow(-0.4).has_point(Vector2(top.x, top.z)):
			continue
		var drop := 0.35 + 0.42 * absf(sin(k * 1.9))
		tm.tube([top, top - Vector3(0, drop, 0)], [0.006, 0.006], "rope", 4)
		F.lantern(tm, top - Vector3(0, drop + 0.08, 0), ["lantern", "lantern_blue", "lantern", "lantern_rose"][k % 4] if k < 8 else "lantern", 0.55 + 0.12 * (k % 3))
	shelf("jars")
	corner(0.55, 0.5, func() -> void: Things.lamp_poles(tm))
	wardrobe()
	pegs(["cloth_slate", "hat"])
	chest()
	rug("rug_blue")


func _up_woodcutter() -> void:
	bed("rug_green", true)
	centre(Vector2(1.5, 0.8), "", func() -> void:      # the big one, for his sister's girl
		_hide(Vector3(0, 0.02, 0.1), 24, "fur_dark", 1.7)
		Things.toy_horse(tm, Vector3.ZERO, 14, 4.2))
	corner(0.75, 0.6, func() -> void: Things.log_stack(tm, 1.3))
	desk(func() -> void:      # toys, for the children on the street
		for k in 3:
			Things.toy_horse(tm, Vector3(-0.4 + k * 0.38, 0, 0.05 * (k % 2)), 30.0 * k - 20.0, 0.8 + 0.2 * (k % 2))
		W.candle(tm, Vector3(0.5, 0, -0.2), 0.14))
	picture(0.5, 1.9, func() -> void: W.antlers(tm, Vector3(0, 0, 0.02), 0))
	picture(0.4, 1.5, func() -> void:
		W.axe(tm, Vector3(-0.2, -0.3, 0.05), 0, Vector3(0, 0, -32), 0.85)
		W.axe(tm, Vector3(0.2, -0.3, 0.07), 0, Vector3(0, 0, 32), 0.85))
	wardrobe()
	chest()
	pegs(["cloth_moss", "hat"])
	washstand()


func _up_beekeeper() -> void:
	bed("rug_red")
	centre(Vector2(1.5, 1.0), "rug_red", func() -> void:      # a new hive, half its straw still in the basket
		Char._skep(tm, Vector3(0.1, 0, 0), 1.25)
		F.stool(tm, Vector3(-0.6, 0, 0.2))
		W.basket(tm, Vector3(0.62, 0, 0.3), "wool", rng, 1.1))
	shelf("jars", 1.6)
	desk(func() -> void:      # wax from the last comb
		for k in 5:
			W.candle(tm, Vector3(-0.5 + k * 0.17, 0, -0.1 + 0.06 * (k % 2)), 0.1 + 0.04 * (k % 3), false)
		W.jar(tm, Vector3(0.45, 0, -0.1), "glass_amber", 1.1)
		W.jar(tm, Vector3(0.28, 0, 0.12), "glass_amber", 0.8))
	corner(0.8, 0.8, func() -> void:
		Char._skep(tm, Vector3(-0.36, 0, 0.4), 0.95)
		Char._skep(tm, Vector3(0.4, 0, 0.42), 0.8))
	for k in 4:
		picture(0.14, 1.95, func() -> void: W.herb_braid(tm, Vector3(0, 0.25, 0.03), rng, false))
	wardrobe()
	pegs(["cloth_cream", "hat"])
	chest()


## The best ones are not for sale. She sleeps beside them.
func _up_potter() -> void:
	bed("rug_green", false, {"sides": ["left", "right", "front"]})
	centre(Vector2(1.5, 1.1), "rug_green", func() -> void:      # the one she has been painting since spring
		F.table(tm, Vector3.ZERO, 0, Vector2(0.8, 0.8), true)
		tm.pot("amphora", Vector3(0, 0.79, 0), 52, 0.9, {"moss": 0.0, "collide": false}, 0.4)
		F.stool(tm, Vector3(-0.62, 0, 0.3))
		W.jar(tm, Vector3(0.62, 0, 0.32), "paint_blue", 0.9, false))
	for k in 2:
		_in(wall(0.78, 0.5, {"high": true}), func() -> void: Things.pot_shelf(tm, 1.5, rng.randi()))
	corner(0.7, 0.8, func() -> void:
		for k in 3:
			tm.pot(["amphora", "jug", "urn"][k], Vector3(-0.45 + k * 0.45, 0, 0.4), 40 + k * 7, 1.0, {"moss": 0.0, "collide": false}, k * 1.3))
	desk(func() -> void:
		for k in 4:
			W.jar(tm, Vector3(-0.5 + k * 0.22, 0, 0.05 * (k % 2)), ["clay", "stone_warm", "paint_blue"][k % 3], 0.7 + 0.1 * k, false)
		W.candle(tm, Vector3(0.5, 0, -0.1), 0.16))
	wardrobe()
	chest()
	pegs(["cloth_rust"])



func _up_quilter() -> void:
	bed("rug_red", true)
	centre(Vector2(1.95, 1.25), "rug_blue", func() -> void:
		Things.quilt_frame(tm, func() -> void: Char._quilt(tm, Vector3.ZERO, 1.78, 1.1, rng))
		W.scissors(tm, Vector3(0.55, 0.87, 0.3), 120)
		F.stool(tm, Vector3(-0.3, 0, 0.88)))
	corner(0.6, 0.95, func() -> void:
		W.spinning_wheel(tm, Vector3(-0.1, 0, 0.5), 20)
		W.basket(tm, Vector3(0.45, 0, 0.3), "yarn", rng, 1.1), {"walk": 0.8})
	_in(wall(0.73, 0.52, {"high": true}), func() -> void: Trade.bolt_shelf(tm, Vector3.ZERO, 1.4, ["cloth_red", "cloth_blue", "cloth_gold", "cloth_rose", "cloth_teal", "cloth_purple"]))
	desk(func() -> void:
		W.folded_cloth(tm, Vector3(-0.35, 0, 0), 6, rng, 5)
		W.scissors(tm, Vector3(0.12, 0.01, 0.08), 40)
		W.spools(tm, Vector3(0.4, 0, -0.08), rng, 6))
	picture(0.62, 2.35, func() -> void: Char._quilt(tm, Vector3(0, 0, 0.04), 1.15, 1.35, rng))
	chest()
	corner(0.32, 0.55, func() -> void: W.basket(tm, Vector3(0, 0, 0.3), "wool", rng, 1.3))
	wardrobe()



## Awake when everybody sleeps: a telescope at the window, the sky on the walls.
func _up_stargazer() -> void:
	bed("rug_blue", false, {"sides": ["left", "right"]})
	var t = middle(Vector2(0.9, 0.9), Vector2(0.5, area.end.y - 1.6), 0.6)
	if t != null:
		Things.telescope(tm, t, 200.0, 1.0)
	desk(func() -> void:
		W.open_book(tm, Vector3(-0.2, 0, 0), 4, 1.1, "book_blue")
		W.dividers(tm, Vector3(0.25, 0, 0.08), 30)
		W.candle(tm, Vector3(0.5, 0, -0.15), 0.12))
	for k in 3:
		picture(0.5, 1.6, func() -> void: Things.star_chart(tm, 0.44, k + rng.randi() % 50))
	shelf("books")
	corner(0.3, 0.4, func() -> void: W.book_stack(tm, Vector3(0, 0, 0.22), rng, 8))
	wardrobe()
	pegs(["cloth_blue"])
	F.rug(tm, Vector3(area.get_center().x, y, area.end.y - 1.7), Vector2(2.4, 2.0), "rug_blue", 12)


func _up_birds() -> void:
	bed("rug_green", false, {"sides": ["left", "right", "front"], "curtains": "cloth_moss"})
	tea("rug_green", func() -> void:      # breakfast is shared
		W.basket(tm, Vector3(-0.12, 0, 0), "eggs", rng, 0.8)
		Char._dove(tm, Vector3(0.24, 0, 0.1), 130, 0.85))
	for k in 3:      # the ones that cannot fly yet, or any more
		var at := Vector3(lerpf(area.position.x + 1.4, area.end.x - 1.4, k * 0.5), y + high, area.end.y - 0.75 - 0.3 * (k % 2))
		if _in_tower(Rect2(at.x - 0.3, at.z - 0.3, 0.6, 0.6)):
			continue
		tm.tube([at, at - Vector3(0, 0.35, 0)], [0.007, 0.007], "rope", 4)
		Things.bird_cage(tm, at - Vector3(0, 0.95, 0), 0.6)
		Char._dove(tm, at - Vector3(0, 0.90, 0), k * 90.0, 0.85)
	corner(0.7, 0.55, func() -> void:
		W.sack(tm, Vector3(-0.35, 0, 0.3), 20, "sackcloth", 1.0, true)
		W.sack(tm, Vector3(0.15, 0, 0.3), -40)
		W.basket(tm, Vector3(0.52, 0, 0.36), "wool", rng, 0.9))
	desk(func() -> void:
		W.basket(tm, Vector3(-0.35, 0, 0), "eggs", rng, 0.8)
		W.open_book(tm, Vector3(0.15, 0, 0.02), 5, 0.9, "book_green")
		W.feather(tm, Vector3(0.45, 0.01, 0.1), 0.24)
		Char._dove(tm, Vector3(0.52, 0, -0.12), -40, 0.8))
	wardrobe()
	chest()
	pegs(["cloth_oat", "hat"])



func _up_cider() -> void:
	bed("rug_green", true)
	centre(Vector2(1.6, 1.4), "rug_green", func() -> void:      # a cask for a table
		F.barrel(tm, Vector3.ZERO)
		for k in 3:
			var d := Vector3(cos(k * 2.1 + 0.4), 0, sin(k * 2.1 + 0.4))
			F.stool(tm, d * 0.72)
			W.tankard(tm, d * 0.2 + Vector3(0, 1.0, 0), k * 90.0))
	corner(1.0, 0.8, func() -> void:
		for k in 3:
			W.basket(tm, Vector3(-0.62 + k * 0.62, 0, 0.4), "apples", rng, 1.35))
	corner(0.55, 0.78, func() -> void: F.barrel(tm, Vector3(0, 0, 0.42)))
	desk(func() -> void:      # this year's against last year's
		for k in 5:
			W.bottle(tm, Vector3(-0.5 + k * 0.17, 0, 0.05 * (k % 2)), ["glass_amber", "glass_green"][k % 2], 0.9 + 0.1 * (k % 2))
		W.tankard(tm, Vector3(0.42, 0, 0.08), 40)
		W.apple(tm, Vector3(0.55, 0, -0.1)))
	for k in 3:
		picture(0.14, 1.95, func() -> void: W.herb_braid(tm, Vector3(0, 0.25, 0.03), rng, k == 1))
	wardrobe()
	chest()
	pegs(["cloth_orange", "hat"])
	washstand()



## Been everywhere, kept something from each of them.
func _up_adventurer() -> void:
	bed("rug_red", true, {"sides": ["left", "right", "front"], "curtains": "cloth_rust"})
	centre(Vector2(1.9, 1.3), "", func() -> void:      # where next
		_hide(Vector3(0, 0.02, 0.2), 70, "fur", 2.1)
		F.table(tm, Vector3.ZERO, 0, Vector2(1.5, 0.9))
		F.chair(tm, Vector3(-0.2, 0, 0.78), 172)
		tm.push(Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(-0.05, 0.796, 0)))
		W.wall_sheet(tm, Vector3.ZERO, 0, Vector2(1.0, 0.7), "parchment", true, rng)
		tm.pop()
		W.dividers(tm, Vector3(0.2, 0.81, 0.1), 40)
		W.candle(tm, Vector3(0.62, 0.79, -0.28), 0.18)
		W.coins(tm, Vector3(-0.62, 0.79, 0.26), rng, 3))
	screen("cloth_slate")
	chest(true)
	for k in 5:
		picture([0.5, 0.45, 0.42, 0.5, 0.4][k], 1.85, _keepsake.bind(k))
	desk(func() -> void:
		W.skull(tm, Vector3(-0.5, 0, -0.1), 20, 1.1)
		W.crystal_cluster(tm, Vector3(-0.2, 0, -0.12), rng, 0.45)
		W.coins(tm, Vector3(0.12, 0, 0.1), rng, 4)
		W.scroll(tm, Vector3(0.32, 0, -0.1), 12, 0.4)
		W.candle(tm, Vector3(0.55, 0, 0.05), 0.16), 1.4)
	corner(0.55, 0.6, func() -> void:
		W.backpack(tm, Vector3(-0.25, 0, 0.26), 0, rng)
		W.bedroll(tm, Vector3(0.28, 0.1, 0.32), 90)
		W.rope_coil(tm, Vector3(0.1, 0, 0.5), 0.17))
	corner(0.45, 0.9, func() -> void: Trade.armour_stand(tm, Vector3(0, 0, 0.5), 8, 3, "cloth_crimson"), {"walk": 0.6})
	wardrobe()


func _keepsake(k: int) -> void:
	match k:
		0: W.antlers(tm, Vector3(0, 0, 0.02), 0)
		1: W.wall_sheet(tm, Vector3(0, -0.15, 0.012), 0, Vector2(0.85, 0.6), "parchment", true, rng)
		2: W.round_shield(tm, Vector3(0, -0.1, 0.05), 0, "boards_red", 0.4)
		3:
			W.sword(tm, Vector3(-0.27, -0.35, 0.04), 0, Vector3(0, 0, -45), 0.9)
			W.axe(tm, Vector3(0.27, -0.35, 0.05), 0, Vector3(0, 0, 45), 0.8)
		4: W.bow(tm, Vector3(0, -0.2, 0.05), 90, Vector3.ZERO, 1.4)


func _up_musician() -> void:
	bed("rug_blue", false, {"sides": ["left", "right", "front"]})
	for k in 3:
		picture(0.24, 1.35, func() -> void: Things.hung_lute(tm, k))
	var t = middle(Vector2(1.2, 1.0), Vector2(0.4, area.end.y - 1.9), 0.65)
	if t != null:      # where he plays when he thinks nobody listens
		F.rug(tm, t, Vector2(2.6, 2.0), "rug_red", 8)
		F.stool(tm, t + Vector3(-0.3, 0, 0.1))
		Things.music_stand(tm, t + Vector3(0.35, 0, -0.1), -70)
	corner(0.7, 0.7, func() -> void:
		Char._drum(tm, Vector3(-0.3, 0, 0.36), 0.29, 0.5, "cloth_red")
		Char._drum(tm, Vector3(0.32, 0, 0.32), 0.21, 0.36, "cloth_blue"))
	desk(func() -> void:
		for k in 3:
			W.scroll(tm, Vector3(-0.4 + k * 0.1, 0.05 * (k % 2), 0.05 * k), 10 + k * 14, 0.36)
		W.inkwell(tm, Vector3(0.15, 0, -0.05))
		W.candle(tm, Vector3(0.45, 0, -0.15), 0.2))
	shelf("books", 1.2)
	wardrobe()
	pegs(["cloth_purple", "hat"])
	chest()


## The beds up here are for the cats. One of them is lent to her.
func _up_cats() -> void:
	bed("rug_red", true, {"curtains": "cloth_rose"})
	var coats := ["fur_dark", "cloth_orange", "fur_pale", "coal", "fur"]
	var home: Vector3 = b.markers.get("OwnerBed", Vector3(0, y, 0))
	Char._cat(tm, home + Vector3(0.25, 0.56, 0.3), 40, coats[1], false, 1.1)
	Char._cat(tm, home + Vector3(-0.3, 0.56, 0.55), -70, coats[2], false, 1.05)
	for k in 3:
		corner(0.38, 0.72, func() -> void:
			J.cushion(tm, Vector3(0, 0.09, 0.38), Vector3(0.62, 0.17, 0.52), ["cloth_rose", "cloth_teal", "cloth_gold"][k], 5 + k, 0.4)
			if k < 2:
				Char._cat(tm, Vector3(0, 0.15, 0.36), 30 - 80 * k, coats[3 + k], k == 1, 1.1))
	corner(0.45, 0.7, func() -> void:
		Things.cat_post(tm, Vector3(0, 0, 0.36))
		Char._cat(tm, Vector3(0, 1.36, 0.36), -20, coats[0], true, 1.05))
	corner(0.5, 0.45, func() -> void:
		for k in 4:
			tm.lathe(Vector3(-0.36 + k * 0.24, 0, 0.22), [Vector2(0, 0.012), Vector2(0.05, 0), Vector2(0.09, 0.035), Vector2(0.084, 0.037), Vector2(0.06, 0.018), Vector2(0, 0.018)], 12, ["clay", "paint_blue", "clay", "stone_warm"][k])
			tm.cyl(Vector3(-0.36 + k * 0.24, 0.02, 0.22), 0.07, 0.006, "feather", 12))
	desk(func() -> void:
		W.basket(tm, Vector3(-0.35, 0, 0), "yarn", rng, 0.9)
		W.open_book(tm, Vector3(0.15, 0, 0), 5, 0.85, "book_red")
		W.candle(tm, Vector3(0.5, 0, -0.15), 0.14))
	wardrobe()
	chest()
	pegs(["cloth_rose"])
	rug("rug_red")


## All of them show the same time. He checks.
func _up_clocks() -> void:
	bed("rug_green", false, {"sides": ["left", "right", "front"]})
	for k in 2:
		_in(wall(0.3, 0.42, {"high": true, "walk": 0.5}), func() -> void: Things.long_clock(tm, k))
	for k in 6:
		picture(0.27 if k % 2 else 0.22, 1.75 + 0.12 * (k % 3), func() -> void: Things.wall_clock(tm, 0.24 if k % 2 else 0.18, k))
	desk(func() -> void:
		Char._gear(tm, Vector3(-0.45, 0.16, -0.12), 0.13, 12, "brass", 0.025)
		tm.push(Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(-0.1, 0.02, 0.05)))
		Char._gear(tm, Vector3.ZERO, 0.11, 10, "copper", 0.02)
		Char._gear(tm, Vector3(0.24, -0.04, 0), 0.08, 9, "brass", 0.02)
		tm.pop()
		Things.lens(tm, Vector3(0.38, 0, -0.1))
		W.candle(tm, Vector3(0.56, 0, 0.05), 0.2), 1.5)
	shelf("books", 1.2)
	wardrobe()
	chest()
	pegs(["cloth_brown", "hat"])
	rug("rug_green")


# ---------------------------------------------------------------- the inn's top floor

## Under the roof: the quiet rooms, and the innkeeper's own at the end.
func _inn_top() -> void:
	var up: Dictionary = b.flights[1]
	var wall_z: float = up.z + 0.75 + 1.4
	var ix0 := area.position.x
	var room_w := area.size.x / 3.0
	var wash := Fittings.wash(b)
	var whole := area
	for i in 3:
		var x0 := ix0 + i * room_w
		var own := i == 0
		var dx := x0 + 1.4
		for e: Vector2 in [Vector2(x0, dx - 0.6), Vector2(dx + 0.6, x0 + room_w)]:
			tm.box(Vector3((e.x + e.y) * 0.5, y + high * 0.5, wall_z), Vector3(e.y - e.x, high, 0.18), wash)
		tm.box(Vector3(dx, y + 2.35 + (high - 2.35) * 0.5, wall_z), Vector3(1.2, high - 2.35, 0.18), wash)
		tm.box(Vector3(dx, y + 2.4, wall_z - 0.1), Vector3(1.4, 0.12, 0.06), "timber", Vector3.ZERO, false)
		tm.box(Vector3(dx, y + 2.4, wall_z + 0.1), Vector3(1.4, 0.12, 0.06), "timber", Vector3.ZERO, false)
		b._inner_doors.append(["IlsabetDoor" if own else "Room%d" % (i + 3), Vector3(dx, y, wall_z - 0.09), 180.0, "room_%d" % (i + 1)])
		if i > 0:
			tm.box(Vector3(x0, y + high * 0.5, (wall_z + whole.end.y) * 0.5), Vector3(0.16, high, whole.end.y - wall_z), wash)
		area = Rect2(x0 + 0.09, wall_z + 0.09, room_w - 0.18, whole.end.y - wall_z - 0.09)
		b.private_rooms.append([f, area])
		soft.append(Rect2(dx - 0.7, wall_z, 1.4, 1.3))
		bed(["rug_red", "rug_green", "rug_blue"][i], own, {"sides": ["front", "right"], "at": "end"})
		match i:
			0:
				desk(func() -> void:
					W.ledger(tm, Vector3(-0.25, 0, 0), 5, rng)
					W.candle(tm, Vector3(0.4, 0, -0.1), 0.2)
					W.vase_flowers(tm, Vector3(0.15, 0, -0.15), rng), 1.1)
				wardrobe()
				chest()
				pegs(["cloth_wine", "cloth_cream"])
				picture(0.2, 1.5, func() -> void: W.key_ring(tm, Vector3(0, 0, 0.02), 0))
			1:      # somebody who has been here a while
				desk(func() -> void:
					W.scroll(tm, Vector3(-0.3, 0, 0), 14)
					W.inkwell(tm, Vector3(0.05, 0, 0))
					W.candle(tm, Vector3(0.35, 0, -0.1), 0.08), 1.0)
				corner(0.35, 0.5, func() -> void: W.book_stack(tm, Vector3(0, 0, 0.25), rng, 6))
				pegs(["cloth_slate"])
				chest()
			2:
				corner(0.5, 0.55, func() -> void:
					W.backpack(tm, Vector3(-0.22, 0, 0.26), 0, rng)
					W.boots(tm, Vector3(0.3, 0, 0.25), 10))
				chest()
				washstand()
				pegs(["cloth_green", "hat"])
				picture(0.45, 1.6, func() -> void: W.wall_sheet(tm, Vector3(0, 0, 0.012), 0, Vector2(0.75, 0.55), "parchment", true, rng))
		F.rug(tm, Vector3(area.get_center().x, y, area.get_center().y), Vector2(1.7, 1.4), ["rug_red", "rug_blue", "rug_green"][i], 3)
		lamp(Vector3(area.get_center().x, y + high - 0.5, area.get_center().y), 0.9, 4.5)
	area = whole
	inn_landing(b, tm, y, wall_z - 0.09, ix0, room_w, ["Ilsabet", "Room 4", "Room 5"], 1, rng)
	lamp(Vector3(up.x0 + up.run + 1.0, y + high - 0.5, up.z + 0.6), 0.8, 6.0)
	# a bench where the corridor is widest, a lamp over the stair
	tm.push_at(Vector3(whole.position.x + 0.3, y, up.z + 1.0), 90)
	F.bench(tm, Vector3.ZERO, 0, 1.2)
	tm.pop()


## What one sees at the head of the inn's stairs: a runner, names on the doors,
## and signs that the rooms are lived in. z: the face of the wall with the doors in it.
static func inn_landing(b_, t: TownMesh, y0: float, z: float, x0: float, room_w: float, names: Array, story: int, r: RandomNumberGenerator) -> void:
	for k in 2:
		F.rug(t, Vector3(x0 + room_w * (0.78 + k * 1.45), y0, z - 0.72), Vector2(room_w * 1.3, 0.85), ["rug_blue", "rug_red"][story], 0.0)
	for i in 3:
		var door := x0 + i * room_w + 1.4
		if names[i] != "":
			b_.labels.append([Vector3(door, y0 + 2.62, z - 0.03), 180.0, names[i], "plaque"])
		# a lantern on a bracket by each door
		var at := Vector3(door + 0.86, y0 + 1.95, z)
		t.tube([at, at + Vector3(0, 0.05, -0.12), at + Vector3(0, 0.0, -0.22)], [0.014, 0.012, 0.008], "iron", 5)
		F.lantern(t, at + Vector3(0, -0.06, -0.22), "lantern", 0.6)
		t.push(Transform3D(Basis(Vector3.UP, PI), Vector3(door + room_w * 0.5 + 0.12, y0, z)))
		match i + story * 3:
			0:
				W.cloak_on_peg(t, Vector3(-0.28, 1.75, 0.02), 0, "cloth_slate")
				W.cloak_on_peg(t, Vector3(0.28, 1.75, 0.02), 0, "cloth_wine")
			1: W.wall_sheet(t, Vector3(0, 1.6, 0.012), 0, Vector2(1.1, 0.75), "parchment", true, r)
			2: W.antlers(t, Vector3(0, 1.8, 0.02), 0)
			3: W.wall_sheet(t, Vector3(0, 1.6, 0.012), 0, Vector2(0.8, 0.6), "parchment", true, r)
			4: W.round_shield(t, Vector3(0, 1.65, 0.05), 0, "boards_green", 0.36)
		t.pop()
	W.boots(t, Vector3(x0 + room_w + 0.62, y0, z - 0.2), 184)      # outside somebody's door, to be cleaned
	W.tankard(t, Vector3(x0 + room_w * 2.0 + 0.6, y0 + 0.0, z - 0.17), 30)


# ---------------------------------------------------------------- downstairs, in homes that sleep upstairs

## A kitchen with its hearth, a table, and a corner for the trade.
static func parlour(b_, room: Rect2, fire: Dictionary) -> void:
	var u = new()
	u._start(b_, 0)
	var fl: Dictionary = b_.flights[0]
	var r := Stairs.rect(b_, fl)
	u.solid.append(Rect2(r.x0 - 0.05, r.z0, r.x1 - r.x0 + 0.1, r.z1 - r.z0 + 0.05))
	if fl.form == "corner":
		u.solid.append(Stairs.foot(b_, fl).grow_side(SIDE_BOTTOM, -0.95))
	u.soft.append(Stairs.foot(b_, fl))
	u.soft.append(Rect2(b_.door_x - 1.1, u.area.end.y - 1.9, 2.2, 1.9))
	if not fire.is_empty():
		var x: float = u.area.end.x - 1.0 if fire.side > 0.0 else u.area.position.x
		u.solid.append(Rect2(x, float(fire.z) - 1.15, 1.0, 2.3))
		u.soft.append(Rect2(x - 0.8 if fire.side > 0.0 else x + 1.0, float(fire.z) - 1.0, 0.8, 2.0))
		var side: String = "right" if fire.side > 0.0 else "left"
		u.tall[side] = [[float(fire.z) - 1.25, float(fire.z) + 1.25]]
		var fx: float = (u.area.end.x if fire.side > 0.0 else u.area.position.x) - float(fire.side) * 0.9
		W.cooking_pot(u.tm, Vector3(fx, u.y, fire.z + 0.72), "stew")
	u.hung["front"] = [[b_.door_x - 1.25, b_.door_x + 1.25]]
	await u._kitchen(room)


func _kitchen(room: Rect2) -> void:
	var look: String = b.spec.get("trade_look", "")
	shelf("jars", 1.4)
	await Pace.rest("house: furnishing")
	var t = middle(Vector2(1.5, 0.95), room.get_center() + Vector2(0, 0.2), 0.8)
	if t == null:
		t = middle(Vector2(1.1, 1.1), room.get_center(), 0.62)
		if t != null:
			F.table(tm, t, 0, Vector2(1.1, 1.1), true, rng)
			F.stool(tm, t + Vector3(0.1, 0, 0.8))
			F.stool(tm, t + Vector3(-0.2, 0, -0.8))
	else:
		F.rug(tm, t, Vector2(2.6, 2.0), ["rug_red", "rug_blue", "rug_green"][rng.randi() % 3], rng.randf_range(-6, 6))
		F.table(tm, t, 0, Vector2(1.5, 0.95), false, rng)
		F.chair(tm, t + Vector3(-0.1, 0, -0.78), 0)
		F.chair(tm, t + Vector3(0.12, 0, 0.8), 180)
	if t != null:
		b.markers["OwnerDown"] = t + Vector3(1.22 if b._stack_at.x > 0.0 else -1.22, 0, 0.1)      # between the table and the fire
		W.plate(tm, t + Vector3(-0.35, 0.79, 0.2), ["bread", "cheese", "stew", "apple"][rng.randi() % 4], rng)
		W.tankard(tm, t + Vector3(-0.05, 0.79, 0.25), 60)
		F.candle_ring(tm, Vector3(t.x, b.h1 - 0.9, t.z), 0.45)
	await Pace.rest("house: furnishing")
	corner(0.62, 0.62, _craft.bind(look), {"walk": 0.55})
	corner(0.36, 0.7, func() -> void:
		F.barrel(tm, Vector3(0, 0, 0.36))
		W.bucket(tm, Vector3(0, 0.86, 0.36)))
	corner(0.3, 0.5, func() -> void: W.basket(tm, Vector3(0, 0, 0.28), ["apples", "eggs", "bread"][rng.randi() % 3], rng))
	corner(0.62, 0.5, func() -> void: F.bench(tm, Vector3(0, 0, 0.26), 0, 1.15))
	picture(0.55, 1.8, func() -> void:      # pans over a rail
		J.plank(tm, Vector3(0, 0.06, 0.02), Vector3(1.1, 0.07, 0.03), "wood_dark", 6)
		W.pan(tm, Vector3(-0.4, 0, 0.035), 0, 0.13)
		W.ladle(tm, Vector3(-0.13, 0, 0.035), 0)
		W.pan(tm, Vector3(0.14, 0, 0.035), 0, 0.1)
		W.herb_braid(tm, Vector3(0.41, 0.05, 0.035), rng, true))
	picture(0.35, 1.75, func() -> void:
		W.cloak_on_peg(tm, Vector3(-0.2, 0, 0.0), 0, ["cloth_green", "cloth_blue", "cloth_red", "cloth_cream"][rng.randi() % 4])
		W.hat_on_peg(tm, Vector3(0.25, 0, 0.0), 0))


## What comes home from work and gets no further than the kitchen. 1.2 m of wall, 0.6 deep.
func _craft(look: String) -> void:
	match look:
		"lamplighter":
			F.crate(tm, Vector3(-0.3, 0, 0.32), 0.5, 8)
			F.lantern(tm, Vector3(-0.3, 0.94, 0.32), "lantern", 0.7)
			W.jar(tm, Vector3(0.2, 0, 0.3), "glass_amber", 1.5, false)
			W.jar(tm, Vector3(0.45, 0, 0.26), "clay", 1.3)
		"woodcutter": Things.log_stack(tm, 1.1)
		"beekeeper":
			Char._skep(tm, Vector3(-0.22, 0, 0.32), 0.8)
			W.bucket(tm, Vector3(0.35, 0, 0.3), false)
		"potter":
			for k in 4:
				tm.pot(["jug", "bowl", "urn", "jug"][k], Vector3(-0.42 + k * 0.28, 0, 0.26 + 0.1 * (k % 2)), 70 + k, 0.62, {"moss": 0.0, "collide": false}, k * 2.0)
		"quilter":
			W.basket(tm, Vector3(-0.25, 0, 0.3), "yarn", rng, 1.3)
			W.basket(tm, Vector3(0.32, 0, 0.3), "wool", rng, 1.1)
		"stargazer":
			W.book_stack(tm, Vector3(-0.3, 0, 0.25), rng, 6)
			W.basket(tm, Vector3(0.25, 0, 0.3), "scrolls", rng, 1.2)
		"birds":
			W.sack(tm, Vector3(-0.28, 0, 0.3), 30, "sackcloth", 0.9, true)
			Things.bird_cage(tm, Vector3(0.3, 0.0, 0.3), 0.5)
		"cider":
			for k in 3:
				W.jar(tm, Vector3(-0.4 + k * 0.26, 0, 0.3), "stone_warm", 1.4)
			W.basket(tm, Vector3(0.42, 0, 0.32), "apples", rng, 0.9)
		"adventurer":
			W.backpack(tm, Vector3(-0.25, 0, 0.26), 0, rng)
			W.boots(tm, Vector3(0.12, 0, 0.3), 12)
			W.spear_bundle(tm, Vector3(0.42, 0, 0.26), rng, 3)
		"musician":
			Char._drum(tm, Vector3(-0.25, 0, 0.32), 0.26, 0.46, "cloth_teal")
			W.lute(tm, Vector3(0.3, 0, 0.12), 0, 14)
		"cats":
			J.cushion(tm, Vector3(-0.2, 0.09, 0.32), Vector3(0.6, 0.17, 0.5), "cloth_teal", 5, 0.4)
			Char._cat(tm, Vector3(-0.2, 0.15, 0.3), 25, "cloth_orange", false, 1.1)
			tm.lathe(Vector3(0.35, 0, 0.26), [Vector2(0, 0.012), Vector2(0.05, 0), Vector2(0.1, 0.035), Vector2(0.09, 0.037), Vector2(0.06, 0.018), Vector2(0, 0.018)], 12, "clay")
		"clocks":
			F.crate(tm, Vector3(-0.25, 0, 0.3), 0.5, 4)
			Char._gear(tm, Vector3(-0.25, 0.68, 0.3), 0.17, 12, "brass", 0.03)
			Char._gear(tm, Vector3(0.32, 0.26, 0.14), 0.24, 14, "copper", 0.04)
		_:
			W.sack(tm, Vector3(-0.25, 0, 0.3), 20)
			W.basket(tm, Vector3(0.3, 0, 0.3), "wool", rng)


# ---------------------------------------------------------------- towers

## Inside a tower: the floor with its opening, the stair on, windows let into the wall.
func _round_shell() -> void:
	var fl: Dictionary = b.flights[f - 1]
	Stairs.round_floor(b, y, fl, "floor_dark")
	var next: Dictionary = b.flights[f] if b.flights.size() > f else {}
	var top: float = b.floor_y(f + 1) - 0.15 if f < b.floors - 1 else b.top_y - 0.2
	Stairs.round_joists(b, top, next)
	if not next.is_empty():
		Stairs.build(b, next)
	for k: int in [f - 1, f] if f == 1 else [f]:
		for e: Array in b.upper_windows.get(k, []):
			_slit_inside(e[0], e[1], b.flights[k] if b.flights.size() > k else {})


## A slit from within: a splayed stone reveal and the sky in it, left out where the stair crosses it.
func _slit_inside(deg: float, h: float, fl: Dictionary) -> void:
	if not fl.is_empty():
		var t: float = (deg - fl.a0) / (fl.a1 - fl.a0)
		if t > -0.03 and t < 1.03 and absf(fl.y0 + fl.rise * t - h) < 0.75:
			return
	var r: float = (b.hw - b.T) * cos(PI / 18.0)
	tm.push(Transform3D(Basis(Vector3.UP, deg_to_rad(deg) + PI), Stairs._dir(deg) * r + Vector3(0, h, 0)))
	tm.box(Vector3(0, 0, 0.02), Vector3(0.42, 1.0, 0.03), "pane_cool", Vector3.ZERO, false)
	J.plank(tm, Vector3(0, 0, 0.045), Vector3(0.03, 1.0, 0.03), "wood_dark", 3)
	for sx: float in [-1.0, 1.0]:
		for k in 3:
			tm.hewn(Vector3(sx * (0.29 + 0.02 * (k % 2)), (k - 1) * 0.36, 0.03), Vector3(0.17, 0.35, 0.12), "stone_warm", Vector3.ZERO, false)
		tm.hewn(Vector3(0, sx * 0.60, 0.04), Vector3(0.78, 0.18, 0.14), "stone_warm", Vector3.ZERO, false)
	tm.pop()


## Something against the curved wall at `deg`: draw() with its back to the wall, its middle `off` in from it.
func ring(deg: float, off: float, draw: Callable) -> void:
	tm.push(Transform3D(Basis(Vector3.UP, deg_to_rad(deg) + PI), Stairs._dir(deg) * (b.hw - b.T - off) + Vector3(0, y, 0)))
	draw.call()
	tm.pop()


func _tower_room() -> void:
	# free wall: from where one steps off the stair (280, clear to 305) round past the door side to where the next one starts (410, clear from 382)
	lamp(Vector3(0, y + 2.3, 0), 1.2, 5.5)
	var mill: bool = b.spec.get("trade_look", "") == "miller"
	var hook := Vector3(-1.05, 0, 0.75) if mill else Vector3.ZERO      # the shaft stands in the middle
	var top: float = b.floor_y(f + 1) - 0.2 if f < b.floors - 1 else b.top_y - 0.25
	tm.tube([hook + Vector3(0, top, 0), hook + Vector3(0, y + 2.4, 0)], [0.008, 0.008], "iron", 4)
	F.lantern(tm, hook + Vector3(0, y + 2.32, 0), "lantern", 0.7)
	if mill:
		Things.mill_shaft(tm, y, b.floor_y(f + 1) - 0.1 if f < b.floors - 1 else b.top_y - 1.4)
	if f == 1:
		b.markers["Upstairs"] = Stairs.path(b, b.flights[0])[-1]
	if mill:
		if f == 1:
			_grain_floor()
		else:
			_mill_bed()
	else:
		match f:
			1: _archive()
			2: _ilse()
			_: _observatory()
	await Pace.rest("house: upstairs")


## A bed along the curve, as close to the wall as its corners go.
func _tower_bed(deg: float, blanket: String) -> void:
	ring(deg, 0.78, func() -> void: F.bed(tm, Vector3.ZERO, 90, blanket))
	var d := Stairs._dir(deg)
	b.markers["OwnerBed"] = d * (b.hw - b.T - 0.78) + Vector3(0, y, 0)
	b.markers["OwnerBedHead"] = b.markers["OwnerBed"] + Basis(Vector3.UP, deg_to_rad(deg) + PI) * Vector3(-1, 0, 0)
	b.markers["OwnerSpot"] = d * (0.45 if b.spec.get("trade_look", "") != "miller" else 0.8) + Vector3(0, y, 0)


## Sacks up here so that gravity does the carrying.
func _grain_floor() -> void:
	Tower.grain_tub(tm, y)
	Tower.sacks(tm, y, b.flights[f - 1].r0)
	Tower.crown_wheel(tm, Vector3(0, y + 2.6, 0), 0.92)
	Tower.hoist(tm, Vector3(0, y + 2.6, 0), 20.0, 0.92, b.hw - b.T + 0.05, y)
	for k: int in [0, 1, 5, 6]:
		var a := 311.0 + k * 9.5
		ring(a, 0.36 + 0.1 * (k % 2), func() -> void: W.sack(tm, Vector3.ZERO, k * 63.0, "sackcloth", 1.0 + 0.1 * (k % 3), k == 3))
	ring(339.0, 0.24, func() -> void: Tower.stone_dressing(tm))
	ring(380.0, 0.4, func() -> void: W.bucket(tm, Vector3.ZERO, false))


func _mill_bed() -> void:
	_tower_bed(345.0, "rug_red")
	ring(373.0, 0.42, func() -> void:
		F.stool(tm, Vector3.ZERO)
		W.candle(tm, Vector3(0, 0.5, 0), 0.16))
	ring(313.0, 0.36, func() -> void: F.chest(tm, Vector3.ZERO, 0))
	ring(311.0, 0.05, func() -> void: W.cloak_on_peg(tm, Vector3(0, 1.75, 0), 0, "cloth_oat"))
	ring(374.0, 0.05, func() -> void: W.hat_on_peg(tm, Vector3(0, 1.8, 0), 0))
	Things.mill_gears(tm, Vector3(0, b.top_y - 0.72, 0))
	Tower.brake(tm, Vector3(0, b.top_y - 0.72, 0), y)


func _archive() -> void:
	Tower.floor_map(tm, y)
	Tower.plan_chest(tm, y, b.flights[f - 1].r0, rng)
	Tower.drying(tm, y, b.hw - b.T, rng)
	for a: float in [317.0, 342.0, 367.0]:
		ring(a, 0.34, func() -> void: Things.scroll_rack(tm, 1.15, int(a)))
	ring(328.0, 1.0, func() -> void: W.basket(tm, Vector3(0, 0, 0), "scrolls", rng, 1.2))
	ring(356.0, 0.9, func() -> void: W.book_stack(tm, Vector3.ZERO, rng, 7))
	b.markers["PublicSpot"] = Vector3(0, y, 0)


func _ilse() -> void:
	_tower_bed(345.0, "rug_blue")
	ring(373.0, 0.45, func() -> void:
		F.stool(tm, Vector3.ZERO)
		W.candle(tm, Vector3(0.05, 0.5, 0), 0.18))
	ring(313.0, 0.36, func() -> void: F.chest(tm, Vector3.ZERO, 0, false))
	ring(311.0, 0.05, func() -> void: W.cloak_on_peg(tm, Vector3(0, 1.75, 0), 0, "cloth_crimson"))
	ring(370.0, 0.03, func() -> void: W.wall_sheet(tm, Vector3(0, 1.65, 0), 0, Vector2(0.6, 0.5), "parchment", true, rng))
	Tower.kit_for_the_road(tm, y, b.flights[f - 1].r0, rng)
	Tower.glider(tm, Vector3(-0.2, y + 2.72, -0.3), 25.0)
	# where everybody she has sold a map to said they were going, a thread for each
	var pins := []
	for k in 9:
		var a := 322.0 + k * 5.4
		var p: Vector3 = Stairs._dir(a) * float(b.hw - b.T - 0.045) + Vector3(0, y + 1.75 + 0.33 * sin(k * 2.3), 0)
		pins.append(p)
		tm.blob(p, Vector3.ONE * 0.016, "brass", 7, 5)
		if k % 2 == 0:
			ring(a, 0.02, func() -> void: W.wall_sheet(tm, Vector3(0, 1.72 + 0.1 * sin(k * 1.9), 0), 0, Vector2(0.44, 0.52), "parchment", true, rng))
	for k in 12:
		var p: Vector3 = pins[k * 5 % 9]
		var q: Vector3 = pins[(k * 5 + 2 + k % 3) % 9]
		tm.tube([p, (p + q) * 0.5 - Vector3((p + q).x, 0, (p + q).z).normalized() * 0.02, q], [0.003, 0.003, 0.003], "cloth_red", 4)
	F.rug(tm, Vector3(0, y, 0.1), Vector2(1.7, 1.3), "rug_blue", 8)


## The top room: the sky by night, the whole town by day.
func _observatory() -> void:
	Tower.star_floor(tm, y)
	Tower.star_corner(tm, y, b.flights[f - 1].r0, rng)
	Tower.orrery(tm, Vector3(0, y + 2.42, 0))
	ring(316.0, 0.5, func() -> void: Trade.globe(tm, Vector3.ZERO))
	ring(340.0, 0.52, func() -> void:
		F.table(tm, Vector3.ZERO, 0, Vector2(1.2, 0.68))
		tm.push_at(Vector3(0, 0.79, 0))
		W.open_book(tm, Vector3(-0.25, 0, 0), 5, 1.0, "book_blue")
		W.dividers(tm, Vector3(0.18, 0, 0.05), 25)
		W.candle(tm, Vector3(0.45, 0, -0.1), 0.16)
		tm.pop())
	ring(340.0, 1.18, func() -> void: F.stool(tm, Vector3.ZERO))
	for a: float in [310.0, 370.0]:
		ring(a, 0.06, func() -> void:
			tm.push_at(Vector3(0, 1.75, 0))
			Things.star_chart(tm, 0.36, int(a))
			tm.pop())
	ring(392.0, 0.55, func() -> void: Things.telescope(tm, Vector3.ZERO, 200.0, 0.85))
