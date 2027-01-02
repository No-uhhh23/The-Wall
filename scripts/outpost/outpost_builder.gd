@tool
class_name OutpostBuilder
extends Node3D
## Builds the whole outpost plateau in code: the ground, the side ridges, the
## Wall with its shafts, the Wallwood forest that screens the shafts, and the
## town (market, smithies, lodging and the rest).
##
## Layout (top view, metres). North is -Z.
##   z = +40         cliff edge (the vista thread owns everything past it)
##   z = +30 .. -60  Market Row along the main road, cliff-side tavern
##   z = -90         Central plaza and shrine, duel ring west, Loot Exchange east
##   z = -150        Cartographer's tower, Relic vault, Stash house
##   z = -190        Ring road along the forest edge, Warden's gate
##   z = -195..-298  The Wallwood: dense trees, one winding path per shaft
##   z = -300        Face of the Wall, the great fissure, the way to the shafts
##   x = +-270       Rock ridges close the sides
##
## It is a @tool script so the outpost shows in the editor too. Nodes made
## here have no owner, so they are never saved into the .tscn: edit this file
## (or OutpostKit) to change the outpost, not the scene.

const Carving := preload("res://scripts/polish/carving.gd")
const K := preload("res://scripts/outpost/outpost_kit.gd")
const Pace := preload("res://scripts/ui/loading/load_pace.gd")

const HALF_WIDTH := 270.0
const CLIFF_Z := 40.0
const WALL_Z := -300.0
const FOREST_NEAR_Z := -196.0
const RING_ROAD_Z := -190.0
const SHAFT_WIDTH := 8.0
const SHAFT_HEIGHT := 12.0
const SHAFT_DEPTH := 18.0
## The great fissure in the Wall (Noah, Dec 20): the one way into the rock.
## The 20 shafts start as doorways inside the cavern behind it (WallCavern).
const FISSURE_X := 0.0

## Shaft names, one for each spawn in the land beyond (shaft_name_of); the last four are the north's.
const SHAFT_NAMES := [
	"The Weeping Shaft", "Hollow Crown", "Ashgate", "Thornmouth",
	"Old Lantern", "Serpent's Throat", "Cold Hearth", "Widow's Door",
	"Bellstone", "Ember Gullet", "Moth Gate", "Greywater Run",
	"Hunter's Notch", "Sleeper's Arch", "Rook Tunnel", "Last Light",
	"Longfall", "Saltway", "Blind Door", "Drowned Stair",
]

@export var forest_seed: int = 1337
@export var rebuild_in_editor: bool = false:
	set(v):
		if v and is_inside_tree():
			build()

## Filled by build(): one entry per shaft.
## { name, spawn, title, mouth: Vector3 (in front of its doorway), out: Vector3
## (facing out of the doorway), trail_start: Vector3 }
var shafts: Array = []

## Under a loading screen the build takes many frames: `built` comes at its end.
signal built
var is_built := false

var _rng := RandomNumberGenerator.new()
var _paths: Array = []   # Array of PackedVector2Array (x, z) per shaft trail (coarse)
var _clear_paths: Array = []   # more polylines the forest keeps clear (forks, forecourts)
const ForestFloor := preload("res://scripts/outpost/wallwood/forest_floor.gd")
var _forest_floor: GeometryInstance3D
var _north_ground: MeshInstance3D
var _trails: Array = []  # WallwoodTrails.make_path() result per shaft


func _ready() -> void:
	build()


func build() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	is_built = false
	shafts.clear()
	_paths.clear()
	_clear_paths.clear()
	_trails.clear()
	_rng.seed = forest_seed
	LitterMap.clear()
	_build_ground()
	await Pace.rest("outpost: ground")
	_throw_ridge_dice()
	reach = Reach.new()
	add_child(reach)
	await reach.build()
	await Pace.rest("outpost: reach")
	await _build_wall_and_shafts()
	await _build_forest()
	await _build_trails()
	await Pace.rest("outpost: wallwood trails")
	await _lift_north()
	await _build_town()
	_build_safe_zone()
	await Pace.rest("outpost: safe zone")
	is_built = true
	built.emit()


# ---------------------------------------------------------------- terrain

