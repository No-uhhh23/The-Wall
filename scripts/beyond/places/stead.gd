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
