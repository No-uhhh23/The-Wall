extends RefCounted
## The rooms one can add to the manor (Homestead.ROOMS): colours, furniture, where the chests go and what is
## on show. plan() only reckons places, so they stay the same whatever is built beside the room: the save
## keeps shown things by their number. Frame: the house's own (manor_house.gd). No class_name: preload it.

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const Trophies := preload("res://scripts/housing/trophies.gd")
const J := preload("res://scripts/outpost/town/joinery.gd")
const F := preload("res://scripts/outpost/town/town_furniture.gd")
const W := preload("res://scripts/outpost/town/town_wares.gd")
const SEEN := 24.0           # metres: things on show
## kind -> [wall, panelling, floor]
const LOOK := {
	"": ["limewash", "wood", "floor"],
	"armor": ["limewash_sky", "boards_grey", "floor_stone"],
	"weapons": ["limewash_ochre", "wood_dark", "floor_dark"],
	"relics": ["plaster_lilac", "wood_dark", "floor_stone"],
	"trophies": ["limewash_ochre", "wood_dark", "floor_dark"],
	"great_hall": ["limewash", "wood", "floor"],
	"library": ["limewash_sage", "wood_dark", "floor_dark"],
	"bedchamber": ["limewash_rose", "wood", "floor"],
	"garden_room": ["limewash_sage", "boards_green", "floor_stone"],
}
## How far apart things stand along the walls, and how far off them.
const SPACING := {"armor": [1.25, 0.5], "weapons": [1.3, 0.02], "relics": [1.45, 0.45], "trophies": [1.6, 0.0], "library": [1.75, 0.0]}
const CHEST_KINDS := {"armor": "footlocker", "weapons": "trunk", "relics": "ornate", "trophies": "trunk", "great_hall": "traveller", "library": "traveller", "bedchamber": "ornate", "garden_room": "hamper"}


static func wall_of(kind: String, cottage := false) -> String:
	return "boards" if cottage else LOOK[kind][0]


static func panel_of(kind: String) -> String:
	return LOOK[kind][1]


static func floor_of(kind: String) -> String:
	return LOOK[kind][2]


## Rooms that need their walls more than their windows.
static func wants_walls(kind: String) -> bool:
	return kind in ["weapons", "trophies", "library"]


## {rect, y, chests: [4 places], places: [where things are shown], walls: [places left along the walls]}
## A place: origin on the floor, +Z into the room.
static func plan(kind: String, rect: Rect2, y: float, doors: Array, windows: Array) -> Dictionary:
	var spot: Array = SPACING.get(kind, [1.5, 0.45])
	var out := {"rect": rect, "y": y, "chests": [], "places": [], "walls": []}
	var c := rect.get_center()
	# the chests: one in every corner, moved along its wall when a doorway is there
	for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		for far: float in [0.75, 1.9, 3.0]:
			var p := Vector2(c.x + q.x * (rect.size.x * 0.5 - far), c.y + q.y * (rect.size.y * 0.5 - 0.42))
			if doors.all(func(d: Vector2) -> bool: return d.distance_to(p) > 1.35):
				out.chests.append(_facing(p, Vector2(0, -q.y), y))
				break
	# along the walls: [corner, direction, length, into the room]
	for w: Array in [[rect.position, Vector2(1, 0), rect.size.x, Vector2(0, 1)], [Vector2(rect.position.x, rect.end.y), Vector2(1, 0), rect.size.x, Vector2(0, -1)],
			[rect.position, Vector2(0, 1), rect.size.y, Vector2(1, 0)], [Vector2(rect.end.x, rect.position.y), Vector2(0, 1), rect.size.y, Vector2(-1, 0)]]:
		var from := 1.5 if w[1].x != 0.0 else 1.35
		var n := int((w[2] - 2.0 * from) / spot[0]) + 1
		for k in n:
			var u: float = w[2] * 0.5 + (k - (n - 1) * 0.5) * spot[0]
			var p: Vector2 = w[0] + w[1] * u + w[3] * spot[1]
			if doors.any(func(d: Vector2) -> bool: return absf((d - p).dot(w[1])) < 1.2 and absf((d - p).dot(w[3])) < 1.0):
				continue
			if out.chests.any(func(t: Transform3D) -> bool: return Vector2(t.origin.x, t.origin.z).distance_to(p + w[3] * maxf(0.42 - spot[1], 0.0)) < 1.0):
				continue
			if wants_walls(kind) and windows.any(func(v: Vector2) -> bool: return absf((v - p).dot(w[1])) < 1.15 and absf((v - p).dot(w[3])) < 1.0):
				continue
			out.walls.append(_facing(p, w[3], y))
	match kind:
		"armor", "relics":
			out.places = out.walls
			# a row down the middle, turned to either side in turns
			var long := Vector2(1, 0) if rect.size.x > rect.size.y else Vector2(0, 1)
			var room := maxf(rect.size.x, rect.size.y) - 4.6
			var n := int(room / 1.9) + 1
			for k in n:
				var side := Vector2(long.y, long.x) * (1.0 if k % 2 else -1.0)
				out.places.append(_facing(c + long * ((k - (n - 1) * 0.5) * 1.9), side, y))
		"weapons":
			out.places = out.walls
	return out


