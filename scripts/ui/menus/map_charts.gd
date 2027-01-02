class_name MapCharts
extends RefCounted
const PaceJobs := preload("res://scripts/ui/loading/load_pace.gd")   # jobs that say themselves when done
## Makes the pictures the Map tab draws on.
##
## The Beyond: a survey of the land beyond the Wall, read from BeyondWorldGen (heights, colours, shores, woods) and
## kept in user://, so it is only made once per world version. It is no picture: InkChart draws from it whatever
## part of the sheet is looked at, as sharp as the screen.
## The Outpost: drawn from the town's own plan (town_chart.gd).

const BEYOND_RES := 1100             # pixels from west to east: about 10 m each
const TRAILS := preload("res://scripts/beyond/beyond_trails.gd")
const TownChart := preload("res://scripts/ui/menus/town_chart.gd")
const ReachChart := preload("res://scripts/ui/menus/reach_chart.gd")
const InkChart := preload("res://scripts/ui/menus/ink_chart.gd")
const OUTPOST_RECT := Rect2(-300, -330, 600, 410)   # world x, z, width, depth
## The land beside the town, west and east, out past the mountain's ends. Laid over the town's own sheet.
const SIDE_RECTS := [Rect2(-2270, -330, 2000, 410), Rect2(270, -330, 2000, 410)]
const SIDE_PX := 1.3                # pixels a metre

static var beyond_texture: Texture2D     # the land's colours; there once the whole chart is (InkChart draws it from `ink`)
static var ink := {}                     # what the chart is drawn from: land, marks, kind, heights (Texture2D)
static var beyond_regions: Array = []    # [{ name, xz }]
static var life: Image                   # which land each cell belongs to, a byte each (Habitats.code_at)
const LIFE_CELL := 3                     # pixels of the survey to a cell
const HEIGHT_STEP := 4.0                 # metres between the chart's heights
static var outpost_texture: Texture2D     # the corner map's picture of outpost_sheet
static var side_textures: Array = []     # west, east; empty until capture_sides()
static var outpost_sheet := {}           # what InkChart shows: {rect, mesh, ground: what its shader needs}
static var side_sheets: Array = []
static var _side_busy := false
static var outpost_houses: Array = []    # TownChart.read()'s: where each house stands, what it is for
static var _beyond_task := -1
static var _new := {}                    # written by the worker, swapped in on the main thread
static var _rough := false               # drawn before the land itself was ever made: drawn again once it is


static func beyond_rect() -> Rect2:
	var h := BeyondWorldGen.HALF
	return Rect2(-h, -BeyondWorldGen.NORTH, h * 2.0, BeyondWorldGen.NORTH + h)


## The whole round world: the sheet the Map tab draws.
static func world_rect() -> Rect2:
	return Rect2(-5632, -7680, 11264, 10240)      # BeyondRim.rect(), which has to be read from its file first


static func _cache_path() -> String:
	return "user://map_beyond_v%d_%d_%s_r11.bin" % [BeyondWorldGen.VERSION, BeyondWorldGen.SEED, BeyondWorldGen.passes_key()]


## Returns the Beyond chart, or null while it is still being drawn (call again next frame). Everything slow is a
## worker's: the first time ever it surveys the land, after that it reads what it kept in user://.
static func beyond() -> Texture2D:
	if beyond_texture and not (_rough and FileAccess.file_exists(BeyondWorldGen.cache_path())):
		return beyond_texture
	if _beyond_task == -1:
		_beyond_task = PaceJobs.add_task(_survey, false, "Draw beyond map")
	elif PaceJobs.task_done(_beyond_task):
		PaceJobs.task_wait(_beyond_task)
		_beyond_task = -1
		if not _new.is_empty():
			life = _new.life
			beyond_regions = _new.regions
			_rough = _new.rough
			ink = {}
			for k: String in ["land", "marks", "kind", "heights"]:
				ink[k] = ImageTexture.create_from_image(_new[k])
			beyond_texture = ink.land
			_new = {}
	return beyond_texture


