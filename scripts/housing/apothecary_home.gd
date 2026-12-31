extends Node3D
## Lily's place (the Apothecary class): "Moss & Wildflower" on Lantern Way.
## The house itself is the town's Apothecary (town_builder.gd). This adds the
## logo carved into a slice of timber beside it, her rooms (lily/lily_rooms.gd), and
## behind the back door a walled garden of flowers and herbs. Everyone sees it; the
## work done here (picking, brewing, customers: scripts/alchemy/) is only for a
## player who is Lily. For anyone else she keeps the shop (outpost_merchants.gd).
##
## Built in its own space: the shop's middle is the origin, +Z is out of the
## front door. What other scripts use (front_door, herb_spots...) is in world space.

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const Herbs := preload("res://scripts/plants/herbs.gd")
const AlchemyItems := preload("res://scripts/alchemy/alchemy_items.gd")
const LOGO := preload("res://textures/apothecary/moss_wildflower_logo.png")
const GardenWall := preload("res://scripts/housing/garden_wall.gd")
const Garden := preload("res://scripts/housing/apothecary_garden.gd")
const Flora := preload("res://scripts/housing/garden/flora.gd")
const FountainCourt := preload("res://scripts/housing/garden/fountain_court.gd")
const LilyRooms := preload("res://scripts/housing/lily/lily_rooms.gd")
const Sfx := preload("res://scripts/alchemy/alchemy_sfx.gd")
const DoorMesh := preload("res://scripts/outpost/town/doors/door_mesh.gd")
const YARD := Rect2(-12.0, -22.0, 15.8, 18.0)      # the garden wall
const FIELD := Rect2(-11.2, -21.2, 14.2, 15.4)     # the dug beds
const GATE := Vector2(-8.4, -4.0)
const GATE_HALF := 0.75
const PATH_HALF := 0.95
const ROW := 1.3
const SOIL_UP := 0.05
const SHOP := {"w": 9.5, "d": 8.0}

var arrival := Vector3.ZERO       # where Lily stands when the game loads
var front_door := Vector3.ZERO
var back_door := Vector3.ZERO
var field_middle := Vector3.ZERO
var station := Vector3.ZERO       # in front of the brewing bench
# The brewing station, for the potion game (scripts/alchemy/). World space.
var cauldron := Vector3.ZERO      # the middle of the brew's surface
var mortar_spot := Vector3.ZERO
var bottling_spot := Vector3.ZERO # the board a bottle stands on
var tray_spots: Array = []        # four places for the ingredients, by the cauldron
var book_spot := Vector3.ZERO     # her recipe book, open on its stand
var counter_spot := Vector3.ZERO  # where a bottle is set down for a customer
var shelf_spots: Array = []       # room for finished bottles on show
var brew_view := Transform3D()    # a camera looking down at the station
const CAULDRON_RADIUS := 0.4      # inside the rim, and inside the mortar
const MORTAR_RADIUS := 0.075
var cauldron_radius := CAULDRON_RADIUS
var mortar_radius := MORTAR_RADIUS
var tools: Node3D                 # holds Pestle, Spoon and Bellows (with BellowsTop), free to move
var court: FountainCourt          # the fountain at the garden's end
var rooms: Node3D                 # LilyRooms: everything indoors
var brew_color := Color(0.35, 0.95, 0.6)
var brew_bubbling := 0.35
var brew_glow := 0.5
const SIGN := Vector3(6.75, 0, 5.3)      # where the big carved sign stands

signal brew_changed(color: Color, bubbling: float, glow: float)
signal brew_flashed(color: Color)
var herb_spots: Array = []        # [herb id, Vector3, its place in flora]
var flora: Flora                  # every flower in the garden and the court
var _g: TownGround
var _lanes: Array = []            # where customers turn up, on the street


static func lives_here() -> bool:
	return ClassCatalog.starts_in_town(PlayerChoice.class_id)


