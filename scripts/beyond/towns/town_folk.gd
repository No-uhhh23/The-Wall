class_name TownFolk
extends RefCounted
## What the people of the three towns look like, and what their shops sell.
## Names, ages and trades: BeyondTowns.TOWNS. What they say: TownLines.

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const ADVENTURER := preload("res://scenes/characters/adventurer.tscn")
const VrmBody := preload("res://scripts/characters/vrm_body.gd")
const Wardrobe := preload("res://scripts/characters/wardrobe.gd")

## key: [class (build), hair style, hair, eyes, skin 0-4, beard, height, clothes]
## Clothes: pieces of armour worn over everything, then for those with a trade
## their work clothes and which of the town's DYES. Only guards, the Captain and
## Nine go in armour alone.
## Hair styles: VrmBody.HAIR_STYLES. Faces are always bare.
const LOOKS := {
	# Stillreed: undyed cloth, moss and bark, nothing that rings.
	"oona": ["life", 2, Color(0.72, 0.72, 0.68), Color(0.40, 0.52, 0.42), 1, 0, 0.94, ["thornbark_hands"], "folk_gown", 0],
	"hesk": ["shadow", 8, Color(0.52, 0.50, 0.46), Color(0.44, 0.44, 0.40), 0, 3, 1.02, [], "folk_coat", 3],
	"tilly": ["water", 4, Color(0.62, 0.42, 0.20), Color(0.36, 0.62, 0.60), 1, 0, 0.95, ["thornbark_hands"], "folk_vest", 2],
	"ferrin": ["metal", 9, Color(0.20, 0.17, 0.12), Color(0.32, 0.48, 0.38), 2, 1, 1.05, ["crowfoot_feet"], "folk_vest", 1],
	"marl": ["dragon", 3, Color(0.24, 0.16, 0.10), Color(0.42, 0.32, 0.20), 3, 2, 1.0, [], "folk_smith", 4],
	"nessa": ["shadow", 0, Color(0.12, 0.10, 0.10), Color(0.50, 0.42, 0.24), 3, 0, 0.99, ["traveler_feet"], "folk_coat", 4],
	"dob": ["life", 7, Color(0.66, 0.62, 0.50), Color(0.52, 0.70, 0.40), 1, 3, 0.95, [], "folk_coat", 2],
	"wyn": ["life", 3, Color(0.46, 0.27, 0.14), Color(0.42, 0.30, 0.20), 2, 0, 0.98, [], "folk_gown", 3],
	# Candlewake: black iron, soot-dark leather, a warm edge here and there.
	"edda": ["metal", 0, Color(0.42, 0.40, 0.40), Color(0.60, 0.46, 0.22), 1, 0, 1.04, ["wallwarden_chest", "bogiron_legs", "wallwarden_feet", "bogiron_hands"]],
	"osk": ["dragon", 4, Color(0.80, 0.78, 0.72), Color(0.48, 0.36, 0.20), 1, 3, 0.96, ["traveler_hands"], "folk_coat", 3],
	"mirren": ["life", 1, Color(0.70, 0.36, 0.12), Color(0.66, 0.48, 0.18), 2, 0, 1.0, ["traveler_hands"], "folk_smith", 2],
	"jonah": ["shadow", 2, Color(0.10, 0.10, 0.12), Color(0.78, 0.80, 0.84), 0, 0, 1.02, ["gravewatch_feet"], "folk_coat", 1],
	"petra": ["dragon", 2, Color(0.34, 0.12, 0.07), Color(0.52, 0.34, 0.16), 3, 0, 1.05, ["bogiron_hands"], "folk_smith", 4],
	"lumen": ["water", 3, Color(0.90, 0.86, 0.76), Color(0.46, 0.54, 0.70), 0, 0, 0.98, [], "folk_gown", 0],
	"hob": ["dragon", 5, Color(0.46, 0.20, 0.10), Color(0.36, 0.28, 0.18), 2, 2, 1.0, [], "folk_smith", 3],
	"pike": ["metal", 0, Color(0.56, 0.38, 0.18), Color(0.34, 0.50, 0.64), 1, 0, 1.03, ["bogiron_chest", "outrider_legs", "bogiron_feet", "outrider_hands"]],
	# Nevertide: ship's blues and corals, scale and salt.
	"ysabeau": ["water", 4, Color(0.74, 0.76, 0.80), Color(0.30, 0.56, 0.66), 2, 0, 1.03, ["tidescale_chest", "outrider_legs", "tidescale_feet", "traveler_hands"]],
	"dacre": ["shadow", 5, Color(0.10, 0.09, 0.08), Color(0.36, 0.30, 0.22), 4, 1, 1.0, ["tollkeeper_feet"], "folk_vest", 1],
	"barnaby": ["metal", 7, Color(0.86, 0.86, 0.84), Color(0.36, 0.52, 0.62), 2, 3, 0.95, [], "folk_coat", 1],
	"coralie": ["dragon", 1, Color(0.86, 0.38, 0.24), Color(0.22, 0.62, 0.60), 2, 0, 0.97, ["outrider_feet"], "folk_vest", 0],
	"zuri": ["shadow", 2, Color(0.07, 0.06, 0.06), Color(0.44, 0.26, 0.14), 4, 0, 1.04, [], "folk_gown", 0],
	"tobias": ["dragon", 6, Color(0.30, 0.16, 0.09), Color(0.32, 0.44, 0.34), 3, 2, 1.01, [], "folk_smith", 3],
	"ilario": ["water", 9, Color(0.36, 0.32, 0.30), Color(0.44, 0.36, 0.22), 2, 1, 1.04, ["tollkeeper_feet"], "folk_coat", 2],
	"nine": ["water", 3, Color(0.34, 0.46, 0.50), Color(0.56, 0.86, 0.90), 0, 0, 0.98, ["tidescale_chest", "pilgrim_legs"]],
}

