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
const LAVA := Vector2(3250.0, 230.0)  # the crater of the Cinder Horn
const FALL_WIDTH := 104.0

var gen: BeyondWorldGen
var rim: BeyondRim
var material: ShaderMaterial          # the land's, with maps of its own
var viewer: Node3D
var solid := false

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
		WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(job, wanted.size(), Pace.crew(), true, "rim blocks")),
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
	await _make_clouds()
	_make_falls()
	await Pace.rest("rim: falls")
	_make_lava()
	await Pace.rest("rim: lava")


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
	await Pace.on_worker(func() -> void: out.append(arrays(b % cols, b / cols, STEPS[level])), "rim: closer block")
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
								minf(rim_.inside_by(p.x, p.y + SMALL), rim_.inside_by(p.x + SMALL, p.y + SMALL))) > 1.0:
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
	return BeyondTerrain._mesh(out)


## The mountain stands in cloud: a ring of it from under the rim to past the horizon,
## in slices so that what is behind you is not drawn.
func _make_clouds() -> void:
	const SLICES := 12
	const ACROSS := 56            # corners along a slice's arc, about 45 m apart at the rim
	var made: Array = []
	await Pace.on_worker(func() -> void:
		var rings := PackedFloat32Array()
		var r := 3900.0
		while r < 12500.0:
			rings.append(r)
			r += lerpf(48.0, 700.0, pow(clampf((r - 6000.0) / 5500.0, 0.0, 1.0), 1.3))
		for slice in SLICES:
			var verts := PackedVector3Array()
			var norms := PackedVector3Array()
			var idx := PackedInt32Array()
			for j in rings.size():
				for k in ACROSS + 1:
					var a := TAU * (slice + float(k) / ACROSS) / SLICES
					verts.append(Vector3(cos(a), 0, sin(a)) * rings[j])
					norms.append(Vector3.UP)
			for j in rings.size() - 1:
				for k in ACROSS:
					var a := j * (ACROSS + 1) + k
					var b := a + ACROSS + 1
					idx.append_array([a, a + 1, b, a + 1, b + 1, b])
			var arr := []
			arr.resize(Mesh.ARRAY_MAX)
			arr[Mesh.ARRAY_VERTEX] = verts
			arr[Mesh.ARRAY_NORMAL] = norms
			arr[Mesh.ARRAY_INDEX] = idx
			made.append(arr), "rim: cloud")
	var m := ShaderMaterial.new()
	m.shader = load("res://art/shaders/cloud_sea.gdshader")
	m.set_shader_parameter("noise_tex", BeyondTerrainTex.noise_texture())
	for arr: Array in made:
		if not is_inside_tree():
			return
		var mi := MeshInstance3D.new()
		mi.name = "Clouds_%d" % get_child_count()
		mi.mesh = BeyondTerrain._mesh(arr)
		mi.position = Vector3(0, BeyondRim.CLOUDS, -BeyondWorldGen.HALF)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = 260.0
		mi.material_override = m
		add_child(mi)
		await Pace.rest("rim: cloud")