static func _survey() -> void:
	var path := _cache_path()
	var kept := FileAccess.open_compressed(path, FileAccess.READ, FileAccess.COMPRESSION_ZSTD) if FileAccess.file_exists(path) else null
	if kept:
		var d: Variant = kept.get_var()
		if d is Dictionary and d.has("heights"):
			var out := {"regions": d.regions, "rough": false}
			for k: String in ["land", "marks", "kind", "heights", "life"]:
				out[k] = Image.create_from_data(d[k][0], d[k][1], d[k][2], d[k][3], d[k][4])
			_new = out
			return
	_draw_beyond()
	if _new.is_empty() or _new.rough:
		return
	for old: String in DirAccess.get_files_at("user://"):      # charts of a land that is no more
		if old.begins_with("map_beyond_"):
			DirAccess.remove_absolute("user://" + old)
	var keep := {"regions": _new.regions}
	for k: String in ["land", "marks", "kind", "heights", "life"]:
		var i: Image = _new[k]
		keep[k] = [i.get_width(), i.get_height(), i.has_mipmaps(), i.get_format(), i.get_data()]
	var f := FileAccess.open_compressed(path, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	if f:
		f.store_var(keep)


## How likely a tree is in the land's own colours of this region, in the woods BeyondScatter plants (0..1).
static func _wood(b: int, own: bool, c: FastNoiseLite, x: float, z: float, h: float) -> float:
	if not own:
		return 0.75 * smoothstep(0.08, 0.30, c.get_noise_2d(x * 2.6 + 4000.0, z * 2.6))
	var n := c.get_noise_2d(x * 1.5 + 2300.0, z * 1.5)
	match b:
		BeyondWorldGen.Biome.DEEPWOOD: return 0.35 + 0.6 * smoothstep(-0.12, 0.16, n)
		BeyondWorldGen.Biome.VALE: return 0.03 + 0.85 * smoothstep(0.02, 0.24, n)
		BeyondWorldGen.Biome.HIGHLANDS: return 0.02 + 0.75 * smoothstep(0.08, 0.32, n)
		BeyondWorldGen.Biome.FROSTPEAKS: return 0.8 * smoothstep(0.08, 0.32, n) * smoothstep(175.0, 95.0, h)
		BeyondWorldGen.Biome.MIREFEN, BeyondWorldGen.Biome.EVERFALL: return 0.08 + 0.55 * smoothstep(-0.05, 0.25, n)
		BeyondWorldGen.Biome.NIGHTFOLD: return 0.05 + 0.5 * smoothstep(0.0, 0.3, n)
		BeyondWorldGen.Biome.SALTMIRROR, BeyondWorldGen.Biome.SHORE: return 0.22 * smoothstep(0.1, 0.35, n)
	return 0.02 + 0.32 * smoothstep(0.02, 0.35, n)


static func _draw_beyond() -> void:
	var gen := BeyondWorldGen.new()
	var use_cache := gen.load_cache()
	var n := BEYOND_RES
	if not use_cache:
		gen.rim.unfold()
	var sheet := world_rect()
	var step := sheet.size.x / n
	var rows := roundi(sheet.size.y / step)
	var from_rim := PackedFloat32Array()      # metres inside the rim, negative outside it
	from_rim.resize(rows * n)
	var heights := PackedFloat32Array()
	heights.resize(rows * n)
	var kinds := PackedByteArray()
	kinds.resize(rows * n)
	var lw := n / LIFE_CELL
	var lives := PackedByteArray()
	lives.resize(lw * (rows / LIFE_CELL))
	var colors := PackedColorArray()
	colors.resize(rows * n)
	# Coarse count of each biome (a cell is an eighth of a kilometre), to put each region's name where that
	# region is thickest rather than at a centroid that may fall elsewhere.
	const G := 88
	var counts := PackedInt32Array()
	var gz := G * rows / n
	counts.resize(gz * G * BeyondWorldGen.BIOMES)
	for zi in rows:
		var z := sheet.position.y + (zi + 0.5) * step
		for xi in n:
			var x := sheet.position.x + (xi + 0.5) * step
			var own := BeyondWorldGen.inside(x, z)
			from_rim[zi * n + xi] = gen.rim.inside_by(x, z)
			var h: float
			var b: int
			var gc: Color
			if not own:
				h = gen.rim.height_at(x, z) if use_cache else gen.against_wall(gen.rim.shape_at(gen, x, z), x, z)
				b = gen.rim.biome_at(x, z)
				gc = BeyondRim.colours(b, h, 0.0)[0]
			elif use_cache:
				h = gen.height_at(x, z)
				b = gen.biome_at(x, z)
				var gi := BeyondWorldGen.index_at(x, z) * 3
				gc = Color8(gen.ground[gi], gen.ground[gi + 1], gen.ground[gi + 2])
			else:
				var s := gen.sample(x, z)
				h = s[0]
				b = s[1]
				gc = s[2]
			heights[zi * n + xi] = h
			kinds[zi * n + xi] = b
			colors[zi * n + xi] = gc
			if own and h > 2.0 and h < 300.0:
				counts[((zi * G / n) * G + (xi * G / n)) * BeyondWorldGen.BIOMES + b] += 1
	# Where the Wall's rock begins, for every column: spurs that reach out over the land, and coves between
	# them. Never further back than the foot of the Wall, where the heights already climb it.
	var brow := PackedFloat32Array()
	brow.resize(n)
	for xi in n:
		var x := sheet.position.x + (xi + 0.5) * step
		var spur := 0.45 + gen._n_hills.get_noise_2d(x * 0.45, 1310.0) * 0.7 + gen._n_hills.get_noise_2d(x * 1.5, 1710.0) * 0.75
		brow[xi] = BeyondWorldGen.HALF - 70.0 - maxf(spur, 0.0) * 130.0
	# How far every spot is from the nearest shore, in cells: two sweeps.
	var shore := PackedFloat32Array()
	shore.resize(rows * n)
	for i in rows * n:
		var wet := heights[i] < 0.0 and from_rim[i] > 0.0
		var by := (i % n > 0 and (heights[i - 1] < 0.0) != (heights[i] < 0.0)) or (i >= n and (heights[i - n] < 0.0) != (heights[i] < 0.0))
		shore[i] = 0.5 if by and (wet or from_rim[i] > 0.0) else 60.0
	for turn in 2:
		for zi in range(1, rows - 1):
			var z0 := (zi if turn == 0 else rows - 1 - zi) * n
			var back := -n if turn == 0 else n
			var side := -1 if turn == 0 else 1
			for xi in range(1, n - 1):
				var i := z0 + (xi if turn == 0 else n - 1 - xi)
				shore[i] = minf(shore[i], minf(minf(shore[i + side], shore[i + back]) + 1.0, minf(shore[i + back - 1], shore[i + back + 1]) + 1.414))
	var on_trail := PackedByteArray()
	on_trail.resize(rows * n)
	for line in TRAILS.map_lines():
		var pts: PackedVector2Array = line[0]
		for p in pts:
			var at := (p - sheet.position) / step
			var i := int(at.y) * n + int(at.x)
			if i >= 0 and i < rows * n:
				on_trail[i] = 1
	var groves := FastNoiseLite.new()      # BeyondScatter's own
	groves.seed = BeyondWorldGen.SEED + 78
	groves.frequency = 1.0 / 180.0
	var land := PackedByteArray()
	land.resize(rows * n * 4)
	var marks := PackedByteArray()
	marks.resize(rows * n * 4)
	for zi in rows:
		var z := sheet.position.y + (zi + 0.5) * step
		for xi in n:
			var i := zi * n + xi
			var x := sheet.position.x + (xi + 0.5) * step
			var h := heights[i]
			var dx := heights[zi * n + maxi(xi - 1, 0)] - heights[zi * n + mini(xi + 1, n - 1)]
			var dz := heights[maxi(zi - 1, 0) * n + xi] - heights[mini(zi + 1, rows - 1) * n + xi]
			var level := Vector3(dx, 2.0 * step, dz).normalized().y
			var edge := from_rim[i]
			if zi % LIFE_CELL == 1 and xi % LIFE_CELL == 1 and xi / LIFE_CELL < lw and zi / LIFE_CELL < rows / LIFE_CELL:
				lives[zi / LIFE_CELL * lw + xi / LIFE_CELL] = Habitats.code_at(gen, x, z, h, kinds[i], level, edge)
			var into := z - brow[xi]
			var wet := h < BeyondWorldGen.SEA_LEVEL and edge > 0.0
			var wood := 0.0
			var open := 0.0
			if not wet and edge > 25.0 and into < -20.0 and on_trail[i] == 0 and shore[i] > 0.9:
				open = smoothstep(0.86, 0.95, level)
				wood = _wood(kinds[i], BeyondWorldGen.inside(x, z), groves, x, z, h) * smoothstep(0.72, 0.86, level)
			var c: Color = colors[i]
			var o := i * 4
			land[o] = clampi(int(c.r * 255.0), 0, 255)
			land[o + 1] = clampi(int(c.g * 255.0), 0, 255)
			land[o + 2] = clampi(int(c.b * 255.0), 0, 255)
			land[o + 3] = clampi(int(128.0 + edge / 4.0), 0, 255)
			marks[o] = clampi(int(128.0 + sqrt(shore[i] * step) * (-6.0 if wet else 6.0)), 0, 255)
			marks[o + 1] = clampi(int(wood * 255.0), 0, 255)
			marks[o + 2] = clampi(int(128.0 + into * 0.5), 0, 255)
			marks[o + 3] = clampi(int(open * 255.0), 0, 255)
	# The heights themselves, as fine as the land is drawn: the squares' own laid into the rim's.
	var high: Image
	var wide := Vector2i(sheet.size / HEIGHT_STEP)
	if use_cache:
		high = Image.create_from_data(gen.rim.width, gen.rim.rows, false, Image.FORMAT_RF, gen.rim.heights.to_byte_array())
		high.resize(gen.rim.width * 2, gen.rim.rows * 2, Image.INTERPOLATE_BILINEAR)
		high.crop(wide.x, wide.y)
		var own := Image.create_from_data(BeyondWorldGen.SIZE, BeyondWorldGen.ROWS, false, Image.FORMAT_RF, gen.heights.to_byte_array())
		high.blit_rect(own, Rect2i(Vector2i.ZERO, own.get_size()), Vector2i((beyond_rect().position - sheet.position) / HEIGHT_STEP))
	else:
		high = Image.create_from_data(n, rows, false, Image.FORMAT_RF, heights.to_byte_array())
		high.resize(wide.x, wide.y, Image.INTERPOLATE_BILINEAR)
	high.convert(Image.FORMAT_RH)
	high.generate_mipmaps()
	var regions: Array = []
	var cell := sheet.size.x / G
	for b in BeyondWorldGen.BIOMES:
		var best := -1
		var best_at := Vector2i.ZERO
		for cz in range(4, gz - 4):
			for cx in range(4, G - 4):
				var sum := 0
				for dz in range(-3, 4):      # wide, so a big region is named in its middle
					for dx in range(-3, 4):
						sum += (4 - maxi(absi(dz), absi(dx))) * counts[((cz + dz) * G + cx + dx) * BeyondWorldGen.BIOMES + b]
				if sum > best:
					best = sum
					best_at = Vector2i(cx, cz)
		if best > 40:
			regions.append({"name": BeyondWorldGen.BIOME_NAMES[b],
					"xz": Vector2(sheet.position.x + (best_at.x + 0.5) * cell, sheet.position.y + (best_at.y + 0.5) * cell)})
	for l: Array in BeyondRim.LANDS:
		regions.append({"name": l[0], "xz": l[1]})
	for l: Array in BeyondRim.LAKES:
		regions.append({"name": l[0], "xz": l[1]})
	# The map tab reads beyond_regions every frame: replacing it from this
	# worker could free the array under it. beyond() swaps it in instead.
	_new = {"regions": regions, "rough": not use_cache, "heights": high,
		"land": Image.create_from_data(n, rows, false, Image.FORMAT_RGBA8, land),
		"marks": Image.create_from_data(n, rows, false, Image.FORMAT_RGBA8, marks),
		"kind": Image.create_from_data(n, rows, false, Image.FORMAT_R8, kinds),
		"life": Image.create_from_data(lw, rows / LIFE_CELL, false, Image.FORMAT_L8, lives)}


static var _read_for := 0

## Draws the outpost's chart (town_chart.gd). Call from a node in the outpost scene, once the town
## stands; takes two frames. Returns the texture (also stored).
static func capture_outpost(host: Node, px_width := 2048) -> Texture2D:
	var scene := host.get_tree().current_scene
	var outpost := scene.find_child("Outpost", true, false) if scene else null
	while is_instance_valid(outpost) and not outpost.is_built:
		await host.get_tree().process_frame
		if not is_instance_valid(host) or not host.is_inside_tree():
			return null
	if not is_instance_valid(outpost):
		return null
	if _read_for == outpost.get_instance_id() and DisplayServer.get_name() == "headless":
		return null      # nothing gets drawn: no reason to read the town again for every look at the map
	_read_for = outpost.get_instance_id()
	var plan := TownChart.read(outpost)
	outpost_houses = plan.houses
	outpost_sheet = await town_sheet(plan)
	if not is_instance_valid(host) or not host.is_inside_tree():
		return null
	var img := await _print(host, outpost_sheet, Vector2i(px_width, int(px_width * OUTPOST_RECT.size.y / OUTPOST_RECT.size.x)))
	if img == null:
		return null
	outpost_texture = ImageTexture.create_from_image(img)
	return outpost_texture


## The town's sheet from its plan (TownChart.read), drawn on a worker.
static func town_sheet(plan: Dictionary) -> Dictionary:
	var chart := TownChart.new()
	chart.plan = plan
	var got := []
	await PaceJobs.on_worker(func() -> void:
		chart.draw()
		got.append(load("res://art/map/town.webp"))
		got.append(chart.trodden(OUTPOST_RECT)), "map: the town")
	return {"rect": OUTPOST_RECT, "mesh": chart.pen.mesh(), "houses": got[0], "ground": {
		"trodden": ImageTexture.create_from_image(got[1]),
		"heights": ImageTexture.create_from_image(Image.create_from_data(TownGround.SX, TownGround.SZ, false, Image.FORMAT_RF, (plan.heights as PackedFloat32Array).to_byte_array())),
		"grid_pos": Vector2(TownGround.X0, TownGround.Z0) - Vector2(0.5, 0.5), "grid_size": Vector2(TownGround.SX, TownGround.SZ), "grid": 1.0}}


## Draws the land beside the town, both sides. Nobody needs it before the map is opened or the town is left.
static func capture_sides(host: Node) -> void:
	if _side_busy or not side_textures.is_empty() or DisplayServer.get_name() == "headless":
		while _side_busy and is_instance_valid(host) and host.is_inside_tree():
			await host.get_tree().process_frame
		return
	_side_busy = true
	var charts := [null, null]
	await preload("res://scripts/ui/loading/load_pace.gd").on_worker(func() -> void:
		for k in 2:
			charts[k] = ReachChart.new(ReachChart.read_side(SIDE_RECTS[k], k * 2.0 - 1.0), k * 2.0 - 1.0)
			charts[k].draw(), "map: both sides")
	var made: Array = []
	var sheets: Array = []
	for k in 2:
		if not is_instance_valid(host) or not host.is_inside_tree():
			break
		var p: Dictionary = charts[k].plan
		var grid := ReachChart.STEP
		sheets.append({"rect": SIDE_RECTS[k], "mesh": charts[k].pen.mesh(), "ground": {
			"heights": ImageTexture.create_from_image(Image.create_from_data(p.w, p.d, false, Image.FORMAT_RF, (p.heights as PackedFloat32Array).to_byte_array())),
			"grid_pos": SIDE_RECTS[k].position - Vector2.ONE * grid * 0.5, "grid_size": Vector2(p.w, p.d) * grid, "grid": grid,
			"brink": ImageTexture.create_from_image(Image.create_from_data(1024, 1, false, Image.FORMAT_RF, (p.brink as PackedFloat32Array).to_byte_array())), "has_brink": true, "wood_z": -232.0}})
		var img := await _print(host, sheets[k], Vector2i(SIDE_RECTS[k].size * SIDE_PX))
		if img == null:
			break
		made.append(ImageTexture.create_from_image(img))
	if made.size() == 2:
		side_sheets = sheets
		side_textures = made
	_side_busy = false


static func _print(host: Node, sheet: Dictionary, px: Vector2i) -> Image:
	var vp := SubViewport.new()
	vp.size = px
	vp.disable_3d = true
	vp.msaa_2d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var k := px.x / (sheet.rect as Rect2).size.x
	for n: CanvasItem in InkChart.lay_out(sheet, 1.0 / k, 1.0):
		vp.add_child(n)
	host.add_child(vp)
	vp.canvas_transform = Transform2D(0.0, Vector2.ONE * k, 0.0, -(sheet.rect as Rect2).position * k)
	# Two drawn frames; none are drawn headless or in the hidden window of a game that is closing.
	var drawn := Engine.get_frames_drawn() + 2
	while Engine.get_frames_drawn() < drawn:
		if DisplayServer.get_name() == "headless" or preload("res://scripts/ui/loading/load_pace.gd").closing:
			vp.queue_free()
			return null
		await (Engine.get_main_loop() as SceneTree).process_frame
	if not is_instance_valid(vp):
		return null
	var img := vp.get_texture().get_image()
	vp.queue_free()
	if img == null or img.is_empty():
		return null      # headless: nothing was drawn
	img.convert(Image.FORMAT_RGB8)
	img.generate_mipmaps()
	return img
