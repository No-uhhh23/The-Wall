extends "res://scripts/outpost/stores/store_rooms.gd"
## Inside the Wallstone Armory (tools/armory/room.py): a hall open to the roof, with a
## gallery round two sides of it, Brannoc's counter, the wall of shields, the suits
## one walks between, and the practice arm: guard_station.gd.

const FIRE := Vector3(1.0, 0.40, 0.12)
const COALS := Vector3(1.0, 0.36, 0.05)
const HEART := Vector3(0.34, 0.58, 1.0)
const UP := 3.95                # the gallery's floor

var _fire: ShaderMaterial


func _init() -> void:
	store = "armory"
	warmth_seen = 0.56
	lamp_strength = 1.15
	day_strength = 1.7


func _furnish() -> void:
	(parts.Guard as Node3D).visible = false
	var c: Vector3 = spots.coals[0]
	_fire = burn(c, Vector2(0.30, 0.14), 12, 0.8)
	crackle(c, 0.95, -17.0)
	people_lamp(c + Vector3(0, 0.9, 1.0), 5.0, Color(1.0, 0.55, 0.25), 1.8)
	people_lamp(Vector3(-1.2, 2.7, 1.8), 6.0, Color(1.0, 0.76, 0.50), 1.2)
	people_lamp(Vector3(1.8, 2.9, 1.9), 5.0, Color(1.0, 0.76, 0.50), 1.0)
	people_lamp(Vector3(-2.8, 5.6, -2.4), 5.0, Color(1.0, 0.74, 0.48), 0.9)
	motes(80, 6.2, Color(1.0, 0.78, 0.52))
	TownMesh.Underfoot.patch(self, Transform3D(Basis(), Vector3(0, 0.07, 0)), Vector2(4.6, 3.6), "stone")
	_floors()


## The stair, to walk on (the gallery's own boxes come from the model's plan).
func _floors() -> void:
	var body := StaticBody3D.new()
	body.name = "Stair"
	var foot: Vector3 = spots.stair[0]
	var head: Vector3 = spots.stair[1]
	var way := head - foot
	var slope := BoxShape3D.new()
	slope.size = Vector3(1.10, 0.20, way.length())
	var tilt := Basis.looking_at(way)
	var cs := CollisionShape3D.new()
	cs.shape = slope
	cs.transform = Transform3D(tilt, (foot + head) * 0.5 - tilt.y * 0.10)
	body.add_child(cs)
	var rail := BoxShape3D.new()      # its banister
	rail.size = Vector3(0.10, 1.0, way.length())
	var by := CollisionShape3D.new()
	by.shape = rail
	by.transform = Transform3D(tilt, (foot + head) * 0.5 + Vector3(-0.54, 0.5, 0))
	body.add_child(by)
	add_child(body)
	TownMesh.Underfoot.patch(self, Transform3D(Basis(), Vector3(0, UP, -2.98)), Vector2(5.1, 1.13), "wood")
	TownMesh.Underfoot.patch(self, Transform3D(Basis(), Vector3(-4.08, UP, 1.13)), Vector2(1.03, 2.98), "wood")


func _own_light() -> Array:
	var f := 1.0 + 0.05 * sin(_t * 8.3) * sin(_t * 4.1) + 0.03 * sin(_t * 13.9)
	return [FIRE * 1.2 * f, HEART * (0.85 + 0.15 * sin(_t * 0.9))]


func _alive(_delta: float) -> void:
	glow("Coals", COALS * 0.28)
	glow("Heart", HEART * (0.85 + 0.25 * sin(_t * 0.9)))
	_fire.set_shader_parameter("level", 0.72)


## The shield in one's own hands, seen from its dark side: the eye gets used to it.
func _set_light() -> void:
	super()
	for m: ShaderMaterial in _own.get("Guard", {}).values():
		m.set_shader_parameter("lamp_light", (m.get_shader_parameter("lamp_light") as Vector3) * 2.4)
		m.set_shader_parameter("sky_light", (m.get_shader_parameter("sky_light") as Vector3) * 1.8)