func build(town: Node3D) -> void:
	name = "ApothecaryHome"
	_g = town.ground
	var house: Node3D = town.get_node("Apothecary")
	var base := house.position.y
	position = Vector3(house.position.x, 0, house.position.z)
	rotation.y = house.rotation.y
	var rng := RandomNumberGenerator.new()
	rng.seed = 5150
	var hz: float = SHOP.d * 0.5 + 0.3
	var tm := TownMesh.new()
	_steps(tm, Vector3(0, base, hz), 1.0)
	_steps(tm, Vector3(0, base, -hz), -1.0)
	var wall := GardenWall.new(_gy)
	var x0 := YARD.position.x
	var x1 := YARD.end.x
	var z0 := YARD.position.y
	var z1 := YARD.end.y
	court = FountainCourt.new()
	court.setup(self, town)
	add_child(court)
	var runs := [[Vector2(x1, z1 - 0.1), Vector2(x1, z0)], [Vector2(x1, z0), Vector2(FountainCourt.GATE.x + FountainCourt.GATE_HALF, z0)],
		[Vector2(FountainCourt.GATE.x - FountainCourt.GATE_HALF, z0), Vector2(x0, z0)], [Vector2(x0, z0), Vector2(x0, z1)],
		[Vector2(x0, z1), Vector2(GATE.x - GATE_HALF - 0.4, z1)], [Vector2(GATE.x + GATE_HALF + 0.4, z1), Vector2(-SHOP.w * 0.5, z1)]]
	for r: Array in runs:
		wall.run(tm, r[0], r[1])
		await Pace.rest("apothecary: wall")
	court.walls(tm, wall)
	await Pace.rest("apothecary: wall")
	wall.gate(tm, GATE, GATE_HALF)
	var drng := RandomNumberGenerator.new()
	drng.seed = 4410
	for run: Array in runs:
		var a: Vector2 = run[0]
		var b: Vector2 = run[1]
		var across := Vector2(-(b - a).y, (b - a).x)
		Garden.dress_wall(tm, _gy, a, b, signf(across.dot(YARD.get_center() - (a + b) * 0.5)), drng)
	Garden.birdhouse(tm, _on(x0 + 0.7, z0 + 0.8), 40.0)
	Garden.fairy_door(tm, _on(x1 - 0.3, z0 + 3.2), -90.0)
	Garden.fairy_door(tm, _on(x0 + 0.3, z0 + 9.5), 90.0)
	Garden.pebbles(wall, _gy, FIELD, PATH_HALF)
	var step := FIELD.position.y                    # it sounds like a pebble path too
	while step < FIELD.end.y + 1.0:
		var at := Vector3(Garden.path_x(step), _gy(Garden.path_x(step), step), step)
		TownMesh.Underfoot.patch(self, Transform3D(Basis(), at), Vector2(PATH_HALF, 0.6), "gravel")
		step += 1.2
	var half := YARD.position.y + YARD.size.y * 0.5
	wall.commit(self, [Rect2(-40.0, half, 80.0, 40.0), Rect2(-40.0, YARD.position.y - 0.3, 80.0, half - YARD.position.y + 0.3),
			Rect2(FountainCourt.MIDDLE.x, -60.0, 40.0, 60.0), Rect2(FountainCourt.MIDDLE.x - 40.0, -60.0, 40.0, 60.0)], 15.0)
	await Pace.rest("apothecary: wall stones")
	_sign(tm, SIGN, 14.0)
	tm.commit(self, "Mesh")
	await _rooms(base)
	await Pace.rest("apothecary: yard")
	_clear_grass(town)
	Garden.grass(self, town, _gy, YARD, FIELD, PATH_HALF, -SHOP.d * 0.5)
	_soil()
	await Pace.rest("apothecary: soil")
	_plant(rng)
	arrival = to_global(_on(0.0, 6.4) + Vector3(0, 0.6, 0))
	front_door = to_global(Vector3(0, base, SHOP.d * 0.5))
	back_door = to_global(Vector3(0, base, -SHOP.d * 0.5))
	field_middle = to_global(_on(0.0, FIELD.get_center().y))
	for p: Vector2 in [Vector2(2, -50), Vector2(0, -82)]:
		_lanes.append(Vector3(p.x, _g.height(p.x, p.y) + 0.3, p.y))
	await Pace.rest("apothecary: flowers")
	await court.build()
	await flora.commit()
	if not lives_here():
		return
	var mk := Marker3D.new()
	mk.name = "HomeCompass"
	mk.set_meta("compass_kind", "land")
	mk.set_meta("compass_label", "Moss & Wildflower")
	mk.add_to_group("compass_markers")
	add_child(mk)
	mk.global_position = front_door
	preload("res://scripts/alchemy/apothecary_work.gd").new().setup(self)
	preload("res://scripts/housing/lily/lily_life.gd").new().setup(self)


