class_name ClassSkillTrees
extends RefCounted
## The five class skill trees. Each class has three branches of seven skills
## and one ultimate. Pure data; SkillTreeData shapes it for the menu,
## SkillRuntime turns ranks into numbers and SkillAbilities runs the actives.
##
## Layout: a 9 x 6 grid. Branch b uses columns 3b..3b+2, rows 0..4:
##   row 0  entry (centre)          level 1
##   row 1  left + right            level 3
##   row 2  centre                  level 7
##   row 3  left + right            level 12
##   row 4  keystone (centre)       level 18
##   row 5  ultimate, column 4      level 25, needs any keystone
## A skill needs at least one rank in any skill listed in "req" (same tree).
##
## Node keys: id, name, kind (passive | active | upgrade | keystone | ultimate),
## col, row, max, req, text ("{v}" = per_rank x rank), per_rank, mods (added
## per rank, see SkillRuntime.MOD_DOC), ability (actives: id, cd, cost, res).

## Player level a row opens at.
const ROW_LEVEL := [1, 3, 7, 12, 18, 25]

const BRANCHES := {
	"apothecary": [
		{"name": "Garden", "blurb": "Everything that grows can mend, if you know where to cut."},
		{"name": "Thorn", "blurb": "A herbwife's hedge keeps more out than foxes."},
		{"name": "Bloom", "blurb": "Pollen, sap and seed, sorted into little jars."},
	],
	"shadow": [
		{"name": "Veil", "blurb": "Step through the dark and leave nothing to strike."},
		{"name": "Hollow", "blurb": "Find the gap in every guard. Mark it. End it."},
		{"name": "Abyss", "blurb": "The void inside you reaches out and holds on."},
	],
	"life": [
		{"name": "Grove", "blurb": "Grow back faster than they can cut you down."},
		{"name": "Thorn", "blurb": "Every hand raised against you comes away bleeding."},
		{"name": "Bloom", "blurb": "Spores, sap and seed: the slow violence of spring."},
	],
	"metal": [
		{"name": "Bulwark", "blurb": "Stand. Hold. Send it all back polished."},
		{"name": "Vanguard", "blurb": "Heavy steel, swung by something heavier."},
		{"name": "Quicksilver", "blurb": "Metal that remembers it was once liquid."},
	],
	"water": [
		{"name": "Current", "blurb": "Nothing stands still near you. Not even them."},
		{"name": "Deep", "blurb": "Pressure, cold and the weight of the whole sea."},
		{"name": "Mist", "blurb": "Be water: unhurt, unheld, unfinished."},
	],
	"dragon": [
		{"name": "Flame", "blurb": "Breathe out, and let the world catch."},
		{"name": "Scale", "blurb": "Old hide, old blood, old hoard. Very hard to kill."},
		{"name": "Fury", "blurb": "The roar comes first. The rest is only cleanup."},
	],
}

const ULTIMATE_NOTE := "Needs a keystone from any branch."


static func _n(id: String, name: String, kind: String, col: int, row: int, max_: int, req: Array,
		text: String, per_rank: float = 0.0, mods: Dictionary = {}, ability: Dictionary = {}) -> Dictionary:
	var d := {"id": StringName(id), "name": name, "kind": kind, "col": col, "row": row, "max": max_,
			"req": req.map(func(r): return StringName(r)), "text": text, "per_rank": per_rank,
			"mods": mods, "level": ROW_LEVEL[row]}
	if not ability.is_empty():
		d["ability"] = ability
	if kind == "ultimate":
		d["req_all_of_kind"] = "keystone"
	return d


static var _cache: Dictionary = {}


## The nodes of one class's tree.
static func nodes(cls: String) -> Array:
	if _cache.has(cls):
		return _cache[cls]
	var out: Array = []
	match cls:
		"shadow":
			out = _shadow()
		"life":
			out = _life()
		"metal":
			out = _metal()
		"water":
			out = _water()
		"dragon":
			out = _dragon()
		"apothecary":  # herbcraft: shares the Verdant tree until potions exist
			out = _life()
		_:
			out = _shadow()
	_cache[cls] = out
	return out


