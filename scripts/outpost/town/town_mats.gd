@tool
class_name TownMats
extends RefCounted
## Every material the outpost town uses, by key. Textured surfaces use
## res://scenes/outpost/materials/town_surface.gdshader (procedural stone,
## planks, shingles... drawn from UVs in metres, see TownMesh). Glows, cloth
## and foliage come from the shared art style (ArtStyle / OutpostKit), so the
## town keeps the one look of the game. Change a look here and every building
## follows.

const OutpostRock := preload("res://scripts/outpost/outpost_rock.gd")
const SURFACE := preload("res://scenes/outpost/materials/town_surface.gdshader")

enum P { PLAIN, MASONRY, PLANKS, SHINGLES, COBBLES, THATCH, PLASTER, BRICK, FLAGSTONE, SLATE, RINGS, GLASS, BLOCK }

## key -> [pattern, base colour, gap colour, tile size (m), extra opts]
const SURFACES := {
	# walls
	"stone": [P.MASONRY, Color(0.62, 0.58, 0.51), Color(0.36, 0.33, 0.3), Vector2(0.55, 0.32), {"alt_color": Color(0.45, 0.52, 0.3), "alt_amount": 0.35}],
	"stone_warm": [P.MASONRY, Color(0.7, 0.6, 0.47), Color(0.4, 0.33, 0.27), Vector2(0.6, 0.34), {"alt_color": Color(0.5, 0.55, 0.32), "alt_amount": 0.25}],
	"stone_dark": [P.MASONRY, Color(0.45, 0.43, 0.42), Color(0.25, 0.24, 0.25), Vector2(0.7, 0.4), {"alt_color": Color(0.35, 0.45, 0.28), "alt_amount": 0.4}],
	# weathered: the keep of the Armory, rained on for ages, and the smithy, smoked for as long
	"stone_keep": [P.MASONRY, Color(0.47, 0.435, 0.375), Color(0.25, 0.225, 0.2), Vector2(0.8, 0.42), {"alt_color": Color(0.34, 0.39, 0.23), "alt_amount": 0.45, "grime": 0.5, "streak_amount": 0.85, "moss_amount": 0.4, "patch_amount": 0.45, "crack_amount": 0.35, "edge_wear": 0.7}],
	"stone_smoked": [P.MASONRY, Color(0.43, 0.375, 0.325), Color(0.2, 0.18, 0.17), Vector2(0.72, 0.4), {"alt_color": Color(0.24, 0.22, 0.21), "alt_amount": 0.5, "grime": 0.65, "streak_amount": 0.95, "patch_amount": 0.5, "crack_amount": 0.3, "edge_wear": 0.65}],
	"stone_big": [P.MASONRY, Color(0.6, 0.57, 0.52), Color(0.34, 0.32, 0.3), Vector2(1.1, 0.6), {"alt_color": Color(0.42, 0.5, 0.3), "alt_amount": 0.45}],
	"stone_rune": [P.MASONRY, Color(0.36, 0.385, 0.43), Color(0.19, 0.205, 0.24), Vector2(0.62, 0.36), {"alt_color": Color(0.30, 0.31, 0.41), "alt_amount": 0.45, "grime": 0.45, "streak_amount": 0.75, "moss_amount": 0.35, "patch_amount": 0.4, "crack_amount": 0.35, "edge_wear": 0.7}],
	"stone_blue": [P.MASONRY, Color(0.55, 0.555, 0.55), Color(0.3, 0.31, 0.35), Vector2(0.5, 0.3), {}],
	# the old city (town_terraces.gd, town_ruins.gd): big worn blocks, carved stone gone soft with rain
	# the same three under a roof: nothing grows on them
	"hearth": [P.MASONRY, Color(0.47, 0.435, 0.37), Color(0.2, 0.195, 0.17), Vector2(1.45, 0.72), {"alt_color": Color(0.36, 0.4, 0.27), "alt_amount": 0.6, "gap_width": 0.09, "streak_amount": 0.75, "edge_wear": 0.12, "crack_amount": 0.7, "tint_variation": 0.2, "bump_strength": 1.7, "grime": 0.3, "moss_amount": 0.08, "lichen_amount": 0.0}],
	"hearth_dark": [P.MASONRY, Color(0.45, 0.43, 0.42), Color(0.25, 0.24, 0.25), Vector2(0.7, 0.4), {"alt_color": Color(0.35, 0.45, 0.28), "alt_amount": 0.4, "edge_wear": 0.12, "moss_amount": 0.08, "lichen_amount": 0.0}],
	"ballast": [P.MASONRY, Color(0.285, 0.265, 0.24), Color(0.15, 0.14, 0.13), Vector2(0.7, 0.4), {"alt_color": Color(0.22, 0.25, 0.17), "alt_amount": 0.4, "edge_wear": 0.1, "moss_amount": 0.2, "lichen_amount": 0.0}],      # dull stones off a beach, hung on ricks
	"hearth_pale": [P.MASONRY, Color(0.62, 0.58, 0.51), Color(0.36, 0.33, 0.3), Vector2(0.55, 0.32), {"alt_color": Color(0.45, 0.52, 0.3), "alt_amount": 0.35, "edge_wear": 0.12, "moss_amount": 0.08, "lichen_amount": 0.0}],
	"ancient": [P.MASONRY, Color(0.47, 0.435, 0.37), Color(0.2, 0.195, 0.17), Vector2(1.45, 0.72), {"alt_color": Color(0.36, 0.4, 0.27), "alt_amount": 0.6, "gap_width": 0.09,
		"moss_amount": 0.62, "lichen_amount": 0.45, "streak_amount": 0.75, "edge_wear": 0.9, "crack_amount": 0.7, "tint_variation": 0.2, "bump_strength": 1.7, "grime": 0.3}],
	"ancient_slab": [P.FLAGSTONE, Color(0.55, 0.52, 0.46), Color(0.22, 0.21, 0.18), Vector2(1.5, 1.5), {"moss_amount": 0.7, "lichen_amount": 0.4, "crack_amount": 0.8, "streak_amount": 0.4, "bump_strength": 1.4}],
	"ancient_drum": [P.MASONRY, Color(0.58, 0.545, 0.47), Color(0.27, 0.25, 0.22), Vector2(30.0, 1.15), {"alt_color": Color(0.4, 0.44, 0.3), "alt_amount": 0.4, "gap_width": 0.03,
		"moss_amount": 0.5, "lichen_amount": 0.45, "streak_amount": 0.9, "crack_amount": 0.8, "edge_wear": 0.8, "bump_strength": 1.3}],
	"ancient_smooth": [P.BLOCK, Color(0.48, 0.445, 0.38), Color(0.24, 0.23, 0.2), Vector2(1, 1.2), {"patch_amount": 0.0, "moss_amount": 0.7, "lichen_amount": 0.5, "streak_amount": 0.9,
		"crack_amount": 1.0, "detail_strength": 0.9, "bump_strength": 2.0, "paint_strength": 0.16}],
	"ancient_statue": [P.BLOCK, Color(0.5, 0.49, 0.45), Color(0.24, 0.23, 0.2), Vector2(1, 1.2), {"patch_amount": 0.0, "moss_amount": 0.45, "lichen_amount": 0.55, "streak_amount": 1.0,
		"crack_amount": 1.0, "detail_strength": 0.8, "bump_strength": 2.2, "paint_strength": 0.2, "grime": 0.35}],
	# stone dressed smooth: counter tops, pedestals, a grindstone
	"slab_stone": [P.BLOCK, Color(0.5, 0.485, 0.45), Color(0.32, 0.305, 0.285), Vector2(1, 1.2), {"indoor": true, "crack_amount": 0.3, "detail_strength": 0.7, "bump_strength": 0.9, "paint_strength": 0.08, "grime": 0.1}],
	"boulder": [P.BLOCK, Color(0.5, 0.48, 0.44), Color(0.24, 0.23, 0.2), Vector2(1, 1.2), {"patch_amount": 0.0, "moss_amount": 0.7, "lichen_amount": 0.6, "streak_amount": 0.4,
		"crack_amount": 0.8, "detail_strength": 1.0, "bump_strength": 2.4, "paint_strength": 0.22}],
	# stones in the stream: washed clean, a brown skin of weed on some
	"river_stone": [P.BLOCK, Color(0.34, 0.315, 0.265), Color(0.17, 0.155, 0.125), Vector2(1, 1.2), {"patch_amount": 0.0, "moss_amount": 0.0, "lichen_amount": 0.0, "streak_amount": 0.0,
		"crack_amount": 0.3, "detail_strength": 0.8, "bump_strength": 1.6, "paint_strength": 0.25, "grime": 0.0}],
	# earth and chips packed behind the stones of an old wall
	"ancient_bed": [P.PLASTER, Color(0.25, 0.235, 0.2), Color(0.16, 0.15, 0.13), Vector2(1, 1), {"patch_amount": 0.0, "crack_amount": 0.0, "moss_amount": 0.8, "lichen_amount": 0.0,
		"detail_strength": 1.0, "bump_strength": 1.8, "paint_strength": 0.25}],
	# the cathedral (cathedral.gd): weathered outside, dry and smoke-darkened within
	"minster_wall": [P.MASONRY, Color(0.47, 0.445, 0.385), Color(0.27, 0.255, 0.215), Vector2(1.05, 0.52), {"alt_color": Color(0.42, 0.45, 0.32), "alt_amount": 0.45, "gap_width": 0.06,
		"moss_amount": 0.5, "lichen_amount": 0.4, "streak_amount": 0.75, "edge_wear": 0.85, "crack_amount": 0.45, "tint_variation": 0.2, "bump_strength": 1.5, "grime": 0.3}],
	"minster_in": [P.MASONRY, Color(0.415, 0.375, 0.30), Color(0.30, 0.27, 0.215), Vector2(0.95, 0.46), {"indoor": true, "gap_width": 0.05, "crack_amount": 0.4, "tint_variation": 0.16, "edge_wear": 0.7, "streak_amount": 0.25, "grime": 0.3}],
	"minster_vault": [P.MASONRY, Color(0.415, 0.375, 0.30), Color(0.30, 0.27, 0.215), Vector2(0.66, 0.3), {"indoor": true, "gap_width": 0.05, "crack_amount": 0.35, "tint_variation": 0.18, "edge_wear": 0.6, "streak_amount": 0.2, "grime": 0.15}],
	"minster_rib": [P.BLOCK, Color(0.43, 0.385, 0.305), Color(0.20, 0.175, 0.14), Vector2(1, 1), {"indoor": true, "crack_amount": 0.5, "streak_amount": 0.2, "detail_strength": 0.5, "bump_strength": 0.9, "paint_strength": 0.14, "grime": 0.15}],
	"minster_statue": [P.BLOCK, Color(0.37, 0.335, 0.27), Color(0.15, 0.13, 0.105), Vector2(1, 1), {"indoor": true, "crack_amount": 0.8, "streak_amount": 0.4, "detail_strength": 0.8, "bump_strength": 1.9, "paint_strength": 0.18, "grime": 0.3}],
	"minster_statue_old": [P.BLOCK, Color(0.37, 0.335, 0.27), Color(0.15, 0.13, 0.105), Vector2(1, 1), {"moss_amount": 0.3, "lichen_amount": 0.35, "edge_wear": 0.8, "crack_amount": 0.8, "streak_amount": 0.9, "detail_strength": 0.8, "bump_strength": 1.9, "paint_strength": 0.18, "grime": 0.3}],
	"minster_step": [P.BLOCK, Color(0.45, 0.42, 0.36), Color(0.2, 0.185, 0.15), Vector2(1, 1), {"patch_amount": 0.0, "moss_amount": 0.22, "lichen_amount": 0.3, "crack_amount": 0.7, "bump_strength": 1.2}],
	"minster_oak": [P.PLANKS, Color(0.31, 0.225, 0.155), Color(0.13, 0.09, 0.06), Vector2(1.6, 0.18), {"gap_width": 0.05, "indoor": true, "edge_wear": 0.8}],
	"floor_stone_minster": [P.FLAGSTONE, Color(0.41, 0.375, 0.315), Color(0.36, 0.33, 0.28), Vector2(1.15, 1.15), {"indoor": true, "crack_amount": 0.7, "moss_amount": 0.12, "bump_strength": 0.8, "detail_strength": 0.4, "grime": 0.1}],
	"ancient_dark": [P.PLAIN, Color(0.14, 0.14, 0.13), Color(0, 0, 0), Vector2.ONE, {"grime": 0.0}],
	"brick_old": [P.BRICK, Color(0.40, 0.235, 0.18), Color(0.30, 0.265, 0.225), Vector2(0.24, 0.085), {"tint_variation": 0.34, "gap_width": 0.18, "grime": 0.3}],      # years under a stove
	"brick": [P.BRICK, Color(0.66, 0.36, 0.26), Color(0.62, 0.57, 0.5), Vector2(0.24, 0.085), {"tint_variation": 0.2, "gap_width": 0.18}],
	"plaster": [P.PLASTER, Color(0.88, 0.82, 0.69), Color(0.5, 0.45, 0.4), Vector2(1, 1), {}],
	"earth": [P.PLASTER, Color(0.33, 0.25, 0.165), Color(0.19, 0.135, 0.09), Vector2(1, 1), {"crack_amount": 0.5, "grime": 0.5}],
	"ash": [P.PLASTER, Color(0.34, 0.325, 0.30), Color(0.2, 0.19, 0.17), Vector2(1, 1), {"indoor": true, "patch_amount": 0.0, "moss_amount": 0.0, "lichen_amount": 0.0, "crack_amount": 0.0, "grime": 0.0, "detail_strength": 1.0, "bump_strength": 1.6, "paint_strength": 0.3}],
	"plaster_rose": [P.PLASTER, Color(0.88, 0.72, 0.64), Color(0.5, 0.4, 0.38), Vector2(1, 1), {}],
	"plaster_sky": [P.PLASTER, Color(0.72, 0.8, 0.84), Color(0.4, 0.45, 0.5), Vector2(1, 1), {}],
	"plaster_sage": [P.PLASTER, Color(0.74, 0.8, 0.64), Color(0.4, 0.45, 0.38), Vector2(1, 1), {}],
	"plaster_ochre": [P.PLASTER, Color(0.88, 0.74, 0.5), Color(0.5, 0.42, 0.3), Vector2(1, 1), {}],
	# Lily's house (Noah): clean, soft rose-cream plaster, no patches or cracks inside or out
	"trim_cream": [P.PLAIN, Color(0.95, 0.91, 0.83), Color(0, 0, 0), Vector2.ONE, {"indoor": true, "roughness": 0.55, "grime": 0.0}],
	"panel_sage": [P.PLAIN, Color(0.62, 0.72, 0.6), Color(0, 0, 0), Vector2.ONE, {"indoor": true, "roughness": 0.6, "grime": 0.0}],
	"plaster_fairy": [P.PLASTER, Color(0.95, 0.86, 0.84), Color(0.55, 0.46, 0.44), Vector2(1, 1), {"indoor": true, "crack_amount": 0.0, "grime": 0.0}],
	# limewashed walls indoors (room_fittings.gd): brushed on by hand, dry, a crack here and there
	"limewash": [P.PLASTER, Color(0.9, 0.84, 0.72), Color(0.56, 0.49, 0.42), Vector2(1, 1), {"indoor": true, "crack_amount": 0.3, "grime": 0.12}],
	"limewash_ochre": [P.PLASTER, Color(0.86, 0.71, 0.48), Color(0.52, 0.42, 0.3), Vector2(1, 1), {"indoor": true, "crack_amount": 0.3, "grime": 0.12}],
	"limewash_rose": [P.PLASTER, Color(0.86, 0.7, 0.62), Color(0.52, 0.41, 0.37), Vector2(1, 1), {"indoor": true, "crack_amount": 0.3, "grime": 0.12}],
	"limewash_sage": [P.PLASTER, Color(0.71, 0.75, 0.61), Color(0.42, 0.45, 0.37), Vector2(1, 1), {"indoor": true, "crack_amount": 0.3, "grime": 0.12}],
	"limewash_sky": [P.PLASTER, Color(0.68, 0.76, 0.79), Color(0.4, 0.45, 0.48), Vector2(1, 1), {"indoor": true, "crack_amount": 0.3, "grime": 0.12}],
	"limewash_dado_clay": [P.PLASTER, Color(0.56, 0.41, 0.31), Color(0.4, 0.3, 0.24), Vector2(1, 1), {"indoor": true, "crack_amount": 0.3, "grime": 0.25}],
	"limewash_dado_sage": [P.PLASTER, Color(0.47, 0.49, 0.37), Color(0.34, 0.35, 0.27), Vector2(1, 1), {"indoor": true, "crack_amount": 0.3, "grime": 0.25}],
	"limewash_dado_slate": [P.PLASTER, Color(0.43, 0.47, 0.49), Color(0.3, 0.33, 0.35), Vector2(1, 1), {"indoor": true, "crack_amount": 0.3, "grime": 0.25}],
	"limewash_dado_ochre": [P.PLASTER, Color(0.66, 0.51, 0.30), Color(0.45, 0.35, 0.22), Vector2(1, 1), {"indoor": true, "crack_amount": 0.3, "grime": 0.25}],
	# the manors (manor_house.gd): built this year, so the plaster is whole, inside and out
	"ceiling_boards": [P.PLANKS, Color(0.40, 0.30, 0.21), Color(0.17, 0.12, 0.08), Vector2(2.6, 0.27), {"indoor": true, "bump_strength": 0.12, "gap_width": 0.06, "tint_variation": 0.2}],
	"wash_cream": [P.PLASTER, Color(0.84, 0.79, 0.69), Color(0.56, 0.49, 0.42), Vector2(1, 1), {"indoor": true, "crack_amount": 0.0, "grime": 0.06}],
	"wash_ochre": [P.PLASTER, Color(0.72, 0.60, 0.43), Color(0.52, 0.42, 0.3), Vector2(1, 1), {"indoor": true, "crack_amount": 0.0, "grime": 0.06}],
	"wash_sage": [P.PLASTER, Color(0.60, 0.62, 0.53), Color(0.42, 0.45, 0.37), Vector2(1, 1), {"indoor": true, "crack_amount": 0.0, "grime": 0.06}],
	"mud_joint": [P.PLASTER, Color(0.25, 0.215, 0.17), Color(0.17, 0.145, 0.115), Vector2(1, 1), {"indoor": true, "crack_amount": 0.3, "grime": 0.2}],      # clay and chaff between the stones of a poor house
	"wash_moss": [P.PLASTER, Color(0.45, 0.46, 0.38), Color(0.32, 0.35, 0.27), Vector2(1, 1), {"indoor": true, "crack_amount": 0.0, "grime": 0.06}],
	"wash_slate": [P.PLASTER, Color(0.53, 0.56, 0.58), Color(0.4, 0.45, 0.48), Vector2(1, 1), {"indoor": true, "crack_amount": 0.0, "grime": 0.06}],
	"wash_plum": [P.PLASTER, Color(0.47, 0.41, 0.41), Color(0.4, 0.35, 0.36), Vector2(1, 1), {"indoor": true, "crack_amount": 0.0, "grime": 0.06}],
	"render_cream": [P.PLASTER, Color(0.88, 0.82, 0.69), Color(0.5, 0.45, 0.4), Vector2(1, 1), {"patch_amount": 0.0, "crack_amount": 0.0, "streak_amount": 0.25, "grime": 0.14, "moss_amount": 0.0}],
	"render_rose": [P.PLASTER, Color(0.88, 0.72, 0.64), Color(0.5, 0.4, 0.38), Vector2(1, 1), {"patch_amount": 0.0, "crack_amount": 0.0, "streak_amount": 0.25, "grime": 0.14, "moss_amount": 0.0}],
	"render_sky": [P.PLASTER, Color(0.72, 0.8, 0.84), Color(0.4, 0.45, 0.5), Vector2(1, 1), {"patch_amount": 0.0, "crack_amount": 0.0, "streak_amount": 0.25, "grime": 0.14, "moss_amount": 0.0}],
	"render_sage": [P.PLASTER, Color(0.74, 0.8, 0.64), Color(0.4, 0.45, 0.38), Vector2(1, 1), {"patch_amount": 0.0, "crack_amount": 0.0, "streak_amount": 0.25, "grime": 0.14, "moss_amount": 0.0}],
	"render_ochre": [P.PLASTER, Color(0.88, 0.74, 0.5), Color(0.5, 0.42, 0.3), Vector2(1, 1), {"patch_amount": 0.0, "crack_amount": 0.0, "streak_amount": 0.25, "grime": 0.14, "moss_amount": 0.0}],
	"plaster_lilac": [P.PLASTER, Color(0.76, 0.70, 0.68), Color(0.45, 0.4, 0.38), Vector2(1, 1), {}],
	# signs: one worn slab each (Noah), the letters carved into it (Carving)
	# (dark, so that the pale letters stand out from afar)
	"signboard": [P.PLANKS, Color(0.3, 0.23, 0.17), Color(0.14, 0.105, 0.08), Vector2(3.6, 0.26), {"slab": true, "silver_amount": 0.8, "grime": 0.2}],
	"sign_slab": [P.PLANKS, Color(0.41, 0.32, 0.24), Color(0.15, 0.115, 0.09), Vector2(3.6, 0.26), {"slab": true, "silver_amount": 0.8, "grime": 0.2}],
	"sign_slab_dark": [P.PLANKS, Color(0.36, 0.255, 0.17), Color(0.15, 0.1, 0.07), Vector2(3.6, 0.26), {"slab": true, "silver_amount": 0.2, "grime": 0.2}],
	"boards": [P.PLANKS, Color(0.52, 0.405, 0.29), Color(0.2, 0.13, 0.09), Vector2(2.4, 0.24), {"alt_color": Color(0.66, 0.6, 0.5), "alt_amount": 0.3}],
	"boards_grey": [P.PLANKS, Color(0.55, 0.5, 0.44), Color(0.22, 0.2, 0.18), Vector2(2.6, 0.22), {}],
	"boards_blue": [P.PLANKS, Color(0.36, 0.5, 0.6), Color(0.15, 0.18, 0.22), Vector2(2.6, 0.22), {"alt_color": Color(0.55, 0.6, 0.62), "alt_amount": 0.4}],
	"boards_green": [P.PLANKS, Color(0.25, 0.37, 0.25), Color(0.10, 0.13, 0.09), Vector2(2.6, 0.22), {"alt_color": Color(0.43, 0.42, 0.30), "alt_amount": 0.35}],
	"boards_red": [P.PLANKS, Color(0.6, 0.27, 0.2), Color(0.2, 0.1, 0.08), Vector2(2.6, 0.22), {"alt_color": Color(0.62, 0.45, 0.38), "alt_amount": 0.35}],
	# shutters: paint that has seen thirty summers, bare grey wood under it
	"shutter_slate": [P.PLANKS, Color(0.36, 0.42, 0.44), Color(0.17, 0.17, 0.17), Vector2(2.6, 0.22), {"alt_color": Color(0.5, 0.47, 0.42), "alt_amount": 0.45}],
	"shutter_clay": [P.PLANKS, Color(0.45, 0.29, 0.22), Color(0.18, 0.12, 0.1), Vector2(2.6, 0.22), {"alt_color": Color(0.5, 0.43, 0.36), "alt_amount": 0.45}],
	"shutter_moss": [P.PLANKS, Color(0.36, 0.40, 0.29), Color(0.16, 0.17, 0.13), Vector2(2.6, 0.22), {"alt_color": Color(0.49, 0.46, 0.38), "alt_amount": 0.45}],
	"shutter_bare": [P.PLANKS, Color(0.44, 0.37, 0.29), Color(0.19, 0.15, 0.12), Vector2(2.6, 0.22), {"alt_color": Color(0.54, 0.50, 0.44), "alt_amount": 0.5}],
	"boards_barn": [P.PLANKS, Color(0.37, 0.265, 0.215), Color(0.17, 0.11, 0.09), Vector2(2.6, 0.22), {"alt_color": Color(0.47, 0.41, 0.35), "alt_amount": 0.75}],   # red paint, half gone to bare grey wood
	# timber, floors, furniture
	"timber": [P.PLANKS, Color(0.33, 0.245, 0.18), Color(0.18, 0.12, 0.08), Vector2(3.0, 0.3), {"gap_width": 0.0}],
	"timber_fresh": [P.PLANKS, Color(0.52, 0.42, 0.30), Color(0.31, 0.23, 0.15), Vector2(3.0, 0.3), {"gap_width": 0.0}],   # sawn this month, not yet greyed
	"split_wood": [P.PLANKS, Color(0.61, 0.49, 0.345), Color(0.39, 0.29, 0.19), Vector2(3.0, 0.3), {"gap_width": 0.0}],   # firewood, where the axe has opened it
	"timber_old": [P.PLANKS, Color(0.37, 0.30, 0.23), Color(0.16, 0.12, 0.09), Vector2(3.0, 0.3), {"gap_width": 0.0}],   # beams greyed by rain
	"pole_grey": [P.PLANKS, Color(0.50, 0.45, 0.38), Color(0.2, 0.17, 0.14), Vector2(3.0, 0.3), {"gap_width": 0.0}],   # peeled poles left out in the weather
	"wood": [P.PLANKS, Color(0.53, 0.41, 0.285), Color(0.25, 0.17, 0.1), Vector2(1.6, 0.18), {"gap_width": 0.05, "indoor": true}],
	"wood_dark": [P.PLANKS, Color(0.34, 0.25, 0.18), Color(0.18, 0.12, 0.08), Vector2(1.6, 0.18), {"gap_width": 0.05, "indoor": true}],
	"floor": [P.PLANKS, Color(0.50, 0.405, 0.30), Color(0.22, 0.15, 0.1), Vector2(2.2, 0.2), {"grime": 0.0, "indoor": true}],
	"floor_dark": [P.PLANKS, Color(0.37, 0.29, 0.215), Color(0.16, 0.1, 0.07), Vector2(2.2, 0.2), {"grime": 0.0, "indoor": true}],
	"floor_stone": [P.FLAGSTONE, Color(0.62, 0.58, 0.52), Color(0.34, 0.32, 0.29), Vector2(0.9, 0.9), {"grime": 0.0, "indoor": true}],
	"vault_stone": [P.MASONRY, Color(0.36, 0.34, 0.32), Color(0.1, 0.095, 0.105), Vector2(0.95, 0.52), {"grime": 0.2, "indoor": true}],
	"vault_floor": [P.FLAGSTONE, Color(0.40, 0.38, 0.355), Color(0.12, 0.115, 0.125), Vector2(1.1, 1.1), {"grime": 0.1, "indoor": true}],
	"bath_tile": [P.BRICK, Color(0.42, 0.52, 0.47), Color(0.72, 0.7, 0.62), Vector2(0.24, 0.12), {"tint_variation": 0.22, "gap_width": 0.08, "grime": 0.0, "indoor": true}],
	"log": [P.RINGS, Color(0.6, 0.45, 0.3), Color(0.3, 0.2, 0.12), Vector2(0.5, 0.5), {}],
	# roofs (V runs up the slope)
	"shingle_red": [P.SHINGLES, Color(0.60, 0.31, 0.23), Color(0.25, 0.1, 0.09), Vector2(0.32, 0.22), {"alt_color": Color(0.5, 0.52, 0.3), "alt_amount": 0.3}],
	"shingle_blue": [P.SHINGLES, Color(0.36, 0.42, 0.45), Color(0.14, 0.15, 0.16), Vector2(0.32, 0.22), {"alt_color": Color(0.45, 0.5, 0.42), "alt_amount": 0.25}],
	"shingle_plum": [P.SHINGLES, Color(0.43, 0.32, 0.34), Color(0.17, 0.12, 0.13), Vector2(0.3, 0.2), {"alt_color": Color(0.52, 0.45, 0.42), "alt_amount": 0.3}],
	"shingle_ochre": [P.SHINGLES, Color(0.66, 0.51, 0.32), Color(0.32, 0.22, 0.1), Vector2(0.32, 0.22), {"alt_color": Color(0.6, 0.6, 0.35), "alt_amount": 0.3}],
	"shingle_teal": [P.SHINGLES, Color(0.36, 0.45, 0.39), Color(0.13, 0.17, 0.15), Vector2(0.3, 0.2), {"alt_color": Color(0.50, 0.50, 0.38), "alt_amount": 0.3}],
	"shingle_moss": [P.SHINGLES, Color(0.42, 0.46, 0.3), Color(0.15, 0.18, 0.1), Vector2(0.34, 0.24), {"alt_color": Color(0.5, 0.62, 0.28), "alt_amount": 0.6}],
	"shingle_wood": [P.SHINGLES, Color(0.55, 0.42, 0.3), Color(0.2, 0.14, 0.1), Vector2(0.26, 0.2), {"alt_color": Color(0.6, 0.6, 0.55), "alt_amount": 0.4}],
	"slate_dressed": [P.BLOCK, Color(0.17, 0.19, 0.215), Color(0.1, 0.105, 0.11), Vector2(1.4, 1.4), {"patch_amount": 0.0, "moss_amount": 0.05, "lichen_amount": 0.12, "crack_amount": 0.4, "bump_strength": 0.7}],
	"trim_stone": [P.BLOCK, Color(0.72, 0.66, 0.55), Color(0.4, 0.36, 0.3), Vector2(1.4, 1.4), {"patch_amount": 0.0, "moss_amount": 0.05, "lichen_amount": 0.1, "crack_amount": 0.4, "bump_strength": 0.7}],
	"slate": [P.SLATE, Color(0.35, 0.345, 0.34), Color(0.15, 0.145, 0.14), Vector2(0.36, 0.26), {"alt_color": Color(0.45, 0.5, 0.42), "alt_amount": 0.25}],
	"thatch": [P.THATCH, Color(0.57, 0.48, 0.34), Color(0.27, 0.22, 0.15), Vector2(1, 0.32), {"alt_color": Color(0.41, 0.42, 0.27), "alt_amount": 0.5}],
	# sheet copper, folded and gone green, brown where the rain runs off it
	"copper_old": [P.SHINGLES, Color(0.37, 0.47, 0.41), Color(0.2, 0.2, 0.16), Vector2(0.62, 0.85), {"alt_color": Color(0.42, 0.34, 0.25), "alt_amount": 0.32, "moss_amount": 0.15, "lichen_amount": 0.2}],
	"sod": [P.THATCH, Color(0.31, 0.35, 0.17), Color(0.17, 0.19, 0.09), Vector2(1, 0.32), {"alt_color": Color(0.42, 0.4, 0.2), "alt_amount": 0.5}],
	"old_bone": [P.PLASTER, Color(0.66, 0.58, 0.43), Color(0.42, 0.34, 0.24), Vector2(1.2, 1.2), {"patch_amount": 0.0, "grime": 0.3}],
	# ground pieces that are meshes, not the terrain (bridges, plinths, plazas)
	"bridge_cobble": [P.COBBLES, Color(0.4, 0.355, 0.3), Color(0.2, 0.18, 0.15), Vector2(0.4, 0.4), {"alt_color": Color(0.3, 0.3, 0.31), "alt_amount": 0.5}],
	"cobble": [P.COBBLES, Color(0.6, 0.56, 0.5), Color(0.33, 0.32, 0.28), Vector2(0.32, 0.32), {}],
	"flagstone": [P.FLAGSTONE, Color(0.68, 0.64, 0.57), Color(0.38, 0.36, 0.32), Vector2(1.0, 1.0), {}],
	# leaded window glass: reflects the sky by day, lamplight glows through (emission)
	"pane": [P.GLASS, Color(0.42, 0.38, 0.3), Color(0.12, 0.11, 0.1), Vector2(0.24, 0.3), {"emission_color": Color(1.0, 0.63, 0.3), "emission_energy": 0.55,
		"specular_strength": 0.8, "specular_glossiness": 96.0, "bump_strength": 0.0, "grime": 0.0, "streak_amount": 0.0, "detail_strength": 0.0, "paint_strength": 0.04}],
	"pane_cool": [P.GLASS, Color(0.55, 0.62, 0.68), Color(0.12, 0.11, 0.1), Vector2(0.24, 0.3), {"emission_color": Color(0.55, 0.72, 0.9), "emission_energy": 0.35,
		"bump_strength": 0.0, "grime": 0.0, "streak_amount": 0.0, "detail_strength": 0.0, "paint_strength": 0.04}],
	# smooth bits
	"iron": [P.PLAIN, Color(0.25, 0.232, 0.212), Color(0, 0, 0), Vector2.ONE, {"metallic": 0.6, "roughness": 0.45, "specular_strength": 0.6, "reflectivity": 0.3, "grime": 0.0}],
	"iron_rust": [P.PLAIN, Color(0.33, 0.2, 0.13), Color(0, 0, 0), Vector2.ONE, {"metallic": 0.25, "roughness": 0.8, "specular_strength": 0.2, "reflectivity": 0.05, "grime": 0.5}],
	"verdigris": [P.PLAIN, Color(0.37, 0.47, 0.40), Color(0, 0, 0), Vector2.ONE, {"metallic": 0.2, "roughness": 0.75, "specular_strength": 0.2, "reflectivity": 0.05, "grime": 0.4}],
	"bronze_old": [P.PLAIN, Color(0.235, 0.18, 0.115), Color(0, 0, 0), Vector2.ONE, {"metallic": 0.45, "roughness": 0.55, "specular_strength": 0.45, "reflectivity": 0.15, "grime": 0.35}],
	"brass": [P.PLAIN, Color(0.74, 0.59, 0.33), Color(0, 0, 0), Vector2.ONE, {"metallic": 0.7, "roughness": 0.35, "specular_strength": 0.9, "reflectivity": 0.4, "grime": 0.0}],
	"felt_sand": [P.PLAIN, Color(0.70, 0.62, 0.48), Color(0, 0, 0), Vector2.ONE, {"grime": 0.0}],      # behind weapons on show
	"felt_sage": [P.PLAIN, Color(0.52, 0.55, 0.45), Color(0, 0, 0), Vector2.ONE, {"grime": 0.0}],
	"cloth_bed": [P.PLAIN, Color(0.88, 0.84, 0.74), Color(0, 0, 0), Vector2.ONE, {"grime": 0.0}],
	"muck": [P.PLASTER, Color(0.31, 0.215, 0.12), Color(0.18, 0.12, 0.07), Vector2(0.5, 0.5), {"crack_amount": 0.0, "patch_amount": 0.0, "moss_amount": 0.0, "streak_amount": 0.0, "grime": 0.5, "bump_strength": 1.8}],
	"straw_old": [P.THATCH, Color(0.40, 0.29, 0.14), Color(0.25, 0.18, 0.09), Vector2(0.6, 0.15), {"grime": 0.2, "indoor": true}],
	"straw": [P.THATCH, Color(0.67, 0.53, 0.30), Color(0.5, 0.4, 0.2), Vector2(0.6, 0.15), {"grime": 0.0, "indoor": true}],
	"rug_red": [P.PLAIN, Color(0.6, 0.18, 0.16), Color(0, 0, 0), Vector2.ONE, {"grime": 0.0}],
	"rug_blue": [P.PLAIN, Color(0.2, 0.3, 0.5), Color(0, 0, 0), Vector2.ONE, {"grime": 0.0}],
	"rug_green": [P.PLAIN, Color(0.25, 0.42, 0.3), Color(0, 0, 0), Vector2.ONE, {"grime": 0.0}],
	"book_red": [P.PLAIN, Color(0.47, 0.17, 0.115), Color(0, 0, 0), Vector2.ONE, {"grime": 0.0, "ware": true}],
	"book_blue": [P.PLAIN, Color(0.2, 0.27, 0.35), Color(0, 0, 0), Vector2.ONE, {"grime": 0.0, "ware": true}],
	"book_green": [P.PLAIN, Color(0.26, 0.31, 0.18), Color(0, 0, 0), Vector2.ONE, {"grime": 0.0, "ware": true}],
	"parchment": [P.PLAIN, Color(0.8, 0.71, 0.53), Color(0, 0, 0), Vector2.ONE, {"grime": 0.0}],
	"mushroom_cap": [P.PLAIN, Color(0.54, 0.34, 0.25), Color(0, 0, 0), Vector2.ONE, {"grime": 0.0}],
	"mushroom_stem": [P.PLAIN, Color(0.63, 0.55, 0.43), Color(0, 0, 0), Vector2.ONE, {"grime": 0.0}],
	# wares and props (TownWares): food, hides, leather, glass, metal
	"bread": [P.PLAIN, Color(0.78, 0.59, 0.35), Color(0, 0, 0), Vector2.ONE, {"grime": 0.0}],
	"crust": [P.PLAIN, Color(0.5, 0.28, 0.13), Color(0, 0, 0), Vector2.ONE, {"grime": 0.0}],
	"flour": [P.PLAIN, Color(0.87, 0.82, 0.72), Color(0, 0, 0), Vector2.ONE, {"grime": 0.0}],
	"cheese": [P.PLAIN, Color(0.85, 0.65, 0.31), Color(0, 0, 0), Vector2.ONE, {"grime": 0.0}],
	"meat": [P.PLAIN, Color(0.6, 0.3, 0.22), Color(0, 0, 0), Vector2.ONE, {"grime": 0.0}],
	"meat_dark": [P.PLAIN, Color(0.42, 0.19, 0.135), Color(0, 0, 0), Vector2.ONE, {"grime": 0.0}],
	"apple": [P.PLAIN, Color(0.62, 0.15, 0.1), Color(0, 0, 0), Vector2.ONE, {"grime": 0.0}],
	"apple_green": [P.PLAIN, Color(0.5, 0.56, 0.2), Color(0, 0, 0), Vector2.ONE, {"grime": 0.0}],
	"garlic": [P.PLAIN, Color(0.84, 0.78, 0.68), Color(0, 0, 0), Vector2.ONE, {"grime": 0.0}],
	"stew": [P.PLAIN, Color(0.5, 0.32, 0.18), Color(0, 0, 0), Vector2.ONE, {"grime": 0.0}],
	"bone": [P.PLAIN, Color(0.78, 0.7, 0.55), Color(0, 0, 0), Vector2.ONE, {"grime": 0.0}],
	"fur": [P.PLAIN, Color(0.42, 0.29, 0.185), Color(0, 0, 0), Vector2.ONE, {"grime": 0.0}],
	"fur_pale": [P.PLAIN, Color(0.7, 0.62, 0.5), Color(0, 0, 0), Vector2.ONE, {"grime": 0.0}],
	"fur_dark": [P.PLAIN, Color(0.215, 0.17, 0.14), Color(0, 0, 0), Vector2.ONE, {"grime": 0.0}],
	"hide_worn": [P.PLAIN, Color(0.215, 0.155, 0.112), Color(0, 0, 0), Vector2.ONE, {"grime": 0.3}],      # boots that have been greased and worn for years
	"leather": [P.PLAIN, Color(0.52, 0.33, 0.19), Color(0, 0, 0), Vector2.ONE, {"grime": 0.0}],
	"leather_dark": [P.PLAIN, Color(0.33, 0.21, 0.135), Color(0, 0, 0), Vector2.ONE, {"grime": 0.0}],
	"feather": [P.PLAIN, Color(0.8, 0.75, 0.66), Color(0, 0, 0), Vector2.ONE, {"grime": 0.0}],
	"feather_red": [P.PLAIN, Color(0.55, 0.19, 0.12), Color(0, 0, 0), Vector2.ONE, {"grime": 0.0}],
	"feather_dark": [P.PLAIN, Color(0.21, 0.185, 0.17), Color(0, 0, 0), Vector2.ONE, {"grime": 0.0}],
	"sackcloth": [P.PLAIN, Color(0.66, 0.56, 0.41), Color(0, 0, 0), Vector2.ONE, {"grime": 0.0}],
	"rope_old": [P.PLAIN, Color(0.345, 0.30, 0.23), Color(0, 0, 0), Vector2.ONE, {"grime": 0.0}],
	"rope": [P.PLAIN, Color(0.62, 0.52, 0.37), Color(0, 0, 0), Vector2.ONE, {"grime": 0.0}],
	"wax": [P.PLAIN, Color(0.87, 0.79, 0.62), Color(0, 0, 0), Vector2.ONE, {"grime": 0.0}],
	"ink": [P.PLAIN, Color(0.07, 0.07, 0.09), Color(0, 0, 0), Vector2.ONE, {"grime": 0.0}],
	"glue": [P.PLAIN, Color(0.7, 0.55, 0.3), Color(0, 0, 0), Vector2.ONE, {"grime": 0.0}],
	"coal": [P.PLAIN, Color(0.16, 0.15, 0.145), Color(0, 0, 0), Vector2.ONE, {"grime": 0.0}],
	"clay": [P.PLAIN, Color(0.6, 0.35, 0.23), Color(0, 0, 0), Vector2.ONE, {"grime": 0.0}],
	"wicker": [P.THATCH, Color(0.6, 0.465, 0.29), Color(0.4, 0.3, 0.18), Vector2(0.12, 0.04), {"grime": 0.0}],
	"goods": [P.PLAIN, Color(1, 1, 1), Color(0, 0, 0), Vector2.ONE, {}],   # see GOODS
	"steel": [P.PLAIN, Color(0.56, 0.555, 0.54), Color(0, 0, 0), Vector2.ONE, {"metallic": 0.75, "roughness": 0.3, "specular_strength": 0.7, "grime": 0.0}],
	"copper": [P.PLAIN, Color(0.62, 0.33, 0.19), Color(0, 0, 0), Vector2.ONE, {"metallic": 0.7, "roughness": 0.35, "specular_strength": 0.7, "grime": 0.0}],
	"mail": [P.PLAIN, Color(0.52, 0.5, 0.47), Color(0, 0, 0), Vector2.ONE, {"metallic": 0.6, "roughness": 0.6, "specular_strength": 0.7, "grime": 0.0}],
	"glass_green": [P.PLAIN, Color(0.2, 0.34, 0.2), Color(0, 0, 0), Vector2.ONE, {"specular_strength": 1.0, "specular_glossiness": 80.0, "grime": 0.0}],
	"glass_amber": [P.PLAIN, Color(0.5, 0.29, 0.09), Color(0, 0, 0), Vector2.ONE, {"specular_strength": 1.0, "specular_glossiness": 80.0, "grime": 0.0}],
	"glass_dark": [P.PLAIN, Color(0.13, 0.12, 0.11), Color(0, 0, 0), Vector2.ONE, {"specular_strength": 1.0, "specular_glossiness": 80.0, "grime": 0.0}],
	"glass_clear": [P.PLAIN, Color(0.5, 0.54, 0.47), Color(0, 0, 0), Vector2.ONE, {"specular_strength": 1.0, "specular_glossiness": 80.0, "grime": 0.0}],
	# drawn by art/shaders/wares.gdshader (see WARES)
	"potion_red": [P.PLAIN, Color(0.62, 0.075, 0.07), Color(0, 0, 0), Vector2.ONE, {}],
	"potion_green": [P.PLAIN, Color(0.22, 0.42, 0.1), Color(0, 0, 0), Vector2.ONE, {}],
	"potion_blue": [P.PLAIN, Color(0.08, 0.24, 0.46), Color(0, 0, 0), Vector2.ONE, {}],
	"potion_amber": [P.PLAIN, Color(0.72, 0.36, 0.05), Color(0, 0, 0), Vector2.ONE, {}],
	"potion_violet": [P.PLAIN, Color(0.33, 0.12, 0.42), Color(0, 0, 0), Vector2.ONE, {}],
	"gem_red": [P.PLAIN, Color(0.66, 0.05, 0.075), Color(0, 0, 0), Vector2.ONE, {}],
	"gem_green": [P.PLAIN, Color(0.07, 0.46, 0.2), Color(0, 0, 0), Vector2.ONE, {}],
	"gem_blue": [P.PLAIN, Color(0.27, 0.45, 0.70), Color(0, 0, 0), Vector2.ONE, {}],
	"gem_violet": [P.PLAIN, Color(0.47, 0.30, 0.62), Color(0, 0, 0), Vector2.ONE, {}],
	"gem_clear": [P.PLAIN, Color(0.62, 0.72, 0.74), Color(0, 0, 0), Vector2.ONE, {}],
	"gold": [P.PLAIN, Color(0.86, 0.58, 0.19), Color(0, 0, 0), Vector2.ONE, {}],
	"paint_red": [P.PLAIN, Color(0.56, 0.25, 0.19), Color(0, 0, 0), Vector2.ONE, {}],
	"paint_blue": [P.PLAIN, Color(0.36, 0.49, 0.57), Color(0, 0, 0), Vector2.ONE, {}],
	"paint_green": [P.PLAIN, Color(0.40, 0.49, 0.35), Color(0, 0, 0), Vector2.ONE, {}],
	"paint_cream": [P.PLAIN, Color(0.74, 0.66, 0.49), Color(0, 0, 0), Vector2.ONE, {}],
	"paint_ochre": [P.PLAIN, Color(0.62, 0.41, 0.14), Color(0, 0, 0), Vector2.ONE, {}],
	# thin colour on a limewashed wall
	"fresco_red": [P.PLAIN, Color(0.66, 0.38, 0.29), Color(0, 0, 0), Vector2.ONE, {}],
	"fresco_ochre": [P.PLAIN, Color(0.78, 0.60, 0.34), Color(0, 0, 0), Vector2.ONE, {}],
	"fresco_blue": [P.PLAIN, Color(0.42, 0.51, 0.57), Color(0, 0, 0), Vector2.ONE, {}],
	"fresco_green": [P.PLAIN, Color(0.49, 0.54, 0.36), Color(0, 0, 0), Vector2.ONE, {}],
	"fresco_black": [P.PLAIN, Color(0.40, 0.33, 0.28), Color(0, 0, 0), Vector2.ONE, {}],
	"paint_black": [P.PLAIN, Color(0.1, 0.09, 0.085), Color(0, 0, 0), Vector2.ONE, {}],
}