## A world point given from the front door in the shop's own directions.
func from_door(v: Vector3) -> Vector3:
	return front_door + global_basis * v


## Her rooms (LilyRooms), and where on them the potion game and the shop put
## things. The tools her hands move are loose parts of the model, each with its
## working end at its origin: the pestle's and the spoon's tip with the handle
## up +Y, the bellows' nozzle with its hinged BellowsTop.
func _rooms(base: float) -> void:
	rooms = LilyRooms.new()
	rooms.position.y = base
	add_child(rooms)
	await rooms.setup(self)
	var at := func(spot: String, i := 0) -> Vector3: return rooms.to_global(rooms.spots[spot][i])
	cauldron = at.call("cauldron")
	mortar_spot = at.call("mortar")
	bottling_spot = at.call("bottling")
	counter_spot = at.call("counter")
	book_spot = at.call("book")
	for i in rooms.spots.shelf.size():
		shelf_spots.append(at.call("shelf", i))
	for i in rooms.spots.tray.size():
		tray_spots.append(at.call("tray", i))
	var pot: Vector3 = rooms.spots.cauldron[0]
	station = rooms.to_global(Vector3(pot.x + 0.95, 0.1, pot.z))
	var eye := pot + Vector3(1.55, 1.0, 0.0)
	brew_view = rooms.global_transform * Transform3D(Basis.looking_at(pot + Vector3(0, -0.1, 0) - eye), eye)
	tools = Node3D.new()
	tools.name = "BrewTools"
	add_child(tools)
	for t: String in ["Pestle", "Spoon", "Bellows"]:
		rooms.parts[t].reparent(tools)
	rooms.parts.BellowsTop.reparent(tools.get_node("Bellows"))
	_doors()


