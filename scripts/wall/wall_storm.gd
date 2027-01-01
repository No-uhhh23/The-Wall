class_name WallStorm
extends Node3D
## The storm that never leaves the Wall's crest: one bank of 3D cloud wrapped
## over the crest and hanging out above the forest (storm_cloud.gdshader walks
## through it inside a box), and lightning that strikes the crest and lights
## the bank from within. Emits `lightning(world_pos, strength)` so the
## ambience can play thunder.

signal lightning(world_pos: Vector3, strength: float)

const SH_CLOUD := preload("res://scenes/wall/materials/wall_cloud.gdshader")   # the mist at the foot
const SH_STORM := preload("res://scenes/wall/materials/storm_cloud.gdshader")
const SH_BOLT := preload("res://scenes/wall/materials/wall_bolt.gdshader")
const NOISE := preload("res://scenes/wall/materials/storm_noise.res")

var shape: WallShape
var _rng := RandomNumberGenerator.new()
var _mat: ShaderMaterial
var _cheap := false
var _timer := 3.0
var _bolt: MeshInstance3D
var _bolt_mat: ShaderMaterial
var _flash_light: OmniLight3D
var _flash_t := -1.0
var _flash_strength := 1.0
var _flash_pos := Vector3.ZERO


func setup(p_shape: WallShape) -> void:
	shape = p_shape
	_rng.seed = shape.seed * 101 + 9


func _ready() -> void:
	var h := shape.height
	var far := minf(shape.half_extent, shape.flat_half + shape.corner)      # past a sharp corner there is no bank
	var ends := shape.bend(far)
	var lo := Vector3(-far, h * (0.3 if shape.crags else 0.56), ends - 230.0)
	var hi := Vector3(far, h * 1.2, 620.0)
	_mat = ShaderMaterial.new()
	_mat.shader = SH_STORM
	_mat.render_priority = -10   # everything else see-through is in front of it
	var params := {"noise_tex": NOISE, "table": _table(far), "box_min": lo, "box_max": hi, "crest": h,
		"overhang": shape.overhang, "flat_half": shape.flat_half, "half_extent": far, "corner": shape.corner, "end_fade": 0.8}
	if shape.crags:
		# Seen from the land beyond, against a light sky and over kilometres:
		# soft skins, rain hanging from the belly, and ends that thin away.
		params.merge({"end_fade": 0.3, "crispness": 1.3, "rain": 0.4}, true)
	for k: String in params:
		_mat.set_shader_parameter(k, params[k])
	var box := BoxMesh.new()
	box.size = hi - lo
	var mi := MeshInstance3D.new()
	mi.name = "Clouds"
	mi.material_override = _mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The mesh stays at the node's origin (the shader works in Wall space).
	var arr := box.get_mesh_arrays()
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	for i in verts.size():
		verts[i] += (lo + hi) * 0.5
	arr[Mesh.ARRAY_VERTEX] = verts
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mi.mesh = m
	add_child(mi)

	_bolt_mat = ShaderMaterial.new()
	_bolt_mat.shader = SH_BOLT
	_bolt_mat.render_priority = -11   # behind the cloud: only the glow comes through
	_bolt = MeshInstance3D.new()
	_bolt.name = "Bolt"
	_bolt.material_override = _bolt_mat
	_bolt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bolt.visible = false
	add_child(_bolt)
	_flash_light = OmniLight3D.new()
	_flash_light.name = "Flash"
	_flash_light.omni_range = 1400.0
	_flash_light.omni_attenuation = 0.8
	_flash_light.light_color = Color(0.78, 0.74, 1.0)
	_flash_light.light_energy = 0.0
	_flash_light.shadow_enabled = false
	add_child(_flash_light)


## A vertical sheet following the Wall's curve, `out` metres in front of the
## face (measured at the sheet's own height), from y0 to y1.
static func ribbon(sh: WallShape, x0: float, x1: float, step: float, y0: float, y1: float, out: float, tilt: float, rows: int) -> ArrayMesh:
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	var nx := int((x1 - x0) / step) + 1
	for j in rows + 1:
		var v := float(j) / rows
		var y := lerpf(y0, y1, v)
		for i in nx:
			var x := lerpf(x0, x1, float(i) / (nx - 1))
			var z := sh.bend(x) + sh.lean(x, y) + out + tilt * v
			verts.append(Vector3(x, y, z))
			uvs.append(Vector2(float(i) / (nx - 1), v))
	for j in rows:
		for i in nx - 1:
			var a := j * nx + i
			idx.append_array([a, a + nx, a + 1, a + 1, a + nx, a + nx + 1])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