## What each of these is made of: the kinds of art/shaders/wares.gdshader.
const WARES := {
	"stew": 0, "glue": 0, "flour": 0, "garlic": 0, "bread": 1, "crust": 1, "fur": 2, "fur_pale": 2, "fur_dark": 2, "leather": 3, "leather_dark": 3, "sackcloth": 4, "rope": 5, "rope_old": 5,
	"feather": 6, "feather_red": 6, "feather_dark": 6, "iron": 7, "iron_rust": 7, "steel": 8, "brass": 9, "copper": 10, "verdigris": 10, "mail": 11, "parchment": 12, "clay": 13, "coal": 14, "wax": 15,
	"meat": 16, "meat_dark": 16, "cheese": 17, "apple": 18, "apple_green": 18, "bone": 19, "gem_red": 20, "gem_green": 20, "gem_blue": 20, "gem_violet": 20, "gem_clear": 20,
	"glass_green": 21, "glass_amber": 21, "glass_dark": 21, "glass_clear": 21, "potion_red": 22, "potion_green": 22, "potion_blue": 22, "potion_amber": 22, "potion_violet": 22,
	"book_red": 23, "book_blue": 23, "book_green": 23, "gold": 24, "ink": 25, "wicker": 26,
	"paint_red": 27, "paint_blue": 27, "paint_green": 27, "paint_cream": 27, "paint_ochre": 27, "paint_black": 27,
	"fresco_red": 0, "fresco_ochre": 0, "fresco_blue": 0, "fresco_green": 0, "fresco_black": 0,
}

