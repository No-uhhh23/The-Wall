class_name GreatFungus
## The Nightfold's giant fungi: a ribbed, twisted stem on buttressed feet, a torn skirt, a sagging leathery
## cap with a rolled lip, and gills that light the stem, the ground and whoever stands beneath
## (art/shaders/great_fungus.gdshader). FungusLight throws the light.

const GLOWS := [Color(0.20, 0.72, 0.56), Color(0.92, 0.58, 0.24), Color(0.38, 0.46, 0.90)]

const LAYER := 1 << 11       # drawn in a layer of their own, which their lamps leave out

static var _mats := {}


static func material(glow: Color, power := 1.0) -> ShaderMaterial:
	var key := [glow, power]
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://art/shaders/great_fungus.gdshader")
		m.set_shader_parameter("glow", glow)
		m.set_shader_parameter("power", power)
		_mats[key] = m
	return _mats[key]


## A family of them: one tall, up to two lesser ones at its foot.
## `sides`: how finely it is cut; the hilltop giants want 48.
static func family(seed_value: int, mat: Material, sides := 24, lesser := -1) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 1 + (seed_value % 3 if lesser < 0 else lesser):
		var size := 1.0 if k == 0 else rng.randf_range(0.28, 0.55)
		var a := rng.randf() * TAU
		var foot := Vector3.ZERO if k == 0 else Vector3(cos(a), 0, sin(a)) * rng.randf_range(1.3, 2.2)
		_one(st, rng, foot, size, sides)
	st.generate_normals()
	st.index()
	st.set_material(mat)
	var arr := st.commit_to_arrays()
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, mat)
	im.generate_lods(60.0, 25.0, [])
	return im.get_mesh()


