class_name TitleBackdrop
extends CanvasLayer
## The living painting behind the title menu: the outpost on its cliff beneath
## the Wall at dusk, the same painting the loading screens use
## (art/loading/lantern_night.jpg). art/title/title_painting.gdshader brings it
## to life: the view drifts and follows the mouse in 2.5D, stars twinkle,
## windows flicker, mist rolls over the sea of clouds, now and then a star
## falls. Lantern motes drift up from the outpost on top.
##
## One texture and one full-screen pass: loads at once and costs next to
## nothing per frame. The masks come from tools/make_title_masks.py; rerun it
## if the painting changes.

const PAINTING := "res://art/loading/lantern_night.jpg"
const MASKS := "res://art/title/title_masks.png"
const SHADER := "res://art/title/title_painting.gdshader"

var _rect: ColorRect
var _mat: ShaderMaterial
var _motes: CPUParticles2D
var _look := Vector2.ZERO
var _tex_aspect := 16.0 / 9.0


func _init() -> void:
	layer = -10   # under the menu's own CanvasLayer


func _ready() -> void:
	var tex: Texture2D = load(PAINTING)
	_tex_aspect = float(tex.get_width()) / float(tex.get_height())
	_mat = ShaderMaterial.new()
	_mat.shader = load(SHADER)
	_mat.set_shader_parameter("painting", tex)
	_mat.set_shader_parameter("masks", _load_masks())
	_mat.set_shader_parameter("tex_aspect", _tex_aspect)
	# Mirrored, so the Wall's dark face sits behind the menu and the open
	# sky, the outpost's lights and the sunset fill the rest of the screen.
	_mat.set_shader_parameter("mirror", true)
	_mat.set_shader_parameter("zoom", 1.1)
	_mat.set_shader_parameter("pan", Vector2(0.0, 0.026))
	_rect = ColorRect.new()
	_rect.name = "Painting"
	_rect.material = _mat
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_rect)
	_motes = _make_motes()
	add_child(_motes)
	get_viewport().size_changed.connect(_fit)
	_fit()


## The masks texture. If the editor has not imported it yet (a fresh pull run
## before the editor rescans), the shader would get Godot's plain white
## stand-in and wash the whole painting out, so read the PNG directly instead.
static func _load_masks() -> Texture2D:
	if ResourceLoader.exists(MASKS):
		var t: Texture2D = load(MASKS)
		if t != null:
			return t
	var img := Image.load_from_file(ProjectSettings.globalize_path(MASKS))
	if img == null or img.is_empty():
		push_warning("TitleBackdrop: %s missing; the painting shows without its effects" % MASKS)
		img = Image.create(4, 4, false, Image.FORMAT_RGBA8)   # all zero: no effects
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _process(delta: float) -> void:
	var vp := get_viewport()
	var r := vp.get_visible_rect()
	if r.size.x > 0.0:
		var m := (vp.get_mouse_position() / r.size - Vector2(0.5, 0.5)) * 2.0
		_look = _look.lerp(m.clampf(-1.0, 1.0), 1.0 - exp(-1.6 * delta))
	_mat.set_shader_parameter("look", _look)
	# The motes hang in the air between the viewer and the outpost.
	_motes.position = _motes.get_meta("base") - _look * r.size * 0.010


## Keeps the shader's cover fit and the motes in step with the window size.
func _fit() -> void:
	var size := get_viewport().get_visible_rect().size
	if size.y <= 0.0:
		return
	_mat.set_shader_parameter("rect_aspect", size.x / size.y)
	# Motes rise from the outpost's strip of roofs (about 66-72% down the painting).
	var base := Vector2(size.x * 0.5, size.y * 0.72)
	_motes.set_meta("base", base)
	_motes.position = base
	_motes.emission_rect_extents = Vector2(size.x * 0.42, size.y * 0.06)
	var s := size.y / 1080.0
	_motes.scale_amount_min = 0.25 * s
	_motes.scale_amount_max = 0.8 * s
	_motes.initial_velocity_min = 6.0 * s
	_motes.initial_velocity_max = 18.0 * s
	_motes.gravity = Vector2(4.0, -3.0) * s


func _make_motes() -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.name = "Motes"
	p.amount = 48
	p.lifetime = 11.0
	p.preprocess = 11.0
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.direction = Vector2(0.3, -1.0)
	p.spread = 35.0
	p.texture = _soft_dot()
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 0.8, 0.5, 0.0))
	ramp.set_color(1, Color(1.0, 0.5, 0.25, 0.0))
	ramp.add_point(0.2, Color(1.0, 0.78, 0.45, 0.9))
	ramp.add_point(0.75, Color(1.0, 0.55, 0.3, 0.55))
	p.color_ramp = ramp
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	p.material = mat
	return p


## A small round glow for the motes.
static func _soft_dot() -> Texture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.25, Color(1, 1, 1, 0.8))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(0.5, 0.0)
	t.width = 24
	t.height = 24
	return t
