class_name BeyondMats
extends RefCounted
## Materials for the castles, ruins and sites of the land beyond.
##
## Builders draw with TownMesh (UVs in metres, one surface per material key)
## and commit through BeyondMats.commit(), which resolves keys here first and
## then falls back to the town's TownMats, so every town key (stone, slate,
## shingle_red, cloth_red, leaf, fire, ...) also works out here.

const FarLater := preload("res://scripts/beyond/far_later.gd")
const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const CrystalCluster := preload("res://scripts/beyond/crystal_cluster.gd")
const SURFACE := preload("res://scenes/outpost/materials/town_surface.gdshader")

enum P { PLAIN, MASONRY, PLANKS, SHINGLES, COBBLES, THATCH, PLASTER, BRICK, FLAGSTONE, SLATE, RINGS }

## key -> [pattern, base colour, gap colour, tile size (m), extra opts]
const SURFACES := {
	"stone_sand": [P.MASONRY, Color(0.74, 0.62, 0.48), Color(0.48, 0.34, 0.24), Vector2(0.9, 0.45), {"alt_color": Color(0.77, 0.55, 0.41), "alt_amount": 0.35, "grime": 0.2}],
	"stone_frost": [P.MASONRY, Color(0.62, 0.625, 0.63), Color(0.34, 0.35, 0.37), Vector2(0.8, 0.42), {"alt_color": Color(0.80, 0.82, 0.83), "alt_amount": 0.4}],
	"stone_gale": [P.MASONRY, Color(0.575, 0.55, 0.495), Color(0.35, 0.34, 0.315), Vector2(1.2, 0.62), {"alt_color": Color(0.42, 0.45, 0.47), "alt_amount": 0.4, "lichen_amount": 0.45, "scour": 1.0}],
	"stone_storm": [P.MASONRY, Color(0.31, 0.345, 0.38), Color(0.24, 0.26, 0.29), Vector2(1.0, 0.45), {"alt_color": Color(0.50, 0.53, 0.54), "alt_amount": 0.35, "lichen_amount": 0.4, "scour": 0.7}],
	"stone_gale_big": [P.MASONRY, Color(0.545, 0.53, 0.485), Color(0.34, 0.335, 0.315), Vector2(1.75, 0.92), {"alt_color": Color(0.42, 0.45, 0.47), "alt_amount": 0.55, "lichen_amount": 0.55, "scour": 1.0}],
	"stone_gale_small": [P.MASONRY, Color(0.585, 0.555, 0.49), Color(0.35, 0.34, 0.315), Vector2(0.78, 0.40), {"alt_color": Color(0.46, 0.44, 0.40), "alt_amount": 0.5, "lichen_amount": 0.35, "scour": 1.0}],
	"metal_gale": [P.PLAIN, Color(0.28, 0.355, 0.315), Color(0, 0, 0), Vector2.ONE, {"metallic": 0.35, "roughness": 0.6, "reflectivity": 0.15, "grime": 0.0, "paint_strength": 0.42, "paint_scale": 1.4}],
	"stone_black": [P.MASONRY, Color(0.26, 0.245, 0.235), Color(0.12, 0.1, 0.1), Vector2(0.9, 0.5), {"alt_color": Color(0.38, 0.29, 0.24), "alt_amount": 0.3, "grime": 0.25}],
	"floor_slate": [P.MASONRY, Color(0.17, 0.185, 0.205), Color(0.11, 0.12, 0.13), Vector2(1.9, 1.2), {"alt_color": Color(0.21, 0.235, 0.255), "alt_amount": 0.5, "grime": 0.1, "lichen_amount": 0.12}],
	"floor_gale": [P.MASONRY, Color(0.325, 0.33, 0.325), Color(0.19, 0.195, 0.19), Vector2(1.5, 1.0), {"alt_color": Color(0.235, 0.26, 0.285), "alt_amount": 0.5, "grime": 0.2, "lichen_amount": 0.25}],
	"stone_lilac": [P.MASONRY, Color(0.65, 0.625, 0.625), Color(0.36, 0.34, 0.36), Vector2(0.7, 0.4), {"alt_color": Color(0.62, 0.67, 0.66), "alt_amount": 0.35}],
	"stone_rime": [P.MASONRY, Color(0.38, 0.42, 0.48), Color(0.20, 0.22, 0.27), Vector2(0.8, 0.42), {"alt_color": Color(0.52, 0.57, 0.63), "alt_amount": 0.4}],      # Frostfang: dark enough to stand out of the snow
	"stone_mere": [P.MASONRY, Color(0.37, 0.39, 0.33), Color(0.21, 0.22, 0.18), Vector2(0.8, 0.45), {"alt_color": Color(0.30, 0.41, 0.22), "alt_amount": 0.7, "grime": 0.25}],      # Hollowmere: stands before white mountains
	"stone_moss": [P.MASONRY, Color(0.5, 0.52, 0.46), Color(0.28, 0.29, 0.25), Vector2(0.8, 0.45), {"alt_color": Color(0.36, 0.5, 0.26), "alt_amount": 0.7, "grime": 0.25}],
	"stone_mire": [P.MASONRY, Color(0.46, 0.48, 0.4), Color(0.24, 0.26, 0.2), Vector2(1.0, 0.55), {"alt_color": Color(0.36, 0.42, 0.29), "alt_amount": 0.6, "grime": 0.45}],
	"rubble": [P.COBBLES, Color(0.55, 0.52, 0.47), Color(0.3, 0.28, 0.26), Vector2(0.7, 0.7), {"grime": 0.0}],
	"sand_floor": [P.MASONRY, Color(0.70, 0.60, 0.47), Color(0.47, 0.38, 0.29), Vector2(1.5, 0.95), {"alt_color": Color(0.76, 0.66, 0.50), "alt_amount": 0.5, "grime": 0.15}],
	"floor_black": [P.MASONRY, Color(0.28, 0.265, 0.25), Color(0.14, 0.13, 0.12), Vector2(1.7, 1.05), {"alt_color": Color(0.35, 0.32, 0.29), "alt_amount": 0.5, "grime": 0.2}],
	"floor_frost": [P.MASONRY, Color(0.63, 0.645, 0.65), Color(0.46, 0.48, 0.50), Vector2(1.3, 0.8), {"alt_color": Color(0.74, 0.76, 0.77), "alt_amount": 0.45, "grime": 0.1}],
	"floor_lilac": [P.MASONRY, Color(0.64, 0.62, 0.61), Color(0.40, 0.39, 0.38), Vector2(1.35, 0.9), {"alt_color": Color(0.58, 0.61, 0.58), "alt_amount": 0.5, "grime": 0.15}],
	"floor_vale": [P.MASONRY, Color(0.60, 0.545, 0.455), Color(0.34, 0.32, 0.22), Vector2(1.4, 0.85), {"alt_color": Color(0.53, 0.52, 0.44), "alt_amount": 0.5, "grime": 0.25}],
	"floor_moss": [P.MASONRY, Color(0.47, 0.475, 0.415), Color(0.25, 0.28, 0.18), Vector2(1.2, 1.0), {"alt_color": Color(0.40, 0.45, 0.31), "alt_amount": 0.6, "grime": 0.35}],
	"roof_rust": [P.SHINGLES, Color(0.45, 0.22, 0.16), Color(0.16, 0.08, 0.06), Vector2(0.36, 0.24), {"alt_color": Color(0.3, 0.28, 0.26), "alt_amount": 0.4}],
	"roof_ice": [P.SLATE, Color(0.47, 0.54, 0.60), Color(0.22, 0.28, 0.36), Vector2(0.4, 0.28), {"alt_color": Color(0.9, 0.94, 1.0), "alt_amount": 0.55}],
	"roof_dome": [P.SHINGLES, Color(0.34, 0.48, 0.45), Color(0.14, 0.21, 0.2), Vector2(0.3, 0.2), {"alt_color": Color(0.62, 0.54, 0.36), "alt_amount": 0.2}],
	"rock_lilac": [P.PLAIN, Color(0.57, 0.555, 0.57), Color(0, 0, 0), Vector2.ONE, {"grime": 0.1, "paint_strength": 0.3, "paint_scale": 0.3}],
	"sandstone_smooth": [P.PLAIN, Color(0.70, 0.51, 0.37), Color(0, 0, 0), Vector2.ONE, {"grime": 0.25, "paint_strength": 0.3, "paint_scale": 0.15}],
	"sand_plain": [P.PLAIN, Color(0.77, 0.64, 0.47), Color(0, 0, 0), Vector2.ONE, {"grime": 0.0, "paint_strength": 0.15}],
	"dune_red": [P.PLAIN, Color(0.63, 0.285, 0.14), Color(0, 0, 0), Vector2.ONE, {"grime": 0.0, "paint_strength": 0.18}],
	"ash_drift": [P.PLAIN, Color(0.125, 0.128, 0.142), Color(0, 0, 0), Vector2.ONE, {"grime": 0.25, "paint_strength": 0.6, "paint_scale": 0.5}],
	"boards_tarred": [P.PLANKS, Color(0.21, 0.195, 0.19), Color(0.07, 0.065, 0.065), Vector2(2.6, 0.22), {"alt_color": Color(0.30, 0.27, 0.25), "alt_amount": 0.35}],
	"painted_rock": [P.PLAIN, Color(0.17, 0.165, 0.185), Color(0, 0, 0), Vector2.ONE, {"grime": 0.3, "paint_strength": 0.8, "paint_scale": 0.35}],
	"rock_frost": [P.PLAIN, Color(0.56, 0.6, 0.68), Color(0, 0, 0), Vector2.ONE, {"grime": 0.0, "paint_strength": 0.3, "paint_scale": 0.12}],
	"bone": [P.PLAIN, Color(0.86, 0.82, 0.7), Color(0, 0, 0), Vector2.ONE, {"grime": 0.15}],
	"sandstone_red": [P.MASONRY, Color(0.66, 0.445, 0.33), Color(0.44, 0.28, 0.2), Vector2(2.4, 0.9), {"alt_color": Color(0.82, 0.58, 0.38), "alt_amount": 0.4, "gap_width": 0.03, "bump_strength": 0.6}],
	"basalt": [P.PLAIN, Color(0.3, 0.3, 0.33), Color(0.14, 0.14, 0.16), Vector2(1.4, 1.2), {"grime": 0.0}],
	"ice_block": [P.PLAIN, Color(0.72, 0.86, 0.95), Color(0, 0, 0), Vector2.ONE, {"specular_strength": 1.0, "reflectivity": 0.35, "roughness": 0.25, "grime": 0.0}],
	"snow_cap": [P.PLAIN, Color(0.92, 0.95, 1.0), Color(0, 0, 0), Vector2.ONE, {"grime": 0.0}],
	"obsidian": [P.PLAIN, Color(0.12, 0.1, 0.13), Color(0, 0, 0), Vector2.ONE, {"specular_strength": 1.0, "reflectivity": 0.4, "roughness": 0.2, "grime": 0.0}],
	# the drowned ships of the Wreckers' Shore
	"wreck_wood": [P.PLANKS, Color(0.27, 0.24, 0.205), Color(0.07, 0.06, 0.055), Vector2(3.4, 0.5), {"gap_width": 0.0, "alt_color": Color(0.35, 0.345, 0.32), "alt_amount": 0.55}],
	"wreck_rib": [P.PLANKS, Color(0.19, 0.165, 0.145), Color(0.05, 0.04, 0.04), Vector2(2.6, 0.5), {"gap_width": 0.0, "alt_color": Color(0.24, 0.235, 0.21), "alt_amount": 0.45}],
	"wreck_sail": [P.PLAIN, Color(0.50, 0.45, 0.37), Color(0, 0, 0), Vector2.ONE, {"grime": 0.0, "paint_strength": 0.5, "paint_scale": 0.5}],
	"wreck_rope": [P.PLAIN, Color(0.25, 0.21, 0.155), Color(0, 0, 0), Vector2.ONE, {"grime": 0.0}],
	"wreck_iron": [P.PLAIN, Color(0.135, 0.09, 0.07), Color(0, 0, 0), Vector2.ONE, {"grime": 0.0, "paint_strength": 0.7, "paint_scale": 1.4}],
	"wreck_bronze": [P.PLAIN, Color(0.20, 0.225, 0.165), Color(0, 0, 0), Vector2.ONE, {"metallic": 0.5, "roughness": 0.62, "specular_strength": 0.25, "grime": 0.0, "paint_strength": 0.7, "paint_scale": 1.8}],
	# Widow's Light: beach stone laid by hand, worn treads, old lead
	"light_stone": [P.MASONRY, Color(0.33, 0.335, 0.33), Color(0.13, 0.13, 0.13), Vector2(0.75, 0.42), {"alt_color": Color(0.23, 0.25, 0.255), "alt_amount": 0.6, "grime": 0.35}],
	"light_step": [P.PLAIN, Color(0.28, 0.285, 0.275), Color(0, 0, 0), Vector2.ONE, {"grime": 0.2, "paint_strength": 0.6, "paint_scale": 0.9}],
	"roof_lead": [P.SLATE, Color(0.25, 0.29, 0.30), Color(0.11, 0.13, 0.14), Vector2(0.6, 0.5), {"alt_color": Color(0.36, 0.43, 0.40), "alt_amount": 0.5}],
	"mill_wall": [P.SHINGLES, Color(0.20, 0.17, 0.145), Color(0.06, 0.05, 0.045), Vector2(0.42, 0.62), {"alt_color": Color(0.31, 0.27, 0.225), "alt_amount": 0.45, "grime": 0.3}],
	"mill_roof": [P.SHINGLES, Color(0.17, 0.10, 0.075), Color(0.05, 0.035, 0.03), Vector2(0.34, 0.44), {"alt_color": Color(0.30, 0.17, 0.09), "alt_amount": 0.4}],
	"tallow": [P.PLAIN, Color(0.50, 0.42, 0.29), Color(0, 0, 0), Vector2.ONE, {"grime": 0.0, "paint_strength": 0.4, "paint_scale": 0.2, "roughness": 0.5}],
	"kelp": [P.PLAIN, Color(0.115, 0.13, 0.055), Color(0, 0, 0), Vector2.ONE, {"grime": 0.0, "paint_strength": 0.7, "paint_scale": 0.5, "roughness": 0.35, "specular_strength": 0.7}],
	"salt_cube": [P.PLAIN, Color(0.56, 0.52, 0.53), Color(0, 0, 0), Vector2.ONE, {"grime": 0.0, "paint_strength": 0.3, "paint_scale": 1.2, "roughness": 0.4, "specular_strength": 0.6}],
	"black_bark": [P.PLANKS, Color(0.075, 0.07, 0.08), Color(0.02, 0.02, 0.025), Vector2(0.9, 0.12), {"gap_width": 0.02, "alt_color": Color(0.13, 0.125, 0.14), "alt_amount": 0.5}],
	"caul": [P.PLAIN, Color(0.34, 0.27, 0.30), Color(0, 0, 0), Vector2.ONE, {"grime": 0.0, "paint_strength": 0.6, "paint_scale": 0.8, "roughness": 0.45, "specular_strength": 0.6}],
	"tooth": [P.PLAIN, Color(0.55, 0.47, 0.34), Color(0, 0, 0), Vector2.ONE, {"grime": 0.0, "paint_strength": 0.8, "paint_scale": 1.6, "roughness": 0.4, "specular_strength": 0.6}],
	"marble": [P.FLAGSTONE, Color(0.86, 0.84, 0.8), Color(0.62, 0.6, 0.56), Vector2(1.6, 1.6), {"grime": 0.1, "gap_width": 0.02}],
}

