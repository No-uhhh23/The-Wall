extends Node
## Whose house is this? Every building with rooms upstairs has somebody in it,
## and they mind who walks about in them (who they are and what they say:
## householders_lines.gd).
##
##   By day       a greeting at the door; upstairs they ask you down, ask again,
##                and then show you out.
##   At night     (22 to 6) they are in bed. The first floorboard wakes them and
##                there is less patience. Afterwards the door stays bolted to
##                you until morning.
##   Shops, inn   downstairs is everybody's (the night bell still works), private
##                rooms are not, and you are only taken back down.
## Nobody draws a weapon and nobody is hurt: this is the outpost.
##
## One body at a time, made piece by piece when you come near a house, gone when
## you have left it. Added by Polish. The houses are the town's own nodes, their
## floors and stairs in the meta "house" (TownBuilding._house_facts).

const Lines := preload("res://scripts/outpost/householders_lines.gd")
const NightWatch := preload("res://scripts/polish/night_watch.gd")
const Wardrobe := preload("res://scripts/characters/wardrobe.gd")
const NIGHT_FROM := 22.0
const NIGHT_UNTIL := 6.0
const COMES := 13.0          # metres from the door at which somebody is made
const GOES := 24.0
const CELL := 0.25
## home: all of it is theirs. post: only upstairs, and they are always up there.
## shop: the keeper is OutpostMerchants' and stays at the counter.
## open: floors anybody may see by day. always: floors that are never private.
## rooms: only the rooms in the house's list are private, day and night.
const RULES := {
	"Windmill": {"open": [1]}, "WardenLodge": {"kind": "post"},
	"Bakery": {"kind": "shop"}, "Runesmith": {"kind": "shop"},
	"Scribe": {"kind": "shop", "open": [1]}, "WallstoneArmory": {"kind": "shop", "open": [1]},
	"CartographerTower": {"kind": "shop", "always": [1, 3]},
	"LedgeTavern": {"kind": "shop", "rooms": true}, "LastHearthInn": {"kind": "shop", "rooms": true},
}
## Seconds until each line, and until the door: by day, at night in their room, at night downstairs.
const PATIENCE := {"day": [0.7, 11.0, 20.0], "night": [0.6, 5.5, 13.0], "below": [3.2, 12.0, 20.0]}
const UP_LATE := ["Cottage07", "NorthHouse1"]      # never in bed before dawn

var player: Adventurer
var hosts: OutpostHosts
var merchants: Node
var houses: Array = []            # {name, node, facts, rule, says}
var here := {}                    # the house the player is in or near
var owner_: Adventurer            # its householder, when there is one
var shown_out := 0                # how often, for tests
var last_said := ""
var _made_for := ""
var _making := false
var _in_bed := false
var _t := 0.0
var _angry := 0.0
var _step := 0                    # lines said in this quarrel
var _busy := false                # being shown the door
var _greeted := {}                # house -> day
var _warned := {}                 # house -> the day or night they last had to ask
var _barred := {}                 # house -> WorldTime.minutes until which its door is bolted
var _talked := {}
var _ear: Voice                   # speaks for a keeper who has no body just now
var _way := PackedVector3Array()
var _after: Callable
var _stuck := 0.0
var _blanket: MeshInstance3D
var _lamp: OmniLight3D            # carried by whoever was got out of bed
var _maps := {}                   # house/floor -> AStarGrid2D


## A mouth without a body.
class Voice extends Node3D:
	var display_name := ""


func _ready() -> void:
	_ear = Voice.new()
	_ear.name = "Voice"
	add_child(_ear)


func _exit_tree() -> void:
	if is_instance_valid(owner_):
		owner_.queue_free()


# ------------------------------------------------------------------ the houses

func _find_houses() -> void:
	var town := hosts.town()
	if town == null:
		return
	for b: Dictionary in town.buildings:
		var n: Node3D = b.node
		if Lines.HOUSES.has(String(n.name)) and n.has_meta("house"):
			houses.append({"name": String(n.name), "node": n, "facts": n.get_meta("house"), "rule": RULES.get(String(n.name), {}), "says": Lines.HOUSES[String(n.name)]})


