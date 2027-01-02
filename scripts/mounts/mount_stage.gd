extends Node3D
## Where the Stables show a mount: the animal itself on an outcrop of its own
## country, with that country behind it (art/mounts/<id>.webp) and the light,
## weather and air that belong there. MountShop puts this in a viewport.
##
##     stage.show_mount(mount)       a MountCatalog entry; fades over from the last
##     stage.turn(d) / lift(d) / zoom(d)     the player's hand on it
##
## Paintings and bodies are read on loader threads, the chosen one first and its
## neighbours after it (`ahead`). Until one is in, the last stays on screen.
##
## No class_name on purpose: preload it.

const DIR := "res://art/mounts/"
const FADE := 0.8
## deep = darkens the animal's paint, grass = how thick it grows, cover = how much of the rock lies under grass, snow or sand, sun = colour of the key light, from = where it stands (degrees: height, round
## from the camera's right), fill = light of the sky, back = the light behind the
## animal that draws its outline, rock and top = the outcrop and what grows on
## it, air = the haze at its foot, mote = what drifts by (colour, way, size, how many).
const SETS := {
	"pony": {"grass": 1.0, "cover": 0.95, "sun": Color(1.0, 0.90, 0.70), "from": Vector2(34, 30), "fill": Color(0.55, 0.64, 0.72), "back": Color(1.0, 0.86, 0.55),
		"rock": Color(0.34, 0.33, 0.28), "top": Color(0.20, 0.33, 0.08), "air": Color(0.62, 0.66, 0.45), "mote": [Color(1.0, 0.95, 0.7), Vector3(0.25, 0.05, 0), 0.030, 50]},
	"courser": {"grass": 0.5, "cover": 0.60, "sun": Color(1.0, 0.80, 0.62), "from": Vector2(28, 40), "fill": Color(0.60, 0.50, 0.66), "back": Color(1.0, 0.70, 0.52),
		"rock": Color(0.36, 0.28, 0.25), "top": Color(0.30, 0.30, 0.16), "air": Color(0.72, 0.52, 0.50), "mote": [Color(1.0, 0.82, 0.6), Vector3(0.3, 0.1, 0), 0.022, 50]},
	"ram": {"grass": 0.7, "cover": 0.55, "sun": Color(1.0, 0.95, 0.84), "from": Vector2(44, 35), "fill": Color(0.55, 0.62, 0.74), "back": Color(0.90, 0.95, 1.0),
		"rock": Color(0.35, 0.35, 0.36), "top": Color(0.29, 0.32, 0.14), "air": Color(0.66, 0.70, 0.76), "mote": [Color(1, 1, 1), Vector3(0.5, 0.02, 0), 0.020, 40]},
	"destrier": {"deep": 1.0, "cover": 0.25, "sun": Color(1.0, 0.62, 0.36), "from": Vector2(30, 30), "fill": Color(0.44, 0.34, 0.34), "back": Color(1.0, 0.36, 0.14),
		"rock": Color(0.18, 0.15, 0.14), "top": Color(0.24, 0.16, 0.12), "air": Color(0.34, 0.15, 0.09), "mote": [Color(1.0, 0.42, 0.12), Vector3(0.3, 0.5, 0), 0.022, 110]},
	"swiftfang": {"cover": 0.95, "sun": Color(0.72, 0.84, 1.0), "from": Vector2(46, 35), "fill": Color(0.30, 0.42, 0.54), "back": Color(0.50, 1.0, 0.82),
		"rock": Color(0.26, 0.30, 0.35), "top": Color(0.72, 0.80, 0.90), "air": Color(0.20, 0.34, 0.40), "mote": [Color(0.9, 0.97, 1.0), Vector3(0.15, -0.35, 0), 0.022, 120]},
	"cragback": {"cover": 0.85, "sun": Color(0.94, 0.98, 1.0), "from": Vector2(42, 35), "fill": Color(0.42, 0.60, 0.72), "back": Color(0.55, 0.90, 1.0),
		"rock": Color(0.34, 0.42, 0.48), "top": Color(0.78, 0.88, 0.95), "air": Color(0.55, 0.74, 0.84), "mote": [Color(1, 1, 1), Vector3(0.4, -0.15, 0), 0.018, 90]},
	"starfire": {"deep": 1.0, "grass": 0.6, "cover": 0.70, "sun": Color(0.90, 0.92, 1.0), "from": Vector2(44, 35), "fill": Color(0.44, 0.44, 0.54), "back": Color(0.66, 0.58, 1.0),
		"rock": Color(0.20, 0.20, 0.30), "top": Color(0.20, 0.27, 0.34), "air": Color(0.16, 0.15, 0.34), "mote": [Color(0.8, 0.88, 1.0), Vector3(0.05, 0.14, 0), 0.030, 90]},
	"griffin": {"grass": 0.9, "cover": 0.80, "sun": Color(1.0, 0.95, 0.82), "from": Vector2(44, 32), "fill": Color(0.58, 0.68, 0.84), "back": Color(1.0, 0.96, 0.84),
		"rock": Color(0.46, 0.43, 0.38), "top": Color(0.28, 0.38, 0.13), "air": Color(0.76, 0.82, 0.90), "mote": [Color(1, 1, 1), Vector3(0.6, 0.05, 0), 0.022, 40]},
	"drake": {"deep": 0.62, "cover": 0.15, "sun": Color(1.0, 0.78, 0.58), "from": Vector2(38, 32), "fill": Color(0.42, 0.31, 0.32), "back": Color(1.0, 0.40, 0.10),
		"rock": Color(0.27, 0.22, 0.21), "top": Color(0.34, 0.22, 0.17), "air": Color(0.30, 0.10, 0.05), "mote": [Color(1.0, 0.42, 0.10), Vector3(0.2, 0.7, 0), 0.024, 140]},
	"tideray": {"cover": 0.60, "sun": Color(0.72, 1.0, 0.96), "from": Vector2(56, 30), "fill": Color(0.24, 0.52, 0.56), "back": Color(0.45, 1.0, 0.95),
		"rock": Color(0.20, 0.32, 0.34), "top": Color(0.22, 0.46, 0.42), "air": Color(0.07, 0.30, 0.34), "mote": [Color(0.5, 1.0, 0.95), Vector3(0.08, 0.16, 0), 0.030, 110]},
	"umbrel": {"deep": 0.72, "cover": 0.35, "sun": Color(0.84, 0.80, 1.0), "from": Vector2(46, 35), "fill": Color(0.34, 0.29, 0.52), "back": Color(0.74, 0.55, 1.0),
		"rock": Color(0.17, 0.15, 0.23), "top": Color(0.24, 0.19, 0.34), "air": Color(0.17, 0.11, 0.30), "mote": [Color(0.78, 0.6, 1.0), Vector3(0.05, 0.14, 0), 0.026, 80]},
	"hoarking": {"cover": 1.00, "sun": Color(1.0, 0.90, 0.88), "from": Vector2(36, 32), "fill": Color(0.52, 0.58, 0.76), "back": Color(1.0, 0.82, 0.84),
		"rock": Color(0.42, 0.45, 0.52), "top": Color(0.84, 0.88, 0.95), "air": Color(0.80, 0.76, 0.84), "mote": [Color(1, 1, 1), Vector3(0.35, -0.25, 0), 0.020, 120]},
	"azkar": {"cover": 0.90, "sun": Color(1.0, 0.72, 0.48), "from": Vector2(28, 32), "fill": Color(0.54, 0.38, 0.38), "back": Color(1.0, 0.45, 0.20),
		"rock": Color(0.42, 0.22, 0.14), "top": Color(0.52, 0.30, 0.18), "air": Color(0.60, 0.26, 0.13), "mote": [Color(1.0, 0.72, 0.45), Vector3(0.9, 0.05, 0), 0.018, 110]},
	"aldervane": {"grass": 0.8, "cover": 0.95, "sun": Color(1.0, 0.88, 0.62), "from": Vector2(40, 32), "fill": Color(0.58, 0.50, 0.42), "back": Color(1.0, 0.72, 0.30),
		"rock": Color(0.32, 0.27, 0.21), "top": Color(0.40, 0.28, 0.08), "air": Color(0.62, 0.44, 0.20), "mote": [Color(1.0, 0.55, 0.15), Vector3(0.35, -0.3, 0), 0.040, 80]},
}

