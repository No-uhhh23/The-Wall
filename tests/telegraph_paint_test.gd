extends SceneTree
## The attack markers' pictures are painted ahead on a worker: none is left to paint in a fight,
## and they are the same pictures.  godot --headless --path . --script res://tests/telegraph_paint_test.gd
func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var t0 := Time.get_ticks_msec()
	var id := WorkerThreadPool.add_task(MobTelegraphs._paint_ahead)
	while not WorkerThreadPool.is_task_completed(id):
		await process_frame
	WorkerThreadPool.wait_for_task_completion(id)
	var n := MobTelegraphs._tex_cache.size()
	print("painted %d in %d ms on a worker" % [n, Time.get_ticks_msec() - t0])
	var worst := 0
	for mob: StringName in MobCatalog.ids():
		for a: Dictionary in MobCatalog.get_def(mob).attacks:
			if String(a.kind) in ["melee", "breath", "beam"]:
				var t := Time.get_ticks_usec()
				MobTelegraphs._glow_tex(MobTelegraphs._wedge_tex(float(a.arc), MobTelegraphs._line_of(a)), MobTelegraphs._kind_color(a))
				worst = maxi(worst, Time.get_ticks_usec() - t)
	var failed := 0
	if MobTelegraphs._tex_cache.size() != n:
		failed += 1
		print("FAIL some were still to be painted: %d" % (MobTelegraphs._tex_cache.size() - n))
	if n < 5:
		failed += 1
	print("telegraph_paint_test: longest ask in a fight %.2f ms, %d failed" % [worst / 1000.0, failed])
	quit(failed)
