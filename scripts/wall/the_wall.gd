@tool
class_name TheWall
extends Node3D
## The Wall: the great natural rock jut between the outpost and the land
## beyond. It should be the most frightening thing anyone can see.
##
## What is here (all built in code, nothing saved in a scene):
##   - The face: ~1.15 km of black, wet rock, leaning out over the forest as it
##     rises, fluted with columns and crevices, torn by claw gouges of
##     something enormous (WallShape decides the shape).
##   - Rows of giant iron stakes, some with carcasses still on them, rust and
##     old blood weeping down the rock below.
##   - Gibbet cages swinging on long chains, with what is left inside.
##   - A colossal beast skull and spine, half swallowed by the rock, a lance
##     through its head.
##   - Failed climbs: pitons, cut ropes, broken platforms.
##   - Eyes in the cracks that blink, and one huge pair high up.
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
## Width: the face is flat out to +-flat_half, then bends away, ending at
## +-half_extent. near_step is the mesh column spacing on the flat part.
@export var flat_half: float = 330.0
@export var half_extent: float = 1250.0
@export var near_step: float = 2.6
## How far below the node the face reaches (uneven ground) and how high the
## collision goes.
@export var base_depth: float = 25.0
@export var collide_top: float = 90.0
@export var rockfall: bool = true
## True when OutpostBuilder puts a carved ShaftGate in every mouth: keeps the
## rock fangs clear of the gates.
@export var carved_gates: bool = false
## Storm, birds, rockfall, eyes and sound. Off = just the rock and the props.
@export var alive: bool = true
@export var ambience: bool = true
## Fades into the scene's own fog like the hills around it. Off = the Wall's
## own darker, colder haze (the outpost's fog would bleach the face).
@export var scene_fog: bool = false
@export var rebuild_in_editor: bool = false:
	set(v):
		if v and is_inside_tree():
			build()

const MAT_ROCK := preload("res://scenes/wall/materials/wall_rock.gdshader")
const SH_EYES := preload("res://scenes/wall/materials/wall_eyes.gdshader")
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
const COLLIDE_RANGE := 260.0
var _built := false
var _breathers: Array = []   # [GPUParticles3D, phase]
var _cages: Array = []       # [Node3D pivot, phase, amp]
var _rock_mat: ShaderMaterial
var _stone_mat: ShaderMaterial   # same rock, for loose pieces (fangs, falling rocks)
var _bone_mat: ShaderMaterial    # the dead colossus: same haze and light as the rock
var _old_bone_mat: ShaderMaterial
var _storm: Node3D
var _rockfall_timer := 8.0
var _falling: Array = []     # {node, vel, spin}
var _sync_timer := 0.0
var _mist_mat: ShaderMaterial
var _sun: DirectionalLight3D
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
	_cages.clear()
	_falling.clear()
	_built = false
	_rng.seed = wall_seed * 31 + 5
	shape = WallShape.new(wall_seed)
	shape.height = height
	shape.overhang = overhang
	shape.shaft_xs = shaft_xs
	shape.shaft_width = shaft_width
	shape.shaft_height = shaft_height
	shape.flat_half = flat_half
	shape.half_extent = half_extent
	shape.near_step = near_step
	shape.base_depth = base_depth
	shape.plan()
	_rock_mat = rock_material(Color.WHITE, height)
	_stone_mat = _rock_mat.duplicate()
	_stone_mat.set_shader_parameter("base_color", Color(0.3, 0.28, 0.31))
	_bone_mat = _rock_mat.duplicate()
	_bone_mat.set_shader_parameter("base_color", Color(0.5, 0.46, 0.39))
	_bone_mat.set_shader_parameter("streak_strength", 0.25)
	_bone_mat.set_shader_parameter("paint_scale", 0.08)
	_old_bone_mat = _bone_mat.duplicate()
	_old_bone_mat.set_shader_parameter("base_color", Color(0.4, 0.36, 0.31))
	# The face mesh is ~100k vertices: build it off the main thread.
	var sh := shape
	var ct := collide_top
	_task = WorkerThreadPool.add_task(func() -> void:
		var r := sh.build_arrays(130.0, ct)
		for part in ["lower", "upper"]:   # packing ~100k vertices is the slow half: do it here too
			var m := ArrayMesh.new()
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, r[part])
			r[part] = m
		_result = r)
	await Pace.rest("wall: plan")
	set_process(true)
	_build_stakes()
	await Pace.rest("wall: stakes")
	_build_cages()
	await Pace.rest("wall: cages")
	_build_beast()
	await Pace.rest("wall: beast")
	_build_climbs()
	await Pace.rest("wall: climbs")
	_build_maws()
	await Pace.rest("wall: maws")
	if alive:
		_build_eyes()
		await Pace.rest("wall: eyes")
		_build_crows()
		await Pace.rest("wall: crows")
		_storm = WallStorm.new()
		_storm.name = "Storm"
		_storm.setup(shape)
		add_child(_storm)
		await Pace.rest("wall: storm")
		_build_foot_mist()
		await Pace.rest("wall: foot mist")
	if ambience and not Engine.is_editor_hint():
		var amb := WallAmbience.new()
		amb.name = "Ambience"
		amb.wall = self
		add_child(amb)
		if _storm:
			_storm.connect("lightning", amb.thunder)