## Glows (magic and fire only, style rule 8): key -> [colour, energy]
const GLOWS := {
	"lava": [Color(1.0, 0.42, 0.1), 3.2],
	"ember_seam": [Color(1.0, 0.5, 0.15), 2.4],
	"frost_rune": [Color(0.62, 0.84, 0.92), 1.4],
	"prism": [Color(0.74, 0.66, 0.84), 0.9],
	"prism_teal": [Color(0.52, 0.80, 0.77), 0.85],
	"spirit": [Color(0.66, 0.90, 0.72), 1.1],
	"pale_apple": [Color(0.74, 0.86, 0.92), 0.75],
	"bog_glow": [Color(0.62, 0.78, 0.44), 0.9],
}

## The rich surfaces of the castles (art/shaders/castle_ornament.gdshader):
## frieze, star tiles, stained glass, inlaid floor, roof scales, dressed trim,
## chased metal, tracery panels.
const ORNAMENT := preload("res://art/shaders/castle_ornament.gdshader")
enum O { FRIEZE, TILE, GLASS, FLOOR, SCALES, TRIM, METAL, TRACERY, STORY, BRONZE}

## Each theme's palette: trim stone, its shadow, metal, accent, second accent,
## roof (light, dark), glass (three hues). Keys are "<what>_<theme>", as in
## "frieze_frost", "roofs_ashen", "glass_vale" (see _ornament()).
const PALETTES := {
	"vale": [Color(0.76, 0.69, 0.57), Color(0.42, 0.35, 0.27), Color(0.66, 0.53, 0.30), Color(0.47, 0.22, 0.18), Color(0.27, 0.34, 0.40),
		Color(0.50, 0.31, 0.24), Color(0.31, 0.20, 0.17), Color(0.62, 0.26, 0.19), Color(0.80, 0.66, 0.38), Color(0.26, 0.38, 0.52)],
	"highlands": [Color(0.63, 0.63, 0.55), Color(0.30, 0.32, 0.26), Color(0.58, 0.48, 0.30), Color(0.26, 0.38, 0.31), Color(0.52, 0.46, 0.28),
		Color(0.30, 0.36, 0.32), Color(0.17, 0.21, 0.19), Color(0.28, 0.48, 0.35), Color(0.76, 0.68, 0.42), Color(0.28, 0.43, 0.48)],
	"frost": [Color(0.75, 0.76, 0.76), Color(0.42, 0.45, 0.49), Color(0.62, 0.65, 0.66), Color(0.28, 0.38, 0.48), Color(0.50, 0.62, 0.68),
		Color(0.35, 0.41, 0.46), Color(0.19, 0.23, 0.28), Color(0.42, 0.60, 0.74), Color(0.80, 0.86, 0.86), Color(0.44, 0.46, 0.66)],
	"ashen": [Color(0.38, 0.35, 0.33), Color(0.14, 0.12, 0.115), Color(0.55, 0.38, 0.23), Color(0.40, 0.14, 0.11), Color(0.26, 0.21, 0.20),
		Color(0.27, 0.185, 0.165), Color(0.13, 0.105, 0.10), Color(0.80, 0.32, 0.13), Color(0.86, 0.58, 0.24), Color(0.48, 0.12, 0.11)],
	"shimmer": [Color(0.77, 0.745, 0.72), Color(0.42, 0.40, 0.42), Color(0.66, 0.59, 0.45), Color(0.36, 0.30, 0.42), Color(0.33, 0.47, 0.47),
		Color(0.37, 0.35, 0.41), Color(0.21, 0.20, 0.25), Color(0.58, 0.44, 0.66), Color(0.46, 0.68, 0.66), Color(0.78, 0.58, 0.60)],
	"badlands": [Color(0.80, 0.70, 0.56), Color(0.50, 0.37, 0.27), Color(0.68, 0.53, 0.29), Color(0.21, 0.38, 0.39), Color(0.22, 0.29, 0.39),
		Color(0.30, 0.44, 0.42), Color(0.18, 0.28, 0.29), Color(0.24, 0.52, 0.55), Color(0.84, 0.60, 0.30), Color(0.66, 0.30, 0.23)],
	"gale": [Color(0.51, 0.495, 0.45), Color(0.27, 0.285, 0.30), Color(0.74, 0.62, 0.36), Color(0.20, 0.34, 0.52), Color(0.70, 0.74, 0.78),
		Color(0.31, 0.345, 0.38), Color(0.17, 0.19, 0.22), Color(0.34, 0.60, 0.82), Color(0.88, 0.76, 0.46), Color(0.56, 0.70, 0.74)],
	"mire": [Color(0.60, 0.60, 0.48), Color(0.26, 0.28, 0.2), Color(0.52, 0.45, 0.27), Color(0.3, 0.38, 0.23), Color(0.40, 0.32, 0.23),
		Color(0.3, 0.34, 0.23), Color(0.16, 0.19, 0.13), Color(0.48, 0.62, 0.28), Color(0.78, 0.70, 0.36), Color(0.26, 0.45, 0.38)],
}

