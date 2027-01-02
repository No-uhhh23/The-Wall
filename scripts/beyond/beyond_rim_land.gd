class_name BeyondRimLand
extends Node3D
## Draws and collides the land round the two squares (BeyondRim): lakes, capes,
## the rim, the cloud below it, the rivers that go over it, the Cinder Horn's fire.
##
## The ground comes in blocks of 512 m with a corner every 32 m from afar, every
## 16 m closer by and every 8 m when somebody is near. Its collision joins the land's own body, so everything
## that asks "is this the ground" keeps working.

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const CELLS := 64                     # of 8 m along a block
const BLOCK := CELLS * BeyondRim.SPACING
const REACH := [420.0, 1700.0]        # metres from a block within which it has every sample, every second one
const STEPS := [1, 2, 4]
const PARTS := ["clouds", "falls", "crater", "cliffs", "shores", "regions", "homes"]      # scripts/beyond/rim/rim_*.gd, one owner each

var gen: BeyondWorldGen
var rim: BeyondRim
var material: ShaderMaterial          # the land's, with maps of its own
var viewer: Node3D
var solid := false
var crater: Node3D

var _blocks := {}                     # block number -> MeshInstance3D
var _coarse := {}                     # block number -> its mesh from afar
var _level := {}                      # block number -> index in STEPS
var _recheck := 0.0
var _making := false


func setup(terrain: BeyondTerrain) -> void:
	name = "Rim"
	gen = terrain.gen
	rim = gen.rim
	await _make_material(terrain.material as ShaderMaterial)
	var cols := (rim.width - 1) / CELLS
	var wanted := PackedInt32Array()
	for b in cols * ((rim.rows - 1) / CELLS):
		if _worth(b % cols, b / cols):
			wanted.append(b)
	await _make_solid(wanted, cols, terrain._body)
	solid = true
	var made: Array = []
	made.resize(wanted.size())
	await Pace.on_worker(func() -> void:
		var lock := Mutex.new()
		var job := func(k: int) -> void:
			var a := arrays(wanted[k] % cols, wanted[k] / cols, STEPS[-1])
			lock.lock()
			made[k] = a
			lock.unlock()
		WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(Pace.primed(job, wanted.size(), "rim blocks"), wanted.size(), Pace.crew(), true, "rim blocks")),
		"rim: far land")
	for k in wanted.size():
		if not is_inside_tree():
			return
		var mi := MeshInstance3D.new()
		mi.name = "Rim_%d_%d" % [wanted[k] % cols, wanted[k] / cols]
		mi.material_override = material
		mi.mesh = BeyondTerrain._mesh(made[k])
		add_child(mi)
		_blocks[wanted[k]] = mi
		_coarse[wanted[k]] = mi.mesh
		_level[wanted[k]] = STEPS.size() - 1
		await Pace.rest("rim: block")
	for part: String in PARTS:
		if not is_inside_tree():
			return
		var n: Node3D = load("res://scripts/beyond/rim/rim_%s.gd" % part).new()
		n.name = part.capitalize()
		add_child(n)
		await n.setup(self)
		if part in ["shores", "regions"]:
			preload("res://scripts/essentials/near_only.gd").watch(n)
		if part == "crater":
			crater = n
		await Pace.rest("rim: " + part)


## Blocks inside the squares, at the bottom of a lake or under the cloud are left out.
func _worth(bx: int, bz: int) -> bool:
	var o := rim.origin + Vector2(bx, bz) * BLOCK
	if o.x >= -BeyondWorldGen.HALF and o.x < BeyondWorldGen.HALF and o.y >= -BeyondWorldGen.NORTH and o.y < BeyondWorldGen.HALF:
		return false
	for j in range(0, CELLS + 1, 4):
		for i in range(0, CELLS + 1, 4):
			var h := rim.heights[(bz * CELLS + j) * rim.width + bx * CELLS + i]
			if h > -24.0 or (h > BeyondRim.CLOUDS - 20.0 and h < -60.0):
				return true
	return false


# --- Ground --------------------------------------------------------------------

