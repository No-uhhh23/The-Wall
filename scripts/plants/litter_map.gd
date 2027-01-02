class_name LitterMap
extends RefCounted
## Where fallen leaves gather at the outpost: thick under trees, banked up
## against stones, bare elsewhere. One picture of the land from above that the
## ground shaders read (global `litter_map`, turf_paint.gdshaderinc). Its second channel is the soil and grit that
## gathers at the foot of a rock, where the turf wears thin (tp_foot).
##
## A PlantField with `litter` on adds its trees, TownProps.grow() the town's stones.
## OutpostBuilder starts it afresh with clear().

const RECT := Rect2(-274, -302, 548, 344)   # metres; same as TP_LITTER_RECT in the shader
const PER_M := 2.0
const TREE := 0.75       # how thick it lies in the middle
const STONE := 1.0

static var _img: Image
static var _tex: ImageTexture
static var _dabs := {}


static func clear() -> void:
	_img = Image.create_empty(int(RECT.size.x * PER_M), int(RECT.size.y * PER_M), false, Image.FORMAT_RGBA8)
	_img.fill(Color.BLACK)


## r: how far from the trunk its leaves come down.
static func tree(at: Vector3, r: float) -> void:
	_dab(at, r, TREE, Color(1, 0, 0))


static func stone(at: Vector3, r: float) -> void:
	_dab(at, r + 0.55, STONE, Color(1, 1, 0))


static func _dab(at: Vector3, r: float, strength: float, what: Color) -> void:
	if _img == null:
		clear()
	var px := maxi(2, roundi(r * PER_M))
	var key := [px, what]
	if not _dabs.has(key):
		var im := Image.create_empty(px * 2 + 1, px * 2 + 1, false, Image.FORMAT_RGBA8)
		for y in px * 2 + 1:
			for x in px * 2 + 1:
				var d := Vector2(x - px, y - px).length() / (px + 0.5)
				im.set_pixel(x, y, Color(what.r, what.g, 0, strength * (1.0 - smoothstep(0.35, 1.0, d))))
		_dabs[key] = im
	var dab: Image = _dabs[key]
	var p := (Vector2(at.x, at.z) - RECT.position) * PER_M
	_img.blend_rect(dab, Rect2i(Vector2i.ZERO, dab.get_size()), Vector2i(p.round()) - Vector2i(px, px))


## Shows what has been added so far.
static func commit() -> void:
	if _img == null:
		return
	var im: Image = _img.duplicate()
	im.convert(Image.FORMAT_RG8)
	if _tex == null:
		_tex = ImageTexture.create_from_image(im)
	else:
		_tex.update(im)
	RenderingServer.global_shader_parameter_set("litter_map", _tex)
