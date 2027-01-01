extends Node3D
const PaceJobs := preload("res://scripts/ui/loading/load_pace.gd")   # jobs that say themselves when done
## The far land in front of the cliff, close enough to look at through a spyglass.
##
## CliffVista's own mesh has 1.4 degree triangles: fine at a glance, cones and
## flat facets through a lens. This lays a fan with 4x finer triangles over the
## part people look at (2.4 to 24 km out, 104 degrees to each side), with eroded
## gullies the coarse mesh cannot carry. It is always shown: 830k triangles at
## its finest, some 330k of them drawn in the widest view.
##
## open(true) adds what only a lens can see: the trees of the forests, and the
## few things worth finding (VistaSights).
##
## Everything is worked out on worker threads and kept in user://.

const VERSION := 16
const COLS := 800                    # along the bearing
const HALF_ANGLE := 104.0            # (past the plateau's own corners: the join must not be seen) degrees to each side of straight out
const SECTORS := 10
## Each sector lies in rings, so that each is drawn only as fine as its own
## distance shows (`lods`): whole, a sector was drawn as fine as its nearest rock.
const RINGS := [2300.0, 4200.0, 7500.0, 13000.0, 24000.0]
## How much of a coarser version's worst error counts, ring by ring: further off haze lies over it.
const RING_EASE := [0.5, 0.25, 0.18, 0.15]
const NEAR := 2300.0
const FAR := 24000.0
## The coarse land leaves off here (see `cut` in vista_terrain_cut.gdshader).
const CUT := Vector2(2400.0, 103.0)
const TREE_STEP := 25.0
const TREE_NEAR := 2700.0
const TREE_FAR := 10000.0
const TREE_SHADER := preload("res://scenes/vista/materials/vista_tree.gdshader")
const TREE_LOOK := {"band_softness": 0.25, "band_offset": 0.0, "rim_strength": 0.0, "half_tone": 0.4, "reach": Vector2(TREE_FAR * 0.85, TREE_FAR)}
const Sights := preload("res://scripts/vista/vista_sights.gd")

signal ready_to_view

var vista: CliffVista
var material: Material
var is_ready := false

var _rows: int
var _ratio: float
var _h := PackedFloat32Array()       # height, row by row (rows run outward)
var _cols: Array = []                # per row: [colours, custom, uv2]
var _sectors: Array = []             # mesh arrays
var _trees: Array = []               # [sector][species] -> MultiMesh buffer
var _meshes_up := 0
var _task := -1
var _done := false
var _leaving := false
var _lens: Node3D                    # trees and sights, built at the first look
var _want_lens := false
var _noise_img: Image
var _gully: FastNoiseLite
var _bend: FastNoiseLite             # flutes and buttresses: pushes the slopes in and out


func start(v: CliffVista, mat: Material, detail: Texture2D) -> void:
	_prepare(v, mat, detail)
	if not TownAhead.running() or is_kept():      # or _process() starts it, once the copy of the game has made it
		_task = PaceJobs.add_task(_work, false, "Vista front")


func _prepare(v: CliffVista, mat: Material, detail: Texture2D) -> void:
	vista = v
	material = mat
	_ratio = 1.0 + deg_to_rad(HALF_ANGLE * 2.0) / COLS
	_rows = int(ceil(log(FAR / NEAR) / log(_ratio))) + 1
	_noise_img = detail.get_image()
	_gully = FastNoiseLite.new()
	_gully.seed = v.world_seed + 41
	_gully.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_gully.frequency = 1.0 / 1500.0
	_gully.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_gully.fractal_octaves = 4
	_gully.domain_warp_enabled = true
	_gully.domain_warp_amplitude = 260.0
	_gully.domain_warp_frequency = 1.0 / 1900.0
	_bend = FastNoiseLite.new()
	_bend.seed = v.world_seed + 87
	_bend.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_bend.frequency = 1.0 / 900.0
	_bend.fractal_type = FastNoiseLite.FRACTAL_FBM
	_bend.fractal_octaves = 3      # nothing finer than the mesh can carry: that made paper triangles
	_bend.fractal_gain = 0.58