## What changes along the Wall: how far the rock leans, how low the bank sags
## and how far out it swells. One row of pixels for the shader.
func _table(far: float) -> ImageTexture:
	var n := FastNoiseLite.new()
	n.seed = shape.seed * 13 + 3
	n.frequency = 1.0 / 380.0
	var img := Image.create(512, 1, false, Image.FORMAT_RGBF)
	for i in 512:
		var x := (float(i) / 511.0 * 2.0 - 1.0) * far
		var prow := shape.lean(x, shape.height) / maxf(shape.overhang, 1.0)
		img.set_pixel(i, 0, Color(prow, clampf(0.5 + n.get_noise_1d(x) * 0.9, 0.0, 1.0), clampf(0.5 + n.get_noise_1d(x + 9000.0) * 0.9, 0.0, 1.0)))
	return ImageTexture.create_from_image(img)


## Follows the scene's light. `sky` is the colour of the open sky or fog,
## `haze` the colour the far Wall fades into (same as the rock's).
func set_light(sun: DirectionalLight3D, sky: Color, haze: Color, haze_density: float, haze_max: float, air := [Color.BLACK, Color.BLACK, 0.0]) -> void:
	var s := sky.srgb_to_linear()
	var lum := s.get_luminance()
	# Cold slate, with only a breath of the sky's own colour.
	var sky_l := Vector3(0.80, 0.80, 1.45).lerp(Vector3(s.r, s.g, s.b) / maxf(lum, 0.001), 0.25) * lum
	if shape.crags:
		# A big grey rain cloud under a wide sky: light from all round it.
		var day := smoothstep(0.03, 0.3, lum)
		sky_l = sky_l.lerp(Vector3(0.92, 0.97, 1.1) * lum, day)
		sky_l += Vector3(0.026, 0.031, 0.052) * (1.0 - day)      # never quite black
		_mat.set_shader_parameter("sky_light", sky_l * lerpf(1.1, 1.35, day))
		_mat.set_shader_parameter("low_light", sky_l * lerpf(0.3, 0.42, day))
	else:
		_mat.set_shader_parameter("sky_light", sky_l * 0.48)
		_mat.set_shader_parameter("low_light", sky_l * 0.05)
	if sun:
		var c := sun.light_color.srgb_to_linear() * sun.light_energy
		_mat.set_shader_parameter("sun_dir", (global_basis.inverse() * sun.global_basis.z).normalized())
		_mat.set_shader_parameter("sun_light", Vector3(c.r * 0.8, c.g * 0.8, c.b) * (0.45 if float(air[2]) <= 0.0 else 1.0))
	var hz := haze.srgb_to_linear()
	_mat.set_shader_parameter("haze_color", Vector3(hz.r, hz.g, hz.b))
	_mat.set_shader_parameter("haze_density", haze_density)
	_mat.set_shader_parameter("haze_max", haze_max)
	_mat.set_shader_parameter("air_share", air[2])
	for k in 2:
		var a: Color = (air[k] as Color).srgb_to_linear()
		# A blue zenith over a near-black cloud left a navy one: storms stay grey.
		var grey := a.get_luminance() * 1.15
		a = a.lerp(Color(grey, grey, grey), lerpf(0.65, 0.12, smoothstep(0.03, 0.2, lum)))      # (by day it takes the evening's rose, or it lies on the land like smoke)
		_mat.set_shader_parameter(["air_horizon", "air_zenith"][k], Vector3(a.r, a.g, a.b))
	# Render scale below 100% is how the game is told to go easy on the card.
	var cheap := is_inside_tree() and BigScreen.drawn(get_tree().root).scaling_3d_scale < 0.99
	if cheap != _cheap:
		_cheap = cheap
		_mat.set_shader_parameter("steps", 20 if cheap else 32)
		_mat.set_shader_parameter("full_light", 0 if cheap else 1)
		_mat.set_shader_parameter("step_size", 26.0 if cheap else 15.0)


