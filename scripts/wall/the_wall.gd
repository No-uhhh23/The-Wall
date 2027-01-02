@tool
class_name TheWall
extends Node3D
const PaceJobs := preload("res://scripts/ui/loading/load_pace.gd")   # jobs that say themselves when done
## The Wall: the great natural rock jut between the outpost and the land
## beyond. It should be the most frightening thing anyone can see.
##
## What is here (all built in code, nothing saved in a scene):
##   - The face: ~1.15 km of black, wet rock, leaning out over the forest as it
##     rises, fluted with columns and crevices, torn by claw gouges of
##     something enormous (WallShape decides the shape).
##   Nothing is nailed to the face: Noah had the spikes, bodies, cages, bones and red
##   streaks taken off (Dec 19), they read as clutter from the town.
##   - A storm that never leaves the crest (lightning, thunder), carrion birds,
##     rockfall, the shafts breathing mist like throats, and the wind.
##
## Local frame: x along the Wall, y up, the face looks toward +Z, z = 0 is the
## face at the foot. OutpostBuilder places this node at (0, 0, WALL_Z).
## The shafts themselves (tunnel blocks, frames, triggers) stay in
## OutpostBuilder; this node leaves holes in the face where they are.

signal built

@export var wall_seed: int = 7
@export var height: float = 1150.0
@export var overhang: float = 135.0
@export var shaft_xs: PackedFloat32Array = PackedFloat32Array()
@export var shaft_width: float = 8.0
@export var shaft_height: float = 12.0
## The great fissure into the cavern (WallCavern); NAN = none.
@export var fissure_x: float = NAN
@export var fissure_hw0: float = 11.0
@export var fissure_top: float = 95.0
## Width: the face is flat out to +-flat_half, then bends away, ending at
## +-half_extent. near_step is the mesh column spacing on the flat part.
@export var flat_half: float = 330.0
@export var half_extent: float = 1250.0
@export var near_step: float = 2.6
@export var corner: float = 1500.0      # WallShape.corner
## The Wall of the outpost: from one end of the mountain to the other. Its middle (out to WING) is built here,
## the wings are read from scripts/wall/wings/ (tools/wall/bake_wings.gd).
@export var winged: bool = false
const WING := 648.0
const WINGS := "res://scripts/wall/wings/"
const END := 2236.0          # where it turns the corner of the mountain (ReachShape.TIP)


## The outpost's own Wall: the game and every tool that bakes from it ask here.
static func outpost_shape(s: WallShape) -> void:
	s.flat_half = END
	s.half_extent = END + 330.0
	s.corner = 90.0
	s.fine_half = 330.0
## How far below the node the face reaches (uneven ground) and how high the
## collision goes.
@export var base_depth: float = 25.0
@export var collide_top: float = 90.0
@export var rockfall: bool = true
## True when OutpostBuilder puts a carved ShaftGate in every mouth: the Wall
## adds nothing of its own around the mouths.
@export var carved_gates: bool = false
## Storm, birds, rockfall and sound. Off = just the rock and the props.
@export var alive: bool = true
@export var ambience: bool = true
## Fades into the scene's own fog like the hills around it. Off = the Wall's
## own darker, colder haze (the outpost's fog would bleach the face).
@export var scene_fog: bool = false
## Great broken crags instead of fluting: for the side seen from far off.
@export var crags: bool = false
## Broken rock, buttresses and fallen blocks before the plain face, up to 130 m (the outpost's own Wall only:
## carved for its shape and its fissure).
@export var carved_foot: bool = false
@export var rebuild_in_editor: bool = false:
	set(v):
		if v and is_inside_tree():
			build()

const MAT_ROCK := preload("res://scenes/wall/materials/wall_stone.gdshader")
const FOOT := "res://scripts/wall/foot/"      # made by tools/wall/carve_foot.py
const SH_CROW := preload("res://scenes/wall/materials/wall_crow.gdshader")
const SH_PUFF := preload("res://scenes/wall/materials/wall_puff.gdshader")
const P := preload("res://scripts/wall/wall_props.gd")
const Pace := preload("res://scripts/ui/loading/load_pace.gd")

var shape: WallShape
var _rng := RandomNumberGenerator.new()
var _task := -1
var _result: Dictionary
var _face_pending := false   # face finished while out of the tree: add it on return
## Collision strips not yet added: [x centre (local), faces]. Added one per
## frame, nearest the camera first, only within COLLIDE_RANGE of it.
var _strips_pending: Array = []
var _collision_body: StaticBody3D
var _strip_check := 0.0
## The wings' broken rock: [file, x, seen from, node, mesh]. Read on a thread as the player comes near, let go again far away.
var _wing_parts: Array = []
var _wing_check := 0.0
const LOW_SEEN := 700.0
const HIGH_SEEN := 1700.0
const COLLIDE_RANGE := 260.0
const STRIP_PIECE := 2700      # corners of a strip made solid in one frame (three to a triangle)
var _built := false
var _breathers: Array = []   # [GPUParticles3D, phase]
var _rock_mat: ShaderMaterial
var _shard_mat: ShaderMaterial      # the splinters of the great maw: flat split stone
var _stone_mat: ShaderMaterial   # same rock, for loose pieces (falling rocks)
var _storm: Node3D
var _rockfall_timer := 8.0
var _falling: Array = []     # {node, vel, spin}
var _sync_timer := 0.0
var _mist_mat: ShaderMaterial
var _bank_mat: ShaderMaterial
var _sun: DirectionalLight3D
## Every rock_material() in use (the side ridges, the Wallwood): they follow the sun too.
static var _kin: Array = []
const DAY_HAZE := Color(0.36, 0.38, 0.47)


