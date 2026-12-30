class_name SkillTreeData
extends RefCounted
## Every skill tree the Skills tab shows: your class tree first (three
## branches and an ultimate, from ClassSkillTrees), then the three disciplines
## anyone can learn (Blade & Hammer, Staff & Wand, Wanderer).
##
## What a rank does lives in each node's "mods" (numbers SkillRuntime adds up)
## or, for the special ones, in SkillRuntime / SkillAbilities by id.
##
## Node keys (both kinds of tree):
##   id: StringName, name, kind: passive | active | upgrade | keystone | ultimate,
##   pos: Vector2i (column, row), max, requires: [ids] (any one of them),
##   requires_all: bool, level: player level needed, text ("{v}" = per_rank x rank),
##   per_rank, mods: {mod: per rank}, ability: {id, cd, cost, res} for actives,
##   capstone: bool (drawn larger).
## The last row of each discipline holds three oaths (kind "oath"): a strong
## promise with a price. You can keep only ONE oath across all three trees,
## until you unlearn everything.
## Tree keys: id, name, accent, cols, rows, nodes, is_class, branches.

## Levels at which the rows of a discipline open.
const DISCIPLINE_ROW_LEVEL := [1, 3, 7, 12, 18, 25]

const TREES := [
	{"id": "martial", "name": "Blade & Hammer", "accent": Color(0.85, 0.66, 0.30),
		"blurb": "Steel, timing and the patience to hold a swing.", "nodes": [
		{"id": &"martial_edge", "name": "Keen Edge", "pos": Vector2i(2, 0), "max": 3, "requires": [],
			"text": "Swords, daggers and axes deal {v}% more damage.", "per_rank": 5, "mods": {"dmg_blade_pct": 0.05}},
		{"id": &"martial_weight", "name": "Crushing Weight", "pos": Vector2i(1, 1), "max": 3, "requires": [&"martial_edge"],
			"text": "Hammers, maces and fists hit {v}% harder and break poise faster.", "per_rank": 6, "mods": {"dmg_blunt_pct": 0.06, "blunt_poise_pct": 0.1}},
		{"id": &"martial_riposte", "name": "Counterstroke", "pos": Vector2i(3, 1), "max": 2, "requires": [&"martial_edge"],
			"text": "Your parry window is {v} ms wider.", "per_rank": 30, "mods": {"parry_ms": 30.0}},
		{"id": &"martial_crossbow", "name": "Steady Draw", "pos": Vector2i(2, 2), "max": 2, "requires": [&"martial_weight", &"martial_riposte"],
			"text": "Bows and crossbows deal {v}% more damage.", "per_rank": 8, "mods": {"dmg_bow_pct": 0.08}},
		{"id": &"martial_sunder", "name": "Armour-Breaker", "pos": Vector2i(1, 3), "max": 1, "requires": [&"martial_crossbow"],
			"text": "Heavy attacks ignore a quarter of the target's armour.", "per_rank": 0, "mods": {"armor_pierce_heavy": 0.25}},
		{"id": &"martial_flurry", "name": "Crimson Flurry", "pos": Vector2i(3, 3), "max": 1, "requires": [&"martial_crossbow"],
			"text": "After a perfect parry, your next three hits deal 25% more.", "per_rank": 0, "mods": {}},
		{"id": &"martial_hold", "name": "The Held Blade", "pos": Vector2i(2, 4), "max": 1, "requires": [&"martial_sunder", &"martial_flurry"],
			"requires_all": true, "text": "Heavy attacks are 20% more likely to land a critical hit.", "per_rank": 0, "mods": {"heavy_crit_chance": 0.2}, "capstone": true},
		{"id": &"martial_wake", "name": "Follow Through", "pos": Vector2i(0, 2), "max": 2, "requires": [&"martial_weight"],
			"text": "Heavy blows also hit everything within 3 m of the target for {v}% of the damage.", "per_rank": 15, "mods": {"shockwave": 0.15}},
		{"id": &"martial_sidestep", "name": "Sidestep Cut", "pos": Vector2i(4, 2), "max": 2, "requires": [&"martial_riposte"],
			"text": "The first blow within a moment of a dodge deals {v}% more.", "per_rank": 20, "mods": {"dodge_strike_pct": 0.2}},
		{"id": &"martial_headsman", "name": "Headsman", "pos": Vector2i(0, 4), "max": 2, "requires": [&"martial_sunder", &"martial_wake"],
			"text": "Enemies under 30% health take {v}% more from you.", "per_rank": 12, "mods": {"execute_pct": 0.12}},
		{"id": &"martial_press", "name": "Press the Moment", "pos": Vector2i(4, 4), "max": 2, "requires": [&"martial_flurry", &"martial_sidestep"],
			"text": "Staggered enemies take {v}% more from you.", "per_rank": 15, "mods": {"stagger_pct": 0.15}},
		{"id": &"oath_unshielded", "name": "Oath of the Bare Chest", "pos": Vector2i(1, 5), "max": 1, "requires": [&"martial_headsman", &"martial_hold"],
			"text": "You deal 25% more with weapons held in the hand. You take 15% more from everything.", "per_rank": 0, "mods": {"dmg_melee_pct": 0.25, "dmg_taken_pct": 0.15}, "kind": "oath", "capstone": true},
		{"id": &"oath_stone", "name": "Oath of the Wall", "pos": Vector2i(2, 5), "max": 1, "requires": [&"martial_hold"],
			"text": "You take 18% less from everything and block better. You move 6% slower and deal 8% less.", "per_rank": 0, "mods": {"dmg_taken_pct": -0.18, "block_bonus": 0.1, "max_poise_pct": 0.4, "move_speed_pct": -0.06, "dmg_pct": -0.08}, "kind": "oath", "capstone": true},
		{"id": &"oath_hunter", "name": "Oath of the Last Blow", "pos": Vector2i(3, 5), "max": 1, "requires": [&"martial_press", &"martial_hold"],
			"text": "Enemies under 30% health take 45% more from you. Unhurt ones take 15% less.", "per_rank": 0, "mods": {"execute_pct": 0.45, "first_blood_pct": -0.15}, "kind": "oath", "capstone": true},
	]},
	{"id": "arcane", "name": "Staff & Wand", "accent": Color(0.55, 0.38, 1.0),
		"blurb": "Will, breath and the old words that bend the world.", "nodes": [
		{"id": &"arcane_spark", "name": "Spark of Will", "pos": Vector2i(2, 0), "max": 3, "requires": [],
			"text": "Spells deal {v}% more damage.", "per_rank": 5, "mods": {"dmg_magic_pct": 0.05}},
		{"id": &"arcane_channel", "name": "Deep Channel", "pos": Vector2i(1, 1), "max": 2, "requires": [&"arcane_spark"],
			"text": "Staves deal {v}% more damage.", "per_rank": 10, "mods": {"dmg_staff_pct": 0.1}},
		{"id": &"arcane_ward", "name": "Quick Wrist", "pos": Vector2i(3, 1), "max": 2, "requires": [&"arcane_spark"],
			"text": "Wands deal {v}% more damage.", "per_rank": 10, "mods": {"dmg_wand_pct": 0.1}},
		{"id": &"arcane_glyph", "name": "Glyphcraft", "pos": Vector2i(2, 2), "max": 2, "requires": [&"arcane_channel", &"arcane_ward"],
			"text": "Mana returns {v}% faster.", "per_rank": 15, "mods": {"mana_regen_pct": 0.15}},
		{"id": &"arcane_lance", "name": "Reservoir", "pos": Vector2i(1, 3), "max": 1, "requires": [&"arcane_glyph"],
			"text": "+25 maximum mana.", "per_rank": 0, "mods": {"max_mana": 25.0}},
		{"id": &"arcane_mirror", "name": "Mirror Ward", "pos": Vector2i(3, 3), "max": 1, "requires": [&"arcane_glyph"],
			"text": "+12% resistance to magic, fire, frost and shadow.", "per_rank": 0, "mods": {"resist_magic_all": 0.12}},
		{"id": &"arcane_starfall", "name": "Starfall", "pos": Vector2i(2, 4), "max": 1, "requires": [&"arcane_lance", &"arcane_mirror"],
			"requires_all": true, "text": "Abilities cool down 10% faster, and critical spells give back 6 mana.", "per_rank": 0, "mods": {"cd_pct": -0.1}, "capstone": true},
		{"id": &"arcane_leap", "name": "Leaping Spark", "pos": Vector2i(0, 2), "max": 2, "requires": [&"arcane_channel"],
			"text": "Spells leap to another enemy within 7 m for {v}% of the damage.", "per_rank": 15, "mods": {"chain": 0.15}},
		{"id": &"arcane_cold", "name": "Cold Thread", "pos": Vector2i(4, 2), "max": 2, "requires": [&"arcane_ward"],
			"text": "{v}% of your spells slow what they hit.", "per_rank": 20, "mods": {"spell_slow": 0.2}},
		{"id": &"arcane_kindling", "name": "Soul Kindling", "pos": Vector2i(0, 4), "max": 2, "requires": [&"arcane_lance", &"arcane_leap"],
			"text": "Each kill gives back {v} mana.", "per_rank": 8, "mods": {"mana_on_kill": 8.0}},
		{"id": &"arcane_unbroken", "name": "Unbroken Thought", "pos": Vector2i(4, 4), "max": 2, "requires": [&"arcane_mirror", &"arcane_cold"],
			"text": "When nothing has hurt you for 8 seconds, spells deal {v}% more.", "per_rank": 12, "mods": {"unhurt_magic_pct": 0.12}},
		{"id": &"oath_ash", "name": "Oath of Ash", "pos": Vector2i(1, 5), "max": 1, "requires": [&"arcane_kindling", &"arcane_starfall"],
			"text": "Spells deal 22% more and can set things alight. Your maximum health is 30 lower.", "per_rank": 0, "mods": {"dmg_magic_pct": 0.22, "burn_on_hit": 0.35, "max_health": -30.0}, "kind": "oath", "capstone": true},
		{"id": &"oath_echo", "name": "Oath of Echoes", "pos": Vector2i(2, 5), "max": 1, "requires": [&"arcane_starfall"],
			"text": "One ability in four is ready again at once. Abilities cost 15% more.", "per_rank": 0, "mods": {"ability_echo": 0.25, "ability_cost_pct": 0.15}, "kind": "oath", "capstone": true},
		{"id": &"oath_pool", "name": "Oath of the Still Pool", "pos": Vector2i(3, 5), "max": 1, "requires": [&"arcane_unbroken", &"arcane_starfall"],
			"text": "Abilities cost 30% less and hit 15% harder. Swung and shot weapons deal 15% less.", "per_rank": 0, "mods": {"ability_cost_pct": -0.3, "dmg_ability_pct": 0.15, "dmg_melee_pct": -0.15, "dmg_bow_pct": -0.15}, "kind": "oath", "capstone": true},
	]},
	{"id": "wander", "name": "Wanderer", "accent": Color(0.52, 0.80, 0.55),
		"blurb": "Everything that gets you over the Wall and home again.", "nodes": [
		{"id": &"wander_pack", "name": "Deep Pockets", "pos": Vector2i(2, 0), "max": 3, "requires": [],
			"text": "Carry {v} more weight.", "per_rank": 10, "mods": {"carry": 10.0}},
		{"id": &"wander_foot", "name": "Sure Footing", "pos": Vector2i(1, 1), "max": 2, "requires": [&"wander_pack"],
			"text": "Move {v}% faster.", "per_rank": 3, "mods": {"move_speed_pct": 0.03}},
		{"id": &"wander_haggle", "name": "Haggler", "pos": Vector2i(3, 1), "max": 3, "requires": [&"wander_pack"],
			"text": "Merchants pay you {v}% more.", "per_rank": 6, "mods": {"sell_pct": 0.06}},
		{"id": &"wander_sense", "name": "Pathfinder", "pos": Vector2i(2, 2), "max": 2, "requires": [&"wander_foot", &"wander_haggle"],
			"text": "Earn {v}% more experience.", "per_rank": 5, "mods": {"xp_pct": 0.05}},
		{"id": &"wander_scavenge", "name": "Scavenger", "pos": Vector2i(1, 3), "max": 2, "requires": [&"wander_sense"],
			"text": "Monsters drop an extra item {v}% of the time.", "per_rank": 10, "mods": {"drop_chance": 0.1}},
		{"id": &"wander_quiet", "name": "Field Dressing", "pos": Vector2i(3, 3), "max": 2, "requires": [&"wander_sense"],
			"text": "Food and tonics heal {v}% more.", "per_rank": 15, "mods": {"heal_item_pct": 0.15}},
		{"id": &"wander_last", "name": "Last Breath", "pos": Vector2i(2, 4), "max": 1, "requires": [&"wander_scavenge", &"wander_quiet"],
			"requires_all": true, "text": "Once per crossing, a killing blow leaves you on 1 health instead.", "per_rank": 0, "mods": {}, "capstone": true},
		{"id": &"wander_fresh", "name": "Fresh Eyes", "pos": Vector2i(0, 2), "max": 2, "requires": [&"wander_foot"],
			"text": "Unhurt enemies take {v}% more from you.", "per_rank": 12, "mods": {"first_blood_pct": 0.12}},
		{"id": &"wander_whisper", "name": "Old Stones Talk", "pos": Vector2i(4, 2), "max": 2, "requires": [&"wander_haggle"],
			"text": "Hidden places whisper to you from {v}% farther away.", "per_rank": 50, "mods": {"secret_sense": 0.5}},
		{"id": &"wander_hardened", "name": "Trail-Hardened", "pos": Vector2i(0, 4), "max": 2, "requires": [&"wander_scavenge", &"wander_fresh"],
			"text": "+{v} maximum health, and you are harder to stagger.", "per_rank": 12, "mods": {"max_health": 12.0, "max_poise_pct": 0.1}},
		{"id": &"wander_moon", "name": "Moon-Touched", "pos": Vector2i(4, 4), "max": 2, "requires": [&"wander_quiet", &"wander_whisper"],
			"text": "At night, +{v}% critical hit chance.", "per_rank": 6, "mods": {"night_crit": 0.06}},
		{"id": &"oath_road", "name": "Oath of the Long Road", "pos": Vector2i(1, 5), "max": 1, "requires": [&"wander_hardened", &"wander_last"],
			"text": "Move 10% faster, and 8% of blows miss you. You can carry 20 less.", "per_rank": 0, "mods": {"move_speed_pct": 0.1, "evade_chance": 0.08, "carry": -20.0}, "kind": "oath", "capstone": true},
		{"id": &"oath_hoard", "name": "Oath of the Hoard", "pos": Vector2i(2, 5), "max": 1, "requires": [&"wander_last"],
			"text": "Monsters drop an extra item 25% of the time, and those who carry gold drop 30% more. You earn 10% less experience.", "per_rank": 0, "mods": {"drop_chance": 0.25, "gold_pct": 0.3, "xp_pct": -0.1}, "kind": "oath", "capstone": true},
		{"id": &"oath_night", "name": "Oath of the Night", "pos": Vector2i(3, 5), "max": 1, "requires": [&"wander_moon", &"wander_last"],
			"text": "At night you deal 22% more. By day you deal 6% less.", "per_rank": 0, "mods": {"night_dmg_pct": 0.22, "day_dmg_pct": -0.06}, "kind": "oath", "capstone": true},
	]},
]

