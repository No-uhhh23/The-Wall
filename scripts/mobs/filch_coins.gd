extends MultiMeshInstance3D
## The coins a Filch loses as it runs: one draw for all of them. Walk over one and
## it is yours. They lie for COIN_LIFE seconds, also when the thief is gone.

const MOST := 24
const REACH := 1.7
const COIN_LIFE := 60.0

static var _coin: Mesh

var player: Node3D
var worth := 1
var picked := 0
var _lying: Array = []           # [Vector3, age]
var _idle := 0.0


func _ready() -> void:
	if _coin == null:
		var tm := TownMesh.new()
		tm.cyl(Vector3.ZERO, 0.03, 0.007, "gold", 12)
		var holder := Node3D.new()
		_coin = tm.commit(holder, "Coin", false).mesh
		holder.free()
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _coin
	mm.instance_count = MOST
	mm.visible_instance_count = 0
	multimesh = mm


func drop(at: Vector3) -> void:
	if _lying.is_empty():
		global_position = at
	elif _lying.size() >= MOST:
		_lying.pop_front()
	_lying.append([at, 0.0])
	_draw_them()


func _draw_them() -> void:
	multimesh.visible_instance_count = _lying.size()
	var box := AABB()
	for i in _lying.size():
		var p: Vector3 = _lying[i][0]
		var at := p - global_position
		multimesh.set_instance_transform(i, Transform3D(Basis.from_euler(Vector3(sin(p.x * 7.0) * 0.25, p.z, cos(p.z * 5.0) * 0.25)), at))
		box = box.expand(at)
	custom_aabb = box.grow(0.2)


func _process(delta: float) -> void:
	if _lying.is_empty():
		_idle += delta
		if _idle > 120.0:
			queue_free()
		return
	_idle = 0.0
	if not is_instance_valid(player):
		return
	var changed := false
	for i in range(_lying.size() - 1, -1, -1):
		var c: Array = _lying[i]
		c[1] += delta
		var near: bool = (c[0] as Vector3).distance_squared_to(player.global_position) < REACH * REACH and c[1] > 0.4
		if near:
			picked += 1
			PlayerData.add_gold(worth)
			UiSfx.play("coin", 1.0 + 0.04 * (picked % 6))
		if near or c[1] > COIN_LIFE:
			_lying.remove_at(i)
			changed = true
	if changed:
		_draw_them()
