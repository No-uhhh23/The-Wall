extends "res://scripts/outpost/stores/store_rooms.gd"
## Inside the Emberforge (tools/emberforge/room.py): the great hearth, the anvil,
## Holt's counter, the weapon wall, and the stone of the Wall that was split
## here, still alight. The anvil can be worked: anvil_station.gd.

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
	_fire = burn(spots.coals[0], Vector2(0.34, 0.62), 19, 1.0)
	_hearth_lamp = people_lamp(Vector3(2.9, 1.5, 0.3), 6.5, Color(1.0, 0.52, 0.22), 2.6)
	people_lamp(Vector3(-1.5, 2.7, 1.9), 5.0, Color(1.0, 0.76, 0.50), 1.2)
	people_lamp(Vector3(-2.6, 2.4, -1.6), 4.6, Color(1.0, 0.76, 0.50), 0.8)
	people_lamp(Vector3(3.4, 1.3, 2.4), 2.6, Color(0.60, 0.46, 1.0), 0.9)
	people_lamp(Vector3(0.6, 2.2, 2.6), 3.6, Color(1.0, 0.76, 0.50), 1.0)      # and the inside of the front door
	steam(spots.steam[0], Vector2(0.5, 0.5), Color(0.85, 0.88, 0.95), 0.16)
	motes(70, 3.8, Color(1.0, 0.72, 0.42))
	TownMesh.Underfoot.patch(self, Transform3D(Basis(), Vector3(0, 0.07, 0)), Vector2(5.1, 4.1), "stone")
	_crackle = crackle(spots.coals[0], 0.78, -13.0)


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
