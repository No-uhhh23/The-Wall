extends "res://scripts/beyond/towns/town_body.gd"
## Nevertide: the tide that comes in by night with no water in it, what swims
## there, and the lighthouse.

const HIGH := 4.9               # overhead, and over the decks: the rooms below stay dry
const KNEE := 0.5               # when the sea has come to stay
var _tide: MeshInstance3D
var _fish: Array[MeshInstance3D] = []
var _beam: Node3D
var _lit := 0.0
var _sea := false


func _dress() -> void:
	for m in mats:
		m.set_shader_parameter("room_light", Vector3(0.30, 0.22, 0.16))
	var plane := PlaneMesh.new()
	plane.size = Vector2(156, 156)
	plane.subdivide_width = 90
	plane.subdivide_depth = 90
	var m := ShaderMaterial.new()
	m.shader = preload("res://art/shaders/town_tide.gdshader")
	_tide = card(plane, m)
	_tide.name = "Tide"
	add_child(_tide)
	_fish = [swimmers("Shoal", 70, Vector2(0.25, 0.8), Vector2(6, 48), Vector2(0.4, 1.6), 3), swimmers("Big", 7, Vector2(2.5, 6.0), Vector2(20, 60), Vector2(0.9, 4.5), 9), swimmers("Old", 1, Vector2(19, 19), Vector2(58, 58), Vector2(9.0, 9.0), 21, true)]
	var sand := PlaneMesh.new()
	sand.size = Vector2(120, 120)
	sand.subdivide_width = 59
	sand.subdivide_depth = 59
	var tm := ShaderMaterial.new()
	tm.shader = preload("res://art/shaders/town_tracks.gdshader")
	tm.set_shader_parameter("tracks", preload("res://art/textures/towns/nevertide_tracks.png"))
	tm.render_priority = -1
	var trod := card(sand, tm)
	trod.name = "Tracks"
	trod.position.y = 0.04
	add_child(trod)
	_beam = Node3D.new()
	_beam.name = "Beam"
	_beam.position = v(plan.spots.great_flame[0])
	var bm := ShaderMaterial.new()
	bm.shader = preload("res://art/shaders/town_beam.gdshader")
	for s: float in [-1.0, 1.0]:
		var cone := CylinderMesh.new()
		cone.top_radius = 0.45
		cone.bottom_radius = 9.0
		cone.height = 150.0
		cone.cap_top = false
		cone.cap_bottom = false
		cone.radial_segments = 32
		var mi := card(cone, bm)
		mi.rotation = Vector3(0, 0, s * (PI / 2.0 + 0.03))
		mi.position = Vector3(s * 75.5, -1.0, 0)
		_beam.add_child(mi)
	add_child(_beam)


## The Capsize's end wall and the shells on the Second Wife's bow went with their rooms.
func airy(house: String) -> bool:
	return house in ["capsize", "second_wife"]


func show_state(state: String) -> void:
	_lit = 0.0 if state == "dark" else 1.0
	_sea = state == "sea"
	_beam.visible = _lit > 0.0


func _levels(_hour: float, dark: float) -> void:
	lamp_level = Vector3.ONE * lerpf(0.5, 1.0, dark)
	great_level = Vector3(1.0, 0.92, 0.72) * _lit * lerpf(0.25, 0.8, dark)
	if _tide == null:
		return
	var up := 1.0 if _sea else smoothstep(0.35, 1.0, dark)
	_tide.visible = up > 0.02
	_tide.position.y = lerpf(-0.6, KNEE if _sea else HIGH, up)
	(_tide.material_override as ShaderMaterial).set_shader_parameter("level", up * lerpf(0.55, 1.0, dark))
	for f in _fish:
		f.visible = up > 0.02 and (dark > 0.2 or f.name == "Shoal")
		f.position.y = -1.1 if _sea and f.name == "Shoal" else 0.0
		(f.material_override as ShaderMaterial).set_shader_parameter("level", up * lerpf(0.4, 1.0, dark))
	((_beam.get_child(0) as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("level", lerpf(0.12, 1.0, dark))


func _process(delta: float) -> void:
	super(delta)
	if _beam and _beam.visible:
		_beam.rotation.y += delta * 0.32
