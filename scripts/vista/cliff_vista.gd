class_name CliffVista
extends Node3D
const PaceJobs := preload("res://scripts/ui/loading/load_pace.gd")   # jobs that say themselves when done
## The view off the cliff: a vast, unreachable land far below the outpost.
##
## Pure backdrop. Nothing here has collision and the player can never get
## there. Place this node with its origin on the cliff edge (top of the drop,
## centre of the outpost) and its +Z pointing out over the drop. It builds:
##   * the mountain we are standing on (cliff face + flanks falling ~2.5 km)
##   * one big polar-grid terrain mesh out to ~24 km with five regions:
##       left  : Frost Teeth   (icy, sharp, snow-covered peaks)
##       c-left: Greenvale     (rolling valleys, forests, rivers and lakes)
##       c-right: Glimmerreach (teal hills, rounded pinnacles, glowing veins,
##                              crystal spires)
##       right : Ember Spires  (jagged, terraced, red-ochre dry ranges)
##       far rim: a ring of hazy ranges that closes the horizon
##   * lakes/rivers (one water plane), two drifting cloud layers, floating
##     islands with waterfalls, and flocks of great birds circling below.
## All materials do their own aerial haze (scene fog is disabled on them) so
## the land fades to the sky colour with distance, which sells the scale.
##
## The terrain mesh is built on a worker thread and cached in user:// so later
## loads are instant. Change `world_seed` or CACHE_VERSION to rebuild.

signal built

const Front := preload("res://scripts/vista/vista_front.gd")
const Pace := preload("res://scripts/ui/loading/load_pace.gd")

## false = the far scenery as it was before Dec 21: flat clouds, no finer land in
## front, no photo ground. One line to change if the new one gives trouble.
static var fine := true

const CACHE_VERSION := 4
## The far terrain's own version (vista_front.gd keeps its file when only this one changes).
const TERRAIN_VERSION := 9
const TERRAIN_SHADER := preload("res://scenes/vista/materials/vista_terrain.gdshader")
const CUT_SHADER := preload("res://scenes/vista/materials/vista_terrain_cut.gdshader")
const CLOUD_SHADER := preload("res://scenes/vista/materials/vista_clouds.gdshader")
const WATER_SHADER := preload("res://scenes/vista/materials/vista_water.gdshader")
const CRYSTAL_SHADER := preload("res://scenes/vista/materials/vista_crystal.gdshader")
const BIRD_SHADER := preload("res://scenes/vista/materials/vista_bird.gdshader")
const FALLS_SHADER := preload("res://scenes/vista/materials/vista_falls.gdshader")

enum Region { ICE, VALLEY, MAGIC, DRY }
const REGION_NAMES := ["Frost Teeth", "Greenvale", "Glimmerreach", "Ember Spires"]
## Centre bearing of each region in degrees (0 = straight out, + = right).
const REGION_ANGLE := [-80.0, -26.0, 20.0, 68.0]
const REGION_WIDTH := 24.0
const GROUND := [Color(0.80, 0.86, 0.93), Color(0.34, 0.53, 0.25), Color(0.36, 0.62, 0.56), Color(0.84, 0.63, 0.40)]
const ROCK := [Color(0.40, 0.48, 0.60), Color(0.48, 0.44, 0.39), Color(0.62, 0.52, 0.74), Color(0.72, 0.36, 0.22)]
const SNOW_LINE := [-1950.0, -1500.0, -1150.0, 900.0]
const FOREST := [0.0, 1.0, 0.6, 0.0]
const GLOW := [0.0, 0.0, 1.0, 0.0]
const ROCK_BIAS := [0.04, -0.04, -0.06, 0.1]
const MASSIF_GROUND := Color(0.46, 0.5, 0.36)
const MASSIF_ROCK := Color(0.52, 0.48, 0.44)
const FLOOR := -2440.0
## How much lower than its rim the mountain top lies under the town.
const UNDER_TOWN := 14.0

@export var world_seed: int = 7177
@export_group("Cliff the vista hangs from")
## Half width (x) of the outpost plateau. The vista's own cliff wraps it.
@export var plateau_half_width: float = 270.0
## How far back (-z) the plateau runs from the cliff edge.
@export var plateau_depth: float = 340.0
@export_group("Land")
@export var radius: float = 24000.0
@export var segments: int = 256
@export var water_level: float = -2470.0
@export var island_count: int = 7
@export var crystal_clusters: int = 26
@export var bird_flocks: int = 4
@export_group("Sky and air")
@export var cloud_height: float = -1050.0
@export var cloud_coverage: float = 0.4
@export var mist_height: float = -2250.0
@export var haze_color: Color = Color(0.70, 0.76, 0.86)
## Use the scene's sky horizon colour (if it is a ProceduralSkyMaterial).
@export var match_sky_haze: bool = true
@export var haze_density: float = 0.00007
## The active camera's far plane is raised to at least this.
@export var camera_far: float = 30000.0
@export var use_cache: bool = true

var n_warp: FastNoiseLite
var n_ice: FastNoiseLite
var n_hills: FastNoiseLite
var n_magic: FastNoiseLite
var n_dry: FastNoiseLite
var n_river: FastNoiseLite
var n_lake: FastNoiseLite
var n_cliff: FastNoiseLite
var n_butt: FastNoiseLite
var n_rim: FastNoiseLite
var _materials: Array[ShaderMaterial] = []
var _islands: Array[Node3D] = []
var _island_base: Array[float] = []
var _terrain: MeshInstance3D
var front: Node3D                 # the finer land people look at (vista_front.gd)
var global_y := 0.0               # for the workers
var _clouds: Array[ShaderMaterial] = []
var _task := -1
var _arrays: Array
var _sun_timer := 0.0
var _detail_tex: Texture2D
var _cloud_tex: Texture2D


