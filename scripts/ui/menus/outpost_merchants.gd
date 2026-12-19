class_name OutpostMerchants
extends Node
## Puts the outpost's merchants (ShopCatalog.SHOPS) behind their counters and
## lets the player trade with them: walk up, press E, the ShopMenu opens.
##
## GameMenu adds one of these to the outpost scene. It uses the intro's
## OutpostHosts for the "E  Trade with ..." prompt (add_interaction), so all
## outpost interactions share one prompt and one key; while the intro runs
## (hosts.intro_active) trading waits.
##
## Merchants are full Adventurer bodies, so they only exist while the player
## is near (SPAWN_RANGE); the counter itself works from any distance under
## TRADE_RANGE.

const ADVENTURER := preload("res://scenes/characters/adventurer.tscn")
const SPAWN_RANGE := 45.0
const DESPAWN_RANGE := 58.0
const TRADE_RANGE := 3.2
const CLASSES := ["metal", "life", "water", "dragon", "shadow"]

## [{shop, pos: Vector3, yaw: float, body: Adventurer or null}]
var stands: Array = []
var shop_menu: ShopMenu
var hosts: Node

var _main: Node
var _player: Node3D
var _t := 0.0


func _ready() -> void:
	_main = get_parent()
	shop_menu = ShopMenu.new()
	shop_menu.name = "ShopMenu"
	add_child(shop_menu)
	_setup.call_deferred()


func _setup() -> void:
	# The town builds in its own _ready; wait a frame so the markers exist.
	await get_tree().process_frame
	_player = _main.get_node_or_null("Player") as Node3D
	_find_stands()
	for i in 120:
		hosts = _main.get_node_or_null("OutpostHosts")
		if hosts and hosts.has_method("add_interaction"):
			break
		await get_tree().process_frame
	if hosts and hosts.has_method("add_interaction"):
		for st in stands:
			_register(st)


func _find_stands() -> void:
	var spots := {}
	for n in get_tree().get_nodes_in_group("npc_spots"):
		spots[String(n.name)] = n
	var signs := {}
	var town := _find_town()
	if town:
		for l in town.find_children("*", "Label3D", false, false):
			signs[(l as Label3D).text] = l
	for shop in ShopCatalog.SHOPS:
		if shop.has("building"):
			var key := "%s_%s" % [shop.building, shop.get("marker", "Shopkeeper")]
			if not spots.has(key):
				continue
			var m: Node3D = spots[key]
			var yaw := _yaw_to_door(shop.building, m.global_position)
			stands.append({"shop": shop, "pos": m.global_position, "yaw": yaw, "body": null})
		elif shop.has("stall") and signs.has(shop.stall):
			var l: Label3D = signs[shop.stall]
			# The sign hangs over the counter's front, facing the street; the
			# keeper stands behind the counter, facing the same way.
			var toward_street := l.global_basis.z
			toward_street.y = 0.0
			toward_street = toward_street.normalized()
			var p := l.global_position - toward_street * 1.4
			p.y = _ground(town, p)
			stands.append({"shop": shop, "pos": p, "yaw": atan2(-toward_street.x, -toward_street.z), "body": null})


func _find_town() -> Node:
	for n in _main.find_children("*", "", true, false):
		if n.get_script() and n.get_script().get_global_name() == &"TownBuilder":
			return n
	return null


func _ground(town: Node, p: Vector3) -> float:
	if town and town.has_method("_gy"):
		return town.call("_gy", p.x, p.z)
	return 0.0


## Shopkeepers inside face the shop door.
func _yaw_to_door(building: String, at: Vector3) -> float:
	var door := _main.find_child("%s_Door" % building, true, false) as Node3D
	if door == null:
		return 0.0
	var to := door.global_position - at
	return atan2(-to.x, -to.z)


func _register(st: Dictionary) -> void:
	var shop: Dictionary = st.shop
	hosts.call("add_interaction",
		func() -> Vector3: return st.pos,
		TRADE_RANGE,
		func() -> String: return "Trade with %s%s" % [shop.keeper, ", upgrade weapons" if shop.get("forge", false) else ""],
		func() -> void: await open_shop(shop, st),
		func() -> bool: return not hosts.get("intro_active") and not shop_menu.is_open)


func open_shop(shop: Dictionary, st: Dictionary = {}) -> void:
	var body = st.get("body")
	if body and is_instance_valid(body) and _player:
		_face(body, _player.global_position)
	await shop_menu.trade(shop)
	if body and is_instance_valid(body):
		body.rotation.y = st.yaw


func _face(body: Node3D, p: Vector3) -> void:
	var to := p - body.global_position
	body.rotation.y = atan2(-to.x, -to.z)


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.5
	if _player == null or not is_instance_valid(_player):
		_player = _main.get_node_or_null("Player") as Node3D
		if _player == null:
			return
	for st in stands:
		var d: float = _player.global_position.distance_to(st.pos)
		var body = st.body
		if body == null and d < SPAWN_RANGE:
			st.body = _spawn(st)
		elif body != null and d > DESPAWN_RANGE:
			if is_instance_valid(body):
				body.queue_free()
			st.body = null
		elif body != null and is_instance_valid(body) and (body as Node3D).global_position.distance_to(st.pos) > 1.5:
			# Shoved off their spot (a duel knockback, a crowd): step back.
			(body as Node3D).global_position = st.pos + Vector3(0, 0.15, 0)


func _spawn(st: Dictionary) -> Node3D:
	var shop: Dictionary = st.shop
	var a = ADVENTURER.instantiate()
	a.name = "Merchant_%s" % shop.id
	a.display_name = shop.keeper
	a.class_id = CLASSES[absi(String(shop.id).hash()) % CLASSES.size()]
	a.sex = "female" if absi(String(shop.keeper).hash()) % 2 == 0 else "male"
	a.add_to_group("merchants")
	_main.add_child(a)
	a.global_position = st.pos + Vector3(0, 0.15, 0)
	a.rotation.y = st.yaw
	return a