var ahead: Array = []        # mounts to read next, nearest first
var rig: MountRig
var shown := ""
## How far the view stands to the left of the animal, in parts of the screen (the list covers that side).
var aside := 0.0
var above := 0.0            # the same upward: the card is at the foot

var _want := {}

var _asked := {}
var _kept := {}
var _mat: ShaderMaterial
var _rock: ShaderMaterial
var _env: Environment
var _sun: DirectionalLight3D
var _back: SpotLight3D
var _fill: OmniLight3D
var _motes: CPUParticles3D
var _mote_mat: StandardMaterial3D
var _table: Node3D
var _crag: Node3D
var _cam: Camera3D
var _grass: MultiMeshInstance3D
var _grass_mat: StandardMaterial3D
var _mix := 1.0
var _spin := 0.0             # radians a second left from the player's hand
var _idle := 0.0             # seconds since the player last turned it
var _close := 0.0            # 0 = the whole animal .. 1 = near enough to touch
var _close_to := 0.0
var _rise := 0.5             # what the near view looks at: 0 its feet .. 1 its head
var _rise_to := 0.62
var _low := 0.0              # how far off the ground it hangs (the ray)
var _body: MeshInstance3D      # what hangs in the air (the ray) is found by this part of it
var _tall := 2.0
var _long := 3.0
var _from := {}
var _to := {}
var _t := 0.0
var _eye := Vector3.INF


