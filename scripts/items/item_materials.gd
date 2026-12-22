class_name ItemMaterials
extends RefCounted
## Cached toon materials for weapons and armour, all built on the shared
## art shaders (ArtStyle.toon / glow / outline), so gear sits in the same
## painted light as everything else.
##
## Keys are plain names ("steel", "oak", "leather_dark", "glow_shadow"...).
## Item models name their materials by these keys.

## Base colours stay in the calm middle range (style rule 3); metals get
## their life from specular and rim, not from bright albedo.
const METALS := {
	"steel": Color(0.66, 0.69, 0.74),
	"iron": Color(0.44, 0.45, 0.48),
	"rust": Color(0.5, 0.36, 0.27),
	"darksteel": Color(0.25, 0.25, 0.31),
	"bronze": Color(0.68, 0.47, 0.27),
	"gold": Color(0.85, 0.66, 0.3),
	"silver": Color(0.8, 0.82, 0.87),
	"wallsteel": Color(0.56, 0.62, 0.72),   # blued steel from the Wall forges
	"obsidian": Color(0.17, 0.14, 0.22),
	"wyrmbone": Color(0.82, 0.74, 0.6),
	"coral": Color(0.84, 0.5, 0.45),
	"ice": Color(0.72, 0.86, 0.95),
}

const ORGANICS := {
	"oak": Color(0.5, 0.35, 0.21),
	"ash": Color(0.72, 0.6, 0.44),
	"darkwood": Color(0.3, 0.2, 0.15),
	"yew": Color(0.62, 0.4, 0.24),
	"bark": Color(0.38, 0.28, 0.2),
	"bone": Color(0.85, 0.8, 0.68),
	"stone": Color(0.55, 0.52, 0.5),
	"leather": Color(0.45, 0.29, 0.18),
	"leather_dark": Color(0.26, 0.18, 0.14),
	"leather_red": Color(0.52, 0.18, 0.15),
	"cloth_crimson": Color(0.62, 0.1, 0.14),
	"cloth_midnight": Color(0.14, 0.14, 0.3),
	"cloth_ivory": Color(0.86, 0.82, 0.72),
	"cloth_green": Color(0.3, 0.42, 0.2),
	"cloth_teal": Color(0.2, 0.45, 0.48),
	"cloth_violet": Color(0.28, 0.18, 0.4),
	"cloth_brown": Color(0.42, 0.33, 0.24),
	"string": Color(0.85, 0.8, 0.68),
	"leaf": Color(0.36, 0.56, 0.2),
	"scale_red": Color(0.6, 0.16, 0.12),
	"scale_teal": Color(0.2, 0.52, 0.55),
	"chain": Color(0.5, 0.52, 0.56),
	"dark": Color(0.08, 0.06, 0.1),
}

## Glowing parts: gems, runes, magic cores (style rule 8: only magic glows).
const GLOWS := {
	"shadow": Color(0.62, 0.35, 1.0),
	"life": Color(0.6, 1.0, 0.35),
	"metal": Color(0.55, 0.85, 1.0),
	"water": Color(0.35, 0.9, 1.0),
	"dragon": Color(1.0, 0.5, 0.15),
	"frost": Color(0.7, 0.92, 1.0),
	"relic": Color(0.3, 0.95, 0.85),
	"holy": Color(1.0, 0.85, 0.45),
	"storm": Color(0.6, 0.75, 1.0),
	"blood": Color(1.0, 0.2, 0.25),
}

const METAL_OPTS := {"specular_strength": 1.5, "specular_glossiness": 90.0, "specular_softness": 0.03,
	"rim_color": Color(0.85, 0.9, 1.0), "rim_strength": 0.55, "band_softness": 0.05, "shadow_fill": 0.28,
	"paint_strength": 0.06}
const GLOSSY_OPTS := {"specular_strength": 0.9, "specular_glossiness": 60.0, "specular_softness": 0.08,
	"rim_strength": 0.35}
const MATTE_OPTS := {"specular_strength": 0.15, "specular_glossiness": 20.0, "rim_strength": 0.25,
	"paint_strength": 0.12}

static var _cache: Dictionary = {}
## Outlines on gear: on by default (hero props, style rule 5).
static var outlines := true


