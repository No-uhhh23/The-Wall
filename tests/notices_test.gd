extends SceneTree
## Notices take turns, quick answers don't queue, shouts wait for the story, one
## prompt at a time, and nothing is lost behind a menu. Run:
##   godot --headless --path . --script tests/notices_test.gd

var _failed := 0


func _check(what: String, ok: bool) -> void:
	_failed += 0 if ok else 1
	print("%s  %s" % ["ok  " if ok else "FAIL", what])


func _init() -> void:
	_run.call_deferred()


func _wait(s: float) -> void:
	await create_timer(s).timeout


func _run() -> void:
	await process_frame
	var place := Node.new()
	place.name = "Place"
	root.add_child(place)
	current_scene = place
	await process_frame
	await process_frame
	var it: Notices = Notices._it
	_check("there is one", it != null)
	Notices.told.clear()

	Notices.tell("First thing.")
	Notices.tell("Second thing.", 0.0, "Deed earned")
	Notices.tell("Second thing.")
	await _wait(0.4)
	_check("one at a time", it._text.text == "First thing." and it._notices.size() == 1)
	_check("the title stays with its own words", not it._title.visible)
	await _wait(2.4)
	_check("then the next", it._text.text == "Second thing." and it._title.text == "DEED EARNED")

	Notices.quick("Not enough mana.")
	Notices.quick("Nothing in reach.")
	Notices.tell("Third thing.")
	await _wait(4.4)
	_check("a quick answer goes ahead or is dropped, news is not", Notices.told == ["First thing.", "Second thing.", "Third thing."] or Notices.told == ["First thing.", "Second thing.", "Nothing in reach.", "Third thing."])
	_check("only the newest quick answer waits", not Notices.told.has("Not enough mana."))
	await _wait(2.4)
	_check("quiet again", not Notices.busy() and it._card.modulate.a == 0.0)

	Notices.quick("Not enough mana.")
	await _wait(0.1)
	Notices.quick("Nothing in reach.")
	await _wait(0.7)
	_check("a quick answer gives way at once", it._text.text == "Nothing in reach.")

	Notices.told.clear()
	Notices.say("Maren", "The shard is singing.", 1.0)
	Notices.shout("Raider", "Over here!")
	Notices.shout("Raider", "Get them!")
	Notices.say("Hask", "Hold the plaza.", 1.0)
	await _wait(0.3)
	_check("the story speaks first", it._speech.text.contains("singing"))
	await _wait(5.0)
	_check("all of the story, and one shout", Notices.told.has("The shard is singing.") and Notices.told.has("Hold the plaza.") and not Notices.told.has("Over here!"))

	var a := Node.new()
	var b := Node.new()
	place.add_child(a)
	place.add_child(b)
	Notices.ask(a, "interact", "Sit with Tam", 1)
	Notices.ask(b, "interact", "Talk to Maren", 2)
	_check("the prompt that matters most", Notices.asking() == "Talk to Maren")
	Notices.ask(b, "", "", 2)
	_check("then the other", Notices.asking() == "Sit with Tam")
	await _wait(0.1)
	_check("with its key", it._prompt_key.text == Controls.key("interact") and it._prompt.modulate.a == 1.0)
	a.free()
	_check("gone with whoever asked", Notices.asking() == "")

	var shop := CanvasLayer.new()
	shop.set_script(load("res://scripts/quests/bounty_board.gd"))      # any shop will do
	place.add_child(shop)
	shop.set("is_open", true)
	await _wait(1.5)
	Notices.tell("A collector pays more for this.")
	await _wait(1.0)
	_check("waits behind a menu", Notices.told.back() != "A collector pays more for this.")
	shop.set("is_open", false)
	await _wait(0.4)
	_check("and is told after it", Notices.told.back() == "A collector pays more for this.")

	Notices.say("Maren", "Said in the old place.")
	place.free()
	await process_frame
	_check("words stay behind when you leave", it._lines.is_empty() and it._line.is_empty())
	print("%d failed" % _failed)
	quit(1 if _failed else 0)