func _ready() -> void:
	var we := WorldEnvironment.new()
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color(0.02, 0.02, 0.03)
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_energy = 0.42
	_env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	_env.glow_enabled = true
	_env.glow_intensity = 0.35
	_env.glow_bloom = 0.0
	_env.glow_hdr_threshold = 1.0
	_env.ssao_enabled = true      # the dark where feet meet the ground and plates meet skin
	_env.ssao_radius = 0.35
	_env.ssao_intensity = 2.2
	_env.ssao_light_affect = 0.35
	we.environment = _env
	add_child(we)
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://art/title/mount_backdrop.gdshader")
	_mat.render_priority = -100
	var quad := MeshInstance3D.new()
	quad.name = "Painting"
	quad.mesh = QuadMesh.new()
	quad.material_override = _mat
	quad.extra_cull_margin = 10000.0
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(quad)
	_sun = DirectionalLight3D.new()
	_sun.light_energy = 2.5
	_sun.shadow_enabled = true
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_sun.directional_shadow_max_distance = 24.0
	_sun.shadow_blur = 1.6
	_sun.shadow_normal_bias = 3.0      # less of it weaves dots into fur
	_sun.shadow_bias = 0.06
	add_child(_sun)
	_back = SpotLight3D.new()
	_back.spot_range = 30.0
	_back.spot_angle = 50.0
	_back.spot_attenuation = 0.4
	_back.light_energy = 5.0
	add_child(_back)
	_fill = OmniLight3D.new()
	_fill.omni_range = 16.0
	_fill.light_energy = 0.55
	add_child(_fill)
	_rock = ShaderMaterial.new()
	_rock.shader = load("res://art/title/select_crag.gdshader")
	_crag = Node3D.new()
	add_child(_crag)
	var mi := MeshInstance3D.new()
	mi.name = "Crag"
	mi.mesh = load("res://models/mounts/ledge.res")   # tools/bake_mount_ledge.gd
	mi.material_override = _rock
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF      # its own facets would speckle it
	_crag.add_child(mi)
	_grow(mi.mesh)
	_table = Node3D.new()
	add_child(_table)
	_cam = Camera3D.new()
	_cam.fov = 30.0
	_cam.near = 0.1
	_cam.current = true
	add_child(_cam)
	_motes = _make_motes()
	add_child(_motes)