static var _trees_cache: Array = []
static var _trees_class := ""
static var _index: Dictionary = {}


## Class tree first, then the disciplines.
static func trees() -> Array:
	var cid: String = PlayerChoice.class_id if ClassCatalog.is_valid(PlayerChoice.class_id) else "shadow"
	if _trees_class == cid and not _trees_cache.is_empty():
		return _trees_cache
	var out: Array = []
	var info := ClassCatalog.get_info(cid)
	var nodes: Array = []
	for n in ClassSkillTrees.nodes(cid):
		var d: Dictionary = n.duplicate(true)
		d["pos"] = Vector2i(n.col, n.row)
		d["requires"] = n.req
		d["capstone"] = n.kind in ["keystone", "ultimate"]
		nodes.append(d)
	out.append({"id": cid, "name": info.get("name", "Class"), "accent": info.get("accent", Color.WHITE),
			"blurb": info.get("tagline", ""), "nodes": nodes, "is_class": true, "cols": 9, "rows": 6,
			"branches": ClassSkillTrees.BRANCHES.get(cid, [])})
	for t in TREES:
		var td: Dictionary = t.duplicate(true)
		td["cols"] = 5
		td["rows"] = 6
		td["is_class"] = false
		for n in td.nodes:
			n["level"] = DISCIPLINE_ROW_LEVEL[n.pos.y]
			if not n.has("kind"):
				n["kind"] = "keystone" if n.get("capstone", false) else "passive"
		out.append(td)
	_trees_cache = out
	_trees_class = cid
	_index.clear()
	for t in out:
		for n in t.nodes:
			_index[n.id] = n
	return out


