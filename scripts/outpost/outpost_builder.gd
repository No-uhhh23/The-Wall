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
##   z = -300        Face of the Wall, 16 shaft mouths across x = -240..240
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
const SHAFT_SPACING := 32.0

## Shaft names, west to east. Each shaft leads to a different spawn in the
## land beyond; shafts are matched to spawns by east-west position so the
## geography roughly lines up.
const SHAFT_NAMES := [
	"The Weeping Shaft", "Hollow Crown", "Ashgate", "Thornmouth",
	"Old Lantern", "Serpent's Throat", "Cold Hearth", "Widow's Door",
	"Bellstone", "Ember Gullet", "Moth Gate", "Greywater Run",
	"Hunter's Notch", "Sleeper's Arch", "Rook Tunnel", "Last Light",
]

@export var forest_seed: int = 1337
@export var rebuild_in_editor: bool = false:
	set(v):
		if v and is_inside_tree():
			build()

## Filled by build(): one entry per shaft.
## { name, spawn, title, mouth: Vector3, trail_start: Vector3 }
var shafts: Array = []

## Under a loading screen the build takes many frames: `built` comes at its end.
signal built
var is_built := false

var _rng := RandomNumberGenerator.new()
var _paths: Array = []   # Array of PackedVector2Array (x, z) per shaft trail (coarse)
var _clear_paths: Array = []   # more polylines the forest keeps clear (forks, forecourts)
const ForestFloor := preload("res://scripts/outpost/wallwood/forest_floor.gd")
var _forest_floor: GeometryInstance3D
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
	_build_ground()
	await Pace.rest("outpost: ground")
	await _build_ridges()
	await Pace.rest("outpost: ridges")
	await _build_wall_and_shafts()
	await _build_forest()
	await _build_trails()
	await Pace.rest("outpost: wallwood trails")
	await _build_town()
	_build_safe_zone()
	await Pace.rest("outpost: safe zone")
	is_built = true
	built.emit()


# ---------------------------------------------------------------- terrain

func _build_ground() -> void:
	var g := K.group(self, "Ground", Vector3.ZERO)
	# Rock body of the plateau. Its top is a little below y = 0 under the town,
	# where TownBuilder lays a rolling height field over it; under the Wallwood
	# and the Wall the top is exactly y = 0. Bottom at y = -300.
	var town_z0 := TownGround.Z0 + 1.0   # where the town's height field ends (north)
	var depth := CLIFF_Z - (WALL_Z - 140.0)
	K.box(g, Vector3(0, -152, CLIFF_Z - depth / 2), Vector3(HALF_WIDTH * 2 + 120, 296, depth), "ground")
	var nd := town_z0 - (WALL_Z - 140.0)
	K.box(g, Vector3(0, -2, town_z0 - nd / 2), Vector3(HALF_WIDTH * 2 + 120, 4, nd), "ground")
	# Darker forest floor so the Wallwood reads as its own place.
	_forest_floor = K.box(g, Vector3(0, 0.01, (FOREST_NEAR_Z + WALL_Z) / 2 - 1), Vector3(HALF_WIDTH * 2, 0.02, FOREST_NEAR_Z - WALL_Z + 2), "ground_dark", Vector3.ZERO, false)


