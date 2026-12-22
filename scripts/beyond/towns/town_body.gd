class_name BeyondTownBody
extends Node3D
## One town as it stands: the model from tools/towns/ (models/towns/<id>.scn)
## with its light, flames, doors, signs and what its story changed. Its origin
## is the middle of the levelled ground, local -Z the way in.
##
## Every lamp is baked into the model and mixed here by the hour, so a thousand
## candles cost no more than none. The sun and moon are live, and a few real
## lamps light people only.

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const Carving := preload("res://scripts/polish/carving.gd")
const LAYER := 1 << 14          # TownBuilding.ROOMS_LAYER: live lamps leave these meshes alone
const SURFACES := preload("res://art/towns/surfaces.webp")
const RELIEF := preload("res://art/towns/surfaces_relief.webp")
const PEOPLE_LAMPS := 16        # at most this many live lamps in a town, the ones near people

signal built

var id := ""
var model: Node3D
var plan := {}
var ready_to_use := false
## Set by the town's own script: how strong each kind of light is just now.
var lamp_level := Vector3.ONE
var great_level := Vector3.ONE
var hour_held := -1.0           # tests hold the light at an hour
var mats: Array[ShaderMaterial] = []
var flame_mats: Array[ShaderMaterial] = []
var great_flame: ShaderMaterial
var _lamps: Array[OmniLight3D] = []
var _sign_lamps: Array[OmniLight3D] = []
var _spots: Array = []          # [position, colour, power] a live lamp can stand in for
var _t := 0.0
var night := 0.0              # 0 by day .. 1
var street := 5.0             # how much further the lamps outside reach by night


func _init(town := "") -> void:
	id = town
	name = "Town_" + town.capitalize()


## Puts it together in slices.
func build() -> void:
	ResourceLoader.load_threaded_request("res://models/towns/%s.scn" % id)
	while ResourceLoader.load_threaded_get_status("res://models/towns/%s.scn" % id) == ResourceLoader.THREAD_LOAD_IN_PROGRESS and is_inside_tree():
		await get_tree().process_frame
	var packed: PackedScene = ResourceLoader.load_threaded_get("res://models/towns/%s.scn" % id)
	model = packed.instantiate()
	await Pace.rest("town: " + id)
	plan = model.get_meta("plan")
	for kind: String in ["solid", "leaf"]:
		var m := ShaderMaterial.new()
		m.shader = load("res://art/shaders/town_beyond_%s.gdshader" % kind)
		m.set_shader_parameter("surfaces", SURFACES)
		m.set_shader_parameter("relief", RELIEF)
		mats.append(m)
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if mi.has_meta("shade"):
			continue
		mi.material_override = mats[1 if mi.get_meta("surf", "solid") == "leaf" else 0]
		mi.layers = LAYER
	add_child(model)
	await Pace.rest("town model: " + id)
	_flames()
	_boxes()
	await Pace.rest("town flames: " + id)
	_doors()
	_signs()
	_people_lamps()
	_dress()
	show_state(BeyondTowns.state(id))
	_light()
	BeyondTowns.events.state_changed.connect(_on_state)
	var sound := preload("res://scripts/beyond/towns/town_sound.gd").new()
	sound.name = "Sound"
	sound.town = self
	add_child(sound)
	ready_to_use = true
	built.emit()


func _on_state(which: String, to: String) -> void:
	if which == id:
		show_state(to)


## For each town's own script: what only it has, and how its story shows.
func _dress() -> void:
	pass


func show_state(_state: String) -> void:
	pass


## hour, night 0..1 -> lamp_level, great_level
func _levels(_hour: float, dark: float) -> void:
	lamp_level = Vector3.ONE * lerpf(0.55, 1.0, dark)
	great_level = Vector3.ONE * lerpf(0.4, 1.0, dark)