## Those who only live here, going about: what they are called, their clothes.
const WALKERS := {
	"stillreed": {"n": 10, "night": 3, "pace": 1.15, "names": {"female": ["A Weaver", "A Reedcutter", "A Moss-layer"], "male": ["A Reedcutter", "An Eel-man", "A Weaver"]}},
	"candlewake": {"n": 11, "night": 9, "pace": 1.6, "names": {"female": ["A Lampwright", "A Brickmaker", "One of the Watch"], "male": ["A Wick-cutter", "A Kiln-hand", "One of the Watch"]},
		"sets": ["bogiron", "gravewatch", "outrider", "traveler"]},
	"nevertide": {"n": 6, "night": 0, "pace": 1.5, "names": {"female": ["A Deckhand", "A Netmender", "A Rigger"], "male": ["A Deckhand", "A Caulker", "A Rigger"]}},
}

## What a town's wool is dyed with, from the few pots it has.
const DYES := {
	"stillreed": [Color("647045"), Color("5f6f46"), Color("74703d"), Color("847c5d"), Color("556250"), Color("614d2f")],      # moss, rush, peat
	"candlewake": [Color("95886d"), Color("4a4341"), Color("726551"), Color("6c594a"), Color("653628"), Color("7c7265")],     # undyed, soot, brick
	"nevertide": [Color("a16451"), Color("45737e"), Color("335468"), Color("a3876d"), Color("8b4e45"), Color("638782")],      # faded coral, sea blue, sand
}
## Trades that want an apron, by what somebody is called; everybody else takes what comes.
const APRON := ["A Kiln-hand", "A Brickmaker", "A Moulder", "A Candle-dipper", "A Ship's Cook", "A Shipwright", "A Caulker", "An Eel-man", "An Eel-fisher"]
const GARBS := {"male": ["folk_vest", "folk_vest", "folk_coat"], "female": ["folk_gown", "folk_gown", "folk_vest", "folk_coat"]}
## Whoever stands guard keeps their iron on.
const GUARDS := ["One of the Watch"]