## Light in the castles' rooms after dark ("lamp_<theme>": glass_<theme>, lit).
const LAMPS := {"vale": Color(1.0, 0.56, 0.2), "highlands": Color(0.45, 1.0, 0.5), "frost": Color(0.42, 0.74, 1.0), "ashen": Color(1.0, 0.4, 0.12),
	"shimmer": Color(0.92, 0.66, 0.86), "badlands": Color(1.0, 0.72, 0.26), "mire": Color(0.55, 1.0, 0.36), "gale": Color(0.62, 0.84, 1.0)}

static var _cache := {}


static func _ornament(key: String) -> ShaderMaterial:
	var cut := key.find("_")
	if cut < 0 or not PALETTES.has(key.substr(cut + 1)):
		return null
	var c: Array = PALETTES[key.substr(cut + 1)]
	# [pattern, unit (m), a, b, c, d, extra]
	var d: Array
	match key.substr(0, cut):
		"frieze": d = [O.FRIEZE, Vector2(0.9, 0.9), c[0], c[1], c[2], c[3], {}]
		"friezebig": d = [O.FRIEZE, Vector2(1.8, 1.8), c[0], c[1], c[2], c[3], {}]
		"tiles": d = [O.TILE, Vector2(0.8, 0.8), c[3], c[1], c[2], c[4], {"gloss": 0.55, "weather": 0.2, "relief": 0.6}]
		"glass": d = [O.GLASS, Vector2(0.42, 0.55), c[7], c[1], c[8], c[9], {"gloss": 0.6, "weather": 0.0, "emission": 0.9, "relief": 0.4}]
		"lamp": d = [O.GLASS, Vector2(0.42, 0.55), c[7], c[1], c[8], c[9], {"gloss": 0.6, "weather": 0.0, "emission": 0.9, "relief": 0.4, "lamp": LAMPS[key.substr(cut + 1)]}]
		"story": d = [O.STORY, Vector2(0.5, 0.5), c[7], c[1], c[8], c[9], {"gloss": 0.6, "weather": 0.0, "emission": 0.8, "relief": 0.3}]
		"storylamp": d = [O.STORY, Vector2(0.5, 0.5), c[7], c[1], c[8], c[9], {"gloss": 0.6, "weather": 0.0, "emission": 0.8, "relief": 0.3, "lamp": LAMPS[key.substr(cut + 1)]}]
		"inlay": d = [O.FLOOR, Vector2(2.4, 2.4), c[0], c[1], c[2], c[3], {"gloss": 0.25, "weather": 0.25, "relief": 0.5}]
		"roofs": d = [O.SCALES, Vector2(0.55, 0.42), c[5], c[6], c[2], c[0], {"gloss": 0.35, "weather": 0.4}]
		"trim": d = [O.TRIM, Vector2(1.5, 0.75), c[0], c[1], c[2], c[3], {}]
		"metal": d = [O.METAL, Vector2(0.4, 0.4), c[2], (c[2] as Color).darkened(0.45), c[2], c[3], {"metallic": 0.65, "weather": 0.1, "relief": 0.5}]
		"bronze": d = [O.BRONZE, Vector2(1.0, 1.0), Color(0.36, 0.24, 0.12), Color(0.13, 0.09, 0.055), Color(0.33, 0.50, 0.42), Color(0.55, 0.66, 0.56), {"metallic": 0.35, "gloss": 0.3, "weather": 0.25, "relief": 0.6}]
		"tracery": d = [O.TRACERY, Vector2(1.1, 2.2), c[0], c[1], c[2], c[3], {}]
		_: return null
	var m := ShaderMaterial.new()
	m.shader = ORNAMENT
	m.set_shader_parameter("pattern", d[0])
	m.set_shader_parameter("unit", d[1])
	for k in 4:
		m.set_shader_parameter(["col_a", "col_b", "col_c", "col_d"][k], d[2 + k])
	if d[0] in [O.FRIEZE, O.TRIM, O.TRACERY]:
		m.set_shader_parameter("stone", true)
		for k: String in ["face_relief", "face_paint"]:
			m.set_shader_parameter(k, load("res://art/textures/stone/%s.png" % k))
	for k: String in d[6]:
		m.set_shader_parameter(k, d[6][k])
	return m


