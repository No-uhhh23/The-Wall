extends SceneTree
## The hidden test menu (scripts/testing/): it only ever touches its own save, and every jump lands where it says.
##   XDG_DATA_HOME=$(mktemp -d) godot --headless --fixed-fps 60 --path . --script res://tests/test_menu_test.gd
## -- paper    only saves, story steps and side quests, without building a scene (a minute)
## -- places   goes to every place on the menu (long)
## -- short    leaves out most people and places that the whole run visits; with "reach" it ends after the land along the Wall
## -- --pictures=DIR   only a picture of every page (xvfb-run, --rendering-driver opengl3, --resolution 1920x1080)
## -- -v       says every check, not only the failed ones
## Run on a fresh profile only: it refuses when saves exist. The checks are in test_menu_checks.gd, because a script
## given to --script is read before the autoloads have their names.


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var checks: Node = load("res://tests/test_menu_checks.gd").new()
	root.add_child(checks)
	checks.run()
