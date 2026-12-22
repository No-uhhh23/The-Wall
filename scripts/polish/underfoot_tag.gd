extends RefCounted
## Marks what built things are made of, for ground_underfoot.gd to read when
## somebody walks on them. On its own so that the builders depend on nothing.

const META := &"underfoot"
const PATCHES := &"underfoot_patches"


## Remembers what a collision shape is made of (kept when the scene is saved).
static func tag(cs: CollisionShape3D, material: String) -> void:
	if material != "":
		cs.set_meta(META, material)


## Something thin laid over a floor, `half` metres either way from `xf`'s origin.
static func patch(parent: Node, xf: Transform3D, half: Vector2, surface: String) -> void:
	var n := Node3D.new()
	n.name = "Underfoot"
	n.transform = xf
	n.set_meta(META, surface)
	n.set_meta(&"half", half)
	n.add_to_group(PATCHES, true)
	parent.add_child(n, true)
