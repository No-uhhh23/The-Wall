extends SceneTree
## The ledge the mounts stand on in the Stables: models/mounts/ledge.res.
##   godot --headless --path . --script res://tools/bake_mount_ledge.gd
## A broad worn top, a rounded lip, then broken beds down into the haze. About
## 1 across at the top; mount_stage.gd scales it to the animal.

const AROUND := 224
const RINGS := 104


func _initialize() -> void:
	var n := FastNoiseLite.new()
	n.seed = 23
	n.frequency = 0.9
	n.fractal_octaves = 4
	var side := Curve2D.new()      # x = radius, y = height
	for p in [[0.0, 0.0], [0.95, 0.0], [1.22, -0.025], [1.36, -0.09], [1.42, -0.20], [1.58, -0.26], [1.64, -0.42], [1.82, -0.50], [1.88, -0.78], [2.1, -0.95], [2.2, -1.5], [2.5, -2.2]]:
		side.add_point(Vector2(p[0], p[1]))
	var v := PackedVector3Array()
	var ix := PackedInt32Array()
	for r in RINGS + 1:
		var at := side.sample_baked(side.get_baked_length() * pow(float(r) / RINGS, 0.9))
		var edge := smoothstep(1.0, 1.5, at.x)
		for a in AROUND:
			var d := Vector3(cos(TAU * a / AROUND), 0, sin(TAU * a / AROUND))
			var p := d * at.x
			var lobe := n.get_noise_2d(d.x * 1.5, d.z * 1.5) * 0.55
			var own := n.get_noise_3d(p.x * 2.6, at.y * 7.0, p.z * 2.6)
			# flat where the feet stand, swelling a little beyond
			var swell := n.get_noise_2d(p.x * 1.6 + 9.0, p.z * 1.6) * 0.07 * smoothstep(0.55, 1.1, at.x) + n.get_noise_2d(p.x * 7.0, p.z * 7.0) * 0.012 * smoothstep(0.3, 0.8, at.x)
			v.append(d * at.x * (1.0 + (lobe * 0.6 + own * 0.20) * edge) + Vector3(0, at.y + swell + own * 0.10 * edge, 0))
	for r in RINGS:
		for a in AROUND:
			var i := r * AROUND + a
			var j := r * AROUND + (a + 1) % AROUND
			ix.append_array([i, i + AROUND, j, j, i + AROUND, j + AROUND])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p in v:
		st.add_vertex(p)
	for i in ix:
		st.add_index(i)
	st.generate_normals()
	var m := st.commit()
	var ns: PackedVector3Array = m.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
	print("up at the top: ", ns[AROUND * 20], "  vertices ", v.size())
	ResourceSaver.save(m, "res://models/mounts/ledge.res", ResourceSaver.FLAG_COMPRESS)
	OS.kill(OS.get_process_id())      # the autoloads would hold a plain quit() up
