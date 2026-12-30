extends RefCounted
## Builds the manor from Homestead's state: walls, floors, roofs, stairs and the hall. What fills the rooms:
## manor_rooms.gd. Frame: origin in the middle of the finished house on the ground, front door on +Z.
##
## The finished house is 22 x 16 m. Ground floor: the hall in front (the cottage you start with), a wing on
## each side of it and two rooms behind. Upstairs: the landing over the hall, two wings, one room at the back.
## Every wall between two rooms is drawn once and has a doorway if one of them is the hall or landing.
## No class_name on purpose: preload it.

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const StreetArt := preload("res://scripts/outpost/town/street_art.gd")
const DoorDesigns := preload("res://scripts/outpost/town/doors/door_designs.gd")
const Rooms := preload("res://scripts/housing/manor_rooms.gd")
const J := preload("res://scripts/outpost/town/joinery.gd")
const F := preload("res://scripts/outpost/town/town_furniture.gd")
const Dress := preload("res://scripts/housing/manor_dress.gd")
const Front := preload("res://scripts/housing/manor_front.gd")
const Sight := preload("res://scripts/housing/manor_sight.gd")
const T := 0.35              # wall thickness (TownDoor is made for it)
const FLOOR := 0.06          # top of the ground floor
const H1 := 3.6              # ceiling downstairs
const UP := 3.8              # top of the upper floor
const H2 := 3.2              # height of the upper walls
const EAVES := UP + H2
const CEIL := EAVES - 0.24   # the boards one sees upstairs, just under the roof's own
const SHUTTER_CLEAR := 2.27  # from the middle of a door to the middle of the next window
const DOOR_Z := 0.75         # the doorways into the wings
const DOOR_X := 1.75         # ... and into the rooms behind the hall
const STAIR := {"x0": -3.32, "x1": -2.05, "z0": 1.75, "z1": 6.75}      # foot at z0
const CELLS := {             # [x, z, width, depth]
	"hall": Rect2(-3.5, -1, 7, 9), "west": Rect2(-11, -1, 7.5, 9), "east": Rect2(3.5, -1, 7.5, 9),
	"northwest": Rect2(-11, -8, 11, 7), "northeast": Rect2(0, -8, 11, 7),
	"landing": Rect2(-3.5, -1, 7, 9), "up_west": Rect2(-11, -8, 7.5, 16), "up_east": Rect2(3.5, -8, 7.5, 16),
	"up_north": Rect2(-3.5, -8, 7, 7),
}
## [the rooms it parts ("" = outdoors), from, to, a doorway: metres from `from`, 0 = none, -1 = the front door]
const WALLS := [
	["hall", "west", Vector2(-3.5, 8), Vector2(-3.5, -1), 8.0 - DOOR_Z], ["east", "hall", Vector2(3.5, 8), Vector2(3.5, -1), 8.0 - DOOR_Z],
	["northwest", "hall", Vector2(-3.5, -1), Vector2(0, -1), 3.5 - DOOR_X], ["northeast", "hall", Vector2(0, -1), Vector2(3.5, -1), DOOR_X],
	["hall", "", Vector2(-3.5, 8), Vector2(3.5, 8), -1.0],
	["west", "", Vector2(-11, 8), Vector2(-3.5, 8), 0.0], ["", "west", Vector2(-11, 8), Vector2(-11, -1), 0.0], ["northwest", "west", Vector2(-11, -1), Vector2(-3.5, -1), 0.0],
	["east", "", Vector2(3.5, 8), Vector2(11, 8), 0.0], ["east", "", Vector2(11, 8), Vector2(11, -1), 0.0], ["northeast", "east", Vector2(3.5, -1), Vector2(11, -1), 0.0],
	["", "northwest", Vector2(-11, -1), Vector2(-11, -8), 0.0], ["", "northwest", Vector2(-11, -8), Vector2(0, -8), 0.0], ["northwest", "northeast", Vector2(0, -8), Vector2(0, -1), 0.0],
	["northeast", "", Vector2(11, -1), Vector2(11, -8), 0.0], ["", "northeast", Vector2(0, -8), Vector2(11, -8), 0.0],
]
const WALLS_UP := [
	["landing", "up_west", Vector2(-3.5, 8), Vector2(-3.5, -1), 8.0 - DOOR_Z], ["up_east", "landing", Vector2(3.5, 8), Vector2(3.5, -1), 8.0 - DOOR_Z],
	["up_north", "landing", Vector2(-3.5, -1), Vector2(3.5, -1), 3.5],
	["landing", "", Vector2(-3.5, 8), Vector2(3.5, 8), -1.0], ["up_west", "", Vector2(-11, 8), Vector2(-3.5, 8), 0.0], ["up_east", "", Vector2(3.5, 8), Vector2(11, 8), 0.0],
	["", "up_west", Vector2(-11, 8), Vector2(-11, -8), 0.0], ["up_east", "", Vector2(11, 8), Vector2(11, -8), 0.0],
	["", "up_west", Vector2(-11, -8), Vector2(-3.5, -8), 0.0], ["", "up_north", Vector2(-3.5, -8), Vector2(3.5, -8), 0.0], ["", "up_east", Vector2(3.5, -8), Vector2(11, -8), 0.0],
	["up_north", "up_west", Vector2(-3.5, -1), Vector2(-3.5, -8), 0.0], ["up_east", "up_north", Vector2(3.5, -1), Vector2(3.5, -8), 0.0],
]
## How each manor is built once it is more than the cottage.
const STYLES := {
	"slate": {"wall": "stone", "upper": "render_cream", "roof": "slate_dressed", "shutter": "shutter_slate", "paint": 1},
	"moss": {"wall": "stone_warm", "upper": "render_sage", "roof": "shingle_moss", "shutter": "shutter_moss", "paint": 2},
	"ochre": {"wall": "stone_warm", "upper": "render_ochre", "roof": "shingle_red", "shutter": "shutter_clay", "paint": 0},
	"keep": {"wall": "stone", "upper": "stone_warm", "roof": "shingle_ochre", "shutter": "shutter_bare", "paint": 3},
	"rose": {"wall": "stone_warm", "upper": "render_rose", "roof": "shingle_plum", "shutter": "shutter_moss", "paint": 4},
	"blue": {"wall": "stone", "upper": "render_sky", "roof": "shingle_blue", "shutter": "shutter_slate", "paint": 1},
	"plum": {"wall": "stone_warm", "upper": "render_cream", "roof": "shingle_teal", "shutter": "shutter_clay", "paint": 5},
}
const COTTAGE := {"wall": "boards_barn", "upper": "boards_barn", "roof": "thatch", "shutter": "shutter_bare", "paint": 0}

