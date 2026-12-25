extends SceneTree
## A crash or a power cut while saving never loses the character (SaveGame's three copies).
##   godot --headless --path . --script res://tests/save_safety_test.gd   (use a scratch XDG_DATA_HOME)
## -- --hammer saves without a pause until it is killed; -- --look says what the slot holds then.

var _bad := 0


func ok(good: bool, what: String) -> void:
	print(("ok    " if good else "FAIL  ") + what)
	if not good:
		_bad += 1


func _initialize() -> void:
	_run.call_deferred()


## A fresh character with three saves behind it: 100, 200 and then 300 gold.
func _three_saves() -> void:
	SaveGame.slot = 3
	SaveGame.new_game("life", "female", "Wren")
	for g in [100, 200, 300]:
		SaveGame.gold = g
		SaveGame._backed_msec = -1000000
		SaveGame.save()


## What a new start of the game finds in the slot.
func _after_restart() -> int:
	SaveGame._written = ""
	SaveGame._written_slot = -1
	SaveGame.gold = -1
	SaveGame.loaded = false
	return SaveGame.gold if SaveGame.latest_slot() == 3 and SaveGame.load_game(3) and SaveGame.char_name == "Wren" else -1


func _read(tail: String) -> PackedByteArray:
	return FileAccess.get_file_as_bytes(SaveGame.path(3) + tail)


func _put(tail: String, bytes: PackedByteArray) -> void:
	var f := FileAccess.open(SaveGame.path(3) + tail, FileAccess.WRITE)
	f.store_buffer(bytes)
	f.close()


func _drop(tail: String) -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveGame.path(3) + tail))


func _hammer() -> void:
	if not SaveGame.load_game(3):
		SaveGame.slot = 3
		SaveGame.new_game("life", "female", "Wren")
	var bag := {}
	for i in 300:
		bag["thing_%d" % i] = {"id": "iron_sword", "count": i}
	while true:
		SaveGame.gold += 1
		SaveGame.extra = {"bag": bag, "n": SaveGame.gold}
		SaveGame._backed_msec -= 50000      # the backup changes hands often too
		SaveGame.save()
		printerr("saved ", SaveGame.gold)


func _run() -> void:
	if OS.get_cmdline_user_args().has("--hammer"):
		_hammer()
		return
	if OS.get_cmdline_user_args().has("--look"):
		print("holds %d" % (SaveGame.gold if SaveGame.load_game(3) and SaveGame.extra.n == SaveGame.gold else -1))
		OS.kill(OS.get_process_id())
		return
	for i in SaveGame.MAX_SLOTS:
		SaveGame.erase(i)
	_three_saves()
	ok(_after_restart() == 300, "an ordinary save loads")
	ok(not FileAccess.file_exists(SaveGame.path(3) + ".new"), "and leaves nothing half done")

	# The file itself spoilt, at every length: the one before it is loaded.
	_three_saves()
	var whole := _read("")
	var lost := 0
	for n in range(0, whole.size() - 1, 3):
		_put("", whole.slice(0, n))
		var g := _after_restart()
		if g != 200 and g != 300:
			lost += 1
	ok(lost == 0, "cut short at any of %d lengths: the last good copy loads" % (whole.size() / 3))
	var zeros := PackedByteArray()
	zeros.resize(whole.size())
	_put("", zeros)
	ok(_after_restart() == 200, "a file full of zeros: the last good copy loads")

	# Playing on after that never makes the damaged file the backup.
	SaveGame.gold = 400
	SaveGame.save()
	ok(_after_restart() == 400 and SaveGame._whole(SaveGame._words_of(SaveGame.path(3) + ".bak")) != null, "the next save is whole, and so is its backup")

	# Stopped while writing the fourth save, and between any two steps.
	for part in [0.0, 0.1, 0.5, 0.95]:
		_three_saves()
		_put(".new", whole.slice(0, int(whole.size() * part)))
		ok(_after_restart() == 300, "stopped with %d %% written: nothing lost" % int(part * 100))
		SaveGame.gold = 400
		SaveGame.save()
		ok(_after_restart() == 400, "  and the next save works")
	_three_saves()
	var third := _read("")
	SaveGame.gold = 400
	SaveGame._backed_msec = Time.get_ticks_msec()
	SaveGame.save()
	var fourth := _read("")
	_put("", third)
	_put(".new", fourth)
	ok(_after_restart() >= 300, "stopped before the old one moved: at most one save lost")
	_put(".bak", third)
	_drop("")
	ok(_after_restart() == 400, "stopped between the two moves: nothing lost")
	SaveGame.gold = 500
	SaveGame.save()
	ok(_after_restart() == 500 and "gold=400" in SaveGame._words_of(SaveGame.path(3) + ".bak"), "  and the next save keeps that one as its backup")

	# Erased is erased.
	for left in ["", ".new", ".bak"]:
		_three_saves()
		for tail in SaveGame.COPIES:
			_put(tail, whole)
		for tail in SaveGame.COPIES:
			if tail != left:
				_drop(tail)
		ok(SaveGame.exists(3) and SaveGame.first_free_slot() == 0, "a slot with only save%s is taken" % left)
		SaveGame.erase(3)
		ok(not SaveGame.exists(3) and SaveGame.latest_slot() == -1 and not SaveGame.load_game(3), "  and empty once erased")
	_put(".bak", whole)
	SaveGame.slot = 3
	SaveGame.new_game("metal", "male", "Tam")
	_put("", PackedByteArray())
	SaveGame._written_slot = -1
	ok(SaveGame.latest_slot() == -1, "a new character never falls back to an old one's backup")

	# A save from before this opens as it did.
	SaveGame.erase(3)
	_put("", "[meta]\n\nversion=1\ncreated_unix=5\nlast_played_unix=9\n\n[player]\n\nclass_id=\"life\"\nname=\"Wren\"\ngold=77\n\n[extra]\n\ndata={\"a\": 1}\n".to_utf8_buffer())
	ok(_after_restart() == 77 and SaveGame.extra.get("a") == 1, "an old save opens")

	# What it costs: about a real save after some hours, and one ten times that.
	for things in [110, 1100]:
		_time(things)
	print("save safety: %d failure(s)" % _bad)
	OS.kill(OS.get_process_id())


func _time(things: int) -> void:
	var big := {}
	for i in things:
		big["thing_%d" % i] = {"id": "iron_sword", "name": "A sword with a long name", "stats": {"damage": 12.5, "weight": 3.0}, "count": i}
	SaveGame.extra = {"bag": big}
	var old := []
	var now := []
	for i in 30:
		var cf := ConfigFile.new()
		cf.set_value("extra", "data", SaveGame.extra)
		var t := Time.get_ticks_usec()
		cf.save("user://timing.cfg")
		old.append(Time.get_ticks_usec() - t)
		SaveGame._backed_msec = -1000000
		t = Time.get_ticks_usec()
		SaveGame.save()
		now.append(Time.get_ticks_usec() - t)
	old.sort()
	now.sort()
	print("one save of %d KB: %.1f ms before, %.1f ms now (middle), longest %.1f and %.1f" % [_read("").size() / 1024, old[15] / 1000.0, now[15] / 1000.0, old[-1] / 1000.0, now[-1] / 1000.0])
