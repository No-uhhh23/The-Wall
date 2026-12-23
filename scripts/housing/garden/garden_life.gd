extends Node3D
## What lives in Lily's garden: butterflies by day, fireflies at night, koi in the
## fountain, blossom coming down from the trees; and the flowers rustle and lose a
## petal or two when somebody wades through them. Each kind is one MultiMesh, moved
## in its shader: one draw, no script. Only the rustling is done here, a few times
## a second and only near you.

const Flora := preload("res://scripts/housing/garden/flora.gd")
const Fountain := preload("res://scripts/housing/garden/fountain.gd")
const Pace := preload("res://scripts/ui/loading/load_pace.gd")

const BUTTERFLIES := 56
const FIREFLIES := 110
const KOI := 7
const PETALS := 150               # on their way down
const FALLEN := 640               # lying on the stones, in the beds and on the water
const WINGS := ["f7a531", "fbd84a", "7fb4f7", "f4f0e6", "e8683a", "b69cf2", "f6e27a"]
const RUSTLE_EVERY := 0.46        # metres
const CLIPS := 8

var court: Node3D
var home: Node3D
var _butterflies: MultiMeshInstance3D
var _fireflies: MultiMeshInstance3D
var _glow: ShaderMaterial
var _player: Node3D
var _voices: Array[AudioStreamPlayer3D] = []
var _next := 0
var _was := Vector3.INF
var _loose: Array[GPUParticles3D] = []
var _next_loose := 0
var rustled := 0                  # (tests)


func setup(p_court: Node3D) -> void:
	name = "GardenLife"
	court = p_court
	home = court.home
	court.add_child(self)