func _ready() -> void:
	global_y = global_position.y
	_make_noise()
	_make_textures()
	_build_air()
	await Pace.rest("vista: air")
	var cached := _cache_path()
	if use_cache and ResourceLoader.exists(cached):
		# a few MB: read on a worker while a loading screen is up
		var got: Array = [null]
		await Pace.on_worker(func() -> void: got[0] = load(cached), "vista: terrain read")
		if not is_inside_tree():
			return
		var mesh := got[0] as MeshLibrary
		if mesh:
			_finish_terrain(mesh)
			return
	_task = PaceJobs.add_task(_build_terrain_arrays, false, "CliffVista terrain")


func _exit_tree() -> void:
	if _task != -1:
		PaceJobs.task_wait(_task)
		_task = -1


func _process(delta: float) -> void:
	if _task != -1 and PaceJobs.task_done(_task):
		PaceJobs.task_wait(_task)
		_task = -1
		var mesh := MeshLibrary.new()
		var flags := Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
		for k in _arrays.size():
			var am := ArrayMesh.new()
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _arrays[k], [], {}, flags)
			mesh.create_item(k)
			mesh.set_item_mesh(k, am)
		_arrays = []
		if use_cache:
			ResourceSaver.save(mesh, _cache_path())
		_finish_terrain(mesh)

	var cam := get_viewport().get_camera_3d()
	if cam and cam.far < camera_far:
		cam.far = camera_far

	# FSR 2 averages frames: give the clouds' grain a new place in each.
	if BigScreen.drawn(get_tree().root).scaling_3d_mode == Viewport.SCALING_3D_MODE_FSR2 or grain_moves:
		var g := fposmod(Engine.get_process_frames() * 0.618034, 1.0)
		for m in _clouds:
			m.set_shader_parameter("grain", g)

	_sun_timer -= delta
	if _sun_timer <= 0.0:
		_sun_timer = 1.0
		_sync_with_scene()

	var t := Time.get_ticks_msec() * 0.001
	for i in _islands.size():
		var isl := _islands[i]
		isl.position.y = _island_base[i] + sin(t * 0.15 + i * 1.7) * 7.0
		isl.rotation.y += delta * 0.004 * (1.0 if i % 2 == 0 else -1.0)


func is_built() -> bool:
	return _terrain != null


## Name of the region that lies in a given direction (degrees, 0 = straight
## out from the cliff, positive = to the right). Handy for HUD/lore later.
func region_at_bearing(bearing_deg: float) -> String:
	var best := 0
	var best_d := INF
	for i in 4:
		var d := absf(wrapf(bearing_deg - REGION_ANGLE[i], -180.0, 180.0))
		if d < best_d:
			best_d = d
			best = i
	return REGION_NAMES[best]


func _cache_path() -> String:
	return "user://vista_terrain_v%d_%d_%d_%d.res" % [TERRAIN_VERSION, world_seed, segments, int(radius)]


# --------------------------------------------------------------------------
# Noise and height field
# --------------------------------------------------------------------------

func _n(freq: float, octaves: int, fractal: FastNoiseLite.FractalType, offset: int) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = world_seed + offset
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = freq
	n.fractal_type = fractal
	n.fractal_octaves = octaves
	return n


func _make_noise() -> void:
	n_warp = _n(1.0 / 7000.0, 2, FastNoiseLite.FRACTAL_FBM, 1)
	n_ice = _n(1.0 / 2600.0, 5, FastNoiseLite.FRACTAL_RIDGED, 2)
	n_hills = _n(1.0 / 2300.0, 5, FastNoiseLite.FRACTAL_FBM, 3)
	n_magic = _n(1.0 / 1500.0, 2, FastNoiseLite.FRACTAL_FBM, 4)
	n_dry = _n(1.0 / 1900.0, 5, FastNoiseLite.FRACTAL_RIDGED, 5)
	n_river = _n(1.0 / 5200.0, 3, FastNoiseLite.FRACTAL_FBM, 6)
	n_lake = _n(1.0 / 3200.0, 2, FastNoiseLite.FRACTAL_FBM, 7)
	n_cliff = _n(1.0 / 80.0, 3, FastNoiseLite.FRACTAL_FBM, 8)
	n_butt = _n(1.0 / 420.0, 3, FastNoiseLite.FRACTAL_FBM, 9)
	n_rim = _n(1.0 / 6000.0, 2, FastNoiseLite.FRACTAL_FBM, 10)


## Metres outside the top of the mountain (below 0: on it), and how far along its rim that is. The top is the
## crescent of ReachShape: 340 m deep at the town, meeting the Wall at TIP, then back along under the Wall's corner.
## Past the town the rim is drawn in a little: ReachShape's own cliffs stand before it there.
const TIP := 2236.0
func _rim_z(ax: float) -> float:
	var u := clampf((ax - plateau_half_width) / (TIP - plateau_half_width), 0.0, 1.0)
	return -plateau_depth * pow(u, 1.9) - 55.0 * smoothstep(276.0, 420.0, ax) * (1.0 - smoothstep(0.6, 1.0, u)) \
		- 11.0 * smoothstep(2115.0, 2155.0, ax) * (1.0 - smoothstep(2216.0, TIP, ax))      # (the brink bites in to x 350 and at the ends: this must stay behind it)


func _rim(x: float, z: float) -> Vector2:
	var ax := absf(x)
	var at := minf(ax, TIP)
	var d := 0.0
	for k in 3:      # the nearest spot on the curve
		var s := (_rim_z(at + 1.0) - _rim_z(at - 1.0)) * 0.5
		var long := sqrt(1.0 + s * s)
		d = (z - _rim_z(at) - s * (ax - at)) / long
		at = clampf(ax + d * s / long, 0.0, TIP + 1.0)
	if at < TIP:
		return Vector2(d, at)
	if z > -plateau_depth:
		var off := Vector2(ax - TIP, z + plateau_depth)
		return Vector2(off.length(), TIP + off.angle_to(Vector2(0.3, 1.0)) * 700.0)
	return Vector2(ax - TIP - sqrt((-plateau_depth - z) * 90.0), TIP + 900.0 + minf(-plateau_depth - z, 6000.0))


