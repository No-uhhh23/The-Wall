extends RefCounted
## Three plain jobs a day on the notice board, made from the land itself: one
## near a gate you have opened and fit for you, one harder, one a dare. pick()
## draws them once a day for the hero as they are; everything about a job is in
## its id, "ct_<day>_<slot>_<arch>_<kind>_<what>", so a save only needs the id.
## Three-part ids are from saves older than that and stay what they were.

const HUNTS := ["Thinning the %s", "Too Many %s", "%s on the Road", "The %s Problem"]      # the last one speaks of a single one
const CARGO := [["Lost Nails", "nails"], ["Somebody's Winter", "blankets"], ["The Tavern's Barrels", "small barrels"],
	["Cathedral Candles", "candle crates"], ["Forge Coal", "coal sacks"], ["A Very Late Delivery", "parcels"]]
const WHO := ["The Crafts Row", "Ilsabet's kitchen", "The Warden Lodge", "The Cathedral", "A worried uncle", "The Stables", "The Loot Exchange"]


const HERBS := [["flower", "Sleepwort", "sleepwort flowers"], ["mushroom", "Lantern Caps", "lantern caps"]]
const FIT := 0
const HARDER := 1
const DARE := 2
const NEAR_GATE := 1000.0
const PAIRS := 12             # from this level on the dare is two of the big ones together
const PAY := [1.0, 1.4, 2.4]      # the dare pays for being one


## The day's three for the hero as they are, with the gates they have opened. `before`: yesterday's, so that nothing hangs
## there twice running. Every arch and kind of job is made up once, weighed as a whole (QuestDanger), then drawn from.
static func pick(day: int, before: Array = []) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d %s wall" % [day, SaveGame.class_id])
	var me := PlayerData.level
	var seen := {}
	for id: StringName in before:
		seen[_same(id)] = true
	var all: Array = []      # [how far above you, metres from the gate, arch, kind]
	for spawn: StringName in BeyondTravel.SPAWNS:
		var w := QuestDanger.way(BeyondTravel.SPAWNS[spawn].xz + _off(day, spawn))
		for kind: String in ["hunt", "goods", "herbs", "big"] + (["pair"] if me >= PAIRS else []):
			if not seen.has("%s %s" % [spawn, kind]):
				all.append([w.level - me + QuestDanger.ELITE * int({"big": 1, "pair": 2}.get(kind, 0)), w.far, spawn, kind])
	var out: Array = [&"", &"", &""]
	var used: Array = []
	for slot: int in [FIT, DARE, HARDER]:      # the dare first: late in the game little is left that is harder
		var fits := all.filter(func(a: Array) -> bool:
			if a[2] in used or a[3] in used or (a[3] == "pair") != (slot == DARE and me >= PAIRS):
				return false
			match slot:
				FIT: return absi(a[0]) <= QuestDanger.NEAR and a[1] < NEAR_GATE and a[3] != "big"
				HARDER: return a[0] > QuestDanger.NEAR and a[0] <= QuestDanger.HARD and a[3] != "herbs"
			return a[0] > QuestDanger.HARD and a[3] != "herbs")
		if fits.is_empty():      # nothing like it: the ones that come nearest to it
			var want: int = [0, 2, 99][slot]
			var rest := all.filter(func(a: Array) -> bool: return not (a[2] in used and a[3] in used) and (a[3] == "pair") == (slot == DARE and me >= PAIRS))
			rest.sort_custom(func(a: Array, b: Array) -> bool: return absi(a[0] - want) < absi(b[0] - want))
			fits = rest.filter(func(a: Array) -> bool: return a[0] == rest[0][0])
		var a: Array = fits[rng.randi() % fits.size()]
		used.append_array([a[2], a[3]])
		out[slot] = _id(day, slot, a[2], a[3], _what(a[2], a[3], slot, rng))
	return out


## Where near the arch it is depends on the day and the arch only, so what was weighed is what is drawn.
static func _off(day: int, spawn: StringName) -> Vector2:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d %s wall" % [day, spawn])
	return Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(90.0, 170.0)


static func _id(day: int, slot: int, spawn: StringName, kind: String, what: String) -> StringName:
	return StringName("ct_%d_%d_%s_%s_%s" % [day, slot, String(spawn).replace("_", "-"), kind, what])


static func _same(id: StringName) -> String:
	var b := String(id).split("_")
	return "%s %s" % [b[3].replace("-", "_"), b[4]] if b.size() == 6 else ""


## Which creature, which goods. Nothing out of proportion for a new hero, but for the dare.
static func _what(spawn: StringName, kind: String, slot: int, rng: RandomNumberGenerator) -> String:
	if kind == "goods":
		return str(rng.randi() % CARGO.size())
	if kind == "herbs":
		return str(rng.randi() % HERBS.size())
	var pool := locals(spawn)
	if slot != DARE:
		pool = EconomyBalance.fair_mobs(pool, BeyondTravel.SPAWNS[spawn].xz)
	return String(pool[rng.randi() % pool.size()]).replace("_", "-")


static func is_dare(id: StringName) -> bool:
	return String(id).begins_with("ct_") and String(id).split("_").size() == 6 and String(id).split("_")[2] == str(DARE)


static func ids(day: int) -> Array:
	return [StringName("ct_%d_0" % day), StringName("ct_%d_1" % day), StringName("ct_%d_2" % day)]