## What fills the square hole over the garden pair's round heads: two teal
## corners cut to the arch, a gilded vine along it and a star in each. In the
## doorway's own space (TownDoor), just behind the shut leaves.
func _door_head() -> MeshInstance3D:
	const TEAL := Color(0.36, 0.76, 0.66)
	const GOLD := Color(1.0, 0.84, 0.48)
	const OUT := 0.97
	const TOP := 2.74            # up behind the lintel; the rooms' floor is 0.06 of the way
	const SPRING := 2.17
	const RISE := 0.45           # a little inside the leaves' own arch, so it laps behind them
	var arch := PackedVector2Array()
	for i in 33:
		var a := PI * i / 32.0
		arch.append(Vector2(cos(a) * 0.93, SPRING + RISE * sin(a)))
	var m := DoorMesh.new()
	m.dice.seed = 5150
	for s: float in [1.0, -1.0]:
		var p := PackedVector2Array([Vector2(0, TOP), Vector2(s * OUT, TOP), Vector2(s * OUT, SPRING - 0.1), Vector2(s * 0.93, SPRING - 0.1)])
		for k in 17:
			p.append(arch[k if s > 0.0 else 32 - k])
		m.slab(p, -0.055, 0.014, DoorMesh.ink(TEAL, "paint"), 0.01)
		# the corner itself, level with the doors and cut just outside their arch
		p = PackedVector2Array([Vector2(0, TOP), Vector2(s * 1.0, TOP), Vector2(s * 1.0, 2.24), Vector2(s * 0.955, 2.24)])
		for k in 16:
			var a := PI * 0.5 * k / 15.0
			p.append(Vector2(s * cos(a) * 0.955, 2.24 + 0.468 * sin(a)))
		m.slab(p, 0.01, 0.092, DoorMesh.ink(TEAL, "paint"), 0.008, Vector2(0, 1))
		m.slab(_star(Vector2(s * 0.855, TOP - 0.135), 0.05), 0.09, 0.104, DoorMesh.ink(GOLD, "paint"), 0.004)
	var line := PackedVector2Array()
	for q in arch:
		line.append(Vector2(q.x * 1.0, q.y) + Vector2(q.x / 0.93, (q.y - SPRING) / RISE).normalized() * 0.035)
	line.reverse()
	m.border(line, 0.07, 0.02, 1, DoorMesh.ink(GOLD, "paint"), 0.01)
	var mi := MeshInstance3D.new()
	mi.name = "Head"
	mi.mesh = m.mesh()
	mi.visibility_range_end = 110.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func _star(c: Vector2, r: float) -> PackedVector2Array:
	var p := PackedVector2Array()
	for k in 10:
		p.append(c + Vector2.from_angle(PI * 0.5 + TAU * k / 10.0) * r * (0.45 if k % 2 else 1.0))
	return p


## Her teal and gold pairs, part of the model, hung on the town's door system
## (TownDoor). The front pair folds back into the shop, the back pair out into
## the garden.
func _doors() -> void:
	var p: Dictionary = rooms.parts
	var front := TownDoor.adopt(rooms, "FrontDoor", Transform3D(Basis(), Vector3(0, 0.06, 4.0)),
			[[p.DoorFrontL, -176.0], [p.DoorFrontR, 176.0]], {"hang": -0.415})
	var back := TownDoor.adopt(rooms, "BackDoor", Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0.06, -4.0)),
			[[p.DoorBackL, -186.0, 46.0], [p.DoorBackR, 186.0, 46.0]], {"hang": 0.07})      # held clear of the wall's stone foot
	back.add_child(_door_head())
	front.moved.connect(func(open: bool) -> void:      # the shop bell; customers ring it themselves (ApothecaryWork)
		if open and front.opened_by_player:
			Sfx.at(self, "door", front.to_global(Vector3(0, 2.1, 0)), randf_range(0.96, 1.04), -8.0))


## How the brew looks from now on: its colour, how hard it bubbles and how much
## it lights the room (0..1 each). The change is eased in.
func brew_look(color: Color, bubbling := 0.35, glow := 0.5) -> void:
	brew_color = color
	brew_bubbling = clampf(bubbling, 0.0, 1.0)
	brew_glow = clampf(glow, 0.0, 1.0)
	brew_changed.emit(brew_color, brew_bubbling, brew_glow)


## One burst of light and sparks in this colour: a finished potion, or, much
## smaller (`strength`, passed on as the colour's alpha), something dropped in.
func brew_flash(color: Color, strength := 1.0) -> void:
	brew_flashed.emit(Color(color, strength))


func in_field(p: Vector3) -> bool:
	var l := to_local(p)
	return FIELD.grow(1.0).has_point(Vector2(l.x, l.z))


func _gy(x: float, z: float) -> float:
	var w := transform * Vector3(x, 0, z)
	return _g.height(w.x, w.z)


func _on(x: float, z: float) -> Vector3:
	return Vector3(x, _gy(x, z), z)


