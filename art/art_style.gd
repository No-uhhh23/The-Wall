class_name ArtStyle
extends RefCounted
## The Wall: one place to get the game's look from code.
## Read res://art/STYLE_GUIDE.md first. Typical use:
##   mesh.material_override = ArtStyle.toon(ArtStyle.PALETTE.stone)
##   ArtStyle.toonify_tree(self)          # convert a scene's StandardMaterial3Ds
##   world_env.environment = ArtStyle.environment("beyond_day")
##   ArtStyle.add_post(camera)            # painterly finishing pass
##   ArtStyle.spawn_slash(self, xform)    # Expedition 33 style swing trail

const SHADER_TOON := preload("res://art/shaders/toon_soft.gdshader")
const SHADER_CLOTH := preload("res://art/shaders/toon_cloth.gdshader")
const SHADER_TERRAIN := preload("res://art/shaders/toon_terrain.gdshader")
const SHADER_FOLIAGE := preload("res://art/shaders/toon_foliage.gdshader")
const SHADER_WATER := preload("res://art/shaders/toon_water.gdshader")
const SHADER_OUTLINE := preload("res://art/shaders/outline.gdshader")
const SHADER_SLASH := preload("res://art/shaders/fx_slash.gdshader")
const POST_SCENE := "res://art/post/painterly_post.tscn"

## Named environments in res://art/lighting/.
const ENVIRONMENTS := {
	"outpost_day": "res://art/lighting/env_outpost_day.tres",
	"beyond_day": "res://art/lighting/env_beyond_day.tres",
	"golden_hour": "res://art/lighting/env_golden_hour.tres",
	"combat": "res://art/lighting/env_combat.tres",
}

## The game's palette. Base colours are slightly desaturated and warm;
## saturation comes from light, rim and accents, not from albedo.
const PALETTE := {
	# Land
	"grass": Color(0.46, 0.56, 0.27),
	"grass_light": Color(0.70, 0.74, 0.34),
	"moss": Color(0.33, 0.45, 0.22),
	"dirt": Color(0.52, 0.42, 0.30),
	"sand": Color(0.82, 0.73, 0.55),
	"stone": Color(0.58, 0.54, 0.48),
	"rock": Color(0.47, 0.42, 0.37),
	"rock_dark": Color(0.32, 0.29, 0.28),
	"cliff_warm": Color(0.60, 0.46, 0.34),
	"snow": Color(0.92, 0.95, 1.0),
	"ice": Color(0.70, 0.86, 0.95),
	"water_shallow": Color(0.30, 0.68, 0.70),
	"water_deep": Color(0.05, 0.20, 0.34),
	# Outpost
	"wood": Color(0.52, 0.36, 0.22),
	"wood_dark": Color(0.33, 0.22, 0.15),
	"plaster": Color(0.86, 0.80, 0.68),
	"roof_red": Color(0.66, 0.22, 0.17),
	"roof_blue": Color(0.22, 0.40, 0.58),
	"roof_plum": Color(0.46, 0.25, 0.46),
	"roof_ochre": Color(0.78, 0.60, 0.26),
	"canvas": Color(0.88, 0.82, 0.70),
	"iron": Color(0.36, 0.37, 0.40),
	# Belle Époque accents (E33): use sparingly, they are the jewellery.
	"crimson": Color(0.62, 0.08, 0.12),
	"gold": Color(0.85, 0.66, 0.30),
	"ivory": Color(0.95, 0.91, 0.82),
	"midnight": Color(0.08, 0.10, 0.22),
	"ink": Color(0.10, 0.07, 0.12),
	# Magic
	"portal_violet": Color(0.55, 0.38, 1.0),
	"relic_teal": Color(0.30, 0.95, 0.85),
	"ember": Color(1.0, 0.55, 0.20),
}

static var _std_cache: Dictionary = {}


