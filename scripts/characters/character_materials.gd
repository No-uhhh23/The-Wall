class_name CharacterMaterials
extends RefCounted
## Loads and caches the per-class materials. Body materials are shared by
## every character of that class; cloak materials are duplicated per
## character because each cloak streams back at its own speed.

const DIR := "res://scenes/characters/materials/"

const BODY_SHADERS := {
	"shadow": "shadow_body.gdshader",
	"life": "life_body.gdshader",
	"metal": "metal_body.gdshader",
	"water": "water_body.gdshader",
	"dragon": "dragon_body.gdshader",
	"apothecary": "apothecary_body.gdshader",
}

const CLOAK_SHADERS := {
	"shadow": "shadow_cloak.gdshader",
	"life": "life_cloak.gdshader",
	"metal": "metal_cloak.gdshader",
	"water": "water_cloak.gdshader",
	"dragon": "dragon_cloak.gdshader",
	"apothecary": "apothecary_cloak.gdshader",
	"vesper": "vesper_cloak.gdshader",
}

## Eye colour and glow strength per class.
const EYES := {
	"shadow": [Color(0.82, 0.62, 1.0), 4.0],
	"life": [Color(0.85, 1.0, 0.45), 2.5],
	"metal": [Color(0.45, 0.8, 1.0), 4.0],
	"water": [Color(0.85, 0.98, 1.0), 2.0],
	"dragon": [Color(1.0, 0.62, 0.12), 4.5],
	"apothecary": [Color(0.25, 0.45, 0.62), 0.35],
}

## Settings for the shared toon lighting (res://art/shaders/include/
## toon_lighting.gdshaderinc) per class, so the classes sit in the same
## painted world as everything else.
const BODY_TOON := {
	"shadow": {"specular_strength": 1.2, "specular_glossiness": 120.0, "rim_strength": 0.0, "shadow_fill": 0.3},
	"life": {"translucency": 0.8, "translucency_color": Color(0.8, 1.0, 0.4), "rim_strength": 0.35},
	"metal": {"specular_strength": 1.6, "specular_glossiness": 96.0, "specular_softness": 0.02,
		"rim_color": Color(0.85, 0.92, 1.0), "rim_strength": 0.6, "band_softness": 0.04},
	"water": {"specular_strength": 1.4, "specular_glossiness": 140.0, "translucency": 0.6,
		"translucency_color": Color(0.4, 0.9, 1.0), "rim_strength": 0.5, "rim_sun_bias": 0.3},
	"dragon": {"specular_strength": 0.9, "specular_glossiness": 64.0, "rim_color": Color(1.0, 0.6, 0.3),
		"rim_strength": 0.5, "translucency": 0.2, "translucency_color": Color(1.0, 0.4, 0.1)},
	"apothecary": {"rim_strength": 0.15, "band_offset": 0.22, "band_softness": 0.12, "band_jitter": 0.0,
		"half_tone": 0.62, "shadow_tint": Color(0.96, 0.72, 0.66), "shadow_fill": 0.55},
}

const CLOAK_TOON := {
	"shadow": {"rim_strength": 0.0, "specular_strength": 0.0},
	"life": {"translucency": 0.9, "translucency_color": Color(0.85, 1.0, 0.45), "rim_strength": 0.3},
	"metal": {"specular_strength": 1.4, "specular_glossiness": 80.0, "rim_strength": 0.5},
	"water": {"translucency": 0.6, "translucency_color": Color(0.4, 0.9, 1.0), "specular_strength": 1.2,
		"specular_glossiness": 120.0},
	"dragon": {"translucency": 1.2, "translucency_color": Color(1.0, 0.45, 0.12), "rim_strength": 0.4,
		"rim_color": Color(1.0, 0.6, 0.3)},
	"apothecary": {"rim_strength": 0.2, "specular_strength": 0.2},
	"vesper": {"rim_strength": 0.25, "specular_strength": 0.0},
}

## Ink outline colour per class (from res://art/shaders/outline.gdshader).
## The Voidborn uses its own glowing outline instead.
const OUTLINE := {
	"life": Color(0.06, 0.1, 0.04),
	"metal": Color(0.1, 0.07, 0.12),
	"water": Color(0.04, 0.12, 0.2),
	"dragon": Color(0.12, 0.03, 0.03),
	"apothecary": Color(0.36, 0.17, 0.12),
}
const ART_OUTLINE := "res://art/shaders/outline.gdshader"

static var _cache: Dictionary = {}


static func body(class_id: String) -> Material:
	var key := "body_" + class_id
	if not _cache.has(key):
		var mat := _shader_mat(BODY_SHADERS.get(class_id, BODY_SHADERS["shadow"]))
		_apply(mat, BODY_TOON.get(class_id, {}))
		if class_id == "shadow":
			mat.next_pass = _shader_mat("shadow_outline.gdshader")
		elif ArtStyle.INK_LINES:
			var outline := ShaderMaterial.new()
			outline.shader = load(ART_OUTLINE)
			outline.set_shader_parameter("outline_color", OUTLINE.get(class_id, Color(0.1, 0.07, 0.12)))
			outline.set_shader_parameter("outline_width_px", 1.6)
			mat.next_pass = outline
		_cache[key] = mat
	return _cache[key]