# --- Voidborn (shadow) --------------------------------------------------------

static func _shadow() -> Array:
	return [
		# Veil: mobility and evasion
		_n("shadow_veilstep", "Veilstep", "active", 1, 0, 1, [],
			"Step through shadow up to 9 m the way you're facing. You can't be hit mid-step.", 0, {},
			{"id": "veilstep", "cd": 9.0, "cost": 20.0, "res": "stamina"}),
		_n("shadow_hollow_step", "Hollow Step", "passive", 0, 1, 3, ["shadow_veilstep"],
			"Dodge rolls cost {v}% less stamina.", 12, {"dodge_cost_pct": -0.12}),
		_n("shadow_fading_form", "Fading Form", "passive", 2, 1, 2, ["shadow_veilstep"],
			"{v}% of blows pass straight through you, as if you were never there.", 6, {"evade_chance": 0.06}),
		_n("shadow_smoke_hem", "Smoke Hem", "upgrade", 1, 2, 1, ["shadow_hollow_step", "shadow_fading_form"],
			"Veilstep leaves a bloom of smoke where you stood. Monsters in it lose their footing for a moment; people in it are slowed.", 0, {}),
		_n("shadow_ghost_stride", "Ghost Stride", "passive", 0, 3, 2, ["shadow_smoke_hem"],
			"Move {v}% faster.", 5, {"move_speed_pct": 0.05}),
		_n("shadow_shadowtide", "Shadowtide", "upgrade", 2, 3, 1, ["shadow_smoke_hem"],
			"Veilstep holds two charges.", 0, {}),
		_n("shadow_the_unlit", "The Unlit", "keystone", 1, 4, 1, ["shadow_ghost_stride", "shadow_shadowtide"],
			"After a Veilstep you are unseen for 3 seconds: monsters lose you, and your first strike from the dark is always critical.", 0, {}),

		# Hollow: assassination
		_n("shadow_nights_edge", "Night's Edge", "passive", 4, 0, 3, [],
			"+{v}% critical hit chance.", 4, {"crit_chance": 0.04}),
		_n("shadow_knife_dark", "Knife in the Dark", "passive", 3, 1, 2, ["shadow_nights_edge"],
			"Hits from behind deal {v}% more damage.", 25, {"backstab_pct": 0.25}),
		_n("shadow_hollow_mark", "Hollow Mark", "active", 5, 1, 1, ["shadow_nights_edge"],
			"Brand the enemy you face (20 m) with a hollow sigil. For 8 seconds it takes 20% more damage from you.", 0, {},
			{"id": "hollow_mark", "cd": 14.0, "cost": 15.0, "res": "mana"}),
		_n("shadow_void_hunger", "Void Hunger", "passive", 4, 2, 2, ["shadow_knife_dark", "shadow_hollow_mark"],
			"Critical hits heal you for {v}% of the damage they deal.", 5, {"crit_heal": 0.05}),
		_n("shadow_cruel_edge", "Cruel Edge", "passive", 3, 3, 2, ["shadow_void_hunger"],
			"Critical hits deal {v}% more damage.", 15, {"crit_mult": 0.15}),
		_n("shadow_deep_mark", "Deep Mark", "upgrade", 5, 3, 1, ["shadow_void_hunger"],
			"Hollow Mark lasts 12 seconds and the marked take 35% more damage from you.", 0, {}),
		_n("shadow_severance", "Severance", "keystone", 4, 4, 1, ["shadow_cruel_edge", "shadow_deep_mark"],
			"Killing a marked enemy resets Veilstep and Hollow Mark and gives back 30 stamina.", 0, {}),

		# Abyss: shadow sorcery and control
		_n("shadow_umbral_grasp", "Umbral Grasp", "active", 7, 0, 1, [],
			"Hands of shadow burst from the ground around you (5 m): shadow damage, monsters are held fast for 1.6 s and people slowed.", 0, {},
			{"id": "umbral_grasp", "cd": 16.0, "cost": 30.0, "res": "mana"}),
		_n("shadow_deep_well", "Deep Well", "passive", 6, 1, 3, ["shadow_umbral_grasp"],
			"+{v} maximum mana.", 12, {"max_mana": 12.0}),
		_n("shadow_night_within", "Night Within", "passive", 8, 1, 1, ["shadow_umbral_grasp"],
			"Out of a fight, you knit back together 3 seconds sooner and 2 health a second faster.", 0, {"regen_delay": -3.0, "health_regen": 2.0}),
		_n("shadow_voidtouched", "Voidtouched", "passive", 7, 2, 3, ["shadow_deep_well", "shadow_night_within"],
			"Your weapon carries the void: +{v}% damage with everything.", 5, {"dmg_pct": 0.05}),
		_n("shadow_hungering_dark", "Hungering Dark", "upgrade", 6, 3, 1, ["shadow_voidtouched"],
			"Umbral Grasp reaches 7 m and drags everything it holds toward you.", 0, {}),
		_n("shadow_shroud", "Shroud", "passive", 8, 3, 2, ["shadow_voidtouched"],
			"Take {v}% less damage.", 6, {"dmg_taken_pct": -0.06}),
		_n("shadow_eclipse_heart", "Eclipse Heart", "keystone", 7, 4, 1, ["shadow_hungering_dark", "shadow_shroud"],
			"While your mana is above half, you deal 15% more damage and your abilities cost 15% less.", 0, {}),

		_n("shadow_total_eclipse", "Total Eclipse", "ultimate", 4, 5, 1, [],
			"Become living void for 8 seconds: every hit is critical, you move 25% faster, dodges cost nothing, and you heal for 10% of the damage you deal.", 0, {},
			{"id": "total_eclipse", "cd": 90.0, "cost": 50.0, "res": "mana"}),
	]


