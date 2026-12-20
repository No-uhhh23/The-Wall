class_name TitleBackdrop
extends Node3D
## The living painting behind the title menu: dusk at the outpost, looking up
## at the Wall. Its face is in shadow (the sun sets behind it), mist clings to
## it, three shaft mouths glow at its foot, the Wallwood is a dark band below,
## the outpost's roofs and lanterns sit warm in the foreground and embers drift
## past. Built in code; no assets besides res://art/.
##
## Stand-in for the title screen only. When the real Wall exists, this can be
## swapped for a camera inside main.tscn.

@export var world_seed := 7
@export var wall_distance := 900.0
@export var wall_height := 720.0
@export var wall_width := 4200.0

var camera: Camera3D
var _t := 0.0
var _mouse := Vector2.ZERO
var _mouse_s := Vector2.ZERO
var _cam_base := Vector3(0, 2.6, 36)
var _flicker: Array[OmniLight3D] = []
var _banner: MeshInstance3D


func _ready() -> void:
	const Pace := preload("res://scripts/ui/loading/load_pace.gd")
	set_process(false)   # under a loading screen it is built over several frames
	_build_lighting()
	await Pace.rest("title: lighting")
	await _build_wall()
	await Pace.rest("title: wall")
	_build_ground()
	await Pace.rest("title: ground")
	_build_forest()
	await Pace.rest("title: forest")
	_build_outpost()
	await Pace.rest("title: outpost")
	_build_foreground()
	await Pace.rest("title: foreground")
	_build_mist()
	await Pace.rest("title: mist")
	_build_embers()
	await Pace.rest("title: embers")
	_build_camera()
	await Pace.rest("title: camera")
	set_process(true)


func _process(delta: float) -> void:
	_t += delta
	var vp := get_viewport()
	if vp:
		var r := vp.get_visible_rect()
		var m := vp.get_mouse_position()
		if r.size.x > 0:
			_mouse = (m / r.size - Vector2(0.5, 0.5)) * 2.0
	_mouse_s = _mouse_s.lerp(_mouse.clampf(-1, 1), 1.0 - exp(-1.5 * delta))
	var drift := Vector3(sin(_t * 0.05) * 5.0, sin(_t * 0.07) * 0.5, 0.0)
	camera.position = _cam_base + drift + Vector3(_mouse_s.x * 1.4, -_mouse_s.y * 0.5, 0)
	var target := Vector3(drift.x * 0.2 + 90.0 + _mouse_s.x * 18.0, 330.0 - _mouse_s.y * 10.0, -wall_distance)
	camera.look_at(target)
	for i in _flicker.size():
		var l := _flicker[i]
		l.light_energy = l.get_meta("base") * (0.85 + 0.15 * sin(_t * (7.0 + i) + i * 2.1) * sin(_t * 3.1 + i))


func _build_camera() -> void:
	camera = Camera3D.new()
	camera.fov = 62
	camera.far = 6000
	camera.position = _cam_base
	add_child(camera)
	camera.current = true
	if ResourceLoader.exists(ArtStyle.POST_SCENE):
		ArtStyle.add_post(camera)


func _build_lighting() -> void:
	var env := WorldEnvironment.new()
	var e := (ArtStyle.environment("golden_hour") as Environment).duplicate(true)
	# Dusk: cooler, hazier, darker ambient so the lanterns and shaft glow read.
	var sky_mat := e.sky.sky_material as ShaderMaterial
	if sky_mat:
		sky_mat.set_shader_parameter("zenith_color", Color(0.1, 0.1, 0.27))
		sky_mat.set_shader_parameter("gradient_curve", 1.5)
		sky_mat.set_shader_parameter("sun_glow", 1.6)
		sky_mat.set_shader_parameter("sun_energy", 2.5)
		sky_mat.set_shader_parameter("sun_size", 0.02)
		sky_mat.set_shader_parameter("cloud_coverage", 0.55)
		sky_mat.set_shader_parameter("horizon_color", Color(0.98, 0.5, 0.34))
		sky_mat.set_shader_parameter("haze_color", Color(0.85, 0.55, 0.5))
		sky_mat.set_shader_parameter("cloud_color", Color(0.95, 0.66, 0.55))
		sky_mat.set_shader_parameter("cloud_shade", Color(0.32, 0.27, 0.46))
	e.ambient_light_energy = 0.38
	e.ambient_light_color = Color(0.42, 0.42, 0.68)
	e.fog_enabled = true
	e.fog_light_color = Color(0.48, 0.45, 0.66)
	e.fog_density = 0.00045
	e.fog_aerial_perspective = 0.55
	e.fog_sun_scatter = 0.25
	e.fog_height = 260.0
	e.fog_height_density = 0.0006
	e.glow_intensity = 1.0
	e.glow_bloom = 0.08
	e.adjustment_saturation = 1.1
	e.ssao_enabled = false
	env.environment = e
	add_child(env)

	# Sun low behind the Wall: the face sits in cool shadow, the sky above
	# it burns.
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-34, 146, 0)
	sun.light_color = Color(1.0, 0.68, 0.45)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 900.0
	add_child(sun)
	# Faint cool fill from the open sky behind the camera.
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-30, -20, 0)
	fill.light_color = Color(0.55, 0.6, 0.95)
	fill.light_energy = 0.28
	add_child(fill)