static func get_mat(key: String) -> Material:
	if _cache.has(key):
		return _cache[key]
	var m: Material
	if SURFACES.has(key):
		var d: Array = SURFACES[key]
		var sm := ShaderMaterial.new()
		sm.shader = SURFACE
		sm.set_shader_parameter("pattern", d[0])
		sm.set_shader_parameter("base_color", d[1])
		sm.set_shader_parameter("gap_color", d[2])
		sm.set_shader_parameter("tile_size", d[3])
		for k in (d[4] as Dictionary):
			sm.set_shader_parameter(k, d[4][k])
		TownMats.carve(sm, d)
		m = sm
	elif GLOWS.has(key):
		var g: Array = GLOWS[key]
		m = ArtStyle.glow(g[0], g[1])
	elif key.begins_with("flame_") and LAMPS.has(key.trim_prefix("flame_")):
		m = TownMats.flame_material(LAMPS[key.trim_prefix("flame_")])
	elif key.ends_with("_grand"):
		# a wall big enough to be seen whole: the stones agree with each other, and
		# damp, moss and soot lie over many at once
		m = get_mat(key.trim_suffix("_grand")).duplicate()
		(m as ShaderMaterial).set_shader_parameter("grand", 1.0)
	elif key.ends_with("_cut") and SURFACES.has(key.trim_suffix("_cut")):
		# single dressed blocks of a region's stone (TownMesh.hewn), as TownMats does
		var b: Array = SURFACES[key.trim_suffix("_cut")]
		var opts: Dictionary = (b[4] as Dictionary).duplicate()
		opts.merge({"moss_amount": 0.3, "lichen_amount": 0.25, "crack_amount": 0.0, "tint_variation": 0.2, "edge_wear": 0.6})
		m = TownMats._surface([TownMats.P.BLOCK, b[1], b[2], Vector2(1, 0.75 + b[3].y * 0.9), opts])
	elif key.begins_with("crystal_") and CrystalCluster.PALETTES.has(key.trim_prefix("crystal_")):
		m = CrystalCluster.material(key.trim_prefix("crystal_"), 0.35) if key == "crystal_obsidian" else CrystalCluster.material(key.trim_prefix("crystal_"))
	elif key.begins_with("old_"):      # cloth that has hung outdoors for years
		var dye: Color = (SURFACES[key.trim_prefix("old_")][1] if SURFACES.has(key.trim_prefix("old_")) else TownMats.CLOTHS.get(key.trim_prefix("old_"), TownMats.CLOTHS["cloth_oat"])[0])
		dye = TownMats.old_dye(dye).lerp(Color(0.62, 0.57, 0.49), 0.14).lightened(0.08)      # sun and rain have had most of it
		var cm := ShaderMaterial.new()
		cm.shader = preload("res://art/shaders/weathered_cloth.gdshader")
		cm.set_shader_parameter("dye", dye)
		cm.set_shader_parameter("noise_tex", BeyondTerrainTex.noise_texture())
		m = cm
	elif key == "dune_drift":      # sand blown over a place: the desert's own ground (rim_regions.gd gives it the photos and the land's heights)
		var sand := ShaderMaterial.new()
		sand.shader = preload("res://art/shaders/sand_drift.gdshader")
		m = sand
	elif key == "turned_soil":
		m = TownMats._surface([TownMats.P.PLASTER, Color(0.20, 0.135, 0.085), Color(0.1, 0.07, 0.05), Vector2.ONE, {}])
	elif key == "flame_teal":
		m = TownMats.flame_material(Color(0.2, 0.85, 0.8))   # the castles' wardflames
	else:
		m = _ornament(key)
		if m == null:
			m = TownMats.get_mat(key)
	_cache[key] = m
	return m