func _build_ridges() -> void:
	var g := K.group(self, "Ridges", Vector3.ZERO)
	# Craggy rock in the Wall's material, warmer near the cliff and darker as
	# it nears the Wall, so the plateau reads as held in the Wall's arms.
	# Collision stays as boxes (cheap, and the ridges are not walkable).
	var mats: Array[ShaderMaterial] = []
	for k in 4:
		var t := k / 3.0
		var rm := TheWall.rock_material(Color(0.5, 0.45, 0.4).lerp(Color(0.32, 0.3, 0.33), t))
		rm.set_shader_parameter("face_dir", Vector2(0.0, 1.0))   # ridge faces run along z
		mats.append(rm)
	var rock_id := 0
	for side in [-1.0, 1.0]:
		var z := CLIFF_Z
		var i := 0
		while z > WALL_Z - 60:
			var seg_len := _rng.randf_range(45, 70)
			var t := clampf((CLIFF_Z - z) / (CLIFF_Z - WALL_Z), 0.0, 1.0)
			var h := lerpf(55.0, 230.0, t) + _rng.randf_range(-15, 15)
			var w := _rng.randf_range(50, 75)
			var m: ShaderMaterial = mats[mini(int(t * 4.0), 3)]
			var pos := Vector3(side * (HALF_WIDTH + w / 2 - 6), h / 2 - 30, z - seg_len / 2)
			var size := Vector3(w, h, seg_len + 10)
			var main := K.box(g, pos, size, "rock",
				Vector3(_rng.randf_range(-4, 4), _rng.randf_range(-8, 8), side * _rng.randf_range(2, 7)))
			# the rock's mesh is pure data: made on a worker while the screen is up
			var made: Array = []
			var rs := forest_seed + rock_id
			await Pace.on_worker(func() -> void: made.append(WallProps.crag_mesh(size * 1.12, rs, 0.2)), "outpost: ridge rock mesh")
			main.mesh = made[0]
			main.material_override = m
			await Pace.rest("outpost: ridge rock")
			rock_id += 1
			# a leaning crag on the inner face
			var crag_size := Vector3(10, h * 0.7, _rng.randf_range(12, 22))
			var crag := K.box(g, Vector3(side * (HALF_WIDTH - 2), h * 0.4, z - seg_len * 0.4), crag_size, "rock_dark",
				Vector3(_rng.randf_range(-6, 6), _rng.randf_range(-20, 20), side * _rng.randf_range(6, 14)))
			var made2: Array = []
			var cs_seed := forest_seed + rock_id
			await Pace.on_worker(func() -> void: made2.append(WallProps.crag_mesh(crag_size * Vector3(1.6, 1.08, 1.2), cs_seed, 0.3)), "outpost: ridge crag mesh")
			crag.mesh = made2[0]
			crag.material_override = m
			rock_id += 1
			z -= seg_len
			i += 1
			await Pace.rest("outpost: ridge")


# ---------------------------------------------------------------- wall & shafts

func _shaft_xs() -> Array:
	var xs := []
	var n := SHAFT_NAMES.size()
	for i in n:
		xs.append((i - (n - 1) / 2.0) * SHAFT_SPACING)
	return xs


func _spawns_west_to_east() -> Array:
	var keys: Array = BeyondTravel.SPAWNS.keys()
	keys.sort_custom(func(a, b) -> bool:
		return (BeyondTravel.SPAWNS[a]["xz"] as Vector2).x < (BeyondTravel.SPAWNS[b]["xz"] as Vector2).x)
	return keys


func _build_wall_and_shafts() -> void:
	var xs := _shaft_xs()
	var spawns := _spawns_west_to_east()
	# The rock itself (face, stakes, cages, storm, eyes, sound) is TheWall,
	# in res://scripts/wall/. It leaves holes where the shaft mouths are.
	var wall := TheWall.new()
	wall.name = "Wall"
	wall.position = Vector3(0, 0, WALL_Z)
	wall.shaft_xs = PackedFloat32Array(xs)
	wall.shaft_width = SHAFT_WIDTH
	wall.shaft_height = SHAFT_HEIGHT
	wall.carved_gates = true
	add_child(wall)
	await Pace.rest("outpost: the Wall")
	# Solid blocks around the tunnels, just behind the face: the band between
	# the mouths, a roof over them and a plug behind each tunnel. They give the
	# tunnels their walls and keep everyone out of the rock.
	var g := K.group(self, "TunnelRock", Vector3.ZERO)
	var depth := 60.0
	var zc := WALL_Z - depth / 2
	var wall_w := HALF_WIDTH * 2 + 120
	var edges := [-wall_w / 2]
	for x in xs:
		edges.append(x - SHAFT_WIDTH / 2)
		edges.append(x + SHAFT_WIDTH / 2)
	edges.append(wall_w / 2)
	for i in range(0, edges.size(), 2):
		var a: float = edges[i]
		var b: float = edges[i + 1]
		K.box(g, Vector3((a + b) / 2, SHAFT_HEIGHT / 2, zc), Vector3(b - a, SHAFT_HEIGHT, depth), "rock_dark")
	K.box(g, Vector3(0, SHAFT_HEIGHT + 5.0, zc), Vector3(wall_w, 10.0, depth), "rock_dark")
	var plug_depth := depth - SHAFT_DEPTH
	for x in xs:
		K.box(g, Vector3(x, SHAFT_HEIGHT / 2, WALL_Z - SHAFT_DEPTH - plug_depth / 2), Vector3(SHAFT_WIDTH, SHAFT_HEIGHT, plug_depth), "rock_dark")

	var shafts_root := K.group(self, "Shafts", Vector3.ZERO)
	for i in xs.size():
		var spawn: StringName = spawns[i % spawns.size()]
		var title: String = BeyondTravel.SPAWNS[spawn]["title"]
		await _build_shaft(shafts_root, i, xs[i], SHAFT_NAMES[i], spawn, title)
		await Pace.rest("outpost: shaft gate")


