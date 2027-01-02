extends RefCounted
## What the test menu (test_menu.gd) can do to the test journey: money, levels, gear, and setting the story or a side
## quest to any step. Static. Every change asks SaveGame.in_test() first, so a real character can never be touched.
##
## The story is put together anew for each jump (tell_story): every chapter before the step is written down as done
## without paying its rewards, and GIVES hands over what those steps would have left you with. A new story step that
## gives or takes something, or sets a flag, needs its line in GIVES.

const Bounty := preload("res://scripts/quests/bounty_data.gd")
const Side := preload("res://scripts/quests/quest_data.gd")
const Tales := preload("res://scripts/quests/towns/town_tales.gd")

## "quest/step" -> what the finished step leaves behind: add, take (items), flags, choices. "{sigil}" is your crown's.
const GIVES := {
	"mq1_dimming_shard/search_camp": {"add": ["wicks_journal", "unlit_lantern"]},
	"mq1_dimming_shard/report_maren": {"take": ["wicks_journal"]},
	"mq3_wardens_oath/take_sigil": {"add": ["crown_sigil"]},
	"mq3_wardens_oath/show_aurel": {"take": ["crown_sigil"], "add": ["{sigil}"]},
	"mq3_wardens_oath/tell_odric": {"flags": {"act1_done": true}},
	"mq4_lantern_mirefen/talk_quillon": {"choices": {"quillon_glass": "shamed"}},
	"mq5_gardeners_grief/race_spark": {"add": ["spark_thorn"]},
	"mq5_gardeners_grief/bring_spark": {"take": ["spark_thorn"], "flags": {"shrine_thorn": true}, "choices": {"thorn_spark": "shrine"}},
	"mq6_ash_and_oath/take_bridle": {"add": ["queens_bridle"]},
	"mq6_ash_and_oath/take_spark": {"add": ["spark_wyrm"]},
	"mq7_frost_dusk_mere/slay_hrimgar": {"add": ["spark_frost", "crown_letters"]},
	"mq7_frost_dusk_mere/slay_varkhul": {"add": ["spark_dusk"]},
	"mq7_frost_dusk_mere/slay_hollow_king": {"add": ["spark_mere"]},
	"mq7_frost_dusk_mere/show_letters": {"take": ["crown_letters"]},
	"mq8_eyes_open/talk_maren": {"choices": {"hask_help": "asked"}},
	"mq8_eyes_open/face_vesper": {"take": ["spark_frost"], "flags": {"vesper_took": "spark_frost"}, "choices": {"vesper_shrine": "faced"}},
	"mq8_eyes_open/tell_odric": {"flags": {"act2_done": true}},
	"mq9_titans_ribs/ask_odric": {"flags": {"sleep_known": true}, "choices": {"odric_promise": "listened"}},
	"mq9_titans_ribs/hear_bones": {"choices": {"sleeper_promise": "promised"}},
	"mq10_highcrag/ask_hask": {"add": ["warden_token"]},
	"mq10_highcrag/win_claim": {"add": ["spark_frost"], "flags": {"spark_reclaimed": true}, "choices": {"claim": "won"}},
	"mq10_highcrag/tell_odric": {"take": ["warden_token"]},
	"mq11_beacon/choose": {"flags": {"ending": "home"}, "choices": {"ending": "home"}},
	"mq11_beacon/go_home": {"flags": {"act3_done": true}},
}
## Story flags that belong to a moment and are forgotten when the story is set to another one.
const MOMENTS := ["beacon_hum", "claims_lost", "raid_lost", "shrine_held", "sleepers", "sleep_debt", "sleep_beats", "woke", "sat_with", "maren_told"]
const ARMOUR := ["head", "chest", "hands", "legs", "feet"]

static var unhurt := false        # nothing can hurt you
static var swift := false         # you run five times as fast


static func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


static func journey() -> Node:
	return _tree().root.get_node("Journey")


static func side() -> Node:
	return _tree().root.get_node("SideQuests")


# --------------------------------------------------------------- the character

static func set_gold(amount: int) -> void:
	if not SaveGame.in_test():
		return
	PlayerData.gold = maxi(amount, 0)
	PlayerData.notifier.changed.emit("gold")
	journey()._sync_gold()


