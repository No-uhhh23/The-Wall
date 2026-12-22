extends Node3D
## The scene behind the character select: the chosen class's homeland (one of
## the loading paintings) behind a weathered crag the character stands on,
## with light and drifting motes to match. show_class() crossfades.
##
## One full-screen pass, one light with a shadow and ~50 motes. The paintings
## are read on loader threads; a class whose painting isn't in yet keeps the
## last one on screen until it is.
##
## No class_name on purpose: preload it (see saves_panel.gd).

const SHADER := "res://art/title/select_backdrop.gdshader"
const DIR := "res://art/loading/"
## painting, sun = colour of the key light, fill = ambient, rock = the crag,
## top = lichen, moss or snow on it,
## mote = colour, rise = where motes drift, size in metres.
const SETS := {
	"shadow": {"painting": "shimmer_prism", "sun": Color(0.86, 0.8, 1.0), "fill": Color(0.5, 0.42, 0.72),
		"rock": Color(0.24, 0.21, 0.31), "top": Color(0.34, 0.27, 0.46), "mote": Color(0.72, 0.5, 1.0), "rise": Vector3(0.05, 0.16, 0), "size": 0.022},
	"life": {"painting": "deepwood_fireflies", "sun": Color(1.0, 0.98, 0.88), "fill": Color(0.47, 0.53, 0.46),
		"rock": Color(0.25, 0.27, 0.22), "top": Color(0.22, 0.32, 0.1), "mote": Color(0.85, 1.0, 0.4), "rise": Vector3(0.06, 0.05, 0), "size": 0.028},
	"metal": {"painting": "frostpeak_aurora", "sun": Color(0.84, 0.95, 1.0), "fill": Color(0.38, 0.55, 0.64),
		"rock": Color(0.3, 0.34, 0.4), "top": Color(0.72, 0.8, 0.9), "mote": Color(0.9, 0.97, 1.0), "rise": Vector3(0.12, -0.3, 0), "size": 0.018},
	"water": {"painting": "mirefen_waters", "sun": Color(1.0, 0.88, 0.9), "fill": Color(0.52, 0.45, 0.68),
		"rock": Color(0.27, 0.25, 0.34), "top": Color(0.24, 0.32, 0.36), "mote": Color(0.6, 0.85, 1.0), "rise": Vector3(0.04, 0.1, 0), "size": 0.022},
	"dragon": {"painting": "ashen_embers", "sun": Color(1.0, 0.8, 0.62), "fill": Color(0.56, 0.34, 0.28),
		"rock": Color(0.24, 0.17, 0.15), "top": Color(0.34, 0.16, 0.1), "mote": Color(1.0, 0.45, 0.14), "rise": Vector3(0.12, 0.42, 0), "size": 0.02},
	"apothecary": {"painting": "verdant_petals", "sun": Color(1.0, 0.97, 0.86), "fill": Color(0.56, 0.63, 0.66),
		"rock": Color(0.42, 0.4, 0.35), "top": Color(0.34, 0.45, 0.14), "mote": Color(1.0, 0.72, 0.82), "rise": Vector3(0.22, -0.16, 0), "size": 0.03},
}
const FADE := 0.9

var _mat: ShaderMaterial
var _rock: ShaderMaterial
var _env: Environment
var _sun: DirectionalLight3D
var _rim: OmniLight3D
var _motes: CPUParticles3D
var _mote_mat: StandardMaterial3D
var _want := ""        # class to show once its painting is in
var _shown := ""
var _mix := 1.0
var _look := Vector2.ZERO
var _from := {}        # light colours the fade starts from
var _to := {}
## 0 = whole figure, 1 = face: the painting comes closer with the camera.
var closeness := 0.0


func _ready() -> void:
	for id: String in SETS:
		ResourceLoader.load_threaded_request(_path(id))
	var we := WorldEnvironment.new()
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color(0.03, 0.03, 0.05)
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_energy = 0.3
	_env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	we.environment = _env
	add_child(we)

	_mat = ShaderMaterial.new()
	_mat.shader = load(SHADER)
	_mat.render_priority = -100
	var quad := MeshInstance3D.new()
	quad.name = "Painting"
	var qm := QuadMesh.new()
	quad.mesh = qm
	quad.material_override = _mat
	quad.extra_cull_margin = 10000.0
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(quad)

	_sun = DirectionalLight3D.new()
	_sun.rotation_degrees = Vector3(-32, 158, 0)
	_sun.light_energy = 0.26   # more burns skin and white cloth out (linear tones)
	_sun.shadow_enabled = true
	_sun.directional_shadow_max_distance = 12.0
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	add_child(_sun)
	_rim = OmniLight3D.new()
	_rim.position = Vector3(0.8, 2.0, 1.5)
	_rim.omni_range = 5.0
	_rim.light_energy = 0.4
	add_child(_rim)

	_rock = ShaderMaterial.new()
	_rock.shader = load("res://art/title/select_crag.gdshader")
	var crag := MeshInstance3D.new()
	crag.name = "Crag"
	crag.mesh = _crag_mesh()
	crag.material_override = _rock
	add_child(crag)
	_motes = _make_motes()
	add_child(_motes)


func _path(id: String) -> String:
	return DIR + String(SETS[id].painting) + ".jpg"


func show_class(id: String) -> void:
	_want = id if SETS.has(id) else "shadow"
	if _shown == "":
		_swap()   # the first one is waited for: never an empty screen


