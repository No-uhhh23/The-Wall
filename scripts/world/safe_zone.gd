class_name SafeZone
extends Area3D
## Marks everything inside as protected (no killing unless a duel is accepted).

signal player_entered
signal player_exited


func _ready() -> void:
	Adventurer.watch_for_people(self)
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _on_body_entered(body: Node3D) -> void:
	if body is Adventurer:
		body.set_safe_zone(true)
		if body.has_node("PlayerController"):
			player_entered.emit()


func _on_body_exited(body: Node3D) -> void:
	if body is Adventurer:
		body.set_safe_zone(false)
		if body.has_node("PlayerController"):
			player_exited.emit()
