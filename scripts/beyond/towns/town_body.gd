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
var _spots: Array = []          # [position, colour, power] a live lamp can stand in for
var _t := 0.0


func _init(town := "") -> void:
	id = town
	name = "Town_" + town.capitalize()


## Puts it together in slices.
func build() -> void:
	ResourceLoader.load_threaded_request("res://models/towns/%s.scn" % id)
	while ResourceLoader.load_threaded_get_status("res://models/towns/%s.scn" % id) == ResourceLoader.THREAD_LOAD_IN_PROGRESS and is_inside_tree() and Pace.active:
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
	BeyondTowns.events.state_changed.connect(func(which: String, to: String) -> void:
		if which == id:
			show_state(to))
	ready_to_use = true
	built.emit()


## For each town's own script: what only it has, and how its story shows.
func _dress() -> void:
	pass


func show_state(_state: String) -> void:
	pass


## hour, night 0..1 -> lamp_level, great_level
func _levels(_hour: float, night: float) -> void:
	lamp_level = Vector3.ONE * lerpf(0.55, 1.0, night)
	great_level = Vector3.ONE * lerpf(0.4, 1.0, night)


func _light() -> void:
	var h := hour_held if hour_held >= 0.0 else WorldTime.hour()
	var night := WorldTime.night_amount(h)
	_levels(h, night)
	for m in mats:
		m.set_shader_parameter("lamp_light", lamp_level)
		m.set_shader_parameter("great_light", great_level)
		m.set_shader_parameter("street_gain", lerpf(1.0, 3.2, night))
		m.set_shader_parameter("glow_level", lerpf(1.1, 1.5, night))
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
		var leaf := model.get_node_or_null("Door_" + String(d.name)) as Node3D
		if leaf == null or keep_shut(d.name):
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


func _people_lamps() -> void:
	for l: Array in plan.lamps:
		if l[7] != "great" and float(l[6]) >= 12.0:
			_spots.append([v(l), Color(l[3], l[4], l[5]), float(l[6])])
	for i in mini(PEOPLE_LAMPS, _spots.size()):
		var o := OmniLight3D.new()
		o.omni_range = 7.0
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
			o.light_energy = clampf(near[i][2] / 60.0, 0.35, 1.6) * lamp_level.x
