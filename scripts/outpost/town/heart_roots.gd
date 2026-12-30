extends RefCounted
## The Heart Tree: trunk, roots and limbs, one sculpted skin (tools/sculpt/
## heart_tree.py), its collision, and the stones it tipped out of the paving.
## What grows and hangs on it is in heart_crown.gd.
## The paving itself makes room in cobbles.gdshader, which reads MAP: how far
## each stone is lifted and which ones are gone.

const Strewn := preload("res://scripts/outpost/town/strewn.gd")
const Stones := preload("res://scripts/outpost/town/stones.gd")
const AT := Vector2(-12, -98)
const HALF := 10.4        # heart_tree.py's R: half the width of the piece and its map
const MAP := "res://models/town/heart_tree_map.res"
const MESH := "res://models/town/heart_tree.res"
const LIMBS := "res://models/town/heart_tree_limbs.res"
const CLEAR := 10.0       # streets for people keep this far from the middle


static func build(parent: Node3D, base: Vector3) -> Node3D:
	var root := Node3D.new()
	root.name = "HeartTree"
	root.position = base
	parent.add_child(root)
	var mi := MeshInstance3D.new()
	mi.name = "Trunk"
	mi.mesh = load(MESH)
	mi.material_override = TownMats.get_mat("heart_bark")
	mi.set_meta("town_mat", "heart_bark")
	root.add_child(mi)
	var up := MeshInstance3D.new()
	up.name = "Limbs"
	up.mesh = load(LIMBS)
	up.material_override = mi.material_override
	up.set_meta("town_mat", "heart_bark")
	root.add_child(up)
	var body := StaticBody3D.new()
	body.name = "TrunkBody"
	var low := CollisionShape3D.new()
	low.shape = load(MESH.replace(".res", "_shape.res"))
	body.add_child(low)
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 2.5
	cyl.height = 12.0
	cs.shape = cyl
	cs.position.y = 6.0
	body.add_child(cs)
	root.add_child(body)
	# the stones on edge
	var slabs: Array = mi.mesh.get_meta("slabs")
	for v in 3:
		var at: Array[Transform3D] = []
		var num := PackedFloat32Array()
		for i in range(v, slabs.size(), 3):
			var s: Array = slabs[i]
			var way := Vector3(cos(s[4]), 0, sin(s[4]))     # toward the root it leans on
			var tip := deg_to_rad(s[5])
			var x := way * cos(tip) + Vector3.UP * sin(tip)
			var z := x.cross(Vector3.UP).normalized()
			var size: float = s[3]
			at.append(Transform3D(Basis(x, z.cross(x), z).rotated(way, (float(s[6]) - 0.5) * 0.5) * Basis.from_scale(Vector3(size, size * 0.75, size * 1.1)),
				Vector3(s[0], float(s[1]) + sin(tip) * size * 0.40, s[2]) - way * size * 0.30))
			num.append(s[6])
		for lod in 2:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_custom_data = true
			mm.use_colors = true      # or the Compatibility renderer draws them white once they come from the cache
			mm.mesh = Stones.mesh("flat", v, lod)
			mm.instance_count = at.size()
			for i in at.size():
				Strewn.at(mm, i, at[i])
				Strewn.tint(mm, i, Color.WHITE)
				Strewn.data(mm, i, Color(num[i], 0.40 + num[i] * 0.3, 1.0, 0.0))
			var m := MultiMeshInstance3D.new()
			m.multimesh = mm
			m.material_override = TownMats.get_mat("drystone")
			m.set_meta("town_mat", "drystone")
			m.visibility_range_begin = 18.0 * lod
			m.visibility_range_end = [18.0, 60.0][lod]
			root.add_child(m)
	return root


## Tells the paving's material where the roots are.
static func tell_paving(mat: ShaderMaterial) -> void:
	mat.set_shader_parameter("root_map", load(MAP))
	mat.set_shader_parameter("root_rect", Vector4(AT.x - HALF, AT.y - HALF, HALF * 2.0, HALF * 2.0))