## Small goods: TownMesh.commit draws all of these as one surface ("goods") with
## the colour and the kind (WARES) in the vertices, so a shop full of wares costs
## one draw instead of thirty. Iron and gold are not here: they are also the
## bars, hinges and lamps of the building itself, which are seen from afar.
const GOODS := ["bread", "crust", "flour", "cheese", "meat", "meat_dark", "apple", "apple_green", "garlic", "stew", "bone", "fur", "fur_pale", "fur_dark", "leather", "leather_dark",
	"feather", "feather_red", "feather_dark", "sackcloth", "rope", "rope_old", "wax", "ink", "glue", "coal", "clay", "glass_green", "glass_amber", "glass_dark", "glass_clear",
	"steel", "copper", "mail", "brass", "parchment", "wicker", "book_red", "book_blue", "book_green", "gem_red", "gem_green", "gem_blue", "gem_violet", "gem_clear",
	"potion_red", "potion_green", "potion_blue", "potion_amber", "potion_violet", "paint_red", "paint_blue", "paint_green", "paint_cream", "paint_ochre", "paint_black",
	"fresco_red", "fresco_ochre", "fresco_blue", "fresco_green", "fresco_black"]
## With those, what only makes sense close up: in a mesh of its own that is
## skipped from afar (TownMesh.commit's goods_range).
const SMALL := ["woven_red", "woven_blue", "woven_green", "gold_glint", "relic"]

