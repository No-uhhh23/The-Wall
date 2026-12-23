class_name MiniCharts
extends RefCounted
## The grounds the round minimap turns under the player. Each is made once a
## session and kept; nothing here is drawn again while you play.
##   Outpost: MapCharts' photograph, with a plan of the cave behind the Wall
##   added north of it (the photograph only sees the rock above the cave).
##   Beyond: the land's height grid, ground colours and trails as textures;
##   minimap.gdshader paints them.

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const TRAILS := preload("res://scripts/beyond/beyond_trails.gd")
const CAVE_TOP := -670.0       # north end of the outpost chart (z)
const CAVE_X := 145.0          # the cave lies within this of x 0
const CAVE_STEP := 2.0         # metres between cave samples (as in tools/cave/build.py)
const TRAIL_PX := 2048         # 2 m a pixel

static var outpost_chart: Texture2D
static var outpost_level := 1.0
static var outpost_rect := Rect2()
static var land_ground: Texture2D
static var land_heights: Texture2D
static var land_trails: Texture2D
static var rim_ground: Texture2D      # round the squares: colour, and in alpha how far inside the rim
static var rim_heights: Texture2D


static func make_outpost(host: Node) -> void:
	if outpost_chart:
		return
	# Holds the loading curtain (it waits for running jobs), so the one extra
	# picture of the town is never a hitch in play.
	Pace.jobs += 1
	var photo_tex := MapCharts.outpost_texture
	if photo_tex == null:
		photo_tex = await MapCharts.capture_outpost(host)
	Pace.jobs = maxi(Pace.jobs - 1, 0)
	if photo_tex == null or not is_instance_valid(host):
		return
	var photo := photo_tex.get_image()
	if photo == null or photo.is_empty():
		return   # headless: nothing was drawn
	var scene := host.get_tree().current_scene
	var cave := scene.find_child("Cavern", true, false) as WallCavern if scene else null
	var out := {}
	# Drawn with the cave itself (tools/cave/build.py): air and rock from above.
	var plan := FileAccess.get_file_as_bytes(CaveModel.DIR + "plan.bin") if cave else PackedByteArray()
	if not is_instance_valid(host):
		return
	await Pace.on_worker(func() -> void: _join(photo, plan, out), "minimap: chart")
	outpost_level = out.level
	outpost_rect = out.rect
	outpost_chart = ImageTexture.create_from_image(out.img)


static func _join(photo: Image, air: PackedByteArray, out: Dictionary) -> void:
	photo.convert(Image.FORMAT_RGB8)
	photo.clear_mipmaps()
	var r := MapCharts.OUTPOST_RECT
	var ppm := photo.get_width() / r.size.x
	# A photograph taken at night is dark: work out how much to lift it.
	var small := photo.duplicate() as Image
	small.resize(32, 32, Image.INTERPOLATE_LANCZOS)
	var sum := 0.0
	for y in range(6, 28):
		for x in range(4, 28):
			sum += small.get_pixel(x, y).get_luminance()
	out.level = clampf(0.42 / maxf(sum / (22 * 24), 0.02), 0.7, 6.0)
	if air.is_empty():
		out.rect = r
		photo.generate_mipmaps()
		out.img = photo
		return
	var rect := Rect2(r.position.x, CAVE_TOP, r.size.x, r.end.y - CAVE_TOP)
	var img := Image.create(photo.get_width(), int(rect.size.y * ppm), false, Image.FORMAT_RGB8)
	var dim: float = 1.0 / out.level
	var rock := Color(0.13, 0.12, 0.15) * dim
	var ground := Color(0.62, 0.55, 0.46) * dim
	img.fill(rock)
	var top := int((r.position.y - CAVE_TOP) * ppm)
	img.blit_rect(photo, Rect2i(Vector2i.ZERO, photo.get_size()), Vector2i(0, top))
	var ph := int((WallCavern.FACE_Z - CAVE_TOP) * ppm)
	img.fill_rect(Rect2i(0, 0, img.get_width(), ph), rock)
	var plan := Image.create_from_data(int(CAVE_X * 2.0 / CAVE_STEP), int((WallCavern.FACE_Z - CAVE_TOP) / CAVE_STEP), false, Image.FORMAT_L8, air)
	plan.resize(plan.get_width() * 2, plan.get_height() * 2, Image.INTERPOLATE_CUBIC)
	var tinted := Image.create(plan.get_width(), plan.get_height(), false, Image.FORMAT_RGB8)
	for y in tinted.get_height():
		for x in tinted.get_width():
			tinted.set_pixel(x, y, rock.lerp(ground, smoothstep(0.42, 0.58, plan.get_pixel(x, y).r)))
	tinted.resize(int(CAVE_X * 2.0 * ppm), ph, Image.INTERPOLATE_CUBIC)
	img.blit_rect(tinted, Rect2i(Vector2i.ZERO, tinted.get_size()), Vector2i(int((-CAVE_X - r.position.x) * ppm), 0))
	img.generate_mipmaps()
	out.rect = rect
	out.img = img


