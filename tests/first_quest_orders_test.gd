extends SceneTree
## "A Bed for the Night" in every order a player can take its last steps: pay, sell to Quillon, sell at another shop,
## sleep, die, save and load. It must end with the quest done, paid out once, the story begun, and at every moment the
## line on screen must be something they can do.
##   godot --headless --path . --script res://tests/first_quest_orders_test.gd
## -- --jam=DIR   writes the saves an older version gets stuck in (run it there), -- --free=DIR loads them here.

var J: Node
var fails := 0
var checks := 0


func ok(good: bool, what: String) -> void:
	checks += 1
	if not good:
		fails += 1
		print("FAIL  ", what)


func _initialize() -> void:
	await process_frame
	J = root.get_node("Journey")
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--jam="):
			_jam(a.substr(6))
			OS.kill(OS.get_process_id())
			return
		if a.begins_with("--free="):
			_free_saves(a.substr(7))
	if args.is_empty():
		for cls in ["metal", "shadow", "life", "water", "dragon", "apothecary"]:
			for order in _orders(["pay", "sell", "sleep", "reload"]):
				_go(cls, order)
		for order in _orders(["pay", "shop", "sleep", "reload", "die"]):
			_go("metal", order)
		_only("map_fragment_deepwood")
		_start("metal")
		for id: StringName in preload("res://scripts/items/weapon_upgrade.gd").reserved():
			_only(id)
		_usual()
	print("first quest: %d checks, %d failure(s)" % [checks, fails])
	OS.kill(OS.get_process_id())


func _orders(of: Array) -> Array:
	if of.size() < 2:
		return [of]
	var out := []
	for i in of.size():
		var rest := of.duplicate()
		rest.remove_at(i)
		for o in _orders(rest):
			out.append([of[i]] + o)
	return out


func _step() -> String:
	return J.current_step(J.QUEST).get("id", "done")


func _start(cls: String) -> void:
	SaveGame.slot = 0
	SaveGame.new_game(cls, "male")
	J.reset_for_new_game()
	J.finish_intro()
	J.sleep_night()          # the free one
	PlayerData.gold = 0


func _trip(finds: Dictionary) -> void:
	J.notify(&"entered_beyond")
	for id: StringName in finds:
		J.add_loot(id, finds[id])
	J.notify(&"returned_home")


func _reload() -> void:
	J.save()
	SaveGame.load_game()
	J.forget()
	PlayerData.started = false
	PlayerData.ensure_started()
	J._load()


## The line on screen, and whether it can be done as things are.
func _line(where: String) -> void:
	var id := _step()
	var line: String = J.step_label(J.current_step(J.QUEST))
	match id:
		"done":
			return
		"sell", "return":
			ok(J.has_loot() != (line == J.EMPTY_HANDED), "%s: '%s' with%s something to sell" % [where, line, "" if J.has_loot() else "out"])
		"pay":
			ok(J.nights_paid() == 0, "%s: '%s', and she takes the money" % [where, line])


func _do(what: String) -> void:
	match what:
		"pay":
			if J.nights_paid() == 0:      # as OutpostHosts._talk_innkeeper: a room that is paid for is not sold twice
				if PlayerData.gold < J.night_cost():
					PlayerData.gold += 24
				J.pay_night()
		"sell":
			J.sell_all_loot()
		"shop":
			for i in range(PlayerData.bag.size() - 1, -1, -1):
				if PlayerData.item(PlayerData.bag[i].id).kind == "loot":
					PlayerData.bag.remove_at(i)
					J.add_gold(12)
					J.notify(&"sold_loot")
		"sleep":
			J.sleep_night()
		"reload":
			_reload()
		"die":
			J.notify(&"entered_beyond")
			PlayerData.bag.clear()
			J.notify(&"returned_home")


func _go(cls: String, order: Array) -> void:
	var name := "%s, %s" % [cls, order]
	_start(cls)
	_trip({&"cinder_ore": 2, &"frostpeak_pelt": 1})
	var xp: int = PlayerData.xp + 100000 * PlayerData.level
	for what: String in order:
		_do(what)
		_line("%s after %s" % [name, what])
	# whatever is still open, done as the line says
	for i in 6:
		match _step():
			"done": break
			"return", "sell":
				if not J.has_loot():
					_trip({&"cinder_ore": 2})
				_do("sell")
			"pay": _do("pay")
	ok(_step() == "done", "%s: done in the end (it hangs at '%s')" % [name, _step()])
	ok(J.quests.has("mq1_dimming_shard"), "%s: the story begins" % name)
	ok(PlayerData.xp + 100000 * PlayerData.level > xp, "%s: paid out" % name)
	var after: int = PlayerData.xp
	_do("reload")
	J.pay_night()
	ok(PlayerData.xp == after, "%s: paid out once" % name)


## One find, and one that is normally kept back.
func _only(id: StringName) -> void:
	_start("metal")
	_trip({id: 1})
	ok(_step() == "sell", "only %s: home is home (%s)" % [id, _step()])
	ok(J.loot_value() > 0, "only %s: Quillon has something to look at" % id)
	J.sell_all_loot()
	ok(_step() == "pay", "only %s: sold (%s)" % [id, _step()])
	ok(J.sellable().is_empty(), "only %s: nothing kept is offered again" % id)


## The usual order goes as it always did.
func _usual() -> void:
	_start("metal")
	ok(_step() == "cross", "usual: cross")
	J.notify(&"entered_beyond")
	ok(_step() == "loot", "usual: loot")
	J.add_loot(&"cinder_ore", 2)
	J.add_loot(&"map_fragment_deepwood", 1)
	ok(_step() == "return" and J.step_label(J.current_step(J.QUEST)) == "Get home alive", "usual: get home alive")
	J.notify(&"returned_home")
	ok(_step() == "sell", "usual: sell")
	J.sell_all_loot()
	ok(_step() == "pay" and PlayerData.count_of(&"map_fragment_deepwood") == 1, "usual: pay, the map still in the bag")
	J.pay_night()
	ok(_step() == "done", "usual: done")


func _jam(dir: String) -> void:
	for cls in ["metal", "life"]:
		for order in [["pay", "sell"], ["pay", "sell", "sleep"], ["pay", "sleep", "sell"]]:
			_start(cls)
			_trip({&"cinder_ore": 2, &"frostpeak_pelt": 1})
			for what: String in order:
				_do(what)
			J.save()
			DirAccess.make_dir_recursive_absolute(dir)
			DirAccess.copy_absolute(ProjectSettings.globalize_path(SaveGame.path(0)), "%s/%s_%s.save" % [dir, cls, "_".join(order)])
			print("jammed at ", _step())


func _free_saves(dir: String) -> void:
	for f in DirAccess.get_files_at(dir):
		SaveGame.slot = 0
		DirAccess.copy_absolute(dir + "/" + f, ProjectSettings.globalize_path(SaveGame.path(0)))
		SaveGame.load_game()
		J.forget()
		PlayerData.started = false
		PlayerData.ensure_started()
		var before: int = PlayerData.xp
		J._load()
		ok(_step() == "done" and J.quests.has("mq1_dimming_shard"), "%s: freed (%s)" % [f, _step()])
		var once: int = PlayerData.xp
		_reload()
		ok(PlayerData.xp == once, "%s: paid out once (%d, %d, %d)" % [f, before, once, PlayerData.xp])