## Food and light made here and nowhere else.
const GOODS := {
	&"cold_eel": {"name": "Cold Eel", "rarity": "common", "heal": 32, "value": 5, "weight": 0.4, "description": "Cured in salt and marsh herbs, because smoke would mean a fire. Eaten in silence, and best that way."},
	&"moss_cake": {"name": "Moss Cake", "rarity": "common", "heal": 22, "value": 2, "weight": 0.2, "description": "Soft all the way through. In Stillreed a crust is bad manners."},
	&"marsh_glow": {"name": "Sip of Marsh-glow", "rarity": "uncommon", "heal": 60, "value": 17, "weight": 0.3, "description": "A mouthful of living light. Dob would like you to thank it first."},
	&"ember_honey": {"name": "Ember Honey", "rarity": "uncommon", "heal": 55, "value": 15, "weight": 0.3, "description": "From bees that drink warmth out of the ground. It tastes of campfires and stays warm in the jar."},
	&"standing_stew": {"name": "Standing Stew", "rarity": "common", "heal": 36, "value": 5, "weight": 0.5, "description": "On the fire at the Second Shift since Hob's grandmother. Same stew."},
	&"wakebread": {"name": "Wakebread", "rarity": "common", "heal": 24, "value": 2, "weight": 0.2, "description": "Black bread with whole coffee berries in it. Nobody in Candlewake has ever finished one and yawned."},
	&"ships_biscuit": {"name": "Ship's Biscuit", "rarity": "common", "heal": 26, "value": 2, "weight": 0.3, "description": "Baked for a voyage a hundred and ten years ago. It has not got any worse."},
	&"night_catch": {"name": "Night Catch", "rarity": "uncommon", "heal": 58, "value": 16, "weight": 0.4, "description": "A fish nobody has a name for, netted out of the dry air. Cooked it is quite solid."},
	&"tide_broth": {"name": "Tide Broth", "rarity": "rare", "heal": 95, "value": 32, "weight": 0.3, "description": "Strained from the ghost sea at high water. Cold, salt, and you can hear gulls while you drink it."},
}

