extends Node
## Hears Enter the way DialogueBox does (full_screen_test.gd).

signal enter


func _init() -> void:
	process_mode = PROCESS_MODE_ALWAYS


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode in [KEY_ENTER, KEY_F11]:
		enter.emit()
