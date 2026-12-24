class_name ShaftEntrance
extends Area3D
## Trigger inside a shaft through the Wall. When the player walks into it,
## main.gd sends them to `spawn` in the land beyond (see BeyondTravel).

signal player_reached(shaft: ShaftEntrance)
signal player_left(shaft: ShaftEntrance)

@export var shaft_name: String = "First Shaft"
## Key into BeyondTravel.SPAWNS.
@export var spawn: StringName = &""
## Human name of where it leads, for signs and messages.
@export var destination_title: String = ""


func _ready() -> void:
	Adventurer.watch_for_people(self)
	body_entered.connect(func(b: Node3D) -> void:
		if b is Adventurer and b.has_node("PlayerController"):
			player_reached.emit(self))
	body_exited.connect(func(b: Node3D) -> void:
		if b is Adventurer and b.has_node("PlayerController"):
			player_left.emit(self))
