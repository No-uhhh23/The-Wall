extends "res://scripts/outpost/stores/store_rooms.gd"
## Inside the Emberforge (tools/emberforge/room.py): the great hearth, the anvil,
## Holt's counter, the weapon wall, and the stone of the Wall that was split
## here, still alight. The anvil can be worked: anvil_station.gd.

const Sfx := preload("res://scripts/alchemy/alchemy_sfx.gd")
const FIRE := Vector3(1.0, 0.40, 0.12)
const COALS := Vector3(1.0, 0.36, 0.05)
const STONE := Vector3(0.52, 0.38, 1.0)

var blaze := 0.0                # 0 the everyday fire, 1 with the bellows full on (AnvilStation)
var heat := 0.0                 # how hot the piece on the anvil is: 0 black, 1 white
var _blaze := 0.0
## 1 while someone leans over the coals: eyes get used to the glare.
var close := 0.0
var water: ShaderMaterial
var _close := 0.0
var _fire: ShaderMaterial
var _embers: CPUParticles3D
var _crackle: AudioStreamPlayer3D
var _hearth_lamp: OmniLight3D


func _init() -> void:
	store = "emberforge"
	warmth_seen = 0.62
	lamp_strength = 1.25
	day_strength = 1.9


func _furnish() -> void:
	(parts.Hot as Node3D).visible = false
	(parts.Hand as Node3D).visible = false
	_fill_trough()
	_burn()
	_hearth_lamp = people_lamp(Vector3(2.9, 1.5, 0.3), 6.5, Color(1.0, 0.52, 0.22), 2.6)
	people_lamp(Vector3(-1.5, 2.7, 1.9), 5.0, Color(1.0, 0.76, 0.50), 1.2)
	people_lamp(Vector3(-2.6, 2.4, -1.6), 4.6, Color(1.0, 0.76, 0.50), 0.8)
	people_lamp(Vector3(3.4, 1.3, 2.4), 2.6, Color(0.60, 0.46, 1.0), 0.9)
	people_lamp(Vector3(0.6, 2.2, 2.6), 3.6, Color(1.0, 0.76, 0.50), 1.0)      # and the inside of the front door
	steam(spots.steam[0], Vector2(0.5, 0.5), Color(0.85, 0.88, 0.95), 0.16)
	motes(70, 3.8, Color(1.0, 0.72, 0.42))
	TownMesh.Underfoot.patch(self, Transform3D(Basis(), Vector3(0, 0.07, 0)), Vector2(5.1, 4.1), "stone")
	_crackle = AudioStreamPlayer3D.new()
	var s := Sfx._pick("fire")
	if s is AudioStreamOggVorbis:
		s = s.duplicate()
		s.loop = true
	_crackle.stream = s
	_crackle.pitch_scale = 0.78
	_crackle.volume_db = -13.0
	_crackle.unit_size = 2.6
	_crackle.max_distance = 13.0
	_crackle.bus = Sfx._bus()
	_crackle.position = spots.coals[0]
	add_child(_crackle)
	_crackle.play()


## Water in the quenching trough. AnvilStation stirs it (water: "hot", "boil").
func _fill_trough() -> void:
	water = ShaderMaterial.new()
	water.shader = preload("res://art/shaders/forge_water.gdshader")
	water.set_shader_parameter("room", load("res://models/emberforge/room_ground.png"))
	water.set_shader_parameter("house_basis", global_basis.orthonormalized())
	var q := PlaneMesh.new()
	q.size = Vector2(1.02, 0.42)
	var mi := card(q, water, "Water")
	mi.position = spots.water[0]
	mi.rotation.y = deg_to_rad(6.0)
	add_child(mi)
	_mats.append(water)      # lamps and sky reach it like everything else