func _light() -> void:
	var h := hour_held if hour_held >= 0.0 else WorldTime.hour()
	night = WorldTime.night_amount(h)
	_levels(h, night)
	for m in mats:
		m.set_shader_parameter("lamp_light", lamp_level)
		m.set_shader_parameter("great_light", great_level)
		m.set_shader_parameter("street_gain", lerpf(1.0, street, night))
		m.set_shader_parameter("glow_level", lerpf(1.1, 1.5, night))
	for o in _sign_lamps:
		o.visible = night > 0.1
		o.light_energy = 1.1 * night
	for m in flame_mats:
		m.set_shader_parameter("level", lerpf(0.75, 1.0, night))


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0 or not ready_to_use:
		return
	_t = 0.5
	_light()
	_move_lamps()


static func v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


## All of a town's flames, a mesh per 24 m so that far ones can go.
func _flames() -> void:
	var by := {}
	for e: Array in plan.flames:
		var big: bool = float(e[3]) > 0.2
		var k := "%s_%d_%d" % ["Fire" if big else "Candles", floori(e[0] / 24.0), floori(e[2] / 24.0)]
		if not by.has(k):
			by[k] = []
		by[k].append(e)
	var m := ShaderMaterial.new()
	m.shader = preload("res://art/shaders/candle_flame.gdshader")
	flame_mats.append(m)
	for k: String in by:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for e: Array in by[k]:
			_flame_card(st, v(e), e[3])
		var mi := card(st.commit(), m, 0.0 if k.begins_with("Fire") else 58.0)
		mi.name = k
		add_child(mi)


static func _flame_card(st: SurfaceTool, at: Vector3, h: float) -> void:
	for c: Vector2 in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(1, -1)]:
		st.set_uv(c)
		st.set_uv2(Vector2(h, fposmod(at.x * 3.7 + at.z * 7.1 + at.y * 2.3, 1.0)))
		st.add_vertex(at)


func card(mesh: Mesh, m: Material, reach := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 3.0
	mi.visibility_range_end = reach
	return mi


## Furniture and the like: boxes to bump into.
func _boxes() -> void:
	var body := StaticBody3D.new()
	body.name = "Furniture"
	for b: Array in plan.boxes:
		var cs := CollisionShape3D.new()
		var s := BoxShape3D.new()
		s.size = Vector3(b[3], b[4], b[5]) * 2.0
		cs.shape = s
		cs.transform = Transform3D(Basis(Vector3.UP, b[6]), v(b))
		body.add_child(cs)
	add_child(body)


func _doors() -> void:
	for d: Dictionary in plan.doors:
		if not keep_shut(d.name):
			_open_door(d.name)


## Gives a modelled leaf its hinge.
func _open_door(door: String) -> void:
	for d: Dictionary in plan.doors:
		var leaf := model.get_node_or_null("Door_" + String(d.name)) as Node3D
		if leaf == null or d.name != door:
			continue
		var open := -float(d.side) * float(d.swing)
		leaf.transform = leaf.transform * Transform3D(Basis(Vector3.UP, deg_to_rad(open)), Vector3.ZERO)
		TownDoor.adopt(self, "TownDoor_" + String(d.name), Transform3D(Basis(Vector3.UP, deg_to_rad(d.yaw)), v(d.p)), [[leaf, -open]], {"c": d.half, "h": d.h, "hang": 0.0})


## A door that does not open (yet).
func keep_shut(_door: String) -> bool:
	return false


func _signs() -> void:
	for s: Dictionary in plan.signs:
		var xf := Transform3D(Basis(Vector3.UP, deg_to_rad(s.yaw)), v(s.p))
		Carving.board(self, xf, Vector3(s.w, s.h, 0.07), s.text)
		var o := OmniLight3D.new()           # so that it can be read by night
		o.omni_range = 2.2 + float(s.w) * 0.5
		o.light_color = Color(1.0, 0.8, 0.55) if id != "stillreed" else Color(0.75, 1.0, 0.65)
		o.light_cull_mask = 0xFFFFF & ~LAYER
		o.distance_fade_enabled = true
		o.distance_fade_begin = 26.0
		o.distance_fade_length = 10.0
		o.transform = xf * Transform3D(Basis(), Vector3(0, float(s.h) * 0.3, 1.1))
		add_child(o)
		_sign_lamps.append(o)


func _people_lamps() -> void:
	for l: Array in plan.lamps:
		if l[7] != "great" and float(l[6]) >= 12.0:
			_spots.append([v(l), Color(l[3], l[4], l[5]), float(l[6])])
	for i in mini(PEOPLE_LAMPS, _spots.size()):
		var o := OmniLight3D.new()
		o.omni_range = 9.0
		o.omni_attenuation = 1.2
		o.light_cull_mask = 0xFFFFF & ~LAYER
		o.shadow_enabled = false
		o.visible = false
		add_child(o)
		_lamps.append(o)


## The live lamps stand wherever the camera is: the nearest ones of all the town's.
func _move_lamps() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var eye := global_transform.affine_inverse() * cam.global_position
	var near := _spots.filter(func(s: Array) -> bool: return (s[0] as Vector3).distance_squared_to(eye) < 900.0)
	near.sort_custom(func(a: Array, b: Array) -> bool: return (a[0] as Vector3).distance_squared_to(eye) < (b[0] as Vector3).distance_squared_to(eye))
	for i in _lamps.size():
		var o := _lamps[i]
		o.visible = i < near.size()
		if o.visible:
			o.position = near[i][0]
			o.light_color = near[i][1]
			o.light_energy = clampf(near[i][2] / 28.0, 0.7, 2.6) * lamp_level.x


# ---- small moving things, each kind one mesh that its shader moves

const MOTES := preload("res://art/shaders/town_motes.gdshader")
const SWIMMERS := preload("res://art/shaders/town_swimmers.gdshader")


## Bees, fireflies, eyes: a card round each point, wandering by itself.
## look: "bee", "glow" or "eyes".
func motes(called: String, at: PackedVector3Array, look: String, size: float, color: Color, roam: float, speed: float, reach := 60.0) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in at.size():
		for c: Vector2 in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(1, -1)]:
			st.set_uv(c)
			st.set_uv2(Vector2(fposmod(i * 0.61803, 1.0), fposmod(i * 0.75487, 1.0)))
			st.add_vertex(at[i])
	var m := ShaderMaterial.new()
	m.shader = MOTES
	m.set_shader_parameter("look", {"bee": 0, "glow": 1, "eyes": 2}[look])
	m.set_shader_parameter("size", size)
	m.set_shader_parameter("tint", color)
	m.set_shader_parameter("roam", roam)
	m.set_shader_parameter("speed", speed)
	var mi := card(st.commit(), m, reach)
	mi.name = called
	mi.extra_cull_margin = roam + 2.0
	add_child(mi)
	return mi