## The Wall's rock material (vertex colours multiply `color`). Other scripts
## can use it so nearby rock (side ridges, boulders) matches the Wall.
static func rock_material(color: Color = Color(0.3, 0.28, 0.31), crest: float = 1150.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = MAT_ROCK
	m.set_shader_parameter("noise_tex", BeyondTerrainTex.noise_texture())
	m.set_shader_parameter("base_color", color)
	m.set_shader_parameter("crest_height", crest)
	m.set_shader_parameter("shadow_tint", Color(0.26, 0.27, 0.48))
	m.set_shader_parameter("shadow_fill", 0.18)
	m.set_shader_parameter("half_tone", 0.38)
	m.set_shader_parameter("band_offset", -0.05)
	m.set_shader_parameter("rim_color", Color(0.75, 0.8, 1.0))
	m.set_shader_parameter("rim_strength", 0.12)
	m.set_shader_parameter("rim_sun_bias", 0.3)
	# Softer light/shadow edge than the toon default, so the rock's relief
	# (detail normals in wall_rock.gdshader) reads as shape, not paint blobs.
	m.set_shader_parameter("band_softness", 0.22)
	m.set_shader_parameter("band_jitter", 0.04)
	return m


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
	w.half_extent = half + 120.0
	w.near_step = 6.0
	w.base_depth = (hi - lo) + 30.0
	w.collide_top = (hi - lo) + 70.0
	w.rockfall = false
	w.ambience = false
	w.scene_fog = true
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
		WorkerThreadPool.wait_for_task_completion(_task)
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
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	return true


func _process(delta: float) -> void:
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_add_face()
	elif _face_pending:
		_face_pending = false
		_add_face()
	if not _strips_pending.is_empty():
		_strip_check -= delta
		if _strip_check <= 0.0:
			_add_nearest_strip()
	var t := Time.get_ticks_msec() / 1000.0
	for c in _cages:
		var pivot: Node3D = c[0]
		pivot.rotation = Vector3(sin(t * 0.37 + c[1]) * c[2], sin(t * 0.21 + c[1] * 2.0) * 0.4, sin(t * 0.29 + c[1] * 1.7) * c[2] * 0.7)
	for b in _breathers:
		# Slow breathing: exhale ~3 s of every ~8 s.
		var ph := fposmod(t + float(b[1]), 8.0)
		(b[0] as GPUParticles3D).emitting = ph < 3.2
	if alive and rockfall and not Engine.is_editor_hint():
		_update_rockfall(delta)
	_sync_timer -= delta
	if _sync_timer <= 0.0:
		_sync_timer = 1.0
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
	var haze := DAY_HAZE.lerp(fog * 0.6, 0.35) * k
	if scene_fog:
		haze = fog * env.fog_light_energy
	for m in [_rock_mat, _stone_mat, _bone_mat, _old_bone_mat]:
		if m:
			m.set_shader_parameter("haze_color", haze)
			if scene_fog:
				m.set_shader_parameter("haze_density", env.fog_density)
				m.set_shader_parameter("haze_height_boost", 0.0)
				m.set_shader_parameter("haze_max", 1.0)
	if _mist_mat:
		_mist_mat.set_shader_parameter("cloud_color", Color(0.55, 0.57, 0.62) * k)
		_mist_mat.set_shader_parameter("lit_color", Color(0.75, 0.76, 0.8) * k)
		_mist_mat.set_shader_parameter("haze_color", haze)
	if _storm:
		if not is_instance_valid(_sun):
			var suns := get_tree().root.find_children("*", "DirectionalLight3D", true, false)
			_sun = suns[0] if suns else null
		(_storm as WallStorm).set_light(_sun, fog, haze, env.fog_density * 0.7 if scene_fog else 0.00035, 0.8 if scene_fog else 0.6)


func _add_face() -> void:
	if _result.is_empty():
		return
	var g := Node3D.new()
	g.name = "Face"
	add_child(g)
	for part in ["lower", "upper"]:
		var m: ArrayMesh = _result[part]
		if m.get_surface_count() > 0:
			m.surface_set_material(0, _rock_mat)
		var mi := MeshInstance3D.new()
		mi.name = part.capitalize()
		mi.mesh = m
		# Only the bottom band casts shadows: a sun-blocking 1 km wall would
		# leave the whole town in darkness.
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if part == "lower" else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.add_child(mi)
	var body := StaticBody3D.new()
	body.name = "Collision"
	g.add_child(body)
	_collision_body = body
	_strips_pending = _result.get("strips", [])
	_strip_check = 0.0
	_result = {}
	_built = true
	Pace.mark("wall: face")
	built.emit()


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
	_add_strip(_strips_pending[best])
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


# ---------------------------------------------------------------- stakes

func _build_stakes() -> void:
	var g := Node3D.new()
	g.name = "Stakes"
	add_child(g)
	var cm := CylinderMesh.new()
	cm.top_radius = 0.0
	cm.bottom_radius = 0.32
	cm.height = 1.0
	cm.radial_segments = 6
	cm.rings = 1
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = cm
	mm.instance_count = shape.stakes.size()
	var carcasses := 0
	for i in shape.stakes.size():
		var s: Dictionary = shape.stakes[i]
		var x: float = s.x
		var y: float = s.y
		var length: float = s.len
		var n := shape.normal(x, y)
		var dir := (n + Vector3.DOWN * _rng.randf_range(0.1, 0.45) + Vector3.RIGHT * _rng.randf_range(-0.2, 0.2)).normalized()
		var base := shape.point(x, y) - n * 1.2
		var b := P.basis_along(dir) * Basis.from_scale(Vector3(length * 0.1 + 0.8, length + 1.2, length * 0.1 + 0.8))
		mm.set_instance_transform(i, Transform3D(b, base + dir * (length + 1.2) * 0.5))
		if s.stained and length > 8.0 and carcasses < 30 and _rng.randf() < 0.75:
			_carcass(g, base + dir * (length * 0.55 + 1.2), dir)
			carcasses += 1
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = P.mat("rust")
	g.add_child(mi)


## Something impaled on a stake: a twisted body, limbs hanging, a rag.
func _carcass(parent: Node3D, at: Vector3, stake_dir: Vector3) -> void:
	var g := Node3D.new()
	g.position = at
	parent.add_child(g)
	var size := _rng.randf_range(1.2, 2.6)
	# Body slumped over the stake.
	P.sphere(g, Vector3(0, -0.4 * size, 0), size, Vector3(0.8, 1.2, 0.7), "carcass",
		Vector3(_rng.randf_range(-30, 30), _rng.randf_range(0, 180), _rng.randf_range(-40, 40)))
	var limbs := []
	for k in _rng.randi_range(2, 4):
		var a := Vector3(_rng.randf_range(-0.6, 0.6), -0.5, _rng.randf_range(-0.4, 0.4)) * size
		var e := a + Vector3(_rng.randf_range(-0.8, 0.8), -_rng.randf_range(1.6, 3.0), _rng.randf_range(-0.4, 0.8)) * size
		var mid := (a + e) * 0.5 + Vector3(_rng.randf_range(-0.4, 0.4), 0.2, 0.3) * size
		var pts := P.bezier(a, mid, e, 6)
		limbs.append([pts, P.taper(pts.size(), 0.22 * size, 0.08 * size)])
	P.mesh_instance(g, P.tubes_mesh(limbs, "carcass", 6), Transform3D.IDENTITY)
	if _rng.randf() < 0.6:
		_rag(g, Vector3(0, -0.2, 0.3) * size, Vector2(size * 1.4, size * _rng.randf_range(2.0, 4.0)), "rag" if _rng.randf() < 0.6 else "rag_red")


func _rag(parent: Node3D, pos: Vector3, size: Vector2, mat_key: String) -> void:
	var pm := PlaneMesh.new()
	pm.size = size
	pm.subdivide_width = 2
	pm.subdivide_depth = 6
	pm.orientation = PlaneMesh.FACE_Z
	pm.center_offset = Vector3(0, -size.y * 0.5, 0)
	var mi := P.mesh_instance(parent, pm, Transform3D(Basis(Vector3.UP, _rng.randf_range(-0.6, 0.6)), pos), false, mat_key)
	mi.name = "Rag"


# ---------------------------------------------------------------- cages

func _build_cages() -> void:
	var g := Node3D.new()
	g.name = "Cages"
	add_child(g)
	# [x, y, chain length]: two low enough to see well from the forest.
	var spots := [[-92.0, 78.0, 16.0], [118.0, 96.0, 24.0], [-238.0, 150.0, 30.0], [262.0, 205.0, 42.0],
		[30.0, 260.0, 55.0], [-175.0, 340.0, 38.0], [205.0, 410.0, 60.0], [-30.0, 480.0, 46.0]]
	for s in spots:
		_cage(g, s[0], s[1], s[2])


func _cage(parent: Node3D, x: float, y: float, chain_len: float) -> void:
	var fb := face_basis(x, y)
	var root := shape.point(x, y)
	# Iron beam jutting out of the rock.
	var beam_end := root + fb.z * 7.0 + fb.y * 1.5
	P.mesh_instance(parent, P.tube_mesh(PackedVector3Array([root - fb.z * 2.0, beam_end]), PackedFloat32Array([0.45, 0.35]), "iron", 6), Transform3D.IDENTITY)
	P.mesh_instance(parent, P.tube_mesh(PackedVector3Array([root - fb.y * 3.0, beam_end - fb.z * 0.5]), PackedFloat32Array([0.25, 0.2]), "iron", 6), Transform3D.IDENTITY)
	var pivot := Node3D.new()
	pivot.position = beam_end
	parent.add_child(pivot)
	_cages.append([pivot, _rng.randf_range(0.0, TAU), _rng.randf_range(0.03, 0.07)])
	# Chain: alternating flattened links along the drop.
	var link := TorusMesh.new()
	link.inner_radius = 0.18
	link.outer_radius = 0.34
	link.rings = 10
	link.ring_segments = 5
	var n_links := int(chain_len / 0.55)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = link
	mm.instance_count = n_links
	for i in n_links:
		var b := Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3(1, 1, 1.6))
		if i % 2 == 1:
			b = Basis(Vector3.UP, PI * 0.5) * b
		mm.set_instance_transform(i, Transform3D(b, Vector3(0, -i * 0.55, 0)))
	var cmi := MultiMeshInstance3D.new()
	cmi.multimesh = mm
	cmi.material_override = P.mat("iron")
	pivot.add_child(cmi)
	# The cage.
	var cage := Node3D.new()
	cage.position = Vector3(0, -chain_len, 0)
	cage.rotation.y = _rng.randf_range(0, TAU)
	pivot.add_child(cage)
	var h := 3.2
	var r := 1.05
	var bars := []
	for k in 10:
		var a := TAU * k / 10.0
		var top := Vector3(cos(a) * r * 0.55, -0.3, sin(a) * r * 0.55)
		var mid := Vector3(cos(a) * r * 1.15, -h * 0.55, sin(a) * r * 1.15)
		var bot := Vector3(cos(a) * r * 0.8, -h, sin(a) * r * 0.8)
		var pts := P.bezier(top, mid, bot, 5)
		bars.append([pts, P.taper(pts.size(), 0.045, 0.045)])
	for ring in [[-0.3, r * 0.55], [-h * 0.55, r * 1.13], [-h, r * 0.8]]:
		var pts := PackedVector3Array()
		for k in 17:
			var a := TAU * k / 16.0
			pts.append(Vector3(cos(a) * ring[1], ring[0], sin(a) * ring[1]))
		bars.append([pts, P.taper(pts.size(), 0.06, 0.06)])
	P.mesh_instance(cage, P.tubes_mesh(bars, "iron", 5), Transform3D.IDENTITY)
	# Cage floor, one plank missing.
	var floor_m := CylinderMesh.new()
	floor_m.top_radius = r * 0.8
	floor_m.bottom_radius = r * 0.8
	floor_m.height = 0.08
	floor_m.radial_segments = 10
	P.mesh_instance(cage, floor_m, Transform3D(Basis.IDENTITY, Vector3(0, -h, 0)), true, "iron")
	# What is left of the prisoner, slumped against the bars.
	_skeleton(cage, Vector3(0.15, -h + 0.05, 0.1), _rng.randf() < 0.5)
	if _rng.randf() < 0.7:
		_rag(cage, Vector3(r * 0.7, -h * 0.4, 0), Vector2(0.8, 1.8), "rag")


