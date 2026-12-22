extends SceneTree
## How long the longest frames are while a town goes up. -- <town>
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	await process_frame
	var id: String = OS.get_cmdline_user_args()[0]
	for round in 2:
		var t := BeyondTowns.make(id)
		root.add_child(t)
		var frames: Array = []
		var last := Time.get_ticks_usec()
		var done := [false]
		var go := func() -> void:
			await t.build()
			done[0] = true
		go.call()
		var t0 := last
		while not done[0]:
			await process_frame
			var now := Time.get_ticks_usec()
			frames.append([(now - last) / 1000.0, (now - t0) / 1000, t.get_child_count(), t.model.get_child_count() if t.model else 0])
			last = now
		for i in 5:
			await process_frame
			var now := Time.get_ticks_usec()
			frames.append([(now - last) / 1000.0, (now - t0) / 1000, "after", 0])
			last = now
		frames.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
		print("HITCH ", id, " frames ", frames.size(), " total ms ", (last - t0) / 1000, " worst [ms, at, children, pieces] ", frames.slice(0, 7))
		t.free()
	OS.kill(OS.get_process_id())
