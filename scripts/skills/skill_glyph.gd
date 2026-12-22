class_name SkillGlyph
extends RefCounted
## Each skill's sign, in the tree and on the ability bar: a small picture of
## what it does (a boot for the step, a drop for the well, a fang for the bite).
## Inside one tree no two skills share a picture. SIGNS says who gets which;
## _shape draws them in a box of -1..1, y down. New skill: give it a line in
## SIGNS (tests/skills_test.gd asks for it).

const SIGNS := {
	# Blade & Hammer
	"martial_edge": "sword", "martial_weight": "hammer", "martial_riposte": "cross_swords", "martial_crossbow": "bow", "martial_sunder": "shield_split",
	"martial_flurry": "slashes", "martial_hold": "sword_ring", "martial_wake": "sweep", "martial_sidestep": "boot", "martial_headsman": "axe",
	"martial_press": "fist", "oath_unshielded": "heart", "oath_stone": "wall", "oath_hunter": "skull",
	# Staff & Wand
	"arcane_spark": "spark", "arcane_channel": "whirl", "arcane_ward": "hand", "arcane_glyph": "rune", "arcane_lance": "vessel", "arcane_mirror": "mirror",
	"arcane_starfall": "comet", "arcane_leap": "bolt", "arcane_cold": "snow", "arcane_kindling": "flame", "arcane_unbroken": "eye",
	"oath_ash": "embers", "oath_echo": "rings", "oath_pool": "drop",
	# Wanderer
	"wander_pack": "bag", "wander_foot": "boot", "wander_haggle": "coin", "wander_sense": "compass", "wander_scavenge": "hand", "wander_quiet": "bandage",
	"wander_last": "wind", "wander_fresh": "eye", "wander_whisper": "stones", "wander_hardened": "shield", "wander_moon": "moon",
	"oath_road": "road", "oath_hoard": "crown", "oath_night": "star",
	# Voidborn
	"shadow_veilstep": "boot", "shadow_hollow_step": "whirl", "shadow_fading_form": "ghost", "shadow_smoke_hem": "cloud", "shadow_ghost_stride": "wind",
	"shadow_shadowtide": "wave", "shadow_the_unlit": "candle", "shadow_nights_edge": "sword", "shadow_knife_dark": "dagger", "shadow_hollow_mark": "target",
	"shadow_void_hunger": "maw", "shadow_cruel_edge": "slashes", "shadow_deep_mark": "eye", "shadow_severance": "axe", "shadow_umbral_grasp": "hand",
	"shadow_deep_well": "vessel", "shadow_night_within": "heart", "shadow_voidtouched": "star", "shadow_hungering_dark": "rings", "shadow_shroud": "hood",
	"shadow_eclipse_heart": "moon", "shadow_total_eclipse": "eclipse",
	# Verdant
	"life_sap_mend": "drop", "life_deep_roots": "root", "life_green_blood": "heart", "life_bloomfall": "flower_fall", "life_perennial": "whirl",
	"life_photosynthesis": "sun", "life_old_growth": "tree", "life_thornskin": "thorn", "life_bramble_hide": "shield", "life_rootgrasp": "hand",
	"life_wild_growth": "sprout", "life_strangling_roots": "knot", "life_briar_patch": "wreath", "life_bramble_king": "crown", "life_seed_of_life": "seed",
	"life_spore_burst": "burst", "life_verdant_flow": "leaf", "life_pollen_drift": "embers", "life_overgrowth": "leaves", "life_blossom_ward": "flower",
	"life_heart_wild": "paw", "life_worldbloom": "great_tree",
	# Argent
	"metal_riveted": "plate", "metal_mirror_plate": "mirror", "metal_iron_lungs": "wind", "metal_shieldwall": "shield", "metal_polished": "spark",
	"metal_unbroken": "chain", "metal_bastion": "tower", "metal_weight_iron": "weight", "metal_charge": "boot", "metal_sunder": "shield_split",
	"metal_momentum": "whirl", "metal_juggernaut": "fist", "metal_hammerfall": "hammer", "metal_unstoppable": "quake", "metal_liquid_metal": "drop",
	"metal_shrapnel": "burst", "metal_steady_draw": "bow", "metal_riposte": "cross_swords", "metal_hailstorm": "rain", "metal_silverglint": "eye",
	"metal_perfect_form": "sword_ring", "metal_colossus": "helm",
	# Tidebound
	"water_undertow": "whirl", "water_cold_depths": "snow", "water_ebb": "moon", "water_tidal_step": "boot", "water_maelstrom": "rings",
	"water_drowning": "weight", "water_riptide_grip": "hand", "water_wellspring": "vessel", "water_tidal_lance": "spear", "water_pressure": "fist",
	"water_refraction": "mirror", "water_trident": "trident", "water_brine": "crystal", "water_abyssal_tide": "maw", "water_rain_cleanse": "rain",
	"water_flowing_form": "ghost", "water_mistveil": "cloud", "water_tidecaller": "shell", "water_monsoon": "storm", "water_still_water": "drop",
	"water_ever_changing": "fish", "water_deluge": "wave",
	# Wyrmkin
	"dragon_ember_breath": "maw", "dragon_kindling": "embers", "dragon_smoulder": "cloud", "dragon_dragonfire": "flame", "dragon_pyre": "campfire",
	"dragon_heat_haze": "wind", "dragon_inferno_heart": "heart", "dragon_scaled": "scales", "dragon_wingbeat": "wing", "dragon_dragons_blood": "drop",
	"dragon_hoard": "coin", "dragon_skyfall": "comet", "dragon_thick_hide": "shield", "dragon_wyrms_resolve": "horns", "dragon_fang_claw": "fang",
	"dragon_war_roar": "roar", "dragon_bloodlust": "skull", "dragon_frenzy": "whirl", "dragon_terrify": "eye", "dragon_rend": "slashes",
	"dragon_ascendant": "dragon", "dragon_wyrms_wrath": "storm_fire",
}
const DARK := Color(0.055, 0.045, 0.085)