var tm := TownMesh.new()          # what the sun sees
var yard := TownMesh.new()        # small things out of doors that throw no shadow of their own
var inside := TownMesh.new()      # floors, wall linings, the hall and the landing
var rooms := {}                   # room -> TownMesh of what stands in it (manor_sight.gd draws those one can see)
var root: Node3D
var style: Dictionary
var have: Array = []              # the ground floor's rooms that stand, "hall" always
var upper := false
var lights: Array = []            # [place, colour, energy, range]
var plans := {}                   # room -> what Rooms.plan() says of it
var windows := {}                 # room -> [places of its windows on the floor]
var back := ""                    # the room the back door leads out of
var hall_bed := Vector3.ZERO
var hall_trunk := Transform3D.IDENTITY
var hall_desk := Vector3.ZERO


## Draws the whole house under `p_root`. Await it: false if p_root went away meanwhile.
func build(p_root: Node3D) -> bool:
	root = p_root
	have = ["hall"] + Homestead.GROUND.filter(func(s: String) -> bool: return Homestead.rooms().has(s))
	upper = Homestead.has_upper()
	style = COTTAGE if have.size() == 1 else STYLES[Homestead.plot_info().style]
	back = _back_room(have, _kind)
	for w: Array in WALLS:
		_wall_between(w, have, 0.0, H1, style.wall)
	await Pace.rest("manor: walls")
	for r: String in have:
		_floor(CELLS[r], FLOOR, Rooms.floor_of(_kind(r)))
		_ceiling(CELLS[r], H1, upper and r == "hall")
	await Pace.rest("manor: floors")
	if upper:
		var all := ["landing"] + Homestead.UPSTAIRS
		_upper_floor()
		for w: Array in WALLS_UP:
			_wall_between(w, all, UP, H2, style.upper)
		for r: String in all:
			_ceiling(CELLS[r], CEIL, false)
		_timber_frame()
		_stairs()
		await Pace.rest("manor: upstairs")
	_corners()
	_roofs()
	await Pace.rest("manor: roofs")
	_plinth_and_porch()
	if have.size() > 1:
		Front.dress(self)
	await Pace.rest("manor: front")
	_hall()
	if have.size() > 1:
		Dress.hall(self, [[hall_bed, 1.0, false], [Vector3(3.3, FLOOR, 3.2), 1.05, true], [hall_trunk.origin, 0.75, false]] + ([[Vector3(-3.3, FLOOR, 2.6), 1.2, true], [Vector3(-3.3, FLOOR, 4.6), 1.2, true], [Vector3(-3.3, FLOOR, 6.4), 1.0, true]] if upper else []))
	if upper:
		Dress.landing(self)
	await Pace.rest("manor: hall")
	for r: String in have + (Homestead.UPSTAIRS if upper else []):
		if r == "hall":
			continue
		var cell: Rect2 = CELLS[r]
		plans[r] = Rooms.plan(_kind(r), cell.grow(-T * 0.5), UP if r in Homestead.UPSTAIRS else FLOOR, _doorways(r), windows.get(r, []), [_back_door()] if r == back else [])
		rooms[r] = TownMesh.new()
		Rooms.furnish(self, r, _kind(r), plans[r], hash(r))
		await Pace.rest("manor: room")
	if not is_instance_valid(root):
		return false
	tm.one_shadow = true
	await tm.commit_paced(root, "Mesh", true, 45.0)
	if not is_instance_valid(root):
		return false
	var garden: MeshInstance3D = await yard.commit_paced(root, "MeshYard", false, 30.0)
	if not is_instance_valid(root):
		return false
	if garden:
		garden.visibility_range_end = 60.0
	var sight := Sight.new()
	sight.setup(self)
	for r: String in ["hall"] + rooms.keys():
		var on := root
		if r != "hall":
			on = Node3D.new()
			on.name = "In_" + r
			root.add_child(on)
			sight.parts[r] = on
		var mi: MeshInstance3D = await (inside if r == "hall" else rooms[r] as TownMesh).commit_paced(on, "MeshInside", false, 25.0)
		if not is_instance_valid(root):
			sight.free()
			return false
		if mi:
			mi.visibility_range_end = 45.0
		if r != "hall":      # behind walls no pot needs a shadow from the sun
			for g: GeometryInstance3D in on.find_children("*", "GeometryInstance3D", true, false):
				g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(sight)
	var look := DoorDesigns.look("" if have.size() > 1 else "woodcutter", Homestead.plot_info().name)
	if have.size() > 1:
		look.paint = DoorDesigns.PAINTS[style.paint]
	TownDoor.make(root, "Door", Transform3D(Basis.IDENTITY, Vector3(0, 0, 8.0 + T * 0.5)), look, {"swing": 88.0})
	if upper:
		TownDoor.make(root, "BalconyDoor", Transform3D(Basis.IDENTITY, Vector3(0, UP, 8.0 + T * 0.5)), look, {"swing": 88.0, "h": 2.4, "top": 2.5})
	if back != "":
		var out := _back_door()
		TownDoor.make(root, "BackDoor", Transform3D(Basis(Vector3.UP, PI), Vector3(out.x, 0, out.y - T * 0.5)), look, {"swing": 88.0})
	for l: Array in lights:
		var o := OmniLight3D.new()
		o.position = l[0]
		o.light_color = l[1]
		o.light_energy = l[2]
		o.omni_range = l[3]
		o.omni_attenuation = 1.2
		o.distance_fade_enabled = true
		o.distance_fade_begin = 32.0
		o.distance_fade_length = 8.0
		root.add_child(o)
	return true


