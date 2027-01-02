class_name MapCharts
extends RefCounted
const PaceJobs := preload("res://scripts/ui/loading/load_pace.gd")   # jobs that say themselves when done
## Makes the pictures the Map tab draws on.
##
## The Beyond: a painted survey of the land beyond the Wall, built from
## BeyondWorldGen (hill shading, water, contour lines, parchment tone),
## cached to user:// so it is only made once per world version.
## The Outpost: drawn once from its own plan, town and both sides together (reach_chart.gd).

const BEYOND_RES := 1100             # pixels from west to east: about 10 m each
const TRAILS := preload("res://scripts/beyond/beyond_trails.gd")
const TRAIL_SCALE := 2              # the trails need finer pixels than the survey
const ReachChart := preload("res://scripts/ui/menus/reach_chart.gd")
const OUTPOST_RECT := Rect2(-300, -330, 600, 410)   # world x, z, width, depth
## The land beside the town, west and east, out past the mountain's ends. Laid over the town's own sheet.
const SIDE_RECTS := [Rect2(-2270, -330, 2000, 410), Rect2(270, -330, 2000, 410)]
const OUTPOST_PX := 2048.0 / 600.0   # pixels a metre, on all three: a softer sheet beside a sharp one shows its edge

static var beyond_texture: Texture2D
static var beyond_regions: Array = []    # [{ name, xz }]
static var life: Image                   # which land each cell belongs to, a byte each (Habitats.code_at)
const LIFE_CELL := 3                     # pixels of the survey to a cell
static var outpost_texture: Texture2D
static var side_textures: Array = []     # west, east; there as soon as outpost_texture is
static var _drawing := false
static var _land := {}                   # ReachChart.read_land()'s
static var _land_task := -1
static var outpost_houses: Array = []    # TownChart.read()'s: where each house stands, what it is for
static var _beyond_task := -1
static var _beyond_image: Image
static var _life_new: Image
static var _beyond_regions_new: Array = []   # written by the worker, swapped in on the main thread


static func beyond_rect() -> Rect2:
	var h := BeyondWorldGen.HALF
	return Rect2(-h, -BeyondWorldGen.NORTH, h * 2.0, BeyondWorldGen.NORTH + h)


## The whole round world: the sheet the Map tab draws.
static func world_rect() -> Rect2:
	return Rect2(-5632, -7680, 11264, 10240)      # BeyondRim.rect(), which has to be read from its file first


static func _cache_path() -> String:
	return "user://map_beyond_v%d_%d_%s_r9.png" % [BeyondWorldGen.VERSION, BeyondWorldGen.SEED, BeyondWorldGen.passes_key()]


## Returns the Beyond chart, or null while it is still being drawn (call
## again next frame). The first time ever it takes a few seconds on a worker
## thread; after that it loads from user://.
static func beyond() -> Texture2D:
	if beyond_texture:
		return beyond_texture
	if FileAccess.file_exists(_cache_path()) and FileAccess.file_exists(_cache_path() + ".json") and FileAccess.file_exists(_cache_path() + ".life.png"):
		life = Image.load_from_file(_cache_path() + ".life.png")
		var img := Image.load_from_file(_cache_path())
		var regions = JSON.parse_string(FileAccess.get_file_as_string(_cache_path() + ".json"))
		if img and life and regions is Array:
			life.convert(Image.FORMAT_L8)
			beyond_regions = []
			for r in regions:
				beyond_regions.append({"name": r.name, "xz": Vector2(r.x, r.z)})
			beyond_texture = ImageTexture.create_from_image(_ink_trails(img))
			return beyond_texture
	if _beyond_task == -1:
		_beyond_task = PaceJobs.add_task(_draw_beyond, false, "Draw beyond map")
	elif PaceJobs.task_done(_beyond_task):
		PaceJobs.task_wait(_beyond_task)
		_beyond_task = -1
		if _beyond_image:
			beyond_regions = _beyond_regions_new
			_beyond_regions_new = []
			_beyond_image.save_png(_cache_path())
			life = _life_new
			life.save_png(_cache_path() + ".life.png")
			var out: Array = []
			for r in beyond_regions:
				out.append({"name": r.name, "x": r.xz.x, "z": r.xz.y})
			var f := FileAccess.open(_cache_path() + ".json", FileAccess.WRITE)
			if f:
				f.store_string(JSON.stringify(out))
			beyond_texture = ImageTexture.create_from_image(_ink_trails(_beyond_image))
			_beyond_image = null
	return beyond_texture