## Steps down from a doorway, out along dir (+1 or -1 on Z), with an unseen
## ramp over them: characters don't climb ledges.
func _steps(tm: TownMesh, door: Vector3, dir: float) -> void:
	const SLOPE := 0.5
	var run := 0.0
	while run < 6.0 and door.y - SLOPE * run > _gy(door.x, door.z + dir * run) + 0.02:
		run += 0.05
	var rise := door.y - _gy(door.x, door.z + dir * run)
	if rise < 0.06 or run < 0.1:
		return
	var n := clampi(int(ceil(rise / 0.17)), 1, 12)
	var tread := run / n
	for k in n:
		var top := door.y - rise * float(k + 1) / (n + 1)
		var z := door.z + dir * tread * (k + 0.5)
		var bottom := _gy(door.x, z) - 0.3
		tm.box(Vector3(door.x, (top + bottom) * 0.5, z), Vector3(2.2, top - bottom, tread), "stone_dark", Vector3.ZERO, false)
	var ramp := BoxShape3D.new()
	ramp.size = Vector3(2.2, 0.1, sqrt(run * run + rise * rise) + 0.1)
	tm.add_shape(ramp, Transform3D(Basis(Vector3.RIGHT, dir * atan2(rise, run)),
		Vector3(door.x, door.y - rise * 0.5 - 0.05, door.z + dir * run * 0.5)))


