extends Node
## A coin in the Moonwell, once a day (the gifts: well_gifts.gd). Stand by the rim
## and press the talk key. Polish puts this into the outpost.
## Test: tests/well_wish_test.gd

const Gifts := preload("res://scripts/polish/well_gifts.gd")

var player: Node3D
var _hosts: OutpostHosts
var _well := Vector3.INF
var _busy := false


func _ready() -> void:
	_hosts = get_parent().get_node_or_null("OutpostHosts") as OutpostHosts
	if _hosts == null:
		return
	_hosts.add_interaction(_rim, 1.0, func() -> String: return "Toss a coin in", toss, _ready_to_wish, -1)


## At your side while you stand round the pool (not in it), else nowhere.
func _rim() -> Vector3:
	if _well == Vector3.INF:
		var town := _hosts.town()
		if town == null:
			return Vector3(0, -999, 0)
		_well = town.to_global(MoonwellWake.WELL)
	var d := Vector2(player.global_position.x - _well.x, player.global_position.z - _well.z).length() if is_instance_valid(player) else INF
	return player.global_position if d > 4.0 and d < 6.6 else Vector3(0, -999, 0)


func _ready_to_wish() -> bool:
	return not _busy and not _hosts.intro_active and Gifts.may_wish()


func toss() -> void:
	if not _ready_to_wish() or not PlayerData.spend_gold(Gifts.COST):
		return
	_busy = true
	var to := _well - player.global_position
	var yaw := player.rotation.y + wrapf(atan2(-to.x, -to.z) - player.rotation.y, -PI, PI)
	create_tween().tween_property(player, "rotation:y", yaw, 0.3).set_trans(Tween.TRANS_SINE)
	var cb := player.get_node_or_null("Combatant") as Combatant
	if cb:
		cb.gesture(PoseLibrary.pose("toss_low"), 0.5)
	await get_tree().create_timer(0.4, false).timeout
	if cb and is_instance_valid(cb):
		cb.gesture(PoseLibrary.pose("toss_high"), 0.45, 26.0)
	await get_tree().create_timer(0.1, false).timeout
	if not is_instance_valid(player):
		return
	var from := player.global_position + player.global_basis * Vector3(0.25, 1.35, -0.5)
	var land := _well + Vector3(randf_range(-0.8, 0.8), 0.2, randf_range(-0.8, 0.8))
	await _fly(from, land)
	var water: Node = preload("res://scripts/water/water_world.gd").current
	if is_instance_valid(water):
		water.shot(land + Vector3(0, 0.6, 0), land - Vector3(0, 0.6, 0), "coin")
	await get_tree().create_timer(0.9, false).timeout
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var told := Gifts.wish(rng)
	_busy = false
	_hosts.toast(told)


## One gold coin, turning over as it goes.
func _fly(from: Vector3, to: Vector3) -> void:
	var coin := MeshInstance3D.new()
	var m := CylinderMesh.new()
	m.top_radius = 0.021
	m.bottom_radius = 0.021
	m.height = 0.004
	m.radial_segments = 20
	m.rings = 0
	coin.mesh = m
	coin.material_override = preload("res://art/materials/gold_trim.tres")
	coin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(coin)
	coin.global_position = from
	var tw := create_tween()
	tw.tween_method(func(k: float) -> void:
		coin.global_position = from.lerp(to, k) + Vector3(0, 1.5 * 4.0 * k * (1.0 - k), 0)
		coin.rotation = Vector3(k * 23.0, k * 3.0, 0.4), 0.0, 1.0, 1.0)
	await tw.finished
	coin.queue_free()