static func quest(id: StringName) -> Dictionary:
	var bits := String(id).split("_")
	if not bits.size() in [3, 6] or bits[0] != "ct":
		return {}
	var told := bits.size() == 6
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(String(id) + "wall")
	var spawns: Array = BeyondTravel.SPAWNS.keys()
	var spawn: StringName = spawns[rng.randi() % spawns.size()]
	if told:
		spawn = StringName(bits[3].replace("-", "_"))
		if not BeyondTravel.SPAWNS.has(spawn):
			return {}
	var kind: String = bits[4] if told else ["hunt", "goods", "big"][clampi(int(bits[2]), 0, 2)]
	var pay: float = PAY[clampi(int(bits[2]), 0, 2)] if told else 1.0
	var info: Dictionary = BeyondTravel.SPAWNS[spawn]
	var place: String = info.title
	var off := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(90.0, 170.0)
	if told:
		off = _off(int(bits[1]), spawn)
	var site := {"spawn": spawn, "off": off}
	var who: String = WHO[rng.randi() % WHO.size()]
	var back := {"id": "report", "kind": "talk", "npc": "finch", "text": "Collect your pay from Finch at the notice board",
		"lines": [["Finch", ["Signed, stamped, paid. I do enjoy the stamping.", "Done already? I'd only just dried the ink.", "Good. One less thing pinned to my board."][rng.randi() % 3]]],
		"hint": "Finch stands by the notice board in the plaza."}
	if kind == "herbs":
		var h: Array = HERBS[int(bits[5]) % HERBS.size()]
		return {"title": h[1], "giver": "finch", "place": place, "category": "contract",
			"summary": "The apothecary is short of %s. They grow near %s, and something usually sits beside them." % [h[2], place],
			"rewards": _paid(44, 80, pay), "steps": [
				{"id": "fetch", "kind": "find", "n": 4, "spread": 30.0, "text": "Gather %s near %s" % [h[2], place], "site": site, "prop": h[0],
					"verb": "Pick it", "guards": ["local"], "each": [], "hint": "They grow near the arch at %s." % place}, back]}
	if kind == "goods":
		var c: Array = CARGO[rng.randi() % CARGO.size()]
		if told:
			c = CARGO[int(bits[5]) % CARGO.size()]
		var n := rng.randi_range(3, 4)
		return {"title": c[0], "giver": "finch", "place": place, "category": "contract",
			"summary": "A runner dropped %d crates of %s near %s and ran. Very sensible. %s would still like them back." % [n, c[1], place, who],
			"rewards": _paid(48, 85, pay), "steps": [
				{"id": "fetch", "kind": "find", "n": n, "spread": 26.0, "text": "Recover the %s near %s" % [c[1], place], "site": site, "prop": "crate",
					"verb": "Take the crate", "item": &"q_goods", "guards": ["local", "local", "local"], "each": [], "hint": "It's near the arch at %s." % place},
				back.merged({"take": [&"q_goods"]})]}
	var pool := locals(spawn)
	var mob: StringName = pool[rng.randi() % pool.size()]
	if told:
		mob = StringName(bits[5].replace("-", "_"))
		if not MobCatalog.MOBS.has(mob):
			mob = pool[0]
	var mob_name: String = MobCatalog.get_def(mob).get("name", "beasts")
	var n2 := rng.randi_range(4, 6)
	if kind == "big":
		return {"title": "One Big %s" % mob_name, "giver": "finch", "place": place, "category": "contract",
			"summary": "%s swears there is a %s near %s the size of a cart. Finch has written 'doubtful' beside it, then crossed that out." % [who, mob_name.to_lower(), place],
			"rewards": _paid(70, 120, pay), "steps": [
				{"id": "hunt", "kind": "kill", "n": 1, "mobs": [mob], "elite": "Cart-Sized %s" % mob_name, "text": "Bring down the great %s near %s" % [mob_name.to_lower(), place],
					"site": site, "hint": "It's near the arch at %s." % place}, back]}
	if kind == "pair":
		return {"title": "Two Big %s" % _plural(mob_name), "giver": "finch", "place": place, "category": "contract",
			"summary": "%s swears there are two %s near %s, each the size of a cart, and never one without the other. Finch has written 'doubtful' beside it, crossed that out, and put down his pen." % [who, _plural(mob_name).to_lower(), place],
			"rewards": _paid(100, 170, pay), "steps": [
				{"id": "hunt", "kind": "kill", "n": 2, "mobs": [mob], "elite": "Cart-Sized %s" % mob_name, "text": "Bring down both great %s near %s" % [_plural(mob_name).to_lower(), place],
					"site": site, "hint": "They're near the arch at %s." % place}, back]}
	return {"title": _hunt(rng.randi() % HUNTS.size(), mob_name), "giver": "finch", "place": place, "category": "contract",
		"summary": "%s reports a pack of %s near %s, closer to the arch than anybody likes. Bring the number down." % [who, _plural(mob_name).to_lower(), place],
		"rewards": _paid(50, 90, pay), "steps": [
			{"id": "hunt", "kind": "kill", "n": n2, "mobs": [mob], "text": "Clear %s near %s" % [_plural(mob_name).to_lower(), place], "site": site, "hint": "It's near the arch at %s." % place}, back]}


static func _hunt(i: int, mob: String) -> String:
	return HUNTS[i] % (mob if i == HUNTS.size() - 1 else _plural(mob))


static func _paid(gold: int, xp: int, times: float) -> Dictionary:
	return {"gold": int(gold * times), "xp": int(xp * times)}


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
	&"everfall": B.EVERFALL, &"saltmirror": B.SALTMIRROR, &"nightfold": B.NIGHTFOLD, &"wreckers_shore": B.SHORE,
}


## Monsters that live by that arch and will fight back.
static func locals(spawn: StringName) -> Array:
	var pool: Array = []
	for id in MobCatalog.for_biome(BIOME_OF.get(spawn, B.VALE)):
		if MobCatalog.get_def(id).get("temperament", "") != "passive":
			pool.append(id)
	pool.sort()
	return pool if not pool.is_empty() else [&"briar_hound"]
