class_name PlayerEars
extends AudioListener3D
## Where the local player hears the world from.
##
## Godot hears from the camera by default. With a third-person camera several
## metres behind you that makes someone talking right in front of your
## character sound far away, and a voice beside you sit oddly in the stereo
## field. Third-person games (Wwise/Unreal "listener on the character")
## instead take DIRECTION from the camera, so left on screen is left in your
## ears, and DISTANCE from the character. This sits on the character's head,
## turned the way the camera looks. When another camera takes over (cutscenes,
## photo mode) it steps aside and that camera hears again.

## How far from the camera towards your head the ears sit (1 = on the head).
const TOWARD_HEAD := 0.85
const HEAD_HEIGHT := 1.6

var camera: Camera3D
var body: Node3D


func _ready() -> void:
	top_level = true
	process_priority = 20   # after the camera has moved this frame


func _process(_delta: float) -> void:
	if not is_instance_valid(camera) or not is_instance_valid(body):
		return
	if get_viewport().get_camera_3d() != camera:
		if is_current():
			clear_current()
		return
	var head := body.global_position + Vector3.UP * HEAD_HEIGHT
	var cam := camera.global_transform
	global_transform = Transform3D(cam.basis.orthonormalized(), cam.origin.lerp(head, TOWARD_HEAD))
	if not is_current():
		make_current()