# --- Verdant (life) -----------------------------------------------------------

static func _life() -> Array:
	return [
		# Grove: healing
		_n("life_sap_mend", "Sap Mend", "active", 1, 0, 1, [],
			"Close your wounds with living sap: heal 10% of your health at once and 30% more over 6 seconds.", 0, {},
			{"id": "sap_mend", "cd": 18.0, "cost": 25.0, "res": "mana"}),
		_n("life_deep_roots", "Deep Roots", "passive", 0, 1, 3, ["life_sap_mend"],
			"+{v} maximum health.", 12, {"max_health": 12.0}),
		_n("life_green_blood", "Green Blood", "passive", 2, 1, 2, ["life_sap_mend"],
			"Regenerate {v} more health a second.", 1.5, {"health_regen": 1.5}),
		_n("life_bloomfall", "Bloomfall", "upgrade", 1, 2, 1, ["life_deep_roots", "life_green_blood"],
			"Sap Mend sheds healing petals on friends near you and washes away bleeding and burning.", 0, {}),
		_n("life_perennial", "Perennial", "passive", 0, 3, 2, ["life_bloomfall"],
			"Sap Mend is ready {v} seconds sooner.", 3, {"cd_sap_mend": -3.0}),
		_n("life_photosynthesis", "Sunlit Sap", "passive", 2, 3, 1, ["life_bloomfall"],
			"Under the open sun you regenerate 3 health a second, even mid-fight.", 0, {}),
		_n("life_old_growth", "Old Growth", "keystone", 1, 4, 1, ["life_perennial", "life_photosynthesis"],
			"When a blow drops you under 25% health, you burst into a walking grove: heal 40% and take half damage for 5 seconds. Once every 2 minutes.", 0, {}),

		# Thorn: retaliation and melee
		_n("life_thornskin", "Thornskin", "passive", 4, 0, 2, [],
			"Anyone who strikes you up close takes {v}% of the damage back as thorns.", 12, {"thorns": 0.12}),
		_n("life_bramble_hide", "Bramble Hide", "passive", 3, 1, 3, ["life_thornskin"],
			"+{v}% armour.", 3, {"armor": 0.03}),
		_n("life_rootgrasp", "Rootgrasp", "active", 5, 1, 1, ["life_thornskin"],
			"Roots tear up the ground in front of you (8 m): nature damage, monsters are held 2 s, people slowed.", 0, {},
			{"id": "rootgrasp", "cd": 12.0, "cost": 20.0, "res": "stamina"}),
		_n("life_wild_growth", "Wild Growth", "passive", 4, 2, 3, ["life_bramble_hide", "life_rootgrasp"],
			"+{v}% melee damage.", 6, {"dmg_melee_pct": 0.06}),
		_n("life_strangling_roots", "Strangling Roots", "upgrade", 3, 3, 1, ["life_wild_growth"],
			"Rootgrasp holds a second longer and keeps squeezing: its damage hits again over 3 seconds.", 0, {}),
		_n("life_briar_patch", "Briar Guard", "passive", 5, 3, 2, ["life_wild_growth"],
			"Blocked blows still cost the attacker: {v}% of what you stopped comes back as thorns.", 20, {"block_thorns": 0.2}),
		_n("life_bramble_king", "The Bramble King", "keystone", 4, 4, 1, ["life_strangling_roots", "life_briar_patch"],
			"Your thorns break poise, and you take 15% less damage from blows up close.", 0, {"melee_taken_pct": -0.15}),

		# Bloom: nature magic
		_n("life_seed_of_life", "Seed of Life", "passive", 7, 0, 3, [],
			"+{v}% spell and ability damage.", 5, {"dmg_magic_pct": 0.05, "dmg_ability_pct": 0.05}),
		_n("life_spore_burst", "Spore Burst", "active", 6, 1, 1, ["life_seed_of_life"],
			"Throw a spore pod that bursts into a choking cloud (4 m): nature damage now and poison after.", 0, {},
			{"id": "spore_burst", "cd": 10.0, "cost": 22.0, "res": "mana"}),
		_n("life_verdant_flow", "Verdant Flow", "passive", 8, 1, 3, ["life_seed_of_life"],
			"Mana returns {v}% faster.", 10, {"mana_regen_pct": 0.1}),
		_n("life_pollen_drift", "Pollen Drift", "passive", 7, 2, 2, ["life_spore_burst", "life_verdant_flow"],
			"Abilities cost {v}% less.", 8, {"ability_cost_pct": -0.08}),
		_n("life_overgrowth", "Overgrowth", "upgrade", 6, 3, 1, ["life_pollen_drift"],
			"Spore Burst throws three pods in a spread.", 0, {}),
		_n("life_blossom_ward", "Blossom Ward", "passive", 8, 3, 2, ["life_pollen_drift"],
			"+{v}% resistance to magic, fire, frost and shadow.", 8, {"resist_magic_all": 0.08}),
		_n("life_heart_wild", "Heart of the Wild", "keystone", 7, 4, 1, ["life_overgrowth", "life_blossom_ward"],
			"Every fourth ability you use is free and hits 40% harder.", 0, {}),

		_n("life_worldbloom", "Worldbloom", "ultimate", 4, 5, 1, [],
			"A great tree erupts where you stand for 10 seconds. Within 7 m you heal 5% of your health a second, and its roots seize and wound every enemy that comes near.", 0, {},
			{"id": "worldbloom", "cd": 100.0, "cost": 60.0, "res": "mana"}),
	]