## To any level, up or down. Skills stay learned while their points still add up; otherwise all points are free again.
static func set_level(to: int) -> void:
	if not SaveGame.in_test():
		return
	to = clampi(to, 1, PlayerData.MAX_LEVEL)
	PlayerData.level = to
	PlayerData.xp = 0
	PlayerData.carried_xp = 0
	var points := to + PlayerData.MILESTONE_LEVELS.filter(func(l: int) -> bool: return l <= to).size()
	if PlayerData.points_spent() > points:
		PlayerData.learned = {}
		PlayerData.ability_slots = [&"", &"", &"", &""]
	PlayerData.skill_points = points - PlayerData.points_spent()
	PlayerData.notifier.changed.emit("level")
	PlayerData.notifier.changed.emit("skills")


## Health, stamina and mana to the brim; on your feet again.
static func refresh(player: Node) -> void:
	if not SaveGame.in_test() or player == null:
		return
	var life := Combat.health_of(player)
	if life and not life.dead:
		life.heal(life.max_health, false)
	var c: Node = Combat.combatant_of(player)
	for what: String in ["stamina", "mana"]:
		if c and what in c and "max_" + what in c:
			c.set(what, c.get("max_" + what))


## Everything that hunts within reach falls, as if you had struck it down.
static func fell_monsters(player: Node3D, reach := 60.0) -> int:
	if not SaveGame.in_test() or player == null:
		return 0
	var n := 0
	for m in _tree().get_nodes_in_group("mobs"):
		if m is Mob and not m.is_dead() and m.global_position.distance_to(player.global_position) < reach:
			m.take_damage(1e9, player)
			n += int(m.is_dead())
	return n


## A weapon of the kind you hold, and a whole set of armour, as good as the land gives somebody of your level.
static func fit_out() -> void:
	if not SaveGame.in_test():
		return
	var tier := EconomyBalance.gear_tier_for_level(PlayerData.level)
	var held := PlayerData.item(PlayerData.equipment.get("main_hand", &""))
	var wear: Array = []
	var best := ""
	for same: bool in [true, false]:
		for id: String in ItemCatalog.drops_of(tier, "weapon"):
			var it := ItemCatalog.get_item(id)
			if int(it.tier) == tier and it.slot == "main_hand" and (not same or it.weapon_type == held.get("weapon_type", "")) \
					and (best == "" or int(it.value) > int(ItemCatalog.get_item(best).value)):
				best = id
		if best != "":
			break
	if best != "":
		wear.append(best)
	var sets := {}
	for id: String in ItemCatalog.drops_of(tier, "armor"):
		var it := ItemCatalog.get_item(id)
		if int(it.tier) == tier and it.has("set"):
			sets[it.set] = float(sets.get(it.set, 0.0)) + float(it.value) * (3.0 if it.class_affinity == SaveGame.class_id else 1.0)
	if not sets.is_empty():
		var pick: String = sets.keys().reduce(func(a: String, b: String) -> String: return a if sets[a] >= sets[b] else b)
		wear.append_array(Array(ItemCatalog.set_pieces(pick)))
	for id: String in wear:
		if PlayerData.equipment.values().any(func(w: Variant) -> bool: return String(w) == id):
			continue
		var old := StringName(PlayerData.equipment.get(ItemCatalog.get_item(id).slot, &""))
		PlayerData.add_item(StringName(id))
		PlayerData.equip(_in_bag(StringName(id)))
		if old != &"" and PlayerData.item(old).get("kind", "") != "quest" and not PlayerData.is_favorite(old):
			PlayerData.remove_item(old)      # or ten jumps would fill the bag with old coats


static func _in_bag(id: StringName) -> int:
	for i in range(PlayerData.bag.size() - 1, -1, -1):
		if StringName(str(PlayerData.bag[i].id)) == id:
			return i
	return -1


static func give(id: StringName, count := 1) -> void:
	if SaveGame.in_test():
		PlayerData.add_item(id, count)


