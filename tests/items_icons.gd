extends SceneTree
## Renders one 256 px icon per item into res://art/items/icons/<id>.png
## (transparent background) and a contact sheet to user://shots/items_sheet.png.
## Needs a renderer (not --headless):
##   godot --audio-driver Dummy --path . --script res://tests/items_icons.gd
##   godot --audio-driver Dummy --path . --script res://tests/items_icons.gd -- sheet   (sheet only, no icon files)
##   godot --audio-driver Dummy --path . --script res://tests/items_icons.gd -- only=ghostfang,wallwarden_chest

const SIZE := 256
const SHEET_TILE := 160
const SHEET_COLS := 12


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var write_icons := not args.has("sheet")
	var only := PackedStringArray()
	for a in args:
		if a.begins_with("only="):
			only = a.substr(5).split(",")
	var ids := ItemCatalog.all_ids() if only.is_empty() else only

	var vp := SubViewport.new()
	vp.size = Vector2i(SIZE, SIZE)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var world := Node3D.new()
	vp.add_child(world)
	var env := WorldEnvironment.new()
	var e := (ArtStyle.environment("outpost_day").duplicate() as Environment)
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.fog_enabled = false
	e.volumetric_fog_enabled = false
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.62, 0.66, 0.8)
	e.ambient_light_energy = 0.9
	var vulkan := RenderingServer.get_rendering_device() != null      # it lights cloth more than the compatibility renderer the weapons were taken in
	env.environment = e
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.93, 0.8)
	sun.light_energy = 1.25
	sun.rotation = Vector3(-0.75, 0.6, 0.0)
	world.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.light_color = Color(0.55, 0.65, 1.0)
	fill.light_energy = 0.35
	fill.rotation = Vector3(-0.2, PI + 0.8, 0.0)
	world.add_child(fill)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	world.add_child(cam)
	cam.current = true

	if write_icons:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ItemCatalog.ICON_DIR))
	DirAccess.make_dir_recursive_absolute("user://shots")
	var rows := int(ceil(ids.size() / float(SHEET_COLS)))
	var sheet := Image.create(SHEET_TILE * SHEET_COLS, SHEET_TILE * rows, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.16, 0.15, 0.2))

	var game_curve := e.tonemap_mode
	var game_exposure := e.tonemap_exposure
	var i := 0
	for id in ids:
		var it := ItemCatalog.get_item(id)
		# The game's AgX curve sinks dark cloth and leather to black at this size.
		var clothes: bool = it.kind == "armor"
		e.tonemap_mode = Environment.TONE_MAPPER_FILMIC if clothes else game_curve
		e.tonemap_exposure = (0.95 if vulkan else 1.7) if clothes else game_exposure
		e.ambient_light_energy = (0.6 if vulkan else 1.25) if clothes else 0.9
		fill.light_energy = (0.45 if vulkan else 0.9) if clothes else 0.35
		e.adjustment_enabled = clothes and vulkan
		e.adjustment_contrast = 1.12
		e.adjustment_saturation = 1.35
		var holder := Node3D.new()
		world.add_child(holder)
		var model := ItemVisuals.build(id)
		holder.add_child(model)
		_pose(model, it)
		var box := _world_bounds(holder)
		var c := box.get_center()
		var ext := maxf(box.size.x, box.size.y) * 1.12 + 0.02
		if it.kind == "armor" and it.slot == "hands":
			# One glove fills the picture; the pair hangs a whole body apart.
			c.x = box.end.x - box.size.y * 0.3
			ext = box.size.y * 1.15
		cam.size = ext
		var cam_dir := Vector3(0.0, 0.12, 1.0).normalized()
		if it.kind == "armor":
			cam_dir = Vector3(0.35, 0.18, -1.0).normalized()
		cam.look_at_from_position(c + cam_dir * 6.0, c)
		for k in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		var img := vp.get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		if it.kind == "armor":
			_lift(img)
		if write_icons:
			img.save_png(ProjectSettings.globalize_path(it.icon))
		var tile := img.duplicate() as Image
		tile.resize(SHEET_TILE, SHEET_TILE, Image.INTERPOLATE_LANCZOS)
		var bg := Image.create(SHEET_TILE, SHEET_TILE, false, Image.FORMAT_RGBA8)
		bg.fill(ItemCatalog.rarity_color(it.rarity).darkened(0.72))
		bg.blend_rect(tile, Rect2i(0, 0, SHEET_TILE, SHEET_TILE), Vector2i.ZERO)
		sheet.blit_rect(bg, Rect2i(0, 0, SHEET_TILE, SHEET_TILE), Vector2i((i % SHEET_COLS) * SHEET_TILE, (i / SHEET_COLS) * SHEET_TILE))
		holder.queue_free()
		i += 1
	sheet.save_png("user://shots/items_sheet.png")
	print("items_icons: rendered %d items -> %s" % [i, ProjectSettings.globalize_path("user://shots/items_sheet.png")])
	quit()


## Weapons lie on a diagonal, blade to the upper right; the rest face the camera.
func _pose(model: Node3D, it: Dictionary) -> void:
	if it.kind != "weapon":
		return
	match str(it.weapon_type):
		"shield":
			model.rotation = Vector3(0, PI, 0)
		"bow":
			model.rotation = Vector3(0, PI * 0.5, -PI * 0.25)
		"crossbow":
			model.rotation = Vector3(0.85, PI * 0.5 + 0.55, 0.0)
		_:
			model.rotation = Vector3(0, 0, -PI * 0.25)


func _world_bounds(n: Node3D) -> AABB:
	var b := ItemVisuals.bounds(n)
	return b


## Black breeches on a dark menu slot are a hole: dark pieces are lifted until
## their shape reads. Pieces that are light enough stay as they are.
func _lift(img: Image) -> void:
	const WANT := 0.3
	var sum := 0.0
	var n := 0
	for y in range(0, img.get_height(), 3):
		for x in range(0, img.get_width(), 3):
			var c := img.get_pixel(x, y)
			if c.a > 0.5:
				sum += c.get_luminance()
				n += 1
	if n == 0 or sum / n >= WANT:
		return
	var curve := clampf(log(WANT) / log(maxf(sum / n, 0.02)), 0.55, 1.0)
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a > 0.0:
				var v := maxf(c.v, 0.001)
				c.v = pow(v, curve)
				c.s *= lerpf(curve, 1.0, smoothstep(0.05, 0.4, v))   # lifted blacks stay grey-black, colours stay
				img.set_pixel(x, y, c)