## field, dark, cream, accent of a woven rug (art/shaders/rug.gdshader)
const RUGS := {
	"woven_red": [Color(0.50, 0.23, 0.19), Color(0.22, 0.16, 0.16), Color(0.80, 0.70, 0.52), Color(0.30, 0.40, 0.44)],
	"woven_blue": [Color(0.25, 0.34, 0.44), Color(0.15, 0.18, 0.24), Color(0.80, 0.74, 0.60), Color(0.58, 0.32, 0.22)],
	"woven_green": [Color(0.33, 0.40, 0.28), Color(0.20, 0.20, 0.16), Color(0.82, 0.72, 0.52), Color(0.62, 0.42, 0.24)],
}

## Weathering every surface of a pattern gets unless its key says otherwise
## (see the "weathering" uniforms in town_surface.gdshader).
const PATTERN_WEATHER := {
	P.MASONRY: {"moss_amount": 0.35, "lichen_amount": 0.2, "edge_wear": 0.6},
	P.BRICK: {"moss_amount": 0.15, "edge_wear": 0.5},
	P.PLASTER: {"patch_amount": 0.6, "crack_amount": 0.7, "streak_amount": 0.6, "grime": 0.28, "moss_amount": 0.2},
	P.PLANKS: {"streak_amount": 0.2, "silver_amount": 0.45},
	P.SHINGLES: {"lichen_amount": 0.55, "moss_amount": 0.4, "streak_amount": 0.15, "grime": 0.25},
	P.SLATE: {"lichen_amount": 0.35, "crack_amount": 0.25, "streak_amount": 0.0},
	P.COBBLES: {"moss_amount": 0.55, "streak_amount": 0.0},
	P.FLAGSTONE: {"moss_amount": 0.45, "crack_amount": 0.35, "streak_amount": 0.0},
	P.THATCH: {"streak_amount": 0.0, "moss_amount": 0.2},
	P.RINGS: {"streak_amount": 0.0},
	P.PLAIN: {"streak_amount": 0.0, "detail_strength": 0.0},
}