static func _facing(p: Vector2, into: Vector2, y: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, atan2(into.x, into.y)), Vector3(p.x, y, p.y))


## Everything in the room that never changes. `house`: manor_house.gd at work.
static func furnish(house, kind: String, p: Dictionary, seed_value: int) -> void:
	var tm: TownMesh = house.inside
	var rect: Rect2 = p.rect
	var y: float = p.y
	var c := Vector3(rect.get_center().x, y, rect.get_center().y)
	var long_x := rect.size.x > rect.size.y
	var turn := 0.0 if long_x else 90.0
	var r := J.dice(seed_value)
	var ceiling: float = (house.EAVES if y > 1.0 else house.H1) - 0.95
	if kind == "":
		# the builders have been, the joiners haven't
		for k in 5:
			J.plank(tm, c + Vector3(r.randf_range(-0.1, 0.1), 0.05 + 0.055 * k, (k % 2) * 0.24 - 0.12), Vector3(2.6, 0.05, 0.22), "wood", k)
		F.crate(tm, c + Vector3(1.9, 0, 0.7), 0.6, 20.0)
		return
	for s: float in ([-1.0, 1.0] if maxf(rect.size.x, rect.size.y) > 8.8 else [0.0]):
		var off := Vector3(s, 0, 0) if long_x else Vector3(0, 0, s)
		off *= maxf(rect.size.x, rect.size.y) * 0.25
		F.candle_ring(tm, Vector3(c.x, ceiling, c.z) + off, 0.5)
		house.lights.append([Vector3(c.x, ceiling + 0.15, c.z) + off, Color(1.0, 0.78, 0.5) if kind != "relics" else Color(0.95, 0.8, 0.72), 1.35, 7.5])
	for t: Transform3D in p.chests:      # a low stand in every corner, waiting for its chest
		tm.push(t)
		for z: float in [-0.2, 0.2]:
			tm.box(Vector3(0, 0.03, z), Vector3(1.16, 0.06, 0.1), "wood_dark", Vector3.ZERO, false)
		for k in 3:
			J.plank(tm, Vector3(0, 0.08, (k - 1) * 0.21), Vector3(1.24, 0.04, 0.2), "wood", k)
		tm.pop()
	match kind:
		"armor":
			for t: Transform3D in p.places:
				_stand(tm, t)
		"weapons":
			for i in p.places.size():
				_board(tm, p.places[i], i)
			F.rug(tm, c, Vector2(4.2, 2.4), "rug_red", turn)
			F.table(tm, c, turn, Vector2(2.2, 0.95))
			W.candle(tm, c + Vector3(0.1, 0.8, 0.1), 0.18)
		"relics":
			for t: Transform3D in p.places:
				_plinth(tm, t)
		"trophies":
			F.rug(tm, c, Vector2(4.6, 2.6), "rug_red", turn)
			for s: float in [-1.0, 1.0]:
				var b := Vector3(0, 0, s * 1.0) if long_x else Vector3(s * 1.0, 0, 0)
				F.bench(tm, c + b, turn, 2.2)
		"great_hall":
			var size := maxf(rect.size.x, rect.size.y)
			var length := minf(size - 4.4, 5.6)
			F.rug(tm, c, Vector2(length + 1.6, 3.0), "rug_red", turn)
			var n := 2 if length > 3.4 else 1
			for k in n:
				var off := (k - (n - 1) * 0.5) * length / n
				var o := Vector3(off, 0, 0) if long_x else Vector3(0, 0, off)
				F.table(tm, c + o, turn, Vector2(length / n + 0.02, 1.05))
				for s: float in [-1.0, 1.0]:
					F.bench(tm, c + o + (Vector3(0, 0, s) if long_x else Vector3(s, 0, 0)) * 0.95, turn + (0.0 if s > 0.0 else 180.0), length / n - 0.2)
				for m in 3:
					var a := (m - 1) * 0.7
					var on := c + o + Vector3(0, 0.79, 0)
					W.goblet(tm, on + (Vector3(a, 0, 0.3) if long_x else Vector3(0.3, 0, a)))
					W.candle(tm, on + (Vector3(a + 0.3, 0, 0) if long_x else Vector3(0, 0, a + 0.3)), 0.16)
			_fire(house, p, 2.2)
		"library":
			for i in p.walls.size():
				var t: Transform3D = p.walls[i]
				F.shelf(tm, t.origin, rad_to_deg(t.basis.get_euler().y), 1.6, "books", r)
			F.rug(tm, c, Vector2(4.0, 3.0), "rug_green", turn)
			F.map_table(tm, c, turn)
			F.chair(tm, c + (Vector3(0, 0, 1.25) if long_x else Vector3(1.25, 0, 0)), 180.0 if long_x else -90.0)
		"bedchamber":
			var t := _best_wall(p, Vector3.ZERO)
			F.bed(tm, t * Vector3(0, 0, 0.75), rad_to_deg(t.basis.get_euler().y), "rug_blue", true)
			p["bed"] = t * Vector3(0, 0, 0.75)
			F.rug(tm, t * Vector3(0, 0, 2.6), Vector2(3.0, 2.0), "rug_blue", rad_to_deg(t.basis.get_euler().y))
			_fire(house, p, 1.7, t.origin)
			var k := 0
			for q: Transform3D in p.walls:
				if q.origin.distance_to(t.origin) < 1.7 or q.origin.distance_to(p.get("fire", Vector3.INF)) < 2.2:
					continue
				if k == 0:
					F.shelf(tm, q * Vector3(0, 0, -0.43), rad_to_deg(q.basis.get_euler().y), 1.3, "books", r)
				elif k % 3 == 1:
					F.pot_plant(tm, q.origin)
				k += 1
		"garden_room":
			var i := 0
			for q: Transform3D in p.walls:
				if i % 4 == 3:
					F.bench(tm, q.origin, rad_to_deg(q.basis.get_euler().y), 1.3)
				else:
					F.pot_plant(tm, q.origin, ["leaf", "leaf_blossom", "leaf_gold"][i % 3])
				i += 1
			for s: float in [-1.0, 0.0, 1.0]:      # a planting bench down the middle
				var o := Vector3(s * 0.85, 0, 0) if long_x else Vector3(0, 0, s * 0.85)
				F.pot_plant(tm, c + o + Vector3(0, 0.8, 0), ["leaf_blossom", "leaf", "leaf_gold"][int(s) + 1])
			F.table(tm, c, turn, Vector2(2.6, 0.9))


