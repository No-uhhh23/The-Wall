extends SceneTree
## Headless check of the Chronicle (scripts/chronicle/): trips, homecoming
## tally, deaths, deeds, titles, the Chronicle page and the homecoming card.
##   godot --headless --path . --script res://tests/chronicle_test.gd
## Uses a fresh in-memory save (SaveGame.extra), nothing on disk.

var fails := 0
var checks := 0


func ok(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		print("FAIL: ", what)


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	SaveGame.extra = {}
	PlayerData.ensure_started()
	Chronicle.trip = {}
	Chronicle.data()
	ok(Chronicle.deed_count() == 0, "fresh chronicle has no deeds")

	# --- A trip that comes home ------------------------------------------------
	var gold0 := PlayerData.gold
	Chronicle.start_trip("verdant_gate")
	ok(Chronicle.has_deed("first_cross"), "first crossing earns a deed")
	ok(Chronicle.stat("crossings") == 1.0, "crossing counted")
	var boss := Mob.new()
	boss.is_boss = true
	boss.display_name = "Test Tyrant"
	Chronicle.note_kill(boss)
	var mob := Mob.new()
	mob.display_name = "Test Boar"
	Chronicle.note_kill(mob)
	Chronicle.note_kill(mob)
	ok(Chronicle.trip.kills == 3, "three kills on the trip")
	ok(Chronicle.has_deed("boss") and Chronicle.has_deed("first_blood"), "boss + first blood deeds")
	var any_id: StringName = &""
	for id in PlayerData.SAMPLE_ITEMS:
		if int(PlayerData.SAMPLE_ITEMS[id].get("value", 0)) > 0:
			any_id = id
			break
	PlayerData.add_item(any_id, 2)
	PlayerData.add_gold(37)
	Chronicle.trip.health = 0.1
	Chronicle.end_trip_home()
	var card: Dictionary = Chronicle.pending_card
	ok(not card.is_empty(), "homecoming card waiting")
	ok(Chronicle.trip.is_empty(), "trip closed")
	ok(card.get("gold", 0) == 37, "gold gained 37 (got %s)" % card.get("gold"))
	ok(card.get("found", []).size() >= 1 and card.found[0].count == 2, "found the two items")
	var expect := 37 + 2 * int(PlayerData.item(any_id).value)
	ok(card.get("value", 0) == expect, "haul value %d (got %s)" % [expect, card.get("value")])
	ok(card.get("record", false), "first haul is a record")
	ok(card.get("bosses", []).has("Test Tyrant"), "boss named on the card")
	ok(Chronicle.has_deed("home_alive") and Chronicle.has_deed("by_a_thread"), "home alive + by a thread")
	ok(card.get("deeds", []).has("first_cross"), "card lists the trip's deeds")
	ok(Chronicle.stat("homecomings") == 1.0 and int(Chronicle.data().stats.streak) == 1, "homecoming + streak")
	ok(Chronicle.stat("best_haul") == float(expect), "best haul stored")

	# --- The card and the page build without errors -----------------------------
	var host := Node.new()
	root.add_child(host)
	var c: Node = load("res://scripts/chronicle/homecoming_card.gd").new()
	c.set("trip", card)
	host.add_child(c)
	var tab: Node = load("res://scripts/chronicle/chronicle_tab.gd").new()
	host.add_child(tab)
	await process_frame
	tab.call("refresh")
	await process_frame
	ok(tab.get("_deeds").get_child_count() == Chronicle.DEEDS.size(), "page lists every deed")
	ok(tab.get("_title_pick").item_count >= 3, "earned titles offered")
	Chronicle.pending_card = {}

	# --- Titles -------------------------------------------------------------------
	Chronicle.wear_title("boss")
	ok(Chronicle.title_text() == "Giantsbane", "wearing Giantsbane")
	Chronicle.wear_title("kills_500")
	ok(Chronicle.title_text() == "Giantsbane", "cannot wear an unearned title")

	# --- A trip that ends in death ------------------------------------------------
	Chronicle.start_trip("frostpeak_ledge")
	Chronicle.note_death()
	Chronicle.note_pack_dropped([{"id": any_id, "count": 1, "value": 40}], 10)
	Chronicle.end_trip_home()
	ok(Chronicle.pending_card.is_empty(), "no homecoming card after dying")
	ok(Chronicle.stat("deaths") == 1.0, "death counted")
	ok(int(Chronicle.data().stats.streak) == 0, "streak broken")
	ok(Chronicle.stat("lost_value") == 50.0, "lost value counted (got %s)" % Chronicle.stat("lost_value"))
	ok(Chronicle.data().trips.size() == 2 and Chronicle.data().trips[0].dead, "both trips remembered")
	ok(Chronicle.data().gates.size() == 2, "two gates crossed")
	ok(Chronicle.format_stat(12345, "gold") == "12,345 gold", "thousands")

	# --- Wired in -------------------------------------------------------------------
	var has_tab := false
	for t in GameMenu.TABS:
		has_tab = has_tab or t.id == "chronicle"
	ok(has_tab, "Chronicle page in the menu")
	ok(not Controls.info("menu_chronicle").is_empty(), "U is rebindable")
	host.queue_free()
	boss.free()
	mob.free()
	await process_frame
	print("chronicle_test: %d/%d passed" % [checks - fails, checks])
	quit(1 if fails > 0 else 0)