static func is_kept() -> bool:
	var v := CliffVista.new()
	var at := path_for(v.world_seed)
	v.free()
	return FileAccess.file_exists(at)


## Works the land out and keeps it on disk, nothing else (town_ahead.gd, on a thread).
static func keep() -> void:
	if is_kept():
		return
	var v := CliffVista.new()
	v._make_noise()
	v._make_textures()
	var f: Node3D = (load("res://scripts/vista/vista_front.gd") as GDScript).new()
	f._prepare(v, null, v._detail_tex)
	f._work()
	f.free()
	v.free()


func _exit_tree() -> void:
	_leaving = true      # the worker stops at its next row, so leaving never waits for the whole land
	if _task != -1:
		PaceJobs.task_wait(_task)
		_task = -1


func _process(_delta: float) -> void:
	if _task == -1 and not _done and (is_kept() or not TownAhead.running()):
		_task = PaceJobs.add_task(_work, false, "Vista front")
	if _task != -1:
		if not PaceJobs.task_done(_task):
			return
		PaceJobs.task_wait(_task)
		_task = -1
		_done = true
	if _done and _meshes_up < _sectors.size():      # one a frame: no hitch
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _sectors[_meshes_up][0], [], _sectors[_meshes_up][1],
				Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		var mi := MeshInstance3D.new()
		mi.name = "Land%d" % _meshes_up
		mi.mesh = am
		mi.material_override = material
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		add_child(mi)
		_meshes_up += 1
		if _meshes_up == _sectors.size():
			for c in get_children():
				(c as Node3D).visible = true
			_sectors.clear()
			_cols.clear()
			vista.cut_front(CUT)
			vista.seat_crystals()
			is_ready = true
			if _want_lens:
				open(true)
			ready_to_view.emit()
	if is_ready and _lens == null:
		set_process(false)


## The things only a lens can show, on or off.
func open(on: bool) -> void:
	_want_lens = on
	if not is_ready:
		return
	if on and _lens == null:
		_lens = Node3D.new()
		_lens.name = "Lens"
		add_child(_lens)
		_plant_trees()
		var s: Node3D = Sights.new()
		s.name = "Sights"
		_lens.add_child(s)
		s.build(self)
	if _lens:
		_lens.visible = on


## Things worth finding: [{name, at (global)}]. Empty until the first look.
func sights() -> Array:
	var s := _lens.get_node_or_null("Sights") if _lens else null
	return s.spots() if s else []


# ---------------------------------------------------------------- worker

func _cache_path() -> String:
	return path_for(vista.world_seed)


static func path_for(world_seed: int) -> String:
	return "user://vista_front_v%d_%d_%d_%d.bin" % [VERSION, CliffVista.CACHE_VERSION, world_seed, COLS]


func _work() -> void:
	if vista.use_cache:
		var f := FileAccess.open(_cache_path(), FileAccess.READ)
		if f:
			var got: Variant = f.get_var()
			if got is Dictionary and got.has("trees"):
				_h = got.h
				_sectors = got.sectors
				_trees = got.trees
				return
	_h.resize(_rows * (COLS + 1))
	_cols.resize(_rows)
	var parts: Array = []
	parts.resize(_rows)
	for i in _rows:      # about 2 s in all, on this one worker: a group job in here never came back
		if _leaving:
			return
		parts[i] = _row(i)
		var heights: PackedFloat32Array = parts[i][0]
		for j in COLS + 1:
			_h[i * (COLS + 1) + j] = heights[j]
	_soften()
	_cols = parts
	for s in SECTORS:
		for k in RINGS.size() - 1:
			if _leaving:
				return
			var arr := _sector(s, _ring_row(RINGS[k]), _ring_row(RINGS[k + 1]))
			_sectors.append([arr, lods(arr, RING_EASE[k])])
	for s in SECTORS:
		if _leaving:
			return
		_trees.append(_sector_trees(s))
	if vista.use_cache:
		var f := FileAccess.open(_cache_path() + ".part", FileAccess.WRITE)
		if f:
			f.store_var({"h": _h, "sectors": _sectors, "trees": _trees})
			f.close()
			DirAccess.rename_absolute(_cache_path() + ".part", _cache_path())      # whole, or not there