## Everything north of the town was built at y 0: put it on the rise (Rise).
## The Wall, its rock and the caves were placed Rise.H higher already.
func _lift_north() -> void:
	for c in get_children():
		if String(c.name) in ["Ground", "Wall", "TunnelRock", "Cavern", "Town", "Reach"]:
			continue
		Rise._lift(c)
		await Pace.rest("outpost: rise")
	Rise._bend_mesh(_north_ground, true)
	await Pace.rest("outpost: rise ground")
	Rise._bend_mesh(_forest_floor as MeshInstance3D, true)
	var body := StaticBody3D.new()
	body.name = "RiseBody"
	var cs := CollisionShape3D.new()
	cs.shape = _north_ground.mesh.create_trimesh_shape()
	body.add_child(cs)
	_north_ground.add_child(body)
	_sink_under_wood()
	TrailBanks.build(self, _forest_floor.material_override)
	await Pace.rest("outpost: trail banks")
	var trail: PackedVector2Array = _paths[0]
	var clear := func(p: Vector2, r: float) -> bool:
		if p.distance_to(Vector2(-95.0, -290.0)) < 13.0 + r:      # the crack with an altar in it (Secrets)
			return true
		for q in trail:
			if q.distance_to(p) < r + 2.5:
				return true
		return false
	var fallen := Rockfall.sites(-HALF_WIDTH + 4.0, HALF_WIDTH - 4.0, forest_seed, clear)
	var heaps := Rockfall.cones(fallen, clear)
	await Rockfall.build_heaps(self, heaps, _forest_floor.material_override, Rise.north)
	await Rockfall.strew(self, heaps, forest_seed + 3, Rise.north, clear)
	await Rockfall.cover(self, heaps.filter(func(c: Vector3) -> bool: return absf(c.x) < 80.0), forest_seed + 5, Rise.north, 2.6)
	await Rockfall.build(self, fallen, forest_seed, func(x: float, z: float) -> float: return Rise.north(x, z) + Rockfall.heap(heaps, x, z))
	LitterMap.commit()
	await Pace.rest("outpost: rise ground")


## The forest floor is what one sees there; the sheet below carries one's feet, and must not show through it.
func _sink_under_wood() -> void:
	var m := _north_ground.mesh as ArrayMesh
	var arr := m.surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var o := _north_ground.global_position
	for i in v.size():
		if absf(v[i].x + o.x) < HALF_WIDTH - 3.0 and v[i].z + o.z < FOREST_NEAR_Z - 3.0 and v[i].z + o.z > WALL_Z + 2.0:
			v[i].y -= 0.5
	arr[Mesh.ARRAY_VERTEX] = v
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	out.surface_set_material(0, m.surface_get_material(0))
	_north_ground.mesh = out


func _build_ground() -> void:
	var g := K.group(self, "Ground", Vector3.ZERO)
	# Rock body of the plateau. Its top is a little below y = 0 under the town,
	# where TownBuilder lays a rolling height field over it; under the Wallwood
	# and the Wall the top is exactly y = 0. Bottom at y = -300.
	var town_z0 := TownGround.Z0 + 1.0   # where the town's height field ends (north)
	var depth := CLIFF_Z - (WALL_Z - 140.0)
	K.box(g, Vector3(0, -152, CLIFF_Z - depth / 2), Vector3(HALF_WIDTH * 2 + 4, 296, depth), "ground")
	var nd := town_z0 - (WALL_Z - 140.0)
	K.box(g, Vector3(0, -2, town_z0 - nd / 2), Vector3(HALF_WIDTH * 2 + 4, 4, nd), "ground")
	# Darker forest floor so the Wallwood reads as its own place.
	# The rise toward the Wall (Rise): a ground sheet built flat here and bent
	# onto the slope with the Wallwood in _lift_north().
	var pm := PlaneMesh.new()
	var z0 := TownGround.Z0 + 2.0      # (its corners, and the floor's below, lie on Rise.GRID)
	pm.size = Vector2(HALF_WIDTH * 2 + 5, z0 - (WALL_Z - 30.0))
	pm.subdivide_depth = roundi(pm.size.y / Rise.GRID.y) - 1
	pm.subdivide_width = roundi(pm.size.x / Rise.GRID.x) - 1
	_north_ground = K._place(g, pm, Vector3(0, 0.0, (z0 + WALL_Z - 30.0) / 2), "ground", Vector3.ZERO)
	# Darker forest floor so the Wallwood reads as its own place.
	var fm := PlaneMesh.new()
	# (half a metre on under Reach's land: it used to stop two metres short of it, and the bare sheet below shone there)
	fm.size = Vector2(HALF_WIDTH * 2 + 5, FOREST_NEAR_Z - WALL_Z + 2)
	fm.subdivide_depth = roundi(fm.size.y / Rise.GRID.y) - 1
	fm.subdivide_width = roundi(fm.size.x / Rise.GRID.x) - 1
	_forest_floor = K._place(g, fm, Vector3(0, 0.02, (FOREST_NEAR_Z + WALL_Z) / 2 - 1), "ground_dark", Vector3.ZERO)


