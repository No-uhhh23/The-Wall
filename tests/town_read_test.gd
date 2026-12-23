extends SceneTree
## The stored town is read while something new comes into view: does the game hang?
## It did (Dec 23): the reading filled the workers' slow lane, where Godot also
## prepares pipelines, and waited there for the main thread, which waited for the
## pipeline. Needs real drawing (Vulkan or D3D12, not headless) and a stored town
## (any earlier load of the outpost leaves one).
##
##   godot --path . --audio-driver Dummy --resolution 64x64 --script res://tests/town_read_test.gd
##   ... -- --old    the way it was read before: hangs

const Town := preload("res://scripts/outpost/town/town_builder.gd")
const Pace := preload("res://scripts/ui/loading/load_pace.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for i in 5:
		await process_frame
	for n in root.find_children("FirstSight", "", true, false):
		n.set_process(false)       # it would keep the same workers busy
	var watch := Thread.new()      # the main thread can't tell that it hangs
	watch.start(func() -> void:
		OS.delay_msec(30000)
		print("FAILED: hung for 30 s")
		OS.kill(OS.get_process_id()))
	var paths := PackedStringArray()
	for d in DirAccess.get_directories_at(Town.CACHE_DIR):
		if d.begins_with("town_"):
			for f in DirAccess.get_files_at(Town.CACHE_DIR + "/" + d):
				if f.ends_with(".scn"):
					paths.append("%s/%s/%s" % [Town.CACHE_DIR, d, f])
	if paths.is_empty():
		print("FAILED: no stored town, load the outpost once first")
		OS.kill(OS.get_process_id())
		return
	var t := Time.get_ticks_msec()
	Pace.begin()
	var old := "--old" in OS.get_cmdline_user_args()
	var stored: Town.StoredParts
	if old:
		for p in paths:
			ResourceLoader.load_threaded_request(p, "PackedScene", false, ResourceLoader.CACHE_MODE_IGNORE)
	else:
		stored = Town.StoredParts.new(paths, root)
	# The engine does this when it needs a pipeline it queued a moment ago.
	WorkerThreadPool.wait_for_task_completion(WorkerThreadPool.add_task(func() -> void: pass))
	print("the slow lane was free after %d ms" % (Time.get_ticks_msec() - t))
	var read := 0
	for p in paths:
		while (ResourceLoader.load_threaded_get_status(p) == ResourceLoader.THREAD_LOAD_IN_PROGRESS) if old else not stored.has(p):
			await process_frame
		if OS.has_environment("DBG"): print("DBG ", p.get_file(), " ", Time.get_ticks_msec() - t)
		if (ResourceLoader.load_threaded_get(p) if old else stored.take(p)) is PackedScene:
			read += 1
	print("%s: %d of %d parts read in %d ms" % ["PASSED" if read == paths.size() else "FAILED", read, paths.size(), Time.get_ticks_msec() - t])
	OS.kill(OS.get_process_id())