func _radius(i: int) -> float:
	return minf(NEAR * pow(_ratio, i), FAR)


func _angle(j: int) -> float:
	return deg_to_rad(lerpf(-HALF_ANGLE, HALF_ANGLE, float(j) / COLS))


func _row(i: int) -> Array:
	var r := _radius(i)
	var hs := PackedFloat32Array()
	var col := PackedColorArray()
	var cus := PackedByteArray()
	var uv := PackedVector2Array()
	var o := []
	o.resize(15)
	for j in COLS + 1:
		var a := _angle(j)
		var x := sin(a) * r
		var z := cos(a) * r
		# Towards the two sides it comes back to the coarse land's own shape, which
		# goes on there: the join stood as an upright line from sky to valley.
		var out := smoothstep(NEAR + 100.0, 4300.0, r) * (1.0 - smoothstep(90.0, 102.0, absf(rad_to_deg(a))))
		# Read the land a little aside, so a hill's sides run in flutes and
		# buttresses and no mountain is a plain cone.
		vista._sample(x + _bend.get_noise_2d(x, z) * 520.0 * out, z + _bend.get_noise_2d(x + 7000.0, z) * 520.0 * out, o)
		var y: float = o[0]
		# Water has cut the slopes: ridges and gullies, deeper the higher the land.
		var up := y - CliffVista.FLOOR
		var amp := clampf((up - 90.0) * 0.30, 0.0, 330.0) * out
		if amp > 0.0:
			var cut := _gully.get_noise_2d(x, z)
			y += (cut * 0.5 + 0.18) * amp
			# Broken ledges, wandering up and down along the face.
			var f := (y + _bend.get_noise_2d(x - 3000.0, z) * 260.0) / 135.0
			var part := f - floorf(f)
			y += (smoothstep(0.3, 0.8, part) - part) * 135.0 * 0.4 * minf(amp / 160.0, 1.0)
			# Hollows lie in shade.
			var shade := lerpf(1.0, clampf(0.80 + cut * 0.65, 0.38, 1.15), minf(amp / 120.0, 1.0))
			for k in [1, 2, 3, 5, 6, 7]:
				o[k] = float(o[k]) * shade
		hs.append(y)
		col.append(Color(o[1], o[2], o[3], o[4]))
		for k in 4:
			cus.append(clampi(int(float(o[5 + k]) * 255.0), 0, 255))
		uv.append(Vector2(o[9], o[10]))
	return [hs, col, cus, uv]


func _point(i: int, j: int) -> Vector3:
	var r := _radius(i)
	var a := _angle(j)
	return Vector3(sin(a) * r, _h[i * (COLS + 1) + j], cos(a) * r)


## The row at a distance.
func _ring_row(r: float) -> int:
	return clampi(int(round(log(r / NEAR) / log(_ratio))), 0, _rows - 1) if r < FAR else _rows - 1


## Coarser versions of a mesh for further off: {error in metres: indices}, as
## ArrayMesh.add_surface_from_arrays takes them. Outer edges stay as they are,
## so neighbours always meet.
static func lods(arr: Array, share := 1.0) -> Dictionary:
	var plain := []      # (own data and second UV are not needed to choose, and need format flags)
	plain.resize(Mesh.ARRAY_MAX)
	for k in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_INDEX]:
		plain[k] = arr[k]
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, plain)
	im.generate_lods(60.0, 25.0, [])
	var got := {}
	var last := 0.0
	for i in im.get_surface_lod_count(0):
		var idx := im.get_surface_lod_indices(0, i)
		if not idx.is_empty():
			last = maxf(im.get_surface_lod_size(0, i) * share, last + 0.001)
			got[last] = idx
	return got