## Ridges shut the town in on both sides until Dec 30 (Noah: "I want you to remove those"). Their dice are still
## thrown, so that no tree or trail that came after them moves.
func _throw_ridge_dice() -> void:
	for side in 2:
		var z := CLIFF_Z
		while z > WALL_Z - 60:
			var long := _rng.randf_range(45, 70)
			for k in 9:
				_rng.randf()
			z -= long


# ---------------------------------------------------------------- wall & shafts

## Where trails leave the ring road for the Wall: only the fissure now.
func _shaft_xs() -> Array:
	return [FISSURE_X]


## The name of the shaft that leads to `spawn`: the one the quests, the map, the compass and the
## spoken lines all use. By the land's place from west to east, whatever order the doorways stand in, and the
## lands of the north after the rest, so that no older shaft changes its name.
static func shaft_name_of(spawn: StringName) -> String:
	var keys: Array = BeyondTravel.SPAWNS.keys()
	keys.sort_custom(func(a, b) -> bool:
		var at: Vector2 = BeyondTravel.SPAWNS[a]["xz"]
		var to: Vector2 = BeyondTravel.SPAWNS[b]["xz"]
		var north := at.y < -BeyondWorldGen.HALF
		return at.x < to.x if north == (to.y < -BeyondWorldGen.HALF) else not north)
	var i := keys.find(spawn)
	return SHAFT_NAMES[i] if i >= 0 else "any shaft"


## Spawns, easiest land first.
func _spawns_by_level() -> Array:
	var keys: Array = BeyondTravel.SPAWNS.keys()
	keys.sort_custom(func(a, b) -> bool:
		return EconomyBalance.zone_t(BeyondTravel.SPAWNS[a]["xz"]) < EconomyBalance.zone_t(BeyondTravel.SPAWNS[b]["xz"]))
	return keys


func _build_wall_and_shafts() -> void:
	var x := FISSURE_X
	# The rock itself (face, storm, sound) is TheWall, in res://scripts/wall/.
	# It leaves the fissure open; the cavern behind it is WallCavern.
	var wall := TheWall.new()
	wall.name = "Wall"
	wall.position = Vector3(0, Rise.H, WALL_Z)   # the foot of the Wall sits on top of the rise
	wall.shaft_xs = PackedFloat32Array()
	wall.fissure_x = x
	wall.fissure_hw0 = WallCavern.HW0
	wall.fissure_top = WallCavern.TOP
	wall.carved_gates = true
	wall.carved_foot = true
	wall.winged = true      # out to both ends of the mountain
	add_child(wall)
	await Pace.rest("outpost: the Wall")
	# A solid band just behind the face keeps everyone out of the rock, except
	# through the fissure.
	var g := K.group(self, "TunnelRock", Vector3.ZERO)
	var depth := 60.0
	var zc := WALL_Z - 0.5 - depth / 2
	var wall_w := ReachShape.TIP * 2.0
	var gap := WallCavern.HW0 + 4.0
	for side: Array in [[-wall_w / 2, x - gap], [x + gap, wall_w / 2]]:
		var a: float = side[0]
		var b: float = side[1]
		K.box(g, Vector3((a + b) / 2, Rise.H + SHAFT_HEIGHT / 2, zc), Vector3(b - a, SHAFT_HEIGHT, depth), "rock_dark")
	var rock := TheWall.rock_material()
	for mi: MeshInstance3D in g.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = rock
		mi.visible = false   # behind the face; only there to be solid

	var spawns := _spawns_by_level()
	var names: Array = spawns.map(shaft_name_of)
	var cave := WallCavern.new()
	cave.name = "Cavern"
	cave.position.y = Rise.H
	add_child(cave)
	await cave.build(x, wall.shape, spawns)
	for i in cave.doors.size():
		_add_shaft(cave.doors[i], names[i], spawns[i])

	# One curvy trail through the forest, from the ring road to the fissure
	# (scripts/outpost/wallwood/wallwood_trails.gd).
	var trail := WallwoodTrails.make_path(x, RING_ROAD_Z, FOREST_NEAR_Z, WALL_Z, _rng)
	_trails.append(trail)
	TrailBanks.lay(_trails)
	_paths.append(WallwoodTrails.coarse(trail["main"]))
	for f in trail["forks"]:
		_clear_paths.append(WallwoodTrails.coarse(f))
	# the fissure's foot: a wide clearing
	for row: Array in [[4.0, 22.0], [9.5, 20.0], [15.0, 14.0], [20.0, 8.0]]:
		_clear_paths.append(PackedVector2Array([Vector2(x - row[1], WALL_Z + row[0]), Vector2(x + row[1], WALL_Z + row[0])]))