## The trails (beyond_trails.gd), inked over the survey: dashes for the worn
## roads, sparse dots for paths few still use. Done after loading, so a new
## trail network never needs the survey painted again.
static func _ink_trails(img: Image) -> Image:
	var lines: Array = TRAILS.map_lines()
	if lines.is_empty():
		return img
	img.resize(img.get_width() * TRAIL_SCALE, img.get_height() * TRAIL_SCALE, Image.INTERPOLATE_CUBIC)
	var n := img.get_width()
	var px := n / world_rect().size.x
	var ink := Color(0.27, 0.14, 0.08)
	var halo := Color(0.93, 0.85, 0.68)
	for pass_i in 2:
		for line in lines:
			var pts: PackedVector2Array = line[0]
			var road: bool = float(line[1]) > 0.6
			var s := 0.0
			for k in pts.size() - 1:
				var len := pts[k].distance_to(pts[k + 1])
				var steps := maxi(1, int(ceil(len * px / 0.6)))
				for j in steps:
					var t := float(j) / steps
					var on := fmod(s + len * t, 30.0 if road else 26.0) < (19.0 if road else 7.0)
					if not on:
						continue
					var p := (pts[k].lerp(pts[k + 1], t) - world_rect().position) * px
					if pass_i == 0:
						_dab(img, p, 2.1, halo, 0.12)
					else:
						_dab(img, p, 1.15 if road else 0.95, ink, 0.6)
				s += len
	return img