## The wall place nearest the middle of a long wall and farthest from the doors' side.
static func _best_wall(p: Dictionary, away: Vector3) -> Transform3D:
	var c: Vector2 = (p.rect as Rect2).get_center()
	var best := Transform3D(Basis(), Vector3(c.x, p.y, c.y))
	var score := -INF
	for t: Transform3D in p.walls:
		# with room to both sides, looking down the length of the room
		var side := absf(t.basis.x.dot(t.origin - Vector3(c.x, p.y, c.y)))
		var s := -side
		if away != Vector3.ZERO:
			s += minf(t.origin.distance_to(away), 5.0) * 1.5
		if s > score:
			score = s
			best = t
	return best


static func _fire(house, p: Dictionary, wide: float, away := Vector3.ZERO) -> void:
	var t := _best_wall(p, away)
	var off := 0.45      # the plan's distance from the wall
	var at := t * Vector3(0, 0, -off)
	p["fire"] = t.origin
	house.lights.append([F.fireplace(house.inside, at, rad_to_deg(t.basis.get_euler().y), wide), Color(1.0, 0.55, 0.25), 1.7, 6.5])


# ---------------------------------------------------------------- what things are shown on

## A turned stand with a crossbar for shoulders.
static func _stand(tm: TownMesh, t: Transform3D) -> void:
	tm.push(t)
	J.stamp(tm, "manor/stand", Transform3D.IDENTITY, 0, func(m: TownMesh) -> void:
		J.turned(m, Vector3.ZERO, [Vector2(0, 0), Vector2(0.33, 0), Vector2(0.34, 0.04), Vector2(0.3, 0.07), Vector2(0.11, 0.09), Vector2(0.045, 0.13), Vector2(0.034, 0.5), Vector2(0.034, 1.66), Vector2(0.06, 1.7), Vector2(0.0, 1.76)], 16, "wood_dark")
		J.beam(m, Vector3(-0.2, 1.38, 0), Vector3(0.2, 1.38, 0), 0.05, 0.05, "wood_dark", 3))
	tm.add_shape(TownMesh.cyl_shape(0.3, 1.8), Transform3D(Basis(), Vector3(0, 0.9, 0)), "wood")
	tm.pop()


