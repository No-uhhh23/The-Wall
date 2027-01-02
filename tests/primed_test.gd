extends SceneTree
## Pace.primed(): the first piece of a new kind of group job runs alone, every piece
## runs once, and from then on the job goes to the workers as it is.
##
##   godot --headless --path . --script res://tests/primed_test.gd
##
## In the cloud Godot may hang after the last line, like other tests here.

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const COUNT := 40

var _lock := Mutex.new()
var _in := 0
var _most_before := 0      # side by side while the first piece ran
var _most := 0
var _done: Array[int] = []


func _initialize() -> void:
	_run.call_deferred()


func _piece(i: int) -> void:
	_lock.lock()
	_in += 1
	_most = maxi(_most, _in)
	if _done.is_empty():
		_most_before = _most
	_lock.unlock()
	OS.delay_msec(5)
	_lock.lock()
	_in -= 1
	_done.append(i)
	_lock.unlock()


func _run() -> void:
	var bad := 0
	var job := Pace.primed(_piece, COUNT, "test")
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(job, COUNT, -1, true))
	_done.sort()
	bad += int(job == Callable(_piece)) + int(_most_before != 1) + int(_done != Array(range(COUNT), TYPE_INT, "", null))
	print("  first time: %d side by side at the first piece, %d later, %d pieces" % [_most_before, _most, _done.size()])
	bad += int(Pace.primed(_piece, COUNT, "test") != Callable(_piece))
	_done.clear()
	_most = 0
	Pace.active = true
	await Pace.on_workers(_piece, COUNT, "test two")
	_done.sort()
	bad += int(_done != Array(range(COUNT), TYPE_INT, "", null)) + int(_most_before != 1)
	print("PRIMED TEST: %s" % ("ok" if bad == 0 else "%d wrong" % bad))
	quit(1 if bad else 0)
