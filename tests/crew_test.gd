extends SceneTree
## Does the picture keep moving while a big group job runs? With every worker on
## the job (-1) it stands still until the job is done, with Pace.crew() it doesn't.
## Needs real drawing (not headless), about 10 s:
##
##   godot --path . --audio-driver Dummy --resolution 64x64 --script res://tests/crew_test.gd

const Pace := preload("res://scripts/ui/loading/load_pace.gd")


func _initialize() -> void:
	_run.call_deferred()


func _work(_i: int) -> void:
	OS.delay_msec(40)      # takes the threads, not the processor


func _run() -> void:
	for n in root.find_children("FirstSight", "", true, false):
		n.set_process(false)
	var cam := Camera3D.new()
	cam.position.z = 60.0
	root.add_child(cam)
	var box := BoxMesh.new()
	for i in 3000:
		var mi := MeshInstance3D.new()
		mi.mesh = box
		mi.position = Vector3(i % 60 - 30, i / 60 - 25, 0)
		root.add_child(mi)
	for i in 120:
		await process_frame
	var got := {}
	for n in [-1, Pace.crew()]:
		var id := WorkerThreadPool.add_group_task(_work, 100, n, true)
		var last := Time.get_ticks_usec()
		var worst := 0
		while not WorkerThreadPool.is_group_task_completed(id):
			await process_frame
			var now := Time.get_ticks_usec()
			worst = maxi(worst, now - last)
			last = now
		WorkerThreadPool.wait_for_group_task_completion(id)
		got[n] = worst / 1000
		print("%2d workers: longest frame %d ms" % [n, worst / 1000])
	print("PASSED" if got[Pace.crew()] < got[-1] / 2 else "FAILED")
	OS.kill(OS.get_process_id())
