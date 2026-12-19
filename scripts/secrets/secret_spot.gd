class_name SecretSpot
extends Node3D
## Something you can use with E (or the gamepad's Y) at a hidden place.
## The Secrets autoload shows the prompt of the nearest spot in range and
## calls `action` when you press interact. `text` returns the prompt ("" hides it).

var radius := 2.4
var text: Callable
var action: Callable


func _ready() -> void:
	add_to_group("secret_spots")


func prompt() -> String:
	return String(text.call()) if text.is_valid() else ""


func use() -> void:
	if action.is_valid():
		action.call()
