class_name Stead
extends BeyondPlace
## A hand-made place of the outer land where somebody lives, or did. draw() lays
## everything out with the kit (far_kit.gd) on a worker; dress() then adds what
## needs the scene: figures, lamps, sounds, spots to press E at, a chest.

const Kit := preload("res://scripts/beyond/far_kit.gd")

var k: Kit


func tint() -> Dictionary:      # colours for the loose stones here
	return {}


func draw() -> void:
	pass


func dress() -> void:
	pass


func build() -> void:
	k = Kit.of(self, tint())
	await Pace.on_worker(draw, "place: %s" % key, false, get_instance_id())
	await k.finish(self)
	if is_inside_tree():
		await dress()


## A part that moves, drawn into a kit mesh of its own: returns its node at `p`.
func piece(node_name: String, p: Vector3, paint: Callable, far := 420.0) -> Node3D:
	var n := Node3D.new()
	n.name = node_name
	n.position = p
	add_child(n)
	var keep := k.tm
	k.tm = TownMesh.new()
	paint.call()
	tm = k.tm
	k.tm = keep
	put("Mesh", far, n)
	return n


## Any sculpt of models/beyond by its file name, with its collision. xf: turn, one scale, place.
func carved(what: String, mat: Material, xf: Transform3D, far := 600.0, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = what.to_pascal_case()
	mi.mesh = load(BONES % what)
	mi.material_override = mat
	mi.transform = xf
	mi.visibility_range_end = far
	(parent if parent else self).add_child(mi)
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(Transform3D(Basis.from_scale(xf.basis.get_scale()), Vector3.ZERO) * (load(BONES % (what + "_shape")) as ConcavePolygonShape3D).get_faces())
	body_of(shape, Transform3D(xf.basis.orthonormalized(), xf.origin), parent)
	return mi


## Steads give turns in degrees, as everywhere in their kit.
func chest(where: Vector3, tier: int, yaw := 0.0) -> LootCache:
	return super(where, tier, deg_to_rad(yaw))