func _kind(h: Dictionary) -> String:
	return h.rule.get("kind", "home")


static func night() -> bool:
	var h := WorldTime.hour()
	return h >= NIGHT_FROM or h < NIGHT_UNTIL


## Counts days and nights: a night belongs to the evening it began on.
static func _part() -> int:
	return int(floorf((WorldTime.minutes / 60.0 - NIGHT_UNTIL) / 24.0)) * 2 + int(night())


## Which floor a point is on, or -1 outside.
func floor_at(h: Dictionary, p: Vector3) -> int:
	var q: Vector3 = (h.node as Node3D).to_local(p)
	var fx: Dictionary = h.facts
	if q.y < -0.6 or q.y > fx.top:
		return -1
	var f := 0
	for k in (fx.floors as Array).size():
		if q.y > float(fx.floors[k]) - 0.45:
			f = k
	var half: Vector2 = fx.half[f]
	if fx.round:
		return f if Vector2(q.x, q.z).length() < half.x else -1
	return f if absf(q.x) < half.x and absf(q.z) < half.y else -1


## Is this point somewhere a guest shouldn't be, at this hour?
func private_at(h: Dictionary, p: Vector3) -> bool:
	var f := floor_at(h, p)
	if f < 0:
		return false
	var q: Vector3 = (h.node as Node3D).to_local(p)
	if h.rule.get("rooms", false):
		return (h.facts.rooms as Array).any(func(r: Array) -> bool: return r[0] == f and (r[1] as Rect2).has_point(Vector2(q.x, q.z)))
	if f in h.rule.get("always", []):
		return false
	if f == 0:
		return night() and _kind(h) == "home"
	return night() or not f in h.rule.get("open", [])


# ------------------------------------------------------------------ every moment

func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	var by := 0.2 - _t
	_t = 0.2
	if not is_instance_valid(hosts):
		hosts = get_parent().get_node_or_null("OutpostHosts") as OutpostHosts
		return
	if houses.is_empty():
		_find_houses()
		if not houses.is_empty():
			merchants = get_parent().get_node_or_null("OutpostMerchants")
			hosts.add_interaction(func() -> Vector3: return owner_.global_position if is_instance_valid(owner_) and owner_.visible else Vector3(0, -999, 0), 2.4,
				func() -> String: return "Talk to %s" % owner_.display_name,
				_talk, func() -> bool: return is_instance_valid(owner_) and not _in_bed and _step == 0 and not _busy and not hosts.intro_active)
		return
	if not is_instance_valid(player) or hosts.intro_active or Combat.accord_failing or _busy:
		return
	_unbar()
	_nearest()
	if here.is_empty():
		return
	_keep_company()
	if not (hosts.dialogue.is_open or (is_instance_valid(merchants) and merchants.shop_menu.is_open)):
		_mind(by)


func _nearest() -> void:
	var best := {}
	var d := COMES
	for h: Dictionary in houses:
		var far := player.global_position.distance_to((h.node as Node3D).global_position + Vector3(0, 3.0, 0))
		if floor_at(h, player.global_position) >= 0:
			best = h
			break
		if far < d:
			d = far
			best = h
	if best.is_empty() and not here.is_empty() and player.global_position.distance_to((here.node as Node3D).global_position) < GOES:
		return
	if best.get("name", "") != here.get("name", ""):
		here = best
		_calm()


func _calm() -> void:
	_angry = 0.0
	_step = 0


## Makes the householder of the house one is near, and lets the last one go.
func _keep_company() -> void:
	var wants: bool = _kind(here) != "shop" or (night() and not here.rule.get("rooms", false) and _keeper() == null and here.name != "CartographerTower")
	if is_instance_valid(owner_) and (_made_for != here.name or not wants or (_kind(here) == "home" and _step == 0 and night() != bool(owner_.get_meta("night")))):
		if _made_for == here.name and Adventurer.in_view(player, owner_.global_position, 30.0) and floor_at(here, player.global_position) >= 0:
			return      # not while one looks at them
		owner_.queue_free()
		owner_ = null
	if wants and not _making and not is_instance_valid(owner_):
		_make(here)