# --- the Wall ---------------------------------------------------------------

## The Wall's rock face mesh: pure data, so it can be made on a worker.
static func _wall_mesh(world_seed: int, wall_width: float, wall_height: float, wall_distance: float) -> ArrayMesh:
	var n := FastNoiseLite.new()
	n.seed = world_seed
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	n.fractal_octaves = 5
	n.frequency = 0.0035
	var flute := FastNoiseLite.new()
	flute.seed = world_seed + 1
	flute.frequency = 0.02

	var nx := 220
	var ny := 120
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts := PackedVector3Array()
	pts.resize((nx + 1) * (ny + 1))
	for j in ny + 1:
		for i in nx + 1:
			var u := float(i) / nx
			var v := float(j) / ny
			var x := (u - 0.5) * wall_width
			# Jagged crest: heights vary, a few teeth push higher.
			var crest := wall_height * (0.9 + 0.12 * n.get_noise_1d(x * 0.6) + 0.1 * absf(flute.get_noise_1d(x * 0.15)))
			var y := -40.0 + v * (crest + 40.0)
			var z := -wall_distance
			# Lean: the upper face overhangs toward the outpost.
			z += pow(v, 1.6) * 150.0
			# Buttresses, vertical fluting and broken strata.
			z += n.get_noise_2d(x, y * 0.35) * 90.0
			z += sin(x * 0.045 + flute.get_noise_2d(x, y * 0.1) * 6.0) * 9.0
			z += flute.get_noise_2d(x * 0.3, y * 3.0) * 6.0
			# Curve the ends forward so the Wall wraps the view.
			z += pow(absf(u - 0.5) * 2.0, 2.5) * 380.0
			pts[j * (nx + 1) + i] = Vector3(x, y, z)
	for j in ny:
		for i in nx:
			var a := j * (nx + 1) + i
			var b := a + 1
			var c := a + nx + 1
			var d := c + 1
			for p in [a, c, b, b, c, d]:
				var q := pts[p]
				st.set_color(Color(1, 1, 1).lerp(Color(0.55, 0.5, 0.6), clampf(q.y / wall_height, 0, 1)))
				st.set_uv(Vector2(q.x, q.y) * 0.01)
				st.add_vertex(q)
	st.generate_normals()
	return st.commit()


func _build_wall() -> void:
	var n := FastNoiseLite.new()
	n.seed = world_seed
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	n.fractal_octaves = 5
	n.frequency = 0.0035
	var made: Array = []
	var args := [world_seed, wall_width, wall_height, wall_distance]
	await preload("res://scripts/ui/loading/load_pace.gd").on_worker(func() -> void:
		made.append(_wall_mesh(args[0], args[1], args[2], args[3])), "title: wall mesh")
	var wall := MeshInstance3D.new()
	wall.name = "Wall"
	wall.mesh = made[0]
	wall.material_override = ArtStyle.toon(Color(0.2, 0.18, 0.21), {
		"paint_strength": 0.35, "paint_scale": 0.02, "use_vertex_color": true,
		"rim_color": Color(1.0, 0.55, 0.35), "rim_strength": 0.9,
	})
	add_child(wall)

	# Shaft mouths: thin violet-glowing slits at the foot of the Wall.
	for sx in [-330.0, 40.0, 410.0]:
		var mouth := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(9, 26, 2)
		mouth.mesh = bm
		var mz := -wall_distance + n.get_noise_2d(sx, 10.0) * 90.0 + sin(sx * 0.045) * 9.0 + 6.0
		mouth.position = Vector3(sx, 10, mz + pow(absf(sx / wall_width) * 2.0, 2.5) * 380.0)
		mouth.material_override = ArtStyle.glow(ArtStyle.PALETTE.portal_violet, 4.0)
		add_child(mouth)
		var l := OmniLight3D.new()
		l.light_color = ArtStyle.PALETTE.portal_violet
		l.omni_range = 70
		l.light_energy = 6.0
		l.set_meta("base", 6.0)
		l.position = mouth.position + Vector3(0, 6, 14)
		add_child(l)
		_flicker.append(l)


# --- land -------------------------------------------------------------------

