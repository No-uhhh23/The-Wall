class_name PeopleHud
extends Node
## What the people system puts on screen: news (who now likes or hates you,
## thefts, companions) and what people around you say. Notices shows both.


func notice(text: String, seconds := 4.5) -> void:
	Notices.tell(text, seconds)


## What somebody near you just said, as a caption at the foot of the screen
## (no words hang in the air). Out of earshot it is not shown.
const EARSHOT := 28.0
static var last_caption := ""       # tests: the last thing said, heard or not


static func bubble(node: Node3D, text: String, seconds := 3.2) -> void:
	if node == null or not is_instance_valid(node) or not node.is_inside_tree():
		return
	var who := String(node.get("display_name")) if node.get("display_name") != null else ""
	last_caption = "%s: %s" % [who, text]
	var cam := node.get_viewport().get_camera_3d()
	if cam and cam.global_position.distance_to(node.global_position) > EARSHOT:
		return
	preload("res://scripts/characters/vrm_face.gd").mime(node, PeopleVoice.spoken_text(text))      # a recording of it takes over in say_at
	Notices.shout(who, text, seconds)
