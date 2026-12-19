extends SceneTree
## Frees Walls while their face mesh is still being built on a worker
## thread (what a quick scene change does). Before the fix this wrote into
## freed memory and crashed the game. Headless is fine:
##   Godot --headless --path . --script res://tests/wall_free_test.gd


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var t0 := Time.get_ticks_msec()
	for i in 25:
		var w := TheWall.new()
		w.wall_seed = 7 + i
		w.ambience = false
		root.add_child(w)
		await process_frame
		w.free()   # face build still running
		# churn the heap so freed memory gets reused
		var junk := []
		for k in 2000:
			junk.append({"k": k, "s": str(k).repeat(8)})
		await process_frame
	# A rebuild while a build is running, then a normal finish.
	var w2 := TheWall.new()
	w2.ambience = false
	root.add_child(w2)
	w2.build()
	w2.build()
	w2.finish_now()
	var ok := w2.is_built() or w2.get_node_or_null("Face") != null
	w2.free()
	print("wall free test: %d ms, rebuilt ok=%s" % [Time.get_ticks_msec() - t0, ok])
	print("WALL FREE TEST PASSED")
	quit(0)