func _sector(s: int, i0: int, i1: int) -> Array:
	var n := COLS / SECTORS
	var j0 := s * n
	var v := PackedVector3Array()
	var nr := PackedVector3Array()
	var col := PackedColorArray()
	var cus := PackedByteArray()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for i in range(i0, i1 + 1):
		var c: PackedColorArray = _cols[i][1]
		var u: PackedVector2Array = _cols[i][3]
		for j in range(j0, j0 + n + 1):
			v.append(_point(i, j))
			# Read wide, so no single triangle shows in the light or the snow.
			var out := _point(mini(i + 1, _rows - 1), j) - _point(maxi(i - 1, 0), j) \
				+ _point(mini(i + 2, _rows - 1), j) - _point(maxi(i - 2, 0), j)
			var side := _point(i, mini(j + 1, COLS)) - _point(i, maxi(j - 1, 0)) \
				+ _point(i, mini(j + 2, COLS)) - _point(i, maxi(j - 2, 0))
			nr.append(out.cross(side).normalized())
			col.append(c[j])
			uv.append(u[j])
		cus.append_array((_cols[i][2] as PackedByteArray).slice(j0 * 4, (j0 + n + 1) * 4))
	for i in range(i0, i1):
		for j in n:
			var a := (i - i0) * (n + 1) + j
			var b := a + 1
			var c := a + n + 1
			var d := c + 1
			# Fold each square along the ridge or gully that crosses it. One fixed
			# diagonal cut every crest into saw teeth: hard triangles through a lens.
			if _bump(i, j0 + j + 1, 1) + _bump(i + 1, j0 + j, 1) <= _bump(i, j0 + j, -1) + _bump(i + 1, j0 + j + 1, -1):
				idx.append_array([a, b, c, b, d, c])
			else:
				idx.append_array([a, b, d, a, d, c])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nr
	arr[Mesh.ARRAY_COLOR] = col
	arr[Mesh.ARRAY_CUSTOM0] = cus
	arr[Mesh.ARRAY_TEX_UV2] = uv
	arr[Mesh.ARRAY_INDEX] = idx
	return arr


## How sharply the land bends at a point along one diagonal (way = +1: the one
## that runs out and to the left). The straighter one is the better fold.
func _bump(i: int, j: int, way: int) -> float:
	var i0 := maxi(i - 1, 0)
	var i1 := mini(i + 1, _rows - 1)
	var w := COLS + 1
	return absf(_h[i0 * w + clampi(j + way, 0, COLS)] + _h[i1 * w + clampi(j - way, 0, COLS)] - 2.0 * _h[i * w + j])


## No point stands alone: every height leans a little on its neighbours, so
## crests one point wide do not end in needles.
func _soften() -> void:
	var w := COLS + 1
	var was := _h.duplicate()
	for i in range(1, _rows - 1):
		if _leaving:
			return
		for j in range(1, COLS):
			var k := i * w + j
			_h[k] = was[k] * 0.36 + (was[k - 1] + was[k + 1] + was[k - w] + was[k + w]) * 0.11 \
				+ (was[k - w - 1] + was[k - w + 1] + was[k + w - 1] + was[k + w + 1]) * 0.05


## Height of the fine land under a point of the fan, vista space.
func ground(x: float, z: float) -> float:
	var r := sqrt(x * x + z * z)
	var fi := clampf(log(maxf(r, NEAR) / NEAR) / log(_ratio), 0.0, _rows - 1.001)
	var fj := clampf((rad_to_deg(atan2(x, z)) + HALF_ANGLE) / (HALF_ANGLE * 2.0) * COLS, 0.0, COLS - 0.001)
	var i := int(fi)
	var j := int(fj)
	var k := i * (COLS + 1) + j
	return lerpf(lerpf(_h[k], _h[k + 1], fj - j), lerpf(_h[k + COLS + 1], _h[k + COLS + 2], fj - j), fi - i)


