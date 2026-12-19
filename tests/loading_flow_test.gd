extends SceneTree
## Drives a real scene change through the Loading autoload and checks that
## the curtain goes up, the scene swaps, and the curtain comes down again.

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	change_scene_to_file("res://tests/loading/a.tscn")
	await process_frame
	await process_frame
	var loading: LoadingScreen = root.get_node("Loading")
	var t0 := Time.get_ticks_msec()
	LoadingScreen.go(self, "res://tests/loading/b.tscn", {"spawn": &"sunscar_mesa"})
	await process_frame
	assert(loading.busy, "curtain should be up")
	print("vignette: ", loading._vignette.title, " / dest: ", loading._dest_label.text)
	await loading.finished
	print("scene now: ", current_scene.name, " after ", Time.get_ticks_msec() - t0, " ms; busy=", loading.busy)
	var ok := current_scene.name == "B" and not loading.busy and loading._curtain == null
	# second hop: interacted -> waits for a key
	LoadingScreen.go(self, "res://tests/loading/a.tscn", {"destination": "The Outpost"})
	await create_timer(0.8).timeout
	loading._vignette.poke_center()
	await create_timer(3.5).timeout
	var waiting := loading._waiting_key
	var k := InputEventKey.new()
	k.keycode = KEY_SPACE
	k.pressed = true
	root.push_input(k)
	await loading.finished
	ok = ok and waiting and current_scene.name == "A"
	print("waited for key: ", waiting, "  scene now: ", current_scene.name)
	print("LOADING FLOW TEST ", "PASSED" if ok else "FAILED")
	quit(0 if ok else 1)
