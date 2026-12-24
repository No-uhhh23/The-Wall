class_name BeyondTerrainTex
extends RefCounted
## Feeds the photo-textured land shaders (terrain_pbr, rock_prop_pbr,
## tree_pbr; shared code in art/shaders/include/terrain_common.gdshaderinc).
##
## - Biome map: the generator's biome grid baked into three small RGBA textures
##   (12 biome weights, one texel per 16 m). Bilinear filtering plus a noise
##   warp in the shader turn the blocky grid into soft, wandering borders.
## - Noise: one 256 px seamless RGBA texture (4 kinds of noise) that replaces
##   per-pixel noise maths in the shaders (a texture fetch is far cheaper).
##
## Bake once with bake(gen), then apply_to(material) on every material that
## uses these shaders. apply(material, gen) does both.

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const STEP := 4   # world samples per biome texel (4 x 4 m = 16 m)

static var biome_a: ImageTexture
static var biome_b: ImageTexture
static var biome_c: ImageTexture
static var noise: ImageTexture
static var land_normal: ImageTexture
static var _baked_for: BeyondWorldGen
static var _normal_for: BeyondWorldGen


static func apply(mat: Material, gen: BeyondWorldGen) -> void:
	bake(gen)
	apply_to(mat)


## The shared seamless noise texture, for any rock shader that wants
## `noise_tex` (the Wall, the side ridges, the climb). About 50 ms the first time.
static func noise_texture() -> ImageTexture:
	if noise == null:
		noise = _make_noise()
	return noise


static func bake(gen: BeyondWorldGen) -> void:
	if noise == null:
		noise = _make_noise()
	if gen == null or gen.biome.is_empty() or _baked_for == gen:
		return
	_baked_for = gen
	var size := BeyondWorldGen.SIZE
	var last := BeyondWorldGen.ROWS - 1
	var n := (size - 1) / STEP + 1
	var rows := last / STEP + 1
	var a := PackedByteArray()
	var b := PackedByteArray()
	var c3 := PackedByteArray()
	a.resize(n * rows * 4)
	b.resize(n * rows * 4)
	c3.resize(n * rows * 4)
	var counts := PackedInt32Array()
	counts.resize(BeyondWorldGen.BIOMES)
	for tz in rows:
		for tx in n:
			counts.fill(0)
			var taps := 0
			# Sample a 3 x 3 spread around the texel centre.
			for oz in [-STEP / 2, 0, STEP / 2]:
				var zi := clampi(tz * STEP + oz, 0, last)
				for ox in [-STEP / 2, 0, STEP / 2]:
					var xi := clampi(tx * STEP + ox, 0, size - 1)
					counts[gen.biome[zi * size + xi]] += 1
					taps += 1
			var o := (tz * n + tx) * 4
			for c in 4:
				a[o + c] = int(round(255.0 * counts[c] / taps))
				b[o + c] = int(round(255.0 * counts[c + 4] / taps))
				c3[o + c] = int(round(255.0 * counts[c + 8] / taps))
	biome_a = _smooth_map(n, rows, a)
	biome_b = _smooth_map(n, rows, b)
	biome_c = _smooth_map(n, rows, c3)


static func _smooth_map(w: int, h: int, data: PackedByteArray) -> ImageTexture:
	var img := Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, data)
	img.convert(Image.FORMAT_RGBAH)
	img.generate_mipmaps()      # the smaller ones say what lies round about (cliffs in terrain_pbr)
	return ImageTexture.create_from_image(img)


## Sets the baked textures on a material whose shader uses terrain_common.
static func apply_to(mat: Material) -> void:
	var sm := mat as ShaderMaterial
	if sm == null:
		return
	if noise == null:
		noise = _make_noise()
	sm.set_shader_parameter("noise_tex", noise)
	if biome_a != null:
		sm.set_shader_parameter("biome_a", biome_a)
		sm.set_shader_parameter("biome_b", biome_b)
		sm.set_shader_parameter("biome_c", biome_c)
		set_extent(sm)
		sm.set_shader_parameter("has_biome_map", true)


## Where the land lies: its north-west corner and its size (terrain_common).
static func set_extent(sm: ShaderMaterial) -> void:
	sm.set_shader_parameter("world_min", Vector2(-BeyondWorldGen.HALF, -BeyondWorldGen.NORTH))
	sm.set_shader_parameter("world_size", Vector2(BeyondWorldGen.HALF * 2.0, BeyondWorldGen.HALF + BeyondWorldGen.NORTH))


