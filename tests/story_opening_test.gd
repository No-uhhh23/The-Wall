extends SceneTree
## How the story begins, as it is played: you pay Ilsabet with the last of the first quest, she points you on, the title
## comes up, then the level, then the tips; then Maren's first talk and the look at the crystal. In the real town.
##   XDG_DATA_HOME=$(mktemp -d) godot --headless --fixed-fps 60 --path . --script res://tests/story_opening_test.gd
## Pictures (opengl3, LOAD_PACE=0): -- --shots=DIR [--hour=23] [--ui=1.5] [--only=title|maren|turn] [--pick=shard: only pictures named so]


func _initialize() -> void:
	await process_frame      # the autoloads first: the steps use classes that need them
	var steps: Node = load("res://tests/story_opening_steps.gd").new()
	root.add_child(steps)
	steps.begin()