const ARMOUR := ["head", "chest", "hands", "legs", "feet"]
const SHOPS := {
	"eel_house": {"title": "The Eel House  ·  food, all of it quiet", "sells": [{"ids": [&"cold_eel", &"moss_cake", &"trail_rations"]}], "stock_size": 3, "buys": ["consumable"], "buy_rate": 0.5},
	"rush_sole": {"title": "Rush & Sole  ·  soft boots, cloaks, quiet things", "sells": [{"kind": "armor", "slots": ["feet", "legs", "hands"], "tier_max": 3}, {"ids": [PlayerData.ARROW]}], "stock_size": 9, "buys": ["armor"], "buy_rate": 0.45},
	"glow_jars": {"title": "The Glow Jars  ·  lamps and tonics", "sells": [{"ids": [&"marsh_glow", &"minor_tonic", &"greater_tonic", &"minor_mana_vial", &"greater_mana_vial"]}], "stock_size": 5, "buys": ["consumable", "loot"], "buy_rate": 0.5},
	"soft_landing": {"title": "The Soft Landing  ·  beds and supper", "sells": [{"ids": [&"moss_cake", &"cold_eel", &"hearthbread"]}], "stock_size": 3, "buys": ["consumable"], "buy_rate": 0.5},
	"chandlery": {"title": "The Chandlery  ·  candles, salves, small lights", "sells": [{"ids": [&"minor_tonic", &"greater_tonic", &"minor_mana_vial", &"greater_mana_vial", &"wakebread"]}], "stock_size": 5, "buys": ["consumable", "loot"], "buy_rate": 0.5},
	"hives": {"title": "The Ember Hives  ·  wax and honey", "sells": [{"ids": [&"ember_honey", &"minor_tonic"]}], "stock_size": 2, "buys": ["loot"], "buy_rate": 0.55},
	"kiln_tongs": {"title": "Kiln & Tongs  ·  weapons, plate, hard bargains", "sells": [{"kind": "weapon", "weapon_types": ["longsword", "axe", "hammer", "mace", "maul", "greataxe", "greatsword", "halberd"], "tier_max": 3}, {"kind": "armor", "slots": ARMOUR, "tier_max": 3}, {"weapon_types": ["shield"], "tier_max": 3}, {"ids": [PlayerData.ARROW]}], "stock_size": 12, "buys": ["weapon", "armor"], "buy_rate": 0.45, "ore_rate": 1.2, "forge": true},
	"second_shift": {"title": "The Second Shift  ·  stew, beds, never shut", "sells": [{"ids": [&"standing_stew", &"wakebread", &"ember_honey"]}], "stock_size": 3, "buys": ["consumable"], "buy_rate": 0.5},
	"good_measure": {"title": "The Good Measure  ·  ship's stores, counted", "sells": [{"kind": "weapon", "weapon_types": ["saber", "falchion", "spear", "crossbow", "dagger"], "tier_max": 3}, {"ids": [&"ships_biscuit", &"trail_rations", &"minor_tonic"]}, {"ids": [PlayerData.ARROW]}], "stock_size": 10, "buys": ["all"], "buy_rate": 0.45},
	"night_nets": {"title": "Night Nets  ·  whatever came up", "sells": [{"ids": [&"night_catch", &"tide_broth"]}, {"kind": "loot", "tier_max": 9}], "stock_size": 6, "buys": ["loot"], "buy_rate": 0.55},
	"second_wife": {"title": "The Second Wife  ·  sailcloth and seams", "sells": [{"kind": "armor", "slots": ["chest", "legs", "head"], "tier_max": 3}], "stock_size": 8, "buys": ["armor"], "buy_rate": 0.45},
	"capsize": {"title": "The Capsize  ·  bed and board", "sells": [{"ids": [&"ships_biscuit", &"night_catch", &"hearthbread"]}], "stock_size": 3, "buys": ["consumable"], "buy_rate": 0.5},
	"compass_rose": {"title": "The Compass Rose  ·  charts", "sells": [{"ids": TreasureMaps.SOLD}], "stock_size": 3, "buys": ["map"], "buy_rate": 1.0},
}


static func register_goods() -> void:
	var all := {}
	for id: StringName in GOODS:
		var g: Dictionary = GOODS[id]
		all[id] = {"name": g.name, "kind": "consumable", "slot": "", "rarity": g.rarity, "weapon_type": "", "stats": {"heal": g.heal}, "value": g.value, "weight": g.weight, "description": g.description}
	PlayerData.register_items(all)


## The shop of a named person, in ShopCatalog's own form ({} when they keep none).
## Kept out of ShopCatalog.SHOPS: that list is the outpost's.
static func shop(town: String, key: String) -> Dictionary:
	var trade: String = BeyondTowns.TOWNS[town].people[key][3]
	if trade == "":
		return {}
	var s: Dictionary = SHOPS[trade].duplicate()
	s["id"] = "town_" + trade
	s["keeper"] = BeyondTowns.person_name(town, key)
	var hello := TownLines.of(town, key, "shop")
	s["greeting"] = hello.pick_random() if not hello.is_empty() else ""
	return s


## A named person, not yet in the tree. Dress them (`dress`) once they are.
static func named(town: String, key: String) -> Adventurer:
	var who: Array = BeyondTowns.TOWNS[town].people[key]
	var l: Array = LOOKS[key]
	var a := _body(town, who[0], who[1], l[0], float(who[2]), {"hair_style": l[1], "hair_color": l[2], "eye_color": l[3], "skin": l[4], "beard": l[5], "height": l[6]})
	a.name = "Town_" + key
	a.set_meta("person", key)
	a.set_meta("wear", l[7])
	if l.size() > 8:
		a.set_meta("garb", [l[8], DYES[town][l[9]]])
	return a