## A soft toon material. opts may set any toon_soft.gdshader uniform,
## e.g. {"specular_strength": 0.6, "rim_strength": 0.5, "outline": true}.
static func toon(color: Color, opts: Dictionary = {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER_TOON
	m.set_shader_parameter("base_color", color)
	_apply_opts(m, opts)
	return m


## Two-sided cloth (cloaks, banners, awnings). Trim goes along UV.y near 1.
static func cloth(color: Color, trim: Color = PALETTE.gold, opts: Dictionary = {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER_CLOTH
	m.set_shader_parameter("base_color", color)
	m.set_shader_parameter("inner_color", color.darkened(0.45))
	m.set_shader_parameter("trim_color", trim)
	_apply_opts(m, opts)
	return m


## The same two for monsters: their darkest paint stays charcoal, never flat black.
static func creature(color: Color, opts: Dictionary = {}) -> ShaderMaterial:
	return toon(color, opts.merged({"darkest": 0.12, "shadow_fill": 0.5}))


static func creature_cloth(color: Color, trim: Color = PALETTE.gold, opts: Dictionary = {}) -> ShaderMaterial:
	return cloth(color, trim, opts.merged({"darkest": 0.2, "shadow_fill": 0.5}))


static func terrain(opts: Dictionary = {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER_TERRAIN
	_apply_opts(m, opts)
	return m


static func foliage(color: Color = PALETTE.moss, tip: Color = PALETTE.grass_light, opts: Dictionary = {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER_FOLIAGE
	m.set_shader_parameter("base_color", color)
	m.set_shader_parameter("tip_color", tip)
	_apply_opts(m, opts)
	return m


static func water(opts: Dictionary = {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER_WATER
	_apply_opts(m, opts)
	return m


## Glowing magical material (portals, relics, runes). Unlit core + toon rim.
static func glow(color: Color, energy: float = 3.0) -> ShaderMaterial:
	return toon(color.darkened(0.6), {"emission_color": color, "emission_energy": energy, "rim_color": color, "rim_strength": 1.2, "rim_sun_bias": 0.0})


## Dark ink lines round people, creatures and things. Off since Dec 30: Noah chose the look without them.
## (The lines on buildings came from the finishing pass and are gone from it. The Voidborn's glowing rim is not ink.)
const INK_LINES := false


## Null while INK_LINES is off, so `m.next_pass = ArtStyle.outline()` draws nothing more.
static func outline(width_px: float = 1.6, color: Color = PALETTE.ink) -> ShaderMaterial:
	if not INK_LINES:
		return null
	var m := ShaderMaterial.new()
	m.shader = SHADER_OUTLINE
	m.set_shader_parameter("outline_width_px", width_px)
	m.set_shader_parameter("outline_color", color)
	return m


static func environment(name: String) -> Environment:
	return load(ENVIRONMENTS.get(name, ENVIRONMENTS.outpost_day)) as Environment


## Adds the painterly finishing pass as a child of the camera.
static func add_post(camera: Camera3D) -> Node3D:
	if camera.has_node("PainterlyPost"):
		return camera.get_node("PainterlyPost")
	var post: Node3D = load(POST_SCENE).instantiate()
	post.name = "PainterlyPost"
	camera.add_child(post)
	return post


## Converts every StandardMaterial3D under root (surface overrides and
## material_override) into a matching toon material. Same source material
## -> same toon material, so batching is kept. Emissive materials become glow.
## Safe to call from any scene's _ready(); leaves ShaderMaterials alone.
static func toonify_tree(root: Node, opts: Dictionary = {}) -> void:
	for node in root.find_children("*", "GeometryInstance3D", true, false):
		var gi := node as GeometryInstance3D
		if gi.material_override is StandardMaterial3D:
			gi.material_override = from_standard(gi.material_override, opts)
		var mi := gi as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var src: Material = mi.get_surface_override_material(i)
			if src == null:
				src = mi.mesh.surface_get_material(i)
			if src is StandardMaterial3D:
				mi.set_surface_override_material(i, from_standard(src, opts))


static func from_standard(src: StandardMaterial3D, opts: Dictionary = {}) -> ShaderMaterial:
	if _std_cache.has(src):
		return _std_cache[src]
	var m: ShaderMaterial
	if src.emission_enabled:
		m = glow(src.emission, src.emission_energy_multiplier)
	elif src.cull_mode == BaseMaterial3D.CULL_DISABLED:
		m = cloth(src.albedo_color, PALETTE.gold, {"trim_width": 0.0})
	else:
		var o := {
			"albedo_texture": src.albedo_texture,
			"use_vertex_color": src.vertex_color_use_as_albedo,
			"metallic": src.metallic,
			"roughness": src.roughness,
		}
		if src.metallic > 0.5:
			o.merge({"specular_strength": 0.8, "reflectivity": 0.5, "specular_glossiness": 64.0})
		o.merge(opts, true)
		m = toon(src.albedo_color, o)
	_std_cache[src] = m
	return m


## Builds a curved ribbon (UV.x along the swing) for a slash trail.
static func make_slash_arc(radius: float = 1.4, arc_degrees: float = 150.0, width: float = 0.55, segments: int = 32) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var a0 := deg_to_rad(-arc_degrees * 0.5)
	var a1 := deg_to_rad(arc_degrees * 0.5)
	for i in segments:
		var u0 := float(i) / segments
		var u1 := float(i + 1) / segments
		var p := []
		for u in [u0, u1]:
			var a: float = lerp(a0, a1, u)
			var dir := Vector3(sin(a), 0.0, -cos(a))
			p.append([u, dir * (radius - width * 0.5), dir * (radius + width * 0.5)])
		for tri in [[p[0][1], 0, p[0][0]], [p[0][2], 1, p[0][0]], [p[1][2], 1, p[1][0]],
				[p[0][1], 0, p[0][0]], [p[1][2], 1, p[1][0]], [p[1][1], 0, p[1][0]]]:
			st.set_uv(Vector2(tri[2], tri[1]))
			st.set_normal(Vector3.UP)
			st.add_vertex(tri[0])
	return st.commit()


## Plays a slash at `xform` (relative to parent). Snappy in, slower fade:
## the E33 "strike, hold, release" rhythm. Returns the node (frees itself).
static func spawn_slash(parent: Node3D, xform: Transform3D, ink: Color = PALETTE.crimson, duration: float = 0.32) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = make_slash_arc()
	mi.transform = xform
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ShaderMaterial.new()
	m.shader = SHADER_SLASH
	m.set_shader_parameter("ink_color", ink)
	m.set_shader_parameter("progress", 0.0)
	mi.material_override = m
	parent.add_child(mi)
	var tw := mi.create_tween()
	tw.tween_method(func(v: float) -> void: m.set_shader_parameter("progress", v), 0.0, 1.0, duration * 0.35).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(v: float) -> void: m.set_shader_parameter("progress", v), 1.0, 1.5, duration * 0.65).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.parallel().tween_method(func(v: float) -> void: m.set_shader_parameter("fade", v), 1.0, 0.0, duration * 0.65)
	tw.tween_callback(mi.queue_free)
	return mi


static func _apply_opts(m: ShaderMaterial, opts: Dictionary) -> void:
	for k in opts:
		if k == "outline":
			if opts[k]:
				m.next_pass = outline()
			continue
		m.set_shader_parameter(k, opts[k])