## A felt-backed board on the wall with two pegs.
static func _board(tm: TownMesh, t: Transform3D, i: int) -> void:
	tm.push(t)
	tm.box(Vector3(0, 1.62, 0.05), Vector3(1.08, 1.9, 0.05), "cloth_deep_wine" if i % 2 else "cloth_oat", Vector3.ZERO, false)
	for s: float in [-1.0, 1.0]:
		tm.box(Vector3(s * 0.55, 1.62, 0.06), Vector3(0.07, 2.0, 0.08), "wood_dark", Vector3.ZERO, false)
		tm.box(Vector3(0, 1.62 + s * 0.96, 0.06), Vector3(1.17, 0.08, 0.09), "wood_dark", Vector3.ZERO, false)
		tm.cyl(Vector3(s * 0.12, 1.66, 0.08), 0.016, 0.06, "brass", 8)
	tm.pop()


static func _plinth(tm: TownMesh, t: Transform3D) -> void:
	tm.push(t)
	J.stamp(tm, "manor/plinth", Transform3D.IDENTITY, 0, func(m: TownMesh) -> void:
		m.hewn(Vector3(0, 0.07, 0), Vector3(0.62, 0.14, 0.62), "minster_step", Vector3.ZERO, false)
		m.hewn(Vector3(0, 0.52, 0), Vector3(0.44, 0.78, 0.44), "minster_in", Vector3.ZERO, false)
		m.hewn(Vector3(0, 0.96, 0), Vector3(0.58, 0.1, 0.58), "minster_step", Vector3.ZERO, false)
		m.box(Vector3(0, 1.02, 0), Vector3(0.42, 0.02, 0.42), "cloth_deep_wine", Vector3.ZERO, false))
	tm.add_shape(TownMesh.box_shape(Vector3(0.6, 1.0, 0.6)), Transform3D(Basis(), Vector3(0, 0.5, 0)), "stone")
	tm.pop()


# ---------------------------------------------------------------- what the player put there

## Chests and shown things of one room, as a node of their own (rebuilt when they change). Await it.
## The old ones stay until the new ones are ready, so nothing blinks.
static func show(root: Node3D, slot: String, p: Dictionary) -> void:
	var old := root.get_node_or_null("Shown_" + slot)
	if old:
		old.name = "Old_" + slot
	var on := Node3D.new()
	on.name = "Shown_" + slot
	on.visible = false
	root.add_child(on)
	await _fill(on, slot, p)
	if is_instance_valid(old):
		old.queue_free()
	if is_instance_valid(on):
		on.visible = true


static func _fill(on: Node3D, slot: String, p: Dictionary) -> void:
	var room := Homestead.room(slot)
	if room.is_empty():
		return
	for k in mini(int(room.chests), p.chests.size()):
		var c := Node3D.new()
		c.name = "Chest%d" % k
		c.transform = (p.chests[k] as Transform3D).translated_local(Vector3(0, 0.1, 0))
		on.add_child(c)
		await chest(c, CHEST_KINDS[room.kind], hash(slot) + k)
		if not is_instance_valid(on) or not on.is_inside_tree():
			return
	if room.kind == "trophies":
		await _heads(on, p)
		return
	var body: CharacterLook = null
	if room.kind == "armor" and not room.shown.is_empty():
		body = _body(on)
	for key: String in room.shown:
		if int(key) >= p.places.size():
			continue
		var t: Transform3D = p.places[int(key)]
		for thing: Node3D in _things(room.kind, room.shown[key], body):
			var stand := Node3D.new()
			stand.transform = t
			on.add_child(stand)
			stand.add_child(thing)
			_only_near(thing)
		await Pace.rest("manor: a thing on show")
		if not is_instance_valid(on) or not on.is_inside_tree():
			return
	if body:
		body.free()