# --- Argent (metal) -----------------------------------------------------------

static func _metal() -> Array:
	return [
		# Bulwark: defence
		_n("metal_riveted", "Riveted", "passive", 1, 0, 3, [],
			"+{v}% armour.", 4, {"armor": 0.04}),
		_n("metal_mirror_plate", "Mirror Plate", "active", 0, 1, 1, ["metal_riveted"],
			"Your plates turn to mirror for 3 seconds: the next 3 blows are turned aside and 60% of each is sent back at the one who struck.", 0, {},
			{"id": "mirror_plate", "cd": 14.0, "cost": 15.0, "res": "stamina"}),
		_n("metal_iron_lungs", "Iron Lungs", "passive", 2, 1, 3, ["metal_riveted"],
			"+{v} maximum stamina.", 10, {"max_stamina": 10.0}),
		_n("metal_shieldwall", "Shieldwall", "passive", 1, 2, 2, ["metal_mirror_plate", "metal_iron_lungs"],
			"Blocks stop {v}% more damage.", 6, {"block_bonus": 0.06}),
		_n("metal_polished", "Polished", "upgrade", 0, 3, 1, ["metal_shieldwall"],
			"Mirror Plate lasts 5 seconds, holds 5 blows and sends back everything.", 0, {}),
		_n("metal_unbroken", "Unbroken", "passive", 2, 3, 2, ["metal_shieldwall"],
			"+{v}% poise: it takes more to knock you off your feet.", 15, {"max_poise_pct": 0.15}),
		_n("metal_bastion", "Argent Bastion", "keystone", 1, 4, 1, ["metal_polished", "metal_unbroken"],
			"When your guard breaks or a blow drops you under 30% health, you become a silver statue for 4 seconds: nothing hurts you. Once a minute.", 0, {}),

		# Vanguard: heavy weapons
		_n("metal_weight_iron", "Weight of Iron", "passive", 4, 0, 3, [],
			"Heavy attacks deal {v}% more damage.", 6, {"dmg_heavy_pct": 0.06}),
		_n("metal_charge", "Quicksilver Charge", "active", 3, 1, 1, ["metal_weight_iron"],
			"Surge 8 m forward as a streak of silver, hitting and throwing aside everything in your path.", 0, {},
			{"id": "quicksilver_charge", "cd": 10.0, "cost": 25.0, "res": "stamina"}),
		_n("metal_sunder", "Sunder", "passive", 5, 1, 2, ["metal_weight_iron"],
			"Heavy attacks ignore {v}% of armour.", 15, {"armor_pierce_heavy": 0.15}),
		_n("metal_momentum", "Momentum", "passive", 4, 2, 3, ["metal_charge", "metal_sunder"],
			"Each hit within 3 seconds of the last adds {v}% damage, up to 5 times.", 3, {"momentum": 0.03}),
		_n("metal_juggernaut", "Juggernaut", "upgrade", 3, 3, 1, ["metal_momentum"],
			"Quicksilver Charge ends in a ground slam that knocks down everything within 4 m.", 0, {}),
		_n("metal_hammerfall", "Hammerfall", "passive", 5, 3, 2, ["metal_momentum"],
			"Your blows break poise {v}% faster.", 20, {"poise_dmg_pct": 0.2}),
		_n("metal_unstoppable", "Unstoppable", "keystone", 4, 4, 1, ["metal_juggernaut", "metal_hammerfall"],
			"Nothing staggers you mid-swing during a heavy attack, and heavy hits give back 8 stamina.", 0, {}),

		# Quicksilver: precision, parries and ranged
		_n("metal_liquid_metal", "Liquid Metal", "passive", 7, 0, 3, [],
			"Your parry window is {v} ms wider.", 20, {"parry_ms": 20.0}),
		_n("metal_shrapnel", "Shrapnel Burst", "active", 6, 1, 1, ["metal_liquid_metal"],
			"Burst a fan of silver shards in front of you (8 m): pierce damage and knockback.", 0, {},
			{"id": "shrapnel_burst", "cd": 12.0, "cost": 20.0, "res": "stamina"}),
		_n("metal_steady_draw", "Steady Hand", "passive", 8, 1, 3, ["metal_liquid_metal"],
			"Bows and crossbows deal {v}% more damage.", 7, {"dmg_bow_pct": 0.07}),
		_n("metal_riposte", "Riposte", "passive", 7, 2, 2, ["metal_shrapnel", "metal_steady_draw"],
			"After a perfect parry, your next hit within 2 seconds deals {v}% more.", 40, {"riposte_pct": 0.4}),
		_n("metal_hailstorm", "Hailstorm", "upgrade", 6, 3, 1, ["metal_riposte"],
			"Shrapnel Burst throws a wider fan and its shards leave targets bleeding.", 0, {}),
		_n("metal_silverglint", "Silverglint", "passive", 8, 3, 2, ["metal_riposte"],
			"+{v}% critical hit chance.", 4, {"crit_chance": 0.04}),
		_n("metal_perfect_form", "Perfect Form", "keystone", 7, 4, 1, ["metal_hailstorm", "metal_silverglint"],
			"Each perfect parry fully restores your stamina and takes 2 seconds off every cooldown.", 0, {}),

		_n("metal_colossus", "Argent Colossus", "ultimate", 4, 5, 1, [],
			"Grow a quarter taller in living silver for 10 seconds: take half damage, never stagger, and every heavy attack sends out a shockwave.", 0, {},
			{"id": "argent_colossus", "cd": 100.0, "cost": 40.0, "res": "stamina"}),
	]