## Ghostly fish going round the town, all in one mesh.
func swimmers(called: String, n: int, lengths: Vector2, orbit: Vector2, heights: Vector2, seed_ := 7) -> MeshInstance3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const RINGS := [[0.0, 0.01, 0.01], [0.10, 0.07, 0.09], [0.32, 0.10, 0.16], [0.60, 0.07, 0.11], [0.86, 0.018, 0.035], [1.0, 0.006, 0.17]]
	for i in n:
		var long := rng.randf_range(lengths.x, lengths.y)
		var way := Color(rng.randf(), rng.randf_range(orbit.x, orbit.y) / 100.0, rng.randf(), 1.0)
		var lift := rng.randf_range(heights.x, heights.y)
		var p := func(r: int, k: int) -> Vector3:
			var a := TAU * k / 6.0
			return Vector3(cos(a) * RINGS[r][1], sin(a) * RINGS[r][2], RINGS[r][0]) * long
		for r in RINGS.size() - 1:
			for k in 6:
				for q: Array in [[r, k], [r + 1, k], [r + 1, k + 1], [r, k], [r + 1, k + 1], [r, k + 1]]:
					var at: Vector3 = p.call(q[0], q[1])
					st.set_color(way)
					st.set_uv(Vector2(RINGS[q[0]][0], long))
					st.set_uv2(Vector2(lift, 0.0))
					st.set_normal(Vector3(at.x, at.y * 0.6, 0.0).normalized() if q[0] else Vector3.FORWARD)
					st.add_vertex(at)
	var m := ShaderMaterial.new()
	m.shader = SWIMMERS
	var mi := card(st.commit(), m)
	mi.name = called
	mi.custom_aabb = AABB(Vector3(-90, -2, -90), Vector3(180, 24, 180))
	add_child(mi)
	return mi