## A material by key. Unknown keys fall back to steel.
static func get_mat(key: String) -> Material:
	if _cache.has(key):
		return _cache[key]
	var m: ShaderMaterial
	if key.begins_with("sheet_"):
		# Two-sided cloth with a trim band at the hem: "sheet_<cloth>_<trim>".
		var rest := key.substr(6)
		var cloth_key := rest
		var trim_key := ""
		for k in ORGANICS.keys() + METALS.keys():
			if rest.begins_with(k + "_") and (rest.substr(k.length() + 1) in ORGANICS or rest.substr(k.length() + 1) in METALS):
				cloth_key = k
				trim_key = rest.substr(k.length() + 1)
		var cc: Color = ORGANICS.get(cloth_key, METALS.get(cloth_key, ORGANICS["cloth_crimson"]))
		var tc: Color = ORGANICS.get(trim_key, METALS.get(trim_key, ArtStyle.PALETTE.gold))
		m = ArtStyle.cloth(cc, tc, {"trim_width": 0.1, "flutter": 0.15})
		_cache[key] = m
		return m
	if key.begins_with("glow_"):
		var g: Color = GLOWS.get(key.substr(5), GLOWS["relic"])
		m = ArtStyle.glow(g, 3.2)
	elif key.begins_with("gleam_"):
		# Enchanted metal: a faint inner glow, for legendary blades.
		var g: Color = GLOWS.get(key.substr(6), GLOWS["holy"])
		m = ArtStyle.toon(g.darkened(0.25), METAL_OPTS.merged({"emission_color": g, "emission_energy": 0.9,
			"rim_color": g, "rim_strength": 1.0, "use_vertex_color": true}, true))
	elif METALS.has(key):
		var opts: Dictionary = METAL_OPTS.duplicate()
		opts["use_vertex_color"] = true
		if key in ["rust", "iron"]:
			opts["specular_strength"] = 0.7
			opts["specular_glossiness"] = 40.0
			opts["paint_strength"] = 0.2
		elif key in ["bronze", "gold", "coral"]:
			opts["rim_color"] = Color(1.0, 0.88, 0.62)
		elif key == "obsidian":
			opts["specular_strength"] = 1.8
			opts["specular_glossiness"] = 140.0
		elif key in ["wyrmbone"]:
			opts = GLOSSY_OPTS.duplicate()
			opts["use_vertex_color"] = true
		m = ArtStyle.toon(METALS[key], opts)
	elif ORGANICS.has(key):
		var opts: Dictionary = MATTE_OPTS.duplicate()
		opts["use_vertex_color"] = true
		if key.begins_with("scale_") or key == "chain":
			opts = GLOSSY_OPTS.duplicate()
			opts["use_vertex_color"] = true
		elif key == "leaf":
			opts["translucency"] = 0.7
			opts["translucency_color"] = Color(0.8, 1.0, 0.4)
		elif key == "dark":
			opts["rim_strength"] = 0.0
		m = ArtStyle.toon(ORGANICS[key], opts)
	else:
		return get_mat("steel")
	if outlines and not key.begins_with("glow_"):
		m.next_pass = ArtStyle.outline(1.3)
	_cache[key] = m
	return m


## A tinted variant of a base key, for armour sets with their own colours
## ("tint:#7a2030" or a Color passed in). Cached by colour.
static func tinted(base_key: String, color: Color) -> Material:
	var key := "%s@%s" % [base_key, color.to_html(false)]
	if _cache.has(key):
		return _cache[key]
	var src := get_mat(base_key) as ShaderMaterial
	var m := src.duplicate() as ShaderMaterial
	m.set_shader_parameter("base_color", color)
	_cache[key] = m
	return m


## Weapon surfaces on the gear shader (toon_gear): metals get a painted
## sky/horizon reflection, brushing and a honed edge; woods get grain; grips
## get a spiral wrap. axis is the weapon-space direction the grain runs
## (most weapons: +Y; crossbow stocks: +Z). Keys the gear shader has no
## treatment for (glows, strings, leaves, scales, cloth sheets) fall back to
## get_mat(). Armour keeps get_mat().
const GEAR_SHADER := preload("res://art/shaders/toon_gear.gdshader")
const WOODS := ["oak", "ash", "darkwood", "yew", "bark"]
## "plain:<key>" gives any of them as a flat painted colour.
const PLAIN := ["bone", "stone", "wyrmbone", "coral"]

static func weapon_mat(key: String, axis := Vector3.UP) -> Material:
	var ck := "gear:%s:%s" % [key, axis]
	if _cache.has(ck):
		return _cache[ck]
	var m := _gear(key)
	if m == null:
		return get_mat(key)
	m.set_shader_parameter("grain_axis", axis)
	if outlines:
		m.next_pass = ArtStyle.outline(1.3)
	_cache[ck] = m
	return m