## Normals of the whole height grid (one texel per sample, native code on a
## worker), so far hills are lit by the real 4 m slopes and not by their coarse
## LOD triangles. Stored as Image.bump_map_to_normal_map writes it: r = -dh/dx,
## g = +dh/dz, b = up, each from a sample to the next one. Terrain only.
static func apply_land_normal(mat: Material, gen: BeyondWorldGen) -> void:
	var sm := mat as ShaderMaterial
	if sm == null or gen == null or gen.heights.is_empty():
		return
	if land_normal == null or _normal_for != gen:
		_normal_for = gen
		var heights := gen.heights
		var made: Array = []
		await Pace.on_worker(func() -> void:
			var img := Image.create_from_data(BeyondWorldGen.SIZE, BeyondWorldGen.ROWS, false, Image.FORMAT_RF, heights.to_byte_array())
			img.bump_map_to_normal_map(1.0 / BeyondWorldGen.SPACING)
			img.generate_mipmaps()
			made.append(img), "terrain: slopes")
		land_normal = ImageTexture.create_from_image(made[0])
	sm.set_shader_parameter("land_normal", land_normal)
	set_extent(sm)
	sm.set_shader_parameter("has_land_normal", true)


## R: broad fbm, G: medium fbm, B: fine value noise (tiling mask), A: cells.
static func _make_noise() -> ImageTexture:
	const N := 256
	var specs := [
		[FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 3.0, 4, 11],
		[FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 6.0, 3, 12],
		[FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 12.0, 2, 13],   # not value noise: its square cells showed
		[FastNoiseLite.TYPE_CELLULAR, 8.0, 1, 14],
	]
	var chans: Array[Image] = []
	for sp in specs:
		var fn := FastNoiseLite.new()
		fn.noise_type = sp[0]
		fn.frequency = float(sp[1]) / N
		fn.fractal_octaves = sp[2]
		fn.fractal_type = FastNoiseLite.FRACTAL_FBM if sp[2] > 1 else FastNoiseLite.FRACTAL_NONE
		fn.seed = BeyondWorldGen.SEED + int(sp[3])
		if sp[0] == FastNoiseLite.TYPE_CELLULAR:
			fn.cellular_return_type = FastNoiseLite.RETURN_CELL_VALUE
		var img := fn.get_seamless_image(N, N, false, false, 0.1, true)
		img.convert(Image.FORMAT_L8)
		chans.append(img)
	# Half floats, with the 256 grey steps smoothed out of the first three: the
	# shaders bend one lookup by another over hundreds of metres, and there each
	# step showed on the ground as a hard-edged square a few metres wide.
	var data := PackedFloat32Array()
	data.resize(N * N * 4)
	for c in 4:
		var src := (_smooth(chans[c]) if c < 3 else _as_float(chans[c])).get_data().to_float32_array()
		for i in N * N:
			data[i * 4 + c] = src[i]
	var out := Image.create_from_data(N, N, false, Image.FORMAT_RGBAF, data.to_byte_array())
	# Twice as fine, on curves: straight lines from sample to sample left kinks,
	# and a bent lookup draws every kink as a straight line across the grass.
	out = _wrapped(out)
	out.resize(out.get_width() * 2, out.get_height() * 2, Image.INTERPOLATE_CUBIC)
	out = out.get_region(Rect2i(PAD * 2, PAD * 2, N * 2, N * 2))
	out.convert(Image.FORMAT_RGBAH)
	out.generate_mipmaps()
	return ImageTexture.create_from_image(out)


static func _as_float(img: Image) -> Image:
	img.convert(Image.FORMAT_RF)
	return img


## Down to half size and back up, with a wrapped margin so it still tiles.
static func _smooth(img: Image) -> Image:
	var n := img.get_width()
	var big := _wrapped(_as_float(img))
	@warning_ignore("integer_division")
	big.resize(n / 2 + PAD, n / 2 + PAD, Image.INTERPOLATE_LANCZOS)
	big.resize(n + PAD * 2, n + PAD * 2, Image.INTERPOLATE_CUBIC)
	return big.get_region(Rect2i(PAD, PAD, n, n))


const PAD := 16

## The image with a margin of its own opposite edges round it.
static func _wrapped(img: Image) -> Image:
	var n := img.get_width()
	var big := Image.create_empty(n + PAD * 2, n + PAD * 2, false, img.get_format())
	for y in 3:
		for x in 3:
			big.blit_rect(img, Rect2i(0, 0, n, n), Vector2i(PAD + (x - 1) * n, PAD + (y - 1) * n))
	return big