## Indoor and furniture surfaces stay clean: no moss, rain or patches.
const INDOOR := {"silver_amount": 0.0, "moss_amount": 0.0, "lichen_amount": 0.0, "streak_amount": 0.0, "patch_amount": 0.0, "crack_amount": 0.15}

## Glowing things: key -> [colour, energy]. Magic and fire only (style rule 8),
## plus warm window light.
const GLOWS := {
	"window": [Color(1.0, 0.72, 0.38), 1.4],
	"fire": [Color(1.0, 0.5, 0.15), 4.0],
	"candle": [Color(1.0, 0.78, 0.45), 3.0],
	"rune": [Color(0.45, 0.78, 1.0), 3.0],
	"crystal": [Color(0.45, 0.85, 1.0), 2.2],
	"relic": [Color(0.7, 0.4, 1.0), 2.6],
	"portal": [Color(0.55, 0.38, 1.0), 3.0],
	"rune_old": [Color(0.42, 0.66, 0.92), 1.25],
	"rune_lit": [Color(0.38, 0.70, 0.95), 2.0],
	"spring": [Color(0.35, 0.95, 0.85), 2.2],
	"mushroom_glow": [Color(0.62, 0.80, 0.66), 0.9],
	"lantern": [Color(1.0, 0.7, 0.35), 2.2],
	"lantern_paper": [Color(0.96, 0.70, 0.44), 0.95],
	"lantern_blue": [Color(0.5, 0.7, 1.0), 2.4],
	"lantern_rose": [Color(1.0, 0.55, 0.65), 2.2],
	"gold_glint": [Color(1.0, 0.82, 0.4), 1.0],
}