## The shopkeeper behind the counter, if they are up.
func _keeper() -> Node3D:
	var who: String = here.says.who
	for g: String in ["merchants", "story_npcs"]:
		for n: Node in get_tree().get_nodes_in_group(g):
			if n is Node3D and n.get("display_name") == who and is_instance_valid(n) and not n.is_queued_for_deletion():
				return n
	return null


func _spot(h: Dictionary, mark: String) -> Vector3:
	return (h.node.get_meta("town_markers") as Dictionary).get(mark, (h.node as Node3D).global_position)


func _make(h: Dictionary) -> void:
	_making = true
	var says: Dictionary = h.says
	var a: Adventurer = OutpostHosts.ADVENTURER.instantiate()
	a.name = "Householder"
	a.display_name = says.who
	a.class_id = "life"
	a.sex = says.get("sex", ShopCatalog.keeper_sex(says.who))
	var shop := {}
	if _kind(h) == "shop":
		for s: Dictionary in ShopCatalog.SHOPS:
			if s.keeper == says.who:
				shop = s
		a.class_id = shop.get("class", OutpostMerchants.CLASSES[absi(String(shop.id).hash()) % OutpostMerchants.CLASSES.size()])
		if shop.has("features"):
			a.set_meta("features", shop.features)
	elif says.has("look"):
		a.set_meta("features", says.look)
	a.walk_speed = 3.4
	a.composed = true
	a.built_in_steps = true
	a.visible = false
	a.process_mode = Node.PROCESS_MODE_DISABLED
	a.position = Vector3(0, -2000, 0)
	a.set_meta("night", night())
	get_parent().add_child(a)
	await get_tree().process_frame
	if is_instance_valid(a) and a.is_inside_tree():
		await a.look.build_in_steps()
	if not is_instance_valid(a) or not a.is_inside_tree():
		_making = false
		return
	if not shop.is_empty():
		Wardrobe.keeper(a, String(shop.id))
	elif String(says.wear[0]) == "":
		Wardrobe.dress(a, ["wallwarden_chest", "wallwarden_legs", "wallwarden_feet"])
	else:
		var dice := RandomNumberGenerator.new()
		dice.seed = hash(says.who)
		Wardrobe.plain(a, dice, says.wear[0], says.wear[1])
	for i in 5:
		await get_tree().process_frame
	_making = false
	if not is_instance_valid(a) or not a.is_inside_tree():
		return
	if here.get("name", "") != h.name or (is_instance_valid(owner_) and owner_ != a):
		a.queue_free()
		return
	owner_ = a
	_made_for = h.name
	_way = PackedVector3Array()
	_put(h)
	a.process_mode = Node.PROCESS_MODE_INHERIT
	a.visible = true


## Where they are at this hour: in bed, upstairs, or about the kitchen.
func _put(h: Dictionary) -> void:
	_in_bed = false
	var at: Vector3
	if a_night_owl(h) or _kind(h) == "post" and not night():
		at = _spot(h, "OwnerSpot")
	elif night():
		_lie_down(h)
		return
	else:
		at = _spot(h, "OwnerDown")
	owner_.global_position = at + Vector3(0, 0.08, 0)
	owner_.rotation.y = _yaw_to(at, (h.node.get_meta("town_door") as Vector3) if _kind(h) == "home" else _spot(h, "Upstairs"))
	owner_.reset_physics_interpolation()


func a_night_owl(h: Dictionary) -> bool:
	return night() and h.name in UP_LATE


static func _yaw_to(from: Vector3, to: Vector3) -> float:
	return atan2(from.x - to.x, from.z - to.z)


func _driver() -> Node:
	return owner_.look.get_node_or_null("PoseDriver") if is_instance_valid(owner_) and owner_.look else null