static var _cache := {}


static func has(id: String) -> bool:
	return SIGNS.has(id) and not _shape(SIGNS[id]).is_empty()


static func draw(ci: CanvasItem, c: Vector2, r: float, id: String, col: Color, _kind: String = "") -> void:
	var sign_: String = SIGNS.get(id, "rune")
	if not _cache.has(sign_):
		_cache[sign_] = _shape(sign_)
	r *= 1.12
	for op: Array in _cache[sign_]:
		var ink: Color = col if op[0] in ["fill", "line", "dot"] else Color(DARK, col.a)
		match op[0]:
			"fill", "cut":
				var pts := PackedVector2Array()
				for p: Vector2 in op[1]:
					pts.append(c + p * r)
				ci.draw_colored_polygon(pts, ink)
				pts.append(pts[0])
				ci.draw_polyline(pts, ink, 0.8, true)
			"line", "scratch":
				var pts := PackedVector2Array()
				for p: Vector2 in op[1]:
					pts.append(c + p * r)
				ci.draw_polyline(pts, ink, maxf(op[2] * r, 1.2), true)
			"dot", "hole":
				ci.draw_circle(c + op[1] * r, op[2] * r, ink, true, -1.0, true)


# --- the drawings ----------------------------------------------------------------

## Points from "x y x y ...", in hundredths.
static func _p(s: String) -> PackedVector2Array:
	var n := s.split_floats(" ", false)
	var out := PackedVector2Array()
	for i in range(0, n.size() - 1, 2):
		out.append(Vector2(n[i], n[i + 1]) * 0.01)
	return out


## The same, run through as a soft curve (closed for fills).
static func _s(s: String, closed := true) -> PackedVector2Array:
	var p := _p(s)
	var n := p.size()
	var out := PackedVector2Array()
	for i in (n if closed else n - 1):
		var a := p[(i - 1 + n) % n] if closed or i > 0 else p[0]
		var d := p[(i + 2) % n] if closed or i + 2 < n else p[n - 1]
		for k in 5:
			out.append(p[i].cubic_interpolate(p[(i + 1) % n], a, d, k / 5.0))
	if not closed:
		out.append(p[n - 1])
	return out


static func _turn(pts: PackedVector2Array, ang: float, at := Vector2.ZERO, k := 1.0) -> PackedVector2Array:
	return Transform2D(ang, Vector2(k, k), 0.0, at) * pts


static func _flip(pts: PackedVector2Array) -> PackedVector2Array:
	return Transform2D(Vector2(-1, 0), Vector2(0, 1), Vector2.ZERO) * pts


static func _arc(at: Vector2, r: float, from: float, to: float, n := 20) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in n + 1:
		out.append(at + Vector2.from_angle(lerpf(from, to, float(i) / n)) * r)
	return out


static func _star(n: int, r0: float, r1: float, ang := -PI / 2.0, at := Vector2.ZERO) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in n * 2:
		out.append(at + Vector2.from_angle(ang + PI * i / n) * (r0 if i % 2 == 0 else r1))
	return out


static func _all(op: String, pts: PackedVector2Array, n: int, ang0 := 0.0, w := 0.12) -> Array:
	var out := []
	for i in n:
		out.append([op, _turn(pts, ang0 + TAU * i / n), w])
	return out