static func has_own(key: String) -> bool:
	return SURFACES.has(key) or GLOWS.has(key) or key.begins_with("old_") or key == "turned_soil"


## Like TownMesh.commit, but materials come from get_mat (ours first, then
## the town's).
static func commit(tm: TownMesh, parent: Node, node_name: String, cast_shadows: bool = true) -> MeshInstance3D:
	return _commit_with(tm, parent, node_name, cast_shadows, {})


## commit(), a surface and a few dozen shapes at a time while a loading screen is up.
## Every material is a draw call of its own. Those that cover only a sliver of
## the whole (hinges, wax, a banner) go in a second mesh, "<node_name>Small",
## that is not drawn from far away: a castle has 41 materials, from the next
## hill 12 of them are all you can see.
const SLIVER := 0.02          # of the whole surface
const SLIVERS_TO := 330.0     # metres past its own half size

static func _slivers(surfaces: Dictionary) -> Array:
	var area := {}
	var all := 0.0
	for key in surfaces:
		var v: PackedVector3Array = surfaces[key].v
		var tris := v.size() / 3
		var step := maxi(1, tris / 400)
		var sum := 0.0
		for t in range(0, tris, step):
			sum += (v[t * 3 + 1] - v[t * 3]).cross(v[t * 3 + 2] - v[t * 3]).length()
		area[key] = sum * step
		all += sum * step
	return surfaces.keys().filter(func(key) -> bool: return area[key] < all * SLIVER)