## A slumped human skeleton, sitting. `reach`: one arm through the bars.
func _skeleton(parent: Node3D, base: Vector3, reach: bool) -> void:
	var g := Node3D.new()
	g.position = base
	parent.add_child(g)
	var bones := []
	var spine := P.bezier(Vector3(0, 0.15, 0), Vector3(-0.05, 0.55, -0.15), Vector3(0.1, 0.95, -0.05), 6)
	bones.append([spine, P.taper(spine.size(), 0.06, 0.05)])
	# ribs
	for k in 5:
		var yv := 0.55 + k * 0.08
		for sd: float in [-1.0, 1.0]:
			var pts := P.bezier(Vector3(0, yv, -0.12), Vector3(sd * 0.2, yv - 0.04, 0.0), Vector3(sd * 0.08, yv - 0.1, 0.14), 5)
			bones.append([pts, P.taper(pts.size(), 0.02, 0.018)])
	# legs, folded
	for sd: float in [-1.0, 1.0]:
		var hip := Vector3(sd * 0.12, 0.12, 0)
		var knee := Vector3(sd * 0.22, 0.45, 0.42)
		var foot := Vector3(sd * 0.18, 0.02, 0.62)
		bones.append([PackedVector3Array([hip, knee]), PackedFloat32Array([0.045, 0.04])])
		bones.append([PackedVector3Array([knee, foot]), PackedFloat32Array([0.04, 0.035])])
	# arms
	var sh := Vector3(0.2, 0.88, -0.02)
	if reach:
		bones.append([PackedVector3Array([sh, Vector3(0.62, 0.7, 0.2), Vector3(1.25, 0.55, 0.35)]), PackedFloat32Array([0.035, 0.03, 0.025])])
	else:
		bones.append([PackedVector3Array([sh, Vector3(0.25, 0.5, 0.15), Vector3(0.12, 0.3, 0.38)]), PackedFloat32Array([0.035, 0.03, 0.025])])
	bones.append([PackedVector3Array([Vector3(-0.2, 0.88, -0.02), Vector3(-0.3, 0.5, 0.05), Vector3(-0.35, 0.15, 0.15)]), PackedFloat32Array([0.035, 0.03, 0.025])])
	P.mesh_instance(g, P.tubes_mesh(bones, "bone_old", 5), Transform3D.IDENTITY)
	# skull, drooped forward
	P.sphere(g, Vector3(0.12, 1.08, 0.08), 0.13, Vector3(0.9, 1.0, 1.1), "bone_old", Vector3(35, 0, 10))
	P.sphere(g, Vector3(0.12, 1.04, 0.19), 0.035, Vector3(1.4, 1, 1), "socket")