func _lie_down(h: Dictionary) -> void:
	_in_bed = true
	var bed := _spot(h, "OwnerBed")
	var head := _spot(h, "OwnerBedHead") - bed
	owner_.global_position = bed + Vector3(0, 0.6, 0)
	owner_.rotation.y = atan2(head.x, head.z)
	owner_.set_physics_process(false)
	owner_.velocity = Vector3.ZERO
	owner_.reset_physics_interpolation()
	var d := _driver()
	if d:
		d.begin_wake(true)
	_tuck_in(bed, owner_.rotation.y)


## The blanket over a sleeper, up to the chest.
func _tuck_in(bed: Vector3, yaw: float) -> void:
	var nu := 20
	var nv := 16
	var lie := func(u: float, v: float) -> Vector3:
		var x := (u - 0.5) * 1.04
		var z := lerpf(-0.3, 0.99, v)
		var body := exp(-pow(x / lerpf(0.33, 0.24, v), 4.0)) * (0.27 + 0.05 * exp(-pow((z - 0.8) / 0.12, 2.0)) - 0.07 * exp(-pow((z - 0.35) / 0.3, 2.0)))
		var fold := 0.012 * sin(z * 11.0 + x * 9.0) + 0.009 * sin(x * 27.0 - z * 5.0)
		return Vector3(x, 0.585 + body * smoothstep(1.0, 0.94, v) + fold * smoothstep(0.0, 0.1, minf(u, 1.0 - u)), z)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in nv:
		for i in nu:
			for c: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var q := Vector2(float(i + c.x) / nu, float(j + c.y) / nv)
				st.set_smooth_group(0)
				st.set_uv(q)
				st.add_vertex(lie.call(q.x, q.y))
	st.index()
	st.generate_normals()
	st.generate_tangents()
	_blanket = MeshInstance3D.new()
	_blanket.mesh = st.commit()
	_blanket.material_override = TownMats.get_mat(["cloth_wine", "cloth_moss", "cloth_slate", "cloth_rust", "cloth_oat"][absi(hash(here.get("name", ""))) % 5])
	_blanket.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_parent().add_child(_blanket)
	_blanket.global_transform = Transform3D(Basis(Vector3.UP, yaw + PI), bed)
	owner_.tree_exiting.connect(_blanket.queue_free)


## Sits up, and stands beside the bed.
func _get_up() -> void:
	if not _in_bed or not is_instance_valid(owner_):
		return
	_in_bed = false
	var a := owner_
	var d := _driver()
	if d:
		d.release_wake()
	if is_instance_valid(_blanket):      # thrown back to the foot of the bed
		var to := _blanket.global_transform * Transform3D(Basis.from_scale(Vector3(1, 0.42, 0.26)), Vector3(0, 0.36, 0.72))
		create_tween().tween_property(_blanket, "global_transform", to, 0.7).set_trans(Tween.TRANS_SINE)
	for i in 150:
		await get_tree().process_frame
		if not is_instance_valid(a) or d == null or d._wake_cued >= 2:
			break
	if not is_instance_valid(a) or a != owner_:
		return
	if d and is_instance_valid(d):
		d.end_wake()
	var at := _spot(here, "OwnerSpot")
	a.global_position = at + Vector3(0, 0.08, 0)
	a.set_physics_process(true)
	a.reset_physics_interpolation()
	if _angry > 0.0:
		_come()


# --------------------------------------------------------------- being minded

