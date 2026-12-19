class_name WallStorm
extends Node3D
## The storm that never leaves the Wall's crest: stacked sheets of dark cloud
## that hug the face and hang out over the forest, and lightning that strikes
## the crest every few seconds (bolt, flash light, cloud flash).
## Emits `lightning(world_pos, strength)` so the ambience can play thunder.

signal lightning(world_pos: Vector3, strength: float)

const SH_CLOUD := preload("res://scenes/wall/materials/wall_cloud.gdshader")
const SH_BOLT := preload("res://scenes/wall/materials/wall_bolt.gdshader")

var shape: WallShape
var _rng := RandomNumberGenerator.new()
var _cloud_mats: Array[ShaderMaterial] = []
var _cloud_base := {}   # material -> [cloud_color, lit_color] at full daylight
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
	# [bottom y, top y, out from the face, darkness]
	var layers := [
		[h * 0.62, h * 0.95, 25.0, 0.95],
		[h * 0.7, h * 1.08, 70.0, 0.85],
		[h * 0.78, h * 1.18, 130.0, 0.75],
		[h * 0.86, h * 1.28, 210.0, 0.65],
		[h * 0.95, h * 1.35, 320.0, 0.55],
	]
	for i in layers.size():
		var L: Array = layers[i]
		var m := ShaderMaterial.new()
		m.shader = SH_CLOUD
		var dark: float = L[3]
		m.set_shader_parameter("cloud_color", Color(0.17, 0.16, 0.21).lerp(Color(0.3, 0.3, 0.36), 1.0 - dark))
		m.set_shader_parameter("lit_color", Color(0.38, 0.36, 0.45).lerp(Color(0.55, 0.55, 0.6), 1.0 - dark))
		m.set_shader_parameter("density", 0.95)
		m.set_shader_parameter("coverage", 0.36 + i * 0.03)
		m.set_shader_parameter("scale", 0.0045 - i * 0.0004)
		m.set_shader_parameter("drift", Vector2(0.012 + i * 0.004, 0.002) * (1.0 if i % 2 == 0 else -1.0))
		m.set_shader_parameter("edge_fade", 0.22)
		m.set_shader_parameter("near_fade", 80.0)
		_cloud_mats.append(m)
		var mi := MeshInstance3D.new()
		mi.name = "Cloud%d" % i
		mi.mesh = ribbon(shape, -shape.half_extent, shape.half_extent, 24.0, L[0], L[1], L[2], 0.0, 12)
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	# A low, ragged ceiling hanging out over the forest.
	var deck := ShaderMaterial.new()
	deck.shader = SH_CLOUD
	deck.set_shader_parameter("cloud_color", Color(0.2, 0.19, 0.24))
	deck.set_shader_parameter("lit_color", Color(0.42, 0.4, 0.48))
	deck.set_shader_parameter("density", 0.9)
	deck.set_shader_parameter("coverage", 0.4)
	deck.set_shader_parameter("scale", 0.0035)
	deck.set_shader_parameter("drift", Vector2(0.01, 0.008))
	deck.set_shader_parameter("near_fade", 80.0)
	_cloud_mats.append(deck)
	var dmi := MeshInstance3D.new()
	dmi.name = "CloudDeck"
	dmi.mesh = _deck_mesh(h * 0.9, 420.0)
	dmi.material_override = deck
	dmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(dmi)

	_bolt_mat = ShaderMaterial.new()
	_bolt_mat.shader = SH_BOLT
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


func _deck_mesh(y: float, reach: float) -> ArrayMesh:
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	var nx := 60
	var nz := 8
	for j in nz + 1:
		var v := float(j) / nz
		for i in nx + 1:
			var u := float(i) / nx
			var x := lerpf(-shape.half_extent, shape.half_extent, u)
			var face_z := shape.bend(x) + shape.lean(x, y)
			# Sags as it reaches out, like a heavy brow.
			verts.append(Vector3(x, y - v * v * 140.0, face_z - 20.0 + v * reach))
			uvs.append(Vector2(u, v))
	for j in nz:
		for i in nx:
			var a := j * (nx + 1) + i
			idx.append_array([a, a + nx + 1, a + 1, a + 1, a + nx + 1, a + nx + 2])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


## Scales the storm to the scene's light: brightness 1 = day, ~0.1 = night.
func set_light(brightness: float, haze: Color) -> void:
	for m in _cloud_mats:
		if not _cloud_base.has(m):
			_cloud_base[m] = [m.get_shader_parameter("cloud_color"), m.get_shader_parameter("lit_color")]
		var b: Array = _cloud_base[m]
		m.set_shader_parameter("cloud_color", (b[0] as Color) * brightness)
		m.set_shader_parameter("lit_color", (b[1] as Color) * brightness)
		m.set_shader_parameter("haze_color", haze)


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
		_bolt_mat.set_shader_parameter("intensity", f)
		_flash_light.light_energy = f * 9.0
		for m in _cloud_mats:
			m.set_shader_parameter("flash", f)
		if _flash_t > 0.7:
			_flash_t = -1.0
			_bolt.visible = false
			_flash_light.light_energy = 0.0
			for m in _cloud_mats:
				m.set_shader_parameter("flash", 0.0)


## Lightning strikes somewhere along the crest.
func strike() -> void:
	var x := _rng.randf_range(-700.0, 700.0)
	if _rng.randf() < 0.45:
		x = _rng.randf_range(-260.0, 260.0)   # often right over the outpost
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
	for m in _cloud_mats:
		m.set_shader_parameter("flash_pos", to_global(_flash_pos))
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