func _ready() -> void:
	build()


func is_built() -> bool:
	return _built


func build() -> void:
	_join_task()   # a rebuild must not race the previous face build
	_face_pending = false
	_strips_pending.clear()
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_breathers.clear()
	_falling.clear()
	_built = false
	_rng.seed = wall_seed * 31 + 5
	shape = WallShape.new(wall_seed)
	shape.height = height
	shape.overhang = overhang
	shape.shaft_xs = shaft_xs
	shape.shaft_width = shaft_width
	shape.shaft_height = shaft_height
	shape.fissure_x = fissure_x
	shape.fissure_hw0 = fissure_hw0
	shape.fissure_top = fissure_top
	shape.flat_half = flat_half
	shape.half_extent = half_extent
	shape.near_step = near_step
	shape.corner = corner
	if winged:
		outpost_shape(shape)
		shape.build_from = -WING
		shape.build_to = WING
	shape.crags = crags
	shape.base_depth = base_depth
	shape.plan()
	shape.carved = carved_foot
	if carved_foot:
		shape.eye_at = great_eye_place()
	_rock_mat = rock_material(Color.WHITE, height)
	if crags:
		# Seen across kilometres and by a raking sun: the same rock as in town, in greater slabs.
		_rock_mat.set_shader_parameter("base_color", Color(0.82, 0.81, 0.84))
		_rock_mat.set_shader_parameter("iron", 0.3)
		_rock_mat.set_shader_parameter("bump_strength", 2.0)
		_rock_mat.set_shader_parameter("far_tile", 520.0)
		_rock_mat.set_shader_parameter("streak_strength", 0.12)
		_rock_mat.set_shader_parameter("macro_variation", 0.5)
		_rock_mat.set_shader_parameter("rim_strength", 0.0)
		_rock_mat.set_shader_parameter("ledge_growth", 0.0)
		_rock_mat.set_shader_parameter("night_sink", 0.0)
	_shard_mat = _rock_mat
	if not is_nan(fissure_x):
		_shard_mat = split_material(height)
	_stone_mat = _rock_mat.duplicate()
	_stone_mat.set_shader_parameter("base_color", Color(0.42, 0.39, 0.42))
	_wing_parts.clear()
	if winged:
		for k in 20:
			var c := 372.0 + 186.0 * (k % 10 + 0.5)
			_wing_parts.append([WINGS + "%d.res" % (9 - k if k < 10 else k), c * (-1.0 if k < 10 else 1.0), LOW_SEEN, null, null])
		for k in 8:
			var c := 604.8 + 403.2 * (k % 4 + 0.5)
			_wing_parts.append([WINGS + "high_%d.res" % (3 - k if k < 4 else k), c * (-1.0 if k < 4 else 1.0), HIGH_SEEN, null, null])
	# The face mesh is ~100k vertices: build it off the main thread.
	var sh := shape
	var ct := collide_top
	var with_foot := carved_foot
	_task = PaceJobs.add_task(func() -> void:
		var r := sh.build_arrays(130.0, ct)
		for part in ["lower", "upper"]:   # packing ~100k vertices is the slow half: do it here too
			r[part] = r[part].map(_pack)
		if with_foot:
			r["foot"] = range(8).map(func(k: int) -> ArrayMesh: return load(FOOT + "%d.res" % k)) + range(4).map(func(k: int) -> ArrayMesh: return load(FOOT + "maw_%d.res" % k)) + range(2).map(func(k: int) -> ArrayMesh: return load(FOOT + "shard_%d.res" % k))
			r["high"] = range(6).map(func(k: int) -> ArrayMesh: return load(FOOT + "high_%d.res" % k)) + range(2).map(func(k: int) -> ArrayMesh: return load(FOOT + "tall_%d.res" % k))
		if winged:
			var face: Resource = load(WINGS + "face.res")
			for part in ["lower", "upper"]:
				r[part].append_array(face.get_meta(part))
			for w: Array in _wing_parts:      # what the town sees
				if absf(w[1]) < 1000.0:
					w[4] = load(w[0])
		_result = r)
	await Pace.rest("wall: plan")
	set_process(true)
	_build_maws()
	await Pace.rest("wall: maws")
	if alive:
		await Pace.rest("wall: eyes")
		_build_crows()
		await Pace.rest("wall: crows")
		_storm = WallStorm.new()
		_storm.name = "Storm"
		_storm.setup(shape)
		add_child(_storm)
		await Pace.rest("wall: storm")
		await _build_foot_mist()
		await Pace.rest("wall: foot mist")
	if ambience and not Engine.is_editor_hint():
		var amb := WallAmbience.new()
		amb.name = "Ambience"
		amb.wall = self
		add_child(amb)
		if _storm:
			_storm.connect("lightning", amb.thunder)


