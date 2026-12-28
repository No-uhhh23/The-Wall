extends Node3D
## The marble fountain in Lily's court: three cranes with lifted wings under two
## open lilies and a bud the water springs from. The stone comes from
## tools/garden/fountain.py; this puts it up and lets the water run:
##   over the bud in a thin bell, into the upper flower, over its petals into the
##   lower one, over those into the basin, and out of the cranes' bills.
## Its middle, at ground level, is this node's origin. Nothing in here runs on the
## processor once it stands: the water moves in its shaders, by plant_wind's clock.

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const MODELS := "res://models/garden/"
const SHEETS := "res://art/textures/garden/"
const G := 9.81
const FLOOR_Y := 0.055

static var _marble := {}

var marks: Dictionary              # where the sculptor left lips, bills and rims
var _glowing: Array[ShaderMaterial] = []
var _mist: ShaderMaterial
var _lamp: OmniLight3D
var _drops: Array[Vector4] = []    # what falls into the basin: x, z, strength, width


## The marble of one sheet ("fountain", "court"). Its own copy with `wet`: stone that stands in water.
static func marble(sheet: String, wet := false) -> ShaderMaterial:
	if _marble.has(sheet) and not wet:
		return _marble[sheet]
	var m := ShaderMaterial.new()
	m.shader = preload("res://art/shaders/garden_marble.gdshader")
	m.set_shader_parameter("normal_tex", load(SHEETS + sheet + "_normal.webp"))
	m.set_shader_parameter("mask_tex", load(SHEETS + sheet + "_mask.webp"))
	if not wet:
		_marble[sheet] = m
	return m


func build() -> void:
	name = "Fountain"
	marks = JSON.parse_string(FileAccess.get_file_as_string(MODELS + "fountain.json"))
	_stone()
	await Pace.rest("fountain: stone")
	_water()
	await Pace.rest("fountain: water")
	_falls()
	await Pace.rest("fountain: falls")
	_spray()
	_collide()
	_lamp = OmniLight3D.new()
	_lamp.light_color = Color(0.42, 0.90, 0.95)
	_lamp.omni_range = 5.5
	_lamp.light_energy = 0.0
	_lamp.position.y = 0.95
	_lamp.distance_fade_enabled = true
	_lamp.distance_fade_begin = 35.0
	_lamp.distance_fade_length = 10.0
	_lamp.visible = false
	add_child(_lamp)
	var s := AudioStreamPlayer3D.new()
	s.name = "Sound"
	var stream: AudioStreamOggVorbis = load("res://audio/garden/fountain.ogg")
	stream.loop = true
	s.stream = stream
	s.bus = &"Ambience" if AudioServer.get_bus_index("Ambience") >= 0 else &"Master"
	s.volume_db = -11.0
	s.unit_size = 4.0
	s.max_distance = 26.0
	s.attenuation_filter_cutoff_hz = 6000.0
	s.position.y = 0.9
	s.autoplay = true
	add_child(s)
	set_night(WorldTime.night_amount())


## 0 by day .. 1 in the night: the lamps under the water.
func set_night(n: float) -> void:
	var on := smoothstep(0.25, 0.9, n)
	for m in _glowing:
		m.set_shader_parameter("glow", on)
	if _mist:
		_mist.set_shader_parameter("sun", 1.0 - n)
		_mist.set_shader_parameter("to_sun", WorldTime.sun_direction())
	if _lamp:
		_lamp.visible = on > 0.01
		_lamp.light_energy = 1.5 * on