static func commit_paced(tm: TownMesh, parent: Node, node_name: String, split := true) -> void:
	var shapes := tm._shapes.duplicate()
	var surfaces := tm._surfaces.duplicate()
	tm._shapes.clear()
	tm._surfaces.clear()
	var small: Array = []
	if split and surfaces.size() > 5:
		await Pace.on_worker(func() -> void: small.append_array(_slivers(surfaces)), "%s: slivers" % node_name)
		if not is_instance_valid(parent):
			return
	# materials first (a new one can load a shader), then the arrays are
	# packed on a worker: one big surface took up to 250 ms on the main thread
	var mats := {}
	for key: String in surfaces:
		mats[key] = get_mat(key)
		await Pace.rest("%s: material" % node_name)
		if not is_instance_valid(parent):
			return   # the land was left while still being built
	for part in 2:
		var am := ArrayMesh.new()
		var pack := func() -> void:
			for key: String in surfaces:
				if (key in small) != (part == 1):
					continue
				var s: Dictionary = surfaces[key]
				var arr := []
				arr.resize(Mesh.ARRAY_MAX)
				arr[Mesh.ARRAY_VERTEX] = s.v
				arr[Mesh.ARRAY_NORMAL] = s.n
				arr[Mesh.ARRAY_TEX_UV] = s.uv
				if s.has("c"):      # dyed cloth carries its colour in the vertices
					arr[Mesh.ARRAY_COLOR] = s.c
				am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
				am.surface_set_material(am.get_surface_count() - 1, mats[key])
				am.surface_set_name(am.get_surface_count() - 1, key)
		await Pace.on_worker(pack, "%s: surfaces" % node_name, false, parent.get_instance_id())
		if not is_instance_valid(parent):
			return   # the land was left while still being built
		if am.get_surface_count() == 0:
			continue
		var mi := MeshInstance3D.new()
		mi.name = node_name + ("Small" if part == 1 else "")
		mi.mesh = am
		if part == 1:
			mi.visibility_range_end = SLIVERS_TO + am.get_aabb().size.length() * 0.5
			mi.visibility_range_end_margin = 25.0
			mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		TownMesh.cast_as_one(mi, surfaces)
		for shade in mi.get_children():
			(shade as GeometryInstance3D).visibility_range_end = mi.visibility_range_end
		parent.add_child(mi)
		if part == 0:
			FarLater.add(mi, FarLater.of_town(surfaces, surfaces.keys().filter(func(k: String) -> bool: return k not in small)))
		await Pace.rest("%s: mesh" % node_name)
		if not is_instance_valid(parent):
			return   # the land was left while still being built
	if not shapes.is_empty():
		var body := StaticBody3D.new()
		body.name = node_name + "Body"
		parent.add_child(body)
		for i in shapes.size():
			var cs := CollisionShape3D.new()
			cs.shape = TownMesh.real_shape(shapes[i][0])
			cs.transform = shapes[i][1]
			TownMesh.Underfoot.tag(cs, shapes[i][2])
			body.add_child(cs)
			if i % 16 == 15:
				await Pace.rest("%s: shapes" % node_name)
				if not is_instance_valid(parent):
					return   # the land was left while still being built
	# little plants and clay pots placed with tm.herb() / tm.pot()
	tm.commit_rugs(parent)
	tm.herbs.commit(parent)
	tm.pottery.commit(parent, node_name)
	tm.herbs = TownMesh.Herbs.new()
	tm.pottery = TownMesh.Pottery.new()