## Grass and loose stones on the ledge, each on a point of its surface.
func _grow(ledge: Mesh) -> void:
	var a := ledge.surface_get_arrays(0)
	var at: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var up: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for b in 9:
		var ang := TAU * b / 9.0 + rng.randf() * 0.8
		var d := Vector3(cos(ang), 0, sin(ang))
		var side := Vector3(-d.z, 0, d.x) * 0.055
		var root := d * rng.randf() * 0.36
		var tall := rng.randf_range(0.6, 1.0)
		var knee := root + Vector3(0, 0.55 * tall, 0) + d * 0.10
		var tip := root + Vector3(0, tall, 0) + d * rng.randf_range(0.25, 0.55)
		for v: Array in [[root - side, 0.35], [root + side, 0.35], [knee - side * 0.7, 0.8], [knee - side * 0.7, 0.8], [root + side, 0.35], [knee + side * 0.7, 0.8], [knee - side * 0.7, 0.8], [knee + side * 0.7, 0.8], [tip, 1.3]]:
			st.set_normal(Vector3.UP)
			st.set_color(Color(v[1], v[1], v[1]))
			st.add_vertex(v[0])
	_grass_mat = StandardMaterial3D.new()
	_grass_mat.vertex_color_use_as_albedo = true
	_grass_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_grass_mat.roughness = 1.0
	_grass_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	st.set_material(_grass_mat)
	_grass = _scatter(st.commit(), 4200, at, up, rng, 0.020, 0.052, 0.14)
	_grass.name = "Grass"
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 1.5
	ball.radial_segments = 9
	ball.rings = 5
	var stones := _scatter(ball, 90, at, up, rng, 0.006, 0.030, 0.30)
	stones.material_override = _rock
	stones.name = "Stones"


func _scatter(mesh: Mesh, n: int, at: PackedVector3Array, up: PackedVector3Array, rng: RandomNumberGenerator, lo: float, hi: float, from: float) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = n
	for i in n:
		var k := 0
		while true:      # level ground, and not under its feet
			k = rng.randi_range(224 * 12, 224 * 66)
			if up[k].y > 0.75 and Vector2(at[k].x, at[k].z).length() > from:
				break
		var s := lerpf(lo, hi, pow(rng.randf(), 2.0))
		var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.6, 1.1), s * rng.randf_range(0.7, 1.0)))
		mm.set_instance_transform(i, Transform3D(b, at[k] + Vector3(rng.randf_range(-0.02, 0.02), -0.002, rng.randf_range(-0.02, 0.02))))
		mm.set_instance_color(i, Color(rng.randf_range(0.65, 1.25), rng.randf_range(0.7, 1.15), rng.randf_range(0.6, 1.1)))
	var out := MultiMeshInstance3D.new()
	out.multimesh = mm
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_crag.add_child(out)
	return out


static func painting_of(id: String) -> String:
	return DIR + id + ".webp"


static func body_of(m: Dictionary) -> String:
	var l: Dictionary = m.look
	return String(l.model) if l.has("model") else "res://models/mobs/%s.res" % l.beast


func show_mount(m: Dictionary) -> void:
	_want = m
	_ask(m)


func turn(by: float) -> void:
	_spin = by
	_table.rotation.y += by / 60.0
	_idle = 0.0


func lift(by: float) -> void:
	_rise_to = clampf(_rise_to + by, 0.0, 1.0)


func zoom(by: float) -> void:
	_close_to = clampf(_close_to + by, 0.0, 1.0)
	_idle = 0.0


func _ask(m: Dictionary) -> void:
	for p: String in [painting_of(m.id), body_of(m)]:
		if not _asked.has(p) and ResourceLoader.exists(p):
			_asked[p] = true
			ResourceLoader.load_threaded_request(p)


func _in(p: String) -> bool:
	return _kept.has(p) or not _asked.has(p) or ResourceLoader.load_threaded_get_status(p) != ResourceLoader.THREAD_LOAD_IN_PROGRESS



func _take(p: String) -> Resource:
	if not _kept.has(p):
		_kept[p] = ResourceLoader.load_threaded_get(p) if _asked.has(p) else (load(p) if ResourceLoader.exists(p) else null)
	return _kept[p]


