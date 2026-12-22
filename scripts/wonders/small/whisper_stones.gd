extends SmallWonder
## Standing stones, talking among themselves. They stop when you come close. Stand still
## between them for a while, and they forget that you are there.

const TALK := [
	["\"... no, taller than the last one.\"", "\"They all say that. Then they sit down.\"", "\"Hush. It is listening.\""],
	["\"Is it the one with the good boots?\"", "\"It will not need those.\"", "\"Hush.\""],
	["\"How long have we been standing here?\"", "\"Since you asked.\"", "\"And before that?\"", "\"Somebody is breathing.\""],
	["\"I was a miller.\"", "\"You were never a miller.\"", "\"I dreamt that I was. There was flour.\""],
	["\"Do not look at it.\"", "\"I cannot look at anything.\"", "\"Good.\""]]
var _still := 0.0
var _line := 0
var _murmur := 1.0
var _last := Vector3.ZERO


func build() -> void:
	var rock := stone("small_talkers%d" % biome, Color(0.27, 0.26, 0.245), Color(0.37, 0.35, 0.32), earth().lerp(Color(0.16, 0.20, 0.07), 0.6), 0.6, 0.45)
	var many_ := 3 + turn_of % 2
	for i in many_:
		var a := TAU * i / many_ + 0.5 + rng.randf_range(-0.2, 0.2)
		var r := rng.randf_range(2.1, 2.5)
		var mesh: Mesh = load("res://models/beyond/stone%d.res" % ((i * 2 + turn_of) % 5))
		var box := mesh.get_aabb()
		var tall := rng.randf_range(1.9, 2.8)
		var s := tall / box.size.y
		var lean := Basis(Vector3(-sin(a), 0, cos(a)), rng.randf_range(0.05, 0.13)) * Basis(Vector3.UP, rng.randf() * TAU)      # heads together
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = rock
		mi.transform = Transform3D(lean.scaled(Vector3.ONE * s), on(cos(a) * r, sin(a) * r, -0.18 - box.position.y * s))
		mi.visibility_range_end = 380.0
		add_child(mi)
		var c := CylinderShape3D.new()
		c.radius = maxf(box.size.x, box.size.z) * s * 0.40
		c.height = tall
		body_of(c, Transform3D(Basis(), on(cos(a) * r, sin(a) * r, tall * 0.45)))
		await breathe()
	find(mine(["bowl", "skull", "bowl", "scrolls"]), on(0.2, 0.1), rng.randf() * TAU)


func tick(delta: float, d: float) -> void:
	var p := you()
	if d > 7.0:
		_still = 0.0
		_line = 0
		_murmur -= delta
		if _murmur < 0.0 and d < 60.0:
			_murmur = rng.randf_range(2.6, 4.2)
			sound("whisper", on(0, 0, 1.4), 2.0, [0.72, 0.86, 1.0][rng.randi() % 3], 62.0)
		return
	if d > 2.6:
		return
	if p.distance_to(_last) > 0.05:
		_still = maxf(_still - delta * 4.0, 0.0)
	else:
		_still += delta
	_last = p
	var talk: Array = mine(TALK)
	if _line < talk.size() and _still > 3.0 + 3.6 * _line:
		sound("whisper", on(0, 0, 1.6), -2.0, [0.72, 1.0, 0.86][_line % 3], 20.0)
		say(talk[_line], 3.4)
		_line += 1


func rest() -> void:
	_still = 0.0
	_line = 0