func _mind(by: float) -> void:
	var p := player.global_position
	var f := floor_at(here, p)
	var bad := private_at(here, p)
	if f >= 0 and not bad and _step == 0 and _kind(here) == "home" and not night() and here.says.has("hello") and int(_greeted.get(here.name, -1)) != WorldTime.day() and is_instance_valid(owner_):
		_angry += by
		if _angry > 1.0:
			_greeted[here.name] = WorldTime.day()
			_angry = 0.0
			say("hello")
		return
	if not bad:
		if _step > 0 and _step < 3 and (f < 0 or not night() or _kind(here) != "home"):
			_warned[here.name] = _part()
			if f >= 0 and not night() or f >= 0 and here.rule.get("rooms", false):
				say("left")
			_calm()
			_go_back()
		elif f < 0:
			_angry = 0.0
		return
	var how: String = "day" if not night() else ("below" if f == 0 else "night")
	if _step == 0 and _angry == 0.0 and int(_warned.get(here.name, -1)) == _part():
		_step = 1      # they have asked once today already
		_angry = float(PATIENCE[how][1]) - 1.5
	_angry += by
	var waits: Array = PATIENCE[how]
	if _step == 0 and _angry >= waits[0]:
		_step = 1
		say("up" if not night() else "woken")
		if _in_bed:
			_get_up()
		else:
			_come()
	elif _step == 1 and _angry >= waits[1] and (_there() or _angry >= waits[1] + 6.0):
		_step = 2
		_angry = waits[1]
		say("up2" if not night() else "night")
		if _in_bed:
			_get_up()
		else:
			_come()
	elif _step == 2 and _angry >= waits[2]:
		_step = 3
		_show_out()


## Stands before you, so the second word is not shouted up the stairs.
func _there() -> bool:
	return not is_instance_valid(owner_) or owner_.global_position.distance_to(player.global_position) < 3.0


func say(what: String) -> void:
	var words: String = here.says.get(what, here.says.get("night" if what == "up2" else "woken", ""))
	if words == "":
		return
	last_said = what
	var from: Node3D = owner_ if is_instance_valid(owner_) else _keeper()
	if from == null:
		_ear.display_name = here.says.who
		_ear.global_position = _spot(here, "Shopkeeper")
		from = _ear
	PeopleHud.bubble(from, words, clampf(words.length() * 0.075, 2.8, 6.0))
	People.voice.say_at(here.says.who, words, from, player)


func _talk() -> void:
	var says: Dictionary = here.says
	var a := owner_
	_way = PackedVector3Array()
	var lines: Array = says.talk
	var n: int = _talked.get(here.name, 0)
	_talked[here.name] = n + 1
	_greeted[here.name] = WorldTime.day()
	a.rotation.y = _yaw_to(a.global_position, player.global_position)
	await hosts.dialogue.say([[says.who, lines[n % lines.size()]]])


## Out of the door with you, or back down to the common room.
func _show_out() -> void:
	_busy = true
	var h := here
	var dark := night()
	say("out")
	await get_tree().create_timer(1.7).timeout
	if not is_inside_tree() or not is_instance_valid(player):
		return
	if not private_at(h, player.global_position):      # gone by themselves after all
		_busy = false
		_calm()
		_go_back()
		return
	await hosts.fade_to(1.0, 0.4)
	var node: Node3D = h.node
	var door: Vector3 = node.get_meta("town_door")
	var to := door + node.global_basis.z * 1.7
	var look := to + node.global_basis.z * 5.0
	if _kind(h) == "shop" and not (dark and not h.rule.get("rooms", false)):
		var way: Array = h.facts.ways[0]
		to = node.to_global(way[0])
		look = door
	player.global_position = to + Vector3(0, 0.1, 0)
	player.velocity = Vector3.ZERO
	player.rotation.y = _yaw_to(to, look)
	player.reset_physics_interpolation()
	var pc := player.get_node_or_null("PlayerController")
	if pc:
		pc.set("_yaw", player.rotation.y)
	shown_out += 1
	_warned[h.name] = _part()
	if is_instance_valid(owner_):
		owner_.queue_free()
		owner_ = null
	var shut := dark and _kind(h) != "shop"
	for d: Node in node.find_children("*", "TownDoor", false, false):
		(d as TownDoor).close(true)
		if shut and (d.name == "Door" or d.name == "BackDoor"):
			(d as TownDoor).bar(_refuse.bind(h))
	if shut:
		_barred[h.name] = _morning()
	await get_tree().create_timer(0.35).timeout
	await hosts.fade_to(0.0, 0.6)
	if shut:
		hosts.toast("%s has bolted the door until morning." % h.says.who)
	_busy = false
	_calm()