func _swap() -> void:
	var p := _path(_want)
	var tex := ResourceLoader.load_threaded_get(p) as Texture2D \
			if ResourceLoader.load_threaded_get_status(p) in [ResourceLoader.THREAD_LOAD_LOADED, ResourceLoader.THREAD_LOAD_IN_PROGRESS] \
			else load(p) as Texture2D
	if tex == null:
		_shown = _want
		return
	_kept[p] = tex
	var old: Variant = _mat.get_shader_parameter("to_tex")
	_mat.set_shader_parameter("from_tex", old if old else tex)
	_mat.set_shader_parameter("to_tex", tex)
	_mat.set_shader_parameter("tex_aspect", float(tex.get_width()) / tex.get_height())
	var s: Dictionary = SETS[_want]
	_from = _to if not _to.is_empty() else s
	if _mix < 1.0 and _shown != "":
		_from = _blend(_mix)
	_to = s
	_mix = 0.0 if _shown != "" else 1.0
	_shown = _want
	_mote_mat.albedo_color = s.mote
	_motes.direction = (s.rise as Vector3).normalized()
	_motes.initial_velocity_min = (s.rise as Vector3).length() * 0.6
	_motes.initial_velocity_max = (s.rise as Vector3).length() * 1.4
	_motes.scale_amount_min = float(s.size) * 0.4
	_motes.scale_amount_max = float(s.size)
	_motes.restart()
	_light(1.0 if _mix >= 1.0 else 0.0)


var _kept := {}   # paintings stay in memory while the screen is open


func _blend(k: float) -> Dictionary:
	var out := {}
	for c in ["sun", "fill", "rock", "top"]:
		out[c] = (_from[c] as Color).lerp(_to[c], k)
	return out


func _light(k: float) -> void:
	var c := _blend(k)
	_sun.light_color = c.sun
	_env.ambient_light_color = c.fill
	_rock.set_shader_parameter("base_color", c.rock)
	_rock.set_shader_parameter("top_color", c.top)


func set_accent(c: Color) -> void:
	_rim.light_color = c


func _process(delta: float) -> void:
	if _want != _shown and _mix > 0.35:
		var p := _path(_want)
		if _kept.has(p) or ResourceLoader.load_threaded_get_status(p) != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			_swap()
	if _mix < 1.0:
		_mix = minf(_mix + delta / FADE, 1.0)
		_light(smoothstep(0.0, 1.0, _mix))
	_mat.set_shader_parameter("mix_amount", _mix)
	var r := get_viewport().get_visible_rect().size
	if r.y > 0.0:
		var m := (get_viewport().get_mouse_position() / r - Vector2(0.5, 0.5)) * 2.0
		_look = _look.lerp(m.clampf(-1.0, 1.0), 1.0 - exp(-1.6 * delta))
		_mat.set_shader_parameter("rect_aspect", r.x / r.y)
	_mat.set_shader_parameter("look", _look)
	_mat.set_shader_parameter("zoom", 1.08 + closeness * 0.12)
	_mat.set_shader_parameter("shade", 1.0 - closeness * 0.15)


## A weathered outcrop rising out of the bottom of the frame: a worn, nearly
## flat top with an uneven lip and broken sides that step out in ledges.
## The fine relief is the shader's.
static func _crag_mesh() -> ArrayMesh:
	var n := FastNoiseLite.new()
	n.seed = 11
	n.frequency = 0.9
	var around := 128
	var rings := 72
	var side := Curve2D.new()   # x = radius, y = height, from the middle of the top down
	for p in [[0.0, 0.0], [0.7, 0.0], [0.94, -0.02], [1.04, -0.1], [1.05, -0.24], [1.2, -0.31], [1.3, -0.4], [1.31, -0.62],
			[1.46, -0.7], [1.62, -0.84], [1.66, -1.2], [1.95, -1.4], [2.1, -2.2]]:
		side.add_point(Vector2(p[0], p[1]))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in rings + 1:
		var at := side.sample_baked(side.get_baked_length() * r / rings)
		var rough := smoothstep(0.55, 1.05, at.x)
		for a in around:
			var ang := TAU * a / around
			var d := Vector3(cos(ang), 0, sin(ang))
			# lobes shared by every height make buttresses; the rest breaks the ledges up
			var lobe := n.get_noise_2d(d.x * 1.7, d.z * 1.7) * 0.45 + n.get_noise_2d(d.x * 4.5 + 5.0, d.z * 4.5) * 0.2
			var own := n.get_noise_3d(d.x * 3.4 * at.x, at.y * 5.0, d.z * 3.4 * at.x)
			var tilt := n.get_noise_2d(d.x * 1.4 + 30.0, d.z * 1.4) * 0.3
			st.add_vertex(d * at.x * (1.0 + (lobe + own * 0.3) * rough)
					+ Vector3(0, at.y + (tilt + own * 0.12) * rough * smoothstep(0.8, 1.3, at.x) + own * 0.02 * rough, 0))
	for r in rings:
		for a in around:
			var i := r * around + a
			var j := r * around + (a + 1) % around
			for k in [i + around, i, j + around, i, j, j + around]:
				st.add_index(k)
	st.generate_normals()
	return st.commit()


func _make_motes() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Motes"
	p.position = Vector3(0, 1.1, 0.2)
	p.amount = 54
	p.lifetime = 7.0
	p.preprocess = 7.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(2.4, 1.3, 1.4)
	p.spread = 35.0
	p.gravity = Vector3.ZERO
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 0))
	ramp.set_color(1, Color(1, 1, 1, 0))
	ramp.add_point(0.25, Color(1, 1, 1, 0.9))
	ramp.add_point(0.7, Color(1, 1, 1, 0.6))
	p.color_ramp = ramp
	var qm := QuadMesh.new()
	_mote_mat = StandardMaterial3D.new()
	_mote_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mote_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mote_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_mote_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	_mote_mat.billboard_keep_scale = true
	_mote_mat.vertex_color_use_as_albedo = true
	_mote_mat.albedo_texture = TitleBackdrop._soft_dot()
	qm.material = _mote_mat
	p.mesh = qm
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p
