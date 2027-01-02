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
## Whoever has nothing to sell (ShopCatalog.FOLK) stands there the same way and talks.
##
## Merchants are full Adventurer bodies, so they only exist while the player
## is near (SPAWN_RANGE); the counter itself works from any distance under
## TRADE_RANGE.

const ADVENTURER := preload("res://scenes/characters/adventurer.tscn")
const Carving := preload("res://scripts/polish/carving.gd")
const Foley := preload("res://scripts/polish/foley.gd")
const TogetherScript := preload("res://scripts/net/together.gd")
const SPAWN_RANGE := 45.0
const DESPAWN_RANGE := 58.0
const TRADE_RANGE := 3.2
## The same for those beside the counter, so that they never come before whoever is behind it.
const STAFF_RANGE := 2.0
## How far behind their stall's mark (1.2 m out from its middle) a keeper stands.
const STALL_STEP := 1.12
## Counters close for the night, but a bell on them wakes the keeper: nobody
## coming home late with a full pack is turned away.
const CLOSES := 22.0
const OPENS := 6.0
## Up at all hours: the tavern, and the two the main story calls on.
const NIGHT_OWLS := ["tavern", "cartographer", "relic_vault"]
const WOKEN := [
	"...Hm? Yes. Yes, I'm up. What is it?",
	"One of these nights I'll take that bell down.",
	"You're alive, then. Good. Make it quick.",
	"I was having the dream with the door again. Thank you for ringing.",
	"Do you know what hour it is? No. Nobody does. What do you need?",
	"If you bled on the step, you're washing it.",
	"Coming, coming. Let me find my other boot.",
]
const CLASSES := ["metal", "life", "water", "dragon", "shadow"]

## [{shop, pos: Vector3, yaw: float, body: Adventurer or null}]
var stands: Array = []
var shop_menu: ShopMenu
var hosts: Node

var _main: Node
var _player: Node3D
var _t := 0.0
var _making := false      # somebody is being built out of sight; one at a time


func _ready() -> void:
	_main = get_parent()
	shop_menu = ShopMenu.new()
	shop_menu.name = "ShopMenu"
	add_child(shop_menu)
	_setup.call_deferred()


func _setup() -> void:
	# The town builds in its own _ready; wait a frame so the markers exist.
	await get_tree().process_frame
	await get_tree().physics_frame      # its walls and tables are solid from here on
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
		for n in get_tree().get_nodes_in_group(Carving.GROUP):
			signs[String(n.get_meta("place"))] = n
	for shop in ShopCatalog.everybody():
		if ShopCatalog.away(shop):
			continue
		if shop.get("staff", false):
			var home := _find_building(town, shop.building)
			if home.is_empty():
				continue
			var spot: Vector3 = (home.node as Node3D).global_transform * (shop.at as Vector3) if shop.has("at") else _free_spot(home)
			if spot == Vector3.INF:
				push_warning("no room for %s in %s" % [shop.keeper, shop.building])
				continue
			stands.append({"shop": shop, "pos": spot, "yaw": _yaw_to_door(shop.building, spot), "body": null})
		elif shop.has("building"):
			var key := "%s_%s" % [shop.building, shop.get("marker", "Shopkeeper")]
			if not spots.has(key):
				continue
			var m: Node3D = spots[key]
			var yaw := _yaw_to_door(shop.building, m.global_position)
			stands.append({"shop": shop, "pos": m.global_position, "yaw": yaw, "body": null})
		elif shop.has("stall") and signs.has(shop.stall):
			var l: Node3D = signs[shop.stall]
			# The sign hangs over the counter's front, facing the street; the
			# keeper stands behind the counter, facing the same way.
			var toward_street: Vector3 = l.get_meta("facing")
			toward_street.y = 0.0
			toward_street = toward_street.normalized()
			var p: Vector3 = (l.get_meta("anchor") as Vector3) - toward_street * STALL_STEP
			p.y = _ground(town, p)
			stands.append({"shop": shop, "pos": p, "yaw": atan2(-toward_street.x, -toward_street.z), "body": null})


func _find_building(town: Node, named: String) -> Dictionary:
	return town.call("building_named", named) if town else {}


