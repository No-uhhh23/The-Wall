extends Node3D
## Modelled rock on every steep face outside the squares: ledges, overhangs, joints, buttresses.
## The meshes are made beforehand (tools/rim/carve_cliffs.py tells how) and carry their own coarser
## versions for afar. They stand just in front of the ground, which stays what one walks on.

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const ROCK := "res://scripts/beyond/rim/rock/"

var land: BeyondRimLand
var gen: BeyondWorldGen
var rim: BeyondRim

const NEAR := 90.0                    # metres from a block within which its rock is solid
## Godot guesses the coarser versions far worse than they are (7 m off for half the triangles), so 5 km
## away every block was still drawn at its finest. Now half from about 1.4 km, a quarter from 3.4 km.
const FAR_BIAS := 0.25
var _rocks := {}                      # block (x, z) -> its mesh
var _bodies := {}                     # block -> StaticBody3D, or null while it is being made
var _wait := 0.0


func setup(on: BeyondRimLand) -> void:
	land = on
	gen = on.gen
	rim = on.rim
	var names := Array(ResourceLoader.list_directory(ROCK)).filter(func(n: String) -> bool: return n.ends_with(".res"))
	var made := []
	made.resize(names.size())
	await Pace.on_worker(func() -> void:
		for k in names.size():
			made[k] = load(ROCK + names[k]), "rim: rock")
	var m: ShaderMaterial = land.material.duplicate()
	m.set_shader_parameter("has_land_normal", false)
	m.set_shader_parameter("rim_carved", 1.0)
	for k in names.size():
		if not is_inside_tree():
			return
		var part: PackedStringArray = names[k].get_basename().split("_")
		var mi := MeshInstance3D.new()
		mi.name = "Rock_" + names[k].get_basename()
		mi.mesh = made[k]
		mi.material_override = m
		mi.lod_bias = FAR_BIAS
		mi.position = Vector3(rim.origin.x + int(part[0]) * BeyondRimLand.BLOCK, 0, rim.origin.y + int(part[1]) * BeyondRimLand.BLOCK)
		add_child(mi)
		_rocks[Vector2i(int(part[0]), int(part[1]))] = mi
		await Pace.rest("rim: rock")


## Only the rock near the player is solid: whole mountains of triangles are slow to hand to the physics.
func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0 or land == null or land.viewer == null:
		return
	_wait = 0.25
	var here := Vector2(land.viewer.global_position.x, land.viewer.global_position.z) - rim.origin
	for b: Vector2i in _bodies.keys():
		if _bodies[b] != null and _away(here, b) > NEAR * 2.0:
			_bodies[b].queue_free()
			_bodies.erase(b)
	for b: Vector2i in _rocks:
		if not _bodies.has(b) and _away(here, b) < NEAR:
			_harden(b)
			return


func _away(here: Vector2, b: Vector2i) -> float:
	var o := Vector2(b) * BeyondRimLand.BLOCK
	return here.distance_to(here.clamp(o, o + Vector2.ONE * BeyondRimLand.BLOCK))


func _harden(b: Vector2i) -> void:
	var mi: MeshInstance3D = _rocks[b]
	var faces: PackedVector3Array = mi.mesh.get_meta("solid", PackedVector3Array())
	_bodies[b] = null
	if faces.is_empty():
		_rocks.erase(b)
		_bodies.erase(b)
		return
	var shape := ConcavePolygonShape3D.new()
	Pace.build_in_play()
	await Pace.on_worker(func() -> void: shape.set_faces(faces), "rim: solid rock")
	Pace.built_in_play()
	if not is_inside_tree():
		return
	var body := StaticBody3D.new()
	body.name = "Solid_%d_%d" % [b.x, b.y]
	body.position = mi.position
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	add_child(body)
	_bodies[b] = body
