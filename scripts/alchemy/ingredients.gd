extends RefCounted
## What goes into Lily's pot, as things you can see: sprigs of the garden's own
## plants and the monster parts from the loot shelves, sized for the bench.

const Items := preload("res://scripts/alchemy/alchemy_items.gd")
const Herbs := preload("res://scripts/plants/herbs.gd")

static var _leaf_mesh: ArrayMesh
static var _bit_mat: ShaderMaterial


## A handful of `n` of one ingredient, about 0.13 m across, foot at the origin.
static func handful(id: String, n := 1) -> Node3D:
	var root := Node3D.new()
	root.name = id
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id)
	if Items.HERBS.has(id):
		var kind := "spikes" if id == "lavender" else ("bush" if id == "sage" else "flowers")
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = Herbs.mesh(kind, 0)
		var box := mm.mesh.get_aabb()
		mm.instance_count = n
		for i in n:
			var s := 0.15 / maxf(box.size.y, 0.05)
			var lay := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, deg_to_rad(rng.randf_range(48, 66)))
			mm.set_instance_transform(i, Transform3D(lay.scaled(Vector3.ONE * s), Vector3((i - (n - 1) * 0.5) * 0.04, 0.012 + i * 0.008, rng.randf_range(-0.02, 0.02) - 0.05)))
			mm.set_instance_color(i, Color.WHITE)
			mm.set_instance_custom_data(i, Items.HERBS[id].color)
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = Herbs.material()
		root.add_child(mmi)
		return root
	for i in mini(n, 3):
		var part := LootModels.build(StringName(id))
		var box := LootModels.bounds(part)
		var s := 0.085 / maxf(maxf(box.size.x, box.size.y), 0.05)
		part.scale = Vector3.ONE * s
		part.rotation.y = rng.randf() * TAU
		part.position = Vector3((i - (mini(n, 3) - 1) * 0.5) * 0.06, -box.position.y * s, rng.randf_range(-0.015, 0.015))
		root.add_child(part)
	return root


static func color_of(id: String) -> Color:
	if Items.HERBS.has(id):
		return Items.HERBS[id].color
	if LootCatalog.has_item(StringName(id)):
		return Color(String(LootCatalog.art_of(StringName(id), LootCatalog.get_item(StringName(id)))[1]))
	return Color(0.75, 0.68, 0.55)


## Torn leaves and petals for the mortar: one MultiMesh, coloured per bit.
static func bits(ids: Array, count: int) -> MultiMeshInstance3D:
	if _leaf_mesh == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var rim := []      # a leaf's outline, its edges curling up
		for k in 14:
			var a := TAU * k / 14.0
			rim.append(Vector3(cos(a), 0.13 * absf(sin(a)) + 0.10 * cos(a) * cos(a), -sin(a) * (0.46 - 0.10 * cos(a))))
		for k in rim.size():
			for v: Vector3 in [Vector3(0, 0.02, 0), rim[(k + 1) % rim.size()], rim[k]]:
				st.set_color(Color.WHITE * (0.8 if v == Vector3(0, 0.02, 0) else 1.0))
				st.add_vertex(v)
		st.generate_normals()
		_leaf_mesh = st.commit()
		_bit_mat = ArtStyle.toon(Color.WHITE, {"use_vertex_color": true, "paint_scale": 60.0, "paint_strength": 0.12, "rim_strength": 0.1})
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _leaf_mesh
	mm.instance_count = count
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in count:
		var c := color_of(ids[i % ids.size()])
		if Items.HERBS.has(ids[i % ids.size()]) and i % 3 == 0:
			c = Color(0.36, 0.5, 0.24)
		mm.set_instance_color(i, c.darkened(rng.randf() * 0.3))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = _bit_mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mmi