# ---------------------------------------------------------------- the beast

## A colossal dead beast, half swallowed by the rock: its spine climbing the
## face with ribs arching out of the stone, as if it died trying to climb.
## (A sculpted skull for its lower end would be a good asset to add later.)
func _build_beast() -> void:
	var g := Node3D.new()
	g.name = "DeadColossus"
	add_child(g)
	var cx := -150.0
	var cy := 330.0
	var S := 2.4   # overall scale of the skeleton
	# Spine climbing the face up and to the right, swallowed as it goes.
	var ribs := []
	var spikes := []
	var prev := Vector2(cx + 18.0 * S, cy + 20.0 * S)
	for k in 34:
		var t := float(k) / 33.0
		var p := Vector2(cx + (24.0 + k * 7.0 + sin(k * 0.35) * 10.0) * S, cy + (26.0 + k * 9.5) * S)
		var sink := lerpf(4.0, -3.0, t) * S
		var r := lerpf(7.0, 3.0, t) * S
		var c := fp(p.x, p.y, sink)
		var sb := face_basis(p.x, p.y)
		var v := P.sphere(g, c, 1.0, Vector3.ONE, "bone_old")
		v.basis = sb * Basis.from_scale(Vector3(r * 1.2, r * 0.9, r))
		v.material_override = _old_bone_mat
		spikes.append([PackedVector3Array([c, c + sb.z * r * 2.4 + sb.y * r * 0.8]), PackedFloat32Array([r * 0.45, 0.1])])
		if k % 2 == 0 and k < 30:
			var span := lerpf(42.0, 16.0, t) * S
			for sd: float in [-1.0, 1.0]:
				var dir2 := Vector2(prev.y - p.y, p.x - prev.x).normalized() * sd
				var a := fp(p.x, p.y, sink + 1.0)
				var tip2 := p + dir2 * span - Vector2(0, span * 0.35)
				var mid := (fp(p.x, p.y, 0) + fp(tip2.x, tip2.y, 0)) * 0.5 + sb.z * span * 0.55
				var e := fp(tip2.x, tip2.y, -2.0)
				var pts := P.bezier(a, mid, e, 12)
				if (k * 7 + int(sd)) % 5 == 0:
					pts = pts.slice(0, 7)   # broken rib
				ribs.append([pts, P.taper(pts.size(), r * 0.32, r * 0.16)])
		prev = p
	var rm := P.tubes_mesh(ribs, "bone", 7)
	if rm.get_surface_count() > 0:
		rm.surface_set_material(0, _bone_mat)
	P.mesh_instance(g, rm, Transform3D.IDENTITY)
	var sm := P.tubes_mesh(spikes, "bone_old", 6)
	if sm.get_surface_count() > 0:
		sm.surface_set_material(0, _old_bone_mat)
	P.mesh_instance(g, sm, Transform3D.IDENTITY)