func _build_ground() -> void:
	var g := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(4000, 1400)
	pm.subdivide_width = 40
	pm.subdivide_depth = 20
	g.mesh = pm
	g.position = Vector3(0, 0, -400)
	var gm: ShaderMaterial = (load("res://art/materials/ground_grass.tres") as ShaderMaterial).duplicate()
	gm.set_shader_parameter("base_color", Color(0.3, 0.34, 0.22))
	g.material_override = gm
	add_child(g)


func _build_forest() -> void:
	# The Wallwood: a dark band of pines along the Wall's foot.
	var rng := RandomNumberGenerator.new()
	rng.seed = world_seed
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 1.0
	cone.height = 3.2
	cone.radial_segments = 7
	cone.rings = 1
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = cone
	mm.instance_count = 1400
	for k in mm.instance_count:
		var x := rng.randf_range(-1300, 1300)
		var z := rng.randf_range(-wall_distance + 40, -240) + pow(absf(x) / 1600.0, 2.5) * 380.0
		var s := rng.randf_range(5.0, 12.0)
		var b := Basis().scaled(Vector3(s * 0.45, s, s * 0.45))
		mm.set_instance_transform(k, Transform3D(b.rotated(Vector3.UP, rng.randf() * TAU), Vector3(x, s * 1.5, z)))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = load("res://art/materials/foliage_pine.tres")
	add_child(mmi)


func _build_outpost() -> void:
	# Roofs and lit windows of the outpost between the camera and the forest.
	var rng := RandomNumberGenerator.new()
	rng.seed = world_seed + 3
	var plaster: Material = ArtStyle.toon(Color(0.55, 0.5, 0.45), {"paint_strength": 0.2})
	var wood: Material = load("res://art/materials/wood_dark.tres")
	var roofs: Array[Material] = [
		load("res://art/materials/roof_red.tres"), load("res://art/materials/roof_blue.tres"),
		load("res://art/materials/roof_plum.tres"), load("res://art/materials/roof_ochre.tres")]
	var window_mat := ArtStyle.glow(Color(1.0, 0.68, 0.32), 3.5)
	var spots := [
		Vector3(-62, 0, -70), Vector3(-38, 0, -95), Vector3(-90, 0, -120), Vector3(-20, 0, -150),
		Vector3(30, 0, -85), Vector3(58, 0, -110), Vector3(95, 0, -75), Vector3(12, 0, -190),
		Vector3(-130, 0, -80), Vector3(140, 0, -140), Vector3(70, 0, -175), Vector3(-60, 0, -200),
	]
	for i in spots.size():
		var p: Vector3 = spots[i]
		var w := rng.randf_range(9, 16)
		var d := rng.randf_range(8, 12)
		var h := rng.randf_range(6, 11)
		var yaw := rng.randf_range(-0.5, 0.5)
		var house := Node3D.new()
		house.position = p
		house.rotation.y = yaw
		add_child(house)
		_box(house, Vector3(w, h, d), Vector3(0, h * 0.5, 0), plaster if i % 3 else wood)
		var roof := MeshInstance3D.new()
		var pr := PrismMesh.new()
		pr.size = Vector3(w + 1.6, h * 0.6, d + 1.6)
		roof.mesh = pr
		roof.position.y = h + h * 0.3
		roof.material_override = roofs[i % roofs.size()]
		house.add_child(roof)
		for wx in [-w * 0.25, w * 0.25]:
			_box(house, Vector3(1.4, 2.0, 0.3), Vector3(wx, h * 0.5, d * 0.5 + 0.1), window_mat)
		if i < 5:
			var l := OmniLight3D.new()
			l.light_color = Color(1.0, 0.62, 0.3)
			l.omni_range = 26
			l.light_energy = 2.2
			l.set_meta("base", 2.2)
			l.position = Vector3(0, h * 0.5, d * 0.5 + 4)
			house.add_child(l)
			_flicker.append(l)
	# A watchtower to break the roofline.
	var tower := Node3D.new()
	tower.position = Vector3(-24, 0, -128)
	add_child(tower)
	_box(tower, Vector3(6, 30, 6), Vector3(0, 15, 0), load("res://art/materials/stone_wall.tres"))
	var cap := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.0
	cm.bottom_radius = 5.5
	cm.height = 9
	cm.radial_segments = 8
	cap.mesh = cm
	cap.position.y = 34.5
	cap.material_override = roofs[0]
	tower.add_child(cap)
	_box(tower, Vector3(2.0, 2.4, 6.2), Vector3(0, 24, 0), window_mat)


