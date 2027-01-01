extends Node3D
## The dark where a mount's feet press on the ground: a soft spot under each, gone as soon as the foot is lifted. The
## sun's own shadow lies to the side of a foot, and without this the animal looks as if it skimmed over the grass.

const SEEN := 45.0             # metres from the camera

static var _spot: GradientTexture2D

var _spots: Array[Decal] = []
var _rig: MountRig
var _ground: RefCounted
var _weight := 0.0
var _due := false              # a flag, not set_process: that would only count from the next picture


func _init() -> void:
	top_level = true
	process_priority = 60
	if not _spot:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
		g.colors = PackedColorArray([Color(0, 0, 0, 1), Color(0, 0, 0, 0.62), Color(0, 0, 0, 0)])
		_spot = GradientTexture2D.new()
		_spot.gradient = g
		_spot.width = 64
		_spot.height = 64
		_spot.fill = GradientTexture2D.FILL_RADIAL
		_spot.fill_from = Vector2(0.5, 0.5)
		_spot.fill_to = Vector2(0.5, 0.0)
	for i in 4:
		var d := Decal.new()
		d.texture_albedo = _spot
		d.size = Vector3(0.62, 0.30, 0.72)
		d.normal_fade = 0.3
		d.upper_fade = 1.2
		d.lower_fade = 0.3
		d.distance_fade_enabled = true
		d.distance_fade_begin = SEEN * 0.7
		d.distance_fade_length = SEEN * 0.3
		d.visible = false
		add_child(d)
		_spots.append(d)


## Once a picture, from MountGround. `weight` 0: in the air.
func press(rig: MountRig, ground: RefCounted, weight: float) -> void:
	_rig = rig
	_ground = ground
	_weight = weight
	_due = true


## After the legs have taken their step (process_priority), or the spots would run ahead of the feet.
func _process(_delta: float) -> void:
	if not _due or not is_instance_valid(_rig):
		return
	_due = false
	var soles := _rig.soles()
	var near: Array = _ground.spots()
	var ground: PackedVector3Array = near[0]
	var up: Vector3 = near[1]
	var size := _rig.size
	var weight := _weight
	for i in 4:
		var d := _spots[i]
		var dark := 0.0
		if i < soles.size() and weight > 0.0:
			var high := (soles[i] - ground[i]).dot(up)
			dark = (1.0 - smoothstep(0.02, 0.26, high / size)) * weight
			if dark > 0.02:
				var back := up.cross(Vector3.RIGHT if absf(up.x) < 0.7 else Vector3.BACK).normalized()
				d.global_transform = Transform3D(Basis(up.cross(back), up, back).scaled(Vector3.ONE * size), soles[i] - up * high)
				d.modulate.a = 0.88 * dark
		if d.visible != (dark > 0.02):
			d.visible = dark > 0.02