## Somebody of the town without a name: the same `i` is always the same person.
static func walker(town: String, i: int) -> Adventurer:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s walker %d" % [town, i])
	var w: Dictionary = WALKERS[town]
	var sex: String = ["female", "male"][i % 2]
	var hair: Color = [Color(0.10, 0.08, 0.07), Color(0.30, 0.19, 0.11), Color(0.52, 0.34, 0.17), Color(0.44, 0.17, 0.08), Color(0.68, 0.56, 0.36)][rng.randi() % 5]
	var a := _body(town, w.names[sex][rng.randi() % 3], sex, ["life", "metal", "water", "dragon", "shadow"][rng.randi() % 5], rng.randf_range(20.0, 66.0),
		{"hair_style": rng.randi() % 5 if sex == "female" else [0, 2, 3, 5, 7, 9, 11, 12, 13, 14, 15][rng.randi() % 11], "hair_color": hair, "skin": rng.randi() % 5, "height": rng.randf_range(0.94, 1.06)})
	a.name = "Townsfolk_%d" % i
	if a.display_name in GUARDS:
		var wear := []
		for slot: String in ["chest", "legs", "feet", "hands"]:
			if slot != "hands" or rng.randf() < 0.5:
				wear.append("%s_%s" % [w.sets[rng.randi() % w.sets.size()], slot])
		a.set_meta("wear", wear)
	else:
		_work_clothes(a, town, rng.randi())
	return a


static func _work_clothes(a: Adventurer, town: String, draw: int) -> void:
	var pool: Array = GARBS[a.sex]
	a.set_meta("wear", [])
	a.set_meta("garb", ["folk_smith" if a.display_name in APRON else pool[draw % pool.size()], DYES[town][(draw / 16) % DYES[town].size()]])


## Somebody at a place of work (TownWork), and the young ones who run errands.
static func worker(town: String, i: int, kind: String) -> Adventurer:
	var a := walker(town, 100 + i)
	a.name = "Work_%d" % i
	var called: Dictionary = {"sleep": "Asleep", "dip": "A Candle-dipper", "press": "A Moulder", "weave": "A Weaver", "fish": "A Night-angler" if town == "nevertide" else "An Eel-fisher", "sew": "A Sailmaker", "hammer": "A Shipwright", "stir": "A Ship's Cook"}
	a.display_name = called.get(kind, a.display_name)
	if kind in ["sweep", "lap"] and a.display_name in GUARDS:
		a.display_name = "A Wick-cutter"
	if not a.display_name in GUARDS:
		_work_clothes(a, town, hash("%s clothes %d" % [town, i]))
		if kind in ["sit", "lap"] and a.get_meta("garb")[0] == "folk_smith":
			a.get_meta("garb")[0] = "folk_vest"         # leather doesn't fold over a knee
	return a


static func apprentice(town: String, i: int) -> Adventurer:
	var a := walker(town, 200 + i)
	a.name = "Apprentice_%d" % i
	a.display_name = "An Apprentice"
	_work_clothes(a, town, hash("%s young %d" % [town, i]))
	a.set_meta("age", 16.0)
	var f: Dictionary = a.get_meta("features")
	f["height"] = 0.84 + 0.03 * (i % 2)
	f["beard"] = 0
	a.walk_speed = WALKERS[town].pace * 1.7
	return a


static func _body(town: String, who: String, sex: String, cls: String, age: float, features: Dictionary) -> Adventurer:
	var a: Adventurer = ADVENTURER.instantiate()
	a.display_name = who
	a.sex = sex
	a.class_id = cls
	a.walk_speed = WALKERS[town].pace
	a.built_in_steps = true
	a.set_meta("age", age)
	a.set_meta("features", features)
	a.set_meta("town_id", town)
	for g: String in ["npcs", "town_people"]:
		a.add_to_group(g)
	return a


