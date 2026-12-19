class_name NatureMats
extends RefCounted
## Textured materials for trees and rocks (photo-textured land, Dec 2026).
##
##   NatureMats.bark("oak" | "pine" | "dead")
##   NatureMats.leaves("broadleaf" | "needles" | "shrub")
##   NatureMats.rock()          # boulders, outcrops, spires; matches the cliffs
##
## Leaves and dead wood take their colour from the MultiMesh instance colour
## (or vertex colour). Rocks need BeyondTerrainTex.bake(gen) first to know
## the biomes; without it they use the Verdant Vale's rock.

const TREE_SHADER := preload("res://art/shaders/tree_pbr.gdshader")
const ROCK_SHADER := preload("res://art/shaders/rock_prop_pbr.gdshader")
const NATURE_ALB := "res://art/textures/nature/nature_albedo_height.webp"
const NATURE_NRM := "res://art/textures/nature/nature_normal_rough.webp"
const TERRAIN_ALB := "res://art/textures/terrain/terrain_albedo_height.webp"
const TERRAIN_NRM := "res://art/textures/terrain/terrain_normal_rough.webp"

static var _cache := {}


static func available() -> bool:
	return ResourceLoader.exists(NATURE_ALB) and ResourceLoader.exists(TERRAIN_ALB)


static func bark(kind: String = "oak") -> ShaderMaterial:
	var key := "bark_" + kind
	if _cache.has(key):
		return _cache[key]
	var m := _tree_mat()
	m.set_shader_parameter("part", 0)
	m.set_shader_parameter("layer", 1 if kind == "pine" else 0)
	m.set_shader_parameter("tile", 1.4 if kind == "pine" else 1.8)
	m.set_shader_parameter("bark_from_instance", kind == "dead")
	if kind == "dead":
		m.set_shader_parameter("bark_tint", Color(0.9, 0.88, 0.85))
	_cache[key] = m
	return m


static func leaves(kind: String = "broadleaf") -> ShaderMaterial:
	var key := "leaves_" + kind
	if _cache.has(key):
		return _cache[key]
	var m := _tree_mat()
	m.set_shader_parameter("part", 1)
	m.set_shader_parameter("layer", 3 if kind == "needles" else 2)
	match kind:
		"needles":
			m.set_shader_parameter("tile", 1.1)
			m.set_shader_parameter("leaf_brightness", 2.6)
			m.set_shader_parameter("sphere_normals", 0.3)
			m.set_shader_parameter("translucency", 0.3)
		"shrub":
			m.set_shader_parameter("tile", 0.9)
			m.set_shader_parameter("tip_height", 1.5)
			m.set_shader_parameter("canopy_center", Vector3(0, 0.4, 0))
			m.set_shader_parameter("wind_strength", 0.06)
		_:
			m.set_shader_parameter("tile", 1.6)
	_cache[key] = m
	return m


static func rock() -> ShaderMaterial:
	if _cache.has("rock"):
		var cached: ShaderMaterial = _cache["rock"]
		BeyondTerrainTex.apply_to(cached)   # picks up a biome map baked later
		return cached
	var m := ShaderMaterial.new()
	m.shader = ROCK_SHADER
	m.set_shader_parameter("albedo_height", load(TERRAIN_ALB))
	m.set_shader_parameter("normal_rough", load(TERRAIN_NRM))
	BeyondTerrainTex.apply_to(m)
	_cache["rock"] = m
	return m


static func _tree_mat() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = TREE_SHADER
	m.set_shader_parameter("albedo_height", load(NATURE_ALB))
	m.set_shader_parameter("normal_rough", load(NATURE_NRM))
	return m
