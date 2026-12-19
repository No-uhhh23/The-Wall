class_name PeopleSkeleton
extends Skeleton3D
## Bends a person's skin, clothes and armour after their pivots, once
## everything that poses them (CharacterLook, Combatant, PoseDriver,
## Equipment) has had its turn this frame. Bodies posed only every few frames
## are copied only then.

var look: CharacterLook
var follow: Array[Node3D] = []


func _ready() -> void:
	process_priority = 70


func _process(_delta: float) -> void:
	if look == null or look.anim_frame or not look.animate:
		copy()


func copy() -> void:
	for i in follow.size():
		set_bone_pose(i, follow[i].transform)