# --- Tidebound (water) --------------------------------------------------------

static func _water() -> Array:
	return [
		# Current: control
		_n("water_undertow", "Undertow", "active", 1, 0, 1, [],
			"A rope of water seizes the enemy you face (20 m) and hauls it to you, slowed and off balance.", 0, {},
			{"id": "undertow", "cd": 10.0, "cost": 18.0, "res": "mana"}),
		_n("water_cold_depths", "Cold Depths", "passive", 0, 1, 2, ["water_undertow"],
			"Your slows last {v}% longer, and +10% frost resistance per rank.", 25, {"slow_pct": 0.25, "resist_frost": 0.1}),
		_n("water_ebb", "Ebb", "passive", 2, 1, 3, ["water_undertow"],
			"+{v} maximum mana.", 12, {"max_mana": 12.0}),
		_n("water_tidal_step", "Tidal Step", "upgrade", 1, 2, 1, ["water_cold_depths", "water_ebb"],
			"Dodge rolls leave a slick of water behind for 3 seconds that trips anything that crosses it.", 0, {}),
		_n("water_maelstrom", "Maelstrom Pull", "upgrade", 0, 3, 1, ["water_tidal_step"],
			"Undertow drags in every enemy within 6 m of its target.", 0, {}),
		_n("water_drowning", "Drowning Weight", "passive", 2, 3, 2, ["water_tidal_step"],
			"Slowed enemies take {v}% more damage from you.", 10, {"vs_slowed_pct": 0.1}),
		_n("water_riptide_grip", "Riptide Grip", "keystone", 1, 4, 1, ["water_maelstrom", "water_drowning"],
			"Whatever Undertow pulls in is frozen in place for 1.5 seconds, and you get 25 stamina back.", 0, {}),

		# Deep: sorcery
		_n("water_wellspring", "Wellspring", "passive", 4, 0, 3, [],
			"Mana returns {v}% faster.", 12, {"mana_regen_pct": 0.12}),
		_n("water_tidal_lance", "Tidal Lance", "active", 3, 1, 1, ["water_wellspring"],
			"Hurl a lance of pressurised water that pierces through every enemy in a line.", 0, {},
			{"id": "tidal_lance", "cd": 8.0, "cost": 24.0, "res": "mana"}),
		_n("water_pressure", "Pressure", "passive", 5, 1, 3, ["water_wellspring"],
			"+{v}% spell and ability damage.", 6, {"dmg_magic_pct": 0.06, "dmg_ability_pct": 0.06}),
		_n("water_refraction", "Refraction", "passive", 4, 2, 2, ["water_tidal_lance", "water_pressure"],
			"{v}% of arrows, bolts and spells bend around you and miss.", 12, {"projectile_evade": 0.12}),
		_n("water_trident", "Trident", "upgrade", 3, 3, 1, ["water_refraction"],
			"Tidal Lance throws three lances in a fan.", 0, {}),
		_n("water_brine", "Brine", "passive", 5, 3, 2, ["water_refraction"],
			"Abilities cost {v}% less.", 8, {"ability_cost_pct": -0.08}),
		_n("water_abyssal_tide", "Abyssal Tide", "keystone", 4, 4, 1, ["water_trident", "water_brine"],
			"While your mana is above 80%, spells and abilities deal 30% more damage.", 0, {}),

		# Mist: survival
		_n("water_rain_cleanse", "Rain Cleanse", "active", 7, 0, 1, [],
			"A brief rain washes away burning, bleeding, poison and slows, and heals 15% of your health.", 0, {},
			{"id": "rain_cleanse", "cd": 20.0, "cost": 20.0, "res": "mana"}),
		_n("water_flowing_form", "Flowing Form", "passive", 6, 1, 3, ["water_rain_cleanse"],
			"Dodge rolls cost {v}% less stamina.", 10, {"dodge_cost_pct": -0.1}),
		_n("water_mistveil", "Mistveil", "passive", 8, 1, 2, ["water_rain_cleanse"],
			"Take {v}% less damage from arrows, bolts and spells.", 8, {"projectile_taken_pct": -0.08}),
		_n("water_tidecaller", "Tidecaller", "passive", 7, 2, 3, ["water_flowing_form", "water_mistveil"],
			"Move {v}% faster and carry 5 more stamina.", 3, {"move_speed_pct": 0.03, "max_stamina": 5.0}),
		_n("water_monsoon", "Monsoon", "upgrade", 6, 3, 1, ["water_tidecaller"],
			"Rain Cleanse heals another 20% over 5 seconds and slows enemies caught in it.", 0, {}),
		_n("water_still_water", "Still Water", "passive", 8, 3, 2, ["water_tidecaller"],
			"Regenerate {v} more health a second.", 1.5, {"health_regen": 1.5}),
		_n("water_ever_changing", "Ever-Changing", "keystone", 7, 4, 1, ["water_monsoon", "water_still_water"],
			"Once every 45 seconds, a blow that would kill you turns you to water instead: no damage for 2 seconds and 30% health back.", 0, {}),

		_n("water_deluge", "Riptide Deluge", "ultimate", 4, 5, 1, [],
			"Call a wall of sea that sweeps everything in front of you (12 m): heavy damage, a huge shove and a stagger.", 0, {},
			{"id": "riptide_deluge", "cd": 95.0, "cost": 70.0, "res": "mana"}),
	]