## Flames standing in the coals, and embers going up under the hood.
func _burn() -> void:
	var c: Vector3 = spots.coals[0]
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 19:
		var a := i * 2.4
		var r := sqrt(i / 19.0)
		var at := c + Vector3(cos(a) * r * 0.34, -0.03, sin(a) * r * 0.62)
		var big := lerpf(1.0, 0.5, r) * rng.randf_range(0.85, 1.15)
		for q: Vector2 in [Vector2(-1, 0), Vector2(-1, 1), Vector2(1, 1), Vector2(-1, 0), Vector2(1, 1), Vector2(1, 0)]:
			st.set_uv(q)
			st.set_uv2(Vector2(0.27, 0.60) * big)
			st.set_color(Color(rng.randf(), 0, 0))
			st.add_vertex(at)
	_fire = ShaderMaterial.new()
	_fire.shader = preload("res://art/shaders/lily_fire.gdshader")
	add_child(card(st.commit(), _fire, "Fire"))
	_embers = sparks(26, 2.2, 0.016, Color(1.0, 0.55, 0.18))
	_embers.position = c
	_embers.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_embers.emission_box_extents = Vector3(0.35, 0.02, 0.6)
	_embers.direction = Vector3.UP
	_embers.spread = 14.0
	_embers.initial_velocity_min = 0.35
	_embers.initial_velocity_max = 0.9
	_embers.gravity = Vector3(0.1, 0.12, 0)
	_embers.emitting = true
	add_child(_embers)


## Glowing specks, for the fire and for the hammer.
func sparks(count: int, life: float, size: float, c: Color) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var q := QuadMesh.new()
	q.size = Vector2.ONE * size
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.disable_fog = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.albedo_color = c * 1.6
	var dot := GradientTexture2D.new()
	dot.width = 32
	dot.height = 32
	dot.fill = GradientTexture2D.FILL_RADIAL
	dot.fill_from = Vector2(0.5, 0.5)
	dot.fill_to = Vector2(0.5, 0.0)
	dot.gradient = Gradient.new()
	dot.gradient.set_color(0, Color.WHITE)
	dot.gradient.set_color(1, Color(1, 1, 1, 0))
	m.albedo_texture = dot
	q.material = m
	p.mesh = q
	p.amount = count
	p.lifetime = life
	p.randomness = 0.6
	p.lifetime_randomness = 0.5
	p.emitting = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_range_end = 25.0
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 0.95, 0.8, 1))
	ramp.set_color(1, Color(0.9, 0.2, 0.05, 0))
	p.color_ramp = ramp
	return p


## The colour of iron at a heat of 0..1: black, dark red, orange, straw, white.
static func iron(h: float) -> Vector3:
	const AT := [[0.0, Vector3.ZERO], [0.25, Vector3(0.25, 0.02, 0.0)], [0.5, Vector3(0.95, 0.16, 0.02)], [0.72, Vector3(1.5, 0.52, 0.08)], [0.88, Vector3(1.9, 1.05, 0.32)], [1.0, Vector3(2.2, 1.8, 1.2)]]
	for i in AT.size() - 1:
		if h <= AT[i + 1][0]:
			return (AT[i][1] as Vector3).lerp(AT[i + 1][1], (h - AT[i][0]) / (AT[i + 1][0] - AT[i][0]))
	return AT[-1][1]


func _own_light() -> Array:
	var f := (1.0 + 0.12 * _blaze) * (1.0 + 0.05 * sin(_t * 9.1) * sin(_t * 4.3) + 0.04 * sin(_t * 14.7))
	return [FIRE * 1.35 * f * (1.0 - 0.45 * _close), STONE * (0.85 + 0.15 * sin(_t * 0.8))]


func _alive(delta: float) -> void:
	_blaze = lerpf(_blaze, blaze, 1.0 - exp(-delta * 5.0))
	_close = lerpf(_close, close, 1.0 - exp(-delta * 4.0))
	glow("Coals", COALS * (0.27 + 0.13 * _blaze) * (1.0 - 0.62 * _close))
	glow("Stone", STONE * (0.75 + 0.25 * sin(_t * 0.8)))
	glow("Hot", iron(heat) * 0.9)
	_fire.set_shader_parameter("level", (0.75 + 0.3 * _blaze) * (1.0 - 0.4 * _close))
	_hearth_lamp.light_color = Color(1.0, 0.52 + 0.1 * _blaze, 0.22)
	_crackle.volume_db = -13.0 + 6.0 * _blaze


## The bellows' lid, 0 shut .. 1 full.
func bellows(full: float) -> void:
	var r: Transform3D = _rest.Bellows
	(parts.Bellows as Node3D).transform = r * Transform3D(Basis.from_scale(Vector3(1, lerpf(0.42, 1.0, full), 1)), Vector3.ZERO)