func _xf_pts(pts: PackedVector3Array, o: Vector3, b: Basis) -> PackedVector3Array:
	var out := PackedVector3Array()
	for p in pts:
		out.append(o + b * p)
	return out


# ---------------------------------------------------------------- failed climbs

func _build_climbs() -> void:
	var g := Node3D.new()
	g.name = "FailedClimbs"
	add_child(g)
	# [x, height reached]
	for c in [[-208.0, 240.0], [-64.0, 120.0], [80.0, 330.0], [226.0, 175.0], [-300.0, 95.0]]:
		_climb(g, c[0], c[1])


func _climb(parent: Node3D, x0: float, top: float) -> void:
	var pitons := PackedVector3Array()
	var y := 3.0
	var x := x0
	while y < top:
		pitons.append(fp(x, y, 0.4))
		y += _rng.randf_range(5.0, 9.0)
		x += _rng.randf_range(-4.0, 4.0)
	var iron := []
	for p in pitons:
		var n := shape.normal(x0, p.y)
		iron.append([PackedVector3Array([p - n * 0.6, p + n * 0.5]), PackedFloat32Array([0.1, 0.06])])
	P.mesh_instance(parent, P.tubes_mesh(iron, "rust", 4), Transform3D.IDENTITY, false)
	# Rope through the pitons, sagging between them; cut where the climber fell.
	var rope := PackedVector3Array()
	for i in pitons.size() - 1:
		var seg := P.sag(pitons[i], pitons[i + 1], 0.6, 4)
		rope.append_array(seg.slice(0 if i == 0 else 1))
	var rl := []
	if rope.size() > 1:
		rl.append([rope, P.taper(rope.size(), 0.09, 0.09)])
	# The frayed end dangles from the last piton, swinging free.
	if pitons.size() > 0:
		var last := pitons[pitons.size() - 1]
		var hang := P.bezier(last, last + Vector3(1.5, -8.0, 1.5), last + Vector3(0.5, -_rng.randf_range(14.0, 30.0), 3.0), 10)
		rl.append([hang, P.taper(hang.size(), 0.09, 0.03)])
	if not rl.is_empty():
		P.mesh_instance(parent, P.tubes_mesh(rl, "rope", 5), Transform3D.IDENTITY, false)
	# A small bolted platform partway up, its planks broken.
	if top > 100.0:
		var py := top * 0.55
		var fb := face_basis(x0, py)
		var o := fp(x0, py, 0.2)
		var planks := Node3D.new()
		planks.position = o
		planks.basis = fb
		parent.add_child(planks)
		for k in 4:
			var bm := BoxMesh.new()
			bm.size = Vector3(0.45, 0.12, 2.6)
			var rot := Basis.IDENTITY
			var pos := Vector3(-0.8 + k * 0.52, 0, 1.3)
			if k == 2:
				rot = Basis(Vector3.RIGHT, -1.1)
				pos = Vector3(-0.8 + k * 0.52, -1.1, 0.6)
			if k == 3:
				continue
			P.mesh_instance(planks, bm, Transform3D(rot, pos), true, "wood_rot")
		for sd: float in [-1.0, 1.0]:
			P.mesh_instance(planks, P.tube_mesh(PackedVector3Array([Vector3(sd * 0.9, 0, 0), Vector3(sd * 0.9, -0.1, 2.6), Vector3(sd * 0.9, -1.8, 0)]), PackedFloat32Array([0.07, 0.07, 0.07]), "rust", 4), Transform3D.IDENTITY)
	# What reached the bottom.
	var foot := fp(x0 + _rng.randf_range(-3, 3), 0.0, 1.8)
	foot.y = 0.0
	var bones := []
	for k in 7:
		var a := foot + Vector3(_rng.randf_range(-1.6, 1.6), 0.12, _rng.randf_range(-0.6, 1.4))
		var e := a + Vector3(_rng.randf_range(-0.6, 0.6), 0.0, _rng.randf_range(-0.6, 0.6))
		bones.append([PackedVector3Array([a, e]), PackedFloat32Array([0.05, 0.04])])
	P.mesh_instance(parent, P.tubes_mesh(bones, "bone_old", 5), Transform3D.IDENTITY, false)
	P.sphere(parent, foot + Vector3(0.6, 0.12, 0.5), 0.14, Vector3(0.9, 1, 1.1), "bone_old", Vector3(80, 30, 0))
	# The rope coil and broken pack it came down with.
	P.sphere(parent, foot + Vector3(-1.1, 0.2, 0.9), 0.45, Vector3(1.0, 0.5, 0.8), "rope")
	var pack := BoxMesh.new()
	pack.size = Vector3(0.6, 0.35, 0.45)
	P.mesh_instance(parent, pack, Transform3D(Basis(Vector3.UP, 0.7).rotated(Vector3.RIGHT, 0.3), foot + Vector3(1.4, 0.15, 1.1)), true, "wood_rot")