## A chest that opens, with something to bump into.
static func chest(on: Node3D, kind: String, seed_value: int) -> void:
	var info: Dictionary = await ChestModels.make_beside(on, kind, seed_value)
	if info.is_empty():
		return
	on.set_meta("lid", info.pivot)
	on.set_meta("open", info.open)
	var body := StaticBody3D.new()
	var s := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(1.0, 0.75, 0.62)
	s.shape = b
	s.position.y = 0.37
	body.add_child(s)
	on.add_child(body)
	_only_near(on)


static func _only_near(n: Node) -> void:
	for g: Node in n.find_children("*", "GeometryInstance3D", true, false):
		g.visibility_range_end = SEEN
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _things(kind: String, ids: Array, body: CharacterLook) -> Array:
	var out := []
	match kind:
		"armor":
			out = _suit(ids, body)
		"weapons":
			for id: String in ids:
				var w := ItemVisuals.build(id)
				if w:
					_hang(w)
					out.append(w)
		"relics":
			for id: String in ids:
				var m := LootModels.build(StringName(id))
				var box := LootModels.bounds(m)
				var s := minf(0.42 / maxf(maxf(box.size.x, box.size.z), 0.01), 0.55 / maxf(box.size.y, 0.01))
				m.scale *= s
				m.position = Vector3(0, 1.03, 0) - Vector3(box.get_center().x, box.position.y, box.get_center().z) * s
				out.append(m)
	return out


## The body that suits are fitted on before they go to their stands. Not to be seen.
static func _body(on: Node3D) -> CharacterLook:
	var look := CharacterLook.new()
	look.sex = "male"
	look.class_id = "metal"
	look.show_cloak = false
	look.animate = false
	look.visible = false
	on.add_child(look)
	look.rebuild()
	return look


## The pieces of one suit in the shape they are worn.
static func _suit(ids: Array, look: CharacterLook) -> Array:
	var out := []
	for id: String in ids:
		var it := ItemCatalog.get_item(StringName(id))
		if it.is_empty():
			continue
		for n: Node3D in ArmorBuilder.build(it, look):
			var xf := ItemVisuals._local_to(n, look)
			n.get_parent().remove_child(n)
			n.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0.07, 0)) * xf      # people look along -Z
			for c: Node in n.get_children():
				if c is MeshInstance3D:
					c.skin = null
					c.skeleton = NodePath()
			out.append(n)
	return out


## Hangs a weapon on its board: long ones upright or aslant, always inside the frame.
static func _hang(w: Node3D) -> void:
	var box: AABB = w.get_meta("aabb", ItemVisuals.bounds(w))
	# its longest side goes up, its thinnest side to the wall
	var up := box.size.max_axis_index()
	var thin := box.size.min_axis_index()
	if thin == up:
		thin = (up + 1) % 3
	var a := Vector3.ZERO
	a[up] = 1.0
	var b := Vector3.ZERO
	b[thin] = 1.0
	var from := Basis(a.cross(b), a, b)      # columns: where the wall's x, y, z are in the weapon
	var turn := from.transposed()
	var s := minf(1.0, 1.75 / maxf(box.size[up], 0.01))
	var lean := Basis(Vector3.BACK, deg_to_rad(18.0 if box.size[up] * s < 1.35 else 0.0))
	var basis := (lean * turn).scaled(Vector3.ONE * s)
	w.transform = Transform3D(basis, Vector3(0, 1.62, 0.1 + box.size[thin] * s * 0.5) - basis * box.get_center())


static func _heads(on: Node3D, p: Dictionary) -> void:
	var ids: Array = Trophies.won(PlayerData.bosses_slain).slice(0, p.walls.size())
	var heads := {}
	await Pace.on_worker(func() -> void:
		for id: String in ids:
			heads[id] = load(Trophies.DIR + id + ".res"), "manor: trophies")
	for i in ids.size():
		if not is_instance_valid(on) or not on.is_inside_tree():
			return
		var hook: Transform3D = (p.walls[i] as Transform3D) * Transform3D(Basis.from_scale(Vector3.ONE * 1.45), Vector3(0, 1.95, 0.02))
		var board := MeshInstance3D.new()
		board.mesh = Trophies.shield()
		board.transform = hook
		on.add_child(board)
		var t := Trophies.make(ids[i], heads[ids[i]])
		t.transform = hook
		on.add_child(t)
		_only_near(on)
		await Pace.rest("manor: one trophy")