func build(trees: Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2206
	_flutter(rng)
	_sparks(rng)
	_fish(rng)
	await Pace.rest("garden: butterflies")
	_blossom(rng, trees)
	await Pace.rest("garden: petals")
	_sounds()
	var tick := Timer.new()
	tick.wait_time = 0.09
	tick.autostart = true
	tick.timeout.connect(_wade)
	add_child(tick)


func set_night(n: float) -> void:
	_butterflies.visible = n < 0.4
	_fireflies.visible = n > 0.25
	_glow.set_shader_parameter("night", smoothstep(0.25, 0.8, n))


func _many(label: String, mesh: Mesh, shader: Shader, where: Array, data: Array, far: float) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.use_colors = true                 # (see Herbs.commit)
	mm.mesh = mesh
	mm.instance_count = where.size()
	for i in where.size():
		mm.set_instance_transform(i, where[i])
		mm.set_instance_color(i, Color.WHITE)
		mm.set_instance_custom_data(i, data[i])
	var mat := ShaderMaterial.new()
	mat.shader = shader
	var mi := MultiMeshInstance3D.new()
	mi.name = label
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = far
	mi.custom_aabb = mm.get_aabb().grow(2.6)
	add_child(mi)
	return mi


# ----------------------------------------------------------------- on the wing

func _flutter(rng: RandomNumberGenerator) -> void:
	var where: Array = []
	var data: Array = []
	var tops: Array = home.flora.tops
	for i in BUTTERFLIES:
		var top: Vector3 = tops[rng.randi() % tops.size()]
		where.append(Transform3D(Basis(), top))
		var c := Color(WINGS[rng.randi() % WINGS.size()])
		data.append(Color(c.r, c.g, c.b, rng.randf()))
	_butterflies = _many("Butterflies", _butterfly(), preload("res://art/shaders/garden_flutter.gdshader"), where, data, 32.0)


## Two pairs of wings and a body, flat: x across (tips at +-1), z along.
static func _butterfly() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	# each wing: its outline, front edge first; UV.x = how far out, UV.y = along the edge
	var fore := [Vector2(0.10, 0.62), Vector2(0.55, 0.92), Vector2(1.0, 0.98), Vector2(0.94, 0.55), Vector2(0.70, 0.12), Vector2(0.06, 0.0)]
	var hind := [Vector2(0.06, 0.10), Vector2(0.62, 0.10), Vector2(0.80, -0.22), Vector2(0.62, -0.62), Vector2(0.34, -0.78), Vector2(0.05, -0.30)]
	for side: float in [-1.0, 1.0]:
		for w in 2:
			var line: Array = [fore, hind][w]
			for k in range(line.size() - 1):
				var tri := [Vector2(0.03, 0.10 if w == 0 else -0.05), line[k], line[k + 1]]
				for j in 3:
					var p: Vector2 = tri[j]
					var out := 0.0 if j == 0 else (1.0 if k + j - 1 in [1, 2, 3, 4] else 0.45)
					st.set_uv(Vector2(out, 0.5 if j == 0 else float(k + j - 1) / (line.size() - 1)))
					st.set_uv2(Vector2(0.0, w))
					st.set_normal(Vector3.UP)
					st.add_vertex(Vector3(p.x * side, -0.02 * w, p.y))
	for q: Array in [[Vector3(0, 0.05, 0.62), Vector3(0.05, 0.03, 0.2), Vector3(-0.05, 0.03, 0.2)], [Vector3(0.05, 0.03, 0.2), Vector3(0, 0.02, -0.55), Vector3(-0.05, 0.03, 0.2)],
			[Vector3(0, 0.05, 0.60), Vector3(0.20, 0.12, 0.98), Vector3(0.015, 0.05, 0.60)], [Vector3(0, 0.05, 0.60), Vector3(-0.20, 0.12, 0.98), Vector3(-0.015, 0.05, 0.60)]]:
		for p: Vector3 in q:
			st.set_uv(Vector2.ZERO)
			st.set_uv2(Vector2(1, 0))
			st.set_normal(Vector3.UP)
			st.add_vertex(p)
	return st.commit()


func _sparks(rng: RandomNumberGenerator) -> void:
	var where: Array = []
	var data: Array = []
	var tops: Array = home.flora.tops
	for i in FIREFLIES:
		var top: Vector3 = tops[rng.randi() % tops.size()]
		where.append(Transform3D(Basis(), top + Vector3(0, rng.randf_range(0.2, 1.3), 0)))
		data.append(Color(0, 0, 0, rng.randf()))
	_fireflies = _many("Fireflies", QuadMesh.new(), preload("res://art/shaders/garden_firefly.gdshader"), where, data, 70.0)
	_glow = _fireflies.material_override
	_glow.render_priority = 4


# ---------------------------------------------------------------- in the water

func _fish(rng: RandomNumberGenerator) -> void:
	var f: Node3D = court.fountain
	var where: Array = []
	var data: Array = []
	for i in KOI:
		where.append(Transform3D(Basis(), Vector3(0, lerpf(Fountain.FLOOR_Y, float(f.marks.pool), rng.randf_range(0.42, 0.62)), 0)))
		var between := i % 2 == 1
		data.append(Color(fposmod(i * 0.381966 + 0.13, 1.0), 1.0 if between else 0.0, rng.randf_range(0.10, 0.17), 0.0 if between else 1.0))
	var mi := _many("Koi", _koi(), preload("res://art/shaders/garden_koi.gdshader"), where, data, 24.0)
	var first := Vector3(f.marks.bill0[0], 0, f.marks.bill0[2])
	(mi.material_override as ShaderMaterial).set_shader_parameter("crane", atan2(first.z, first.x))
	mi.custom_aabb = AABB(Vector3(-2.6, 0, -2.6), Vector3(5.2, 0.6, 5.2))
	mi.reparent(f, false)


## A koi, 1 long, looking along +x.
static func _koi() -> ArrayMesh:
	const RINGS := 13
	const AROUND := 10
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tall := func(u: float) -> float: return (0.145 * pow(sin(PI * pow(clampf(u * 1.02 + 0.015, 0.0, 1.0), 0.62)), 0.72) + 0.018) * (1.0 if u > 0.0 else 0.0)
	for r in RINGS:
		var u := float(r) / (RINGS - 1)
		var h: float = tall.call(u)
		var w := h * lerpf(0.82, 0.42, u)
		for k in AROUND + 1:
			var a := TAU * k / AROUND
			st.set_uv(Vector2(u * 0.80, 0.5 + 0.5 * sin(a)))
			st.set_uv2(Vector2.ZERO)
			st.set_normal(Vector3(0.25 - 0.5 * u, sin(a) * 0.9, cos(a)).normalized())
			st.add_vertex(Vector3(0.5 - u * 0.78, sin(a) * h, cos(a) * w))
	for r in RINGS - 1:
		for k in AROUND:
			var i := r * (AROUND + 1) + k
			for q: int in [i, i + AROUND + 1, i + 1, i + 1, i + AROUND + 1, i + AROUND + 2]:
				st.add_index(q)
	var at := RINGS * (AROUND + 1)
	# tail, back fin, two fins at the breast: [corners], flat, softly spread
	var fins := [[Vector3(-0.24, 0.0, 0), Vector3(-0.36, 0.09, 0.01), Vector3(-0.56, 0.17, 0.03), Vector3(-0.46, 0.0, 0.0), Vector3(-0.56, -0.15, -0.03), Vector3(-0.36, -0.08, -0.01)],
		[Vector3(0.16, 0.12, 0), Vector3(0.10, 0.225, 0), Vector3(-0.06, 0.20, 0), Vector3(-0.16, 0.13, 0), Vector3(-0.14, 0.06, 0)],
		[Vector3(0.26, -0.05, 0.08), Vector3(0.20, -0.06, 0.24), Vector3(0.08, -0.07, 0.29), Vector3(0.12, -0.06, 0.10)],
		[Vector3(0.26, -0.05, -0.08), Vector3(0.20, -0.06, -0.24), Vector3(0.08, -0.07, -0.29), Vector3(0.12, -0.06, -0.10)]]
	for f in fins.size():
		var n := Vector3(0, 0, 1) if f < 2 else Vector3.UP
		for p: Vector3 in fins[f]:
			st.set_uv(Vector2(clampf(0.5 - p.x, 0.0, 1.06), 0.9))
			st.set_uv2(Vector2(1, 0))
			st.set_normal(n)
			st.add_vertex(p)
		for k in range(1, (fins[f] as Array).size() - 1):
			for q: int in [at, at + k, at + k + 1]:
				st.add_index(q)
		at += (fins[f] as Array).size()
	return st.commit()


# -------------------------------------------------------------------- blossom

## A petal, cupped: 4.5 cm.
static func _petal() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var p := [Vector3(0, 0, -0.5), Vector3(0.34, 0.12, 0.0), Vector3(0.20, 0.08, 0.46), Vector3(0, 0.03, 0.36), Vector3(-0.20, 0.08, 0.46), Vector3(-0.34, 0.12, 0.0), Vector3(0, 0.0, 0.05)]
	for i in 6:
		for v: Vector3 in [p[6], p[i], p[(i + 1) % 6]]:
			st.set_uv(Vector2(v.x + 0.5, v.z + 0.5))
			st.set_normal(Vector3(-v.x, 1.0, -v.z * 0.4).normalized())
			st.add_vertex((v + Vector3(0, 0.04, 0)) * 0.046)
	return st.commit()


func _blossom(rng: RandomNumberGenerator, trees: Array) -> void:
	var where: Array = []
	var data: Array = []
	var mid: Vector3 = court.at(0.0, 0.0)
	var pool: float = court.fountain.position.y + float(court.fountain.marks.pool)
	for i in PETALS + FALLEN:
		var under: Vector3 = trees[i % trees.size()]
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * (3.6 if i < PETALS else 4.4)
		var x := under.x + cos(a) * r
		var z := under.z + sin(a) * r
		if i >= PETALS and i % 9 == 0:             # some have sailed out on the water
			var o := rng.randf() * TAU
			var far := rng.randf_range(1.75, 2.34)
			x = mid.x + cos(o) * far
			z = mid.z + sin(o) * far
		var out := Vector2(x - mid.x, z - mid.z).length()
		if out > court.reach(atan2(z - mid.z, x - mid.x)) - 0.2:
			continue
		var wet := out < 2.36
		if wet and out < 0.95 or (out >= 2.36 and out < 3.0):      # the lilies and the stem; the basin's rim
			continue
		var y: float = pool + 0.004 if wet else court._y(x, z) + (0.055 if out > court.RING else 0.045)
		var lie := Basis(Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized(), rng.randf_range(0.0, 0.10 if wet else 0.35)) * Basis(Vector3.UP, rng.randf() * TAU)
		where.append(Transform3D(lie.scaled(Vector3.ONE * rng.randf_range(0.7, 1.15)), Vector3(x, y, z)))
		data.append(Color(rng.randf_range(2.6, 4.6) / 8.0 if i < PETALS else 0.0, rng.randf(), 1.0 if wet else 0.0, 1.0))
	_many("Petals", _petal(), preload("res://art/shaders/garden_petal.gdshader"), where, data, 38.0)


# ------------------------------------------------------- wading through flowers

func _sounds() -> void:
	var mix := AudioStreamRandomizer.new()
	mix.playback_mode = AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS
	mix.random_pitch = 1.16
	mix.random_volume_offset_db = 2.5
	for i in CLIPS:
		mix.add_stream(-1, load("res://audio/garden/rustle_%d.ogg" % i))
	for i in 3:
		var v := AudioStreamPlayer3D.new()
		v.stream = mix
		v.unit_size = 3.0
		v.max_distance = 18.0
		v.bus = &"SFX" if AudioServer.get_bus_index(&"SFX") >= 0 else &"Master"
		add_child(v)
		_voices.append(v)
	for i in 3:
		_loose.append(_puff())


## A few petals knocked loose, in the colour of the flower they came from.
func _puff() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 9
	p.lifetime = 2.6
	p.one_shot = true
	p.emitting = false
	p.explosiveness = 0.9
	p.randomness = 0.6
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-2, -2, -2), Vector3(4, 4, 4))
	p.visibility_range_end = 25.0
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.28
	pm.direction = Vector3.UP
	pm.spread = 65.0
	pm.initial_velocity_min = 0.5
	pm.initial_velocity_max = 1.5
	pm.gravity = Vector3(0.15, -1.5, 0.05)
	pm.damping_min = 0.5
	pm.damping_max = 1.2
	pm.angle_min = -180.0
	pm.angle_max = 180.0
	pm.particle_flag_rotate_y = true
	pm.scale_min = 0.6
	pm.scale_max = 1.1
	pm.hue_variation_min = -0.02
	pm.hue_variation_max = 0.02
	p.process_material = pm
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.9
	m.backlight_enabled = true
	m.backlight = Color(0.3, 0.26, 0.26)
	var mesh := _petal()
	mesh.surface_set_material(0, m)
	p.draw_pass_1 = mesh
	add_child(p)
	return p


