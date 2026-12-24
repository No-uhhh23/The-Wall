class_name FungusLight
extends Node3D
## The gills of the Nightfold's giant fungi throw their light on the ground: a handful of lamps
## that hang under whichever fungi stand nearest the camera.

const LAMPS := 9
const REACH := 95.0          # farther fungi throw no light
const SQUARE := 64.0
const ENERGY := 26.0

var _near := {}              # square -> [[where the lamp hangs, how far it shines, colour]]
var _lamps: Array[OmniLight3D] = []
var _hung: Array = []        # what each lamp hangs under
var _wait := 0.0


func add(foot: Vector3, size: float, glow: Color) -> void:
	_near.get_or_add(Vector2i((Vector2(foot.x, foot.z) / SQUARE).floor()), []).append([foot + Vector3.UP * 3.6 * size, 6.0 + 8.5 * size, glow])


func _process(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0:
		_wait = 0.4
		_choose()
	for k in _lamps.size():        # they fade in and out, so none is seen to jump
		var lamp := _lamps[k]
		var mine: Array = _hung[k]
		var want := 0.0
		if not mine.is_empty():
			if lamp.position == mine[0]:
				want = 1.0
			elif lamp.light_energy < 0.1:
				lamp.position = mine[0]
				lamp.omni_range = mine[1]
				lamp.light_color = mine[2]
		lamp.light_energy = move_toward(lamp.light_energy, want * ENERGY, delta * ENERGY)
		lamp.visible = lamp.light_energy > 0.05


func _choose() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or _near.is_empty():
		return
	var eye := cam.global_position
	var from := Vector2i(((Vector2(eye.x, eye.z) - Vector2.ONE * REACH) / SQUARE).floor())
	var to := Vector2i(((Vector2(eye.x, eye.z) + Vector2.ONE * REACH) / SQUARE).floor())
	var found: Array = []
	for z in range(from.y, to.y + 1):
		for x in range(from.x, to.x + 1):
			for it: Array in _near.get(Vector2i(x, z), []):
				var d := eye.distance_to(it[0])
				if d < REACH:
					found.append([d, it])
	if found.is_empty() and _lamps.is_empty():
		return
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var wanted: Array = found.slice(0, LAMPS).map(func(f: Array) -> Array: return f[1])
	while _lamps.size() < LAMPS:
		var lamp := OmniLight3D.new()
		lamp.light_energy = 0.0
		lamp.light_specular = 0.1
		lamp.light_cull_mask = 0xFFFFF & ~GreatFungus.LAYER
		lamp.omni_attenuation = 1.2
		lamp.visible = false
		add_child(lamp)
		_lamps.append(lamp)
		_hung.append([])
	for k in LAMPS:                # those already lit stay where they are
		if wanted.has(_hung[k]):
			wanted.erase(_hung[k])
		else:
			_hung[k] = []
	for k in LAMPS:
		if _hung[k].is_empty() and not wanted.is_empty():
			_hung[k] = wanted.pop_front()