static func _kind(slot: String) -> String:
	return Homestead.room(slot).get("kind", "")


## The back door goes to whichever room behind the hall needs its walls least. "": none of them stands.
static func _back_room(standing: Array, kind: Callable) -> String:
	var best := ""
	for r: String in ["northwest", "northeast"]:
		if r in standing and (best == "" or Rooms.minds_door(kind.call(r)) < Rooms.minds_door(kind.call(best))):
			best = r
	return best


## In line with the doorway from the hall, so one sees the garden through the house.
func _back_door() -> Vector2:
	return Vector2(-DOOR_X if back == "northwest" else DOOR_X, -8.0)


## Which of the house's rooms a spot is in (its own frame), or "".
func room_at(p: Vector3) -> String:
	for r: String in (["landing"] + Homestead.UPSTAIRS if p.y > H1 - 0.4 else have):
		if (CELLS[r] as Rect2).has_point(Vector2(p.x, p.z)) and (p.y < H1 or upper):
			return r
	return ""


## The doorways of a room, as places on the floor.
static func _doorways(r: String) -> Array:
	var out := []
	for w: Array in WALLS + WALLS_UP:
		if r in [w[0], w[1]] and w[4] > 0.0:
			out.append((w[2] as Vector2).move_toward(w[3], w[4]))
	return out


# ---------------------------------------------------------------- walls

func _wall_between(w: Array, standing: Array, y0: float, h: float, mat: String) -> void:
	var sides := _sides(w)
	var left: String = sides[0] if sides[0] in standing else ""
	var right: String = sides[1] if sides[1] in standing else ""
	if left == "" and right == "":
		return
	var a: Vector2 = w[2]
	var b: Vector2 = w[3]
	var out := left == "" or right == ""
	var length := a.distance_to(b)
	# local x runs from a to b, so local +Z is on the right hand
	var dir := (b - a) / length
	var at := Transform3D(Basis(Vector3(dir.x, 0, dir.y), Vector3.UP, Vector3(-dir.y, 0, dir.x)), Vector3(a.x, y0, a.y))
	var holes := []
	if w[4] < 0.0:
		holes.append([length * 0.5, 1.9, 0.0, 2.75 if y0 == 0.0 else 2.5, "front"])
	elif w[4] > 0.0 and not out:
		holes.append([w[4], 1.3, 0.0, 2.35, "arch"])
	if out:
		var inner := left if left != "" else right
		if inner == back and y0 == 0.0 and a.y == -8.0 and b.y == -8.0:
			holes.append([_back_door().distance_to(a), 1.9, 0.0, 2.75, "back"])
		var n := maxi(1, int(length / 2.6))
		if Rooms.wants_walls(_kind(inner)):
			n = maxi(1, int(length / 5.0))
		for k in n:
			var u := (k + 0.5) * length / n
			if holes.any(func(o: Array) -> bool: return absf(u - o[0]) < o[1] * 0.5 + 0.75):
				continue
			for o: Array in holes:      # its shutter folds back beside the door, not into it: an open door would cut through
				if o[4] in ["front", "back"] and absf(u - o[0]) < SHUTTER_CLEAR and absf(o[0] + signf(u - o[0]) * SHUTTER_CLEAR - length * 0.5) < length * 0.5 - 1.2:
					u = o[0] + signf(u - o[0]) * SHUTTER_CLEAR
			var small := have.size() == 1 and y0 == 0.0
			holes.append([u, 0.8 if small else 1.0, 1.15, 2.2 if small else 2.55, "window"])
			windows[inner] = windows.get(inner, []) + [a + dir * u]
	holes.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0])
	_skin(at, length, h, holes, right, left, mat)
	for o: Array in holes:
		match o[4]:
			"window": _window(at, o, 1.0 if right == "" else -1.0)
			"arch": _arch(at, o)