## The shop sign: a thick slice of a trunk with the logo cut into both faces,
## hung from a bough between two crooked trunks, a lantern beside it. It stands
## on the bank at the shop's corner, near the street, turned to whoever comes.
func _sign(tm: TownMesh, at: Vector3, yaw: float) -> void:
	const R := 0.92
	const HALF := 1.28
	var turn := Basis(Vector3.UP, deg_to_rad(yaw))
	var rng := RandomNumberGenerator.new()
	rng.seed = 61
	var feet: Array[Vector3] = []
	for sx: float in [-1.0, 1.0]:
		var q := at + turn * Vector3(sx * HALF, 0, 0)
		feet.append(turn.inverse() * (_on(q.x, q.z) - Vector3(at.x, 0, at.z)))
	var bough := maxf(feet[0].y, feet[1].y) + 2.62       # both trunks reach it, however the bank falls
	tm.push(Transform3D(turn, Vector3(at.x, 0, at.z)))
	for i in 2:
		var f := feet[i]
		var sx := -1.0 if i == 0 else 1.0
		var tall := bough - f.y
		var spine := []
		var thick := []
		for k in 9:
			var t := k / 8.0
			var sway := Vector3(sin(t * 5.2 + i * 2.0) * 0.055, 0, cos(t * 4.1 + i) * 0.05) * sin(t * PI)
			spine.append(f + Vector3(0, lerpf(-0.35, tall + 0.02, t), 0) + sway)
			thick.append(lerpf(0.155, 0.088, sqrt(t)) + (0.02 if k == 4 else 0.0))
		tm.tube(spine, thick, "bark", 12)
		# the fork that carries the bough, and a snapped branch
		for side: float in [-1.0, 1.0]:
			tm.tube([f + Vector3(0, tall - 0.12, 0), f + Vector3(0, tall + 0.03, side * 0.12), f + Vector3(sx * 0.02, tall + 0.24, side * 0.15), f + Vector3(sx * 0.05, tall + 0.36, side * 0.13)], [0.085, 0.066, 0.044, 0.016], "bark", 9)
		tm.tube([spine[5], (spine[5] as Vector3) + Vector3(sx * 0.12, 0.10, 0.05), (spine[5] as Vector3) + Vector3(sx * 0.17, 0.24, 0.07)], [0.05, 0.036, 0.022], "bark", 8)
		for k in 5:      # roots
			var a := TAU * k / 5.0 + rng.randf_range(-0.4, 0.4)
			var d := Vector3(cos(a), 0, sin(a))
			var out := d * rng.randf_range(0.34, 0.52)
			var land := at + turn * (f + out)
			tm.tube([f + d * 0.05 + Vector3(0, 0.30, 0), f + d * 0.17 + Vector3(0, 0.08, 0), Vector3(f.x + out.x, _gy(land.x, land.z) - 0.05, f.z + out.z)], [0.075, 0.06, 0.018], "bark", 7)
		var cs := CylinderShape3D.new()
		cs.radius = 0.16
		cs.height = tall
		tm.add_shape(cs, Transform3D(Basis(), f + Vector3(0, tall * 0.5, 0)))
	var beam := []
	var girth := []
	for k in 13:
		var t := k / 12.0
		beam.append(Vector3(lerpf(-HALF - 0.42, HALF + 0.46, t), bough + 0.10 + 0.035 * sin(t * 7.0) - 0.05 * sin(t * PI), 0.03 * sin(t * 5.0)))
		girth.append(lerpf(0.098, 0.072, t) * (0.72 if k in [0, 12] else 1.0))
	tm.tube(beam, girth, "bark", 12)
	tm.blob(beam[0], Vector3(0.03, 0.068, 0.068), "bark", 10, 6)
	tm.blob(beam[12], Vector3(0.026, 0.05, 0.05), "bark", 10, 6)
	var mid := bough - 0.26 - R
	for sx: float in [-0.44, 0.44]:      # iron straps and links
		var hang := Vector3(sx, bough + 0.06, 0)
		TownFurniture._hoop(tm, hang, 0.106, 0.013, true)
		for k in 5:
			TownFurniture._hoop(tm, hang + Vector3(0, -0.135 - k * 0.052, 0), 0.031, 0.008, k % 2 == 0)
	var lamp := Vector3(HALF + 0.34, bough + 0.06, 0.0)
	TownFurniture._hoop(tm, lamp + Vector3(0, 0.03, 0), 0.085, 0.011, true)
	TownFurniture.lantern(tm, lamp + Vector3(0, -0.06, 0), "lantern", 1.35)
	tm.pop()
	for i in 13:      # flowers and toadstools about the roots
		var q := at + turn * (feet[i % 2] + Vector3.ZERO.lerp(Vector3(cos(i * 2.4), 0, sin(i * 2.4)), rng.randf_range(0.28, 0.75)))
		if i % 4 == 3:
			TownProps.mushroom(tm, _on(q.x, q.z), rng.randf_range(0.10, 0.18), rng, false)
		else:
			tm.herb(["flowers", "bush", "flowers"][i % 3], _on(q.x, q.z), rng.randf_range(0.55, 0.9), rng.randf() * TAU, Garden.Herbs_petal(rng))
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://art/shaders/carved_logo.gdshader")
	mat.set_shader_parameter("logo", LOGO)
	var mi := MeshInstance3D.new()
	mi.name = "CarvedSign"
	mi.mesh = _slab(R, 0.12)
	mi.material_override = mat
	mi.position = Vector3(at.x, mid, at.z)
	mi.rotation.y = deg_to_rad(yaw)
	add_child(mi)
	var back := mi.duplicate() as MeshInstance3D   # its other face, so the logo reads from the shop too
	back.name = "CarvedSignBack"
	back.rotation.y += PI
	add_child(back)
	TownFx.light(self, Vector3(at.x, 0, at.z) + turn * (lamp + Vector3(-0.35, -0.42, 0.55)), Color(1.0, 0.72, 0.42), 1.3, 5.0)