## Flat split stone: the splinters and blocks round the fissure, and what fell from them.
static func split_material(tall: float) -> ShaderMaterial:
	var m := rock_material(Color.WHITE, tall)
	for p: Array in [["iron", 0.0], ["bump_strength", 1.5], ["near_tile", 9.0], ["mid_tile", 30.0], ["far_tile", 150.0], ["streak_strength", 0.1],
			["macro_variation", 0.35], ["rim_strength", 0.0], ["ledge_growth", 0.0], ["split", 1.0], ["slate_tex", load("res://art/textures/wall_slate.png")],
			["scan_tex", load("res://art/cave/rock.webp")], ["scan_relief", load("res://art/cave/rock_relief.webp")]]:
		m.set_shader_parameter(p[0], p[1])
	return m


## The Wall's rock material (vertex colours multiply `color`). Other scripts
## can use it so nearby rock (side ridges, boulders) matches the Wall.
static func rock_material(color: Color = Color(0.3, 0.28, 0.31), crest: float = 1150.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = MAT_ROCK
	BeyondTerrainTex.apply_to(m)
	m.set_shader_parameter("wall_grain", load("res://scenes/wall/materials/wall_grain.webp"))
	m.set_shader_parameter("base_color", color)
	m.set_shader_parameter("crest_height", crest)
	m.set_shader_parameter("ledge_growth", 0.85)
	m.set_shader_parameter("night_sink", 0.35)
	light_like_rock(m)
	_follow_light(m)
	return m


## For a material that shows the Wall's own face beside something else (the cave's rim, wall_look.gdshaderinc).
static func wear_face(m: ShaderMaterial) -> void:
	m.set_shader_parameter("wall_grain", load("res://scenes/wall/materials/wall_grain.webp"))
	m.set_shader_parameter("ledge_growth", 0.85)
	m.set_shader_parameter("night_sink", 0.35)
	m.set_meta(&"face", true)
	_follow_light(m)


static func _follow_light(m: ShaderMaterial) -> void:
	_kin = _kin.filter(func(w: WeakRef) -> bool: return w.get_ref() != null)
	_kin.append(weakref(m))


## The light on the rock, shared with everything that hangs on it.
static func light_like_rock(m: ShaderMaterial) -> void:
	m.set_shader_parameter("shadow_tint", Color(0.36, 0.33, 0.43))
	m.set_shader_parameter("shadow_fill", 0.26)
	m.set_shader_parameter("half_tone", 0.5)
	m.set_shader_parameter("band_offset", -0.05)
	m.set_shader_parameter("rim_color", Color(0.75, 0.8, 1.0))
	m.set_shader_parameter("rim_strength", 0.03)
	m.set_shader_parameter("rim_sun_bias", 0.3)
	# Softer light/shadow edge than the toon default, so the rock's relief
	# (detail normals in wall_rock.gdshader) reads as shape, not paint blobs.
	m.set_shader_parameter("band_softness", 0.22)
	m.set_shader_parameter("band_jitter", 0.04)


## The Wall's back face, seen from the land beyond (scripts/beyond/). The
## beyond terrain already rises to a sheer 760 m cliff along its south edge
## (+Z); this puts the full Wall in front of it, facing north, across the
## whole width. Call once the terrain data exists: TheWall.attach_back(self, gen)
static func attach_back(beyond: Node3D, gen: BeyondWorldGen) -> TheWall:
	var half: float = BeyondWorldGen.HALF
	var z0 := half - 82.0
	var lo := 1e9
	var hi := -1e9
	var x := -half
	while x <= half:
		var h := gen.height_at(x, z0)
		lo = minf(lo, h)
		hi = maxf(hi, h)
		x += 16.0
	var w := TheWall.new()
	w.name = "WallBack"
	w.wall_seed = 23
	w.flat_half = half + 60.0
	w.half_extent = half + 660.0       # runs on to the rim of the world and bends away over it
	w.near_step = 7.0
	w.crags = true
	w.base_depth = (hi - lo) + 30.0
	w.collide_top = (hi - lo) + 70.0
	w.rockfall = false
	w.ambience = false
	w.scene_fog = true
	w.process_priority = 110           # reads the air after BeyondAtmosphere (100) has given it the region's colour
	# Face toward -Z (north, into the land).
	w.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(0, lo, z0))
	beyond.add_child(w)
	return w


## Test helper: turns a scene's sky to night so the Wall's night look can be
## checked before the game has a day cycle.
static func apply_night_preview(scene: Node) -> void:
	for we in scene.find_children("*", "WorldEnvironment", true, false):
		var env: Environment = (we as WorldEnvironment).environment.duplicate()
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color(0.03, 0.035, 0.07)
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.25, 0.3, 0.5)
		env.ambient_light_energy = 0.35
		env.fog_light_color = Color(0.06, 0.07, 0.12)
		(we as WorldEnvironment).environment = env
	for l in scene.find_children("*", "DirectionalLight3D", true, false):
		var d := l as DirectionalLight3D
		d.light_color = Color(0.55, 0.62, 0.9)
		d.light_energy = 0.18
	for w in scene.find_children("*", "Node3D", true, false):
		if w is TheWall:
			(w as TheWall).sync_with_scene()