func _process(delta: float) -> void:
	_t += delta
	if not _want.is_empty() and _want.id != shown and _in(painting_of(_want.id)) and _in(body_of(_want)):
		_swap()
	elif not ahead.is_empty() and (_want.is_empty() or _want.id == shown) and _mix >= 1.0:
		_ask(ahead.pop_front())
	if _mix < 1.0:
		_mix = minf(_mix + delta / FADE, 1.0)
		_light(smoothstep(0.0, 1.0, _mix))
	_mat.set_shader_parameter("mix_amount", _mix)
	# The hand lets go: it runs on a little, then the slow turn comes back.
	_idle += delta
	_spin = lerpf(_spin, 0.16 if _idle > 2.5 and _close_to < 0.35 else 0.0, 1.0 - exp(-(1.2 if _idle > 2.5 else 5.0) * delta))
	if _idle > 0.05:
		_table.rotation.y += _spin * delta
	_close = lerpf(_close, _close_to, 1.0 - exp(-5.0 * delta))
	_rise = lerpf(_rise, _rise_to, 1.0 - exp(-6.0 * delta))
	_place_camera()


func _place_camera() -> void:
	var r := get_viewport().get_visible_rect().size
	var wide := r.x / maxf(r.y, 1.0)
	_mat.set_shader_parameter("rect_aspect", wide)
	var k := smoothstep(0.0, 1.0, _close)
	# far enough that it fits, whichever way it is turned
	var half := tan(deg_to_rad(_cam.fov * 0.5))
	var span := maxf(_tall * (1.72 if rig and rig._beast and rig._beast.poses._wings else 1.40), _long * 1.10 / maxf(wide * (1.0 - absf(aside) * 2.0), 0.5))
	var far := span * 0.5 / (half * (1.0 - above)) + _long * 0.25
	var near := maxf(_tall * 0.30, 0.62) / half
	var dist := lerpf(far, near, k)
	# close by it looks at a hoof, the saddle or the face, and keeps it in view as it turns
	var at := Vector3(0, _low * 0.8 + _tall * (0.66 if rig and rig._beast and rig._beast.poses._wings else 0.5), 0)
	if _body:
		at.y = (_body.global_transform * _body.get_aabb().get_center()).y - 0.25
	var spot := _spot("foot").lerp(_spot("body"), clampf(_rise * 2.0, 0.0, 1.0)).lerp(_spot("head"), clampf(_rise * 2.0 - 1.0, 0.0, 1.0))
	_eye = spot if _eye == Vector3.INF else _eye.lerp(spot, 0.12)
	at = at.lerp(_eye, k)
	_cam.position = at + Vector3(0, lerpf(_tall * (1.5 if _body else 0.13), _tall * lerpf(0.30, 0.04, _rise), k), dist)
	_cam.look_at(at)
	_cam.h_offset = aside * dist * half * wide * -2.0
	_cam.v_offset = above * dist * half * -2.0
	_mat.set_shader_parameter("look", Vector2(sin(_t * 0.11) * 0.006, (_rise - 0.5) * -0.03 * k))
	_mat.set_shader_parameter("zoom", 1.08 + k * 0.28)
	_mat.set_shader_parameter("blur", k)


## Where its face, saddle or near front foot is now.
func _spot(what: String) -> Vector3:
	var p: Dictionary = {}
	if rig and rig._beast:
		p = rig._beast.rig.pivots
	elif rig:
		p = rig._p
	var side := "r" if _table.rotation.y < 0.0 else "l"
	for k: String in {"head": ["head"], "foot": ["legfr_f", "leg0" + side + "_f", "leg_f" + side + "_foot", "leg_f" + side], "body": []}[what]:
		if p.has(k):
			return (p[k] as Node3D).global_position
	if _body:
		var box := _body.get_aabb()
		return _body.global_transform * (box.get_center() + Vector3(0, 0, {"head": -0.30, "foot": 0.25, "body": 0.0}[what] * box.size.z))
	if what == "body" or rig == null:
		return Vector3(0, _low + _tall * 0.72, 0)
	var ahead_of := _table.global_basis * Vector3(0, 0, -_long * (0.40 if what == "head" else 0.28))
	return ahead_of + Vector3(0, _low + _tall * (0.88 if what == "head" and _low < 0.1 else 0.02 if _low > 0.1 else 0.06), 0)