## Samples height and surface data at local (x, z). Writes into `o`:
## [0] height, [1..4] ground rgba, [5..8] rock rgb + glow, [9] snow line,
## [10] rock bias, [11..14] region weights.
func _sample(x: float, z: float, o: Array) -> void:
	var dist := sqrt(x * x + z * z)
	var theta := rad_to_deg(atan2(-x, z)) + n_warp.get_noise_2d(x, z) * 32.0
	var w: Array[float] = [0.0, 0.0, 0.0, 0.0]
	var tot := 0.0
	for i in 4:
		var dd: float = wrapf(theta - REGION_ANGLE[i], -180.0, 180.0) / REGION_WIDTH
		w[i] = exp(-dd * dd)
		tot += w[i]
	for i in 4:
		w[i] /= tot

	var grow := lerpf(0.45, 1.0, smoothstep(2500.0, 10000.0, dist))
	var land := 0.0
	if w[Region.ICE] > 0.01:
		var r: float = n_ice.get_noise_2d(x, z) * 0.5 + 0.5
		land += w[Region.ICE] * (2300.0 * pow(r, 2.0) * grow + 60.0)
	if w[Region.VALLEY] > 0.01:
		var hn: float = n_hills.get_noise_2d(x, z) * 0.5 + 0.5
		# Rolling hills plus the odd lone small mountain.
		var lone: float = n_ice.get_noise_2d(x * 0.7 + 5000.0, z * 0.7) * 0.5 + 0.5
		land += w[Region.VALLEY] * ((1100.0 * pow(hn, 2.0) + 1300.0 * pow(maxf(lone - 0.45, 0.0) * 1.8, 2.0)) * grow + 20.0)
	if w[Region.MAGIC] > 0.01:
		var hm: float = n_hills.get_noise_2d(x + 9000.0, z - 4000.0) * 0.5 + 0.5
		var m: float = n_magic.get_noise_2d(x, z)
		var pin := pow(clampf(m * 1.5, 0.0, 1.0), 2.5) * 1300.0 * grow
		land += w[Region.MAGIC] * (480.0 * hm * grow + pin + 30.0)
	if w[Region.DRY] > 0.01:
		var r2: float = n_dry.get_noise_2d(x, z) * 0.5 + 0.5
		var hd := 1900.0 * pow(r2, 1.6) * grow
		var step := 180.0
		var f := hd / step
		hd = (floorf(f) + smoothstep(0.55, 1.0, f - floorf(f))) * step
		land += w[Region.DRY] * (hd + 40.0)

	# Rivers and lakes cut down below the water plane in the lowlands.
	var lowland := 1.0 - smoothstep(220.0, 620.0, land)
	var wet: float = w[Region.VALLEY] + w[Region.MAGIC] + w[Region.DRY] * 0.6 + w[Region.ICE] * 0.2
	var rv := absf(n_river.get_noise_2d(x, z))
	var channel := 1.0 - smoothstep(0.03, 0.08, rv)
	var lake := smoothstep(0.12, 0.26, n_lake.get_noise_2d(x, z)) * (w[Region.VALLEY] + w[Region.MAGIC])
	var carve := maxf(channel * wet, lake) * lowland * smoothstep(3000.0, 5000.0, dist)
	land = lerpf(land, water_level - FLOOR - 30.0, carve)
	var rim := smoothstep(15000.0, 23000.0, dist)
	var h_land := FLOOR + land + rim * (1100.0 + 700.0 * n_rim.get_noise_2d(x, z))

	# The mountain we stand on: near-vertical cliff then long falling flanks.
	# Under the town it drops well clear of everything dug into the ground there
	# (the Sunken Court is 3.1 m deep): tests/under_town_test.gd.
	var rim_at := _rim(x, z)
	var d := rim_at.x
	var massif := -2.0 - UNDER_TOWN * smoothstep(0.0, 20.0, -d)
	if d > 0.0:
		var nc: float = n_cliff.get_noise_2d(x, z)
		var run := 95.0 + 50.0 * nc
		var t := minf(d / run, 1.0)
		massif = -340.0 * pow(t, 0.55) + nc * 14.0 * t
		var d2 := maxf(d - run, 0.0)
		var bump := smoothstep(0.0, 500.0, d2) * (1.0 - smoothstep(2200.0, 5000.0, d2))
		# Ridges stretched along the fall line, like real buttresses.
		var arc := rim_at.y * 1.4 * signf(x)
		var butt: float = clampf(n_butt.get_noise_2d(arc, d * 0.25) * 0.5 + 0.5, 0.0, 1.0)
		massif += -2150.0 * (1.0 - exp(-d2 / 1300.0)) + bump * smoothstep(0.3, 0.8, butt) * 420.0
		# Keep sinking past the foot so the smooth blend only acts near it.
		massif -= smoothstep(3000.0, 7000.0, d2) * 1500.0

	var k := 300.0
	var hh := clampf(0.5 + 0.5 * (massif - h_land) / k, 0.0, 1.0)
	var height := lerpf(h_land, massif, hh) + k * hh * (1.0 - hh)
	var mw := clampf(0.5 + (massif - h_land) / 600.0, 0.0, 1.0)

	var gr := Color(0, 0, 0, 0)
	var rk := Color(0, 0, 0, 0)
	var snow := 0.0
	var bias := 0.0
	for i in 4:
		var c: Color = GROUND[i]
		gr += Color(c.r, c.g, c.b, FOREST[i]) * w[i]
		var rc: Color = ROCK[i]
		rk += Color(rc.r, rc.g, rc.b, GLOW[i]) * w[i]
		snow += SNOW_LINE[i] * w[i]
		bias += ROCK_BIAS[i] * w[i]
	gr = gr.lerp(Color(MASSIF_GROUND.r, MASSIF_GROUND.g, MASSIF_GROUND.b, 0.3), mw)
	rk = rk.lerp(Color(MASSIF_ROCK.r, MASSIF_ROCK.g, MASSIF_ROCK.b, 0.0), mw)
	snow = lerpf(snow, 1000.0, mw)
	snow += rim * 700.0 * (1.0 - w[Region.ICE])
	bias = lerpf(bias, 0.05, mw)

	o[0] = height
	o[1] = gr.r; o[2] = gr.g; o[3] = gr.b; o[4] = gr.a
	o[5] = rk.r; o[6] = rk.g; o[7] = rk.b; o[8] = rk.a
	o[9] = snow
	o[10] = bias
	o[11] = w[0]; o[12] = w[1]; o[13] = w[2]; o[14] = w[3]