## The trigger in a doorway's passage, and the shafts list entry.
func _add_shaft(door: CarvedDoorway, shaft_name: String, spawn: StringName) -> void:
	var title: String = BeyondTravel.SPAWNS[spawn]["title"]
	var area := ShaftEntrance.new()
	area.name = "Entrance"
	area.shaft_name = shaft_name
	area.spawn = spawn
	area.destination_title = title
	area.position = Vector3(0, door.height / 2, -CarvedDoorway.DEPTH + 4.5)
	area.add_to_group("shafts")
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(CarvedDoorway.HW * 2.0 - 0.4, door.height, 4)
	cs.shape = shape
	area.add_child(cs)
	door.add_child(area)
	var out := door.global_transform.basis.z.normalized()
	shafts.append({
		"name": shaft_name, "spawn": spawn, "title": title,
		"mouth": door.global_position + out * 2.0 + Vector3(0, 0.5, 0),
		"out": out,
		"trail_start": Vector3(FISSURE_X, Rise.at(RING_ROAD_Z) + 0.5, RING_ROAD_Z),
	})


# ---------------------------------------------------------------- forest

func _near_path(p: Vector2, clearance: float) -> bool:
	for path in _paths:
		var pts: PackedVector2Array = path
		if absf(p.x - pts[0].x) > 25:
			continue
		for i in pts.size() - 1:
			var c := Geometry2D.get_closest_point_to_segment(p, pts[i], pts[i + 1])
			if c.distance_to(p) < clearance:
				return true
	return false


func _build_forest() -> void:
	# The Wallwood (trees, undergrowth, trail lanterns): scripts/outpost/wallwood/.
	var ww := WallwoodBuilder.new()
	ww.half_width = HALF_WIDTH
	ww.near_z = FOREST_NEAR_Z
	ww.wall_z = WALL_Z
	ww.clear_paths = _clear_paths
	await ww.build(self, _paths, forest_seed)
	await Pace.rest("outpost: wallwood")
	var gates := [FISSURE_X]   # the one way into the Wall
	await ForestFloor.build(self, _forest_floor, _trails, gates, HALF_WIDTH, FOREST_NEAR_Z, WALL_Z, forest_seed)
	await Pace.rest("outpost: forest floor")


func _multimesh(parent: Node, node_name: String, mesh: Mesh, xforms: Array[Transform3D], colors: Array[Color]) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = not colors.is_empty()
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
		if mm.use_colors:
			mm.set_instance_color(i, colors[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	parent.add_child(mmi)


# ---------------------------------------------------------------- trails & town

func _road(parent: Node, a: Vector2, b: Vector2, width: float, mat_key: String = "dirt") -> void:
	var mid := (a + b) / 2
	var d := b - a
	var yaw := rad_to_deg(atan2(d.x, d.y))
	K.box(parent, Vector3(mid.x, 0.03, mid.y), Vector3(width, 0.06, d.length() + width * 0.5), mat_key, Vector3(0, yaw, 0), false)


## Forest trails from the ring road to each shaft mouth. (The ring road and
## every street south of it are painted into the town ground by TownBuilder.)
func _build_trails() -> void:
	var wt := WallwoodTrails.new()
	wt.forest_z = FOREST_NEAR_Z
	wt.wall_z = WALL_Z
	await wt.build(self, _trails, forest_seed)


## The town between the cliff and the ring road: see scripts/outpost/town/.
var town: TownBuilder
## The land on both sides, out to the ends of the mountain.
var reach: Reach


func _build_town() -> void:
	town = TownBuilder.new()
	town.name = "Town"
	add_child(town)
	await town.build(_shaft_xs())
	preload("res://scripts/essentials/near_only.gd").watch(town)
	reach.town_height = town.ground.height


func _build_safe_zone() -> void:
	var zone := SafeZone.new()
	zone.name = "SafeZone"
	var depth := CLIFF_Z - WALL_Z + 20
	zone.position = Vector3(0, 30, CLIFF_Z - depth / 2)
	var cs := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(ReachShape.TO * 2.0, 80, depth)      # all of it is the outpost, out to both ends
	cs.shape = s
	zone.add_child(cs)
	add_child(zone)


# ---------------------------------------------------------------- queries

## Where to put a player coming back through the shaft that leads to `spawn`.
func return_point(spawn: StringName) -> Dictionary:
	for s in shafts:
		if s["spawn"] == spawn:
			return s
	return {}


func random_trail_start() -> Vector3:
	if shafts.is_empty():
		return Vector3(0, 0, RING_ROAD_Z)
	return shafts[_rng.randi() % shafts.size()]["trail_start"]