# ---------------------------------------------------------------- the maws

## Each shaft mouth becomes a throat: rock fangs hanging over it, more
## rising at its sides, and cold mist breathing out of it.
func _build_maws() -> void:
	var g := Node3D.new()
	g.name = "Maws"
	add_child(g)
	var fangs := []
	for sx: float in shaft_xs:
		var hw := shaft_width * 0.5
		# Upper fangs over the lintel (higher up when a carved gate stands
		# in the mouth, so they hang over its crest instead of through it).
		for k in _rng.randi_range(6, 9):
			var x := sx + _rng.randf_range(-hw - 4.0, hw + 4.0)
			var y := shaft_height + _rng.randf_range(3.5, 9.0)
			if carved_gates:
				x = sx + _rng.randf_range(-hw - 9.0, hw + 9.0)
				y = shaft_height + _rng.randf_range(17.0, 24.0)
			var root := fp(x, y, -2.0)
			var length := _rng.randf_range(4.0, 9.0) * (1.4 if absf(x - sx) > hw else 1.0)
			var tip := root + Vector3(( sx - x) * 0.08, -length, _rng.randf_range(1.5, 3.5))
			fangs.append([P.bezier(root, root.lerp(tip, 0.5) + Vector3(0, 0, 0.8), tip, 4), P.taper(5, _rng.randf_range(1.4, 2.4), 0.05, 0.8)])
		# Side fangs rising from the ground, leaning in (the gate's guardians
		# stand there when there is a carved gate).
		for sd: float in ([] if carved_gates else [-1.0, 1.0]):
			for k in 2:
				var x := sx + sd * (hw + _rng.randf_range(3.0, 7.0))
				var root := fp(x, -1.0, 0.8)
				var length := _rng.randf_range(4.0, 10.0)
				var tip := root + Vector3(-sd * length * 0.25, length, _rng.randf_range(1.0, 2.5))
				fangs.append([P.bezier(root, root.lerp(tip, 0.5) + Vector3(0, 0, 0.6), tip, 4), P.taper(5, _rng.randf_range(1.5, 2.6), 0.06, 0.8)])
		# Breath.
		_breath(g, Vector3(sx, 2.5, -4.0))
	var fm := P.tubes_mesh(fangs, "rock_dark", 6)
	if fm.get_surface_count() > 0:
		fm.surface_set_material(0, _stone_mat)
	P.mesh_instance(g, fm, Transform3D.IDENTITY)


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


