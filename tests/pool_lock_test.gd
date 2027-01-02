extends SceneTree
## Nothing that belongs to a worker job may die while the engine's pool is locked.
##
##   godot --headless --path . --script res://tests/pool_lock_test.gd
##
## Godot 4.8 destroys a job's Callable inside wait_for_task_completion(), with the
## pool's own lock held. If that Callable is the last to hold a mesh, the mesh asks
## the renderer for its lock there, while a worker that compiles a pipeline holds
## that one and asks the pool for its own (RenderingDevice::update_pipeline_cache):
## the loading screen stands still for good (Pace.add_task keeps the Callable until after
## the wait). In the cloud Godot may hang after the last line, like other tests here. Here a thing that dies looks whether
## the pool answers another thread.

const Pace := preload("res://scripts/ui/loading/load_pace.gd")


class Canary extends RefCounted:
	static var died := 0
	static var locked := 0
	static var probe := -1
	func touch() -> void:
		pass
	func _notification(what: int) -> void:
		if what != NOTIFICATION_PREDELETE:
			return
		died += 1
		var said := [false]
		var t := Thread.new()
		t.start(func() -> void:
			WorkerThreadPool.is_task_completed(probe)
			said[0] = true)
		var since := Time.get_ticks_msec()
		while not said[0] and Time.get_ticks_msec() - since < 500:
			OS.delay_msec(1)
		if said[0]:
			t.wait_to_finish()
		else:
			locked += 1
			late.append(t)
	static var late: Array[Thread] = []


var _bad := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	Canary.probe = WorkerThreadPool.add_task(func() -> void: pass)
	Pace.active = true
	await _case("on_worker, lambda", func() -> void:
		var c := Canary.new()
		await Pace.on_worker(func() -> void: c.touch(), "one"))
	await _case("on_worker, bound", func() -> void:
		await Pace.on_worker(_use.bind(Canary.new()), "two"))
	await _case("on_worker, across frames", func() -> void:
		await Pace.on_worker(_slow.bind(Canary.new()), "three"))
	await _case("add_task, task_wait", func() -> void:
		var id := _start()
		Pace.task_wait(id))
	await _case("add_task, bound", func() -> void:
		Pace.task_wait(Pace.add_task(_use.bind(Canary.new()), true, "five")))
	for t in Canary.late:
		t.wait_to_finish()
	print("POOL LOCK TEST: %s" % ("ok" if _bad == 0 else "%d died under the pool's lock" % _bad))
	quit(1 if _bad else 0)


func _start() -> int:
	var c := Canary.new()
	return Pace.add_task(func() -> void: c.touch(), true, "four")


func _case(what: String, go: Callable, say := true) -> void:
	Canary.died = 0
	Canary.locked = 0
	await go.call()
	go = Callable()
	var since := Time.get_ticks_msec()
	while Canary.died == 0 and Time.get_ticks_msec() - since < 3000:
		await process_frame
	if Canary.locked > 0 or Canary.died != 1:
		_bad += 1
		say = true
	if say:
		print("  %-26s died %d, under the lock %d" % [what, Canary.died, Canary.locked])


func _use(c: Canary) -> void:
	c.touch()


func _slow(c: Canary) -> void:
	OS.delay_msec(120)
	c.touch()
