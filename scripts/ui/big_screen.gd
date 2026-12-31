class_name BigScreen
extends Node
## Screens with more pixels than 4K. The engine's last steps (FSR 2, the finished picture) cost by the pixels of
## the window, not by those drawn: a 5120x2880 screen took 500 MB and a third more graphics time than 4K, and the
## card's memory ran over (Noah, Dec 31: 8 pictures a second). So there the land is painted on a sheet of 4K's
## pixel count, laid smoothly over the window under everything else; menus and letters keep every pixel.
## The sheet looks through the game's own camera: cameras, worlds and effects need to know nothing of it. Up to
## 4K nothing here exists.
##
## Ask BigScreen.drawn(root) for the viewport that really draws the land (its upscaler, its scale), and
## BigScreen.show_land(root, false) instead of root.disable_3d.

static var pixels := 3840 * 2160      # a test may set it lower
const SPARE := 1.1          # a screen a little over it is left alone
## What the window's own viewport was told by the project settings.
const ALIKE: Array[StringName] = [&"msaa_3d", &"screen_space_aa", &"use_taa", &"use_debanding", &"use_occlusion_culling",
	&"fsr_sharpness", &"texture_mipmap_bias", &"anisotropic_filtering_level", &"positional_shadow_atlas_16_bits",
	&"positional_shadow_atlas_quad_0", &"positional_shadow_atlas_quad_1", &"positional_shadow_atlas_quad_2",
	&"positional_shadow_atlas_quad_3", &"positional_shadow_atlas_size"]

static var _now: BigScreen
static var _land := true

var sheet := SubViewport.new()
var _root: Window
var _atlas := 0
var _camera := RID()
var _canvas := RID()
var _picture := RID()
var _covers := Rect2()


## The size the land's finished picture has in a window of this size.
static func size_for(window: Vector2i) -> Vector2i:
	var n := float(window.x) * window.y
	if n <= pixels * SPARE:
		return window
	var k := sqrt(pixels / n)
	return Vector2i(roundi(window.x * k * 0.5) * 2, roundi(window.y * k * 0.5) * 2)


static func drawn(root: Window) -> Viewport:
	return _now.sheet if _now else root as Viewport


## Lines of that viewport.
static func lines(root: Window) -> int:
	return size_for(root.size).y


## Puts the sheet there or takes it away, whichever the window needs now.
static func fit(root: Window) -> void:
	var size := size_for(root.size)
	if size == root.size:
		if _now:
			_now._leave()
		return
	if _now == null:
		_now = BigScreen.new()
		_now._come(root)
	if _now.sheet.size != size:
		_now.sheet.size = size


## Behind a curtain nobody sees the land.
static func show_land(root: Window, on: bool) -> void:
	_land = on
	root.disable_3d = not on or _now != null
	if _now:
		_now.sheet.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED


static func gpu_ms(root: Window) -> float:
	var ms := RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())
	return ms + RenderingServer.viewport_get_measured_render_time_gpu(_now.sheet.get_viewport_rid()) if _now else ms


func _come(root: Window) -> void:
	_root = root
	name = "BigScreen"
	process_mode = Node.PROCESS_MODE_ALWAYS
	for what in ALIKE:
		sheet.set(what, root.get(what))
	sheet.gui_disable_input = true
	add_child(sheet)
	# Painted without a node: photo mode, talks and scenes hide or move every CanvasLayer they find.
	_canvas = RenderingServer.canvas_create()
	_picture = RenderingServer.canvas_item_create()
	RenderingServer.canvas_item_set_parent(_picture, _canvas)
	RenderingServer.canvas_item_set_default_texture_filter(_picture, RenderingServer.CANVAS_ITEM_TEXTURE_FILTER_LINEAR)
	RenderingServer.viewport_attach_canvas(root.get_viewport_rid(), _canvas)
	RenderingServer.viewport_set_canvas_stacking(root.get_viewport_rid(), _canvas, -1000, 0)
	RenderingServer.viewport_set_measure_render_time(sheet.get_viewport_rid(), true)
	RenderingServer.frame_pre_draw.connect(_follow)
	_land = not root.disable_3d
	# the window's own land pictures shrink to nothing much
	_atlas = root.positional_shadow_atlas_size
	root.positional_shadow_atlas_size = 0
	root.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	root.scaling_3d_scale = 0.1
	show_land(root, _land)
	root.add_child.call_deferred(self)


func _leave() -> void:
	_now = null
	RenderingServer.frame_pre_draw.disconnect(_follow)
	_root.positional_shadow_atlas_size = _atlas
	_root.disable_3d = not _land
	RenderingServer.free_rid(_picture)
	RenderingServer.free_rid(_canvas)
	queue_free()


## Whoever has the camera now: a talk, a climb and the photo mode bring their own.
func _follow() -> void:
	var all := _root.get_visible_rect()      # changes with the window and the interface size
	if all != _covers:
		_covers = all
		RenderingServer.canvas_item_clear(_picture)
		RenderingServer.canvas_item_add_texture_rect(_picture, all, sheet.get_texture().get_rid())
	var cam := _root.get_camera_3d()
	var rid := cam.get_camera_rid() if cam else RID()
	if rid != _camera:
		_camera = rid
		RenderingServer.viewport_attach_camera(sheet.get_viewport_rid(), rid)