# --- Wyrmkin (dragon) ---------------------------------------------------------

static func _dragon() -> Array:
	return [
		# Flame
		_n("dragon_ember_breath", "Ember Breath", "active", 1, 0, 1, [],
			"Breathe a cone of fire (6 m): fire damage, and everything caught keeps burning.", 0, {},
			{"id": "ember_breath", "cd": 9.0, "cost": 20.0, "res": "mana"}),
		_n("dragon_kindling", "Kindling", "passive", 0, 1, 3, ["dragon_ember_breath"],
			"+{v}% ability damage.", 6, {"dmg_ability_pct": 0.06}),
		_n("dragon_smoulder", "Smoulder", "passive", 2, 1, 2, ["dragon_ember_breath"],
			"Your weapon hits have a {v}% chance to set the target burning.", 12, {"burn_on_hit": 0.12}),
		_n("dragon_dragonfire", "Dragonfire", "upgrade", 1, 2, 1, ["dragon_kindling", "dragon_smoulder"],
			"Ember Breath reaches 9 m in a wider cone and burns twice as hot.", 0, {}),
		_n("dragon_pyre", "Pyre", "passive", 0, 3, 3, ["dragon_dragonfire"],
			"Burning enemies take {v}% more damage from you.", 6, {"vs_burning_pct": 0.06}),
		_n("dragon_heat_haze", "Heat Haze", "passive", 2, 3, 2, ["dragon_dragonfire"],
			"+{v}% fire and frost resistance.", 10, {"resist_fire": 0.1, "resist_frost": 0.1}),
		_n("dragon_inferno_heart", "Inferno Heart", "keystone", 1, 4, 1, ["dragon_pyre", "dragon_heat_haze"],
			"Burning enemies you kill explode, scorching everything within 4 m.", 0, {}),

		# Scale
		_n("dragon_scaled", "Scaled", "passive", 4, 0, 3, [],
			"+{v}% armour.", 3, {"armor": 0.03}),
		_n("dragon_wingbeat", "Wingbeat", "active", 3, 1, 1, ["dragon_scaled"],
			"One beat of your wings throws you up and forward; you land in a slam that hurls back everything within 3.5 m.", 0, {},
			{"id": "wingbeat", "cd": 12.0, "cost": 25.0, "res": "stamina"}),
		_n("dragon_dragons_blood", "Dragon's Blood", "passive", 5, 1, 3, ["dragon_scaled"],
			"+{v} maximum health.", 10, {"max_health": 10.0}),
		_n("dragon_hoard", "Hoard Instinct", "passive", 4, 2, 2, ["dragon_wingbeat", "dragon_dragons_blood"],
			"Monsters drop {v}% more gold and merchants pay you 5% more per rank.", 10, {"gold_pct": 0.1, "sell_pct": 0.05}),
		_n("dragon_skyfall", "Skyfall", "upgrade", 3, 3, 1, ["dragon_hoard"],
			"Wingbeat carries you further and its landing is twice as wide and knocks foes flat.", 0, {}),
		_n("dragon_thick_hide", "Thick Hide", "passive", 5, 3, 2, ["dragon_hoard"],
			"+{v}% poise.", 20, {"max_poise_pct": 0.2}),
		_n("dragon_wyrms_resolve", "Wyrm's Resolve", "keystone", 4, 4, 1, ["dragon_skyfall", "dragon_thick_hide"],
			"Below 40% health you deal 20% more damage and take 15% less.", 0, {}),

		# Fury
		_n("dragon_fang_claw", "Fang and Claw", "passive", 7, 0, 3, [],
			"+{v}% melee damage.", 5, {"dmg_melee_pct": 0.05}),
		_n("dragon_war_roar", "War Roar", "active", 6, 1, 1, ["dragon_fang_claw"],
			"A roar that knocks monsters within 5 m off balance and lifts your damage by 20% for 8 seconds.", 0, {},
			{"id": "war_roar", "cd": 20.0, "cost": 20.0, "res": "stamina"}),
		_n("dragon_bloodlust", "Bloodlust", "passive", 8, 1, 2, ["dragon_fang_claw"],
			"Each kill heals {v}% of your health.", 5, {"kill_heal": 0.05}),
		_n("dragon_frenzy", "Frenzy", "passive", 7, 2, 3, ["dragon_war_roar", "dragon_bloodlust"],
			"Every hit you land gives back {v} stamina.", 3, {"hit_stamina": 3.0}),
		_n("dragon_terrify", "Terrifying Roar", "upgrade", 6, 3, 1, ["dragon_frenzy"],
			"War Roar reaches 9 m, staggers people too, and its fury lasts 12 seconds.", 0, {}),
		_n("dragon_rend", "Rend", "passive", 8, 3, 2, ["dragon_frenzy"],
			"Heavy attacks tear: {v}% of the hit bleeds out again over 3 seconds.", 25, {"bleed_heavy": 0.25}),
		_n("dragon_ascendant", "Draconic Ascendant", "keystone", 7, 4, 1, ["dragon_terrify", "dragon_rend"],
			"While War Roar burns, your hits set foes alight and heal you for 5% of the damage.", 0, {}),

		_n("dragon_wyrms_wrath", "Wyrm's Wrath", "ultimate", 4, 5, 1, [],
			"Unleash a roaring firestorm: three waves of flame burst out around you (7 m) over 3 seconds, leaving everything burning.", 0, {},
			{"id": "wyrms_wrath", "cd": 100.0, "cost": 60.0, "res": "mana"}),
	]