func _stone() -> void:
	var mat := marble("fountain", true)
	mat.set_shader_parameter("water_y", global_position.y + float(marks.pool))
	mat.set_shader_parameter("ground_y", global_position.y)
	mat.set_shader_parameter("glow_at", global_position + Vector3(0, float(marks.pool), 0))
	_glowing.append(mat)
	var f := MeshInstance3D.new()
	f.name = "Carving"
	f.mesh = load(MODELS + "fountain.res")
	f.material_override = mat
	f.visibility_range_end = 220.0
	add_child(f)
	var mm := MultiMesh.new()              # a quarter of the basin, four times round
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true                   # (see Herbs.commit)
	mm.mesh = load(MODELS + "basin.res")
	mm.instance_count = 4
	for k in 4:
		mm.set_instance_transform(k, Transform3D(Basis(Vector3.UP, -k * PI * 0.5), Vector3.ZERO))
		mm.set_instance_color(k, Color.WHITE)
	var b := MultiMeshInstance3D.new()
	b.name = "Basin"
	b.multimesh = mm
	b.material_override = mat
	b.visibility_range_end = 220.0
	add_child(b)


## How far out the basin's inner edge is at angle a (eight lobes).
func _edge(a: float) -> float:
	var t := fposmod(a / TAU * 8.0, 1.0) * 12.0
	var e: Array = marks.edge
	return lerpf(e[int(t)], e[mini(int(t) + 1, 12)], t - int(t))


func _disc(radius: Callable, y: float, rings: int, around: int, mat: Material, label: String) -> MeshInstance3D:
	var v := PackedVector3Array([Vector3.ZERO])
	var idx := PackedInt32Array()
	for r in range(1, rings + 1):
		for k in around:
			var a := TAU * k / around
			v.append(Vector3(cos(a), 0, sin(a)) * float(radius.call(a)) * sqrt(float(r) / rings))
	for k in around:
		idx.append_array([0, 1 + k, 1 + (k + 1) % around])
		for r in range(1, rings):
			var i := 1 + (r - 1) * around
			var j := i + around
			idx.append_array([i + k, j + k, j + (k + 1) % around, i + k, j + (k + 1) % around, i + (k + 1) % around])
	var n := PackedVector3Array()
	n.resize(v.size())
	n.fill(Vector3.UP)
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	m.surface_set_name(0, label)
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.position.y = y
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 160.0
	add_child(mi)
	return mi


