class_name FailingLight
extends Node
## The Shrine's crystal while somebody looks at it (Maren's first talk): its light sinks and gutters "like a candle in a
## draught", then comes back as it was. Only this one stone and the lamp beside it; gone when the look is over.

const LOW := 0.30             # of the light it has
const CANDLE := 1.1           # what is left sits low in the stone
const SINK := 0.9             # seconds down, and up again

var _box: DialogueBox
var _own: Array = []           # [material, its glow]
var _was: Array = []           # [mesh, surface (-1: the whole mesh's override), the override it had]
var _lamp: OmniLight3D
var _lamp_was := 0.0
var _k := 0.0
var _t := 0.0
var _over := false


static func on(shard: Node3D, box: DialogueBox) -> FailingLight:
	var f := FailingLight.new()
	f._box = box
	shard.add_child(f)
	return f


func _ready() -> void:
	var shard := get_parent() as Node3D
	for m: MeshInstance3D in shard.find_children("*", "MeshInstance3D", true, false):
		for i in m.mesh.get_surface_count():
			var mat := m.get_active_material(i) as ShaderMaterial
			if mat == null or mat.get_shader_parameter("glow") == null:
				continue
			var mine := mat.duplicate() as ShaderMaterial      # the stone may share its look with others
			var box := m.get_aabb()
			var low := box.position + box.size * Vector3(0.5, 0.33, 0.5)
			mine.set_shader_parameter("candle_at", Vector4(low.x, low.y, low.z, box.size.y * 0.13))
			if m.material_override:      # this one outranks what a surface wears
				_was.append([m, -1, m.material_override])
				_own.append([mine, float(mat.get_shader_parameter("glow"))])
				m.material_override = mine
				break
			_was.append([m, i, m.get_surface_override_material(i)])
			_own.append([mine, float(mat.get_shader_parameter("glow"))])
			m.set_surface_override_material(i, mine)
	for l: OmniLight3D in shard.get_parent().find_children("*", "OmniLight3D", true, false):
		if l.global_position.distance_to(shard.global_position) < 1.5:
			_lamp = l
			_lamp_was = l.light_energy


func let_go() -> void:
	_over = true


func _process(delta: float) -> void:
	var seen: bool = not _over and is_instance_valid(_box) and _box.shows(get_parent())
	_k = move_toward(_k, 1.0 if seen else 0.0, delta / SINK)
	if _over and _k <= 0.0:
		queue_free()
		return
	_t += delta
	# a slow breath, and now and then a gutter
	var breath := 0.5 + 0.5 * sin(_t * 2.1 + sin(_t * 1.3))
	var gutter := pow(maxf(sin(_t * 5.3) * sin(_t * 3.1 + 1.0), 0.0), 3.0)
	var light := lerpf(1.0, LOW * (0.75 + 0.9 * breath) * (1.0 - 0.75 * gutter), smoothstep(0.0, 1.0, _k))
	for o: Array in _own:
		(o[0] as ShaderMaterial).set_shader_parameter("glow", float(o[1]) * light)
		(o[0] as ShaderMaterial).set_shader_parameter("candle", CANDLE * _k * (0.55 + 0.45 * breath) * (1.0 - 0.7 * gutter))
	if is_instance_valid(_lamp):
		_lamp.light_energy = _lamp_was * light


func _exit_tree() -> void:
	for w: Array in _was:
		if not is_instance_valid(w[0]):
			continue
		if w[1] < 0:
			(w[0] as MeshInstance3D).material_override = w[2]
		else:
			(w[0] as MeshInstance3D).set_surface_override_material(w[1], w[2])
	if is_instance_valid(_lamp):
		_lamp.light_energy = _lamp_was