## A soft round dot.
static func _dab(img: Image, p: Vector2, r: float, c: Color, a: float) -> void:
	for y in range(maxi(0, int(p.y - r)), mini(img.get_height() - 1, int(p.y + r) + 1) + 1):
		for x in range(maxi(0, int(p.x - r)), mini(img.get_width() - 1, int(p.x + r) + 1) + 1):
			var k := clampf(r - Vector2(x + 0.5, y + 0.5).distance_to(p) + 0.5, 0.0, 1.0)
			if k > 0.0:
				img.set_pixel(x, y, img.get_pixel(x, y).lerp(c, k * a))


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
	var img := Image.create(n, rows, false, Image.FORMAT_RGB8)
	var light := Vector3(-0.6, 0.75, -0.5).normalized()
	var paper := Color(0.86, 0.78, 0.62)
	var ink := Color(0.25, 0.17, 0.12)
	# Where the Wall's rock begins, for every column: spurs that reach out over the land, and coves between
	# them. Never further back than the foot of the Wall, where the heights already climb it.
	var brow := PackedFloat32Array()
	brow.resize(n)
	for xi in n:
		var x := sheet.position.x + (xi + 0.5) * step
		var spur := 0.45 + gen._n_hills.get_noise_2d(x * 0.45, 1310.0) * 0.7 + gen._n_hills.get_noise_2d(x * 1.5, 1710.0) * 0.75
		brow[xi] = BeyondWorldGen.HALF - 70.0 - maxf(spur, 0.0) * 130.0
	for zi in rows:
		for xi in n:
			var i := zi * n + xi
			var h := heights[i]
			var hl := heights[zi * n + maxi(xi - 1, 0)]
			var hr := heights[zi * n + mini(xi + 1, n - 1)]
			var hu := heights[maxi(zi - 1, 0) * n + xi]
			var hd := heights[mini(zi + 1, rows - 1) * n + xi]
			var nrm := Vector3(hl - hr, 2.0 * step, hu - hd).normalized()
			var shade := clampf(nrm.dot(light), 0.0, 1.0)
			var c: Color = colors[i]
			var edge := from_rim[i]
			var wet := h < BeyondWorldGen.SEA_LEVEL and edge > 0.0
			if wet:
				var depth := clampf(-h / 30.0, 0.0, 1.0)
				c = Color(0.42, 0.62, 0.64).lerp(Color(0.18, 0.32, 0.42), depth)
				shade = 0.85
			var slope := 1.0 - nrm.y
			c = c.lerp(c.darkened(0.3), clampf(slope * 2.0, 0.0, 1.0))
			c = c * (0.55 + 0.6 * shade)
			# Paint it onto paper: desaturate a little and warm it.
			var l := c.get_luminance()
			c = c.lerp(Color(l, l, l), 0.25).lerp(paper * (0.55 + 0.6 * l), 0.3)
			# Contour lines every 40 m, stronger every 200 m.
			if h > BeyondWorldGen.SEA_LEVEL and edge > 0.0:
				var band := floorf(h / 40.0)
				if floorf(hl / 40.0) != band or floorf(hu / 40.0) != band:
					var major := int(band) % 5 == 0
					c = c.lerp(ink, 0.35 if major else 0.16)
			# Shore line.
			if edge > 6.0 and ((h < 0.0) != (hr < 0.0) or (h < 0.0) != (hd < 0.0)):
				c = c.lerp(ink, 0.5)
			var z := sheet.position.y + (zi + 0.5) * step
			var x := sheet.position.x + (xi + 0.5) * step
			if zi % LIFE_CELL == 1 and xi % LIFE_CELL == 1 and xi / LIFE_CELL < lw and zi / LIFE_CELL < rows / LIFE_CELL:
				lives[zi / LIFE_CELL * lw + xi / LIFE_CELL] = Habitats.code_at(gen, x, z, h, kinds[i], nrm.y, edge)
			# The Wall itself closes the south: a band of dark rock, ragged on both sides.
			var into := z - brow[xi]
			if into > 0.0 and edge > 0.0:
				var crag := 0.5 + 0.5 * gen._n_hills.get_noise_2d(x * 3.0, z * 1.2)
				c = c.lerp(Color(0.33, 0.27, 0.25).lerp(Color(0.52, 0.45, 0.39), crag), smoothstep(-step, step, into))
				if into < step * 1.3 or z < maxf(brow[maxi(xi - 1, 0)], brow[mini(xi + 1, n - 1)]):
					c = c.lerp(ink, 0.7)
			elif into > -70.0 and edge > 0.0:
				# its scree and its shadow lie on the land below
				var strewn := smoothstep(-70.0, 0.0, into + 40.0 * gen._n_hills.get_noise_2d(x * 5.0, z * 5.0))
				c = c.lerp(Color(0.36, 0.31, 0.26), strewn * 0.55)
			var past := maxf(-edge, z - BeyondWorldGen.HALF - 130.0 - 90.0 * gen._n_hills.get_noise_2d(x * 1.6, 77.0))
			if past > 0.0:
				# Off the mountain: hatched cliffs that sink into cloud.
				var turn := atan2(z + BeyondWorldGen.HALF, x) * 260.0
				var hatch := smoothstep(0.1, 0.8, sin(turn + sin(turn * 0.23) * 2.0)) * smoothstep(150.0, 20.0, past)
				c = c.lerp(ink, hatch * 0.45)
				var puff := gen._n_hills.get_noise_2d(x * 0.5, z * 1.1)
				var cloud := Color(0.90, 0.86, 0.77).darkened(clampf(puff * 0.22, -0.05, 0.14))
				c = c.lerp(cloud, smoothstep(10.0, 210.0, past + puff * 60.0))
				if past < step * 1.3:
					c = c.lerp(ink, 0.6)
			img.set_pixel(xi, zi, Color(clampf(c.r, 0, 1), clampf(c.g, 0, 1), clampf(c.b, 0, 1)))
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
	_beyond_regions_new = regions
	_life_new = Image.create_from_data(lw, rows / LIFE_CELL, false, Image.FORMAT_L8, lives)
	_beyond_image = img


