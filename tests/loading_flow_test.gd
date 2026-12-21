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
	# second hop: someone playing with the toy keeps the curtain up (the new
	# place waits); once they leave it be for a moment, it lifts by itself.
	LoadingScreen.go(self, "res://tests/loading/a.tscn", {"destination": "The Outpost"})
	var waiting := false
	await process_frame
	for i in 25:   # ~4 s of play, from the moment the curtain is up
		if loading._vignette == null:
			print("  curtain gone after %d pokes" % i)
			break
		loading._vignette.poke_center()
		await create_timer(0.15).timeout
		waiting = waiting or loading._waiting_key
	var stopped := Time.get_ticks_msec()
	if loading.busy:
		await loading.finished
	var after := (Time.get_ticks_msec() - stopped) / 1000.0
	ok = ok and waiting and current_scene.name == "A" and after < LoadingScreen.PLAY_GRACE + LoadingScreen.FADE_OUT + 1.0
	print("held while playing: ", waiting, ", lifted %.1f s after play stopped, scene now: " % after, current_scene.name)
	print("LOADING FLOW TEST ", "PASSED" if ok else "FAILED")
	quit(0 if ok else 1)