## Somewhere on the ground floor for one more to stand: nothing solid there, out of the way between the door and
## the counter, not on top of anybody, and in sight of whoever comes in.
func _free_spot(home: Dictionary) -> Vector3:
	var node: Node3D = home.node
	var marks: Dictionary = node.get_meta("town_markers", {})
	var door: Vector3 = home.door
	var taken: Array = stands.map(func(st: Dictionary) -> Vector3: return st.pos)
	var counter := door
	for m: String in marks:
		if m.ends_with("Shopkeeper") or m.ends_with("Appraiser"):
			counter = marks[m]
		elif m.begins_with("Tour"):      # Odric and a newcomer stop here
			taken.append(marks[m])
	taken.append(counter)
	var inward := counter - door
	inward.y = 0.0
	inward = inward.normalized()
	var side := inward.cross(Vector3.UP)
	var customer := counter - inward * 1.6
	var body := CapsuleShape3D.new()
	body.radius = 0.42
	body.height = 1.5
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = body
	q.collision_mask = 1
	var space := node.get_world_3d().direct_space_state
	var best := Vector3.INF
	var most := -INF
	for a in range(3, 26):
		for b in range(-16, 17):
			var p := door + inward * (a * 0.4) + side * (b * 0.4)
			if absf(b * 0.4) < 1.1:
				continue      # the way in
			var down := PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.6, 0), p - Vector3(0, 0.6, 0), 1)
			var floor_ := space.intersect_ray(down)
			if floor_.is_empty() or absf(floor_.position.y - counter.y) > 0.25:
				continue
			p.y = floor_.position.y
			q.transform = Transform3D(Basis(), p + Vector3(0, 0.95, 0))
			if not space.intersect_shape(q, 1).is_empty() or not _indoors(space, p, door, counter):
				continue
			var near := INF
			for t: Vector3 in taken:
				near = minf(near, t.distance_to(p))
			if near < 1.7 or p.distance_to(customer) < 2.2:      # (E is for the counter there)
				continue
			# best a step to the side of the counter's front, with nothing hiding them from who comes in
			var worth := minf(near, 2.4) - 0.5 * p.distance_to(counter - inward * 1.2)
			if not space.intersect_ray(PhysicsRayQueryParameters3D.create(door + inward * 1.2 + Vector3(0, 1.5, 0), p + Vector3(0, 1.0, 0), 1)).is_empty():
				worth -= 3.0
			if worth > most:
				most = worth
				best = p
	return best


## Seen from inside the door or from the counter, over the furniture: not in the street, nor the next room.
func _indoors(space: PhysicsDirectSpaceState3D, p: Vector3, door: Vector3, counter: Vector3) -> bool:
	var into := (counter - door).normalized()
	for from: Vector3 in [door + into * 1.2, counter]:
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(from + Vector3(0, 1.75, 0), p + Vector3(0, 1.75, 0), 1)).is_empty():
			return true
	return false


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
	var reach := STAFF_RANGE if shop.get("staff", false) else TRADE_RANGE
	if shop.has("lines"):
		hosts.call("add_interaction", func() -> Vector3: return st.pos, reach, func() -> String: return "Talk to %s" % shop.keeper,
			func() -> void: await talk(st),
			func() -> bool: return not hosts.get("intro_active") and is_instance_valid(st.body))
		return
	hosts.call("add_interaction",
		func() -> Vector3: return st.pos,
		reach,
		func() -> String:
			if stands_aside(st):
				return "Look at %s's shelf" % get_node("/root/Together").friend_name()
			if asleep(st):
				return "Ring for %s" % shop.keeper
			return "Trade with %s%s" % [shop.keeper, ", upgrade weapons" if shop.get("forge", false) else ""],
		func() -> void: await open_shop(shop, st),
		func() -> bool: return not hosts.get("intro_active") and not shop_menu.is_open)


func open_shop(shop: Dictionary, st: Dictionary = {}) -> void:
	if asleep(st):
		await _wake(st)
	if not st.is_empty() and stands_aside(st) and not await get_node("/root/Together").shelf.visit():
		return      # what the real Lily sells was all you came for
	var body = st.get("body")
	if body and is_instance_valid(body) and _player:
		TurnTo.face_point(body, _player.global_position)
	await shop_menu.trade(shop)
	if body and is_instance_valid(body):
		TurnTo.back(body, st.yaw)


## Somebody who only talks: the next of their talks each time, round and round.
func talk(st: Dictionary) -> void:
	var talks: Array = st.shop.lines
	var n: int = st.get("talked", 0)
	st.talked = n + 1
	if _player:
		TurnTo.face_point(st.body, _player.global_position)
	await hosts.dialogue.say((talks[n % talks.size()] as Array).map(func(l: String) -> Array: return [st.shop.keeper, l]))
	if is_instance_valid(st.body):
		TurnTo.back(st.body, st.yaw)


static func after_hours(shop: Dictionary) -> bool:
	var h := WorldTime.hour()
	return (h >= CLOSES or h < OPENS) and not shop.id in NIGHT_OWLS