## Blocks until the face mesh exists (tests, tools).
func finish_now() -> void:
	if _task >= 0:
		PaceJobs.task_wait(_task)
		_task = -1
		_add_face()
	while not _strips_pending.is_empty():
		_add_strip(_strips_pending.pop_back())


## The face build writes into this node, so it must never outlive it: a
## scene change (the outpost -> beyond loading curtain frees the old scene)
## used to free the Wall while a worker was still filling _result, which
## corrupted memory and crashed the game at random later on.
func _exit_tree() -> void:
	if _join_task():
		_face_pending = true


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_join_task()


## Waits for a running face build. Returns true if there was one.
func _join_task() -> bool:
	if _task < 0:
		return false
	PaceJobs.task_wait(_task)
	_task = -1
	return true


func _process(delta: float) -> void:
	if _task >= 0 and PaceJobs.task_done(_task):
		PaceJobs.task_wait(_task)
		_task = -1
		_add_face()
	elif _face_pending:
		_face_pending = false
		_add_face()
	if not _strips_pending.is_empty():
		_strip_check -= delta
		if _strip_check <= 0.0:
			_add_nearest_strip()
	_wing_check -= delta
	if winged and _built and _wing_check <= 0.0:
		_wing_check = 0.3
		_stream_wings()
	var t := Time.get_ticks_msec() / 1000.0
	for b in _breathers:
		# Slow breathing: exhale ~3 s of every ~8 s.
		var ph := fposmod(t + float(b[1]), 8.0)
		(b[0] as GPUParticles3D).emitting = ph < 3.2
	if alive and rockfall and not Engine.is_editor_hint():
		_update_rockfall(delta)
	_sync_timer -= delta
	if _sync_timer <= 0.0:
		_sync_timer = 0.25 if scene_fog else 1.0   # out there region and weather change the air quickly
		sync_with_scene()


## Follows the scene's light (day, dusk, night) so the Wall's own haze and
## storm never glow brighter than the sky around them. Runs every second.
func sync_with_scene() -> void:
	var env: Environment = null
	var w3d := get_world_3d()
	if w3d:
		env = w3d.environment
	if env == null:
		for we in get_tree().root.find_children("*", "WorldEnvironment", true, false):
			env = (we as WorldEnvironment).environment
			break
	if env == null:
		return
	var fog := env.fog_light_color
	var lum := fog.r * 0.3 + fog.g * 0.59 + fog.b * 0.11
	var k := clampf(lum / 0.75, 0.06, 1.3)
	var air := [Color.BLACK, Color.BLACK, 0.0]
	var haze := DAY_HAZE.lerp(fog * 0.6, 0.35) * k
	if scene_fog:
		# The same air as on the mountains before it, only a little thinner: it looms.
		haze = fog * env.fog_light_energy
		var sky := env.sky.sky_material as ShaderMaterial if env.sky else null
		if sky and sky.get_shader_parameter("horizon_color") is Color and sky.get_shader_parameter("zenith_color") is Color:
			air = [sky.get_shader_parameter("horizon_color"), sky.get_shader_parameter("zenith_color"), env.fog_aerial_perspective]
	if not is_instance_valid(_sun):
		var suns := get_tree().root.find_children("*", "DirectionalLight3D", true, false).filter(func(l: Node) -> bool: return (l as Node3D).get_world_3d() == w3d)      # not the one in the bag's picture
		_sun = suns[0] if suns else null
	# Light off the sunny ground: the sun's colour, a little greener and duller.
	var glow := Vector3(0.02, 0.022, 0.03) * k
	var from := Vector3(0.3, -0.3, 1.0)
	if _sun and _sun.visible:
		var sc := _sun.light_color.srgb_to_linear()
		var high := clampf(_sun.global_basis.z.y * 2.2 + 0.25, 0.0, 1.0)
		glow += Vector3(sc.r * 0.96, sc.g * 0.95, sc.b * 0.80) * _sun.light_energy * high * lerpf(0.12, 0.30, smoothstep(0.35, 0.9, _sun.light_energy))   # little off the moonlit ground
		from.x = clampf(_sun.global_basis.z.x, -0.8, 0.8)
	from = (global_basis * from).normalized() if scene_fog else from.normalized()
	var all := [_rock_mat, _stone_mat]
	if _shard_mat != _rock_mat:
		all.append(_shard_mat)
	var own := all.size() - 1
	for w: WeakRef in ([] if scene_fog else _kin):
		all.append(w.get_ref())
	for i in all.size():
		var m: ShaderMaterial = all[i]
		if m:
			# the ridges stand face to face with the sunny town
			m.set_shader_parameter("bounce_color", glow * (1.7 if i > own and not m.has_meta(&"face") else 1.0))
			m.set_shader_parameter("bounce_dir", from)
			m.set_shader_parameter("haze_color", haze)
			if not scene_fog and env.fog_enabled:
				# Halfway to the far haze by day: the woods in front fade to that, not to dust.
				m.set_shader_parameter("foot_color", fog.lerp(haze, 0.5))
				m.set_shader_parameter("foot_density", env.fog_density)
				if _sun and _sun.visible:
					var su := _sun.light_color.srgb_to_linear() * _sun.light_energy * env.fog_sun_scatter
					m.set_shader_parameter("foot_sun", Vector3(su.r, su.g, su.b))
					m.set_shader_parameter("foot_sun_dir", _sun.global_basis.z.normalized())
			if scene_fog:
				m.set_shader_parameter("haze_density", env.fog_density * 1.0)
				m.set_shader_parameter("haze_height_boost", 0.0)
				m.set_shader_parameter("haze_max", 0.8)
				m.set_shader_parameter("air_horizon", air[0])
				m.set_shader_parameter("air_zenith", air[1])
				m.set_shader_parameter("air_share", air[2])
				# Its foot sinks into the air that lies over the land before it, or the whole Wall seems to hang above the ground.
				m.set_shader_parameter("foot_color", haze.lerp(air[0], air[2]))
				m.set_shader_parameter("foot_density", env.fog_density * 1.8)
				m.set_shader_parameter("foot_height", 75.0)
				if _sun and _sun.visible:
					var su := _sun.light_color.srgb_to_linear() * _sun.light_energy * env.fog_sun_scatter
					m.set_shader_parameter("foot_sun", Vector3(su.r, su.g, su.b))
					m.set_shader_parameter("foot_sun_dir", _sun.global_basis.z.normalized())
	if _mist_mat:
		_mist_mat.set_shader_parameter("cloud_color", Color(0.55, 0.57, 0.62) * k)
		_mist_mat.set_shader_parameter("lit_color", Color(0.75, 0.76, 0.8) * k)
		if scene_fog:      # out there the low sun stands on it: rose and gold, not smoke
			var sky_: Color = air[0]
			_mist_mat.set_shader_parameter("cloud_color", Color(0.62, 0.58, 0.68).lerp(sky_, 0.45) * k)
			_mist_mat.set_shader_parameter("lit_color", Color(1.0, 0.95, 0.90).lerp(sky_, 0.4) * minf(k * 1.25, 1.2))
		_mist_mat.set_shader_parameter("haze_color", haze)
	if _bank_mat:      # (greyer than that mist: it lies in the great maw's shade)
		var hue := Color(haze.r, haze.g, haze.b) * (1.0 / maxf(haze.get_luminance(), 0.01))
		_bank_mat.set_shader_parameter("cloud_color", Color(0.33, 0.37, 0.41).lerp(hue * 0.36, 0.6) * k)
		_bank_mat.set_shader_parameter("lit_color", Color(0.56, 0.60, 0.63).lerp(hue * 0.59, 0.6) * k)
		_bank_mat.set_shader_parameter("haze_color", haze)
	if _storm:
		(_storm as WallStorm).set_light(_sun, fog, haze, env.fog_density * 0.75 if scene_fog else 0.00035, 0.9 if scene_fog else 0.6, air)