func _surface(drops: Array[Vector4], ripple: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://art/shaders/fountain_pool.gdshader")
	m.set_shader_parameter("drop_count", drops.size())
	m.set_shader_parameter("drops", drops)
	m.set_shader_parameter("ripple", ripple)
	_glowing.append(m)
	return m


func _water() -> void:
	var floor_mat := ShaderMaterial.new()
	floor_mat.shader = preload("res://art/shaders/fountain_floor.gdshader")
	floor_mat.set_shader_parameter("centre", global_position)
	_glowing.append(floor_mat)
	_disc(func(_a: float) -> float: return 2.52, FLOOR_Y, 1, 48, floor_mat, "mosaic").name = "PoolFloor"
	for lip: Array in marks.lip1:
		var at := _landing(lip, float(marks.pool))
		_drops.append(Vector4(at.x, at.z, 1.0, 0.13))
	for k in 3:
		var at := _jet(k, 1.0)
		_drops.append(Vector4(at.x, at.z, 0.7, 0.09))
	_disc(func(a: float) -> float: return _edge(a) + 0.03, float(marks.pool), 5, 96, _surface(_drops, 1.0), "garden_water").name = "Pool"
	var into: Array[Vector4] = []
	for lip: Array in marks.lip2:
		var at := _landing(lip, float(marks.bowl1))
		into.append(Vector4(at.x, at.z, 0.7, 0.07))
	_disc(func(_a: float) -> float: return 0.885, float(marks.bowl1) + 0.013, 2, 40, _surface(into, 1.3), "bowl").name = "Bowl1"
	var bell: Array[Vector4] = []
	for k in 6:
		bell.append(Vector4(cos(TAU * k / 6.0) * 0.27, sin(TAU * k / 6.0) * 0.27, 0.55, 0.05))
	_disc(func(_a: float) -> float: return 0.50, float(marks.bowl2) + 0.004, 2, 32, _surface(bell, 1.5), "bowl").name = "Bowl2"


static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


const LEAVES := 0.85          # m/s, how fast the water leaves a petal's tip


## Where a film that leaves the tip of `lip` comes down on height y.
func _landing(lip: Array, y: float) -> Vector3:
	var tip := _v(lip[-1])
	var way := (tip - _v(lip[-2])).normalized() * LEAVES
	var t := (way.y + sqrt(way.y * way.y + 2.0 * G * (tip.y - y))) / G
	return tip + way * t + Vector3(0, -0.5 * G * t * t, 0)


## A crane's jet, 0 at the bill .. 1 on the water.
func _jet(k: int, part: float) -> Vector3:
	var way := _v(marks["way%d" % k])
	way = Vector3(way.x, 0, way.z).normalized()
	var from := _v(marks["bill%d" % k]) - way * 0.066      # (just inside the bill)
	way = way * 0.80 + Vector3(0, 1.75, 0)
	var t := (way.y + sqrt(way.y * way.y + 2.0 * G * (from.y - float(marks.pool)))) / G * part
	return from + way * t + Vector3(0, -0.5 * G * t * t, 0)


class Sheets:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var tan := PackedFloat32Array()
	var uv := PackedVector2Array()
	var c := PackedColorArray()
	var idx := PackedInt32Array()

	func point(p: Vector3, nrm: Vector3, side: Vector3, x: float, t: float, fell: float, thick: float, id: float) -> void:
		v.append(p)
		n.append(nrm)
		tan.append_array([side.x, side.y, side.z, 1.0])
		uv.append(Vector2(x, t))
		c.append(Color(fell, thick, id, 1.0))

	func weave(from: int, rows: int, cols: int) -> void:
		for r in rows - 1:
			for k in cols - 1:
				var a := from + r * cols + k
				idx.append_array([a, a + 1, a + cols, a + 1, a + cols + 1, a + cols])

	func mesh() -> ArrayMesh:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = n
		a[Mesh.ARRAY_TANGENT] = tan
		a[Mesh.ARRAY_TEX_UV] = uv
		a[Mesh.ARRAY_COLOR] = c
		a[Mesh.ARRAY_INDEX] = idx
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		return m


func _falls() -> void:
	var s := Sheets.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for lip: Array in marks.lip1:
		_film(s, lip, float(marks.pool), rng.randf_range(0.20, 0.25), 0.12, rng.randf())
	for lip: Array in marks.lip2:
		_film(s, lip, float(marks.bowl1), rng.randf_range(0.12, 0.15), 0.07, rng.randf())
	_bell(s)
	for k in 3:
		_spout(s, k, rng.randf())
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://art/shaders/fountain_fall.gdshader")
	mat.render_priority = 1                 # after the pools they fall into
	_glowing.append(mat)
	var mi := MeshInstance3D.new()
	mi.name = "Falls"
	mi.mesh = s.mesh()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 90.0
	add_child(mi)


## Over a petal, off its tip and down to height y: a sheet that pulls itself together and then breaks.
func _film(s: Sheets, lip: Array, y: float, wide: float, thin: float, id: float) -> void:
	const COLS := 7
	const DROP := 12
	var from := s.v.size()
	var out := _v(lip[-1])
	out = Vector3(out.x, 0, out.z).normalized()
	var side := Vector3(-out.z, 0, out.x)
	var pts: Array[Vector3] = []
	var when: Array[float] = []
	var t := 0.0
	for i in range(2, lip.size()):
		var p := _v(lip[i])
		if i > 2:
			t += p.distance_to(pts[-1]) / lerpf(0.28, LEAVES, float(i - 2) / (lip.size() - 3))
		pts.append(p)
		when.append(t)
	var over := pts.size()
	var tip := pts[-1]
	var way := (tip - pts[-2]).normalized() * LEAVES
	var land := (way.y + sqrt(way.y * way.y + 2.0 * G * (tip.y - y))) / G
	for i in range(1, DROP + 1):
		var q := land * i / DROP
		pts.append(tip + way * q + Vector3(0, -0.5 * G * q * q, 0))
		when.append(t + q)
	for i in pts.size():
		var along := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var up := side.cross(along).normalized()
		if up.dot(out + Vector3.UP * 0.5) < 0.0:
			up = -up
		var on := float(i) / (over - 1)
		var down := clampf(float(i - over + 1) / DROP, 0.0, 1.0)
		var half := (wide * smoothstep(-0.25, 0.45, on) * (1.0 - 0.38 * smoothstep(0.6, 1.0, on)) if i < over else lerpf(wide * 0.62, thin, sqrt(down)) + 0.05 * down * down) * 0.5
		for k in COLS:
			var x := float(k) / (COLS - 1)
			var b := x * 2.0 - 1.0
			var lift := 0.007 * (1.0 - b * b) + 0.002 if i < over else 0.007 + (1.0 - b * b) * half * 0.35
			s.point(pts[i] + side * half * b + up * lift, (up + side * b * 0.5).normalized(), side, x, when[i], down * 0.92,
				smoothstep(0.0, 0.3, on) if i < over else 1.0, id)
	s.weave(from, pts.size(), COLS)


## The thin glass bell over the bud.
func _bell(s: Sheets) -> void:
	const AROUND := 60
	const ROWS := 18
	var top := _v(marks.jet)
	var y := float(marks.bowl2)
	const UP := 2.15
	const OUT := 0.40
	var land := (UP + sqrt(UP * UP + 2.0 * G * (top.y - y))) / G
	var from := s.v.size()
	for i in ROWS + 1:
		var part := float(i) / ROWS
		var t := land * part
		for k in AROUND + 1:
			var a := TAU * k / AROUND
			var d := Vector3(cos(a), 0, sin(a))
			var lobe := 1.0 + 0.07 * cos(a * 6.0) * part
			var p := top + d * (0.022 + OUT * t) * lobe + Vector3(0, UP * t - 0.5 * G * t * t, 0)
			var along := (d * OUT + Vector3(0, UP - G * t, 0)).normalized()
			var side := Vector3(-d.z, 0, d.x)
			s.point(p, (along.cross(side)).normalized() * -1.0, side, absf(fposmod(k * 7.0 / AROUND, 2.0) - 1.0) if k < AROUND else absf(fposmod(7.0, 2.0) - 1.0), t, smoothstep(0.35, 1.0, part) * 0.8, 0.9, 0.31)
	s.weave(from, ROWS + 1, AROUND + 1)


func _spout(s: Sheets, k: int, id: float) -> void:
	const COLS := 7
	const ROWS := 20
	var from := s.v.size()
	var out := _jet(k, 1.0) - _jet(k, 0.0)
	out = Vector3(out.x, 0, out.z).normalized()
	var side := Vector3(-out.z, 0, out.x)
	for i in ROWS + 1:
		var part := float(i) / ROWS
		var p := _jet(k, part)
		var along := (_jet(k, part + 0.02) - _jet(k, part - 0.02)).normalized()
		var up := side.cross(along).normalized()
		var r := lerpf(0.009, 0.026, part)
		for c in COLS:
			var a := TAU * c / (COLS - 1)
			var d := side * cos(a) + up * sin(a)
			s.point(p + d * r, d, along.cross(d), absf(float(c) / (COLS - 1) * 2.0 - 1.0), 0.65 * part, smoothstep(0.3, 1.0, part) * 0.95, 1.0, id)
	s.weave(from, ROWS + 1, COLS)


func _spray() -> void:
	var where := PackedVector3Array()
	for d in _drops:
		for k in 4:
			var a := TAU * k / 4.0 + d.x
			where.append(Vector3(d.x + cos(a) * d.w * 0.35, float(marks.pool) + 0.01, d.y + sin(a) * d.w * 0.35))
	for lip: Array in marks.lip2:
		where.append(_landing(lip, float(marks.bowl1) + 0.02))
	for k in 10:
		var a := TAU * k / 10.0
		where.append(Vector3(cos(a) * 0.27, float(marks.bowl2) + 0.02, sin(a) * 0.27))
	var im := Image.create(where.size(), 1, false, Image.FORMAT_RGBF)
	for i in where.size():
		im.set_pixel(i, 0, Color(where[i].x, where[i].y, where[i].z))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_POINTS
	pm.emission_point_texture = ImageTexture.create_from_image(im)
	pm.emission_point_count = where.size()
	pm.direction = Vector3.UP
	pm.spread = 38.0
	pm.initial_velocity_min = 0.5
	pm.initial_velocity_max = 1.7
	pm.gravity = Vector3(0, -G, 0)
	pm.scale_min = 0.35
	pm.scale_max = 1.0
	var p := GPUParticles3D.new()
	p.name = "Drops"
	p.amount = 190
	p.lifetime = 0.36
	p.randomness = 0.6
	p.process_material = pm
	p.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
	p.visibility_aabb = AABB(Vector3(-3, 0, -3), Vector3(6, 4, 6))
	p.visibility_range_end = 30.0
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var q := QuadMesh.new()
	q.size = Vector2(0.013, 0.024)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://art/shaders/fountain_spray.gdshader")
	mat.render_priority = 2
	_glowing.append(mat)
	q.material = mat
	p.draw_pass_1 = q
	add_child(p)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var card := QuadMesh.new()
	mm.mesh = card
	mm.instance_count = 14
	for i in 14:
		var a := i * 2.4
		var r := 0.8 + 1.1 * fposmod(i * 0.618, 1.0)
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * (0.9 + 0.5 * fposmod(i * 0.37, 1.0))), Vector3(cos(a) * r, 0.65 + 0.35 * fposmod(i * 0.53, 1.0), sin(a) * r)))
		mm.set_instance_color(i, Color.WHITE)
	_mist = ShaderMaterial.new()
	_mist.shader = mat.shader
	_mist.render_priority = 3
	_mist.set_shader_parameter("haze", 0.085)
	_glowing.append(_mist)
	var mi := MultiMeshInstance3D.new()
	mi.name = "Mist"
	mi.multimesh = mm
	mi.material_override = _mist
	mi.custom_aabb = AABB(Vector3(-3, 0, -3), Vector3(6, 3, 6))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 40.0
	add_child(mi)