static func _morning() -> float:
	var today := floorf(WorldTime.minutes / 1440.0) * 1440.0
	var six := today + NIGHT_UNTIL * 60.0
	return six if WorldTime.minutes < six else six + 1440.0


func _unbar() -> void:
	for nm: String in _barred.keys():
		if WorldTime.minutes >= float(_barred[nm]) or not night():
			_barred.erase(nm)
			for h: Dictionary in houses:
				if h.name == nm:
					for d: Node in (h.node as Node3D).find_children("*", "TownDoor", false, false):
						(d as TownDoor).bar()


var _refused := 0.0

## Somebody tries the bolted door.
func _refuse(h: Dictionary) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now - _refused < 5.0:
		return
	_refused = now
	_ear.display_name = h.says.who
	_ear.global_position = (h.node.get_meta("town_door") as Vector3) - (h.node as Node3D).global_basis.z * 0.8
	var words: String = h.says.get("shut", h.says.night)
	last_said = "shut"
	PeopleHud.bubble(_ear, words, 3.6)
	People.voice.say_at(h.says.who, words, _ear, player)


# ------------------------------------------------------------------- on foot

## Comes to where they can look at whoever is in their house.
func _come() -> void:
	if not is_instance_valid(owner_) or _in_bed:
		return
	if night() and not is_instance_valid(_lamp):
		_lamp = NightWatch.lantern_in_hand(owner_.look)
		if _lamp:
			_lamp.light_energy = 1.1
			_lamp.omni_range = 6.0
	var h := here
	var a := owner_
	var to := floor_at(h, player.global_position)
	if to < 0:
		return
	var goal := player.global_position
	var way := await _to_floor(h, a, to)
	way.append_array(await _across(h, to, way[-1] if not way.is_empty() else a.global_position, goal))
	if is_instance_valid(a) and a == owner_:
		_walk(way)


## From where they stand, also halfway up a stair, to the head or foot of the stair on that floor.
func _to_floor(h: Dictionary, a: Adventurer, to: int) -> PackedVector3Array:
	var node: Node3D = h.node
	var way := PackedVector3Array()
	var from := maxi(floor_at(h, a.global_position), 0)
	var at := node.to_local(a.global_position)
	for f: int in h.facts.ways.size():
		if at.y < float(h.facts.floors[f]) + 0.3 or at.y > float(h.facts.floors[f + 1]) - 0.12:
			continue
		var stair: Array = h.facts.ways[f]
		var near := 0
		for k in stair.size():
			if (stair[k] as Vector3).distance_to(at) < (stair[near] as Vector3).distance_to(at):
				near = k
		if (stair[near] as Vector3).distance_to(at) > 1.0:
			continue      # not on it
		var up := to > f
		from = f + 1 if up else f
		for p: Vector3 in (stair.slice(near) if up else stair.slice(0, near + 1)):
			way.append(node.to_global(p))
		if not up:
			way.reverse()
	while from != to:
		var up := to > from
		var stair: Array = (h.facts.ways[from if up else from - 1] as Array).duplicate()
		if not up:
			stair.reverse()
		way.append_array(await _across(h, from, way[-1] if not way.is_empty() else a.global_position, node.to_global(stair[0])))
		for p: Vector3 in stair:
			way.append(node.to_global(p))
		from += 1 if up else -1
	return way


func _go_back() -> void:
	if not is_instance_valid(owner_) or _in_bed or here.is_empty() or _kind(here) != "home" or night():
		return
	if is_instance_valid(_lamp):      # put away by day
		_lamp.get_parent().queue_free()
	var h := here
	var a := owner_
	var way := await _to_floor(h, a, 0)
	if is_instance_valid(a) and a == owner_ and _step == 0:
		_walk(way)


func _walk(way: PackedVector3Array) -> void:
	_way = way
	_stuck = 0.0
	# a stair is one person wide, and nobody is to be stuck behind an angry householder
	if is_instance_valid(owner_):
		owner_.add_collision_exception_with(player)
		player.add_collision_exception_with(owner_)