## One piece of the face as a mesh, with coarser versions for far away. They
## wait until a quarter of their own grid is smaller than a pixel, because the
## colours are painted on the corners. Runs on the worker.
static func _pack(arr: Array) -> ArrayMesh:
	var m := ArrayMesh.new()
	var full: int = (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size()
	if full == 0:
		return m
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr)
	im.generate_lods(60.0, 25.0, [])
	var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	var size := uv[uv.size() - 1] - uv[0]
	var cell := sqrt(absf(size.x * size.y) / (full / 6.0))
	var lods := {}
	var last := 0.0
	for i in im.get_surface_lod_count(0):
		var idx := im.get_surface_lod_indices(0, i)
		if idx.is_empty():
			continue
		last = maxf(maxf(im.get_surface_lod_size(0, i), 0.25 * cell * sqrt(float(full) / idx.size())), last + 0.001)
		lods[last] = idx
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], lods)
	return m


func _add_face() -> void:
	if _result.is_empty():
		return
	var g := Node3D.new()
	g.name = "Face"
	add_child(g)
	for part in ["lower", "upper"]:
		for m: ArrayMesh in _result[part]:
			if m.get_surface_count() == 0:
				continue
			m.surface_set_material(0, _rock_mat)
			var mi := MeshInstance3D.new()
			mi.name = part.capitalize()
			mi.mesh = m
			# Only the bottom band casts shadows: a sun-blocking 1 km wall would
			# leave the whole town in darkness.
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if part == "lower" and not _far_side(m) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			g.add_child(mi, true)
	for m: ArrayMesh in _result.get("foot", []):
		_rock_piece(g, m, true)
		(_result["strips"] as Array).append_array(m.get_meta("solid"))
	for m: ArrayMesh in _result.get("high", []):
		_rock_piece(g, m, false)
	var body := StaticBody3D.new()
	body.name = "Collision"
	g.add_child(body)
	_collision_body = body
	_strips_pending = _result.get("strips", [])
	_strip_check = 0.0
	_result = {}
	_built = true
	for w: Array in _wing_parts:
		if w[4]:
			_put_wing(w, w[4])
	Pace.mark("wall: face")
	built.emit()


## Is this piece beside the town? The sun goes round behind the Wall, so there it met only the odd sideways facet, and each
## of those drew one thin dark line right across the land. Those pieces throw no shade.
static func _far_side(m: ArrayMesh) -> bool:
	var box := m.get_aabb()
	return box.position.x > 270.0 or box.end.x < -270.0


