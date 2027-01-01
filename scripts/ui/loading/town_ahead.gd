class_name TownAhead
extends RefCounted
## The first start after an install or an update builds the whole town and keeps it on disk (TownBuilder's
## cache). That took most of the first loading, while the title, the choice of a hero and the opening shadow
## play stood idle before it. So while they are up, a second copy of the game, without window or sound, does
## that work in a process of its own: the title loses no frame to it, and nothing two threads share can be
## caught half made. The loading then reads what is ready, or waits for the rest.
##
## The game:  the title calls begin(); TownBuilder.build() awaits wait(); quit_safely() calls stop().
## The copy:  is started with "-- --town-ahead=<cache folder>"; LoadingScreen._ready() calls be_builder().
## They talk through two small files in that folder: ahead_go (the game: "1" take it easy, "2" a loading
## screen waits) and ahead_at (the copy: how many pieces it has done). A copy that hears nothing for
## FORSAKEN seconds ends itself; one that gets nowhere for STUCK seconds is ended, and the game builds the
## town as before. Files only count once they are whole (written as .part and renamed; "done" in the town's folder).

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const VistaFront := preload("res://scripts/vista/vista_front.gd")
const FLAG := "--town-ahead="
const FORSAKEN := 60.0
const STUCK := 45.0
const ROOM := 5 << 30         # bytes that must be free: the copy takes up to 3.7 GB, and the title must not be swapped out
const QUIET_CREW := 2          # workers a group job of the copy may take while somebody looks at the title

static var wanted := false     # the title is up, and would like to know whether the town is there
static var missing := false    # it is not (look(), on the reader's thread)
static var _pid := -1
static var _begun := false


# ---------------------------------------------------------------- the game

## From the title. Waits until the start's reader has looked, then sends the copy off if there is work.
static func begin(tree: SceneTree) -> void:
	wanted = true
	if _begun or is_copy():
		return
	_begun = true
	while not LoadingScreen._scripts_ready:
		await tree.process_frame
	var ls: LoadingScreen = tree.root.get_node_or_null(^"Loading")
	if not missing or Pace.closing or (ls and ls.busy):      # pressed straight through: the game is as quick by itself
		return
	var free: int = OS.get_memory_info().get("available", -1)
	if free >= 0 and free < ROOM:
		print("Town ahead: only %d MB free, the loading builds it" % (free >> 20))
		return
	var dir := ProjectSettings.globalize_path(TownBuilder.CACHE_DIR)
	DirAccess.make_dir_recursive_absolute(dir)
	_say(dir, "ahead_at", "0")
	_say(dir, "ahead_go", "1")
	var args: Array[String] = ["--headless", "--log-file", dir + "/ahead.log"]
	if OS.has_feature("editor"):
		args.append_array(["--path", ProjectSettings.globalize_path("res://")])
	args.append_array(["--", FLAG + TownBuilder.CACHE_DIR])
	_pid = OS.create_process(OS.get_executable_path(), args)
	while running():
		_say(dir, "ahead_go", "2" if Pace.screen else "1")
		await tree.create_timer(1.0, true, false, true).timeout


## Is there anything to build? Needs the town's plan and a look at every file it is made by: on the
## thread that reads the scripts while the title comes up, before any town is built.
static func look() -> void:
	if wanted and not is_copy():
		missing = not (await TownBuilder.is_kept([OutpostBuilder.FISSURE_X])) or not VistaFront.is_kept()


static func running() -> bool:
	if _pid > 0 and not OS.is_process_running(_pid):
		_pid = -1
	return _pid > 0


