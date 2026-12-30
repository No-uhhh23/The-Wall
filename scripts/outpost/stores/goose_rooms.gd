extends "res://scripts/outpost/stores/store_rooms.gd"
## Inside the Grey Goose (tools/goose/room.py): Wenna's hall, open to its rafters and,
## at the back, to the lane one shoots down (goose_yard.gd, range_station.gd). The real
## goose sleeps by the fire; over the sill hangs the first bow of the house, its string aglow.

const Yard := preload("res://scripts/outpost/stores/goose_yard.gd")
const FIRE := Vector3(1.0, 0.46, 0.15)
const COALS := Vector3(1.0, 0.36, 0.05)
const STRING := Vector3(0.62, 1.0, 0.74)
const LAMP := Color(1.0, 0.72, 0.42)

var flyer: Node3D               # the wooden goose on its line
var flight := 0.0               # seconds along its way
var _fire: ShaderMaterial
var _line: Array = []           # the lane's lanterns


func _init() -> void:
	store = "goose"
	warmth_seen = 0.52
	lamp_strength = 1.1
	day_strength = 1.5


func _furnish() -> void:
	for p: String in ["BowHand", "PullHand"]:
		(parts[p] as Node3D).visible = false
	var c: Vector3 = spots.coals[0]
	_fire = burn(c, Vector2(0.20, 0.12), 10, 0.62)
	crackle(c, 1.05, -18.0)
	steam(spots.steam[0], Vector2(0.30, 0.9), Color(0.92, 0.92, 0.88), 0.30)
	people_lamp(c + Vector3(1.0, 0.9, 0), 5.0, Color(1.0, 0.55, 0.25), 1.6)
	people_lamp(Vector3(2.2, 2.4, 0.4), 5.0, Color(1.0, 0.76, 0.50), 1.2)
	people_lamp(Vector3(-0.6, 3.0, 1.8), 6.0, Color(1.0, 0.76, 0.50), 1.1)
	people_lamp(Vector3(0.4, 2.7, -3.0), 4.5, Color(1.0, 0.78, 0.54), 1.1)
	((get_node("Flames") as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("level", 1.4)
	motes(80, 5.6, Color(1.0, 0.80, 0.54))
	TownMesh.Underfoot.patch(self, Transform3D(Basis(), Vector3(0, 0.07, 0)), Vector2(4.1, 4.35), "wood")
	var out := Node3D.new()
	out.name = "Range"
	add_child(out)
	flyer = Yard.lane(out, low)
	for i in Yard.BUTTS.size():
		var f := Yard.face(i, low)
		var l := OmniLight3D.new()
		l.position = f.origin + f.basis.z.normalized() * 1.5 + Vector3(0, 0.9, 0)
		l.omni_range = 4.2
		l.light_color = LAMP
		l.shadow_enabled = false
		l.distance_fade_enabled = true
		l.distance_fade_begin = 42.0
		l.distance_fade_length = 8.0
		out.add_child(l)
		_line.append(l)
	var sign_ := OmniLight3D.new()      # on the goose over the porch
	sign_.position = Vector3(0, 4.4, 8.1)
	sign_.omni_range = 3.6
	sign_.light_color = LAMP
	sign_.distance_fade_enabled = true
	sign_.distance_fade_begin = 42.0
	sign_.distance_fade_length = 8.0
	out.add_child(sign_)
	_line.append(sign_)
	_fly(0.0)


## How high the ground lies at (x, z), here in the house's space.
func low(x: float, z: float) -> float:
	var town := house.get_parent()
	while town and not town is TownBuilder:
		town = town.get_parent()
	if town == null or town.ground == null:
		return 0.0
	var p: Vector3 = town.to_local(to_global(Vector3(x, 0, z)))
	return to_local(town.to_global(Vector3(p.x, town.ground.height(p.x, p.z), p.z))).y


func _own_light() -> Array:
	var f := 1.0 + 0.05 * sin(_t * 8.1) * sin(_t * 4.3) + 0.03 * sin(_t * 13.1)
	return [FIRE * 1.15 * f, STRING * (0.55 + 0.12 * sin(_t * 0.8))]


## By day the open back lights the hall, and most lamps are turned down.
func _set_light() -> void:
	var dark := WorldTime.night_amount(hour if hour >= 0.0 else WorldTime.hour())
	lamp_strength = lerpf(0.75, 1.25, dark)
	day_strength = 1.9
	super()
	for part: String in ["BowHand", "PullHand"]:      # the arms at the sill, no brighter than the wood they rest on
		for m: ShaderMaterial in _own.get(part, {}).values():
			m.set_shader_parameter("sky_light", (m.get_shader_parameter("sky_light") as Vector3) * 0.7)


func _alive(delta: float) -> void:
	glow("Coals", COALS * 0.28)
	glow("String", STRING * (0.9 + 0.2 * sin(_t * 0.8)))
	_fire.set_shader_parameter("level", 0.7)
	var g: Transform3D = _rest.Goose      # it breathes
	(parts.Goose as Node3D).transform = g * Transform3D(Basis().scaled(Vector3(1.0, 1.0 + 0.022 * sin(_t * 1.5), 1.0 + 0.012 * sin(_t * 1.5))), Vector3.ZERO)
	_fly(delta)
	var h := hour if hour >= 0.0 else WorldTime.hour()
	for l: OmniLight3D in _line:
		l.light_energy = 1.7 * WorldTime.night_amount(h)
		l.visible = l.light_energy > 0.02


## To and fro along its line, swinging a little, always beak first.
func _fly(delta: float) -> void:
	flight = fmod(flight + delta, Yard.FLIGHT)
	var k := flight / Yard.FLIGHT
	var x := -cos(k * TAU) * Yard.LINE_X
	flyer.position = Vector3(x, Yard.LINE_Y + 0.05 * sin(_t * 2.6), Yard.LINE_Z)
	flyer.basis = Basis(Vector3.UP, 0.0 if k < 0.5 else PI) * Basis(Vector3.BACK, 0.07 * sin(_t * 2.6 + 0.8))