## Cloth: key -> [colour, trim colour]
const CLOTHS := {
	"cloth_red": [Color(0.68, 0.18, 0.15), Color(0.85, 0.66, 0.3)],
	"cloth_crimson": [Color(0.55, 0.08, 0.12), Color(0.85, 0.66, 0.3)],
	"cloth_blue": [Color(0.2, 0.38, 0.62), Color(0.92, 0.88, 0.78)],
	"cloth_purple": [Color(0.45, 0.24, 0.56), Color(0.85, 0.66, 0.3)],
	"cloth_gold": [Color(0.82, 0.63, 0.25), Color(0.55, 0.08, 0.12)],
	"cloth_green": [Color(0.26, 0.5, 0.3), Color(0.92, 0.88, 0.78)],
	"cloth_teal": [Color(0.17, 0.52, 0.5), Color(0.92, 0.88, 0.78)],
	"cloth_cream": [Color(0.9, 0.85, 0.72), Color(0.6, 0.2, 0.16)],
	"cloth_rose": [Color(0.86, 0.5, 0.55), Color(0.92, 0.88, 0.78)],
	"cloth_orange": [Color(0.88, 0.48, 0.2), Color(0.92, 0.88, 0.78)],
	"cloth_rust": [Color(0.60, 0.33, 0.20), Color(0.86, 0.78, 0.6)],
	"cloth_moss": [Color(0.46, 0.50, 0.32), Color(0.86, 0.78, 0.6)],
	"cloth_slate": [Color(0.41, 0.49, 0.56), Color(0.86, 0.8, 0.68)],
	"cloth_oat": [Color(0.76, 0.68, 0.53), Color(0.55, 0.3, 0.2)],
	"cloth_brown": [Color(0.52, 0.40, 0.29), Color(0.8, 0.68, 0.48)],
	"cloth_wine": [Color(0.52, 0.26, 0.26), Color(0.8, 0.66, 0.42)],
	"cloth_deep_slate": [Color(0.17, 0.24, 0.33), Color(0.62, 0.55, 0.42)],      # worn quilts that lie in the sun
	"cloth_deep_moss": [Color(0.22, 0.27, 0.13), Color(0.62, 0.55, 0.42)],
	"cloth_deep_wine": [Color(0.34, 0.11, 0.12), Color(0.62, 0.50, 0.32)],
	"cloth_deep_rust": [Color(0.42, 0.18, 0.09), Color(0.62, 0.55, 0.42)],
	"cloth_deep_brown": [Color(0.29, 0.19, 0.12), Color(0.60, 0.48, 0.32)],
	"cloth_stripe": [Color(0.86, 0.8, 0.66), Color(0.68, 0.18, 0.15)],
	"minster_cloth": [Color(0.36, 0.13, 0.12), Color(0.56, 0.45, 0.27)],
	"cloth_gauze": [Color(0.97, 0.95, 0.93), Color(0.95, 0.82, 0.86)],
}

const FOLIAGE := {
	"leaf": [Color(0.33, 0.52, 0.22), Color(0.66, 0.74, 0.32)],
	"leaf_dark": [Color(0.22, 0.4, 0.22), Color(0.45, 0.6, 0.3)],
	"leaf_blossom": [Color(0.86, 0.55, 0.66), Color(1.0, 0.85, 0.9)],
	"leaf_autumn": [Color(0.75, 0.42, 0.18), Color(0.95, 0.72, 0.3)],
	"leaf_gold": [Color(0.78, 0.62, 0.22), Color(0.98, 0.88, 0.45)],
	"leaf_brown": [Color(0.27, 0.15, 0.075), Color(0.50, 0.29, 0.13)],
	"leaf_silver": [Color(0.5, 0.62, 0.55), Color(0.8, 0.9, 0.85)],
	"ivy": [Color(0.24, 0.42, 0.2), Color(0.42, 0.6, 0.28)],
	"ivy_old": [Color(0.09, 0.17, 0.08), Color(0.17, 0.27, 0.10)],
	"hedge": [Color(0.26, 0.44, 0.22), Color(0.5, 0.62, 0.3)],
}

## Straw laid by hand, every strand of it (art/shaders/straw.gdshader)
const STRAWS := {
	"hand_straw": {},
	"hand_straw_in": {"soot": 0.35, "moss": 0.0, "fresh": Color(0.42, 0.33, 0.19), "old": Color(0.30, 0.25, 0.17)},      # seen from under the roof
	"hand_reed": {"moss": 0.1, "fresh": Color(0.45, 0.33, 0.31), "old": Color(0.35, 0.33, 0.33), "dark": Color(0.15, 0.12, 0.12)},      # flag reed in the rick
	"hand_hay": {"moss": 0.0, "fresh": Color(0.50, 0.52, 0.30), "old": Color(0.47, 0.41, 0.27), "dark": Color(0.20, 0.19, 0.11)},      # herbs hung up to dry
	"hand_straw_new": {"moss": 0.0, "fresh": Color(0.68, 0.54, 0.29), "old": Color(0.52, 0.43, 0.27)},      # this year's
}

## What the farms outside the town are made of (art/shaders/croft.gdshader): [kind, colour]
const CROFT := {
	"byre_wash": [0, Color(0.60, 0.53, 0.42)], "croft_wash": [0, Color(0.80, 0.715, 0.575)], "clay_daub": [1, Color(0.40, 0.325, 0.235)], "earth_floor": [2, Color(0.54, 0.40, 0.265)],
	"field_stone": [3, Color(0.5, 0.5, 0.5)], "house_stone": [3, Color(0.42, 0.395, 0.36)], "tilled": [7, Color(0.27, 0.19, 0.125)], "hessian": [4, Color(0.66, 0.54, 0.385)], "old_sail": [8, Color(0.58, 0.515, 0.405)], "roof_moss": [5, Color(0.42, 0.50, 0.26)], "mound_turf": [6, Color(0.55, 0.52, 0.32)],
}

## last year's flag reed, gone to hay: pale, in the furrows (firewood.gdshader)
const REEDS := {
	"reed_mauve": [Color(0.41, 0.31, 0.275), Color(0.25, 0.185, 0.165)],
	"reed_brown": [Color(0.37, 0.275, 0.175), Color(0.225, 0.16, 0.105)],
	"reed_grey": [Color(0.415, 0.375, 0.325), Color(0.26, 0.235, 0.205)],
}

const WEATHERED := {
	"weathered": {},
	"weathered_dark": {"core": Color(0.30, 0.205, 0.14), "silver": Color(0.40, 0.365, 0.32), "age": 0.85},
	"weathered_new": {"core": Color(0.47, 0.36, 0.245), "silver": Color(0.52, 0.475, 0.40), "age": 0.6},      # put in a few winters ago
	"house_wood": {"core": Color(0.40, 0.285, 0.18), "silver": Color(0.43, 0.34, 0.235), "algae": Color(0.17, 0.125, 0.085), "moss": Color(0.10, 0.075, 0.052), "age": 0.28},      # handled, scrubbed and smoked for three lifetimes (steading.gd)
	"house_wood_dark": {"core": Color(0.24, 0.165, 0.11), "silver": Color(0.285, 0.215, 0.15), "algae": Color(0.11, 0.08, 0.055), "moss": Color(0.075, 0.055, 0.04), "age": 0.28},
	"cabin_wood": {"core": Color(0.455, 0.38, 0.295), "silver": Color(0.52, 0.47, 0.395), "algae": Color(0.25, 0.20, 0.145), "moss": Color(0.16, 0.125, 0.09), "age": 0.29},      # the same in a home with windows (home_bits.gd)
	"cabin_wood_dark": {"core": Color(0.33, 0.27, 0.21), "silver": Color(0.41, 0.365, 0.305), "algae": Color(0.18, 0.14, 0.10), "moss": Color(0.12, 0.09, 0.065), "age": 0.29},
	"cabin_wall": {"core": Color(0.50, 0.455, 0.385), "silver": Color(0.55, 0.52, 0.465), "algae": Color(0.29, 0.255, 0.20), "moss": Color(0.19, 0.16, 0.12), "age": 0.29, "paint": Color(0.60, 0.565, 0.48, 0.66)},      # never walked on, and limewashed every spring until the lime ran out
	"weathered_green": {"paint": Color(0.155, 0.225, 0.185, 0.86)},
	"weathered_red": {"paint": Color(0.33, 0.125, 0.095, 0.9)},
}

## The stones and the iron of a poor hearth (home_bits.gd; hearth_stone.gdshader says what each kind is).
const HEARTHS := {
	"fieldstone": {"tone": Color(0.410, 0.371, 0.319), "other": Color(0.382, 0.371, 0.359)},
	"fieldstone_dark": {"tone": Color(0.359, 0.328, 0.294), "other": Color(0.342, 0.328, 0.321)},
	"fieldstone_pale": {"tone": Color(0.467, 0.427, 0.365), "other": Color(0.439, 0.416, 0.376)},
	"fieldstone_sooty": {"tone": Color(0.376, 0.336, 0.291), "soot": 0.38},
	"wallstone": {"tone": Color(0.455, 0.425, 0.375), "other": Color(0.395, 0.400, 0.395), "grown": 0.85},      # the foot of a house (hull_home.gd)
	"wallstone_dark": {"tone": Color(0.375, 0.352, 0.318), "other": Color(0.335, 0.338, 0.335), "grown": 0.9},
	"wallstone_pale": {"tone": Color(0.520, 0.480, 0.410), "other": Color(0.475, 0.460, 0.420), "grown": 0.7},
	"wallstone_low": {"tone": Color(0.375, 0.345, 0.300), "other": Color(0.335, 0.330, 0.315), "grown": 1.0, "mud": 0.55},
	"wallstone_top": {"tone": Color(0.400, 0.372, 0.330), "other": Color(0.355, 0.352, 0.345)},      # its back shows indoors: nothing grows on it
	"clay_joint": {"kind": 1, "tone": Color(0.300, 0.258, 0.205)},
	"cast_iron": {"kind": 2, "tone": Color(0.190, 0.180, 0.172), "other": Color(0.27, 0.155, 0.095)},
	"cast_rust": {"kind": 3, "tone": Color(0.225, 0.180, 0.150), "other": Color(0.31, 0.205, 0.135)},
	"tyre_rust": {"kind": 3, "tone": Color(0.42, 0.30, 0.22), "other": Color(0.52, 0.33, 0.20)},      # out of doors, where its dark side faces you
}

static var _cache := {}


