extends SceneTree
## Shapes the dead giant's ribs over the cave's mouth (CaveDressing.ribs() says
## where they stand) and saves models/cave/ribs.res, with levels of detail.
## Run: godot --headless --path . --script res://tools/cave/ribs.gd

const RINGS := 110
const SIDES := 30


func _initialize() -> void:
	var im := ImporterMesh.new()
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var ids := PackedInt32Array()
	var list: Array = CaveDressing.ribs()
	for i in list.size():
		var r: Dictionary = list[i]
		_rib(v, uv, ids, r.path, r.radius, r.seed, r.get("broken", 1.0))
		if r.has("broken"):      # the piece that came off lies at its foot
			var foot: Vector3 = (r.path as Curve3D).get_point_position(0)
			var s := signf(foot.x)
			var piece := Curve3D.new()
			piece.add_point(Vector3(foot.x - s * 3.4, 0.30, foot.z + 2.4), Vector3.ZERO, Vector3(-s * 1.3, 0.35, 0.5))
			piece.add_point(Vector3(foot.x - s * 6.6, 0.12, foot.z + 4.6), Vector3(s * 1.1, 0.45, -0.9))
			_rib(v, uv, ids, piece, float(r.radius) * 0.42, int(r.seed) + 9, 1.0, true)
	# smooth normals; the two ends of each ring share theirs
	var n := PackedVector3Array()
	n.resize(v.size())
	for t in range(0, ids.size(), 3):
		var f := (v[ids[t + 2]] - v[ids[t]]).cross(v[ids[t + 1]] - v[ids[t]])
		for k in 3:
			n[ids[t + k]] += f
	var row := SIDES + 1
	for k in range(0, v.size(), row):
		var both := n[k] + n[k + SIDES]
		n[k] = both
		n[k + SIDES] = both
	for k in n.size():
		n[k] = n[k].normalized()
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_INDEX] = ids
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a)
	im.generate_lods(60.0, 25.0, [])
	print("ribs: %d points, %d triangles, saved %d" % [v.size(), ids.size() / 3, ResourceSaver.save(im.get_mesh(), "res://models/cave/ribs.res", ResourceSaver.FLAG_COMPRESS)])
	OS.kill(OS.get_process_id())


## One rib: flattened and grooved along the inside, knobbed at the root, waisted,
## lumpy, drawn to a worn point, or snapped off in splinters at `upto`.
func _rib(v: PackedVector3Array, uv: PackedVector2Array, ids: PackedInt32Array, path: Curve3D, r0: float, sd: int, upto: float, loose := false) -> void:
	var no := FastNoiseLite.new()
	no.seed = sd
	no.frequency = 1.0
	no.fractal_octaves = 3
	var long := path.get_baked_length()
	var mid := path.sample_baked(long * 0.5)
	var start := v.size() / (SIDES + 1)
	var rings := RINGS if not loose else 40
	for j in rings + 1:
		var t := float(j) / rings
		var s := t * upto
		var c := path.sample_baked(long * s, true)
		var along := (path.sample_baked(minf(long * s + 0.2, long), true) - path.sample_baked(maxf(long * s - 0.2, 0.0), true)).normalized()
		c += Vector3(no.get_noise_2d(s * 1.6, 3.0), no.get_noise_2d(s * 1.6, 9.0), no.get_noise_2d(s * 1.6, 15.0)) * r0 * 0.45
		var wide := Vector3(0, 0, 1)      # the flat of a rib runs along the body
		wide = (wide - along * wide.dot(along)).normalized()
		var inn := along.cross(wide)
		if inn.dot(mid - Vector3(0, 1, mid.z) - c + Vector3(0, 0, c.z)) > 0.0 and not loose:
			inn = -inn
		var r := r0 * (1.0 - 0.62 * pow(s, 1.3)) * (1.0 + 0.09 * no.get_noise_2d(s * 4.0, 40.0))
		r *= 1.0 + 0.45 * exp(-pow(s / 0.05, 2.0)) - 0.12 * exp(-pow((s - 0.16) / 0.07, 2.0))
		if loose:
			r = r0 * (1.0 - 0.45 * t) * (1.0 + 0.12 * no.get_noise_2d(s * 6.0, 40.0)) * smoothstep(-0.05, 0.05, t)
		if upto >= 1.0:
			r *= sqrt(maxf(1.0 - pow(clampf((s - 0.72) / 0.28, 0.0, 1.0), 2.2), 0.0006))
		for k in SIDES + 1:
			var a := TAU * (k % SIDES) / SIDES
			var q := Vector2(cos(a), sin(a))
			# across the flat, across the thin way; a groove along the inside
			var w := 1.0 + 0.07 * no.get_noise_3d(q.x * 0.9, q.y * 0.9, s * 7.0) + 0.035 * no.get_noise_3d(q.x * 5.0, q.y * 5.0, s * long * 1.3)
			w -= 0.20 * exp(-pow((a - PI * 1.5) / 0.42, 2.0)) * smoothstep(0.03, 0.15, s)
			var p := c + (wide * q.x + inn * q.y * 0.60) * r * w
			if upto < 1.0 and t > 0.93:      # splinters
				p += along * r * (0.9 * no.get_noise_2d(q.x * 2.6 + 50.0, q.y * 2.6) + 0.5) * (t - 0.93) / 0.07
				if j == rings:
					p = c + (p - c) * 0.25 - along * r * 0.5
			v.append(p)
			uv.append(Vector2(float(k) / SIDES, long * s))
	for j in rings:
		for k in SIDES:
			var p := (start + j) * (SIDES + 1) + k
			var o := p + SIDES + 1
			ids.append_array([p, o, p + 1, p + 1, o, o + 1])