## One half of the slice: a face in the XY plane looking along +Z and the bark
## round it. The rim is uneven, the same when turned round to make the back.
func _slab(r: float, thick: float) -> ArrayMesh:
	const N := 72
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rim := []
	for i in N + 1:
		var a := TAU * (i % N) / N
		var rr := r * (1.0 + 0.022 * cos(4.0 * a) + 0.014 * cos(10.0 * a) + 0.012 * sin(7.0 * a) + 0.008 * sin(23.0 * a))
		rim.append(Vector3(cos(a) * rr, sin(a) * rr, 0.0))
	var zf := Vector3(0, 0, thick * 0.5)
	for i in N:
		var a: Vector3 = rim[i]
		var b: Vector3 = rim[i + 1]
		st.set_color(Color(0, 0, 0))
		for v: Vector3 in [Vector3.ZERO, b * 0.975, a * 0.975]:
			st.set_normal(Vector3.BACK)
			st.add_vertex(v + zf)
		st.set_color(Color(1, 0, 0))
		var za := zf * 0.75
		for q: Array in [[a * 0.975 + zf, b * 0.975 + zf, b + za, a + za], [a + za, b + za, b, a]]:
			for k: int in [0, 1, 2, 0, 2, 3]:
				st.set_normal((q[k] as Vector3).normalized())
				st.add_vertex(q[k])
	return st.commit()


## No turf through the dug beds. The grass belongs to the
## cached town, so this thins a copy.
func _clear_grass(town: Node3D) -> void:
	var grass := town.get_node_or_null("Grass")
	if grass == null:
		return
	var nothing := Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3(0, -50, 0))
	for mmi in grass.get_children():
		if not mmi is MultiMeshInstance3D or mmi.multimesh == null or mmi.multimesh.instance_count == 0:
			continue
		var o: Vector3 = mmi.multimesh.get_instance_transform(0).origin
		if o.distance_to(global_position) > 60.0:
			continue
		var mm: MultiMesh = null
		for i in mmi.multimesh.instance_count:
			var at := to_local(mmi.multimesh.get_instance_transform(i).origin)
			if FIELD.grow(-0.3).has_point(Vector2(at.x, at.z)):
				if mm == null:
					mm = mmi.multimesh.duplicate()
				mm.set_instance_transform(i, nothing)
		if mm:
			mmi.multimesh = mm


## The dug ground: ridged beds either side of a trodden path, on the slope.
func _soil() -> void:
	const S := 0.325
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx := int(FIELD.size.x / S)
	var nz := int((FIELD.size.y + 1.2) / S)
	for iz in nz + 1:
		for ix in nx + 1:
			var x := FIELD.position.x + FIELD.size.x * ix / nx
			var z := FIELD.position.y + (FIELD.size.y + 1.2) * iz / nz
			var off := Garden.path_off(x, z)
			var bed := smoothstep(PATH_HALF - 0.15, PATH_HALF + 0.35, off) * smoothstep(FIELD.end.y + 0.3, FIELD.end.y - 0.4, z)
			var rim := minf(minf(x - FIELD.position.x, FIELD.end.x - x), z - FIELD.position.y)
			if off > PATH_HALF:
				rim = minf(rim, FIELD.end.y + 0.5 - z)
			var ridge := 0.35 + 0.25 * cos((z - FIELD.position.y - _row_wave(x)) / ROW * TAU + PI)
			st.set_color(Color(bed, 0, 0, clampf(rim / 0.7, 0.0, 1.0)))
			st.add_vertex(Vector3(x, _gy(x, z) + 0.035 + bed * ridge * 0.06, z))
	for iz in nz:
		for ix in nx:
			var a := iz * (nx + 1) + ix
			for k: int in [a, a + 1, a + nx + 1, a + 1, a + nx + 2, a + nx + 1]:
				st.add_index(k)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "Soil"
	mi.mesh = st.commit()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://art/shaders/garden_soil.gdshader")
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## How far a row has wandered from straight at x (hand-dug rows aren't ruled).
func _row_wave(x: float) -> float:
	return 0.2 * sin(x * 0.37 + 1.3) + 0.08 * sin(x * 1.3)