func height_at(x: float, z: float) -> float:
	var o := []
	o.resize(15)
	_sample(x, z, o)
	return o[0]


# --------------------------------------------------------------------------
# Terrain mesh (polar grid: dense near the cliff, sparse at the horizon)
# --------------------------------------------------------------------------

func _build_terrain_arrays() -> void:
	var r0 := 2.0
	var ratio := 1.0 + TAU / segments
	var rings := int(ceil(log(radius / r0) / log(ratio))) + 1
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_FLOAT)
	var o := []
	o.resize(15)
	for i in rings:
		var r := r0 * pow(ratio, i)
		r = minf(r, radius)
		for j in segments:
			var a := TAU * j / segments
			var x := sin(a) * r
			var z := cos(a) * r
			_sample(x, z, o)
			st.set_color(Color(o[1], o[2], o[3], o[4]))
			st.set_custom(0, Color(o[5], o[6], o[7], o[8]))
			st.set_uv2(Vector2(o[9], o[10]))
			st.add_vertex(Vector3(x, o[0], z))
	for i in rings - 1:
		for j in segments:
			var j2 := (j + 1) % segments
			var a := i * segments + j
			var b := i * segments + j2
			var c := (i + 1) * segments + j
			var d := (i + 1) * segments + j2
			var r1 := minf(r0 * pow(ratio, i + 1), radius)
			var mid := TAU * (j + 0.5) / segments
			if absf(sin(mid)) * r1 < plateau_half_width - 20.0 and cos(mid) * r1 < -15.0 and cos(mid) * r1 > 20.0 - plateau_depth:
				continue      # inside the rock the town stands on
			st.add_index(a); st.add_index(b); st.add_index(c)
			st.add_index(b); st.add_index(d); st.add_index(c)
	st.generate_normals()
	_arrays = _in_parts(st.commit_to_arrays())


## The land in the pieces of PART: what VistaFront's finer land will cover is a piece of its own that goes then, and
## what lies behind the cliff is not looked at by someone looking out. In one piece all of it was drawn whichever
## way one looked, and the covered half was drawn to be thrown away dot by dot (1 ms on Noah's card).
enum Part { NEAR, LEFT, RIGHT, SEAM, COVERED }