func _make_material(land: ShaderMaterial) -> void:
	material = land.duplicate()
	material.set_shader_parameter("trail_strength", 0.0)
	material.set_shader_parameter("rim_beds", 1.0)
	material.set_shader_parameter("rim_lie", load("res://art/textures/terrain/rim_lie.png"))
	var made := {}
	var r := rim
	await Pace.on_worker(func() -> void:
		var b := r.biomes()
		for part in 3:
			var data := PackedByteArray()
			data.resize(b.size() * 4)
			for i in b.size():
				if b[i] >> 2 == part:
					data[i * 4 + (b[i] & 3)] = 255
			var img := Image.create_from_data(r.size.x, r.size.y, false, Image.FORMAT_RGBA8, data)
			img.convert(Image.FORMAT_RGBAH)
			made[part] = img
		var slopes := Image.create_from_data(r.width, r.rows, false, Image.FORMAT_RF, r.heights.to_byte_array())
		made.heights = slopes.duplicate()
		slopes.bump_map_to_normal_map(1.0 / BeyondRim.SPACING)
		slopes.generate_mipmaps()
		made.slopes = slopes, "rim: maps")
	for part in 3:
		material.set_shader_parameter(["biome_a", "biome_b", "biome_c"][part], ImageTexture.create_from_image(made[part]))
	await Pace.rest("rim: regions")
	material.set_shader_parameter("land_normal", ImageTexture.create_from_image(made.slopes))
	await Pace.rest("rim: slopes")
	rim.height_map = ImageTexture.create_from_image(made.heights)
	material.set_shader_parameter("land_texel", BeyondRim.SPACING)
	material.set_shader_parameter("world_min", rim.origin)
	material.set_shader_parameter("world_size", rim.rect().size)


## One height field a block (65 x 65, what Jolt keeps as such).
func _make_solid(wanted: PackedInt32Array, cols: int, body: StaticBody3D) -> void:
	var r := rim
	var fields: Array = []
	await Pace.on_worker(func() -> void:
		for b in wanted:
			var data := PackedFloat32Array()
			for j in CELLS + 1:
				var from := (b / cols * CELLS + j) * r.width + b % cols * CELLS
				data.append_array(r.heights.slice(from, from + CELLS + 1))
			for i in data.size():
				data[i] /= BeyondRim.SPACING
			fields.append(data), "rim: collision heights")
	for k in wanted.size():
		if not is_inside_tree():
			return
		var shape := HeightMapShape3D.new()
		shape.map_width = CELLS + 1
		shape.map_depth = CELLS + 1
		shape.map_data = fields[k]
		var cs := CollisionShape3D.new()
		cs.shape = shape
		cs.scale = Vector3.ONE * BeyondRim.SPACING
		var o := rim.origin + (Vector2(wanted[k] % cols, wanted[k] / cols) + Vector2(0.5, 0.5)) * BLOCK
		cs.position = Vector3(o.x, 0, o.y)
		body.add_child(cs)
		await Pace.rest("rim: collision")


func _process(delta: float) -> void:
	_recheck -= delta
	if viewer == null or _recheck > 0.0 or _making:
		return
	_recheck = 0.3
	var cols := (rim.width - 1) / CELLS
	var here := Vector2(viewer.global_position.x, viewer.global_position.z)
	var next := -1
	var next_level := 0
	var best := INF
	for b: int in _blocks:
		var o := rim.origin + Vector2(b % cols, b / cols) * BLOCK
		var d := here.distance_to(here.clamp(o, o + Vector2.ONE * BLOCK))
		var level := 0
		while level < REACH.size() and d > REACH[level] + (120.0 if _level[b] <= level else 0.0):
			level += 1
		if level == _level[b]:
			continue
		if level == STEPS.size() - 1:
			_level[b] = level
			_blocks[b].mesh = _coarse[b]
		elif d < best:
			best = d
			next = b
			next_level = level
	if next >= 0:
		_remake(next, next_level, cols)


func _remake(b: int, level: int, cols: int) -> void:
	_making = true
	var out: Array = []
	Pace.build_in_play()      # without it on_worker() does the work here and now, 12 to 17 ms of it
	await Pace.on_worker(func() -> void: out.append(arrays(b % cols, b / cols, STEPS[level])), "rim: closer block")
	Pace.built_in_play()
	_making = false
	_recheck = 0.0
	if is_inside_tree():
		_blocks[b].mesh = BeyondTerrain._mesh(out[0])
		_level[b] = level