## The other player is Lily (Together): she is out there herself, so nobody plays her behind the counter. It serves
## you all the same, at any hour.
static func stands_aside(st: Dictionary) -> bool:
	return TogetherScript.lily_is_here and st.shop.get("class", "") == "apothecary" and st.shop.keeper == "Lily"


## Closed, and nobody behind the counter.
func asleep(st: Dictionary) -> bool:
	return not st.is_empty() and not stands_aside(st) and after_hours(st.shop) and not is_instance_valid(st.body)


func _wake(st: Dictionary) -> void:
	var bell := AudioStreamPlayer.new()
	bell.bus = Foley.bus()
	bell.stream = Foley.stream("bell")
	bell.pitch_scale = 4.5
	bell.volume_db = -14.0
	bell.finished.connect(bell.queue_free)
	add_child(bell)
	bell.play()
	await hosts.fade_to(1.0, 0.35)
	st.awake = true
	if not is_instance_valid(st.body):
		st.body = _spawn(st)
	_show_sign(st, false)
	if _player:
		_face(st.body, _player.global_position)
	await get_tree().create_timer(0.5).timeout
	await hosts.fade_to(0.0, 0.35)
	if int(st.get("woken", -1)) != WorldTime.day():
		st.woken = WorldTime.day()
		await hosts.dialogue.say([[String(st.shop.keeper), (st.shop.get("woken", WOKEN) as Array).pick_random()]])


## Nobody blinks in or out of sight while you look at them.
func _unseen(st: Dictionary) -> bool:
	var cam := get_viewport().get_camera_3d()
	if cam == null or cam.global_position.distance_to(st.pos) > 32.0:
		return true
	return not cam.is_position_in_frustum(st.pos + Vector3(0, 1.0, 0)) and not cam.is_position_in_frustum(st.pos + Vector3(0, 1.8, 0))


## The closed board and its bell, on the front of the counter.
func _show_sign(st: Dictionary, on: bool) -> void:
	if st.shop.has("lines") or st.shop.get("staff", false):      # no counter of their own
		return
	var board: Node3D = st.get("sign")
	if board == null and on:
		board = _make_sign(st)
		st.sign = board
	if board:
		board.visible = on


func _make_sign(st: Dictionary) -> Node3D:
	var fwd := Vector3(-sin(st.yaw), 0, -cos(st.yaw))
	var root := Node3D.new()
	root.name = "ClosedSign"
	_main.add_child(root)
	# On the front of the counter, where goods on top can't hide it.
	var at: Vector3 = st.pos + fwd * 1.4 + Vector3(0, 0.8, 0)
	var space := _player.get_world_3d().direct_space_state
	for high: float in [0.8, 0.7, 0.9, 0.6]:
		var from: Vector3 = st.pos + fwd * 2.6 + Vector3(0, high, 0)
		var q := PhysicsRayQueryParameters3D.create(from, st.pos + Vector3(0, high, 0), 1)
		var hit := space.intersect_ray(q)
		if hit and (hit.normal as Vector3).dot(fwd) > 0.7:
			at = hit.position + fwd * 0.03
			break
	if st.shop.has("stall"):      # hung from the edge of the counter, over its cloth
		at = st.pos + fwd * (STALL_STEP + 0.34) + Vector3(0, 0.86, 0)
	root.global_position = at
	root.rotation.y = float(st.yaw) + PI      # (a yaw is for people, who face -Z)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.24, 0.15, 0.09)
	wood.roughness = 0.9
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color(0.85, 0.6, 0.25)
	brass.metallic = 0.7
	brass.roughness = 0.35
	Carving.board(root, Transform3D(Basis(), Vector3.ZERO), Vector3(0.62, 0.3, 0.03), "Closed\nring the bell", false, "wood", "sign_slab_dark", 24.0)
	if st.shop.has("stall"):
		var cord := CylinderMesh.new()
		cord.top_radius = 0.007
		cord.bottom_radius = 0.007
		cord.height = 0.12
		cord.radial_segments = 5
		for x: float in [-0.24, 0.24]:
			_bit(root, cord, wood, Vector3(x, 0.19, -0.03))
	var dome := SphereMesh.new()
	dome.radius = 0.05
	dome.height = 0.05
	dome.is_hemisphere = true
	_bit(root, dome, brass, Vector3(0.36, 0.02, 0.06))
	var foot := CylinderMesh.new()
	foot.top_radius = 0.055
	foot.bottom_radius = 0.06
	foot.height = 0.02
	_bit(root, foot, wood, Vector3(0.36, 0.01, 0.06))
	var knob := SphereMesh.new()
	knob.radius = 0.01
	knob.height = 0.02
	_bit(root, knob, brass, Vector3(0.36, 0.075, 0.06))
	return root