static func make_beyond(gen: BeyondWorldGen) -> void:
	if land_heights or gen == null or gen.heights.is_empty():
		return
	var heights := gen.heights
	var ground := gen.ground
	var lines: Array = TRAILS.map_lines()
	var out := {}
	await Pace.on_worker(func() -> void:
		var n := BeyondWorldGen.SIZE
		var rows := BeyondWorldGen.ROWS
		out.h = Image.create_from_data(n, rows, false, Image.FORMAT_RF, heights.to_byte_array())
		out.g = Image.create_from_data(n, rows, false, Image.FORMAT_RGB8, ground)
		var r := gen.rim
		var made := PackedByteArray()
		made.resize(r.size.x * r.size.y * 4)
		for zi in r.size.y:
			for xi in r.size.x:
				var x := r.origin.x + (xi + 0.5) * r.step
				var z := r.origin.y + (zi + 0.5) * r.step
				var c: Color = BeyondRim.colours(r.biome_at(x, z), r.height_at(x, z), 0.0)[0]
				var i := (zi * r.size.x + xi) * 4
				made[i] = c.r8
				made[i + 1] = c.g8
				made[i + 2] = c.b8
				made[i + 3] = clampi(int(128.0 + r.inside_by(x, z)), 0, 255)
		out.rg = Image.create_from_data(r.size.x, r.size.y, false, Image.FORMAT_RGBA8, made)
		out.rh = Image.create_from_data(r.width, r.rows, false, Image.FORMAT_RF, r.heights.to_byte_array())
		out.t = _trail_image(lines), "minimap: land")
	rim_ground = ImageTexture.create_from_image(out.rg)
	rim_heights = ImageTexture.create_from_image(out.rh)
	land_ground = ImageTexture.create_from_image(out.g)
	land_trails = ImageTexture.create_from_image(out.t)
	land_heights = ImageTexture.create_from_image(out.h)


static func _trail_image(lines: Array) -> Image:
	var px := TRAIL_PX / (BeyondWorldGen.HALF * 2.0)
	var mid := Vector2(BeyondWorldGen.HALF, BeyondWorldGen.NORTH)
	var tall := int((BeyondWorldGen.NORTH + BeyondWorldGen.HALF) * px)
	var img := Image.create(TRAIL_PX, tall, false, Image.FORMAT_L8)
	for line in lines:
		var pts: PackedVector2Array = line[0]
		var r := 1.5 if float(line[1]) > 0.6 else 1.0
		for k in pts.size() - 1:
			var steps := maxi(1, int(ceil(pts[k].distance_to(pts[k + 1]) * px)))
			for j in steps:
				var p := (pts[k].lerp(pts[k + 1], float(j) / steps) + mid) * px
				for y in range(maxi(0, int(p.y - r)), mini(tall - 1, int(p.y + r) + 1) + 1):
					for x in range(maxi(0, int(p.x - r)), mini(TRAIL_PX - 1, int(p.x + r) + 1) + 1):
						var v := clampf(r + 0.5 - Vector2(x + 0.5, y + 0.5).distance_to(p), 0.0, 1.0)
						if v > img.get_pixel(x, y).r:
							img.set_pixel(x, y, Color(v, v, v))
	return img
