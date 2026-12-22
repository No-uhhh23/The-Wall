class_name PlayersStand
extends Node3D
## The Players' Stand on the plaza, where the town's musicians play. Walk up
## and press E to choose the town's music (SongbookMenu). Essentials adds it.

const Stage := preload("res://scripts/outpost/town/players_stage.gd")
const Carving := preload("res://scripts/polish/carving.gd")
const TITLE := "The Players' Stand"
const R := Stage.R
const FLOOR := Stage.FLOOR

var menu: SongbookMenu


func _ready() -> void:
	name = "PlayersStand"
	var hosts := get_parent().get_node_or_null("OutpostHosts")
	var town: TownBuilder = hosts.town() if hosts else null
	if town == null:
		return
	global_position = Vector3(Stage.AT.x, town._gy(Stage.AT.x, Stage.AT.y), Stage.AT.y)
	rotation_degrees.y = Stage.YAW
	_build()
	hosts.add_interaction(func() -> Vector3: return to_global(Vector3(0, 0, R + 0.9)), 2.4,
		func() -> String: return "Choose the town's music", func() -> void: menu.open(true),
		func() -> bool: return is_instance_valid(menu) and menu.can_open(true))


## The stage itself is part of the town (PlayersStage): here, its name and its light.
func _build() -> void:
	Carving.place(Carving.cut(self, Stage.SIGN * Transform3D(Basis(), Vector3(0, 0, 0.042)), TITLE, Vector2(1.96, 0.27), "wood"), TITLE, global_position)
	var lamp := TownFx.light(self, Vector3(0, FLOOR + 1.9, 0.4), Color(1.0, 0.76, 0.46), 1.1, 7.0)
	lamp.name = "StandLamp"