# ---------------------------------------------------------------- eyes

func _build_eyes() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 0.5)
	var spots: Array = []
	var tries := 0
	var want := int(110.0 * clampf(shape.flat_half / 330.0, 1.0, 5.0))
	while spots.size() < want and tries < 40000:
		tries += 1
		var x := _rng.randf_range(-shape.flat_half - 120.0, shape.flat_half + 120.0)
		var y := _rng.randf_range(16.0, 720.0) if _rng.randf() < 0.7 else _rng.randf_range(16.0, 140.0)
		var s := shape.sample(x, y)
		if s.y < 0.6 or shape.mouth_mask(x, y) > 0.0:
			continue
		spots.append(Vector2(x, y))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = spots.size() + 1
	var palette := [Color(1.0, 0.18, 0.08), Color(1.0, 0.55, 0.1), Color(0.75, 1.0, 0.25), Color(1.0, 0.1, 0.25)]
	for i in spots.size():
		var sp: Vector2 = spots[i]
		var size := _rng.randf_range(2.2, 4.5) * lerpf(1.0, 2.2, smoothstep(100.0, 700.0, sp.y))
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * size), fp(sp.x, sp.y, 1.4)))
		var col: Color = palette[0] if _rng.randf() < 0.55 else palette[_rng.randi() % palette.size()]
		mm.set_instance_custom_data(i, Color(col.r, col.g, col.b, _rng.randf()))
	# The big one: something huge in a deep crack high above the shafts.
	var best := Vector2(40.0, 560.0)
	var best_c := -1.0
	for k in 600:
		var x := _rng.randf_range(-120.0, 160.0)
		var y := _rng.randf_range(470.0, 640.0)
		var c := shape.sample(x, y).y
		if c > best_c:
			best_c = c
			best = Vector2(x, y)
	mm.set_instance_transform(spots.size(), Transform3D(Basis.from_scale(Vector3.ONE * 34.0), fp(best.x, best.y, 1.5)))
	mm.set_instance_custom_data(spots.size(), Color(1.0, 0.42, 0.05, 0.123))
	var mi := MultiMeshInstance3D.new()
	mi.name = "Eyes"
	mi.multimesh = mm
	var m := ShaderMaterial.new()
	m.shader = SH_EYES
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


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
	for layer in 3:
		var depth := 3.0 + layer * 7.0
		var mesh := WallStorm.ribbon(shape, -shape.flat_half - 80.0, shape.flat_half + 80.0, 8.0, -2.0, 9.0 + layer * 4.0, depth, 0.0, 40)
		var mi := MeshInstance3D.new()
		mi.name = "FootMist%d" % layer
		mi.mesh = mesh
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)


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
	var x := _rng.randf_range(-shape.flat_half + 20.0, shape.flat_half - 20.0)
	var y := _rng.randf_range(220.0, 620.0)
	var size := _rng.randf_range(1.5, 4.5)
	var rock := Node3D.new()
	rock.position = fp(x, y, size + 2.0)
	add_child(rock)
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 7
	sm.rings = 4
	var rmi := P.mesh_instance(rock, sm, Transform3D(Basis.from_scale(Vector3(size, size * 0.7, size * 0.85)), Vector3.ZERO), true)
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
	get_tree().create_timer(6.0).timeout.connect(p.queue_free)