## The rooms on the left and right hand of a wall, walking along it.
static func _sides(w: Array) -> Array:
	var dir := ((w[3] as Vector2) - (w[2] as Vector2)).normalized()
	var p := ((w[2] as Vector2) + (w[3] as Vector2)) * 0.5 + Vector2(-dir.y, dir.x) * 0.5
	var swap: bool = (CELLS[w[0]] as Rect2).has_point(p) if w[0] != "" else not (CELLS[w[1]] as Rect2).has_point(p)
	return [w[1], w[0]] if swap else [w[0], w[1]]


## One wall as an outer or two inner skins, with its holes left out, and what one bumps into.
func _skin(at: Transform3D, length: float, h: float, holes: Array, right: String, left: String, mat: String) -> void:
	var parts := []      # [u0, u1, y0, y1]
	var u := 0.0
	for o: Array in holes:
		var a: float = o[0] - o[1] * 0.5
		var b: float = o[0] + o[1] * 0.5
		parts.append([u, a, 0.0, h])
		parts.append([a, b, 0.0, o[2]])
		parts.append([a, b, o[3], h])
		u = b
	parts.append([u, length, 0.0, h])
	var end := T * 0.5 - 0.004      # reaches under the next wall's skin
	for p: Array in parts:
		if p[1] - p[0] < 0.01 or p[3] - p[2] < 0.01:
			continue
		var x0: float = p[0] - (end if p[0] == 0.0 else 0.0)
		var x1: float = p[1] + (end if p[1] == length else 0.0)
		var mid := Vector3((x0 + x1) * 0.5, (p[2] + p[3]) * 0.5, 0)
		var size := Vector3(x1 - x0, p[3] - p[2], T)
		tm.push(at)
		tm.add_shape(TownMesh.box_shape(size), Transform3D(Basis(), mid), mat)
		tm.pop()
		for side: float in [-1.0, 1.0]:
			var room := right if side > 0.0 else left
			var to := tm if room == "" else inside
			to.push(at)
			to.box(mid + Vector3(0, 0, side * T * 0.25), Vector3(size.x, size.y, T * 0.5), mat if room == "" else Rooms.wall_of(_kind(room), have.size() == 1), Vector3.ZERO, false)
			if room != "" and p[2] < 1.0:      # panelling up to the hip, with a rail
				var top := minf(1.0, p[3])
				# short of a wall that crosses here; where this one goes on in line, so does the panelling
				var q0: float = maxf(x0, T * 0.5 + 0.01 if _in_corner(at.origin, room) else 0.0)
				var q1: float = minf(x1, length - (T * 0.5 + 0.01 if _in_corner(at * Vector3(length, 0, 0), room) else 0.0))
				if q1 - q0 > 0.05:
					var c := (q0 + q1) * 0.5
					inside.box(Vector3(c, top * 0.5, side * (T * 0.5 + 0.02)), Vector3(q1 - q0, top, 0.04), Rooms.panel_of(_kind(room)), Vector3.ZERO, false)
					inside.box(Vector3(c, 0.09, side * (T * 0.5 + 0.035)), Vector3(q1 - q0, 0.18, 0.07), "wood_dark", Vector3.ZERO, false)
					if top >= 1.0:
						inside.box(Vector3(c, 1.02, side * (T * 0.5 + 0.04)), Vector3(q1 - q0, 0.06, 0.08), "wood_dark", Vector3.ZERO, false)
			to.pop()


static func _in_corner(p: Vector3, room: String) -> bool:
	var c: Rect2 = CELLS[room]
	return (absf(p.x - c.position.x) < 0.1 or absf(p.x - c.end.x) < 0.1) and (absf(p.z - c.position.y) < 0.1 or absf(p.z - c.end.y) < 0.1)


## out: which side of the wall (local Z) is outdoors.
func _window(at: Transform3D, o: Array, out: float) -> void:
	var w: float = o[1]
	var h: float = o[3] - o[2]
	var y: float = (o[2] + o[3]) * 0.5
	tm.push(at * Transform3D(Basis(Vector3.UP, 0.0 if out > 0.0 else PI), Vector3(o[0], y, 0)))
	var z := T * 0.5
	tm.box(Vector3(0, 0, 0.03), Vector3(w, h, 0.04), "pane", Vector3.ZERO, false)
	tm.add_shape(TownMesh.box_shape(Vector3(w, h, 0.2)), Transform3D.IDENTITY, "wood")
	tm.box(Vector3(0, -h * 0.5 - 0.04, z), Vector3(w + 0.3, 0.1, 0.24), "wood_dark", Vector3.ZERO, false)
	tm.box(Vector3(0, h * 0.5 + 0.06, z), Vector3(w + 0.26, 0.14, 0.12), "wood_dark", Vector3.ZERO, false)
	for s: float in [-1.0, 1.0]:
		tm.box(Vector3(s * (w * 0.5 + 0.04), 0, z), Vector3(0.1, h, 0.1), "wood_dark", Vector3.ZERO, false)
		tm.push_at(Vector3(s * (w * 0.5 + 0.1), 0, z + 0.03), -s * 14.0)
		StreetArt.shutter(tm, 0.52, h + 0.04, s, style.shutter, absi(hash(Homestead.plot_info().id)) % 4, int(o[0] * 7.0))
		tm.pop()
	for m: TownMesh in [tm, inside]:
		var iz := 0.06 if m == tm else 0.0
		if m == inside:
			m.push(tm.xf)
		m.box(Vector3(0, 0, iz), Vector3(0.05, h, 0.03), "wood_dark", Vector3.ZERO, false)
		m.box(Vector3(0, 0.1, iz), Vector3(w, 0.05, 0.03), "wood_dark", Vector3.ZERO, false)
		if m == inside:
			m.box(Vector3(0, -h * 0.5 - 0.02, -z), Vector3(w + 0.2, 0.06, 0.2), "wood", Vector3.ZERO, false)
			m.box(Vector3(0, h * 0.5 + 0.05, -z), Vector3(w + 0.24, 0.12, 0.08), "wood_dark", Vector3.ZERO, false)
			for s: float in [-1.0, 1.0]:
				m.box(Vector3(s * (w * 0.5 + 0.05), 0, -z), Vector3(0.1, h, 0.08), "wood_dark", Vector3.ZERO, false)
			m.pop()
	tm.pop()