static func _one(st: SurfaceTool, rng: RandomNumberGenerator, foot: Vector3, size: float, sides: int) -> void:
	var h := rng.randf_range(5.0, 8.5) * size
	var r := h * rng.randf_range(0.058, 0.078)
	var lean := Vector2.from_angle(rng.randf() * TAU) * h * rng.randf_range(0.05, 0.17)
	var bow := Vector2.from_angle(rng.randf() * TAU) * h * rng.randf_range(0.02, 0.06)
	var pale := Color(0.50, 0.47, 0.43)
	var dark := Color(0.12, 0.10, 0.12)
	var twist := rng.randf_range(-0.9, 0.9)
	var phase := rng.randf() * TAU
	var ribs := rng.randi_range(7, 9)
	var axis := func(t: float) -> Vector3: return foot + Vector3(lean.x * t * t + bow.x * sin(t * PI), t * h - 0.3, lean.y * t * t + bow.y * sin(t * PI))
	# The stem: buttressed at the foot, deep ribs that run up into the gills.
	var rows: Array = []
	for i in 13:
		var t := i / 12.0
		var w := r * (1.0 + 1.3 * pow(1.0 - t, 6.0) + 0.75 * pow(t, 7.0)) * (1.0 + 0.05 * sin(i * 2.4 + phase))
		var row: Array = []
		for k in sides:
			var a := TAU * k / sides
			var rib := sin(a * ribs + twist * t * 3.0 + phase)
			var root := pow(1.0 - t, 7.0) * maxf(sin(a * 4.0 + phase * 2.0 + sin(a + phase)), -0.3)
			var rr := w * (1.0 + 0.13 * rib + 0.75 * root)
			var c := dark.lerp(pale, clampf(0.30 + 0.45 * t + 0.33 * rib, 0.0, 1.0))
			row.append([(axis.call(t) as Vector3) + Vector3(cos(a), 0, sin(a)) * rr, c, Vector2(float(k) / sides, t * h), Vector2(0, smoothstep(0.35, 1.0, t))])
		rows.append(row)
	_skin(st, rows, false)
	# What is left of the veil: a torn skirt round the stem.
	var at := rng.randf_range(0.62, 0.74)
	rows = []
	for i in 3:
		var row: Array = []
		for k in sides:
			var a := TAU * k / sides
			var torn := 0.5 + 0.5 * sin(a * 5.0 + phase) * sin(a * 3.0 + 1.0)
			var rr: float = r * [1.08, 1.75, 2.15][i]
			var y: float = r * [0.55, 0.15, -0.55 - 1.5 * torn][i]
			row.append([(axis.call(at) as Vector3) + Vector3(cos(a) * rr, y, sin(a) * rr), pale.darkened(0.12 * i + 0.1 * (k % 2)), Vector2(float(k) / sides, y), Vector2(0, 0.75 - 0.15 * i)])
		rows.append(row)
	_skin(st, rows, true)
	# The cap, lobed and sagging, with a lip that rolls under.
	var cap := h * rng.randf_range(0.34, 0.47)
	var tall := rng.randf_range(0.42, 0.75)
	var deep := Color(0.17, 0.15, 0.19).lerp(Color(0.30, 0.15, 0.17), rng.randf())
	var edge := Color(0.46, 0.42, 0.38).lerp(Color(0.52, 0.34, 0.31), rng.randf())
	var top: Vector3 = axis.call(1.0)
	var lobes := rng.randi_range(4, 6)
	var rim := func(k: float) -> Vector2:                                # how far out and how low the rim is, this way round
		var a := TAU * k / sides
		return Vector2(1.0 + 0.07 * sin(a * lobes + phase) + 0.05 * sin(a * 2.0 + 1.0 + phase), 0.10 * sin(a * lobes + phase + 0.6) + 0.10 * sin(a + phase))
	rows = []
	const OUT := [0.90, 0.99, 1.0, 0.93, 0.76, 0.52, 0.26, 0.05]
	const UP := [-0.24, -0.20, -0.06, 0.14, 0.40, 0.72, 0.93, 1.0]
	for i in OUT.size():
		var row: Array = []
		for k in sides:
			var a := TAU * k / sides
			var q: Vector2 = rim.call(k)
			var rr: float = cap * OUT[i] * lerpf(1.0, q.x, OUT[i])
			var y: float = cap * (UP[i] * tall - q.y * OUT[i] * OUT[i] + 0.03 * sin(a * 7.0 + i * 1.7) * OUT[i])
			row.append([top + Vector3(cos(a) * rr, y, sin(a) * rr), edge.lerp(deep, smoothstep(0.0, 4.0, i)), Vector2(float(k) / sides, y), Vector2(1, [1.0, 0.85, 0.5, 0.15, 0.0, 0.0, 0.0, 0.0][i])])
		rows.append(row)
	_skin(st, rows, false)
	# Gills, every second one standing down, from the rim in to the head of the stem.
	rows = []
	for i in 4:
		var t := i / 3.0
		var row: Array = []
		for k in sides * 3:
			var a := TAU * k / (sides * 3)
			var q: Vector2 = rim.call(k / 3.0)
			var rr: float = lerpf(cap * 0.905 * q.x, r * 1.55, t)
			var y: float = cap * (lerpf(-0.24 * tall - q.y * 0.8, 0.02, sqrt(t)) - (0.055 * smoothstep(0.0, 0.3, t) * (1.25 - t) if k % 2 else 0.0))
			row.append([top + Vector3(cos(a) * rr, y, sin(a) * rr), Color.WHITE * (0.95 if k % 2 else 0.45), Vector2(float(k) / sides, y), Vector2(2, t)])
		rows.append(row)
	_skin(st, rows, false)


static func _skin(st: SurfaceTool, rows: Array, hard: bool) -> void:
	st.set_smooth_group(-1 if hard else 0)
	for i in rows.size() - 1:
		var n: int = rows[i].size()
		for k in n:
			var l := (k + 1) % n
			var once := Vector2(1.0 if l == 0 else 0.0, 0.0)
			for v: Array in [[rows[i][k], 0.0], [rows[i][l], 1.0], [rows[i + 1][l], 1.0], [rows[i][k], 0.0], [rows[i + 1][l], 1.0], [rows[i + 1][k], 0.0]]:
				var q: Array = v[0]
				st.set_color(q[1])
				st.set_uv(q[2] + once * v[1])
				st.set_uv2(q[3])
				st.add_vertex(q[0])