static func get_node_info(id: StringName) -> Dictionary:
	trees()
	return _index.get(StringName(id), {})


static func tree_of(id: StringName) -> Dictionary:
	for t in trees():
		for n in t.nodes:
			if n.id == id:
				return t
	return {}


## Why a node can't be learned right now, or "" when it can (points aside).
static func blocker(id: StringName) -> String:
	var n := get_node_info(id)
	if n.is_empty():
		return "Unknown skill."
	if PlayerData.rank_of(id) >= int(n.max):
		return "Mastered."
	if PlayerData.level < int(n.get("level", 1)):
		return "Opens at level %d." % int(n.level)
	if n.get("kind", "") == "oath" and sworn() != &"":
		return "You have sworn the %s. One oath at a time." % get_node_info(sworn()).name
	if n.get("kind", "") == "ultimate":
		var t := tree_of(id)
		for o in t.nodes:
			if o.get("kind", "") == "keystone" and PlayerData.rank_of(o.id) > 0:
				return ""
		return "Needs a keystone from any branch."
	var req: Array = n.get("requires", [])
	if req.is_empty():
		return ""
	var names: Array = []
	for r in req:
		names.append(get_node_info(r).get("name", String(r)))
	if n.get("requires_all", false):
		for r in req:
			if PlayerData.rank_of(r) == 0:
				return "Needs " + " and ".join(names) + "."
		return ""
	for r in req:
		if PlayerData.rank_of(r) > 0:
			return ""
	return "Needs " + " or ".join(names) + "."


## The oath you keep, or &"".
static func sworn() -> StringName:
	for id: StringName in PlayerData.learned:
		if String(id).begins_with("oath_") and PlayerData.rank_of(id) > 0:
			return id
	return &""


static func can_learn(id: StringName) -> bool:
	return blocker(id) == ""


## Description text with the rank's number filled in.
static func describe(n: Dictionary, rank: int) -> String:
	var t: String = n.get("text", "")
	if "{v}" in t:
		var v := float(n.get("per_rank", 0)) * maxi(rank, 1)
		t = t.replace("{v}", _num(v))
	return t


static func _num(v: float) -> String:
	return str(int(round(v))) if absf(v - round(v)) < 0.01 else "%.1f" % v


## The active abilities the player has learned, in tree order.
static func learned_actives() -> Array:
	var out: Array = []
	for t in trees():
		for n in t.nodes:
			if n.has("ability") and PlayerData.rank_of(n.id) > 0:
				out.append(n)
	return out


## Total points spent in a tree.
static func points_in(tree: Dictionary) -> int:
	var s := 0
	for n in tree.nodes:
		s += PlayerData.rank_of(n.id)
	return s