## A timber frame round an open doorway between two rooms.
func _arch(at: Transform3D, o: Array) -> void:
	inside.push(at * Transform3D(Basis(), Vector3(o[0], 0, 0)))
	var w: float = o[1]
	for s: float in [-1.0, 1.0]:
		inside.box(Vector3(s * w * 0.5, o[3] * 0.5, 0), Vector3(0.14, o[3], T + 0.12), "timber", Vector3.ZERO, false)
		inside.box(Vector3(s * (w * 0.5 - 0.16), o[3] - 0.16, 0), Vector3(0.36, 0.1, T + 0.04), "timber", Vector3(0, 0, -s * 45.0), false)
	inside.box(Vector3(0, o[3] + 0.04, 0), Vector3(w + 0.44, 0.2, T + 0.14), "timber", Vector3.ZERO, false)
	inside.pop()


# ---------------------------------------------------------------- floors

func _floor(c: Rect2, y: float, mat: String) -> void:
	var m := c.get_center()
	inside.box(Vector3(m.x, y - 0.1, m.y), Vector3(c.size.x, 0.2, c.size.y), mat)


func _upper_floor() -> void:
	var y := UP - 0.05      # boards lie under it (_ceiling)
	for r: String in ["landing"] + Homestead.UPSTAIRS:
		var c: Rect2 = CELLS[r]
		var mat: String = Rooms.floor_of(_kind(r)) if _kind(r) != "" else "boards"
		if r != "landing":
			inside.box(Vector3(c.get_center().x, y, c.get_center().y), Vector3(c.size.x, 0.1, c.size.y), mat)
			continue
		var hole := _well()
		for p: Rect2 in [Rect2(hole.end.x, c.position.y, c.end.x - hole.end.x, c.size.y),
				Rect2(c.position.x, c.position.y, hole.end.x - c.position.x, hole.position.y - c.position.y),
				Rect2(c.position.x, hole.end.y, hole.end.x - c.position.x, c.end.y - hole.end.y)]:
			inside.box(Vector3(p.get_center().x, y, p.get_center().y), Vector3(p.size.x, 0.1, p.size.y), "floor_dark")
			inside.box(Vector3(p.get_center().x, H1 + 0.05, p.get_center().y), Vector3(p.size.x, 0.1, p.size.y), "boards", Vector3.ZERO, false)
	# what one sees of it from outside: a beam all round
	for s: float in [-1.0, 1.0]:
		tm.box(Vector3(0, UP - 0.1, s * 8.05), Vector3(22.7, 0.3, T + 0.16), "timber", Vector3.ZERO, false)
		tm.box(Vector3(s * 11.05, UP - 0.1, 0), Vector3(T + 0.16, 0.3, 16.0), "timber", Vector3.ZERO, false)


## The hole in the upper floor over the stairs.
static func _well() -> Rect2:
	return Rect2(-3.5, 2.7, STAIR.x1 + 3.5, STAIR.z1 - 2.7)


func _ceiling(c: Rect2, y: float, well: bool) -> void:
	var m := c.get_center()
	if not well:
		inside.box(Vector3(m.x, y + 0.05, m.y), Vector3(c.size.x, 0.1, c.size.y), "ceiling_boards" if y > UP else "boards", Vector3.ZERO, false)
	var along := c.size.x >= c.size.y
	var n := int((c.size.x if along else c.size.y) / 1.5)
	for k in range(1, n):
		var u := (c.position.x if along else c.position.y) + k * (c.size.x if along else c.size.y) / n
		var from := c.position.x + T * 0.5 if not along else c.position.y + T * 0.5
		var to := c.end.x - T * 0.5 if not along else c.end.y - T * 0.5
		if well and u > _well().position.y and u < _well().end.y:
			from = _well().end.x
		var mid: float = (from + to) * 0.5
		inside.box(Vector3(u, y - 0.1, mid) if along else Vector3(mid, y - 0.1, u), Vector3(0.18, 0.2, to - from) if along else Vector3(to - from, 0.2, 0.18), "timber", Vector3.ZERO, false)