func _wade() -> void:
	if not is_instance_valid(_player):
		_player = home.get_parent().get_node_or_null("Player") as Node3D
		if _player == null:
			return
	var p := _player.global_position
	if _was == Vector3.INF or p.distance_squared_to(_was) > 9.0:
		_was = p
		return
	var here := home.to_local(p)
	if here.distance_squared_to(court.at(0.0, 0.0)) > 900.0:
		_was = p
		return
	var gone := p.distance_to(_was)
	if gone < RUSTLE_EVERY:
		return
	var ahead := here + home.global_basis.inverse() * (p - _was).normalized() * 0.2
	_was = p
	var plant: Array = home.flora.soft_at(ahead)
	if plant.is_empty() or absf(p.y - home.to_global(plant[2]).y) > 0.9:
		return
	var fast := 0.0
	if _player is CharacterBody3D:
		var v := (_player as CharacterBody3D).velocity
		fast = clampf((Vector2(v.x, v.z).length() - 2.0) / 6.0, 0.0, 1.0)
	rustled += 1
	var voice := _voices[_next]
	_next = (_next + 1) % _voices.size()
	voice.global_position = p + Vector3(0, 0.4, 0)
	voice.volume_db = lerpf(-15.0, -8.5, fast) + lerpf(-5.0, 0.0, clampf(float(plant[0]) / 0.8, 0.0, 1.0))
	voice.play()
	if fast > 0.15 and float(plant[0]) > 0.4:
		var puff := _loose[_next_loose]
		_next_loose = (_next_loose + 1) % _loose.size()
		puff.global_position = home.to_global(ahead) + Vector3(0, minf(float(plant[0]), 0.9) * 0.8, 0)
		(puff.process_material as ParticleProcessMaterial).color = plant[1]
		puff.amount_ratio = lerpf(0.35, 1.0, fast)
		puff.restart()