## Skin for the "garb" hands of a class that goes bare-handed (the body mesh has none).
static func bare_hands(class_id: String) -> Material:
	var key := "hands_" + class_id
	if not _cache.has(key):
		var mat := body(class_id).duplicate() as ShaderMaterial
		mat.set_shader_parameter("creases", 0.0)
		_cache[key] = mat
	return _cache[key]


## The skin of a head whose features are painted (CharacterLook.OWN_HEADS).
static func face(class_id: String) -> Material:
	var key := "face_" + class_id
	if not _cache.has(key):
		var mat := _shader_mat("%s_face.gdshader" % class_id)
		_apply(mat, BODY_TOON.get(class_id, {}))
		if ArtStyle.INK_LINES:
			var line := _shader_mat("%s_face_outline.gdshader" % class_id)
			line.set_shader_parameter("outline_color", OUTLINE[class_id])
			mat.next_pass = line
		_cache[key] = mat
	return _cache[key]


## A fresh cloak material (not shared). Pass overrides for uniforms.
static func cloak(class_id: String, params := {}) -> ShaderMaterial:
	var key := "cloak_" + class_id
	if not _cache.has(key):
		var base := _shader_mat(CLOAK_SHADERS.get(class_id, CLOAK_SHADERS["shadow"]))
		_apply(base, CLOAK_TOON.get(class_id, {}))
		_cache[key] = base
	var mat: ShaderMaterial = _cache[key].duplicate()
	_apply(mat, params)
	return mat


static func _apply(mat: ShaderMaterial, params: Dictionary) -> void:
	for k in params:
		mat.set_shader_parameter(k, params[k])


## The one material all clothes, armour and hair share (finery.gdshader).
static func finery() -> Material:
	if not _cache.has("finery"):
		var mat := _shader_mat("finery.gdshader")
		var layers: Array[Image] = []
		layers.assign(load("res://models/people/patterns.res").get_meta("layers"))
		var tex := Texture2DArray.new()
		tex.create_from_images(layers)
		mat.set_shader_parameter("patterns", tex)
		var stuff: Array[Image] = []
		stuff.assign(load("res://models/people/fabrics.res").get_meta("layers"))
		var weave := Texture2DArray.new()
		weave.create_from_images(stuff)
		mat.set_shader_parameter("fabrics", weave)
		if ArtStyle.INK_LINES:
			mat.next_pass = _shader_mat("finery_outline.gdshader")
		_cache["finery"] = mat
	return _cache["finery"]


## The same clothes without weave or wear: Lily's dress is painted, and stays as Noah drew it.
static func finery_plain() -> Material:
	if not _cache.has("finery_plain"):
		var mat: ShaderMaterial = finery().duplicate()
		mat.set_shader_parameter("made", 0.0)
		_cache["finery_plain"] = mat
	return _cache["finery_plain"]


## The same clothes, everything in them washed towards `wash`.
static func finery_washed(id: String, wash: Color) -> Material:
	var key := "finery_" + id
	if not _cache.has(key):
		var mat: ShaderMaterial = finery().duplicate()
		mat.set_shader_parameter("wash", wash)
		_cache[key] = mat
	return _cache[key]


## The same clothes with everything that isn't dyed wool in one second colour (shawl, apron).
static func finery_second(c: Color) -> Material:
	var key := "finery_2_" + c.to_html()
	if not _cache.has(key):
		var mat: ShaderMaterial = finery().duplicate()
		mat.set_shader_parameter("second", c)
		_cache[key] = mat
	return _cache[key]


static func eyes(class_id: String) -> Material:
	var key := "eyes_" + class_id
	if not _cache.has(key):
		var e: Array = EYES.get(class_id, EYES["shadow"])
		_cache[key] = glow(e[0], e[1])
	return _cache[key]


static func glow(color: Color, energy := 3.0) -> ShaderMaterial:
	var mat := _shader_mat("glow.gdshader")
	mat.set_shader_parameter("color", color)
	mat.set_shader_parameter("energy", energy)
	return mat


static func leaf(color: Color, tip: Color) -> Material:
	var key := "leaf_%s_%s" % [color.to_html(), tip.to_html()]
	if not _cache.has(key):
		var mat := _shader_mat("life_leaf.gdshader")
		mat.set_shader_parameter("color", color)
		mat.set_shader_parameter("tip", tip)
		mat.set_shader_parameter("translucency", 0.9)
		_cache[key] = mat
	return _cache[key]


## Plain toon surface (horns, petals, crests) using the shared art style.
static func toon(key: String, albedo: Color, opts := {}) -> Material:
	if not _cache.has(key):
		_cache[key] = ArtStyle.toon(albedo, opts)
	return _cache[key]


## Small glowing material for particles (embers, drips, petals). Cached.
static func particle(key: String, color: Color, energy := 2.0) -> Material:
	var k := "particle_" + key
	if not _cache.has(k):
		var mat := glow(color, energy)
		mat.set_shader_parameter("pulse_speed", 0.0)
		_cache[k] = mat
	return _cache[k]


static func _shader_mat(file: String) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load(DIR + file)
	return mat
