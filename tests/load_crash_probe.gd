extends SceneTree
## Headless: loads the land beyond, says how far it got, quits. Run it in a loop
## to catch crashes while loading (exit code 127 or 139 = crashed).


func _initialize() -> void:
	_run.call_deferred()


func _say(s: String) -> void:
	print("PROBE ", Time.get_ticks_msec(), " ", s)


func _run() -> void:
	var scene: Node = load(BeyondTravel.BEYOND_SCENE).instantiate()
	_say("instantiated")
	root.add_child(scene)
	current_scene = scene
	_say("added")
	await scene.world_ready
	_say("ready")
	for k in 4:
		for i in 60:
			await process_frame
		_say("frames %d" % ((k + 1) * 60))
	quit()
