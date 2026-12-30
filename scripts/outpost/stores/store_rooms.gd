extends Node3D
## The inside of one of the big stores, modelled and lit by tools/<store>/room.py
## and tools/lily_house/bake.py into models/<store>/ (ground.scn, house.json,
## room_ground.png). Stands in the town's house (spec "rooms": "<store>"; its
## walls have real window holes), in the house's own space: middle of the floor,
## +Z out of the front door. Lily's rooms (LilyRooms) are the elder sister of this.
##
## Lamps, daylight, the store's own fire ("brew" in the bake) and its own magic
## are baked apart and mixed here as the hour changes, so a room full of lamps
## costs no more than a dark one. Only the sun and people are lit live.
##
## A store of its own: extend this, name its folder in `store`, and fill in
## _furnish() (what moves), _own_light() and _alive().

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const RANGE := 38.0             # beyond this the town's lit panes stand in the windows (TownBuilding.ROOMS_RANGE, less a margin)
## Where each store's keeper stands (room.py's spot "keeper"), for TownBuilding.
const KEEPERS := {"emberforge": Vector3(-2.05, 0.06, 0.92)}
## hour, daylight at the windows, how bright the lamps are
const HOURS := [
	[0.0, Color(0.10, 0.15, 0.34), 1.0], [4.8, Color(0.10, 0.15, 0.34), 1.0], [6.0, Color(1.10, 0.86, 0.98), 0.95],
	[7.5, Color(2.90, 2.65, 2.45), 0.85], [12.0, Color(4.00, 3.95, 3.90), 0.8], [16.5, Color(3.70, 3.35, 2.80), 0.85],
	[18.8, Color(2.60, 1.50, 0.95), 0.95], [20.2, Color(0.34, 0.38, 0.80), 1.0], [24.0, Color(0.10, 0.15, 0.34), 1.0],
]

var store := ""
var warmth_seen := 0.42         # how much of the lamps' own colour the eye takes in (lamp_tone; Lily's 0.42)
var lamp_strength := 1.0
var day_strength := 1.0         # how much daylight the windows let in
var house: Node3D               # the town's house this is the inside of
var spots := {}                 # name -> Array of Vector3, in this space
var parts := {}                 # name -> Node3D that moves by itself
var hour := -1.0                # set to hold the light at an hour (tests)
var _plan := {}
var _mats: Array[ShaderMaterial] = []
var _own := {}                  # part -> its own copy of the material (glows by itself)
var _rest := {}                 # part -> its Transform3D at rest
var _pieces: Array[Node3D] = []
var _lamps: Array = []          # [light, energy]
var _t := 0.0
var _look_t := 0.0


## Starts reading the model while the town is still being built.
static func warm(which: String) -> void:
	Reads.ask("res://models/%s/ground.scn" % which, "", true)


func setup(p_house: Node3D) -> void:
	house = p_house
	name = "Rooms"
	house.add_child(self)
	_plan = JSON.parse_string(FileAccess.get_file_as_string("res://models/%s/house.json" % store)).ground
	for k: String in _plan.spots:
		spots[k] = _plan.spots[k].map(_v)
	await _model()
	_collide()
	_flames()
	_furnish()
	_set_light()
	_see()


## What moves, burns and sounds in this store.
func _furnish() -> void:
	pass


## [the store's fire, its magic] as light on everything, now.
func _own_light() -> Array:
	return [Vector3.ZERO, Vector3.ZERO]


func _alive(_delta: float) -> void:
	pass


static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


func _model() -> void:
	var path := "res://models/%s/ground.scn" % store
	while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await get_tree().process_frame
	var scene: PackedScene = ResourceLoader.load_threaded_get(path) \
			if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_LOADED else load(path)
	var n: Node3D = scene.instantiate()
	await Pace.rest("store: rooms")
	var shared := {}
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		var kind: String = {"solid": "house", "leaf": "leaf", "glass": "glass", "picture": "picture"}[mi.get_meta("surf")]
		var part := String(mi.get_parent().name) if mi.get_parent() != n else ""
		var book: Dictionary = shared if part == "" else _own.get_or_add(part, {})
		if not book.has(kind):
			book[kind] = _material(kind)
		mi.material_override = book[kind]
		mi.visibility_range_end = RANGE
		mi.layers = TownBuilding.ROOMS_LAYER
		_pieces.append(mi)
	for p in n.get_children():
		if not p is MeshInstance3D:
			parts[String(p.name)] = p
			_rest[String(p.name)] = p.transform
	add_child(n)
	await Pace.rest("store: rooms")