## A block's surface, a corner every `s` samples, with skirts like BeyondTerrain's.
## Pure data, safe on a worker.
func arrays(bx: int, bz: int, s: int) -> Array:
	var n := CELLS / s + 1
	var w := rim.width
	var h := rim.heights
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	for j in n:
		var zi := bz * CELLS + j * s
		for i in n:
			var xi := bx * CELLS + i * s
			var at := zi * w + xi
			var p := Vector3(rim.origin.x + xi * BeyondRim.SPACING, h[at], rim.origin.y + zi * BeyondRim.SPACING)
			var nrm := Vector3(h[zi * w + maxi(xi - s, 0)] - h[zi * w + mini(xi + s, w - 1)], 2.0 * BeyondRim.SPACING * s,
					h[maxi(zi - s, 0) * w + xi] - h[mini(zi + s, rim.rows - 1) * w + xi]).normalized()
			var c := BeyondRim.colours(rim.biome_at(p.x, p.z), p.y, gen._n_detail.get_noise_2d(p.x, p.z))
			var col := (c[1] as Color).lerp(c[0], smoothstep(0.66, 0.82, nrm.y)).srgb_to_linear()
			var g: Color = c[0]
			var past := smoothstep(20.0, -40.0, rim.inside_by(p.x, p.z))
			if past > 0.0:      # bare cliff under the rim: dark beds and pale ones, no snow on them
				var bed := (p.y + gen._n_detail.get_noise_2d(p.x, p.z) * 30.0) / 46.0
				var tone := 0.62 + 0.42 * gen._n_hills.get_noise_1d(floorf(bed) * 731.0) + 0.16 * smoothstep(0.2, 0.9, bed - floorf(bed))
				var rock: Color = (BeyondWorldGen.ROCK_COLORS[rim.biome_at(p.x, p.z)] as Color).lerp(Color(0.44, 0.40, 0.38), 0.45) * tone
				col = col.lerp(rock.srgb_to_linear(), past * smoothstep(0.86, 0.6, nrm.y))
			col.b = 1.0 if rim.inside_by(p.x, p.z) < 3.0 else 0.0      # no lake there: no shore
			col.a = minf(g.r, minf(g.g, g.b)) * 0.5      # the snow cover (see BeyondTerrain)
			verts.append(p)
			norms.append(nrm)
			cols.append(col)
	for j in n - 1:
		for i in n - 1:
			var a := j * n + i
			idx.append_array([a, a + 1, a + n, a + 1, a + n + 1, a + n])
	var drop := BeyondRim.SPACING * s * 2.0 + 6.0
	for edge: Array in [range(0, n), range(n - 1, n * n, n), range(n * n - 1, n * n - n - 1, -1), range(n * (n - 1), -1, -n)]:
		var first := verts.size()
		for e: int in edge:
			verts.append(verts[e] - Vector3(0, drop, 0))
			norms.append(norms[e])
			cols.append(cols[e])
		for t in edge.size() - 1:
			idx.append_array([edge[t], first + t, edge[t + 1], edge[t + 1], first + t, first + t + 1])
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = verts
	out[Mesh.ARRAY_NORMAL] = norms
	out[Mesh.ARRAY_COLOR] = cols
	out[Mesh.ARRAY_INDEX] = idx
	return out


# --- Water, cloud, fire --------------------------------------------------------

## The lakes' surface: level, everywhere inside the rim (the land hides what lies
## under it), cut off where the cliffs begin. Big squares inside, small ones along the rim.
static func water_mesh(rim_: BeyondRim) -> ArrayMesh:
	return BeyondTerrain._mesh(water_arrays(rim_))


## Its surface arrays: pure data, safe on a worker (about 200 ms of work).
static func water_arrays(rim_: BeyondRim) -> Array:
	const BIG := 256.0
	const SMALL := 16.0
	var verts := PackedVector3Array()
	var idx := PackedInt32Array()
	var add := func(x: float, z: float, s: float) -> void:
		var k := verts.size()
		verts.append_array([Vector3(x, 0, z), Vector3(x + s, 0, z), Vector3(x, 0, z + s), Vector3(x + s, 0, z + s)])
		idx.append_array([k, k + 1, k + 2, k + 1, k + 3, k + 2])
	var r := rim_.rect()
	var z := r.position.y
	while z < r.end.y:
		var x := r.position.x
		while x < r.end.x:
			var mid := rim_.inside_by(x + BIG * 0.5, z + BIG * 0.5)
			if mid > 420.0 and z + BIG <= BeyondWorldGen.HALF:
				add.call(x, z, BIG)
			elif mid > -420.0 and z < BeyondWorldGen.HALF:
				for j in int(BIG / SMALL):
					for i in int(BIG / SMALL):
						var p := Vector2(x + i * SMALL, z + j * SMALL)
						if p.y < BeyondWorldGen.HALF and minf(minf(rim_.inside_by(p.x, p.y), rim_.inside_by(p.x + SMALL, p.y)),
								minf(rim_.inside_by(p.x, p.y + SMALL), rim_.inside_by(p.x + SMALL, p.y + SMALL))) > 1.0 \
								and minf(rim_.height_at(p.x, p.y), rim_.height_at(p.x + SMALL, p.y + SMALL)) > -36.0:      # no lake is so deep: a gorge past a lip
							add.call(p.x, p.y, SMALL)
			x += BIG
		z += BIG
	var norms := PackedVector3Array()
	norms.resize(verts.size())
	norms.fill(Vector3.UP)
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = verts
	out[Mesh.ARRAY_NORMAL] = norms
	out[Mesh.ARRAY_INDEX] = idx
	return out


## Somebody who steps into the crater burns; asked by Beyond once a frame.
func burns(p: Vector3) -> bool:
	return crater != null and crater.burns(p)