func _build_shaft(parent: Node3D, idx: int, x: float, shaft_name: String, spawn: StringName, title: String) -> void:
	var g := K.group(parent, "Shaft%02d" % (idx + 1), Vector3(x, 0, WALL_Z))
	# The ancient gate around the mouth, dressed for the land it leads to:
	# scripts/wall/shaft_gate.gd (arch, guardians, tunnel lining, veil, lights).
	var gate := ShaftGate.new()
	gate.name = "Gate"
	gate.mouth_width = SHAFT_WIDTH
	gate.mouth_height = SHAFT_HEIGHT
	gate.tunnel_depth = SHAFT_DEPTH
	g.add_child(gate)
	await gate.build(ShaftGate.region_for_spawn(spawn), forest_seed + idx * 101)
	gate.inscribe(shaft_name, "to " + title)

	# Trigger deep in the tunnel: walking in takes you through.
	var area := ShaftEntrance.new()
	area.name = "Entrance"
	area.shaft_name = shaft_name
	area.spawn = spawn
	area.destination_title = title
	area.position = Vector3(0, SHAFT_HEIGHT / 2, -SHAFT_DEPTH + 4)
	area.add_to_group("shafts")
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(SHAFT_WIDTH - 0.5, SHAFT_HEIGHT, 4)
	cs.shape = shape
	area.add_child(cs)
	g.add_child(area)

	# Curvy trail through the forest, from the ring road to the gate
	# (scripts/outpost/wallwood/wallwood_trails.gd). The Wallwood keeps its
	# trees clear of the coarse copies in _paths and _clear_paths.
	var trail := WallwoodTrails.make_path(x, RING_ROAD_Z, FOREST_NEAR_Z, WALL_Z, _rng)
	_trails.append(trail)
	_paths.append(WallwoodTrails.coarse(trail["main"]))
	for f in trail["forks"]:
		_clear_paths.append(WallwoodTrails.coarse(f))
	# the gate's forecourt and guardians
	_clear_paths.append(PackedVector2Array([Vector2(x - 13.0, WALL_Z + 4.0), Vector2(x + 13.0, WALL_Z + 4.0)]))
	_clear_paths.append(PackedVector2Array([Vector2(x - 11.0, WALL_Z + 9.5), Vector2(x + 11.0, WALL_Z + 9.5)]))
	# a small glade before each gate, so it reveals itself as you come out of the trees
	_clear_paths.append(PackedVector2Array([Vector2(x - 8.0, WALL_Z + 15.0), Vector2(x + 8.0, WALL_Z + 15.0)]))
	_clear_paths.append(PackedVector2Array([Vector2(x - 4.0, WALL_Z + 20.0), Vector2(x + 4.0, WALL_Z + 20.0)]))
	# Signpost where the trail leaves the ring road.
	var post := K.group(self, "Signpost%02d" % (idx + 1), Vector3(x + 3.5, 0, RING_ROAD_Z - 4))
	K.cyl(post, Vector3(0, 1.4, 0), 0.12, 2.8, "wood_dark", true, -1.0, 8)
	Carving.board(post, Transform3D(Basis(Vector3.BACK, deg_to_rad(3.0)), Vector3(0, 2.3, 0.14)), Vector3(2.7, 0.72, 0.09), "%s\nto %s" % [shaft_name, title])

	shafts.append({
		"name": shaft_name, "spawn": spawn, "title": title,
		"mouth": Vector3(x, 0.5, WALL_Z + 4),
		"trail_start": Vector3(x, 0.5, RING_ROAD_Z),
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
	var gates := []
	for s: Dictionary in shafts:
		gates.append((s["mouth"] as Vector3).x)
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


func _build_town() -> void:
	town = TownBuilder.new()
	town.name = "Town"
	add_child(town)
	await town.build(_shaft_xs())


func _build_safe_zone() -> void:
	var zone := SafeZone.new()
	zone.name = "SafeZone"
	var depth := CLIFF_Z - WALL_Z + 20
	zone.position = Vector3(0, 30, CLIFF_Z - depth / 2)
	var cs := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(HALF_WIDTH * 2, 80, depth)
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