static func get_mat(key: String) -> Material:
	if _cache.has(key):
		return _cache[key]
	var m: Material
	if key in ["walls", "paving", "setts"]:
		m = _many(key)
	elif key == "goods" or key == "metals" or WARES.has(key):
		m = ShaderMaterial.new()
		m.shader = load("res://art/shaders/wares.gdshader")
		m.set_shader_parameter("specular_strength", 0.75)
		m.set_shader_parameter("specular_glossiness", 60.0)
		m.set_shader_parameter("rim_strength", 0.1)
		if WARES.has(key):
			m.set_shader_parameter("solo", WARES[key])
			m.set_shader_parameter("solo_color", SURFACES[key][1])
	elif ROCKS.has(key):
		m = OutpostRock.look(ROCKS[key])
	elif SURFACES.has(key):
		m = _surface(SURFACES[key])
	elif is_cut(key):
		m = _surface(_cut_of(key.trim_suffix("_cut")))
	elif key == "canvas":       # the market's old cloth, its dye in the vertices (MarketStall)
		var cm := ShaderMaterial.new()
		cm.shader = load("res://art/shaders/market_cloth.gdshader")
		cm.set_shader_parameter("translucency", 0.55)
		cm.set_shader_parameter("translucency_color", Color(1.0, 0.86, 0.62))
		cm.set_shader_parameter("rim_strength", 0.08)
		m = cm
	elif key == "pottery":
		var pm := ShaderMaterial.new()
		pm.shader = load("res://art/shaders/pottery.gdshader")
		pm.set_shader_parameter("motifs", load("res://art/textures/stone/pottery_motifs.png"))
		m = pm
	elif key == "door":
		var om := ShaderMaterial.new()
		om.shader = load("res://art/shaders/door.gdshader")
		om.set_shader_parameter("specular_strength", 0.7)
		om.set_shader_parameter("specular_glossiness", 34.0)
		for k in ["motifs", "bands"]:
			om.set_shader_parameter(k, load("res://art/textures/doors/%s.png" % k))
		m = om
	elif key == "drystone":
		var dm := ShaderMaterial.new()
		dm.shader = load("res://art/shaders/drystone.gdshader")
		for k in ["face_relief", "face_paint"]:
			dm.set_shader_parameter(k, load("res://art/textures/stone/%s.png" % STONE[k]))
		m = dm
	elif key.begins_with("lantern") and GLOWS.has(key):
		var sm := ShaderMaterial.new()
		sm.shader = load("res://art/shaders/lantern_glass.gdshader")
		sm.set_shader_parameter("emission_color", GLOWS[key][0])
		sm.set_shader_parameter("emission_energy", GLOWS[key][1])
		m = sm
	elif GLOWS.has(key):
		var g: Array = GLOWS[key]
		m = ArtStyle.glow(g[0], g[1])
	elif CLOTHS.has(key):
		var c: Array = CLOTHS[key]
		m = ArtStyle.cloth(c[0], c[1], {"trim_width": 0.08, "flutter": 0.0})
	elif FOLIAGE.has(key):
		var f: Array = FOLIAGE[key]
		m = ArtStyle.foliage(f[0], f[1], {"translucency": 0.5, "tip_height": 9.0, "wind_strength": 0.03, "sphere_normals": 0.0})
	elif RUGS.has(key):
		var rm := ShaderMaterial.new()
		rm.shader = load("res://art/shaders/rug.gdshader")
		for i in 4:
			rm.set_shader_parameter(["field", "dark", "cream", "accent"][i], RUGS[key][i])
		m = rm
	elif key == "water":
		m = load("res://art/materials/water_lake.tres")
	elif key == "well_shaft":
		m = ShaderMaterial.new()
		m.shader = load("res://art/shaders/well_shaft.gdshader")
		m.set_shader_parameter("face_paint", load("res://art/textures/stone/face_paint.png"))
	elif key == "stream":
		# the lake's water for a brook three metres wide
		m = (load("res://art/materials/water_lake.tres") as ShaderMaterial).duplicate()
		m.set_shader_parameter("foam_width", 0.16)
		m.set_shader_parameter("wave_scale", 2.6)
		m.set_shader_parameter("wave_strength", 0.8)
		brook(m)
	elif key == "still":
		# a pool no wind reaches: dark, and as smooth as glass
		m = (load("res://art/materials/water_lake.tres") as ShaderMaterial).duplicate()
		m.set_shader_parameter("foam_width", 0.05)
		m.set_shader_parameter("wave_scale", 0.7)
		m.set_shader_parameter("wave_strength", 0.10)
		m.set_shader_parameter("mirror", 1.0)
		m.set_shader_parameter("sparkle", 0.0)
		m.set_shader_parameter("foam_amount", 0.0)
		m.set_shader_parameter("depth_range", 1.0)
		m.set_shader_parameter("roughness", 0.03)
		m.set_shader_parameter("shallow_color", Color(0.10, 0.20, 0.17))
		m.set_shader_parameter("deep_color", Color(0.015, 0.045, 0.05))
	elif key in ["stained_glass", "stained_light", "bath_water", "bath_steam", "land_map", "spill", "splash", "rapid"]:
		var gm := ShaderMaterial.new()
		gm.shader = load("res://art/shaders/%s.gdshader" % key)
		if key in ["spill", "splash", "rapid"]:
			gm.render_priority = 1      # after the pool it falls into, which would cover it
		elif key == "bath_water":
			for sheet: String in ["koi_paint", "koi_relief", "glaze"]:
				gm.set_shader_parameter(sheet, load("res://art/textures/bath/%s.png" % sheet))
		m = gm
	elif key == "still_water":
		# a bath or a trough: knee deep, green-blue, hardly a ripple
		m = (load("res://art/materials/water_lake.tres") as ShaderMaterial).duplicate()
		m.set_shader_parameter("foam_width", 0.03)
		m.set_shader_parameter("wave_scale", 1.6)
		m.set_shader_parameter("wave_strength", 0.25)
		m.set_shader_parameter("depth_range", 1.3)
	elif key == "flame":
		m = flame_material(Color(1.0, 0.42, 0.1))
	elif key in ["heart_bells", "heart_core", "heart_petal", "heart_bark"]:
		var hm := ShaderMaterial.new()
		hm.shader = load("res://art/shaders/%s.gdshader" % key)
		# read by DayNight, which dims these by day
		hm.set_shader_parameter("emission_color", Color(1.0, 0.72, 0.5))
		hm.set_shader_parameter("emission_energy", 1.0)
		m = hm
	elif key in ["great_bark", "glowcap"]:
		var sm := ShaderMaterial.new()
		sm.shader = load("res://art/shaders/%s.gdshader" % key)
		m = sm
	elif key in ["mushroom_pale", "mushroom_parasol"]:      # round the Moonwell; the house under one
		var pm := ShaderMaterial.new()
		pm.shader = load("res://art/shaders/fungus.gdshader")
		if key == "mushroom_pale":
			pm.set_shader_parameter("kinds", 1.0)
			pm.set_shader_parameter("scale", 0.5)
		else:
			pm.set_shader_parameter("scale", 2.4)
			pm.set_shader_parameter("gills", 3.2)
			pm.set_shader_parameter("glow", Color(0.62, 0.42, 0.2))
			pm.set_shader_parameter("glow_strength", 0.45)
		m = pm
	elif WEATHERED.has(key):      # TownMesh.weather()
		var wm := ShaderMaterial.new()
		wm.shader = load("res://art/shaders/weathered_wood.gdshader")
		for k: String in WEATHERED[key]:
			wm.set_shader_parameter(k, WEATHERED[key][k])
		m = wm
	elif HEARTHS.has(key):
		m = ShaderMaterial.new()
		m.shader = load("res://art/shaders/hearth_stone.gdshader")
		m.set_shader_parameter("band_softness", 0.45)      # by lamplight a hard line between lit and unlit ran over every stone in yellow flakes
		m.set_shader_parameter("band_jitter", 0.02)
		m.set_shader_parameter("band_offset", 0.15)
		for k: String in HEARTHS[key]:
			m.set_shader_parameter(k, HEARTHS[key][k])
	elif STRAWS.has(key):      # straw_roof.gd
		var hm := ShaderMaterial.new()
		hm.shader = load("res://art/shaders/straw.gdshader")
		for k: String in STRAWS[key]:
			hm.set_shader_parameter(k, STRAWS[key][k])
		m = hm
	elif CROFT.has(key):      # steading.gd
		var cm := ShaderMaterial.new()
		cm.shader = load("res://art/shaders/%s.gdshader" % ("roof_moss" if key in ["roof_moss", "mound_turf"] else "croft"))
		if key == "mound_turf":
			cm.set_shader_parameter("layer", 0.0)
			cm.set_shader_parameter("tile", 1.5)
			cm.set_shader_parameter("banks", true)
			cm.set_shader_parameter("dead", Color(0.76, 0.64, 0.42))
		cm.set_shader_parameter("kind", CROFT[key][0])
		cm.set_shader_parameter("tone", CROFT[key][1])
		cm.set_shader_parameter("beasts", 1.0 if key == "byre_wash" else 0.0)
		if key == "house_stone":      # (indoors nothing grows on it)
			cm.set_shader_parameter("moss", 0.0)
		cm.set_shader_parameter("albedo_height", load(NatureMats.TERRAIN_ALB))
		cm.set_shader_parameter("normal_rough", load(NatureMats.TERRAIN_NRM))
		cm.set_shader_parameter("noise_tex", BeyondTerrainTex.noise_texture())
		m = cm
	elif key in ["log_end", "log_end_split", "log_end_stack"]:      # a trunk's sawn face (Kit.trunk); this winter's firewood, still pale
		var lm := ShaderMaterial.new()
		lm.shader = load("res://art/shaders/log_end.gdshader")
		if key != "log_end":
			lm.set_shader_parameter("bold", 1.0)
		if key == "log_end_stack":      # a season in the stack
			for e: Array in [["heart", Color(0.37, 0.26, 0.165)], ["sap", Color(0.54, 0.435, 0.31)], ["grey", Color(0.42, 0.385, 0.33)]]:
				lm.set_shader_parameter(e[0], e[1])
		elif key == "log_end_split":
			for e: Array in [["heart", Color(0.50, 0.35, 0.22)], ["sap", Color(0.69, 0.565, 0.40)], ["grey", Color(0.50, 0.455, 0.385)]]:
				lm.set_shader_parameter(e[0], e[1])
		m = lm
	elif key in ["log_bark", "log_cleft"]:      # firewood: outside, and where the axe went through
		m = ShaderMaterial.new()
		m.shader = load("res://art/shaders/firewood.gdshader")
		m.set_shader_parameter("bark", 1.0 if key == "log_bark" else 0.0)
	elif REEDS.has(key):
		m = ShaderMaterial.new()
		m.shader = load("res://art/shaders/firewood.gdshader")
		for e: Array in [["bark", 0.0], ["stalk", 1.0], ["pale", REEDS[key][0]], ["deep", REEDS[key][1]]]:
			m.set_shader_parameter(e[0], e[1])
	elif key in ["bark", "bark_pale", "bark_felled"]:
		# the Heart Tree's bark, on smaller limbs
		var bm := ShaderMaterial.new()
		bm.shader = load("res://art/shaders/great_bark.gdshader")
		bm.set_shader_parameter("swell", 0.0)
		bm.set_shader_parameter("moss_low", 0.08)
		if key == "bark_felled":      # brought in this season: hardly any moss on it yet
			for e: Array in [["moss_low", -0.22], ["moss_most", 0.5], ["wander", 0.22], ["fineness", 1.5]]:
				bm.set_shader_parameter(e[0], e[1])
		if key == "bark_pale":
			bm.set_shader_parameter("furrow", Color(0.27, 0.25, 0.23))
			bm.set_shader_parameter("plate_a", Color(0.60, 0.57, 0.52))
			bm.set_shader_parameter("plate_b", Color(0.70, 0.67, 0.61))
		m = bm
	elif key in ["gem_lit", "gem_lit_violet"]:
		# a magic stone: dark at the edges, its light held deep inside
		m = load("res://scripts/outpost/town/shrine.gd").crystal_material(1.5 if key == "gem_lit" else 2.1, false)
		m.set_shader_parameter("level", 0.6)
		m.set_shader_parameter("inner_scale", 3.2 if key == "gem_lit" else 1.6)
		var hues: Array = {"gem_lit": [Color(0.05, 0.17, 0.33), Color(0.20, 0.49, 0.66), Color(0.68, 0.88, 0.92)],
			"gem_lit_violet": [Color(0.15, 0.07, 0.29), Color(0.42, 0.27, 0.62), Color(0.84, 0.72, 0.93)]}[key]
		for i in 3:
			m.set_shader_parameter(["deep", "body", "bright"][i], hues[i])
	elif key == "crystal":
		m = load("res://scripts/outpost/town/shrine.gd").crystal_material(0.8, false)
	elif key == "void":
		m = ArtStyle.toon(Color(0.05, 0.04, 0.06), {"rim_strength": 0.0})
	else:
		m = OutpostKit.mat(key)
	_cache[key] = m
	return m


