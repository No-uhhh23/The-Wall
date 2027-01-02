extends RefCounted
## What a Mob wants for a rig, for a boss whose body stands on its own (mother_body.gd): nothing but a place for shots to leave from.

func build(rig: MobRig) -> void:
	rig._piv(rig, "root", Vector3.ZERO)
	rig.mouth = Marker3D.new()
	rig.mouth.position = Vector3(0, 30.0, -6.0)
	rig.add_child(rig.mouth)
	rig._flash_mats = []


func pose(_delta: float) -> void:
	pass