func _rock_piece(g: Node3D, m: ArrayMesh, low: bool) -> Node3D:
	var mi := MeshInstance3D.new()
	mi.name = "Foot" if low else "High"
	mi.mesh = m
	mi.material_override = _shard_mat if m.resource_path.contains("shard_") or m.resource_path.contains("tall_") else _rock_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF      # (as the plain face up there)
	g.add_child(mi, true)
	if low:
		mi.lod_bias = 1.2 if m.resource_path.contains("maw_") else 0.5      # rock hides a coarser step well (not the maw's sharp edges)
		# Its shadow is drawn once for every ring round the camera: a coarser step of the same rock does for that.
		if _far_side(m):
			return mi
		var shade := MeshInstance3D.new()
		shade.name = "FootShade"
		shade.mesh = m.get_meta("shade")
		shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		mi.add_child(shade, true)
	return mi


func _put_wing(w: Array, m: ArrayMesh) -> void:
	w[4] = null
	w[3] = _rock_piece(get_node("Face"), m, w[2] == LOW_SEEN)
	if w[2] == LOW_SEEN and not w.has("solid"):
		w.append("solid")      # its collision once: strips wait for the player by themselves
		_strips_pending.append_array(m.get_meta("solid"))


## One piece of the wings a look, read on a thread.
func _stream_wings() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var lx := to_local(cam.global_position).x
	for w: Array in _wing_parts:
		var away := absf(float(w[1]) - lx)
		if w[3]:
			if away > float(w[2]) + 250.0:
				(w[3] as Node).queue_free()
				w[3] = null
		elif away < float(w[2]):
			match ResourceLoader.load_threaded_get_status(w[0]):
				ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
					ResourceLoader.load_threaded_request(w[0])
				ResourceLoader.THREAD_LOAD_LOADED:
					_put_wing(w, ResourceLoader.load_threaded_get(w[0]))
			return


## Adds the collision strip nearest the camera if it is within range (one
## per frame: each is a few ms of Jolt shape building). Strips far away wait
## until someone comes close; checked again every half second when idle.
func _add_nearest_strip() -> void:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	var lx := 0.0
	if cam:
		lx = to_local(cam.global_position).x
	var best := -1
	var best_d := INF
	for i in _strips_pending.size():
		var d := absf(float(_strips_pending[i][0]) - lx)
		if d < best_d:
			best_d = d
			best = i
	if best < 0 or best_d > COLLIDE_RANGE:
		_strip_check = 0.5
		return
	var strip: Array = _strips_pending[best]
	var faces: PackedVector3Array = strip[1]
	if faces.size() > STRIP_PIECE * 1.5:      # a whole one is more than a frame's work
		_add_strip([strip[0], faces.slice(0, STRIP_PIECE)])
		_strips_pending[best] = [strip[0], faces.slice(STRIP_PIECE)]
		return
	_add_strip(strip)
	_strips_pending.remove_at(best)


func _add_strip(strip: Array) -> void:
	if _collision_body == null or not is_instance_valid(_collision_body):
		return
	var cs := CollisionShape3D.new()
	var shp := ConcavePolygonShape3D.new()
	shp.set_faces(strip[1])
	shp.backface_collision = true
	cs.shape = shp
	_collision_body.add_child(cs)
	Pace.mark("wall: collision strip")


# ---------------------------------------------------------------- helpers

## A point on the face pushed `out` metres along its normal.
func fp(x: float, y: float, out: float = 0.0) -> Vector3:
	return shape.point(x, y) + shape.normal(x, y) * out


## Basis on the face at (x, y): X along the wall, Y up the face, Z out.
func face_basis(x: float, y: float) -> Basis:
	var n := shape.normal(x, y)
	var up := (Vector3.UP - n * Vector3.UP.dot(n)).normalized()
	return Basis(up.cross(n), up, n)


# ---------------------------------------------------------------- the maws

## Each shaft mouth breathes mist.
func _build_maws() -> void:
	var g := Node3D.new()
	g.name = "Maws"
	add_child(g)
	for sx: float in shaft_xs:
		_breath(g, Vector3(sx, 2.5, -4.0))


func _breath(parent: Node3D, pos: Vector3) -> void:
	var p := GPUParticles3D.new()
	p.name = "Breath"
	p.position = pos
	p.amount = 18
	p.lifetime = 7.0
	p.preprocess = 0.0
	p.visibility_aabb = AABB(Vector3(-15, -5, -5), Vector3(30, 20, 40))
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 0.1, 1)
	pm.spread = 22.0
	pm.initial_velocity_min = 1.2
	pm.initial_velocity_max = 2.4
	pm.gravity = Vector3(0, -0.05, 0)
	pm.damping_min = 0.12
	pm.damping_max = 0.25
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(3.0, 2.0, 0.5)
	pm.scale_min = 2.5
	pm.scale_max = 4.5
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.4))
	curve.add_point(Vector2(1, 1.8))
	var ct := CurveTexture.new()
	ct.curve = curve
	pm.scale_curve = ct
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 0))
	grad.set_color(1, Color(1, 1, 1, 0))
	grad.add_point(0.2, Color(1, 1, 1, 0.38))
	grad.add_point(0.6, Color(1, 1, 1, 0.2))
	var gt := GradientTexture1D.new()
	gt.gradient = grad
	pm.color_ramp = gt
	p.process_material = pm
	var quad := QuadMesh.new()
	quad.size = Vector2(1, 1)
	var sm := ShaderMaterial.new()
	sm.shader = SH_PUFF
	sm.set_shader_parameter("tint", Color(0.72, 0.75, 0.82, 0.9))
	quad.material = sm
	p.draw_pass_1 = quad
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(p)
	_breathers.append([p, _rng.randf_range(0.0, 8.0)])