func _build_foreground() -> void:
	# Lantern post with a crimson banner, close on the left.
	var post := Node3D.new()
	post.position = Vector3(8.0, 0, 21)
	post.rotation.y = PI
	add_child(post)
	var wood: Material = load("res://art/materials/wood.tres")
	_box(post, Vector3(0.35, 6.5, 0.35), Vector3(0, 3.25, 0), wood)
	_box(post, Vector3(2.4, 0.25, 0.25), Vector3(1.05, 6.2, 0), wood)
	_box(post, Vector3(0.5, 0.7, 0.5), Vector3(2.0, 5.55, 0), ArtStyle.glow(Color(1.0, 0.7, 0.35), 5.0))
	_box(post, Vector3(0.62, 0.12, 0.62), Vector3(2.0, 5.95, 0), load("res://art/materials/iron.tres"))
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(2.0, 5.5, 0.4)
	lamp.light_color = Color(1.0, 0.66, 0.34)
	lamp.omni_range = 14
	lamp.light_energy = 3.0
	lamp.set_meta("base", 3.0)
	lamp.shadow_enabled = true
	post.add_child(lamp)
	_flicker.append(lamp)
	_banner = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1.1, 3.2)
	q.subdivide_width = 4
	q.subdivide_depth = 12
	_banner.mesh = q
	_banner.position = Vector3(0.2, 4.4, 0.22)
	_banner.rotation.y = PI + 0.35
	_banner.material_override = load("res://art/materials/cloth_banner_crimson.tres")
	post.add_child(_banner)
	# A few boulders.
	var rock: Material = load("res://art/materials/rock.tres")
	for r in [[Vector3(17, 0.4, 10), 2.6], [Vector3(21, 0.2, 16), 1.4], [Vector3(-16, 0.2, 8), 1.8]]:
		var m := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = r[1]
		sm.height = r[1] * 1.3
		sm.radial_segments = 9
		sm.rings = 5
		m.mesh = sm
		m.position = r[0]
		m.rotation = Vector3(0.3, r[1], 0.2)
		m.material_override = rock
		add_child(m)


func _build_mist() -> void:
	# Slow bands of mist across the Wall's face.
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
uniform vec4 tint : source_color = vec4(0.62, 0.58, 0.78, 1.0);
uniform float density = 0.5;
uniform float speed = 0.004;
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) { float a = 0.5, s = 0.0; for (int k = 0; k < 5; k++) { s += a * vn(p); p *= 2.03; a *= 0.5; } return s; }
void fragment() {
	vec2 uv = UV;
	float n = fbm(vec2(uv.x * 6.0 + TIME * speed * 40.0, uv.y * 2.0));
	float band = smoothstep(0.0, 0.35, uv.y) * smoothstep(1.0, 0.55, uv.y);
	float edge = smoothstep(0.0, 0.12, uv.x) * smoothstep(1.0, 0.88, uv.x);
	ALBEDO = tint.rgb;
	ALPHA = clamp((n - 0.42) * 2.2, 0.0, 1.0) * band * edge * density;
}
"""
	for spec in [[150.0, 0.55, 60.0], [420.0, 0.45, 30.0], [700.0, 0.75, 10.0]]:
		var m := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(wall_width * 0.9, spec[0] * 0.5 + 120.0)
		m.mesh = q
		m.position = Vector3(0, spec[0], -wall_distance + 130.0 + spec[2])
		var mat := ShaderMaterial.new()
		mat.shader = sh
		mat.set_shader_parameter("density", spec[1])
		mat.render_priority = -1
		m.material_override = mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)


func _build_embers() -> void:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;
uniform vec4 col : source_color = vec4(1.0, 0.55, 0.2, 1.0);
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0, 0, 0), vec4(0, length(MODEL_MATRIX[1].xyz), 0, 0), vec4(0, 0, length(MODEL_MATRIX[2].xyz), 0), vec4(0, 0, 0, 1));
}
void fragment() {
	float d = length(UV - 0.5) * 2.0;
	float a = smoothstep(1.0, 0.0, d);
	ALBEDO = col.rgb * COLOR.rgb * (1.0 + 2.0 * a * a);
	ALPHA = a * COLOR.a;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	var p := CPUParticles3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.14, 0.14)
	q.material = mat
	p.mesh = q
	p.amount = 140
	p.lifetime = 9.0
	p.preprocess = 9.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(22, 2, 14)
	p.position = Vector3(0, 0, 10)
	p.direction = Vector3(0.25, 1, -0.2)
	p.spread = 25
	p.gravity = Vector3(0.15, 0.25, 0)
	p.initial_velocity_min = 0.4
	p.initial_velocity_max = 1.2
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.6
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 0.8, 0.5, 0.0))
	ramp.set_color(1, Color(1, 0.4, 0.15, 0.0))
	ramp.add_point(0.15, Color(1, 0.75, 0.45, 1.0))
	ramp.add_point(0.7, Color(1, 0.45, 0.2, 0.8))
	p.color_ramp = ramp
	add_child(p)


func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	m.mesh = b
	m.position = pos
	m.material_override = mat
	parent.add_child(m)
	return m
