extends SceneTree
## The notice board: closing at once, opening again quickly, taking a job before the likenesses are there, the same
## pictures the next time, and nobody left behind in memory. Seconds; pictures only in a window:
##   godot --headless --path . --script res://tests/notice_board_test.gd [-- --shots=DIR]

var fails := 0
var shots := ""
var b: CanvasLayer


func ok(good: bool, what: String) -> void:
	print(("ok    " if good else "FAIL  ") + what)
	fails += int(not good)


func _initialize() -> void:
	_run.call_deferred()


func _wait(n: int) -> void:
	for i in n:
		await process_frame


func _shot(called: String) -> void:
	if shots != "":
		await _wait(3)
		root.get_texture().get_image().save_png("%s/%s.png" % [shots, called])


func _faces() -> Array:
	return b._row.find_children("*", "TextureRect", true, false).filter(func(t: Node) -> bool: return t.has_meta("of"))


func _sheets() -> int:
	return (b._row.get_children() + b._jobs.get_children()).filter(func(c: Node) -> bool: return not c.is_queued_for_deletion()).size()


func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			shots = a.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(shots)
	SaveGame.new_game("metal", "male")
	root.get_node("Journey").finish_intro()
	PlayerData._start_fresh(0)
	PlayerData.started = true
	PlayerData.level = 5
	var place := Node3D.new()
	root.add_child(place)
	current_scene = place
	b = load("res://scripts/quests/bounty_board.gd").new()
	place.add_child(b)
	await _wait(5)
	for late: int in [0, 1, 3, 9, 20]:      # closed after so many frames, and at once open again
		b.read(null)
		await _wait(late)
		b.close()
		b.read(null)
		await _wait(12)
		if late == 0:
			await _shot("paper_first")
		ok(_sheets() == 7 and _faces().size() == 3, "closed after %d frames and opened again: %d sheets, %d faces" % [late, _sheets(), _faces().size()])
		b.close()
		await _wait(2)
	b.read(null)
	await _wait(14)
	var buttons: Array = b._jobs.find_children("*", "Button", true, false)
	ok(not buttons.is_empty(), "a job can be taken")
	var before: Array = b._row.get_children()
	buttons[0].grab_focus()
	buttons[0].pressed.emit()
	await _wait(4)
	ok(b._row.get_children() == before and _sheets() == 7, "taking one changes only that sheet")
	ok(b._jobs.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.text == "TAKEN"), "it says TAKEN")
	ok(root.gui_get_focus_owner() != null, "the next one is in hand")
	for i in 900:
		await process_frame
		if _faces().all(func(t: TextureRect) -> bool: return t.texture != null):
			break
	await create_timer(1.5).timeout
	await _shot("all")
	ok(b._prints.size() == 3, "three likenesses")
	for t: TextureRect in _faces():
		ok(t.texture == b._prints[b._who(t.get_meta("of"))].get_texture(), "%s has their own face" % t.get_meta("of"))
	ok(b.find_children("*", "Adventurer", true, false).is_empty(), "nobody stands behind the pictures any more")
	b.close()
	await _wait(3)
	b.read(null)
	await _wait(12)
	ok(b._prints.size() == 3 and _faces().all(func(t: TextureRect) -> bool: return t.texture != null), "the same pictures at once the next time")
	b.close()
	b.read(null)
	await _wait(2)
	b.queue_free()      # leaving town with it open
	await _wait(30)
	print("notice board: %d failure(s)" % fails)
	OS.kill(OS.get_process_id())
