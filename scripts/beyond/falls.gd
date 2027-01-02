extends RefCounted
## Falling water for places one walks up to: behind the falls of a hidden cave, off a floating island.
## Each thread of it follows its own throw from the lip, as far out as it was quick, as water does.

const SHADER := preload("res://art/shaders/beyond_fall.gdshader")
const GRAVITY := 9.8


static func material(grain := 1.0, loose := 0.0, churn := 0.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("noise_tex", BeyondTerrainTex.noise_texture())
	m.set_shader_parameter("grain", grain)
	m.set_shader_parameter("loose", loose)
	m.set_shader_parameter("churn", churn)
	return m


## From its lip at the origin (x across, +z out) `drop` metres down. `throw` m/s over the lip; `spread` how much wider it
## lands; `fade` the share of the drop, at its end, in which it goes up in mist (0: it lands).
static func sheet(width: float, drop: float, throw: float, seed_value: int, spread := 0.12, fade := 0.0) -> ArrayMesh:
	var cols := clampi(int(width * 4.0), 16, 40)
	const ROWS := 22
	const LIP := 3      # rows before it leaves the rock
	var pull := FastNoiseLite.new()
	pull.seed = seed_value
	pull.frequency = 0.9 / maxf(width * 0.25, 0.8)
	var whole := sqrt(2.0 * drop / GRAVITY)
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var col := PackedColorArray()
	for i in cols + 1:
		var u := float(i) / cols
		var side := absf(u - 0.5) * 2.0
		var x := (u - 0.5) * width
		var quick := throw * (1.0 + 0.8 * pull.get_noise_1d(x)) * (1.0 - 0.45 * side * side)
		var dip := 0.16 * pull.get_noise_1d(x * 1.7 + 50.0) + 0.22 * side * side      # the lip is no ruler
		for j in ROWS + 1:
			var t := (j - LIP) / float(ROWS - LIP) * whole
			var p := Vector3(x, dip, quick * t)
			if t > 0.0:
				p.y -= 0.5 * GRAVITY * t * t
				p.x *= 1.0 + spread * t / whole
				p.x += 0.10 * t * pull.get_noise_1d(x * 2.3 + 90.0)
			else:      # a skin over the rock
				p = Vector3(x, dip + 0.02, maxf(0.8, throw) * t * 0.9)
			v.append(p)
			uv.append(Vector2(x, t))
			var down := maxf(t, 0.0) / whole
			col.append(Color(smoothstep(0.02, 1.0, down), smoothstep(0.72, 1.0, side), 0.0,
				smoothstep(0.0, 2.0, float(j)) * (1.0 - smoothstep(1.0 - fade, 1.0, down * down) if fade > 0.0 else 1.0)))
	var idx := PackedInt32Array()
	for i in cols:
		for j in ROWS:
			var o := i * (ROWS + 1) + j
			idx.append_array([o, o + ROWS + 1, o + 1, o + 1, o + ROWS + 1, o + ROWS + 2])
	return _mesh(v, uv, col, idx)


## The white water where it strikes, lying on the pool: x across, z out from under it.
static func churn(width: float, reach: float) -> ArrayMesh:
	const N := 14
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var col := PackedColorArray()
	for i in N * 2 + 1:
		for j in N + 1:
			var q := Vector2(float(i) / N - 1.0, float(j) / N * 2.0 - 0.7)      # across, out
			v.append(Vector3(q.x * (width * 0.5 + reach * 0.5), 0, q.y * reach))
			uv.append(Vector2(v[-1].x, v[-1].z))
			var d := Vector2(maxf(absf(q.x) - 0.45, 0.0) / 0.55, q.y / (1.3 if q.y > 0.0 else 0.7)).length()
			col.append(Color(0, 0, 0, 1.0 - smoothstep(0.1, 1.0, d)))
	var idx := PackedInt32Array()
	for i in N * 2:
		for j in N:
			var o := i * (N + 1) + j
			idx.append_array([o, o + N + 1, o + 1, o + 1, o + N + 1, o + N + 2])
	return _mesh(v, uv, col, idx)


static func _mesh(v: PackedVector3Array, uv: PackedVector2Array, col: PackedColorArray, idx: PackedInt32Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	for i in v.size():
		st.set_uv(uv[i])
		st.set_color(col[i])
		st.add_vertex(v[i])
	for i in idx:
		st.add_index(i)
	st.generate_normals()
	return st.commit()