func _collide() -> void:
	var body := StaticBody3D.new()
	body.name = "Stone"
	add_child(body)
	const SIDES := 24
	for k in SIDES:
		var a := TAU * (k + 0.5) / SIDES
		var r := _edge(a) + 0.19
		var b := BoxShape3D.new()
		b.size = Vector3(0.40, float(marks.rim) + 0.3, TAU * (r + 0.2) / SIDES + 0.02)
		_shape(body, b, Transform3D(Basis(Vector3.UP, -a), Vector3(cos(a) * r, float(marks.rim) * 0.5 - 0.15, sin(a) * r)))
	var stem := CylinderShape3D.new()
	stem.radius = 0.32
	stem.height = 3.2
	_shape(body, stem, Transform3D(Basis(), Vector3(0, 1.5, 0)))
	var flower := CylinderShape3D.new()
	flower.radius = 0.9
	flower.height = 0.35
	_shape(body, flower, Transform3D(Basis(), Vector3(0, 1.4, 0)))
	for k in 3:
		var bill := _v(marks["bill%d" % k])
		var d := Vector3(bill.x, 0, bill.z).normalized()
		var c := CylinderShape3D.new()
		c.radius = 0.16
		c.height = 1.3
		_shape(body, c, Transform3D(Basis(), d * 1.42 + Vector3(0, 0.65, 0)))


func _shape(body: StaticBody3D, s: Shape3D, at: Transform3D) -> void:
	var c := CollisionShape3D.new()
	c.shape = s
	c.transform = at
	body.add_child(c)