func _swap() -> void:
	var m := _want
	var tex := _take(painting_of(m.id)) as Texture2D
	_take(body_of(m))
	var first := shown == ""
	var was: Variant = _mat.get_shader_parameter("to_tex")
	if tex:
		_mat.set_shader_parameter("from_tex", was if was else tex)
		_mat.set_shader_parameter("to_tex", tex)
		_mat.set_shader_parameter("tex_aspect", float(tex.get_width()) / tex.get_height())
	_from = _blend(_mix) if not _to.is_empty() else SETS.get(m.id, SETS.pony)
	_to = SETS.get(m.id, SETS.pony)
	_mix = 1.0 if first else 0.0
	shown = m.id
	_stand(m)
	var mote: Array = _to.mote
	_mote_mat.albedo_color = mote[0]
	_motes.amount = int(mote[3])
	_motes.direction = (mote[1] as Vector3).normalized()
	_motes.initial_velocity_min = (mote[1] as Vector3).length() * 0.5
	_motes.initial_velocity_max = (mote[1] as Vector3).length() * 1.5
	_motes.scale_amount_min = float(mote[2]) * 0.5 * _tall
	_motes.scale_amount_max = float(mote[2]) * _tall * 1.1
	_motes.emission_box_extents = Vector3(_long * 1.1, _tall * 0.8, _long * 0.7)
	_motes.position = Vector3(0, _tall * 0.55, 0)
	_motes.restart()
	_grass.multimesh.visible_instance_count = int(_grass.multimesh.instance_count * float(_to.get("grass", 0.0)))
	_grass.visible = _to.has("grass")
	_light(_mix)
	# only what is shown and what was just there stay in memory; a neighbour is read again in no time
	for p: String in _kept.keys():
		if p.ends_with(".webp") and p != painting_of(m.id) and _kept.size() > 8:
			_kept.erase(p)
			_asked.erase(p)


func _stand(m: Dictionary) -> void:
	if rig:
		rig.queue_free()
	rig = MountRig.new()
	_table.add_child(rig)
	rig.setup(m.look)
	rig.set("_spawn", 1.0)
	var box := _measure(rig)
	_low = maxf(box.position.y, 0.0)
	_tall = box.size.y
	_long = maxf(box.size.z, 1.6)
	_body = null
	if not box.position.is_finite() or box.position.y < -0.3:      # it swims: follow its biggest part
		for mi: MeshInstance3D in rig.find_children("*", "MeshInstance3D", true, false):
			if mi.mesh and (_body == null or mi.get_aabb().size.length() > _body.get_aabb().size.length()):
				_body = mi
		_long *= 0.95
		_tall = 1.5
	rig.position.z = -(box.position.z + box.size.z * 0.5)
	_table.rotation.y = deg_to_rad(-128.0)
	_crag.scale = Vector3(1, 0.7, 1) * _long * 0.62
	_rock.set_shader_parameter("grain", _long * 0.45)
	_close_to = 0.0
	_rise_to = 0.62
	_idle = 1.5
	_spin = 0.0
	if rig._beast and rig._beast.poses:
		rig._beast.poses.wide = 0.55      # its wings half open: they are what you pay for
	_dress(rig)


## The animal without its spread wings and trailing hair: what the camera must hold.
func _measure(r: MountRig) -> AABB:
	var out := AABB()
	for mi: MeshInstance3D in r.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh is ArrayMesh and mi.name in ["Mesh", "Skin"]:
			for i in mi.mesh.get_surface_count():
				if (mi.mesh as ArrayMesh).surface_get_name(i) == "hide":
					var lo := Vector3.INF
					var hi := -Vector3.INF
					for v: Vector3 in mi.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
						if absf(v.x) < 0.5:
							lo = lo.min(v)
							hi = hi.max(v)
					out = AABB(lo, hi - lo)
	if out.size == Vector3.ZERO:      # built from parts, like the ray
		for mi: MeshInstance3D in r.find_children("*", "MeshInstance3D", true, false):
			if mi.mesh and mi.is_visible_in_tree():
				var at := r.global_transform.affine_inverse() * mi.global_transform * mi.get_aabb()
				out = at if out.size == Vector3.ZERO else out.merge(at)
		return out
	out.position *= r.size
	out.size *= r.size
	if r.middle != 0.0:
		out.position.z += r.middle
	return out


