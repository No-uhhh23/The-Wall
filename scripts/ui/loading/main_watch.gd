class_name MainWatch
extends RefCounted
## A thread of its own that notices when the main thread stops making frames, and says in
## the log what it was last at. A loop inside the engine itself (Jan 1 on the PC: the
## material update list broken, "p_elem->_root" errors for ever) can't be caught from the
## main thread, and without this the log shows nothing at all.

const SILENT_MS := 20000      # no frame for this long: one line, then one every minute

static var _thread: Thread
static var _stop := false
static var _next_trim := 0
static var _frames := 0       # written by the main thread each frame (an int: no lock needed)


static func start(tree: SceneTree) -> void:
	if _thread != null:
		return
	tree.process_frame.connect(func() -> void:
		_frames += 1
		# The store of drawing programs, saved too long by the engine: looked at on the main thread,
		# and never behind a loading screen (Jan 2: the PC froze twice building the town while a
		# thread of ours cut it; not proven to be the cause, but nothing of ours runs there now).
		if not LoadingScreen.Pace.screen and Time.get_ticks_msec() >= _next_trim:
			_next_trim = Time.get_ticks_msec() + 2000
			PipelineStore.trim())
	_thread = Thread.new()
	_thread.start(_watch)


static func stop() -> void:
	_stop = true
	if _thread != null and _thread.is_started():
		_thread.wait_to_finish()
	_thread = null


static func _watch() -> void:
	var seen := -1
	var since := Time.get_ticks_msec()
	var told := 0
	while not _stop:
		OS.delay_msec(500)
		if _frames != seen:
			if told > 0:
				print("[main watch] frames again after %.0f s" % ((Time.get_ticks_msec() - since) / 1000.0))
			seen = _frames
			since = Time.get_ticks_msec()
			told = 0
			continue
		var quiet := Time.get_ticks_msec() - since
		if quiet > SILENT_MS + told * 60000:
			told += 1
			printerr("[main watch] NO FRAME for %.0f s. Last piece: '%s', loading screen %s, worker jobs %d" % [
					quiet / 1000.0, LoadingScreen.Pace.last, LoadingScreen.Pace.screen, LoadingScreen.Pace.jobs])
