extends SceneTree
## Builds every wonder, small thing and hand-made place beyond the Wall one after another, as a
## ride would, and prints the ones that hold up a frame. Headless, 2 to 3 minutes:
##   godot --headless --path . --script res://tests/wonder_cost.gd -- [--over=20] [--only=standing_rain] [--places]
## --places: only the hand-made places in the north.

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
var over := 20.0
var only := ""
var frames: Array[float] = []
var clock := Clock.new()


## Times one frame's scripts: from the first thing in it to the last _process.
class Clock extends Node:
	var since := 0
	var into: Array[float]
	func _process(_d: float) -> void:
		into.append((Time.get_ticks_usec() - since) / 1000.0)


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--over="):
			over = float(a.get_slice("=", 1))
		elif a.begins_with("--only="):
			only = a.get_slice("=", 1)
	_run.call_deferred()


func _run() -> void:
	process_frame.connect(func() -> void: clock.since = Time.get_ticks_usec())
	clock.process_priority = 100000
	clock.into = frames
	root.add_child(clock)
	load("res://scripts/beyond/beyond_travel.gd").enter(self, &"verdant_gate")
	while current_scene == null or not current_scene.get("ready_to_play") or not current_scene.get("north_ready"):
		await process_frame
	# gates and hidden places still go up after the curtain: only then is a frame ours alone
	var quiet := 0
	var limit := Time.get_ticks_msec() + 60000
	while quiet < 90 and Time.get_ticks_msec() < limit:
		quiet = quiet + 1 if Pace.waiting == 0 and Pace.jobs == 0 and not Pace.active else 0
		await process_frame
	print("WONDER COST begins, land quiet: %s" % (quiet >= 90))
	OS.low_processor_usage_mode_sleep_usec = 0
	Engine.max_fps = 60
	var w: Node = current_scene.wonders
	w.set_process(false)
	current_scene.player.process_mode = Node.PROCESS_MODE_DISABLED
	var kinds := {}
	var keeper: Node = current_scene.find_child("Places", true, false)
	keeper.set_process(false)
	var places: Array = BeyondPlaces.PLACES.keys().map(func(k: StringName) -> String: return "place:" + k)
	for id: String in places if "--places" in OS.get_cmdline_user_args() else places + w.spots.keys() + w.small.keys():
		var kind := id.get_slice("#", 0)
		var place := StringName(id.trim_prefix("place:")) if id.begins_with("place:") else &""
		if kinds.has(kind) or w.made.has(id) or keeper._roots.has(place) or (only != "" and not id.contains(only)):
			continue
		kinds[kind] = true
		var done := [false]
		frames.clear()
		(func() -> void:
			if place:
				await keeper.raise(place)
			else:
				await w._make(id)
			done[0] = true).call()
		frames.append((Time.get_ticks_usec() - clock.since) / 1000.0)      # what the call did at once
		while not done[0]:
			await process_frame
		await process_frame
		var worst: float = frames.max()
		if worst > over:
			print("WONDER COST %-26s worst %6.1f ms, in frame %d of %d" % [id, worst, frames.find(worst), frames.size()])
	print("WONDER COST done, %d of them" % kinds.size())
	OS.kill(OS.get_process_id())
