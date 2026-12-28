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
	# The page keeps its cards: a new deed, a number and a trip still show, each in its place.
	var fresh := ""
	for id in Chronicle.DEEDS:
		if not Chronicle.has_deed(id):
			fresh = id
	var before: Node = tab.get("_cards")[fresh]
	var other: Node = tab.get("_deeds").get_child(0)
	Chronicle.data().deeds[fresh] = true
	Chronicle.add(Chronicle.LEDGER[0][0], 7777.0)
	Chronicle.data().trips.push_front({"gate": "", "secs": 120, "kills": 41, "dead": true})
	tab.call("refresh")
	await process_frame
	var now: Node = tab.get("_cards")[fresh]
	ok(now != before and now.get_index() == Chronicle.DEEDS.keys().find(fresh) and tab.get("_deeds").get_child_count() == Chronicle.DEEDS.size(), "a deed just earned changes its card, in its place")
	ok(tab.get("_deeds").get_child(0) == other or fresh == Chronicle.DEEDS.keys()[0], "the other cards stay")
	ok(tab.get("_numbers")[Chronicle.LEDGER[0][0]].text == Chronicle.format_stat(Chronicle.stat(Chronicle.LEDGER[0][0]), Chronicle.LEDGER[0][2]), "the ledger's numbers follow")
	ok("41 felled" in tab.get("_trips").get_child(0).text, "the last trip is on top")
	Chronicle.data().trips.pop_front()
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

	# --- Wallbones -------------------------------------------------------------------
	var W := load("res://scripts/chronicle/wallbones.gd")
	ok(W.score([3, 3, 3, 3, 3])[0] == 7, "five alike")
	ok(W.score([2, 2, 5, 5, 5])[0] == 5, "full house")
	ok(W.score([2, 4, 3, 6, 5])[0] == 4, "run 2-6")
	ok(W.score([1, 1, 4, 4, 6])[0] == 2, "two pairs")
	ok(W.compare([6, 6, 1, 2, 3], [5, 5, 4, 3, 2]) == 1, "pair of sixes beats pair of fives")
	ok(W.compare([4, 4, 2, 3, 1], [4, 4, 1, 3, 2]) == 0, "same hand ties")
	ok(W.compare([1, 1, 1, 2, 2], [6, 6, 6, 5, 4]) == 1, "full house beats three alike")
	var rng := RandomNumberGenerator.new()
	ok(W.rival_rerolls([2, 2, 2, 5, 5], 0.0, rng) == [false, false, false, false, false], "rival stands on full house")
	ok(W.rival_rerolls([3, 3, 1, 5, 6], 0.0, rng) == [false, false, true, true, true], "rival keeps a pair")
	var re: Array = W.rival_rerolls([1, 2, 4, 5, 6], 0.0, rng)
	ok(re.count(true) == 1 and (re[0] or re[4]), "rival chases a run")
	var game: CanvasLayer = W.new()
	host.queue_free()
	host = Node.new()
	root.add_child(host)
	host.add_child(game)
	await process_frame
	PlayerData.gold = 100
	game.call("open")
	ok(game.get("is_open"), "Wallbones opens")
	await game.call("_start", 20)
	ok(PlayerData.gold == 80, "stake taken (gold %d)" % PlayerData.gold)
	ok(game.get("_phase") == "choose", "choosing dice")
	game.set("_marked", [true, false, false, false, false])
	await game.call("_finish", true)
	ok(game.get("_phase") == "done", "round finished")
	ok(PlayerData.gold in [80, 100, 120], "pot paid fairly (gold %d)" % PlayerData.gold)
	ok(Chronicle.stat("dice_won") == float(PlayerData.gold - 100), "net winnings in the ledger")
	game.call("close")
	ok(not game.get("is_open"), "Wallbones closes")
	host.queue_free()

	# --- Wired in -------------------------------------------------------------------
	var has_tab := false
	for t in GameMenu.TABS:
		has_tab = has_tab or t.id == "chronicle"
	ok(has_tab, "Chronicle page in the menu")
	ok(not Controls.info("menu_chronicle").is_empty(), "U is rebindable")
	boss.free()
	mob.free()
	await process_frame
	print("chronicle_test: %d/%d passed" % [checks - fails, checks])
	quit(1 if fails > 0 else 0)