## Clear water over stones: brown-green in the shallows, dark where it is deep.
static func brook(m: ShaderMaterial) -> void:
	m.set_shader_parameter("depth_range", 2.2)
	m.set_shader_parameter("shallow_color", Color(0.2, 0.33, 0.27))
	m.set_shader_parameter("deep_color", Color(0.03, 0.085, 0.085))
	m.set_shader_parameter("absorption", Vector3(0.42, 0.17, 0.2))
	m.set_shader_parameter("scatter", 0.2)


## A plant dye after some summers outdoors.
static func old_dye(c: Color) -> Color:
	var v := c.get_luminance()
	return c.lerp(Color(v * 1.08, v, v * 0.86), 0.44).darkened(0.05)


## The dye of any cloth key, as the vertices of "canvas" carry it.
static func dye(key: String) -> Color:
	var c := Color(0.56, 0.465, 0.33)
	if CLOTHS.has(key):
		c = old_dye(CLOTHS[key][0]).lightened(0.13)      # (a room at noon still shows what colour the curtains were)
	elif key.begins_with("fresh_") and CLOTHS.has(key.replace("fresh_", "cloth_")):      # kept indoors, still as the dyer left it
		c = CLOTHS[key.replace("fresh_", "cloth_")][0]
		c = c.lerp(Color(c.get_luminance(), c.get_luminance(), c.get_luminance()), 0.10).lightened(0.04)
	elif SURFACES.has(key):
		c = SURFACES[key][1]
	c = c.srgb_to_linear()
	c.a = 1.0
	return c


## The colour a ware's vertices carry, with what it is made of in the alpha.
static func ware_color(key: String) -> Color:
	var c := (SURFACES[key][1] as Color).srgb_to_linear()
	c.a = (WARES.get(key, 0) + 0.5) / 32.0
	return c


static func flame_material(tint: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://art/shaders/flame.gdshader")
	m.set_shader_parameter("tint", tint)
	return m


## Paint and tile that has stood in the weather for a few hundred years: the hue
## survives, the brightness does not.
static func _aged(c: Color) -> Color:
	var v := c.get_luminance()
	var dust := Color(v * 1.04, v * 0.98, v * 0.88)
	return c.lerp(dust, 0.42).darkened(0.14)


static func _surface(d: Array) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SURFACE
	var p := _params(d)
	for k: String in p:
		m.set_shader_parameter(k, p[k])
	carve(m, d)
	return m


## A row of SURFACES as town_surface.gdshader's uniforms.
static func _params(d: Array) -> Dictionary:
	var old: bool = d[0] in [P.PLASTER, P.SHINGLES, P.BRICK] and not d[4].get("indoor", false)
	var p := {"pattern": d[0], "base_color": _aged(d[1]) if old else d[1], "gap_color": d[2], "tile_size": d[3]}
	p.merge(PATTERN_WEATHER.get(d[0], {}), true)
	if d[4].get("indoor", false):
		p["lived_in"] = true
		p.merge(INDOOR, true)
	p.merge(d[4], true)
	p.erase("indoor")
	return p


## A single dressed block (TownMesh.hewn) of the same stone as the wall `key`.
static func _cut_of(key: String) -> Array:
	var b: Array = SURFACES[key]
	var opts: Dictionary = (b[4] as Dictionary).duplicate()
	opts.merge({"moss_amount": 0.3, "lichen_amount": 0.25, "crack_amount": 0.0, "tint_variation": 0.2, "edge_wear": 0.6})
	return [P.BLOCK, b[1], b[2], Vector2(1, 0.75 + b[3].y * 0.9), opts]


# ------------------------------------------------------ many looks in one draw

## Materials that hold many of the surfaces above at once, so a house costs three or four draws and not twenty.
## The vertices say which one they are (look_color); town_surfaces.gdshader reads the rest from a table.
## Stone floors and cobbles have carved sheets of their own, so they stay apart. "metals" is the wares' shader,
## which has always worked that way, for what is seen from afar (GOODS are not).
const ROCKS := {"boulder": "boulder", "river_stone": "stream"}      # natural stones: photographed (OutpostRock)
const JOINED := ["walls", "paving", "setts", "metals"]
static var _rows := {}      # key -> its row in the table


## Which of JOINED (or "goods") the surface `key` is drawn with; "" for one drawn by itself.
static func joined(key: String) -> String:
	if WARES.has(key):
		return "goods" if key in GOODS else "metals"
	var k := _row_key(key)
	if k == "":
		return ""
	match SURFACES[key][0] if SURFACES.has(key) else P.BLOCK:
		P.FLAGSTONE: return "paving"
		P.COBBLES: return "setts"
	return "walls"


## `key` if it has a row in the table, else "". Glass keeps its hours in the vertex colours, and a polished
## thing its highlight in the material: they stay as they are.
static func _row_key(key: String) -> String:
	if _rows.is_empty():
		var rows := {}
		for k: String in SURFACES:
			var d: Array = SURFACES[k]
			if d[0] == P.GLASS or WARES.has(k) or ROCKS.has(k) or k == "goods" or d[4].has("specular_strength") or d[4].has("emission_energy"):
				continue
			rows[k] = rows.size()
			if d[0] in [P.MASONRY, P.BLOCK, P.FLAGSTONE, P.COBBLES, P.BRICK]:
				rows[k + "_cut"] = rows.size()
		assert(rows.size() <= 256)
		_rows = rows
	return key if _rows.has(key) else ""


## What the vertices of the surface `key` carry when it is drawn with others.
static func look_color(key: String) -> Color:
	return ware_color(key) if WARES.has(key) else Color(1, 1, 1, _rows[key] / 255.0)


static func _many(name: String) -> ShaderMaterial:
	if _table == null:
		_table = _make_table()
	var m := ShaderMaterial.new()
	m.shader = preload("res://scenes/outpost/materials/town_surfaces.gdshader")
	m.set_shader_parameter("looks", _table)
	carve(m, [{"walls": P.MASONRY, "paving": P.FLAGSTONE, "setts": P.COBBLES}[name], null, null, Vector2.ONE])
	return m


static var _table: ImageTexture

## One row for each look: see the defines at the top of town_surface.gdshaderinc.
static func _make_table() -> ImageTexture:
	const USUAL := {"gap_width": 0.08, "tint_variation": 0.14, "alt_color": Color(0.55, 0.6, 0.35), "alt_amount": 0.0, "bump_strength": 1.0, "grime": 0.12, "sheet": 12.0,
		"detail_strength": 0.55, "edge_wear": 0.5, "moss_amount": 0.0, "lichen_amount": 0.0, "streak_amount": 0.25, "patch_amount": 0.0, "silver_amount": 0.0, "crack_amount": 0.0,
		"metallic": 0.0, "roughness": 1.0, "reflectivity": 0.0, "paint_strength": 0.1}      # as in the shader
	_row_key("")
	# what a source_color uniform turns into: OpenGL reckons with the colours as they are
	var plain := RenderingServer.get_current_rendering_method() == "gl_compatibility"
	var ink := func(c: Color) -> Color: return c if plain else c.srgb_to_linear()
	var im := Image.create_empty(8, 256, false, Image.FORMAT_RGBAF)
	for key: String in _rows:
		var d: Array = SURFACES[key] if SURFACES.has(key) else _cut_of(key.trim_suffix("_cut"))
		var p := USUAL.duplicate()
		p.merge(_params(d), true)
		if PAVED.has(d[0]):
			p["sheet"] = PAVED[d[0]][1]
		var row: int = _rows[key]
		var put := func(x: int, c: Color, a: float) -> void: im.set_pixel(x, row, Color(c.r, c.g, c.b, a))
		var carved: bool = d[0] in CARVED and d[3].x <= 10.0
		put.call(0, ink.call(p.base_color), float(p.pattern))
		put.call(1, ink.call(p.gap_color), p.gap_width)
		put.call(2, Color(p.tile_size.x, p.tile_size.y, p.sheet), float(int(p.get("lived_in", false)) + 2 * int(carved) + 4 * int(p.get("slab", false)) + 8 * int(p.get("ware", false))))
		put.call(3, ink.call(p.alt_color), p.alt_amount)
		put.call(4, Color(p.tint_variation, p.bump_strength, p.grime), p.detail_strength)
		put.call(5, Color(p.edge_wear, p.moss_amount, p.lichen_amount), p.streak_amount)
		put.call(6, Color(p.patch_amount, p.silver_amount, p.crack_amount), p.paint_strength)
		put.call(7, Color(p.metallic, p.roughness, p.reflectivity), 0.0)
	return ImageTexture.create_from_image(im)


const CARVED := [P.BLOCK, P.FLAGSTONE, P.COBBLES, P.MASONRY]
const STONE := {"stone_relief": "wall_relief", "stone_paint": "wall_paint", "face_relief": "face_relief", "face_paint": "face_paint"}
## Floors read a sheet of their own: [name, how many tiles it is wide].
const PAVED := {P.FLAGSTONE: ["pave", 8.0], P.COBBLES: ["cobble", 12.0]}


## Gives stone its hand-carved sheets (tools/sculpt/stonework.py). Also used by
## BeyondMats and SecretMats. Courses of 30 m (column drums) keep their drawn joints and take only the face.
static func carve(m: ShaderMaterial, d: Array) -> void:
	if not d[0] in CARVED:
		return
	m.set_shader_parameter("hewn", d[3].x <= 10.0)
	for k in STONE:
		m.set_shader_parameter(k, load("res://art/textures/stone/%s.png" % STONE[k]))
	if PAVED.has(d[0]):
		m.set_shader_parameter("sheet", PAVED[d[0]][1])
		m.set_shader_parameter("stone_relief", load("res://art/textures/stone/%s_relief.png" % PAVED[d[0]][0]))
		m.set_shader_parameter("stone_paint", load("res://art/textures/stone/%s_paint.png" % PAVED[d[0]][0]))


## Wooden surfaces whose grain should follow a beam or post (see TownMesh.box).
static func is_grain(key: String) -> bool:
	return WEATHERED.has(key) or SURFACES.has(key) and SURFACES[key][0] == P.PLANKS and not key.begins_with("boards") and not key.begins_with("floor")


static func is_cut(key: String) -> bool:
	return key.ends_with("_cut") and SURFACES.has(key.trim_suffix("_cut"))


static func is_glow(key: String) -> bool:
	return GLOWS.has(key)