# ---------------------------------------------------------------- forests

func _tex(u: float, v: float) -> float:
	var n := _noise_img.get_width()
	var x := fposmod(u, 1.0) * n
	var y := fposmod(v, 1.0) * n
	return _noise_img.get_pixel(int(x) % n, int(y) % n).r


## The same patches the ground shader paints as forest floor.
func _detail_free(x: float, z: float, m: float) -> float:
	var a := _tex(x / m, z / m)
	var b := _tex((0.62 * x - 0.78 * z) / (m * 1.37) + 0.21, (0.78 * x + 0.62 * z) / (m * 1.37) + 0.21)
	return clampf(0.5 + (a + b - 1.0) * 0.7, 0.0, 1.0)


func _sector_trees(s: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = vista.world_seed + 500 + s
	var a0 := _angle(s * COLS / SECTORS)
	var a1 := _angle((s + 1) * COLS / SECTORS)
	var crowns := PackedFloat32Array()
	var conifers := PackedFloat32Array()
	var o := []
	o.resize(15)
	var r := TREE_NEAR
	var top := vista.global_y
	while r < TREE_FAR:
		var n := int(r * (a1 - a0) / TREE_STEP)
		for k in n:
			var a := lerpf(a0, a1, (k + rng.randf()) / n)
			var rr := r + rng.randf() * TREE_STEP
			var x := sin(a) * rr
			var z := cos(a) * rr
			var d1 := _detail_free(x, z + 40.0, 1100.0)      # the vista stands 40 m out
			var d2 := _detail_free(x + (d1 - 0.5) * 330.0, z + 40.0 + (d1 - 0.5) * 330.0, 210.0)
			var forest := smoothstep(0.42, 0.50, d1 * 0.6 + d2 * 0.4)
			if rng.randf() > maxf(forest * 0.96, 0.025):
				continue
			var y := ground(x, z)
			if y < vista.water_level + 6.0:
				continue
			var slope := maxf(absf(ground(x + 14.0, z) - y), absf(ground(x, z + 14.0) - y)) / 14.0
			if slope > 0.62:
				continue
			vista._sample(x, z, o)
			var wooded: float = o[4]
			if rng.randf() > wooded * 2.2 or y + top > float(o[9]) - 60.0:
				continue
			var magic: float = o[13]
			var high := smoothstep(-2150.0, -1750.0, y)
			var conifer := rng.randf() < 0.16 + 0.75 * high
			var size := rng.randf_range(20.0, 34.0) * (1.25 if conifer else 1.0) * (0.75 if forest < 0.2 else 1.0)
			var wide := size * rng.randf_range(0.85, 1.15)
			var yaw := rng.randf() * TAU
			var c := Color(0.13, 0.25, 0.13) if conifer else Color(0.19, 0.31, 0.13).lerp(Color(0.34, 0.36, 0.14), rng.randf() * rng.randf())
			c = c.lerp(Color(0.10, 0.40, 0.36), magic * rng.randf_range(0.5, 1.0))
			c = c * rng.randf_range(0.8, 1.2)
			var one := PackedFloat32Array([
				cos(yaw) * wide, 0.0, sin(yaw) * wide, x,
				0.0, size, 0.0, y - size * 0.04,
				-sin(yaw) * wide, 0.0, cos(yaw) * wide, z,
				c.r, c.g, c.b, magic])
			if conifer:
				conifers.append_array(one)
			else:
				crowns.append_array(one)
		r += TREE_STEP
	return [crowns, conifers]


func _plant_trees() -> void:
	var meshes := [round_tree(), conifer()]
	var mat := vista._material(TREE_SHADER, TREE_LOOK)
	for s in _trees.size():
		for k in 2:
			var buf: PackedFloat32Array = _trees[s][k]
			if buf.is_empty():
				continue
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_custom_data = true
			mm.mesh = meshes[k]
			mm.instance_count = buf.size() / 16
			mm.buffer = buf
			var mi := MultiMeshInstance3D.new()
			mi.name = "Trees%d_%d" % [s, k]
			mi.multimesh = mm
			mi.material_override = mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_lens.add_child(mi)
	_trees.clear()


## One unit high. Lumps of leaves on a short trunk; COLOR.r = shade.
static func round_tree() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := FastNoiseLite.new()
	n.frequency = 2.2
	_lathe(st, [Vector2(0.045, 0.0), Vector2(0.03, 0.4)], 5, 0.0, null)
	for l: Array in [[Vector3(0, 0.62, 0), 0.36], [Vector3(0.2, 0.5, 0.1), 0.24], [Vector3(-0.17, 0.47, -0.15), 0.25], [Vector3(-0.05, 0.5, 0.22), 0.22],
			[Vector3(0.10, 0.80, -0.06), 0.2], [Vector3(0.05, 0.44, -0.24), 0.2]]:
		_lump(st, l[0], l[1], n)
	st.index()
	return _with_lods(st)


static func conifer() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := FastNoiseLite.new()
	n.frequency = 3.0
	_lathe(st, [Vector2(0.03, 0.0), Vector2(0.025, 0.2)], 5, 0.0, null)
	for k in 5:
		var y := 0.13 + k * 0.16
		var r := 0.235 * (1.0 - k * 0.185)
		_lathe(st, [Vector2(r * 0.45, y + 0.012), Vector2(r, y), Vector2(r * 0.45, y + 0.13), Vector2(0.0, y + 0.25)], 9, 1.0, n)
	st.index()
	return _with_lods(st)


static func _with_lods(st: SurfaceTool) -> ArrayMesh:
	var arr := st.commit_to_arrays()
	# A MultiMesh's own scale is not counted: errors as on a tree some 34 m tall.
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], lods(arr, 34.0))
	return m