func _stairs() -> void:
	var s: Dictionary = STAIR
	var rise := UP - FLOOR
	var run: float = s.z1 - s.z0
	var n := 19
	var wide: float = s.x1 - s.x0
	var x: float = (s.x0 + s.x1) * 0.5
	for k in n:
		var y := FLOOR + rise * (k + 1) / n
		var z: float = s.z0 + run * (k + 0.5) / n
		J.plank(inside, Vector3(x, y - 0.03, z + 0.015), Vector3(wide, 0.06, run / n + 0.05), "wood", k, {"arris": 0.01})
		inside.box(Vector3(x, y - rise / n * 0.5 - 0.03, z - run / n * 0.5 + 0.03), Vector3(wide - 0.06, rise / n, 0.03), "wood_dark", Vector3.ZERO, false)
	var length := Vector2(run, rise).length()
	var tilt := -rad_to_deg(atan2(rise, run))
	var middle := Vector3(0, FLOOR + rise * 0.5, s.z0 + run * 0.5)
	for e: float in [s.x0 + 0.03, s.x1 - 0.03]:
		inside.box(middle + Vector3(e, -0.1, 0), Vector3(0.07, 0.34, length), "wood_dark", Vector3(tilt, 0, 0), false)
	var ramp := Transform3D(Basis(Vector3.RIGHT, deg_to_rad(tilt)), middle + Vector3(x, 0, 0))
	inside.add_shape(TownMesh.box_shape(Vector3(wide, 0.16, length + 0.1)), ramp.translated_local(Vector3(0, -0.08, 0)), "=bridge")
	# the rail, up the open side and round the well
	var foot := Vector3(s.x1 - 0.04, FLOOR + 0.9, s.z0 + 0.1)
	var head := Vector3(s.x1 - 0.04, UP + 0.9, s.z1)
	J.beam(inside, foot, head, 0.09, 0.07, "wood", 3)
	for k in 10:
		var p := foot.lerp(head, k / 9.0)
		J.turned(inside, p - Vector3(0, 0.9, 0), [Vector2(0.022, 0), Vector2(0.034, 0.14), Vector2(0.018, 0.34), Vector2(0.032, 0.56), Vector2(0.018, 0.9)], 8, "wood")
	var guard: Variant = TownMesh.box_shape(Vector3(0.08, 0.95, length))
	inside.add_shape(guard, Transform3D(Basis(Vector3.RIGHT, deg_to_rad(tilt)), middle + Vector3(s.x1, 0.45, 0)), "wood")
	var well := _well()
	_rail(Vector3(well.end.x + 0.05, UP, well.position.y - 0.05), Vector3(well.end.x + 0.05, UP, well.end.y - 0.1))
	_rail(Vector3(well.position.x + T * 0.5, UP, well.position.y - 0.05), Vector3(well.end.x + 0.05, UP, well.position.y - 0.05))


func _rail(a: Vector3, b: Vector3) -> void:
	var up := Vector3(0, 0.95, 0)
	J.beam(inside, a + up, b + up, 0.09, 0.07, "wood", 5)
	var n := maxi(2, int(a.distance_to(b) / 0.36))
	for k in n + 1:
		J.turned(inside, a.lerp(b, float(k) / n), [Vector2(0.022, 0), Vector2(0.034, 0.14), Vector2(0.018, 0.34), Vector2(0.032, 0.56), Vector2(0.018, 0.95)], 8, "wood")
	inside.add_shape(TownMesh.box_shape((b - a).abs() + Vector3(0.08, 1.0, 0.08)), Transform3D(Basis(), (a + b) * 0.5 + Vector3(0, 0.5, 0)), "wood")


# ---------------------------------------------------------------- outside

## Posts or cut stones where two outer walls meet.
func _corners() -> void:
	var at := {}
	for r: String in have:
		var c: Rect2 = CELLS[r]
		for p: Vector2 in [c.position, c.end, Vector2(c.position.x, c.end.y), Vector2(c.end.x, c.position.y)]:
			at[p] = true
	var plain := have.size() == 1
	for p: Vector2 in at:
		# only corners that stick out: one quarter of what is round them is indoors
		var into := [Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1)].filter(func(q: Vector2) -> bool:
			return have.any(func(r: String) -> bool: return (CELLS[r] as Rect2).has_point(p + q * 0.3)))
		if into.size() != 1:
			continue
		if plain:
			J.beam(tm, Vector3(p.x, -0.2, p.y), Vector3(p.x, H1, p.y), T + 0.1, T + 0.1, "timber_old", int(p.x * 3 + p.y))
			continue
		_quoins(p, into[0], 0.0, H1)


## Cut stones up a corner, long and short in turns, no deeper than the wall. into: which way the room is.
func _quoins(p: Vector2, into: Vector2, y0: float, h: float) -> void:
	var n := int(h / 0.45)
	for k in n:
		var size := Vector2(0.64, T + 0.02) if k % 2 else Vector2(T + 0.02, 0.64)
		var at := p - into * (T * 0.5 + 0.06) + into * size * 0.5
		tm.hewn(Vector3(at.x, y0 + (k + 0.5) * h / n, at.y), Vector3(size.x, h / n - 0.012, size.y), "stone_big", Vector3.ZERO, false)