static func _shape(sign_: String) -> Array:
	const BLADE := "0 -100 13 -80 13 28 -13 28 -13 -80"
	const FLAME := "2 -100 22 -62 18 -38 40 -52 60 -8 52 48 20 88 -20 88 -54 46 -56 0 -34 -34 -20 -10 -8 -52"
	const HEART := "0 88 -52 34 -84 -10 -74 -54 -38 -68 0 -38 38 -68 74 -54 84 -10 52 34"
	const DROP := "0 -100 30 -46 58 6 54 50 28 82 0 90 -28 82 -54 50 -58 6 -30 -46"
	const SHIELD := "0 -92 38 -78 76 -76 74 -10 54 44 0 94 -54 44 -74 -10 -76 -76 -38 -78"
	const LEAF := "0 -96 34 -56 46 -6 32 42 0 74 -32 42 -46 -6 -34 -56"
	const CLOUD := "-86 42 -94 10 -66 -14 -52 -48 -10 -58 22 -40 56 -42 74 -8 94 14 84 42"
	const BOOT := "-34 -92 22 -88 20 -20 34 8 82 28 88 62 -38 62 -42 10"
	const EYE := "-100 0 -56 -42 0 -58 56 -42 100 0 56 42 0 58 -56 42"
	const PETAL := "0 -18 22 -46 20 -80 0 -96 -20 -80 -22 -46"
	var sword := [["fill", _p(BLADE)], ["fill", _p("-40 28 40 28 40 44 -40 44")], ["fill", _p("-9 44 9 44 9 82 -9 82")], ["dot", Vector2(0, 0.88), 0.13], ["scratch", _p("0 -70 0 24"), 0.05]]
	match sign_:
		"sword":
			return _rot(sword, PI * 0.25)
		"dagger":
			return _rot([["fill", _p("0 -88 20 -40 14 10 -14 10 -20 -40")], ["fill", _p("-34 10 34 10 34 26 -34 26")], ["fill", _p("-9 26 9 26 9 76 -9 76")], ["dot", Vector2(0, 0.80), 0.14], ["scratch", _p("0 -62 0 8"), 0.06]], PI * 1.25)
		"cross_swords":
			return _rot(sword, PI * 0.25) + _rot(sword, -PI * 0.25)
		"sword_ring":
			return _rot(sword, 0.0, 0.92) + [["line", _arc(Vector2.ZERO, 0.72, -PI * 0.38, PI * 0.38), 0.12], ["line", _arc(Vector2.ZERO, 0.72, PI * 0.62, PI * 1.38), 0.12]]
		"spear":
			return _rot([["fill", _p("0 -104 20 -58 0 -34 -20 -58")], ["line", _p("0 -40 0 96"), 0.13], ["line", _s("-34 -22 0 -8 34 -22", false), 0.11]], PI * 0.25)
		"trident":
			return [["line", _p("0 -84 0 96"), 0.14], ["line", _s("-56 -66 -52 -14 0 6 52 -14 56 -66", false), 0.14], ["fill", _p("0 -104 16 -68 -16 -68")], ["fill", _p("-56 -98 -40 -56 -72 -56")], ["fill", _p("56 -98 72 -56 40 -56")]]
		"sweep":
			return _rot(sword, PI * 0.32, 0.86) + [["fill", _s("-90 40 -96 -10 -74 -58 -34 -90 6 -98 -24 -74 -52 -44 -68 -4 -68 30")], ["line", _s("-46 20 -42 -14 -22 -44", false), 0.08]]
		"axe":
			return _rot([["line", _p("0 -84 0 98"), 0.15], ["fill", _s("6 -70 44 -90 72 -62 76 -26 56 6 30 -14 6 -18")], ["fill", _p("-6 -58 -34 -44 -6 -30")]], PI * 0.12)
		"hammer":
			return _rot([["line", _p("0 -30 0 100"), 0.17], ["fill", _p("-62 -84 50 -84 62 -72 62 -34 50 -22 -62 -22")], ["scratch", _p("-36 -84 -36 -22"), 0.07]], PI * 0.2)
		"bow":
			return _rot([["line", _s("0 -96 46 -56 58 0 46 56 0 96", false), 0.15], ["line", _p("0 -96 -26 0 0 96"), 0.06], ["line", _p("-74 0 84 0"), 0.1], ["fill", _p("106 0 74 -18 74 18")], ["fill", _p("-60 0 -88 -18 -98 0 -88 18")]], -PI * 0.25)
		"shield":
			return [["fill", _s(SHIELD)], ["scratch", _p("0 -72 0 70"), 0.08], ["scratch", _p("-60 -26 60 -26"), 0.08]]
		"shield_split":
			return [["fill", _s(SHIELD)], ["cut", _p("8 -100 34 -98 10 -34 30 -20 -8 40 4 50 -10 98 -20 60 -16 44 -30 36 4 -14 -14 -28")]]
		"fist":
			return [["fill", _s("-66 -34 -58 -62 -30 -66 26 -66 60 -56 72 -22 66 18 44 46 40 90 -40 90 -42 50 -64 18")], ["scratch", _p("-28 -64 -28 -8"), 0.08], ["scratch", _p("4 -66 4 -10"), 0.08], ["scratch", _p("34 -62 34 -10"), 0.08], ["scratch", _s("-62 -4 -10 -4 30 0 46 18", false), 0.08]]
		"hand":
			return [["fill", _s("-36 92 -40 40 -76 2 -84 -22 -68 -28 -40 -4 -42 -66 -32 -78 -22 -66 -14 -22 -8 -88 4 -98 14 -86 14 -24 28 -80 40 -86 48 -74 40 -10 60 -46 72 -48 74 -34 56 24 40 60 38 92")]]
		"heart":
			return [["fill", _s(HEART)]]
		"skull":
			return [["fill", _s("0 -90 52 -76 78 -30 66 16 42 36 40 74 0 82 -40 74 -42 36 -66 16 -78 -30 -52 -76")], ["hole", Vector2(-0.32, -0.12), 0.2], ["hole", Vector2(0.32, -0.12), 0.2], ["cut", _p("0 8 11 30 -11 30")], ["scratch", _p("-14 48 -14 82"), 0.06], ["scratch", _p("14 48 14 82"), 0.06]]
		"slashes":
			return [["fill", _s("-30 -92 -14 -30 -38 40 -78 82 -56 28 -48 -30")], ["fill", _s("26 -96 40 -26 14 44 -24 92 -2 32 8 -30")], ["fill", _s("76 -84 88 -20 64 40 28 80 50 26 58 -24")]]
		"boot":
			return [["fill", _s(BOOT)], ["scratch", _p("-46 46 92 46"), 0.08], ["line", _p("-98 -52 -58 -52"), 0.09], ["line", _p("-90 -18 -58 -18"), 0.09], ["line", _p("-98 16 -62 16"), 0.09]]
		"quake":
			return [["fill", _p("0 -90 16 -30 60 -66 40 -8 98 -14 52 22 -52 22 -98 -14 -40 -8 -60 -66 -16 -30")], ["line", _s("-94 52 -40 40 0 46 40 40 94 52", false), 0.11], ["line", _s("-60 82 0 72 60 82", false), 0.11]]
		"wall":
			return [["fill", _p("-88 -76 14 -76 14 -14 -88 -14")], ["fill", _p("38 -76 88 -76 88 -14 38 -14")], ["fill", _p("-88 12 -38 12 -38 74 -88 74")], ["fill", _p("-14 12 88 12 88 74 -14 74")]]
		"spark":
			return [["fill", _star(4, 1.0, 0.2)], ["fill", _star(4, 0.4, 0.1, -PI / 2.0, Vector2(0.62, -0.62))]]
		"star":
			return [["fill", _star(5, 1.0, 0.42)]]
		"burst":
			return [["fill", _star(8, 0.98, 0.42)], ["hole", Vector2.ZERO, 0.2]]
		"sun":
			return [["dot", Vector2.ZERO, 0.42]] + _all("fill", _p("0 -100 14 -58 -14 -58"), 8)
		"moon":
			return [["fill", _s("22 -92 -34 -78 -74 -24 -70 34 -26 82 34 86 74 54 22 48 -14 10 -14 -42")]]
		"eclipse":
			# a black disc with a sliver of light left on one side, short rays behind it
			return _all("line", _p("0 -104 0 -86"), 12, 0.0, 0.08) + [["dot", Vector2.ZERO, 0.76], ["hole", Vector2(0.1, -0.08), 0.7], ["line", _arc(Vector2.ZERO, 0.74, 0, TAU, 36), 0.05]]
		"whirl":
			return [["line", _spiral(0.0), 0.17], ["line", _spiral(PI), 0.17]]
		"rings":
			return [["line", _arc(Vector2.ZERO, 0.9, 0, TAU, 32), 0.1], ["line", _arc(Vector2.ZERO, 0.56, 0, TAU, 28), 0.12], ["dot", Vector2.ZERO, 0.24]]
		"target":
			return [["line", _arc(Vector2.ZERO, 0.66, 0, TAU, 32), 0.12], ["dot", Vector2.ZERO, 0.17]] + _all("line", _p("0 -104 0 -42"), 4)
		"rune":
			return [["line", _p("0 -92 0 92"), 0.13], ["line", _p("0 -50 48 -14 0 22"), 0.12], ["line", _p("0 22 -48 58"), 0.12]]
		"vessel":
			return [["fill", _s("-34 -58 -76 0 -62 56 -26 88 26 88 62 56 76 0 34 -58")], ["fill", _p("-44 -86 44 -86 44 -68 -44 -68")], ["scratch", _s("-62 8 -30 -6 0 8 30 22 62 8", false), 0.1]]
		"mirror":
			return [["line", _arc(Vector2(0, -0.22), 0.66, 0, TAU, 32), 0.14], ["line", _p("0 46 0 100"), 0.17], ["line", _p("-22 -2 18 -50"), 0.1], ["line", _p("2 8 30 -26"), 0.08]]
		"comet":
			return [["fill", _star(5, 0.52, 0.22, -PI / 2.0, Vector2(-0.36, 0.42))], ["line", _s("-6 12 38 -34 88 -88", false), 0.12], ["line", _s("-40 -14 0 -56 32 -96", false), 0.08], ["line", _s("18 46 58 8 96 -26", false), 0.08]]
		"bolt":
			return [["fill", _p("20 -100 -54 14 -8 14 -26 100 56 -26 10 -26")]]
		"snow":
			return _all("line", _p("0 0 0 -96"), 6, 0.0, 0.1) + _all("line", _p("-20 -82 0 -60 20 -82"), 6, 0.0, 0.08)
		"flame":
			return [["fill", _s(FLAME)], ["cut", _s("4 -10 22 24 24 54 0 78 -22 56 -22 26 -6 24")]]
		"storm_fire":
			return [["fill", _turn(_s(FLAME), 0.0, Vector2(0, -0.12), 0.84)], ["fill", _turn(_s(FLAME), -0.35, Vector2(-0.6, 0.34), 0.5)], ["fill", _turn(_s(FLAME), 0.35, Vector2(0.6, 0.34), 0.5)], ["line", _p("-90 90 90 90"), 0.12]]
		"campfire":
			return [["fill", _turn(_s(FLAME), 0.0, Vector2(0, -0.24), 0.72)], ["line", _p("-70 88 66 46"), 0.18], ["line", _p("70 88 -66 46"), 0.18]]
		"candle":
			return [["fill", _p("-20 0 20 0 20 80 -20 80")], ["fill", _p("-52 80 52 80 40 98 -40 98")], ["line", _s("0 0 6 -20 -4 -38 8 -58 -6 -78 4 -98", false), 0.1]]
		"embers":
			return [["fill", _star(4, 0.46, 0.14, -PI / 2.0, Vector2(-0.3, 0.36))], ["fill", _star(4, 0.38, 0.12, -PI / 2.0, Vector2(0.42, -0.02))], ["fill", _star(4, 0.32, 0.1, -PI / 2.0, Vector2(-0.24, -0.56))], ["dot", Vector2(0.36, 0.68), 0.12], ["dot", Vector2(0.42, -0.72), 0.1], ["dot", Vector2(-0.76, -0.12), 0.1]]
		"drop":
			return [["fill", _s(DROP)], ["scratch", _s("-34 20 -28 46 -6 62", false), 0.1]]
		"rain":
			return [["fill", _turn(_s(DROP), 0.25, Vector2(-0.52, -0.3), 0.46)], ["fill", _turn(_s(DROP), 0.25, Vector2(0.42, -0.46), 0.46)], ["fill", _turn(_s(DROP), 0.25, Vector2(0.0, 0.46), 0.5)], ["fill", _turn(_s(DROP), 0.25, Vector2(0.74, 0.42), 0.34)], ["fill", _turn(_s(DROP), 0.25, Vector2(-0.76, 0.6), 0.3)]]
		"wave":
			return [["fill", _s("-98 74 -84 10 -40 -58 24 -80 76 -44 78 -4 52 12 34 -12 8 -20 -6 14 18 50 98 74", false)], ["line", _s("-90 94 -50 84 -10 94 30 84 70 94", false), 0.09]]
		"storm":
			return [["fill", _turn(_s(CLOUD), 0.0, Vector2(0, -0.36), 0.95)], ["fill", _p("10 4 -26 52 0 52 -10 98 36 36 10 36")], ["line", _p("-46 18 -60 62"), 0.1], ["line", _p("62 18 48 62"), 0.1]]
		"cloud":
			return [["fill", _turn(_s(CLOUD), 0.0, Vector2(0, -0.12))], ["line", _s("-70 60 -30 50 10 60 50 50", false), 0.1], ["line", _s("-30 86 10 76 50 86", false), 0.1]]
		"wind":
			return [["line", _s("-94 -24 0 -24 52 -30 62 -62 34 -80 12 -60", false), 0.13], ["line", _s("-70 8 40 8 84 0", false), 0.12], ["line", _s("-94 40 10 40 48 50 50 82 22 90 8 72", false), 0.13]]
		"ghost":
			return [["fill", _s("0 -92 44 -72 56 -20 52 40 60 88 32 70 10 92 -12 70 -36 90 -58 82 -54 30 -56 -20 -42 -72")], ["hole", Vector2(-0.2, -0.32), 0.12], ["hole", Vector2(0.2, -0.32), 0.12]]
		"hood":
			return [["fill", _s("0 -98 42 -62 62 0 84 88 -84 88 -62 0 -42 -62")], ["cut", _s("0 -52 28 -14 24 30 0 52 -24 30 -28 -14")], ["dot", Vector2(-0.1, 0.02), 0.06], ["dot", Vector2(0.1, 0.02), 0.06]]
		"maw":
			return [["fill", _s("-96 -20 -60 -74 0 -88 60 -74 96 -20 0 -34")], ["fill", _s("-90 24 0 34 90 24 56 74 0 88 -56 74")], ["fill", _p("-64 -32 -42 -36 -50 6")], ["fill", _p("-22 -36 0 -38 -12 4")], ["fill", _p("20 -38 42 -36 32 6")], ["fill", _p("-42 34 -20 36 -30 -2")], ["fill", _p("6 36 28 34 18 -4")], ["fill", _p("56 -34 74 -30 68 4")]]
		"roar":
			return [["fill", _s("-96 -46 -30 -62 6 -30 -30 -12 -34 0 -30 14 4 30 -30 60 -96 46")], ["line", _arc(Vector2(-0.1, 0), 0.52, -0.7, 0.7), 0.12], ["line", _arc(Vector2(-0.1, 0), 0.8, -0.75, 0.75), 0.12], ["line", _arc(Vector2(-0.1, 0), 1.08, -0.75, 0.75), 0.12]]
		"fang":
			return [["fill", _s("-78 -74 -20 -82 -22 -20 -52 70 -76 0")], ["fill", _s("78 -74 20 -82 22 -20 52 70 76 0")], ["line", _s("-90 -86 0 -74 90 -86", false), 0.14]]
		"eye":
			return [["fill", _s(EYE)], ["hole", Vector2.ZERO, 0.36], ["dot", Vector2.ZERO, 0.17]]
		"leaf":
			return _rot([["fill", _s(LEAF)], ["scratch", _p("0 -76 0 74"), 0.07], ["scratch", _p("-26 -26 0 0 26 -26"), 0.05], ["scratch", _p("-26 8 0 34 26 8"), 0.05], ["line", _p("0 70 0 100"), 0.11]], PI * 0.2)
		"leaves":
			return [["fill", _turn(_s(LEAF), 0.0, Vector2(0, -0.3), 0.72)], ["fill", _turn(_s(LEAF), -1.05, Vector2(-0.34, 0.18), 0.66)], ["fill", _turn(_s(LEAF), 1.05, Vector2(0.34, 0.18), 0.66)], ["line", _p("0 0 0 98"), 0.12]]
		"sprout":
			return [["line", _s("0 98 -4 50 0 0", false), 0.13], ["fill", _s("0 6 -10 -40 -54 -62 -92 -56 -76 -14 -40 10")], ["fill", _s("0 -10 14 -62 56 -88 90 -86 78 -42 42 -12")]]
		"seed":
			return [["fill", _turn(_s(LEAF), 0.3, Vector2(0, 0.24), 0.8)], ["line", _s("16 -30 10 -64 36 -92", false), 0.12], ["fill", _s("34 -92 66 -98 88 -72 60 -62")], ["scratch", _s("-18 60 0 20 18 -20", false), 0.07]]
		"flower":
			return _all("fill", _s(PETAL), 6) + [["hole", Vector2.ZERO, 0.28], ["dot", Vector2.ZERO, 0.17]]
		"flower_fall":
			var out := []
			for k in 4: # one petal of the five has let go, and more are on their way down
				out.append(["fill", _turn(_s(PETAL), -PI * 0.9 + k * TAU / 5.0, Vector2(-0.22, -0.3), 0.68)])
			return out + [["hole", Vector2(-0.22, -0.3), 0.17], ["dot", Vector2(-0.22, -0.3), 0.1], ["fill", _turn(_s(PETAL), 2.2, Vector2(0.22, 0.12), 0.56)], ["fill", _turn(_s(PETAL), 1.2, Vector2(-0.72, 0.86), 0.5)], ["fill", _turn(_s(PETAL), 2.7, Vector2(0.5, 0.44), 0.44)]]
		"thorn":
			return [["line", _s("-88 80 -40 30 10 0 50 -40 88 -88", false), 0.17], ["fill", _p("-52 40 -76 -16 -28 20")], ["fill", _p("8 4 -4 -56 38 -22")], ["fill", _p("-14 14 38 46 18 -8")], ["fill", _p("44 -34 92 -8 66 -60")]]
		"wreath":
			return [["line", _arc(Vector2.ZERO, 0.62, 0, TAU, 32), 0.14]] + _all("fill", _p("-12 -62 0 -104 12 -62"), 7) + _all("fill", _p("-8 -60 4 -30 10 -60"), 7, 0.45)
		"knot":
			return [["line", _s("-90 60 -50 -60 20 -70 40 0 -10 50 -46 0 0 -50 60 -40 90 60", false), 0.15], ["line", _s("-60 88 0 66 60 88", false), 0.12]]
		"root":
			return [["line", _p("0 -96 0 -10"), 0.24], ["line", _s("0 -20 -10 20 -50 40 -84 88", false), 0.15], ["line", _s("0 -20 12 22 50 42 86 86", false), 0.15], ["line", _s("0 -10 2 40 -8 96", false), 0.15], ["line", _s("-36 34 -34 66 -44 92", false), 0.09], ["line", _s("36 36 34 66 44 92", false), 0.09]]
		"tree":
			return [["fill", _s("0 -98 46 -80 76 -36 60 8 0 20 -60 8 -76 -36 -46 -80")], ["fill", _p("-11 10 11 10 14 74 40 96 -40 96 -14 74")], ["scratch", _p("0 60 0 -30"), 0.07], ["scratch", _p("0 -2 26 -28"), 0.06], ["scratch", _p("0 -12 -26 -40"), 0.06]]
		"great_tree":
			return [["dot", Vector2(0, -0.62), 0.4], ["dot", Vector2(-0.5, -0.38), 0.34], ["dot", Vector2(0.5, -0.38), 0.34], ["dot", Vector2(-0.76, -0.06), 0.22], ["dot", Vector2(0.76, -0.06), 0.22], ["dot", Vector2(0, -0.2), 0.3],
				["fill", _s("-14 -10 14 -10 16 40 34 70 88 96 20 88 0 74 -20 88 -88 96 -34 70 -16 40")], ["scratch", _p("0 56 0 -40"), 0.07], ["scratch", _p("0 8 40 -30"), 0.07], ["scratch", _p("0 8 -40 -30"), 0.07], ["scratch", _p("0 -16 20 -62"), 0.05], ["scratch", _p("0 -16 -20 -62"), 0.05]]
		"paw":
			return [["fill", _s("0 0 40 24 56 64 28 86 0 78 -28 86 -56 64 -40 24")], ["fill", _turn(_s("0 -26 16 0 0 26 -16 0"), -0.3, Vector2(-0.7, -0.06))], ["fill", _turn(_s("0 -26 16 0 0 26 -16 0"), 0.3, Vector2(0.7, -0.06))], ["fill", _turn(_s("0 -30 18 0 0 30 -18 0"), -0.1, Vector2(-0.27, -0.52))], ["fill", _turn(_s("0 -30 18 0 0 30 -18 0"), 0.1, Vector2(0.27, -0.52))]]
		"plate":
			return [["fill", _s("-80 -72 -30 -84 0 -66 30 -84 80 -72 66 -10 54 70 0 90 -54 70 -66 -10")], ["hole", Vector2(-0.46, -0.5), 0.08], ["hole", Vector2(0.46, -0.5), 0.08], ["hole", Vector2(-0.36, 0.52), 0.08], ["hole", Vector2(0.36, 0.52), 0.08], ["scratch", _p("0 -58 0 80"), 0.07], ["scratch", _s("-54 10 0 26 54 10", false), 0.07]]
		"chain":
			return _rot([["line", _s("-26 -92 26 -92 34 -56 26 -20 -26 -20 -34 -56 -26 -92", false), 0.15], ["line", _s("-26 20 26 20 34 56 26 92 -26 92 -34 56 -26 20", false), 0.15], ["line", _p("0 -46 0 46"), 0.19]], PI * 0.25)
		"tower":
			return [["fill", _p("-64 -92 -40 -92 -40 -70 -14 -70 -14 -92 14 -92 14 -70 40 -70 40 -92 64 -92 64 -44 48 -30 54 92 -54 92 -48 -30 -64 -44")], ["cut", _p("-16 92 -16 46 0 30 16 46 16 92")], ["cut", _p("-6 -24 6 -24 6 8 -6 8")]]
		"weight":
			return [["fill", _p("-46 -34 46 -34 78 88 -78 88")], ["line", _arc(Vector2(0, -0.56), 0.27, 0, TAU, 24), 0.14]]
		"helm":
			return [["fill", _s("0 -96 50 -78 70 -26 66 40 40 88 -40 88 -66 40 -70 -26 -50 -78")], ["cut", _p("-52 -18 52 -18 52 2 9 6 9 72 -9 72 -9 6 -52 2")], ["fill", _p("-5 -104 5 -104 5 -60 -5 -60")]]
		"horns":
			return [["fill", _s("-28 20 -66 -4 -84 -50 -70 -98 -56 -56 -18 -30")], ["fill", _s("28 20 66 -4 84 -50 70 -98 56 -56 18 -30")], ["fill", _s("0 -36 36 -18 34 34 0 92 -34 34 -36 -18")], ["cut", _p("-24 12 -8 20 -22 26")], ["cut", _p("24 12 8 20 22 26")]]
		"dragon":
			return [["fill", _s("-96 34 -72 4 -26 -18 -10 -48 34 -96 26 -52 74 -70 50 -30 86 0 78 60 40 90 34 50 8 34 -40 44 -66 58")], ["cut", _p("-4 -10 20 -20 14 0")], ["scratch", _p("-84 34 -34 26"), 0.06]]
		"wing":
			return [["fill", _p("-92 60 -70 -20 -10 -78 92 -88 62 -56 70 -26 40 -22 42 12 10 8 6 44 -26 34 -48 70")], ["scratch", _p("-70 40 -10 -60"), 0.06], ["scratch", _p("-50 34 34 -56"), 0.06], ["scratch", _p("-60 42 38 -10"), 0.06]]
		"scales":
			var out := []
			for row in [3, 2, 1, 0]: # each row lies over the one below it
				for k in (3 if row % 2 == 1 else 2):
					var at := Vector2((k - (1.0 if row % 2 == 1 else 0.5)) * 0.6, -0.72 + row * 0.4)
					var one := _s("-30 -20 30 -20 30 8 18 32 0 44 -18 32 -30 8")
					out.append(["cut", _turn(one, 0.0, at, 1.22)])
					out.append(["fill", _turn(one, 0.0, at, 0.94)])
			return out
		"coin":
			return [["dot", Vector2.ZERO, 0.86], ["scratch", _arc(Vector2.ZERO, 0.66, 0, TAU, 32), 0.07], ["cut", _p("0 -42 28 0 0 42 -28 0")]]
		"bag":
			return [["fill", _s("-26 -44 -70 10 -76 60 -40 90 40 90 76 60 70 10 26 -44")], ["fill", _s("-22 -56 -44 -92 0 -82 44 -92 22 -56")], ["scratch", _p("-34 -46 34 -46"), 0.08], ["scratch", _s("-30 30 0 44 30 30", false), 0.08]]
		"compass":
			return [["line", _arc(Vector2.ZERO, 0.88, 0, TAU, 32), 0.11], ["fill", _p("38 -56 16 14 -14 -16")], ["line", _p("-38 56 16 14 -14 -16 -38 56"), 0.08]]
		"bandage":
			return _rot([["fill", _s("-92 -28 -70 -36 70 -36 92 -28 92 28 70 36 -70 36 -92 28")], ["cut", _p("-9 -26 9 -26 9 -9 26 -9 26 9 9 9 9 26 -9 26 -9 9 -26 9 -26 -9 -9 -9")], ["scratch", _p("-46 -34 -46 34"), 0.06], ["scratch", _p("46 -34 46 34"), 0.06]], -PI * 0.2)
		"stones":
			return [["fill", _p("-88 92 -80 -34 -60 -56 -42 -30 -40 92")], ["fill", _p("-20 92 -24 -70 4 -96 24 -64 22 92")], ["fill", _p("44 92 42 -14 64 -34 84 -10 90 92")], ["scratch", _p("-60 -20 -60 20"), 0.07], ["scratch", _p("0 -50 0 -6"), 0.07], ["scratch", _p("-12 -28 12 -28"), 0.07], ["scratch", _p("64 10 64 40"), 0.07]]
		"road":
			return [["fill", _p("-70 94 -10 -60 10 -60 70 94")], ["cut", _p("-7 94 7 94 5 52 -5 52")], ["cut", _p("-4 34 4 34 3 6 -3 6")], ["cut", _p("-3 -8 3 -8 2 -30 -2 -30")], ["line", _s("-96 -46 -50 -80 0 -62 44 -92 96 -46", false), 0.1]]
		"crown":
			return [["fill", _p("-84 62 -92 -46 -46 -4 0 -84 46 -4 92 -46 84 62")], ["fill", _p("-84 74 84 74 84 92 -84 92")], ["hole", Vector2(0, 0.24), 0.13], ["hole", Vector2(-0.46, 0.32), 0.08], ["hole", Vector2(0.46, 0.32), 0.08]]
		"crystal":
			return [["fill", _p("0 -100 26 -66 26 60 0 92 -26 60 -26 -66")], ["fill", _p("-38 -6 -68 -34 -84 -4 -72 74 -38 74")], ["fill", _p("38 14 62 -10 84 18 74 76 38 76")], ["scratch", _p("0 -96 0 90"), 0.06]]
		"shell":
			return [["fill", _s("-14 88 -88 4 -70 -56 -34 -86 0 -92 34 -86 70 -56 88 4 14 88")], ["scratch", _p("0 84 0 -88"), 0.07], ["scratch", _s("-6 80 -34 0 -38 -80", false), 0.07], ["scratch", _s("6 80 34 0 38 -80", false), 0.07], ["scratch", _s("-10 80 -58 14 -74 -36", false), 0.06], ["scratch", _s("10 80 58 14 74 -36", false), 0.06]]
		"fish":
			return _rot([["fill", _s("-90 4 -44 -40 14 -42 50 -4 14 40 -44 38")], ["fill", _p("40 -4 94 -48 76 -2 94 46")], ["hole", Vector2(-0.52, -0.08), 0.1], ["scratch", _s("-22 -34 -10 0 -22 32", false), 0.07]], -0.35)
	return []


static func _spiral(ang: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 23:
		var t := i / 22.0
		out.append(Vector2.from_angle(ang + t * TAU * 0.85) * lerpf(0.12, 0.94, t))
	return out


static func _rot(ops: Array, ang: float, k := 1.0) -> Array:
	var out := []
	for op: Array in ops:
		var o := op.duplicate()
		o[1] = _turn(op[1], ang, Vector2.ZERO, k) if op[1] is PackedVector2Array else (op[1] as Vector2).rotated(ang) * k
		out.append(o)
	return out