## Light for a portrait: it falls off round the body instead of in two flat steps.
func _dress(n: Node) -> void:
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		mi.lod_bias = 8.0
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var mat := mi.get_active_material(i) as ShaderMaterial
			if mat == null or mat.get_shader_parameter("rim_strength") == null:
				continue
			var own := mat.duplicate() as ShaderMaterial
			own.next_pass = null
			own.set_shader_parameter("band_softness", 0.36)
			own.set_shader_parameter("band_offset", -0.08)
			own.set_shader_parameter("half_tone", 0.10)
			own.set_shader_parameter("band_jitter", 0.03)
			own.set_shader_parameter("specular_strength", 1.15)
			own.set_shader_parameter("rim_strength", 0.30)
			own.set_shader_parameter("rim_sun_bias", 1.0)
			own.set_shader_parameter("relief", 1.25)
			if _to.has("deep") and mi.name in ["Mesh", "Skin"]:      # a black animal stays black under this much light
				var own_c: Variant = mat.get_shader_parameter("base_color")
				var k: float = _to.deep
				own.set_shader_parameter("base_color", (own_c if own_c else Color.WHITE) * Color(k, k, k))
				own.set_shader_parameter("sheen", Color(_to.back.r * 0.10, _to.back.g * 0.10, _to.back.b * 0.16, 1.3))
			elif mi.name in ["Mesh", "Skin"]:      # blacks are black here, and markings stand out
				var s: Variant = mat.get_shader_parameter("sheen")
				if s == null or (s as Color).a < 0.8:
					own.set_shader_parameter("sheen", Color(_to.back.r * 0.05, _to.back.g * 0.05, _to.back.b * 0.06, 0.85))
			if mi.material_override == mat:
				mi.material_override = own
			else:
				mi.set_surface_override_material(i, own)


func _blend(k: float) -> Dictionary:
	var out := {}
	for c in ["sun", "fill", "back", "rock", "top", "air"]:
		out[c] = (_from[c] as Color).lerp(_to[c], k)
	out["cover"] = lerpf(_from.cover, _to.cover, k)
	out["from"] = (_from.from as Vector2).lerp(_to.from, k)
	return out


func _light(k: float) -> void:
	var c := _blend(k)
	# the country tints the light, but a mount keeps its own colours
	_sun.light_color = c.sun.lerp(Color.WHITE, 0.25)
	_sun.rotation_degrees = Vector3(-c.from.x, c.from.y, 0)
	_env.ambient_light_color = c.fill.lerp(Color(c.fill.get_luminance(), c.fill.get_luminance(), c.fill.get_luminance()), 0.55)
	_back.light_color = c.back
	_back.position = Vector3(-_long * 0.9, _tall * 1.7, -_long * 1.5)
	_back.look_at(Vector3(0, _tall * 0.5, 0))
	_back.spot_range = _long * 5.0
	_fill.light_color = c.fill.lerp(Color.WHITE, 0.45)
	_fill.position = Vector3(-_long * 1.1, _tall * 0.6, _long * 1.3)
	_fill.omni_range = _long * 4.0
	_rock.set_shader_parameter("base_color", c.rock * 1.1)
	_rock.set_shader_parameter("top_color", c.top * 0.66)
	_rock.set_shader_parameter("cover", c.cover)
	_grass_mat.albedo_color = c.top * 1.25
	_mat.set_shader_parameter("haze", c.air)


func _make_motes() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Motes"
	p.lifetime = 7.0
	p.preprocess = 7.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.spread = 30.0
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