# ---------------------------------------------------------------- the great eye

## The deep crack high above the shafts where the story's great eye opens.
## Nothing glows there before that (Noah, Dec 19: no small eyes on the Wall).
func great_eye_spot() -> Vector3:
	var at := great_eye_place()
	return fp(at.x, at.y, 1.5)


## The same, on the face: x along it, y up.
func great_eye_place() -> Vector2:
	var best := Vector2(40.0, 560.0)
	var best_c := -1.0
	for k in 600:
		var x := -120.0 + 280.0 * fposmod(k * 0.618034, 1.0)
		var y := 470.0 + 170.0 * (k / 600.0)
		var c := shape.sample(x, y).y
		if c > best_c:
			best_c = c
			best = Vector2(x, y)
	return best


# ---------------------------------------------------------------- birds

func _build_crows() -> void:
	var mesh := ArrayMesh.new()
	# A carrion bird: thin body, two long ragged wings (span ~1 unit).
	var v := PackedVector3Array([
		Vector3(0, 0, 0.45), Vector3(0.07, 0, -0.1), Vector3(-0.07, 0, -0.1),       # body front
		Vector3(0.07, 0, -0.1), Vector3(0, 0, -0.5), Vector3(-0.07, 0, -0.1),       # tail
		Vector3(0.05, 0, 0.15), Vector3(0.55, 0.05, -0.05), Vector3(0.06, 0, -0.12), # right wing
		Vector3(0.55, 0.05, -0.05), Vector3(0.5, 0.02, -0.2), Vector3(0.06, 0, -0.12),
		Vector3(-0.05, 0, 0.15), Vector3(-0.06, 0, -0.12), Vector3(-0.55, 0.05, -0.05),
		Vector3(-0.55, 0.05, -0.05), Vector3(-0.06, 0, -0.12), Vector3(-0.5, 0.02, -0.2),
	])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var count := 46
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = count
	var flocks := [Vector3(-140, 160, 60), Vector3(60, 300, 90), Vector3(210, 110, 50), Vector3(-60, 520, 120), Vector3(-260, 380, 100)]
	for i in count:
		var c: Vector3 = flocks[i % flocks.size()]
		var face := shape.point(c.x, c.y)
		var center := Vector3(c.x + _rng.randf_range(-25, 25), c.y + _rng.randf_range(-30, 30), face.z + c.z + _rng.randf_range(-15, 15))
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, center))
		var spd := _rng.randf_range(0.12, 0.28) * (1.0 if _rng.randf() < 0.7 else -1.0)
		mm.set_instance_custom_data(i, Color(_rng.randf_range(20.0, 65.0), spd, _rng.randf_range(0, TAU), _rng.randf_range(2.4, 4.2)))
	var mi := MultiMeshInstance3D.new()
	mi.name = "Carrion"
	mi.multimesh = mm
	var m := ShaderMaterial.new()
	m.shader = SH_CROW
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-600, -100, -400), Vector3(1200, 900, 800))
	add_child(mi)


# ---------------------------------------------------------------- mist at the foot

func _build_foot_mist() -> void:
	var m := ShaderMaterial.new()
	_mist_mat = m
	m.shader = WallStorm.SH_CLOUD
	m.set_shader_parameter("cloud_color", Color(0.55, 0.57, 0.62))
	m.set_shader_parameter("lit_color", Color(0.75, 0.76, 0.8))
	m.set_shader_parameter("density", 0.32)
	m.set_shader_parameter("coverage", 0.45)
	m.set_shader_parameter("scale", 0.03)
	m.set_shader_parameter("drift", Vector2(0.03, 0.0))
	m.set_shader_parameter("edge_fade", 0.3)
	m.set_shader_parameter("near_fade", 12.0)
	if not is_nan(fissure_x):      # the way into the cave is never lost in it
		var mouth := to_global(fp(fissure_x, 2.0, 0.0))
		m.set_shader_parameter("keep_clear", Vector4(mouth.x, mouth.z + 30.0, 26.0, 64.0))
		m.set_shader_parameter("clear_left", 0.0)
	for layer in 3:
		var depth := 3.0 + layer * 7.0
		var mesh := WallStorm.ribbon(shape, -flat_half - 80.0, flat_half + 80.0, 8.0, -2.0, 9.0 + layer * 4.0, depth, 0.0, 40)
		if not is_nan(fissure_x):      # before the great columns round the fissure too
			var arr := mesh.surface_get_arrays(0)
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			for k in vs.size():
				vs[k].z += Rockfall.face(vs[k].x) - Rockfall.FACE
			arr[Mesh.ARRAY_VERTEX] = vs
			mesh = ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var mi := MeshInstance3D.new()
		mi.name = "FootMist%d" % layer
		mi.mesh = mesh
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		await Pace.rest("wall: foot mist")
	if is_nan(fissure_x):
		return
	# On both sides of the great maw it lies thicker, at any hour: no higher than the firs, and before the pillars, not between them
	# (at 118 m it stood between the pillars like pale columns with cut edges).
	_bank_mat = m.duplicate()
	_bank_mat.set_shader_parameter("density", 0.65)
	_bank_mat.set_shader_parameter("bank", 1.0)
	_bank_mat.set_shader_parameter("scale", 0.017)
	_bank_mat.set_shader_parameter("edge_fade", 0.25)
	_bank_mat.set_shader_parameter("soft", 26.0)      # a pillar that stands out of it does not cut it off like a knife
	_bank_mat.set_shader_parameter("keep_clear", (m.get_shader_parameter("keep_clear") as Vector4) + Vector4(0, 0, 8, 46))
	_bank_mat.set_shader_parameter("near_fade", 45.0)
	_bank_mat.set_shader_parameter("clear_left", 0.0)
	for layer in 3:      # (from the outermost, low along the ground, to the highest, against the rock)
		var arr := WallStorm.ribbon(shape, fissure_x - 250.0, fissure_x + 250.0, 8.0, -4.0, [16.0, 25.0, 35.0][layer], 0.0, 0.0, 12).surface_get_arrays(0)
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		for k in vs.size():
			vs[k].z += lerpf(Rockfall.face(vs[k].x), Rockfall.face(80.0), smoothstep(110.0, 60.0, absf(vs[k].x))) - Rockfall.FACE + [48.0, 40.0, 32.0][layer]
		arr[Mesh.ARRAY_VERTEX] = vs
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var mi := MeshInstance3D.new()
		mi.name = "MawBank%d" % layer
		mi.mesh = mesh
		mi.material_override = _bank_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		await Pace.rest("wall: foot mist")