func _physics_process(delta: float) -> void:
	if not is_instance_valid(owner_) or _in_bed or not owner_.visible or not is_instance_valid(player) or here.is_empty():
		return
	var a := owner_
	if is_instance_valid(_lamp):
		NightWatch.hang_straight(_lamp, a)
	var me := player.global_position
	var to_me := Vector2(me.x - a.global_position.x, me.z - a.global_position.z)
	var close := to_me.length() < 1.5 and absf(me.y - a.global_position.y) < 0.8
	if _way.is_empty() or (close and _step > 0):
		a.move_intent = Vector3.ZERO
		if to_me.length() < 7.0 and to_me.length() > 0.3:
			a.rotation.y = lerp_angle(a.rotation.y, _yaw_to(a.global_position, me), 1.0 - exp(-6.0 * delta))
		return
	var by := _way[0] - a.global_position
	by.y = 0.0
	if by.length() < 0.28:
		_way.remove_at(0)
		_stuck = 0.0
		return
	_stuck += delta
	if _stuck > 5.0:      # something stands there: from where they are, then
		_way = PackedVector3Array()
		return
	a.move_intent = by.normalized() * (0.85 if _step > 1 else 0.6)


## The way across one floor, round the furniture. Straight if there is no telling.
func _across(h: Dictionary, f: int, from: Vector3, to: Vector3) -> PackedVector3Array:
	var node: Node3D = h.node
	var key := "%s/%d" % [h.name, f]
	if not _maps.has(key):
		await _survey(h, f, key)
	var grid: AStarGrid2D = _maps[key]
	var y: float = h.facts.floors[f]
	var ends := []
	for p: Vector3 in [from, to]:
		var q := node.to_local(p)
		var c := Vector2i(roundi(q.x / CELL), roundi(q.z / CELL))
		var best := Vector2i.ZERO
		var d := INF
		for i in range(-5, 6):
			for k in range(-5, 6):
				var n := c + Vector2i(i, k)
				if grid.is_in_boundsv(n) and not grid.is_point_solid(n) and Vector2(i, k).length() < d:
					d = Vector2(i, k).length()
					best = n
		if d == INF:
			return PackedVector3Array([to])
		ends.append(best)
	var out := PackedVector3Array()
	for p: Vector2 in grid.get_point_path(ends[0], ends[1]):
		out.append(node.to_global(Vector3(p.x, y, p.y)))
	return out if not out.is_empty() else PackedVector3Array([to])


## Feels out one floor, a few rows each tick.
func _survey(h: Dictionary, f: int, key: String) -> void:
	var node: Node3D = h.node
	var half: Vector2 = h.facts.half[f]
	var nx := int(half.x / CELL)
	var nz := int(half.y / CELL)
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(-nx, -nz, nx * 2 + 1, nz * 2 + 1)
	grid.cell_size = Vector2(CELL, CELL)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	var body := CapsuleShape3D.new()
	body.radius = 0.36
	body.height = 1.4
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = body
	q.collision_mask = 1
	q.exclude = [player.get_rid()] + ([owner_.get_rid()] if is_instance_valid(owner_) else [])
	var y: float = h.facts.floors[f]
	for k in range(-nz, nz + 1):
		if posmod(k, 4) == 0:
			await get_tree().physics_frame
			if not is_instance_valid(node):
				return
		var space := node.get_world_3d().direct_space_state
		for i in range(-nx, nx + 1):
			var p := node.to_global(Vector3(i * CELL, y + 1.0, k * CELL))
			q.transform = Transform3D(Basis(), p)
			var free := space.intersect_shape(q, 1).is_empty() and not space.intersect_ray(PhysicsRayQueryParameters3D.create(p, p + Vector3.DOWN * 1.4, 1, q.exclude)).is_empty()
			grid.set_point_solid(Vector2i(i, k), not free)
	_maps[key] = grid
