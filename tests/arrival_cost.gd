extends SceneTree
## Crosses to the land beyond and times every frame from the curtain until the land is quiet (hidden
## places, stashes, chests and far gates still go up then). Headless, about a minute:
##   godot --headless --path . --script res://tests/arrival_cost.gd
## Prints how many frames were long, and the last piece of work named in the worst ones.
const Pace := preload("res://scripts/ui/loading/load_pace.gd")
var t0 := 0
var ms: Array = []
var on := false
func _initialize(): go.call_deferred()
func go():
	process_frame.connect(func():
		var now := Time.get_ticks_usec()
		if on and t0 > 0: ms.append([(now-t0)/1000.0, Pace.log[-1][1] if Pace.log else ""])
		t0 = now)
	OS.low_processor_usage_mode_sleep_usec = 0
	load("res://scripts/beyond/beyond_travel.gd").enter(self, &"verdant_gate")
	while current_scene == null or not current_scene.get("ready_to_play"): await process_frame
	Pace.record = true
	on = true
	var from := Time.get_ticks_msec()
	var quiet := 0
	while (quiet < 120 or Time.get_ticks_msec() < from + 8000) and Time.get_ticks_msec() < from + 70000:
		quiet = quiet + 1 if Pace.waiting == 0 and Pace.jobs == 0 else 0
		await process_frame
	on = false
	var v := ms.map(func(a): return a[0]); v.sort()
	var c := func(x): return v.filter(func(q): return q > x).size()
	print("ARRIVAL %d frames in %d s, over 8/15/25/40 ms: %d %d %d %d, worst %.0f, chests %d" % [v.size(), (Time.get_ticks_msec()-from)/1000, c.call(8.0), c.call(15.0), c.call(25.0), c.call(40.0), v[-1], root.find_children("LidPivot","",true,false).size()])
	ms.sort_custom(func(a,b): return a[0]>b[0])
	print("ARRIVAL worst: ", ms.slice(0,12).map(func(a): return "%.0f %s" % a))
	OS.kill(OS.get_process_id())
