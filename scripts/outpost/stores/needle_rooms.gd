extends "res://scripts/outpost/stores/store_rooms.gd"
## Inside Needle & Hem (tools/needle/room.py): a light workshop under four long dyed cloths, rolls
## and reels in every colour, a loft with a loom. The strap in the clamp on the cutting table can
## be sewn with one's own hand: seam_station.gd.

const FIRE := Vector3(1.0, 0.40, 0.12)
const COALS := Vector3(1.0, 0.36, 0.05)
const UP := 3.95                # the loft's floor

var _fire: ShaderMaterial


func _init() -> void:
	store = "needle"
	warmth_seen = 0.70
	lamp_strength = 1.3
	day_strength = 3.2


func _furnish() -> void:
	(parts.Hand as Node3D).visible = false
	var c: Vector3 = spots.coals[0]
	_fire = burn(c + Vector3(0, -0.06, 0), Vector2(0.09, 0.03), 6, 0.34)
	crackle(c, 1.05, -21.0)
	people_lamp(c + Vector3(0.6, 0.5, 0.6), 3.4, Color(1.0, 0.55, 0.25), 1.0)
	people_lamp(Vector3(0.5, 2.6, 0.3), 5.2, Color(1.0, 0.76, 0.50), 1.3)
	people_lamp(Vector3(-2.0, 2.6, 1.0), 4.6, Color(1.0, 0.76, 0.50), 1.1)
	people_lamp(Vector3(0.3, 2.5, -2.7), 4.0, Color(1.0, 0.74, 0.48), 0.9)
	people_lamp(Vector3(-0.6, 5.8, -2.6), 5.0, Color(1.0, 0.74, 0.48), 0.9)
	motes(80, 6.2, Color(1.0, 0.92, 0.80))
	TownMesh.Underfoot.patch(self, Transform3D(Basis(), Vector3(0, 0.07, 0)), Vector2(3.6, 3.6), "wood")
	_floors()


## The stair, to walk on (the loft's own boxes come from the model's plan).
func _floors() -> void:
	var body := StaticBody3D.new()
	body.name = "Stair"
	var foot: Vector3 = spots.stair[0]
	var head: Vector3 = spots.stair[1]
	var way := head - foot
	var tilt := Basis.looking_at(way)
	for part: Array in [[Vector3(1.10, 0.20, way.length()), -tilt.y * 0.10], [Vector3(0.10, 1.0, way.length()), Vector3(-0.54, 0.5, 0)]]:      # the slope, its banister
		var shape := BoxShape3D.new()
		shape.size = part[0]
		var cs := CollisionShape3D.new()
		cs.shape = shape
		cs.transform = Transform3D(tilt, (foot + head) * 0.5 + (part[1] as Vector3))
		body.add_child(cs)
	add_child(body)
	TownMesh.Underfoot.patch(self, Transform3D(Basis(), Vector3(0, UP, -2.98)), Vector2(4.1, 1.13), "wood")


func _own_light() -> Array:
	var f := 1.0 + 0.05 * sin(_t * 8.3) * sin(_t * 4.1) + 0.03 * sin(_t * 13.9)
	return [FIRE * 2.6 * f, Vector3.ZERO]


func _alive(_delta: float) -> void:
	glow("Coals", COALS * 0.28)
	_fire.set_shader_parameter("level", 0.6)


## The hand over the strap, right under the lamp: the eye gets used to it.
func _set_light() -> void:
	super()
	for m: ShaderMaterial in _own.get("Hand", {}).values():
		m.set_shader_parameter("lamp_light", (m.get_shader_parameter("lamp_light") as Vector3) * 1.6)
