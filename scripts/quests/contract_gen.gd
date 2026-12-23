extends RefCounted
## Three plain jobs a day on the notice board, the same for a given day, made
## from the land itself. Ids are "ct_<day>_<slot>", so a save only needs the id.

const HUNTS := ["Thinning the %s", "Too Many %s", "%s on the Road", "The %s Problem"]
const CARGO := [["Lost Nails", "nails"], ["Somebody's Winter", "blankets"], ["The Tavern's Barrels", "small barrels"],
	["Cathedral Candles", "candle crates"], ["Forge Coal", "coal sacks"], ["A Very Late Delivery", "parcels"]]
const WHO := ["The Crafts Row", "Ilsabet's kitchen", "The Warden Lodge", "The Cathedral", "A worried uncle", "The Stables", "The Loot Exchange"]


static func ids(day: int) -> Array:
	return [StringName("ct_%d_0" % day), StringName("ct_%d_1" % day), StringName("ct_%d_2" % day)]


static func quest(id: StringName) -> Dictionary:
	var bits := String(id).split("_")
	if bits.size() != 3 or bits[0] != "ct":
		return {}
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(String(id) + "wall")
	var spawns: Array = BeyondTravel.SPAWNS.keys()
	var spawn: StringName = spawns[rng.randi() % spawns.size()]
	var info: Dictionary = BeyondTravel.SPAWNS[spawn]
	var place: String = info.title
	var off := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(90.0, 170.0)
	var site := {"spawn": spawn, "off": off}
	var who: String = WHO[rng.randi() % WHO.size()]
	var back := {"id": "report", "kind": "talk", "npc": "finch", "text": "Collect your pay from Finch at the notice board",
		"lines": [["Finch", ["Signed, stamped, paid. I do enjoy the stamping.", "Done already? I'd only just dried the ink.", "Good. One less thing pinned to my board."][rng.randi() % 3]]],
		"hint": "Finch stands by the notice board in the plaza."}
	if int(bits[2]) == 1:
		var c: Array = CARGO[rng.randi() % CARGO.size()]
		var n := rng.randi_range(3, 4)
		return {"title": c[0], "giver": "finch", "place": place, "category": "contract",
			"summary": "A runner dropped %d crates of %s near %s and ran. Very sensible. %s would still like them back." % [n, c[1], place, who],
			"rewards": {"gold": 48, "xp": 85}, "steps": [
				{"id": "fetch", "kind": "find", "n": n, "spread": 26.0, "text": "Recover the %s near %s" % [c[1], place], "site": site, "prop": "crate",
					"verb": "Take the crate", "item": &"q_goods", "guards": ["local", "local", "local"], "each": [], "hint": "It's near the arch at %s." % place},
				back.merged({"take": [&"q_goods"]})]}
	var pool := locals(spawn)
	var mob: StringName = pool[rng.randi() % pool.size()]
	var mob_name: String = MobCatalog.get_def(mob).get("name", "beasts")
	var n2 := rng.randi_range(4, 6)
	if int(bits[2]) == 2:
		return {"title": "One Big %s" % mob_name, "giver": "finch", "place": place, "category": "contract",
			"summary": "%s swears there is a %s near %s the size of a cart. Finch has written 'doubtful' beside it, then crossed that out." % [who, mob_name.to_lower(), place],
			"rewards": {"gold": 70, "xp": 120}, "steps": [
				{"id": "hunt", "kind": "kill", "n": 1, "mobs": [mob], "elite": "Cart-Sized %s" % mob_name, "text": "Bring down the great %s near %s" % [mob_name.to_lower(), place],
					"site": site, "hint": "It's near the arch at %s." % place}, back]}
	return {"title": HUNTS[rng.randi() % HUNTS.size()] % _plural(mob_name), "giver": "finch", "place": place, "category": "contract",
		"summary": "%s reports a pack of %s near %s, closer to the arch than anybody likes. Bring the number down." % [who, _plural(mob_name).to_lower(), place],
		"rewards": {"gold": 50, "xp": 90}, "steps": [
			{"id": "hunt", "kind": "kill", "n": n2, "mobs": [mob], "text": "Clear %s near %s" % [_plural(mob_name).to_lower(), place], "site": site, "hint": "It's near the arch at %s." % place}, back]}


static func _plural(s: String) -> String:
	if s.ends_with("f"):
		return s.trim_suffix("f") + "ves"
	if s.ends_with("s") or s.ends_with("sh") or s.ends_with("ch") or s.ends_with("x"):
		return s + "es"
	return s + "s"


const B := BeyondWorldGen.Biome
const BIOME_OF := {
	&"verdant_gate": B.VALE, &"amber_meadow": B.VALE, &"southmarch_fields": B.VALE, &"deepwood_hollow": B.DEEPWOOD,
	&"old_root_grove": B.DEEPWOOD, &"frostpeak_ledge": B.FROSTPEAKS, &"mirefen_shallows": B.MIREFEN, &"sunken_fen": B.MIREFEN,
	&"sunscar_mesa": B.BADLANDS, &"redrock_canyon": B.BADLANDS, &"ashen_verge": B.ASHEN, &"cinder_hollow": B.ASHEN,
	&"shimmer_glade": B.SHIMMER, &"glasswind_steppe": B.SHIMMER, &"stonehorn_rise": B.HIGHLANDS, &"highcrag_pass": B.HIGHLANDS,
}


## Monsters that live by that arch and will fight back.
static func locals(spawn: StringName) -> Array:
	var pool: Array = []
	for id in MobCatalog.for_biome(BIOME_OF.get(spawn, B.VALE)):
		if MobCatalog.get_def(id).get("temperament", "") != "passive":
			pool.append(id)
	pool.sort()
	return pool if not pool.is_empty() else [&"briar_hound"]
