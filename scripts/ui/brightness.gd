class_name Brightness
extends RefCounted
## The Brightness setting: a curve laid over the finished 3D picture. It lifts the
## middle and leaves black black and white white; the interface is drawn after it
## and never changes.
##
## Many things put an environment of their own before the camera (day and night,
## the cave, a fight, the Unfallen, the dark in Candlewake), often a copy of the
## last one. So nobody is told: just before each picture is drawn, whichever
## environment it uses gets the curve. At 1.0 there is no curve at all.

const LOWEST := 0.8
const HIGHEST := 1.4
const OURS := &"brightness_enabled_it"

static var _curve: Texture2D
static var _following := false


static func put(value: float) -> void:
	_curve = null if is_equal_approx(value, 1.0) else curve(clampf(value, LOWEST, HIGHEST))
	if not _following:
		_following = true
		RenderingServer.frame_pre_draw.connect(_follow)


## Half floats: eight bits would show steps in a night sky.
static func curve(gamma: float) -> Texture2D:
	var im := Image.create(256, 1, false, Image.FORMAT_RGBAH)
	for x in 256:
		var v := pow(x / 255.0, 1.0 / gamma)
		im.set_pixel(x, 0, Color(v, v, v))
	return ImageTexture.create_from_image(im)


## The environment the player's picture is drawn with.
static func environment() -> Environment:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return null
	var cam := tree.root.get_camera_3d()
	if cam and cam.environment:
		return cam.environment
	var world := tree.root.find_world_3d()
	return world.environment if world else null


static func _follow() -> void:
	var env := environment()
	if env == null or env.adjustment_color_correction == _curve:
		return
	env.adjustment_color_correction = _curve
	if _curve and not env.adjustment_enabled:
		env.adjustment_enabled = true
		env.set_meta(OURS, true)
	elif _curve == null and env.has_meta(OURS):
		env.adjustment_enabled = false
		env.remove_meta(OURS)