func _bit(to: Node3D, mesh: Mesh, mat: Material, at: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	to.add_child(mi)
	return mi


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
	var next := {}      # the nearest one who should be there and isn't
	for st in stands:
		if RingDuel.holds(st.body):      # fighting you in the Duel Ring, or on the way back
			continue
		var d: float = _player.global_position.distance_to(st.pos)
		if not is_instance_valid(st.body):
			st.body = null
		if stands_aside(st):
			if st.body != null and not shop_menu.is_open:
				st.body.queue_free()
				st.body = null
			_show_sign(st, false)
			continue
		var body = st.body
		var late := after_hours(st.shop)
		if st.get("awake", false) and (not late or d > 12.0):
			st.awake = false
		var up: bool = not late or st.get("awake", false)
		if not up:
			if body != null and not shop_menu.is_open and (d > DESPAWN_RANGE or d > 5.0 and _unseen(st)):
				body.queue_free()
				st.body = null
				body = null
			_show_sign(st, body == null and d < SPAWN_RANGE)
			if body == null:
				continue
		elif body == null and st.get("sign") and st.sign.visible:
			if d < SPAWN_RANGE and not _unseen(st):
				continue   # opening up once you look away
			_show_sign(st, false)
		if body == null and d < SPAWN_RANGE:
			if _behind_curtain():
				st.body = _spawn(st)
			elif next.is_empty() or d < _player.global_position.distance_to(next.pos):
				next = st
		elif body != null and d > DESPAWN_RANGE:
			if is_instance_valid(body):
				body.queue_free()
			st.body = null
		elif body != null and is_instance_valid(body) and (body as Node3D).global_position.distance_to(st.pos) > 1.5:
			# Shoved off their spot (a duel knockback, a crowd): step back.
			(body as Node3D).global_position = st.pos + Vector3(0, 0.15, 0)
	if not next.is_empty() and not _making:
		_put_up(next)


func _behind_curtain() -> bool:
	var loading := get_node_or_null(^"/root/Loading")
	return loading != null and loading.busy


## Somebody the player walks up to: built out of sight, one piece a frame. All at
## once held the picture for 60 to 430 ms, at nearly every shop (tests/merchant_cost.gd).
func _put_up(st: Dictionary) -> void:
	_making = true
	var a := _person(st)
	a.built_in_steps = true
	a.visible = false
	a.process_mode = Node.PROCESS_MODE_DISABLED
	a.position = Vector3(0, -2000, 0)
	_main.add_child(a)
	a.remove_from_group("merchants")      # nobody looks for them yet
	await get_tree().process_frame
	if is_instance_valid(a) and a.is_inside_tree():
		await a.look.build_in_steps()
	if is_instance_valid(a) and a.is_inside_tree():
		_dress(a, st.shop)
		for i in 6:      # one piece each frame
			if is_inside_tree():
				await get_tree().process_frame
	_making = false
	_t = 0.0      # the next one right away
	if not is_instance_valid(a) or not a.is_inside_tree():
		return
	# Gone again meanwhile, or the bell was rung and they came at once?
	if is_instance_valid(st.body) or stands_aside(st) or _player == null or not is_instance_valid(_player) or _player.global_position.distance_to(st.pos) > DESPAWN_RANGE:
		a.queue_free()
		return
	a.add_to_group("merchants")
	_place(a, st)
	a.process_mode = Node.PROCESS_MODE_INHERIT
	a.visible = true
	st.body = a


## All at once: behind the loading screen, or while the picture is dark.
func _spawn(st: Dictionary) -> Node3D:
	var a := _person(st)
	_main.add_child(a)
	_place(a, st)
	_dress(a, st.shop)
	return a


func _person(st: Dictionary) -> Adventurer:
	var shop: Dictionary = st.shop
	var a: Adventurer = ADVENTURER.instantiate()
	a.name = "Merchant_%s" % shop.id
	a.display_name = shop.keeper
	a.class_id = shop.get("class", CLASSES[absi(String(shop.id).hash()) % CLASSES.size()])
	a.sex = ShopCatalog.keeper_sex(shop.keeper)
	if shop.has("features"):
		a.set_meta("features", shop.features)
	a.add_to_group("merchants")
	return a


func _place(a: Adventurer, st: Dictionary) -> void:
	a.global_position = st.pos + Vector3(0, 0.15, 0)
	a.rotation.y = st.yaw
	a.reset_physics_interpolation()


func _dress(a: Adventurer, shop: Dictionary) -> void:
	if shop.has("wear"):
		preload("res://scripts/characters/wardrobe.gd").dress(a, shop.wear)
	else:
		preload("res://scripts/characters/wardrobe.gd").keeper(a, String(shop.id))
