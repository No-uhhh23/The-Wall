extends "res://scripts/outpost/stores/store_rooms.gd"
## Inside Vell the Runesmith's (tools/runesmith/room.py): a tall hall under a painted sky, a
## shard of the Wall turning over the round table, runes that breathe, a loft of books. The
## slate on the table can be cut with one's own hand: rune_station.gd.

const FIRE := Vector3(1.0, 0.40, 0.12)
const COALS := Vector3(1.0, 0.36, 0.05)
const RUNE := Vector3(0.30, 0.52, 1.0)
const UP := 3.95                # the loft's floor

var wake := 0.0                 # how awake the stones are (the station sets it), 0..1
var _fire: ShaderMaterial
var _seen := 0.0


func _init() -> void:
	store = "runesmith"
	warmth_seen = 0.92
	lamp_strength = 1.35
	day_strength = 3.6


func _furnish() -> void:
	(parts.Hand as Node3D).visible = false
	var c: Vector3 = spots.coals[0]
	_fire = burn(c + Vector3(0, -0.06, 0), Vector2(0.09, 0.03), 6, 0.34)
	crackle(c, 1.05, -21.0)
	people_lamp(c + Vector3(-0.4, 0.5, 0.8), 3.6, Color(1.0, 0.55, 0.25), 1.1)
	people_lamp(Vector3(1.6, 2.7, 1.9), 5.5, Color(1.0, 0.76, 0.50), 1.2)
	people_lamp(Vector3(-0.8, 2.6, 0.4), 5.0, Color(0.62, 0.74, 1.0), 1.0)
	people_lamp(Vector3(-2.2, 2.9, 2.0), 5.0, Color(1.0, 0.76, 0.50), 0.8)
	people_lamp(Vector3(1.6, 5.8, -2.7), 5.0, Color(1.0, 0.74, 0.48), 0.9)
	motes(90, 6.2, Color(0.72, 0.80, 1.0))
	TownMesh.Underfoot.patch(self, Transform3D(Basis(), Vector3(0, 0.07, 0)), Vector2(4.1, 3.6), "stone")
	_floors()


## The stair, to walk on (the loft's own boxes come from the model's plan).
func _floors() -> void:
	var body := StaticBody3D.new()
	body.name = "Stair"
	var foot: Vector3 = spots.stair[0]
	var head: Vector3 = spots.stair[1]
	var way := head - foot
	var tilt := Basis.looking_at(way)
	for part: Array in [[Vector3(1.10, 0.20, way.length()), -tilt.y * 0.10], [Vector3(0.10, 1.0, way.length()), Vector3(0.54, 0.5, 0)]]:      # the slope, its banister
		var shape := BoxShape3D.new()
		shape.size = part[0]
		var cs := CollisionShape3D.new()
		cs.shape = shape
		cs.transform = Transform3D(tilt, (foot + head) * 0.5 + (part[1] as Vector3))
		body.add_child(cs)
	add_child(body)
	TownMesh.Underfoot.patch(self, Transform3D(Basis(), Vector3(0, UP, -2.98)), Vector2(4.6, 1.13), "wood")


func _breath() -> float:
	return 0.80 + 0.14 * sin(_t * 0.7) + 0.06 * sin(_t * 1.9 + 1.0) + 0.9 * _seen


func _own_light() -> Array:
	var f := 1.0 + 0.05 * sin(_t * 8.3) * sin(_t * 4.1) + 0.03 * sin(_t * 13.9)
	return [FIRE * 3.0 * f, RUNE * 1.35 * _breath()]


func _alive(delta: float) -> void:
	_seen = move_toward(_seen, wake, delta * 0.7)
	glow("Coals", COALS * 0.28)
	glow("Runes", RUNE * 0.75 * _breath())
	glow("RingA", RUNE * 0.85 * _breath())
	glow("RingB", RUNE * 0.85 * _breath())
	glow("Shard", RUNE * 1.25 * _breath())
	_fire.set_shader_parameter("level", 0.6)
	# the rings go round the shard, each its own way and a little out of level
	for e: Array in [["RingA", 0.22, 0.16, 0.0], ["RingB", -0.15, 0.24, 1.7], ["Shard", 0.05, 0.0, 0.0]]:
		var n: Node3D = parts[e[0]]
		var rest: Transform3D = _rest[e[0]]
		var lean := Basis(Vector3.RIGHT, e[2] * sin(_t * 0.31 + e[3])) * Basis(Vector3.BACK, e[2] * cos(_t * 0.27 + e[3]))
		n.transform = Transform3D(lean * Basis(Vector3.UP, _t * e[1] * (1.0 + _seen)) * rest.basis, rest.origin + Vector3(0, 0.03 * sin(_t * 0.6 + e[3]), 0))


## The hand over the slate, right under the lamps: the eye gets used to it.
func _set_light() -> void:
	super()
	for m: ShaderMaterial in _own.get("Hand", {}).values():
		m.set_shader_parameter("lamp_light", (m.get_shader_parameter("lamp_light") as Vector3) * 2.2)