## The upper storey's dark timbers: posts, a middle rail and braces.
func _timber_frame() -> void:
	if String(style.upper).begins_with("stone"):
		for x: float in [-11.0, 11.0]:
			for z: float in [-8.0, 8.0]:
				_quoins(Vector2(x, z), Vector2(-signf(x), -signf(z)), UP, H2)
		return
	for f: Array in [[Vector3(0, UP, 8), 0.0, 22.0], [Vector3(0, UP, -8), 180.0, 22.0], [Vector3(11, UP, 0), 90.0, 16.0], [Vector3(-11, UP, 0), -90.0, 16.0]]:
		tm.push_at(f[0], f[1])
		var half: float = f[2] * 0.5
		var z := T * 0.5 + 0.02
		for s: float in [-1.0, 1.0]:
			tm.box(Vector3(s * half, H2 * 0.5, z - 0.1), Vector3(0.36, H2, 0.3), "timber", Vector3.ZERO, false)
			tm.box(Vector3(s * (half - 0.75), 0.62, z), Vector3(0.15, 1.5, 0.08), "timber", Vector3(0, 0, s * 38.0), false)
		tm.box(Vector3(0, H2 - 0.1, z), Vector3(f[2], 0.22, 0.1), "timber", Vector3.ZERO, false)
		for run: Vector2 in ([Vector2(-half, -1.1), Vector2(1.1, half)] if f[1] == 0.0 else [Vector2(-half, half)]):      # the balcony's door
			tm.box(Vector3((run.x + run.y) * 0.5, 0.95, z), Vector3(run.y - run.x, 0.14, 0.07), "timber", Vector3.ZERO, false)
		for x: float in ([-3.5, 3.5] if half > 9.0 else [-1.0]):
			tm.box(Vector3(x, H2 * 0.5, z), Vector3(0.24, H2, 0.1), "timber", Vector3.ZERO, false)
		tm.pop()


func _roofs() -> void:
	if upper:
		tm.push_at(Vector3.ZERO)
		TownBuilding.hip_roof(tm, 11.2, 8.2, 4.2, 0.0, EAVES, 5.6, style.roof, 0.75, 0.15, true)
		tm.pop()
		# a gable over the front door
		tm.push_at(Vector3(0, 0, 4.2), 90)
		tm.gable_roof(Vector3.ZERO, 8.35, 7.2, EAVES + 0.1, 1.05, style.roof, 0.6, 0.12, 0.15, 0.22, style.upper, true, Vector2(-4.0, 3.55))      # wide eaves only in front of the wall: behind it are rooms
		tm.pop()
		tm.box(Vector3(0, EAVES + 1.25, 8.42), Vector3(0.9, 1.0, 0.06), "pane", Vector3.ZERO, false)
		for s: float in [-1.0, 1.0]:
			tm.box(Vector3(s * 0.5, EAVES + 1.25, 8.43), Vector3(0.12, 1.1, 0.12), "timber", Vector3.ZERO, false)
		tm.box(Vector3(0, EAVES + 1.82, 8.43), Vector3(1.3, 0.14, 0.14), "timber", Vector3.ZERO, false)
		tm.box(Vector3(0, EAVES + 0.7, 8.43), Vector3(1.3, 0.12, 0.2), "timber", Vector3.ZERO, false)
		tm.box(Vector3(0, EAVES + 1.25, 8.46), Vector3(0.05, 1.0, 0.03), "wood_dark", Vector3.ZERO, false)
		_chimney(Vector3(3.5, UP, 3.2), 13.4)
		_chimney(Vector3(-8.4, EAVES, -3.4), 12.6)
		return
	for r: String in have:
		var c: Rect2 = CELLS[r]
		# no eaves over a wall that another room stands behind: they would hang in there
		for side in 4:
			var out: Vector2 = c.get_center() + [Vector2(-1, 0), Vector2(0, -1), Vector2(1, 0), Vector2(0, 1)][side] * (c.size * 0.5 + Vector2(0.3, 0.3)) + Vector2(0.4, 0.0) * (side % 2)
			if have.any(func(q: String) -> bool: return q != r and (CELLS[q] as Rect2).has_point(out)):
				c = c.grow_side(side, -0.75)
		var m := Vector3(c.get_center().x, 0, c.get_center().y)
		if r == "hall":
			tm.push_at(m, 90)
			tm.gable_roof(Vector3.ZERO, c.size.y + T, c.size.x + T, H1 + 0.14, 1.05, style.roof, 0.55, 0.14, 0.2, 0.26, style.upper if style != COTTAGE else "boards_barn")
			tm.pop()
			continue
		var long := c.size.x >= c.size.y
		var ax := maxf(c.size.x, c.size.y) * 0.5 + T * 0.5
		var az := minf(c.size.x, c.size.y) * 0.5 + T * 0.5
		tm.push_at(m, 0.0 if long else 90.0)
		TownBuilding.hip_roof(tm, ax, az, ax - az + 0.3, 0.0, H1 + 0.08, 2.7, style.roof, 0.5, 0.1, true)
		tm.pop()
	_chimney(Vector3(3.5, H1, 3.2), 8.3)


func _chimney(foot: Vector3, top: float) -> void:
	var y := foot.y
	var k := 0
	while y < top:
		tm.hewn(Vector3(foot.x, y + 0.24, foot.z), Vector3(0.94 if k % 2 else 0.9, 0.475, 0.9 if k % 2 else 0.94), "stone_big" if k % 3 else "stone", Vector3.ZERO, false)
		y += 0.48
		k += 1
	tm.box(Vector3(foot.x, y + 0.06, foot.z), Vector3(1.16, 0.14, 1.16), "stone_dark", Vector3.ZERO, false)
	for s: float in [-0.2, 0.2]:
		tm.cyl(Vector3(foot.x, y + 0.12, foot.z + s), 0.15, 0.42, "brick", 10, 0.12)
	root.add_child(TownFx.smoke(Vector3(foot.x, y + 0.6, foot.z)))