static var _read_for := 0

## Draws the outpost's chart (reach_chart.gd): the town and the land on both sides of it, three sheets that are there in
## the same moment. Call from a node in the outpost scene; the minimap does, behind the loading screen. What can be read
## before the town stands is read on a worker while it is built. Returns the town's sheet (all are stored).
static func capture_outpost(host: Node) -> Texture2D:
	while _drawing:
		await (Engine.get_main_loop() as SceneTree).process_frame
		if not is_instance_valid(host) or not host.is_inside_tree():
			return null
	if outpost_texture:
		return outpost_texture
	_drawing = true
	var made := await _draw_outpost(host)
	_drawing = false
	if made.size() == 3:
		outpost_texture = made[0]
		side_textures = [made[1], made[2]]
		_land = {}
	return outpost_texture


static func _draw_outpost(host: Node) -> Array:
	var scene := host.get_tree().current_scene
	var outpost := scene.find_child("Outpost", true, false) if scene else null
	var shown := DisplayServer.get_name() != "headless"
	while is_instance_valid(outpost) and not outpost.is_built:
		if shown:
			_read_land(outpost)
		await host.get_tree().process_frame
		if not is_instance_valid(host) or not host.is_inside_tree():
			return []
	if not is_instance_valid(outpost):
		return []
	if _read_for == outpost.get_instance_id() and not shown:
		return []      # nothing gets drawn: no reason to read the town again for every look at the map
	_read_for = outpost.get_instance_id()
	var plan := ReachChart.read(outpost)
	outpost_houses = plan.houses
	if not shown:
		return []
	_read_land(outpost)
	while _land_task != -1:
		if PaceJobs.task_done(_land_task):
			PaceJobs.task_wait(_land_task)
			_land_task = -1
			break
		await (Engine.get_main_loop() as SceneTree).process_frame
		if PaceJobs.closing or not is_instance_valid(host) or not host.is_inside_tree():
			return []
	if _land.is_empty():
		return []
	plan.merge(_land)
	var look := ReachChart.ground(plan)
	var made: Array = []
	for rect: Rect2 in [OUTPOST_RECT, SIDE_RECTS[0], SIDE_RECTS[1]]:
		var sheet := ReachChart.new()
		sheet.setup(plan, look, rect, OUTPOST_PX)
		var img := await _print(host, sheet, Vector2i((rect.size * OUTPOST_PX).round()))
		if img == null or not is_instance_valid(host) or not host.is_inside_tree():
			return []
		made.append(ImageTexture.create_from_image(img))
	return made


## Trees, brink and heights of the land beside the town, on a worker, once Reach has its ground.
static func _read_land(outpost: Node) -> void:
	if _land_task != -1 or not _land.is_empty() or outpost.get("reach") == null or outpost.reach.near == null:
		return
	Rise.swell(0.0, -250.0)      # (makes its grid here, not on two threads at once)
	_land_task = PaceJobs.add_task(func() -> void: _land = ReachChart.read_land(), false, "map: the land beside the town")


static func _print(host: Node, sheet: Control, px: Vector2i) -> Image:
	var vp := SubViewport.new()
	vp.size = px
	vp.disable_3d = true
	vp.msaa_2d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	vp.add_child(sheet)
	host.add_child(vp)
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
	await PaceJobs.on_worker(func() -> void: img.generate_mipmaps(), "map: mipmaps")
	return img