static func _lump(st: SurfaceTool, c: Vector3, r: float, n: FastNoiseLite) -> void:
	const RINGS := 4
	const SIDES := 7
	var at := func(i: int, j: int) -> Vector3:
		var p := PI * i / RINGS
		var a := TAU * (j % SIDES) / SIDES
		var d := Vector3(sin(p) * cos(a), cos(p), sin(p) * sin(a))
		return d * (1.0 + 0.55 * n.get_noise_3dv(d + c * 7.0))
	for i in RINGS:
		for j in SIDES:
			for q: Array in [[0, 0], [0, 1], [1, 0], [0, 1], [1, 1], [1, 0]]:
				var d: Vector3 = at.call(i + q[0], j + q[1])
				st.set_normal((d + c * 1.2 - Vector3(0, 0.6, 0)).normalized())
				var shade := clampf(0.45 + 0.6 * (c.y + d.y * r - 0.3), 0.3, 1.0)
				st.set_color(Color(shade, 1.0, 0.0))
				st.add_vertex(c + d * r * Vector3(1, 0.86, 1))


## leaf: 0 = bark, 1 = needles.
static func _lathe(st: SurfaceTool, prof: Array, sides: int, leaf: float, n: FastNoiseLite) -> void:
	for i in prof.size() - 1:
		for j in sides:
			for q: Array in [[0, 0], [1, 0], [0, 1], [0, 1], [1, 0], [1, 1]]:
				var p: Vector2 = prof[i + q[0]]
				var a: float = TAU * ((j + q[1]) % sides) / sides + p.y * 9.0
				var d := Vector3(cos(a), 0, sin(a))
				var r := p.x * (1.0 + (0.9 * n.get_noise_3d(d.x * 2.0, p.y * 9.0, d.z * 2.0) if n else 0.0))
				st.set_normal((d + Vector3(0, 0.45, 0)).normalized())
				st.set_color(Color(clampf(0.4 + p.x * 2.2, 0.4, 1.0) if leaf > 0.5 else 0.6, leaf, 0.0))
				st.add_vertex(Vector3(d.x * r, p.y, d.z * r))