## About a thousand flowers and herbs in drifts, low by the path and tall along the walls.
## What Lily can pick stands in herb_spots; the rest is there to be beautiful.
func _plant(rng: RandomNumberGenerator) -> void:
	flora = Flora.new()
	flora.name = "Flowers"
	flora.beds = [YARD, Rect2(FountainCourt.MIDDLE - Vector2(9, 9), Vector2(18, 18))]
	add_child(flora)
	var dug: Array = []
	var inside := FIELD.grow(-0.35)
	var at := func(x: float, z: float) -> Variant:
		if Garden.path_off(x, z) < PATH_HALF + 0.14 or not inside.has_point(Vector2(x, z)):
			return null
		return _on(x, z) + Vector3(0, SOIL_UP, 0)
	var depth := func(x: float, z: float) -> float:
		var wall := minf(minf(x - inside.position.x, inside.end.x - x), z - inside.position.y)
		var off := Garden.path_off(x, z) - PATH_HALF
		return clampf(off / maxf(off + wall, 0.1), 0.0, 1.0) if off < 4.0 else clampf(1.0 - wall / 3.2, 0.35, 1.0)
	var placed := func(kind: String, where: Array, spot: Vector3) -> void:
		dug.append(spot)
		if AlchemyItems.HERBS.has(kind):
			herb_spots.append([kind, to_global(spot), where])
	flora.plant(inside, [[0.0, ["thyme", "violet", "flax", "thyme"]], [0.13, ["lavender", "poppy", "flax", "sunpetal", "sage", "violet", "lavender"]],
		[0.42, ["sunpetal", "moonbell", "poppy", "lavender", "allium", "sage", "rosebell"]], [0.74, ["rosebell", "delphinium", "rose", "moonbell", "hydrangea", "rosebell"]]], at, depth, rng, placed)
	flora.fill(inside, ["thyme", "violet", "thyme", "fern", "thyme"], at, rng, placed)
	Garden.mounds(self, dug)
	# a loose border outside the garden wall, either side of the gate
	for k in 30:
		var x := rng.randf_range(YARD.position.x + 0.2, -SHOP.w * 0.5 - 0.4)
		if absf(x - GATE.x) < GATE_HALF + 0.5:
			continue
		var kind: String = ["lavender", "poppy", "thyme", "flax", "rosebell", "thyme", "sunpetal"][k % 7]
		flora.add(kind, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.8, 1.1)),
			_on(x, YARD.end.y + rng.randf_range(0.4, 0.8))), Flora.tint(kind, k, rng))


## Grows plant i of herb_spots to `size` of itself (0 = picked).
func show_plant(i: int, size: float) -> void:
	flora.resize(herb_spots[i][2], size)


# ------------------------------------------------------- where customers walk

## Up or down Lantern Way.
func lane(side: float) -> Vector3:
	return _lanes[0 if side > 0.0 else 1]


## Further along the same way, round the bend.
func far_lane(side: float) -> Vector3:
	var p := lane(side) + (lane(side) - lane(-side)).normalized() * 32.0
	return Vector3(p.x, _g.height(p.x, p.z), p.z)


## The end of the street nobody is watching, for somebody to come from.
func quiet_lane() -> float:
	var side := 1.0 if randf() < 0.5 else -1.0
	return -side if Adventurer.in_view(self, lane(side)) else side


## From the street, through the front door.
func way_in() -> Array:
	return [to_global(_on(0.0, 9.0)), from_door(Vector3(0, 0, 1.6)), from_door(Vector3(0, 0, -1.3))]


## 0 at the counter, 1 waiting by the herb baskets, 2 at the counter's other end,
## 3 by the window. They stop a metre short of it, as anyone walking with a GuideBrain
## does, and none stands in the way from the door to the others.
func stand(slot: int) -> Vector3:
	return from_door([Vector3(0.2, 0, -2.55), Vector3(2.4, 0, -2.3), Vector3(-2.0, 0, -2.3), Vector3(3.5, 0, -1.2)][slot])