## Everything the game can put in a bag: [{id, name, kind, rarity}], by name.
static func all_items() -> Array:
	var ids := {}
	for id in Array(ItemCatalog.all_ids()) + PlayerData.SAMPLE_ITEMS.keys() + PlayerData.extra_items.keys():
		ids[StringName(id)] = true
	var out := ids.keys().map(func(id: StringName) -> Dictionary:
		var it := PlayerData.item(id)
		return {"id": id, "name": String(it.name), "kind": String(it.kind), "rarity": String(it.get("rarity", "common"))})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.name < b.name)
	return out


static func open_gates() -> void:
	if not SaveGame.in_test():
		return
	for s: StringName in BeyondTravel.SPAWNS:
		GateLocks.mark(s, "open")


# ------------------------------------------------------------------- the story

## The first quest and then every chapter, in order.
static func chapters() -> Array:
	return [MainQuest.AFTER] + MainQuest.ORDER


static func steps_of(quest: StringName) -> Array:
	return journey().quest_def(quest).get("steps", [])


## Sets the story to the moment step `at` of `quest` begins; with quest &"" all of it is told.
## Brings you up to the level that chapter wants, never down. The scene has to be loaded afresh afterwards (TestTravel).
static func tell_story(quest: StringName, at: int) -> void:
	if not SaveGame.in_test():
		return
	var j := journey()
	_forget_story()
	SaveGame.nights_slept = maxi(SaveGame.nights_slept, 1)
	j.flags["story_class"] = MainQuest.class_id()
	var wanted := 1
	for id: StringName in chapters():
		var here := id == quest
		j.start_quest(id)
		var q: Dictionary = j.quests[String(id)]
		for i in q.steps.size():
			if here and i >= at:
				if i == at:
					wanted = maxi(wanted, _level_for(id, q.steps[i].id))
				continue
			var s: Dictionary = q.steps[i]
			s["done"] = true
			if s.has("goal"):
				s["count"] = s["goal"]
			wanted = maxi(wanted, _level_for(id, s.id))
			_leave_behind("%s/%s" % [id, s.id])
		if q.steps.all(func(s: Dictionary) -> bool: return s.done):
			q["state"] = "done"
			j.flags["rewarded_" + String(id)] = true
			if id == MainQuest.AFTER:
				j.flags["paid"] = true
		j._publish(id)
		if q.state == "done":
			PlayerData.get_quest(id)["state"] = "done"
		if here:
			PlayerData.tracked_quest = id
			break
	if quest == MainQuest.AFTER:
		SaveGame.nights_slept = 1      # a second night, or one paid for, would count as Ilsabet's money
		SaveGame.nights_paid = 0
		_tree().root.get_node("GameClock").set("_last_slept", 1)
		match String(j.current_step(quest).get("id", "")):
			"return", "sell":
				if not j.has_loot():
					PlayerData.add_item(&"boar_hide", 2)
			"pay":
				set_gold(maxi(PlayerData.gold, j.night_cost()))
	if PlayerData.level < wanted:
		set_level(wanted)
	PlayerData.notifier.changed.emit("quests")
	j.save()


static func _forget_story() -> void:
	var j := journey()
	for id: StringName in chapters():
		j.quests.erase(String(id))
		j.flags.erase("rewarded_" + String(id))
	PlayerData.quests = PlayerData.quests.filter(func(q: Dictionary) -> bool: return not StringName(str(q.id)) in chapters())
	PlayerData.tracked_quest = &""
	for f: String in MOMENTS + ["paid"]:
		j.flags.erase(f)
	var things := MainQuest.ITEMS.keys() + MainQuest.ACT2_ITEMS.keys() + MainQuest.ACT3_ITEMS.keys()
	for key: String in GIVES:
		for f: String in GIVES[key].get("flags", {}):
			j.flags.erase(f)
		for c: String in GIVES[key].get("choices", {}):
			(j.flags.get("choices", {}) as Dictionary).erase(c)
	for id: StringName in things:
		_take(id)
	PlayerData.notifier.changed.emit("equipment")


## Out of the bag, and off the neck.
static func _take(id: StringName) -> void:
	for worn: Dictionary in [PlayerData.equipment] + PlayerData.weapon_sets:
		for slot: String in worn.keys():
			if StringName(str(worn[slot])) == id:
				worn.erase(slot)
	if PlayerData.count_of(id) > 0:
		PlayerData.remove_item(id, PlayerData.count_of(id))