func _plinth_and_porch() -> void:
	for w: Array in WALLS:
		if (w[0] in have) == (w[1] in have):
			continue
		var a: Vector2 = w[2]
		var b: Vector2 = w[3]
		var dir := (b - a).normalized()
		var right := Vector2(-dir.y, dir.x)
		var out := right if _sides(w)[0] in have else -right
		var gaps := [[0.0, a.distance_to(b)]] if w[4] >= 0.0 else [[0.0, 2.55], [4.45, 7.0]]
		if back != "" and back in [w[0], w[1]] and a.y == -8.0 and b.y == -8.0:      # and none across the back door
			var u := _back_door().distance_to(a)
			gaps = [[0.0, u - 0.95], [u + 0.95, a.distance_to(b)]]
		for g: Array in gaps:
			var m: Vector2 = a + dir * (float(g[0]) + float(g[1])) * 0.5 + out * (T * 0.5 + 0.03)
			var long: float = g[1] - g[0]
			tm.box(Vector3(m.x, 0.05, m.y), Vector3(absf(dir.x) * long + absf(dir.y) * 0.14, 0.9, absf(dir.y) * long + absf(dir.x) * 0.14), "stone_dark", Vector3.ZERO, false)
	var z := 8.0 + T * 0.5
	for s: float in [-1.0, 1.0]:      # the front door's frame
		J.beam(tm, Vector3(s * 1.03, -0.05, z + 0.04), Vector3(s * 1.03, 2.75, z + 0.04), 0.18, 0.14, "timber", 20 + int(s))
	J.beam(tm, Vector3(-1.3, 2.86, z + 0.05), Vector3(1.3, 2.86, z + 0.05), 0.24, 0.16, "timber", 23)
	tm.hewn(Vector3(0, 0.02, z + 0.5), Vector3(2.3, 0.12, 0.95), "flagstone", Vector3.ZERO, true)
	F.lantern(tm, Vector3(1.45, 2.65, z + 0.35), "lantern", 1.0)
	if have.size() == 1:
		F.barrel(tm, Vector3(-2.6, 0, z + 0.55))
		F.crate(tm, Vector3(2.7, 0, z + 0.55), 0.6, 12.0)
		return
	if upper:
		return      # the balcony is the porch's roof (manor_front.gd)
	for s: float in [-1.0, 1.0]:
		tm.hewn(Vector3(s * 1.75, 0.12, z + 1.9), Vector3(0.46, 0.3, 0.46), "stone_big")
		J.turned(tm, Vector3(s * 1.75, 0.25, z + 1.9), [Vector2(0.15, 0), Vector2(0.15, 0.12), Vector2(0.11, 0.2), Vector2(0.12, 1.2), Vector2(0.1, 2.35), Vector2(0.15, 2.45), Vector2(0.15, 2.62)], 12, "timber")
		tm.add_shape(TownMesh.cyl_shape(0.17, 2.8), Transform3D(Basis(), Vector3(s * 1.75, 1.4, z + 1.9)), "timber")
		tm.box(Vector3(s * 1.75, 2.93, z + 1.0), Vector3(0.18, 0.18, 2.1), "timber", Vector3.ZERO, false)
	tm.box(Vector3(0, 2.93, z + 1.9), Vector3(3.9, 0.2, 0.2), "timber", Vector3.ZERO, false)
	tm.push_at(Vector3(0, 0, z + 1.1), 90)      # its back edge ends inside the wall: any further and it shows in the hall
	tm.gable_roof(Vector3.ZERO, 1.9, 3.7, 3.03, 0.42, style.roof, 0.3, 0.03, 0.05, 0.14, "timber", false)
	tm.pop()


# ---------------------------------------------------------------- the hall

func _hall() -> void:
	var y := FLOOR
	var fire := F.fireplace(inside, Vector3(3.5 - T * 0.5, y, 3.2), -90.0, 1.8)
	lights.append([fire, Color(1.0, 0.55, 0.25), 1.7, 6.5])
	lights.append([Vector3(0, H1 - 0.75, 3.2), Color(1.0, 0.74, 0.45), 1.3, 9.0])
	F.bed(inside, Vector3(2.55, y, 6.7), 180.0, "rug_blue" if have.size() > 1 else "rug_red")
	hall_bed = Vector3(2.55, y, 6.7)
	hall_trunk = Transform3D(Basis(), Vector3(0, y, -0.42))
	hall_desk = Vector3(0.5, y, 3.0)
	F.rug(inside, Vector3(0.5, y, 3.0), Vector2(2.6, 2.0), "rug_green" if have.size() > 1 else "rug_red", 4.0)
	F.table(inside, hall_desk, 90.0, Vector2(1.4, 0.8))
	F.stool(inside, hall_desk + Vector3(-0.85, 0, 0.1))
	inside.box(hall_desk + Vector3(0.05, 0.83, 0.05), Vector3(0.5, 0.008, 0.7), "parchment", Vector3(0, 9, 0), false)      # the builders' plans
	F.candle_ring(inside, Vector3(0.5, H1 - 1.0, 3.0), 0.45)
	var r := J.dice(hash(Homestead.plot_info().id))
	if not upper:
		F.shelf(inside, Vector3(-3.5 + T * 0.5, y, 4.4), 90.0, 1.6, "jars", r)
		F.barrel(inside, Vector3(-2.9, y, 7.2))
	else:
		F.rug(inside, Vector3(0.7, UP, 3.4), Vector2(2.0, 4.2), "rug_red")
		F.candle_ring(inside, Vector3(0.7, EAVES - 0.8, 3.4), 0.5)
		lights.append([Vector3(0.7, EAVES - 0.7, 3.2), Color(1.0, 0.74, 0.45), 1.2, 8.5])