func _material(kind: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://art/shaders/lily_%s.gdshader" % kind)
	m.set_shader_parameter("surfaces", preload("res://art/lily/surfaces.webp"))
	m.set_shader_parameter("relief", preload("res://art/lily/surfaces_relief.webp"))
	m.set_shader_parameter("room", load("res://models/%s/room_ground.png" % store))
	m.set_shader_parameter("house_basis", global_basis.orthonormalized())
	m.set_shader_parameter("lamp_tone", warmth_seen)
	m.set_shader_parameter("tame", 0.55)
	m.set_shader_parameter("floor_light", Vector3(0.075, 0.070, 0.082))
	if kind == "house":
		m.set_shader_parameter("calm_stone", 0.7)
		m.set_shader_parameter("quiet", 0.42)
	if kind == "picture":
		m.set_shader_parameter("pictures", preload("res://art/lily/pictures.webp"))
	_mats.append(m)
	return m


## How a part glows by itself: colour times brightness.
func glow(part: String, tint: Vector3) -> void:
	for m: ShaderMaterial in _own.get(part, {}).values():
		m.set_shader_parameter("glow_tint", tint)


## What people bump into. The same boxes, a little smaller, stand in the way of sun and moon.
func _collide() -> void:
	var st := SurfaceTool.new()
	var body := StaticBody3D.new()
	body.name = "Furniture"
	for b: Dictionary in _plan.boxes:
		var cs := CollisionShape3D.new()
		var s := BoxShape3D.new()
		s.size = _v(b.h) * 2.0
		cs.shape = s
		cs.transform = Transform3D(Basis(Vector3.UP, b.yaw), _v(b.c))
		body.add_child(cs)
		var shade := BoxMesh.new()
		shade.size = (s.size - Vector3.ONE * 0.16).max(Vector3.ONE * 0.05)
		st.append_from(shade, 0, cs.transform)
	add_child(body)
	var dark := MeshInstance3D.new()
	dark.name = "Shade"
	dark.mesh = st.commit()
	dark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	dark.visibility_range_end = 20.0
	add_child(dark)


func _set_light() -> void:
	var h := hour if hour >= 0.0 else WorldTime.hour()
	var sky := Color.BLACK
	var lamp := 1.0
	for i in HOURS.size() - 1:
		if h >= HOURS[i][0] and h <= HOURS[i + 1][0]:
			var k := smoothstep(HOURS[i][0], HOURS[i + 1][0], h)
			sky = (HOURS[i][1] as Color).lerp(HOURS[i + 1][1], k)
			lamp = lerpf(HOURS[i][2], HOURS[i + 1][2], k)
	lamp *= 1.0 + 0.018 * sin(_t * 7.7) * sin(_t * 3.1) + 0.012 * sin(_t * 11.3 + 1.0)
	var own := _own_light()
	for m in _mats:
		m.set_shader_parameter("lamp_light", Vector3.ONE * lamp * lamp_strength)
		m.set_shader_parameter("sky_light", Vector3(sky.r, sky.g, sky.b) * day_strength)
		m.set_shader_parameter("brew_light", own[0])
		m.set_shader_parameter("magic_light", own[1])
	for e: Array in _lamps:
		(e[0] as OmniLight3D).light_energy = e[1] * lamp


## For something that goes away again, such as a puff of steam.
func forget(piece: Node) -> void:
	_pieces.erase(piece)


## From afar, nothing in here is seen.
func _see() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var near := cam.global_position.distance_squared_to(global_position) < (RANGE + 6.0) * (RANGE + 6.0)
	for n in _pieces:
		n.visible = near


func _process(delta: float) -> void:
	_look_t -= delta
	if _look_t <= 0.0:
		_look_t = 0.12
		_see()
	var cam := get_viewport().get_camera_3d()
	if cam == null or cam.global_position.distance_squared_to(global_position) > RANGE * RANGE * 1.4:
		return
	_t = fmod(_t + delta, 3600.0)
	_alive(delta)
	_set_light()


# ---------------------------------------------------------------- things to put in

## All the lamps' and candles' flames in one mesh.
func _flames() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var i := 0
	for e: Dictionary in _plan.flames:
		for c: Vector2 in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(1, -1)]:
			st.set_uv(c)
			st.set_uv2(Vector2(e.h, fposmod(e.p[0] * 3.7 + e.p[2] * 7.1 + i * 0.37, 1.0)))
			st.add_vertex(_v(e.p))
		i += 1
	if i == 0:
		return
	var m := ShaderMaterial.new()
	m.shader = preload("res://art/shaders/candle_flame.gdshader")
	m.set_shader_parameter("level", 0.6)
	add_child(card(st.commit(), m, "Flames"))


func card(mesh: Mesh, m: Material, called: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = called
	mi.mesh = mesh
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 1.0
	mi.visibility_range_end = 25.0
	_pieces.append(mi)
	return mi


## A lamp for whoever is in the room: the room itself has its light baked in.
func people_lamp(at: Vector3, reach: float, c: Color, energy: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = at
	l.omni_range = reach
	l.omni_attenuation = 1.1
	l.light_color = c
	l.light_cull_mask = 0xFFFFF & ~TownBuilding.ROOMS_LAYER
	l.shadow_enabled = false
	l.distance_fade_enabled = true
	l.distance_fade_begin = 20.0
	l.distance_fade_length = 6.0
	add_child(l)
	_lamps.append([l, energy])
	return l


func steam(at: Vector3, size: Vector2, c: Color, thick: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://art/shaders/lily_steam.gdshader")
	m.set_shader_parameter("size", size)
	m.set_shader_parameter("color", c)
	m.set_shader_parameter("thick", thick)
	var q := QuadMesh.new()
	q.size = Vector2.ONE * 0.1
	var mi := card(q, m, "Steam")
	mi.position = at
	add_child(mi)
	return m


## Dust turning in the light.
func motes(count: int, tall: float, tint: Color) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	mm.mesh = q
	mm.instance_count = count
	for i in count:
		mm.set_instance_transform(i, Transform3D(Basis(), Vector3(0, tall * 0.55, 0)))
		mm.set_instance_custom_data(i, Color(rng.randf() * 10.0, 1, 8.6, tall))
		mm.set_instance_color(i, tint)
	var m := ShaderMaterial.new()
	m.shader = preload("res://art/shaders/lily_drift.gdshader")
	m.set_shader_parameter("light", Vector3(0.62, 0.50, 0.40))
	var mi := MultiMeshInstance3D.new()
	mi.name = "Air"
	mi.multimesh = mm
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-5, 0, -4.2), Vector3(10, tall + 1.0, 8.4))
	mi.visibility_range_end = 20.0
	_pieces.append(mi)
	add_child(mi)
