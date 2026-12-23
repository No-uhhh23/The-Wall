extends SceneTree
## The compass, quick heal, footsteps, monster voices and weather must be there
## when the curtain lifts beyond, not once the hidden places are all built.
## godot --headless --path . --script res://tests/arrival_plugins_test.gd

const WANTED := ["EssentialsHud", "Footsteps", "LowHealth", "Wildlife", "MobVoices", "ChronicleWatch", "Atmosphere/Weather"]
const SOON := 1.0   # seconds after the curtain


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	change_scene_to_file("res://scenes/ui/title_menu.tscn")
	await create_timer(1.0).timeout
	SaveGame.intro_done = true
	PlayerData.ensure_started()
	var loading: Node = root.get_node("Loading")
	BeyondTravel.enter(self, &"verdant_gate")
	while not loading.busy:
		await process_frame
	while loading.busy:
		await process_frame
	await create_timer(SOON).timeout
	var missing := WANTED.filter(func(n: String) -> bool: return current_scene.get_node_or_null(n) == null)
	print("ARRIVAL PLUG-INS %s" % ("PASS" if missing.is_empty() else "FAIL, not there %.0f s after the curtain: %s" % [SOON, missing]))
	OS.kill(OS.get_process_id())   # builders are still at work: no need to wait for them
