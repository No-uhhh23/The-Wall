class_name ItemVisuals
extends RefCounted
## A standalone 3D model of any item, for inventory previews, shop
## displays, loot on the ground and icons.
##
##   var node := ItemVisuals.build("wallwarden_chest")
##   preview_root.add_child(node)
##
## Weapons come from WeaponBuilder (grip at the origin, see its header).
## Armour is fitted to a reference body (male unless sex is given) and then
## lifted off it, so the pieces float in the shape they are worn; the
## origin is the feet of that body. meta "aabb" holds the bounds.

static func build(item_id: String, sex := "male") -> Node3D:
	var it := ItemCatalog.get_item(item_id)
	if it.is_empty():
		return null
	var root: Node3D
	if it.kind == "weapon":
		root = WeaponBuilder.build(it)
	else:
		root = _armor_display(it, sex)
	root.set_meta("aabb", bounds(root))
	return root


static func _armor_display(it: Dictionary, sex: String) -> Node3D:
	var root := Node3D.new()
	root.name = str(it.id).to_pascal_case()
	var look := CharacterLook.new()
	look.sex = sex
	look.class_id = "metal"
	look.show_cloak = false
	look.animate = false
	look.rebuild()
	var nodes := ArmorBuilder.build(it, look)
	for n in nodes:
		var xf := _local_to(n, look)
		n.get_parent().remove_child(n)
		n.transform = xf
		for c in n.get_children():
			if c is MeshInstance3D:   # no body to bend with: show it as it was cut
				c.skin = null
				c.skeleton = NodePath()
		root.add_child(n)
	look.free()
	return root


## Transform of node relative to ancestor, without needing a scene tree.
static func _local_to(node: Node3D, ancestor: Node) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var n: Node = node
	while n != null and n != ancestor:
		if n is Node3D:
			xf = (n as Node3D).transform * xf
		n = n.get_parent()
	return xf


## Bounds of every mesh under root, in root space.
static func bounds(root: Node3D) -> AABB:
	var box := AABB()
	var first := true
	var stack: Array = [[root, Transform3D.IDENTITY]]
	while not stack.is_empty():
		var e: Array = stack.pop_back()
		var n: Node = e[0]
		var xf: Transform3D = e[1]
		for c in n.get_children():
			if not c is Node3D:
				continue
			var cx: Transform3D = xf * (c as Node3D).transform
			if c is MeshInstance3D and (c as MeshInstance3D).mesh:
				var b := cx * (c as MeshInstance3D).mesh.get_aabb()
				box = b if first else box.merge(b)
				first = false
			stack.append([c, cx])
	return box