# ---------------------------------------------------------------- rockfall

func _update_rockfall(delta: float) -> void:
	_rockfall_timer -= delta
	if _rockfall_timer <= 0.0:
		_rockfall_timer = _rng.randf_range(14.0, 38.0)
		_spawn_rock()
	for i in range(_falling.size() - 1, -1, -1):
		var f: Dictionary = _falling[i]
		var n: Node3D = f.node
		var vel: Vector3 = f.vel
		vel.y -= 9.8 * delta
		vel *= 1.0 - 0.02 * delta
		f.vel = vel
		n.position += vel * delta
		n.rotate(f.axis, f.spin * delta)
		if n.position.y < 0.5:
			_dust_burst(Vector3(n.position.x, 0.5, n.position.z), f.size)
			var amb := get_node_or_null("Ambience")
			if amb:
				amb.call("rock_impact", to_global(n.position), f.size)
			n.queue_free()
			_falling.remove_at(i)


func _spawn_rock() -> void:
	var x := _rng.randf_range(-flat_half + 20.0, flat_half - 20.0)
	var y := _rng.randf_range(220.0, 620.0)
	var size := _rng.randf_range(1.5, 4.5)
	var rock := Node3D.new()
	rock.position = fp(x, y, size + 2.0)
	add_child(rock)
	var rmi := P.mesh_instance(rock, P.rock_mesh(Vector3(size * 2.0, size * 1.4, size * 1.7), _rng.randi() % 999, 0.3), Transform3D.IDENTITY, true)
	rmi.material_override = _stone_mat
	# Dust trailing behind it.
	var trail := _dust(36, 3.0, size * 1.2, 0.35)
	trail.emitting = true
	rock.add_child(trail)
	_falling.append({"node": rock, "vel": Vector3(_rng.randf_range(-1, 1), -2.0, _rng.randf_range(1.0, 4.0)),
		"axis": Vector3(_rng.randf(), _rng.randf(), _rng.randf()).normalized(), "spin": _rng.randf_range(1.0, 4.0), "size": size})


func _dust(amount: int, life: float, scale: float, alpha: float) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.local_coords = false
	p.visibility_aabb = AABB(Vector3(-40, -40, -40), Vector3(80, 80, 80))
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 180.0
	pm.initial_velocity_min = 0.3
	pm.initial_velocity_max = 1.5
	pm.gravity = Vector3(0, 0.15, 0)
	pm.scale_min = scale * 0.6
	pm.scale_max = scale * 1.2
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, alpha))
	grad.set_color(1, Color(1, 1, 1, 0))
	var gt := GradientTexture1D.new()
	gt.gradient = grad
	pm.color_ramp = gt
	p.process_material = pm
	var quad := QuadMesh.new()
	var sm := ShaderMaterial.new()
	sm.shader = SH_PUFF
	sm.set_shader_parameter("tint", Color(0.5, 0.48, 0.47, 1.0))
	quad.material = sm
	p.draw_pass_1 = quad
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


func _dust_burst(pos: Vector3, size: float) -> void:
	var p := _dust(28, 5.0, size * 3.0, 0.55)
	p.one_shot = true
	p.explosiveness = 0.9
	(p.process_material as ParticleProcessMaterial).initial_velocity_min = 2.0
	(p.process_material as ParticleProcessMaterial).initial_velocity_max = 6.0
	p.position = pos
	add_child(p)
	p.emitting = true
	get_tree().create_timer(6.0, false).timeout.connect(p.queue_free)