func _flash(f: float) -> void:
	_bolt_mat.set_shader_parameter("intensity", f)
	_flash_light.light_energy = f * 9.0
	_mat.set_shader_parameter("flash_light", Vector3(0.62, 0.55, 1.0) * f * 10.0)


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_timer -= delta
	if _timer <= 0.0:
		# Rare: thunder every few seconds read as explosions in the outpost.
		_timer = _rng.randf_range(35.0, 90.0) if _rng.randf() < 0.85 else _rng.randf_range(0.6, 1.5)
		strike()
	if _flash_t >= 0.0:
		_flash_t += delta
		# Two or three flickers over ~0.5 s.
		var f := 0.0
		for k in [[0.0, 1.0], [0.12, 0.6], [0.26, 0.85]]:
			f = maxf(f, k[1] * exp(-maxf(_flash_t - k[0], 0.0) * 18.0) * (1.0 if _flash_t >= k[0] else 0.0))
		f *= _flash_strength
		_flash(f)
		if _flash_t > 0.7:
			_flash_t = -1.0
			_bolt.visible = false
			_flash(0.0)


## Lightning strikes somewhere along the crest.
func strike() -> void:
	var x := _rng.randf_range(-700.0, 700.0)
	if _rng.randf() < 0.45:
		x = _rng.randf_range(-260.0, 260.0)   # often right over the outpost
	var cam := get_viewport().get_camera_3d()
	if cam and not shape.crags:      # wherever along the outpost you are
		x += clampf(to_local(cam.global_position).x, -1600.0, 1600.0)
	var top_y := shape.height * _rng.randf_range(1.15, 1.3)
	var hit_y := shape.crest(x) * _rng.randf_range(0.72, 0.95)
	var out := _rng.randf_range(15.0, 80.0)
	var a := Vector3(x + _rng.randf_range(-60, 60), top_y, shape.bend(x) + shape.lean(x, top_y) + out + 60.0)
	var b := shape.point(x, hit_y) + Vector3(0, 0, 4.0)
	_bolt.mesh = _bolt_mesh(a, b)
	_bolt.visible = true
	_flash_strength = _rng.randf_range(0.6, 1.0)
	_flash_t = 0.0
	_flash_pos = (a + b) * 0.5 + Vector3(0, 0, 60)
	_flash_light.position = _flash_pos
	_mat.set_shader_parameter("flash_a", a)
	_mat.set_shader_parameter("flash_b", b)
	lightning.emit(to_global(b), _flash_strength)


func _bolt_mesh(a: Vector3, b: Vector3) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var main := _jag(a, b, 7, 0.22)
	_ribbon_strip(st, main, 3.2, 1.2)
	# Branches.
	for k in _rng.randi_range(2, 5):
		var i := _rng.randi_range(2, main.size() - 6)
		var s := main[i]
		var dir := (main[i + 4] - s).normalized()
		dir = (dir + Vector3(_rng.randf_range(-0.9, 0.9), _rng.randf_range(-0.3, 0.2), 0)).normalized()
		var e := s + dir * _rng.randf_range(40.0, 140.0)
		_ribbon_strip(st, _jag(s, e, 5, 0.3), 1.6, 0.4)
	return st.commit()


func _jag(a: Vector3, b: Vector3, depth: int, rough: float) -> PackedVector3Array:
	var pts := PackedVector3Array([a, b])
	for d in depth:
		var np := PackedVector3Array()
		for i in pts.size() - 1:
			var p0 := pts[i]
			var p1 := pts[i + 1]
			var len := p0.distance_to(p1)
			var mid := (p0 + p1) * 0.5 + Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-0.4, 0.4), _rng.randf_range(-0.5, 0.5)) * len * rough
			np.append(p0)
			np.append(mid)
		np.append(pts[pts.size() - 1])
		pts = np
	return pts


func _ribbon_strip(st: SurfaceTool, pts: PackedVector3Array, w0: float, w1: float) -> void:
	for i in pts.size() - 1:
		var t0 := float(i) / (pts.size() - 1)
		var t1 := float(i + 1) / (pts.size() - 1)
		var d := (pts[i + 1] - pts[i]).normalized()
		var side := d.cross(Vector3(0, 0, 1)).normalized()
		var s0 := side * lerpf(w0, w1, t0)
		var s1 := side * lerpf(w0, w1, t1)
		var q := [pts[i] - s0, pts[i] + s0, pts[i + 1] - s1, pts[i + 1] + s1]
		var u := [Vector2(0, t0), Vector2(1, t0), Vector2(0, t1), Vector2(1, t1)]
		for k in [0, 2, 1, 1, 2, 3]:
			st.set_uv(u[k])
			st.add_vertex(q[k])
