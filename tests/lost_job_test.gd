extends SceneTree
## Does whoever waits in Pace.on_worker() go on when Godot has forgotten the job?
##
##   godot --headless --path . --script res://tests/lost_job_test.gd
##
## One "Invalid Task ID" line is right, that is the forgotten job.
##
## Godot 4.8 forgets jobs by itself when several load files that share other files,
## and now and then such jobs wait for each other for good. To see both (80 s at most):
##
##   ... -- --pool       about one job in ten forgotten, sooner or later one stuck
##   ... -- --threads    the same loads on threads of our own: neither

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const DIR := "user://lost_job_test/"
const JOBS := 8

var _back := false
var _id := -1
var _done := {}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if "--pool" in args or "--threads" in args:
		await _side_by_side("--threads" in args)
		return
	Pace.active = true
	Pace.budget = 0          # look once a frame, not all the time
	_wait_for_one()
	while _id < 0:
		await process_frame
	WorkerThreadPool.wait_for_task_completion(_id)     # now the pool has forgotten it
	var since := Time.get_ticks_msec()
	while not _back and Time.get_ticks_msec() - since < 3000:
		await process_frame
	print("PASS: it went on" if _back else "FAIL: left waiting for a forgotten job")
	quit(0 if _back else 1)


func _wait_for_one() -> void:
	await Pace.on_worker(func() -> void:
		_id = WorkerThreadPool.get_caller_task_id()
		OS.delay_msec(300), "lost job test")
	_back = true


func _load_one(i: int) -> void:
	load(DIR + "a%d.tres" % (i % 6))
	_done[i] = true


func _side_by_side(threads: bool) -> void:
	_make_files()
	var rounds := 0
	var lost := 0
	var stuck := 0
	var t0 := Time.get_ticks_msec()
	while stuck == 0 and Time.get_ticks_msec() - t0 < 75000:
		_done = {}
		for i in JOBS:
			_done[i] = false
		var running := []
		for i in JOBS:
			if threads:
				running.append(Thread.new())
				running[i].start(_load_one.bind(i))
			else:
				running.append(WorkerThreadPool.add_task(_load_one.bind(i), true))
		var since := Time.get_ticks_msec()
		while _done.values().has(false) and Time.get_ticks_msec() - since < 5000:
			await process_frame
		stuck = _done.values().count(false)
		if stuck:
			break
		OS.delay_msec(2)
		for r in running:
			if threads:
				r.wait_to_finish()
			elif WorkerThreadPool.is_task_completed(r):
				WorkerThreadPool.wait_for_task_completion(r)
			else:
				lost += 1
		rounds += 1
	print("%d rounds of %d loads, %d forgotten, %d stuck for good" % [rounds, JOBS, lost, stuck])
	OS.kill(OS.get_process_id())     # a stuck one would keep the game from closing


## Six files that each need eight of twelve small ones.
func _make_files() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	for b in 12:
		_write("b%d" % b, "", "resource_name = \"b\"\nmetadata/numbers = %s\n" % var_to_str(range(4000)))
	for a in 6:
		var needs := ""
		var list := PackedStringArray()
		for k in 8:
			needs += "[ext_resource type=\"Resource\" path=\"%sb%d.tres\" id=\"%d\"]\n" % [DIR, (a + k) % 12, k]
			list.append("ExtResource(\"%d\")" % k)
		_write("a%d" % a, needs + "\n", "metadata/keep = [%s]\n" % ", ".join(list))


func _write(name: String, needs: String, body: String) -> void:
	var f := FileAccess.open(DIR + name + ".tres", FileAccess.WRITE)
	f.store_string("[gd_resource type=\"Resource\" format=3]\n\n" + needs + "[resource]\n" + body)
	f.close()