static func _gear(key: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = GEAR_SHADER
	var opts := {}
	if key.begins_with("plain:"):
		# Any colour without grain or wrap: ribbons, petals, painted wood.
		var k := key.substr(6)
		opts = MATTE_OPTS.merged({"base_color": ORGANICS.get(k, METALS.get(k, Color.WHITE)), "surface_kind": 3, "paint_strength": 0.08}, true)
	elif key.begins_with("gleam_"):
		var g: Color = GLOWS.get(key.substr(6), GLOWS["holy"])
		opts = METAL_OPTS.merged({"base_color": g.darkened(0.25), "emission_color": g, "emission_energy": 0.9,
			"rim_color": g, "rim_strength": 1.0, "sky_color": g.lightened(0.5), "horizon_color": g.lightened(0.7),
			"ground_color": g.darkened(0.7), "reflect_strength": 0.9}, true)
	elif METALS.has(key) and not (key in PLAIN):
		opts = METAL_OPTS.merged({"base_color": METALS[key]}, true)
		match key:
			"rust":
				opts.merge({"specular_strength": 0.5, "specular_glossiness": 30.0, "paint_strength": 0.2,
					"reflect_strength": 0.25, "wear_strength": 0.9, "brush_strength": 0.3, "edge_glint": 0.2}, true)
			"iron":
				opts.merge({"specular_strength": 0.7, "specular_glossiness": 40.0, "paint_strength": 0.14,
					"reflect_strength": 0.45, "wear_strength": 0.35, "wear_color": Color(0.3, 0.27, 0.27)}, true)
			"steel":
				opts.merge({"reflect_strength": 0.8}, true)
			"silver":
				opts.merge({"reflect_strength": 0.95, "edge_glint": 0.8}, true)
			"wallsteel":
				opts.merge({"reflect_strength": 0.85, "pattern_strength": 0.7,
					"sky_color": Color(0.78, 0.88, 1.0)}, true)
			"darksteel":
				opts.merge({"reflect_strength": 0.7, "pattern_strength": 0.9,
					"sky_color": Color(0.7, 0.72, 0.86), "ground_color": Color(0.12, 0.1, 0.16)}, true)
			"obsidian":
				opts.merge({"specular_strength": 1.8, "specular_glossiness": 140.0, "reflect_strength": 1.0,
					"sky_color": Color(0.62, 0.55, 0.85), "horizon_color": Color(0.95, 0.85, 1.0),
					"ground_color": Color(0.05, 0.03, 0.08), "brush_strength": 0.05}, true)
			"bronze", "gold":
				opts.merge({"rim_color": Color(1.0, 0.88, 0.62), "reflect_strength": 0.75,
					"sky_color": Color(1.0, 0.95, 0.82), "horizon_color": Color(1.0, 0.92, 0.7),
					"ground_color": Color(0.36, 0.22, 0.12)}, true)
			"ice":
				opts.merge({"reflect_strength": 0.9, "brush_strength": 0.0, "emission_color": GLOWS["frost"],
					"emission_energy": 0.15, "rim_color": GLOWS["frost"], "rim_strength": 0.8}, true)
	elif key in WOODS:
		opts = MATTE_OPTS.merged({"base_color": ORGANICS[key], "surface_kind": 1, "paint_strength": 0.08,
			"grain_strength": 0.45 if key != "bark" else 0.7}, true)
	elif key.begins_with("leather") or key.begins_with("cloth_"):
		opts = MATTE_OPTS.merged({"base_color": ORGANICS[key], "surface_kind": 2, "paint_strength": 0.06,
			"wrap_turns_per_m": 60.0 if key.begins_with("leather") else 85.0,
			"wrap_seam": 0.55 if key.begins_with("leather") else 0.4}, true)
		if key.begins_with("cloth_"):
			opts["specular_strength"] = 0.3
	elif key.begins_with("scale_"):
		opts = GLOSSY_OPTS.merged({"base_color": ORGANICS[key], "surface_kind": 3, "orn_kind": 3, "orn_scale": 85.0,
			"orn_wrap": true, "orn_dark": 0.35}, true)
	elif key in PLAIN:
		var col: Color = ORGANICS.get(key, METALS.get(key, Color.WHITE))
		opts = GLOSSY_OPTS.merged({"base_color": col, "surface_kind": 3}, true)
		if key == "stone":
			opts = MATTE_OPTS.merged({"base_color": col, "surface_kind": 3}, true)
	else:
		return null
	opts["use_vertex_color"] = true
	for k in opts:
		m.set_shader_parameter(k, opts[k])
	return m


static func is_known(key: String) -> bool:
	return METALS.has(key) or ORGANICS.has(key) or key.begins_with("glow_") or key.begins_with("gleam_") or key.begins_with("sheet_")