static func _leave_behind(key: String) -> void:
	var g: Dictionary = GIVES.get(key, {})
	var j := journey()
	for id: String in g.get("take", []):
		_take(StringName(id))
	for id: String in g.get("add", []):
		PlayerData.add_item(MainQuest.sigil_item() if id == "{sigil}" else StringName(id))
	j.flags.merge(g.get("flags", {}), true)
	if g.has("choices"):
		if not j.flags.has("choices"):
			j.flags["choices"] = {}
		j.flags["choices"].merge(g.choices, true)
	var boss := StringName(MainQuest.TARGETS.get(key, {}).get("boss", &""))
	if boss != &"" and not String(boss) in PlayerData.bosses_slain and not boss in PlayerData.bosses_slain:
		PlayerData.bosses_slain.append(boss)


## How strong the land is where a step leads (1 in town).
static func _level_for(quest: StringName, step: String) -> int:
	var t: Dictionary = MainQuest.TARGETS.get("%s/%s" % [quest, step], {})
	if not t.has("site"):
		return 1
	var z := EconomyBalance.zone_t(MainQuest.site_xz(t.site))
	return EconomyBalance.boss_level(z, 1) if t.has("boss") else EconomyBalance.mob_level(z, 1)


# ----------------------------------------------------------------- side quests

## [{title, ids}]: the outpost's, each town's, the bounties.
static func side_groups() -> Array:
	var out := [{"title": "From people in the outpost", "ids": Side.QUESTS.keys()}]
	for t: String in Tales.TALES:
		out.append({"title": BeyondTowns.TOWNS[t].name, "ids": Tales.TALES[t].QUESTS.keys()})
	out.append({"title": "Bounties", "ids": Bounty.ROGUES.keys().map(func(k: String) -> StringName: return Bounty.quest_id(k))})
	return out


## Starts a side quest afresh and takes it to step `at` (past the last one: done and paid). Choices on the way fall
## the way that leads to that step.
static func tell_side(id: StringName, at: int) -> void:
	if not SaveGame.in_test():
		return
	var s := side()
	var d: Dictionary = s.def(id)
	if s.book().q.has(String(id)):
		s.abandon(id)
	s.book().no.erase(String(id))
	_forget_endings(Tales.TALES[d.town].QUESTS if d.has("town") and Tales.TALES.has(d.town) else d)      # people may have left the town for good
	if Bounty.key_of(id) != "":
		s.fates().erase(Bounty.key_of(id))
		s.book().back.erase(Bounty.key_of(id))
	if d.has("town"):
		BeyondTowns.mark_found(d.town)
	s.accept(id)
	var steps: Array = d.steps
	var want: Dictionary = steps[at].get("if", {}) if at < steps.size() else {}
	while s.is_active(id) and int(s.state(id).i) < at:
		var st: Dictionary = s.step(id)
		if st.get("kind", "") == "rogue":
			s.settle_rogue(Bounty.key_of(id), "caught")
		else:
			s.complete_step(id, _option(st, want.get(st.id, [])))
	PlayerData.tracked_quest = id
	s.book()["track"] = String(id)
	journey().save()


## What this quest may have left behind last time, wherever its words say so: flags, and how its town fared.
static func _forget_endings(d: Variant) -> void:
	if d is Array:
		for e: Variant in d:
			_forget_endings(e)
	elif d is Dictionary:
		if d.get("flag") is String:
			journey().flags.erase(d.flag)
		if d.get("town") is Dictionary:
			for t: String in d.town:
				BeyondTowns.set_state(t, BeyondTowns.TOWNS[t].states[0])
		for e: Variant in d.values():
			_forget_endings(e)


static func _option(st: Dictionary, picks: Array) -> Dictionary:
	var all: Array = st.get("options", [])
	if st.has("options_for"):
		for who: String in st.options_for:
			all = all + st.options_for[who]
	var good := all.filter(func(o: Dictionary) -> bool: return String(o.get("pick", "-")) != "" and (picks.is_empty() or o.get("pick", "") in picks))
	return good[0] if not good.is_empty() else {}