## Every river that leaves a lake over the rim: sheets of water falling free.
func _make_falls() -> void:
	const STEPS := 26
	for f in rim.lips.size() / 4:
		var lip := Vector2(rim.lips[f * 4], rim.lips[f * 4 + 1])
		var way := Vector2(rim.lips[f * 4 + 2], rim.lips[f * 4 + 3])
		var root := Node3D.new()
		root.name = "Fall_%d" % f
		root.position = Vector3(lip.x, 0, lip.y)
		root.rotation.y = atan2(way.x, way.y)      # its +Z looks out
		add_child(root)
		for layer in 3:
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			var speed := 13.0 + layer * 2.6
			var wide := FALL_WIDTH * (1.0 - layer * 0.09)
			for k in STEPS + 1:
				var t := 8.4 * k / STEPS
				for side in 9:
					var u := side / 8.0
					var bow := sin(u * PI) * 5.0
					var z := -22.0 + t * speed + bow * minf(t, 1.0)
					var y := 0.12 + layer * 0.06 - 4.9 * pow(maxf(t - 1.3, 0.0), 2.0)
					st.set_uv(Vector2(u, float(k) / STEPS))
					st.set_normal(Vector3(0, 0.3, 1).normalized())
					st.add_vertex(Vector3((u - 0.5) * wide * (1.0 + t * 0.03), y, z))
			for k in STEPS:
				for side in 8:
					var a := k * 9 + side
					for q: int in [a, a + 1, a + 9, a + 1, a + 10, a + 9]:
						st.add_index(q)
			var mi := MeshInstance3D.new()
			mi.name = "Sheet_%d" % layer
			mi.mesh = st.commit()
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var m := ShaderMaterial.new()
			m.shader = load("res://art/shaders/rim_fall.gdshader")
			m.set_shader_parameter("noise_tex", BeyondTerrainTex.noise_texture())
			m.set_shader_parameter("shift", layer * 0.37 + f * 0.13)
			m.set_shader_parameter("body", 0.92 - layer * 0.3)
			mi.material_override = m
			root.add_child(mi)


func _make_lava() -> void:
	var y := gen.height_at(LAVA.x, LAVA.y)
	var low := y
	for k in 16:
		var p := LAVA + Vector2.from_angle(TAU * k / 16.0) * 62.0
		y = maxf(y, gen.height_at(p.x, p.y))
	y = minf(y, low + 11.0)
	var pool := MeshInstance3D.new()
	pool.name = "Lava"
	var disc := PlaneMesh.new()
	disc.size = Vector2(230, 230)
	pool.mesh = disc
	pool.position = Vector3(LAVA.x, y, LAVA.y)
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ShaderMaterial.new()
	m.shader = load("res://art/shaders/lava_lake.gdshader")
	m.set_shader_parameter("noise_tex", BeyondTerrainTex.noise_texture())
	pool.material_override = m
	add_child(pool)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.42, 0.12)
	light.light_energy = 60.0
	light.omni_range = 230.0
	light.omni_attenuation = 0.7
	light.position = pool.position + Vector3.UP * 30.0
	light.distance_fade_enabled = true
	light.distance_fade_begin = 1800.0
	light.distance_fade_length = 400.0
	add_child(light)
	# Smoke that is seen from half the world away.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 5:
		var size := Vector2(170.0 + k * 45.0, 420.0 + k * 90.0)
		var foot := Vector3(cos(k * 2.4) * 26.0, 0, sin(k * 2.4) * 26.0)
		var corner: Array[Vector2] = [Vector2(-0.5, 0), Vector2(0.5, 0), Vector2(-0.5, 1), Vector2(0.5, 1)]
		for c: Vector2 in corner:
			st.set_uv(c)
			st.set_uv2(size)
			st.add_vertex(foot + Vector3(c.x * size.x, c.y * size.y, 0))
		for q: int in [0, 1, 2, 1, 3, 2]:
			st.add_index(k * 4 + q)
	var smoke := MeshInstance3D.new()
	smoke.name = "Smoke"
	smoke.mesh = st.commit()
	smoke.position = pool.position
	smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sm := ShaderMaterial.new()
	sm.shader = load("res://art/shaders/vent_smoke.gdshader")
	sm.set_shader_parameter("fade", Vector2(4200.0, 5400.0))
	sm.set_shader_parameter("wind", Vector2(150.0, 60.0))
	sm.set_shader_parameter("full", 0.2)
	sm.set_shader_parameter("color", Color(0.36, 0.33, 0.33))
	smoke.material_override = sm
	add_child(smoke)


## Somebody who steps into the crater burns; asked by Beyond once a frame.
func burns(p: Vector3) -> bool:
	var pool := get_node_or_null("Lava") as Node3D
	return pool != null and p.y < pool.position.y + 0.4 and Vector2(p.x, p.z).distance_to(LAVA) < 112.0