## Returns once the copy is through (at once when there is none).
static func wait() -> void:
	if not running():
		return
	var tree := Engine.get_main_loop() as SceneTree
	var dir := ProjectSettings.globalize_path(TownBuilder.CACHE_DIR)
	_say(dir, "ahead_go", "2")
	var at := FileAccess.get_file_as_string(dir + "/ahead_at")
	if at == "":      # on Windows the old one is gone for a moment while it is replaced
		await tree.create_timer(0.1, true, false, true).timeout
		at = FileAccess.get_file_as_string(dir + "/ahead_at")
	if at.to_int() == 0:
		print("Town ahead: still waking up, the loading builds it")
		stop()       # still waking up: as above
		return
	var got := 0
	var since := Time.get_ticks_msec()
	while running():
		var now := FileAccess.get_file_as_string(dir + "/ahead_at").to_int()
		if now > got:
			Pace.pieces += now - got if got > 0 else 0      # the bar moves with it
			got = now
			since = Time.get_ticks_msec()
		elif Time.get_ticks_msec() - since > STUCK * 1000.0:
			push_warning("Town ahead: no progress, building it here instead")
			stop()
		for i in 6:
			await tree.process_frame
	Pace.mark("town: made ahead")


## Ends the copy. What it was writing never counts, the next start builds it again.
static func stop() -> void:
	if running():
		OS.kill(_pid)
		_pid = -1


static func _say(dir: String, file: String, what: String) -> void:
	var f := FileAccess.open(dir + "/" + file + ".part", FileAccess.WRITE)
	if f:
		f.store_string(what)
		f.close()
		DirAccess.rename_absolute(dir + "/" + file + ".part", dir + "/" + file)      # never read half written


# ---------------------------------------------------------------- the copy

static func is_copy() -> bool:
	return Array(OS.get_cmdline_user_args()).any(func(a: String) -> bool: return a.begins_with(FLAG))


static func be_builder(me: Node) -> void:
	var tree := me.get_tree()
	for a in OS.get_cmdline_user_args():
		if a.begins_with(FLAG):
			TownBuilder.CACHE_DIR = a.trim_prefix(FLAG)
	var dir := ProjectSettings.globalize_path(TownBuilder.CACHE_DIR)
	OS.low_processor_usage_mode = false
	Pace.crew_most = QUIET_CREW
	if OS.get_environment("AHEAD_LOG") != "":
		Pace.record = true
		print("Town ahead: awake after %.1f s" % (Time.get_ticks_msec() / 1000.0))
	var ear := Thread.new()
	ear.start(_listen.bind(dir))
	await tree.process_frame
	for n in tree.root.get_children():      # nothing of the game itself runs here, or writes anything
		if n != me:
			n.queue_free()
	await tree.process_frame
	Pace.begin()
	print("Town ahead: building from %.1f s" % (Time.get_ticks_msec() / 1000.0))      # a log ending here was ended early
	Pace.budget = 200000                    # no picture to keep moving
	var land := Thread.new()
	land.start(VistaFront.keep)
	var town := TownBuilder.new()
	town.only_keep = true
	tree.root.add_child(town)
	await town.build([OutpostBuilder.FISSURE_X])
	while land.is_alive() or Pace.busy():
		await tree.process_frame
	land.wait_to_finish()
	if Pace.record:
		var sums := {}
		for i in range(1, Pace.log.size()):
			sums[Pace.log[i][1]] = sums.get(Pace.log[i][1], 0.0) + (Pace.log[i][0] - Pace.log[i - 1][0]) / 1e6
		var names := sums.keys()
		names.sort_custom(func(a: String, b: String) -> bool: return sums[a] > sums[b])
		for n: String in names.slice(0, 25):
			print("    %6.1f s  %s" % [sums[n], n])
	print("Town ahead: done after %.1f s" % (Time.get_ticks_msec() / 1000.0))
	OS.kill(OS.get_process_id())            # everything is written; closing a whole town takes seconds


static func _listen(dir: String) -> void:
	var last := Time.get_ticks_msec()
	var before := -1
	while true:
		_say(dir, "ahead_at", str(Pace.pieces))
		OS.delay_msec(500)
		var at := FileAccess.get_modified_time(dir + "/ahead_go")
		if at != before:
			before = at
			last = Time.get_ticks_msec()
			Pace.crew_most = 0 if FileAccess.get_file_as_string(dir + "/ahead_go") == "2" else QUIET_CREW
		elif Time.get_ticks_msec() - last > FORSAKEN * 1000.0:
			OS.kill(OS.get_process_id())