static func _fill(tm: TownMesh, am: ArrayMesh, renames: Dictionary) -> void:
	for key in tm._surfaces:
		var s: Dictionary = tm._surfaces[key]
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = s.v
		arr[Mesh.ARRAY_NORMAL] = s.n
		arr[Mesh.ARRAY_TEX_UV] = s.uv
		if s.has("c"):      # dyed cloth carries its colour in the vertices
			arr[Mesh.ARRAY_COLOR] = s.c
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var real: String = renames.get(key, key)
		am.surface_set_material(am.get_surface_count() - 1, get_mat(real))
		am.surface_set_name(am.get_surface_count() - 1, real)


static func _commit_with(tm: TownMesh, parent: Node, node_name: String, cast_shadows: bool, renames: Dictionary) -> MeshInstance3D:
	var mi: MeshInstance3D = null
	if not tm._surfaces.is_empty():
		var am := ArrayMesh.new()
		_fill(tm, am, renames)
		mi = MeshInstance3D.new()
		mi.name = node_name
		mi.mesh = am
		if not cast_shadows:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mi)
		FarLater.add(mi, FarLater.of_town(tm._surfaces, tm._surfaces.keys()))
	if not tm._shapes.is_empty():
		var body := StaticBody3D.new()
		body.name = node_name + "Body"
		for sh in tm._shapes:
			var cs := CollisionShape3D.new()
			cs.shape = TownMesh.real_shape(sh[0])
			cs.transform = sh[1]
			TownMesh.Underfoot.tag(cs, sh[2])
			body.add_child(cs)
		parent.add_child(body)
	tm.commit_rugs(parent)
	tm._surfaces.clear()
	tm._shapes.clear()
	return mi