func _in_parts(whole: Array) -> Array:
	var v: PackedVector3Array = whole[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = whole[Mesh.ARRAY_INDEX]
	var lists: Array = []
	for k in Part.size():
		lists.append(PackedInt32Array())
	for t in range(0, idx.size(), 3):
		var inside := 0
		var mid := Vector3.ZERO
		for c in 3:
			var q := v[idx[t + c]]
			mid += q / 3.0
			inside += int(Vector2(q.x, q.z).length() > Front.CUT.x and absf(rad_to_deg(atan2(q.x, q.z))) < Front.CUT.y)
		var part := Part.COVERED if inside == 3 else Part.SEAM if inside > 0 \
			else Part.NEAR if Vector2(mid.x, mid.z).length() < Front.CUT.x else Part.LEFT if mid.x < 0.0 else Part.RIGHT
		for c in 3:
			lists[part].append(idx[t + c])
	return lists.map(func(l: PackedInt32Array) -> Array: return _only(whole, l))


## The corners `idx` speaks of, and no others.
static func _only(whole: Array, idx: PackedInt32Array) -> Array:
	var place := {}
	var old := PackedInt32Array()
	var new_idx := PackedInt32Array()
	new_idx.resize(idx.size())
	for i in idx.size():
		if not place.has(idx[i]):
			place[idx[i]] = old.size()
			old.append(idx[i])
		new_idx[i] = place[idx[i]]
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	var n := (whole[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	for k in Mesh.ARRAY_MAX:
		if whole[k] == null or k == Mesh.ARRAY_INDEX:
			continue
		var per: int = whole[k].size() / n      # (own data and tangents: four numbers a corner)
		var some: Variant = whole[k].duplicate()
		some.resize(old.size() * per)
		for i in old.size():
			for c in per:
				some[i * per + c] = whole[k][old[i] * per + c]
		out[k] = some
	out[Mesh.ARRAY_INDEX] = new_idx
	return out


func _finish_terrain(mesh: MeshLibrary) -> void:
	var look := _material(TERRAIN_SHADER, _terrain_params())
	for k in Part.size():
		var mi := MeshInstance3D.new()
		mi.name = "Terrain" if k == Part.NEAR else "Terrain" + String(Part.keys()[k]).capitalize()
		mi.mesh = mesh.get_item_mesh(k)
		mi.material_override = look
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		if k == Part.NEAR:
			_terrain = mi
	await Pace.rest("vista: terrain")
	_build_crystals()
	await Pace.rest("vista: crystals")
	await _build_islands()
	await Pace.rest("vista: islands")
	_build_birds()
	await Pace.rest("vista: birds")
	if not is_inside_tree():
		return
	if fine:
		front = Front.new()
		front.name = "Front"
		add_child(front)
		front.start(self, _terrain.material_override.duplicate(), _detail_tex)
		_materials.append(front.material)
	_sync_with_scene()
	built.emit()


## VistaFront covers the land beyond `at` (metres, degrees) now.
func cut_front(at: Vector2) -> void:
	get_node("TerrainCovered").visible = false
	var m := _terrain.material_override.duplicate() as ShaderMaterial
	m.shader = CUT_SHADER
	m.set_shader_parameter("cut_origin", Vector2(global_position.x, global_position.z))
	m.set_shader_parameter("cut", at)
	_materials.append(m)
	(get_node("TerrainSeam") as MeshInstance3D).material_override = m


## Someone looks through a spyglass: trees, far sights and finer clouds, and
## slightly clearer air. All of it goes again afterwards, so it costs nothing.
func set_lens(on: bool) -> void:
	if front:
		front.open(on)
	for i in _clouds.size():
		_clouds[i].set_shader_parameter("steps", (72 if on else 16) if i == 0 else (16 if on else 5))
	_lens_air = 0.75 if on else 1.0
	_sync_with_scene()


var _lens_air := 1.0
var grain_moves := false          # tests


# --------------------------------------------------------------------------
# Air: haze-matched cloud layers and water
# --------------------------------------------------------------------------

func _make_textures() -> void:
	_detail_tex = _noise_tex(world_seed + 20, 0.012, 5)
	_cloud_tex = _noise_tex(world_seed + 21, 0.007, 5)


static var _noise_kept := {}       # made once: 80 ms each


## Makes the vista's noise ahead of time (the loading screen asks for it on a worker).
static func warm() -> void:
	_noise_tex(7177 + 20, 0.012, 5)
	_noise_tex(7177 + 21, 0.007, 5)


static func _noise_tex(s: int, freq: float, octaves: int) -> Texture2D:
	var key := Vector3(s, freq, octaves)
	if _noise_kept.has(key):
		return _noise_kept[key]
	var n := FastNoiseLite.new()
	n.seed = s
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = freq
	n.fractal_octaves = octaves
	var img := n.get_seamless_image(512, 512)
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_noise_kept[key] = tex
	return tex


func _material(shader: Shader, params := {}) -> ShaderMaterial:
	if not fine:
		var plain := shader.resource_path.replace("/materials/", "/materials/plain/")
		if ResourceLoader.exists(plain):
			shader = load(plain)
	var m := ShaderMaterial.new()
	m.shader = shader
	m.set_shader_parameter("cloud_noise", _cloud_tex)
	for k in params:
		m.set_shader_parameter(k, params[k])
	_materials.append(m)
	return m


## Toon lighting tuned for land seen from kilometres away: wide soft
## terminator, no rim (a rim on a whole mountain range reads as a glitch).
func _terrain_params() -> Dictionary:
	return {"ground_tex": load("res://art/textures/terrain/terrain_albedo_height.webp"), "ground_nrm": load("res://art/textures/terrain/terrain_normal_rough.webp"),
		"detail_noise": _detail_tex, "band_softness": 0.22, "band_offset": 0.15,
		"half_tone": 0.55, "rim_strength": 0.0, "band_jitter": 0.15}


func _big_plane(node_name: String, y: float, size: float, mat: Material, subdiv := 0) -> MeshInstance3D:
	var pm := PlaneMesh.new()
	pm.size = Vector2(size, size)
	pm.subdivide_width = subdiv
	pm.subdivide_depth = subdiv
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = pm
	mi.material_override = mat
	mi.position = Vector3(0, y, 0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _build_air() -> void:
	_big_plane("Water", water_level, radius * 2.0,
		_material(WATER_SHADER, {"detail_noise": _detail_tex}))
	if not fine:
		_big_plane("CloudSea", cloud_height, radius * 2.4,
			_material(CLOUD_SHADER, {"layer_coverage": cloud_coverage, "layer_scale": 9000.0, "opacity": 0.95}))
		_big_plane("ValleyMist", mist_height, radius * 2.0,
			_material(CLOUD_SHADER, {"layer_coverage": 0.32, "layer_scale": 3500.0, "opacity": 0.55,
				"shade_color": Color(0.7, 0.76, 0.86)}))
		return
	for l: Array in [["CloudSea", cloud_height, 420.0, radius * 2.4, {"layer_coverage": cloud_coverage, "layer_scale": 9000.0, "opacity": 0.97, "steps": 14}],
			["ValleyMist", mist_height, 130.0, radius * 2.0, {"layer_coverage": 0.32, "layer_scale": 3500.0, "opacity": 0.55, "steps": 5,
				"shade_color": Color(0.7, 0.76, 0.86)}]]:
		var m := _material(CLOUD_SHADER, l[4])
		m.set_shader_parameter("layer_height", global_y + float(l[1]))
		m.set_shader_parameter("thickness", l[2])
		m.set_shader_parameter("billow_noise", preload("res://scenes/wall/materials/storm_noise.res"))
		_clouds.append(m)
		_big_plane(l[0], float(l[1]) + float(l[2]), l[3], m)


## Pulls haze colour and sun direction from the scene so the vista follows
## whatever sky/lighting the art pass sets up.
var _seen_env: WorldEnvironment
var _seen_suns: Array = []
var _rescans := 4


func _sync_with_scene() -> void:
	var haze := haze_color
	var sun := Vector3(0.35, 0.7, 0.6)
	var sun_light := Vector3.ONE
	# Only what lights this very world. While a scene is being changed there is no current one, and the first found
	# in the whole tree were the bag's own (inventory_tab.gd): kept, they left the land white all night.
	var root := get_tree().current_scene if get_tree().current_scene else get_tree().root
	var here := get_world_3d()
	# Searching the whole scene (20k nodes in town) took ~25 ms: a hitch every
	# second. The environment and suns are found in the first few seconds
	# (while the scene finishes building) and then kept.
	_rescans -= 1
	if _rescans >= 0 or _seen_env == null or not is_instance_valid(_seen_env) or _seen_suns.any(func(l): return not is_instance_valid(l)):
		var envs := root.find_children("*", "WorldEnvironment", true, false)
		envs = envs.filter(func(e: Node) -> bool: return e.get_viewport().find_world_3d() == here)
		_seen_env = envs[0] if envs.size() > 0 else null
		_seen_suns = root.find_children("*", "DirectionalLight3D", true, false).filter(func(l: Node) -> bool: return (l as Node3D).get_world_3d() == here)
	if match_sky_haze:
		if _seen_env:
			var env: Environment = _seen_env.environment
			if env and env.sky:
				var horizon := haze
				var sm := env.sky.sky_material
				if sm is ProceduralSkyMaterial:
					horizon = (sm as ProceduralSkyMaterial).sky_horizon_color
				elif sm is ShaderMaterial and (sm as ShaderMaterial).get_shader_parameter("horizon_color") is Color:
					horizon = (sm as ShaderMaterial).get_shader_parameter("horizon_color")
				# Lean toward the fog tint so distance goes blue (style guide rule 6).
				var tint := env.fog_light_color if env.fog_enabled else Color(0.62, 0.74, 0.92)
				haze = horizon.lerp(tint, 0.4)
	for l in _seen_suns:
		if l.visible:
			sun = (l as DirectionalLight3D).global_transform.basis.z.normalized()
			var c: Color = l.light_color.srgb_to_linear() * (l.light_energy / 1.25)
			# The moon only brushes it: the same light as on the grass beside you turned the clouds white against a black sky.
			sun_light = Vector3(c.r, c.g, c.b) * smoothstep(-0.02, 0.12, sun.y) * lerpf(1.0, 0.30, WorldTime.night_amount())
			break
	# The sky's share, against what it is at noon.
	var hz := haze.srgb_to_linear()
	var sky_light := Vector3(hz.r, hz.g, hz.b) / 0.55
	var gy := global_position.y
	for m in _materials:
		m.set_shader_parameter("haze_color", haze)
		m.set_shader_parameter("haze_density", haze_density * _lens_air)
		m.set_shader_parameter("sun_dir", sun)
		m.set_shader_parameter("sun_light", sun_light * 0.95)
		m.set_shader_parameter("sky_light", sky_light * 0.55)
		m.set_shader_parameter("cloud_height", gy + cloud_height)
		m.set_shader_parameter("cloud_coverage", cloud_coverage)


# --------------------------------------------------------------------------
# Landmarks: crystal spires, floating islands, birds
# --------------------------------------------------------------------------

func _build_crystals() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = world_seed + 100
	var o := []
	o.resize(15)
	var xforms: Array[Transform3D] = []
	# One great spire cluster as the land's centrepiece, then scattered ones.
	var spots: Array[Vector3] = []
	var hero_a := deg_to_rad(REGION_ANGLE[Region.MAGIC] - 4.0)
	spots.append(Vector3(-sin(hero_a) * 11500.0, 4.0, cos(hero_a) * 11500.0))
	var tries := 0
	while spots.size() < crystal_clusters + 1 and tries < 600:
		tries += 1
		var a := deg_to_rad(REGION_ANGLE[Region.MAGIC] + rng.randf_range(-30.0, 30.0))
		var r := rng.randf_range(4500.0, 16000.0)
		var x := -sin(a) * r
		var z := cos(a) * r
		_sample(x, z, o)
		if o[13] > 0.5 and o[0] > water_level + 15.0:
			spots.append(Vector3(x, rng.randf_range(0.6, 1.6), z))
	for s in spots:
		var count := rng.randi_range(4, 8) if s.y < 3.0 else 14
		for k in count:
			var spread := 140.0 * s.y
			var x := s.x + rng.randf_range(-spread, spread)
			var z := s.z + rng.randf_range(-spread, spread)
			_sample(x, z, o)
			var hgt := rng.randf_range(90.0, 320.0) * s.y
			if k == 0 and s.y > 3.0:
				hgt = 1500.0
			var rad := hgt * rng.randf_range(0.1, 0.16)
			var b := Basis().rotated(Vector3.RIGHT, rng.randf_range(-0.25, 0.25))
			b = b.rotated(Vector3.FORWARD, rng.randf_range(-0.25, 0.25))
			b = b.rotated(Vector3.UP, rng.randf() * TAU)
			b = b * Basis.from_scale(Vector3(rad, hgt, rad))
			xforms.append(Transform3D(b, Vector3(x, o[0] + hgt * 0.4, z)))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _crystal_mesh()
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	_crystals = mm
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Crystals"
	mmi.multimesh = mm
	mmi.material_override = _material(CRYSTAL_SHADER)
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


var _crystals: MultiMesh


## A quartz point, one unit high: six uneven sides that taper a little, then
## break to a tip that sits off the middle. UV.x = round the sides, UV.y = down.
func _crystal_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var turn := [0.0, 0.85, 2.15, 2.95, 4.35, 5.2]
	var wide := [1.0, 0.86, 1.08, 0.8, 1.05, 0.92]
	var shoulder := [0.20, 0.31, 0.12, 0.26, 0.34, 0.16]      # where each edge breaks to the tip
	var at := func(j: int, ring: int) -> Vector3:
		var k := j % 6
		if ring == 2:
			return Vector3(0.16, 0.5, -0.1)
		var r: float = wide[k] * (1.0 if ring == 0 else 0.62)
		return Vector3(cos(turn[k]) * r, -0.5 if ring == 0 else float(shoulder[k]), sin(turn[k]) * r)
	for j in 6:
		for q: Array in [[0, 0], [0, 1], [1, 0], [1, 0], [0, 1], [1, 1], [0, 1], [0, 2], [1, 1]]:
			var v: Vector3 = at.call(j + q[0], q[1])
			st.set_uv(Vector2((j + (0.5 if q[1] == 2 else float(q[0]))) / 6.0, 0.5 - v.y))
			st.add_vertex(v)
	return st.commit()


## VistaFront's land has other slopes than the coarse one the crystals were set
## on: some hung in the air with their feet cut off flat.
func seat_crystals() -> void:
	for i in _crystals.instance_count:
		var t := _crystals.get_instance_transform(i)
		var low := INF
		var r := t.basis.x.length() * 0.7
		for o: Vector2 in [Vector2.ZERO, Vector2(r, 0), Vector2(-r, 0), Vector2(0, r), Vector2(0, -r)]:
			low = minf(low, front.ground(t.origin.x + o.x, t.origin.z + o.y))
		t.origin.y = low + t.basis.y.length() * 0.42
		_crystals.set_instance_transform(i, t)


func _build_islands() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = world_seed + 200
	var holder := Node3D.new()
	holder.name = "FloatingIslands"
	add_child(holder)
	var falls_mat := _material(FALLS_SHADER, {"detail_noise": _detail_tex})
	var island_mat := _material(TERRAIN_SHADER, _terrain_params())
	var o := []
	o.resize(15)
	for i in island_count:
		var a := deg_to_rad(rng.randf_range(-75.0, 75.0))
		var r := rng.randf_range(1400.0, 6500.0)
		var size := rng.randf_range(90.0, 260.0) * lerpf(0.8, 1.6, (r - 1400.0) / 5100.0)
		var pos := Vector3(-sin(a) * r, rng.randf_range(-1700.0, -600.0), cos(a) * r)
		_sample(pos.x, pos.z, o)
		pos.y = maxf(pos.y, o[0] + size * 3.0)
		var bearing := rad_to_deg(a)
		var reg := Region.VALLEY
		if bearing < -55.0:
			reg = Region.ICE
		elif bearing > 45.0:
			reg = Region.DRY
		elif bearing > 0.0:
			reg = Region.MAGIC
		var isl := MeshInstance3D.new()
		isl.name = "Island%d" % i
		isl.mesh = _island_mesh(size, rng, reg)
		await Pace.rest("vista: island")
		if not is_inside_tree():
			return
		isl.material_override = island_mat
		isl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		isl.position = pos
		holder.add_child(isl)
		if reg != Region.DRY:
			_island_trees(isl, size, reg, rng.randi())
		_islands.append(isl)
		_island_base.append(pos.y)
		if reg != Region.DRY and rng.randf() < 0.75:
			var fall_h := size * rng.randf_range(2.2, 3.8)
			var q := QuadMesh.new()
			q.size = Vector2(size * 0.16, fall_h)
			var fall := MeshInstance3D.new()
			fall.name = "Waterfall"
			fall.mesh = q
			fall.material_override = falls_mat
			fall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			# On the rim facing the cliff, so the player sees it.
			var to_cliff := Vector3(-pos.x, 0, -pos.z).normalized()
			var side := to_cliff.rotated(Vector3.UP, rng.randf_range(-0.6, 0.6))
			fall.position = side * size * 0.8 + Vector3(0, -fall_h * 0.5 + size * 0.05, 0)
			isl.add_child(fall)
			fall.look_at(fall.global_position + Vector3(-pos.x, 0, -pos.z), Vector3.UP, true)


## Hills on an island's top, in island sizes: a crag or two, hollows between, and
## a torn lip, so it does not lie in the sky like a coin. f: 0 middle .. 1 rim.
func _island_hill(n: FastNoiseLite, x: float, z: float, f: float) -> float:
	var h := n.get_noise_2d(x * 1.5 + 40.0, z * 1.5)
	var crag := smoothstep(0.02, 0.42, n.get_noise_2d(x * 0.9 - 70.0, z * 0.9 + 15.0))
	return (h * 0.16 + crag * (0.30 + 0.25 * n.get_noise_2d(x * 4.0, z * 4.0))) * (1.0 - f * f * f) \
		- 0.07 * smoothstep(0.8, 1.0, f) * (1.0 + 1.6 * n.get_noise_2d(x * 3.0, z * 3.0))


## A wood on it: clumps with clearings, one draw.
func _island_trees(isl: MeshInstance3D, size: float, reg: int, tree_seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = tree_seed
	var arr: Array = isl.mesh.surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var nr: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var spots: Array[Vector3] = []
	for k in 900:
		if spots.size() >= 70:
			break
		var i := rng.randi_range(3, 20) * 96 + rng.randi_range(0, 95)
		if nr[i].y < 0.8 or _detail_wood(v[i], size) < 0.5:
			continue
		spots.append(v[i] + Vector3(rng.randf_range(-3, 3), 0, rng.randf_range(-3, 3)))
	if spots.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = Front.conifer() if reg == Region.ICE else Front.round_tree()
	mm.instance_count = spots.size()
	for i in spots.size():
		var tall := rng.randf_range(11.0, 21.0) * (1.3 if reg == Region.ICE else 1.0)
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(tall, tall, tall) * Vector3(rng.randf_range(0.9, 1.2), 1.0, 1.0)), spots[i] - Vector3(0, tall * 0.06, 0)))
		var c := Color(0.13, 0.25, 0.15) if reg == Region.ICE else Color(0.20, 0.33, 0.12).lerp(Color(0.38, 0.38, 0.13), rng.randf() * rng.randf())
		if reg == Region.MAGIC:
			c = c.lerp(Color(0.12, 0.38, 0.35), 0.7)
		mm.set_instance_custom_data(i, c * rng.randf_range(0.8, 1.2))
	if _island_leaf == null:
		_island_leaf = _material(Front.TREE_SHADER, Front.TREE_LOOK)
	var mi := MultiMeshInstance3D.new()
	mi.name = "Trees"
	mi.multimesh = mm
	mi.material_override = _island_leaf
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	isl.add_child(mi)


var _island_leaf: ShaderMaterial


func _detail_wood(p: Vector3, size: float) -> float:
	return 0.5 + 1.6 * n_hills.get_noise_2d(p.x / size * 1900.0 + size * 37.0, p.z / size * 1900.0)


func _island_mesh(size: float, rng: RandomNumberGenerator, reg: int) -> ArrayMesh:
	var n := FastNoiseLite.new()
	n.seed = rng.randi()
	n.frequency = 1.6
	n.fractal_octaves = 3
	var ang := 96
	var top_rings := 22
	var under_rings := 30
	var depth := size * rng.randf_range(0.9, 1.4)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_FLOAT)
	var gc: Color = GROUND[reg]
	var rc: Color = ROCK[reg]
	# Dried and darkened a little: seen from above in full sun the bare region colour was a neon disc.
	var ground := Color(gc.r, gc.g, gc.b, 0.0).lerp(Color(0.34, 0.36, 0.22, 0.0), 0.0 if reg == Region.ICE else 0.6 if reg == Region.DRY else 0.45)
	if reg == Region.DRY:
		rc = rc.lerp(Color(0.45, 0.34, 0.28), 0.6)
	var rock := Color(rc.r, rc.g, rc.b, GLOW[reg])
	var snowline := -3000.0 if reg == Region.ICE else 900.0
	# Ring 0 is the centre point (top); rings run out to the rim, then down to the tip.
	var rows: Array = []
	var rim := PackedFloat32Array()
	for j in ang:
		var a := TAU * j / ang
		rim.append(size * (0.78 + 0.32 * (n.get_noise_2d(cos(a) * 2.0, sin(a) * 2.0) * 0.5 + 0.5)))
	for k in range(top_rings + 1):
		var f := float(k) / top_rings
		rows.append([f, size * 0.12 * (1.0 - f * f), 0])
	for k in range(1, under_rings + 1):
		var f := float(k) / under_rings
		rows.append([pow(1.0 - f, 1.25), -depth * f, 1])
	var idx := 0
	for row in rows:
		for j in ang:
			var a := TAU * j / ang
			var rr: float = rim[j] * row[0]
			var y: float = row[1]
			if row[2] == 1:
				var side := Vector3(cos(a) * 2.2, y / size * 2.0, sin(a) * 2.2)
				y += n.get_noise_3dv(side) * size * 0.18
				rr *= 1.0 + 0.45 * n.get_noise_3dv(side * 1.7) - 0.22 * absf(n.get_noise_3dv(side * 4.3))
			else:
				y += _island_hill(n, cos(a) * rr / size, sin(a) * rr / size, row[0]) * size * (0.4 if reg == Region.DRY else 1.0)      # the dry ones are flat-topped mesas
			st.set_color(ground)
			st.set_custom(0, rock)
			st.set_uv2(Vector2(snowline, 0.0))
			st.add_vertex(Vector3(cos(a) * rr, y, sin(a) * rr))
			idx += 1
	for i in rows.size() - 1:
		for j in ang:
			var j2 := (j + 1) % ang
			var a := i * ang + j
			var b := i * ang + j2
			var c := (i + 1) * ang + j
			var d := (i + 1) * ang + j2
			st.add_index(a); st.add_index(c); st.add_index(b)
			st.add_index(b); st.add_index(c); st.add_index(d)
	st.generate_normals()
	var arr := st.commit_to_arrays()
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], Front.lods(arr), Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return m