## Builds and dresses somebody new (built_in_steps) piece by piece, a frame each: all at once cost a frame of up to 25 ms.
## Nobody sees or finds them meanwhile. False if they were taken away before they were done.
static func make(a: Adventurer) -> bool:
	var tree := a.get_tree()
	var groups := ["npcs", "town_people"]
	for g: String in groups:
		a.remove_from_group(g)
	if a.has_meta("garb"):
		a.look.set_cloak_visible(false)
		a.look.set_garb(a.get_meta("garb")[0], a.get_meta("garb")[1])      # not built yet: only noted
	await _read_files(a)
	Pace.mark("townsperson: begun")
	if not _there(a):
		return false
	await a.look.build_in_steps()
	if not _there(a):
		return false
	await Wardrobe.dress(a, a.get_meta("wear"))
	await tree.process_frame
	if not _there(a):
		return false
	_light_shadow(a)
	for g: String in groups:
		a.add_to_group(g)
	Pace.mark("townsperson: dressed")
	return true


static var _files := {}          # path -> what was read for them, kept for the next one


## Clothes, hair and body from disk, on a thread: read inside a frame the first of a kind stopped the picture for 20 to 50 ms.
static func _read_files(a: Adventurer) -> void:
	var tree := a.get_tree()
	var sex := a.sex
	var people := CharacterLook.PEOPLE
	var need := [people + "body_%s.res" % sex, people + "head_%s.res" % sex]
	if a.has_meta("garb"):
		need.append_array([people + "folk_legs_%s.res" % sex, people + "folk_feet_%s.res" % sex])
		for slot: String in ["head", "chest", "hands"]:
			need.append(people + "%s_%s_%s.res" % [a.get_meta("garb")[0], slot, sex])
	else:
		for slot: String in CharacterLook.GARB_SLOTS:
			need.append(people + "garb_%s_%s_%s.res" % [a.class_id, slot, sex])
	for piece: String in a.get_meta("wear"):
		need.append(people + "%s_%s.res" % [piece, sex])
	var looks: Dictionary = a.get_meta("features")
	var styles: Array = VrmBody.HAIR_STYLES[sex]
	need.append(styles[clampi(int(looks.get("hair_style", 0)), 0, styles.size() - 1)])
	if int(looks.get("beard", 0)) > 0:
		need.append_array([VrmBody.BEARDS[mini(int(looks.beard), VrmBody.BEARDS.size() - 1)], VrmBody.BEARD_SHADE])
	for table: Dictionary in [CharacterMaterials.BODY_SHADERS, CharacterMaterials.CLOAK_SHADERS]:
		if table.has(a.class_id):
			need.append(CharacterMaterials.DIR + String(table[a.class_id]))
	await tree.process_frame
	for path: String in need:
		VrmBody.warm(path)
		if _files.has(path) or path.ends_with(".vrm") or not ResourceLoader.exists(path):
			continue
		if Reads.ask(path) != OK:
			continue
		while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			await tree.process_frame
		_files[path] = ResourceLoader.load_threaded_get(path)
	await CloakBuilder.warm(a.class_id, sex)


static func _there(a: Variant) -> bool:
	return is_instance_valid(a) and a.is_inside_tree() and not a.is_queued_for_deletion()


## Clothes and hair throw the shadow: the face, and the skin under a shirt and
## trousers, add nothing to it but a third of its cost.
static func _light_shadow(a: Adventurer) -> void:
	var worn: Node = a.look.get_node_or_null("VrmBody") if a.look else null
	if worn == null:
		return
	for m: MeshInstance3D in worn.find_children("*", "MeshInstance3D", true, false):
		if m.name == "Face" or (m.name == "Body" and a.has_meta("garb")):
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
