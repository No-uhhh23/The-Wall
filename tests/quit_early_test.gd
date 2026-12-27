extends SceneTree
## Closes the window right after the game has started, while two threads still read
## scripts and shapes: the game must end by itself (it once hung for good). Run:
##   godot --headless --path . --script res://tests/quit_early_test.gd [-- after=0.1]
## Run it on Vulkan too, where it hung longest (in the cloud with VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json):
##   xvfb-run -a godot --audio-driver Dummy --path . --script res://tests/quit_early_test.gd -- after=0.1
## Passes when it exits with 0; a watch ends it with "FAIL" after 40 s.


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var after := 0.1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("after="):
			after = float(a.trim_prefix("after="))
	await create_timer(after).timeout
	print("still reading: ", root.get_node("Loading")._reading())
	OS.create_process("sh", ["-c", "sleep 40; if grep -q quit_early /proc/%d/cmdline 2>/dev/null; then kill -9 %d; echo 'FAIL  the game hangs when closed early'; fi" % [OS.get_process_id(), OS.get_process_id()]])
	print("quit_early_test: closing at %d ms" % Time.get_ticks_msec())
	root.get_node("Loading").notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