func _build_birds() -> void:
	var bird := ArrayMesh.new()
	# Head to +Z: a rounded body, wings swept back with fingered tips, a fanned tail.
	var v := PackedVector3Array()
	var body := [[1.25, 0.02], [1.05, 0.13], [0.8, 0.12], [0.45, 0.24], [0.0, 0.26], [-0.5, 0.15], [-0.8, 0.07]]
	for i in body.size() - 1:
		for k in 6:
			var a := TAU * k / 6.0
			var b := TAU * (k + 1) / 6.0
			var p := func(e: Array, q: float) -> Vector3: return Vector3(cos(q) * e[1], sin(q) * e[1] * 0.85, e[0])
			v.append_array([p.call(body[i], a), p.call(body[i], b), p.call(body[i + 1], a), p.call(body[i], b), p.call(body[i + 1], b), p.call(body[i + 1], a)])
	for s: float in [-1.0, 1.0]:
		var lead := [Vector3(0.1, 0.05, 0.5), Vector3(s * 0.9, 0.08, 0.72), Vector3(s * 1.7, 0.05, 0.45), Vector3(s * 2.3, 0.0, 0.05)]
		var trail := [Vector3(0.1, 0.03, -0.35), Vector3(s * 0.8, 0.03, -0.25), Vector3(s * 1.5, 0.0, -0.3), Vector3(s * 2.1, 0.0, -0.35)]
		for i in 3:
			v.append_array([lead[i], lead[i + 1], trail[i], lead[i + 1], trail[i + 1], trail[i]])
		for f in 4:
			var root: Vector3 = lead[3].lerp(trail[3], f / 4.0)
			v.append_array([root, root + Vector3(s * (0.62 - f * 0.1), 0.05, -0.28 - f * 0.12), lead[3].lerp(trail[3], (f + 0.8) / 4.0)])
	for f in 3:
		v.append_array([Vector3(0, 0, -0.65), Vector3((f - 1.5) * 0.24, 0, -1.35), Vector3((f - 0.5) * 0.24, 0, -1.35)])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	bird.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var rng := RandomNumberGenerator.new()
	rng.seed = world_seed + 300
	var per := 9
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = bird
	mm.instance_count = bird_flocks * per
	for f in bird_flocks:
		var a := deg_to_rad(rng.randf_range(-60.0, 60.0))
		var r := rng.randf_range(350.0, 1400.0) * (1.0 + f * 0.6)
		var centre := Vector3(-sin(a) * r, rng.randf_range(-1300.0, -350.0), cos(a) * r)
		var dir := 1.0 if rng.randf() < 0.5 else -1.0
		for b in per:
			var i := f * per + b
			mm.set_instance_transform(i, Transform3D(Basis(), centre))
			var rad := rng.randf_range(90.0, 260.0)
			mm.set_instance_custom_data(i, Color(rad, dir * 14.0 / rad, rng.randf() * TAU, rng.randf_range(-40.0, 40.0)))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Birds"
	mmi.multimesh = mm
	mmi.material_override = _material(BIRD_SHADER)
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Birds move in the shader, so give culling a generous box.
	mmi.custom_aabb = AABB(Vector3(-6000, -2000, -2000), Vector3(12000, 2500, 8000))
	add_child(mmi)
