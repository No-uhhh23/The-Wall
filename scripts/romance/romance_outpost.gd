extends Node
## Juno, Bastian, Cass and Thessaly about town, for a player who is Lily: where
## each of them is at this hour, who comes knocking at the shop, the notes that
## are pushed under her door, what they say in passing, presents, evenings, and
## the small things a sweetheart does. The story itself is in romance.gd (rules)
## and lines_*.gd (words); ScenePlayer stages it. People adds this to main.tscn.

const Romance := preload("res://scripts/romance/romance.gd")
const Suitors := preload("res://scripts/romance/suitors.gd")
const ScenePlayer := preload("res://scripts/romance/scene_player.gd")
const Sounds := preload("res://scripts/romance/romance_sounds.gd")
const Keepsakes := preload("res://scripts/romance/keepsakes.gd")
const Brewing := preload("res://scripts/alchemy/brewing.gd")
const AlchemyItems := preload("res://scripts/alchemy/alchemy_items.gd")
const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const Wardrobe := preload("res://scripts/characters/wardrobe.gd")

const APART := 1.5             # metres between two people talking
const SIGHT := 90.0            # nobody is walked about further off than this
const HOME := 26.0             # "at home" is this close to her front door
const KNOCK_WAIT := 150.0      # how long somebody stands at the door
const BETWEEN := 75.0          # seconds of peace between two visitors
const BARK_EVERY := 70.0
const PRESENT := 5.0           # fondness for the right present
const HEARD_NOTHING := Vector3(0, -999, 0)
## What is said about where to go, by scene place.
const WHERE := {"shop": "the shop", "garden": "your garden", "forge": "the Emberforge", "lookout": "the Lookout", "hearttree": "the Heart Tree",
	"shrine": "the Shrine", "odric": "the Last Hearth Inn", "stand": "the Players' Stand"}

var people: Node
var hosts: OutpostHosts
var main: Node
var player: Adventurer
var home: Node3D
var stage: ScenePlayer
var came_back := false         # set by People: she has just walked in from beyond
var bodies := {}               # key -> Adventurer

var _knocking := ""            # who is at her door
var _knock_left := 0.0
var _rap := 0.0
var _peace := 25.0
var _tick := 0.0
var _bark := {}
var _going := {}               # key -> where they are headed or standing
var _note: Node3D
var _marks := {}               # key -> compass marker for a scene that waits
var _told := {}                # what has been announced since the game was loaded
var _busy_with := ""
var _found := {}               # place + key -> where two people have room there
var _things: Keepsakes


func _ready() -> void:
	name = "RomanceOutpost"
	main = get_parent()
	player = main.get_node_or_null("Player")
	Romance.register_items()
	for i in 3000:
		hosts = main.get_node_or_null("OutpostHosts") as OutpostHosts
		home = main.get_node_or_null("ApothecaryHome")
		if hosts and hosts.dialogue and home:
			break
		await get_tree().process_frame
		if not is_inside_tree():
			return
	if hosts == null or home == null or player == null:
		return
	stage = ScenePlayer.new()
	stage.hosts = hosts
	stage.player = player
	add_child(stage)
	_things = Keepsakes.new()
	home.add_child(_things)
	for key: String in Suitors.KEYS:
		await _spawn(key)
		if not is_inside_tree():
			return
	hosts.add_interaction(_door_at, 3.2, func() -> String: return "Answer the door", _answer, func() -> bool: return _knocking != "", 2)
	hosts.add_interaction(_note_at, 2.0, func() -> String: return "Read the note", _read_note, func() -> bool: return is_instance_valid(_note), 2)
	var clock := get_node_or_null("/root/GameClock")
	if clock:
		clock.day_changed.connect(func(_d: int) -> void: on_new_day())
	if came_back:
		_welcome.call_deferred()
	_morning()


func _spawn(key: String) -> void:
	var a := Suitors.body(key)
	var brain := GuideBrain.new()
	brain.name = "GuideBrain"
	brain.notice_range = 6.0
	a.add_child(brain)
	main.add_child(a)
	brain.watch = player
	brain.town = hosts.town()
	Suitors.dress(a, key)
	bodies[key] = a
	_bark[key] = randf_range(4.0, 20.0)
	_show(a, false)
	var ref: WeakRef = weakref(a)
	hosts.add_interaction(func() -> Vector3: return OutpostHosts.place_of(ref), 3.0,
		func() -> String: return "Talk to %s" % Suitors.named(key) + ("  (they have something to say)" if _waiting(key) else ""),
		func() -> void: await _talk(key),
		func() -> bool:
			var b: Variant = ref.get_ref()
			return b != null and b.visible and _knocking != key and not hosts.intro_active,
		1)
	await Pace.next("suitor: " + key)


# --------------------------------------------------------------------- the day

func _physics_process(delta: float) -> void:
	if stage == null or stage.playing:
		return
	_tick -= delta
	if _knocking != "":
		_at_the_door(delta)
	if _tick > 0.0:
		return
	_tick = 0.8
	_peace -= 0.8
	var h := WorldTime.hour()
	for key: String in bodies:
		if key != _knocking and key != _busy_with:
			_live(key, h)
	_look_at_the_door(h)
	_barks()


## Where this person is now, or "" for nowhere she could meet them.
func _whereabouts(key: String, h: float) -> String:
	if Combat.accord_failing:
		return ""
	var s := Romance.ready_scene(key)
	if not s.is_empty() and s.at != "shop" and Romance.in_hours(s, h) and _asked(s):
		return s.at if _whose(s.at, h) == key else ""
	if not Romance.met(key):
		return ""
	var w: Dictionary = Suitors.WHO[key]
	var day: Array = w.haunts_day if w.has("haunts_day") and Romance.flag("cass_lantern_out") else w.haunts
	if Romance.flag(key + "_home") and Romance.partner() == key:   # their coat hangs here now
		if h >= 6.5 and h < 8.5:
			return "inside"
		if h >= 18.5 and h < 23.0:
			return "garden" if h < 21.0 else "inside"
	for slot: Array in day:
		if h >= float(slot[0]) and h < float(slot[1]):
			return slot[2] if _whose(slot[2], h) == "" else ""
	return ""


## Who has asked her to meet them there about now, or "". One at a time, the
## one she is with before the others: three is a crowd.
func _whose(at: String, h: float) -> String:
	var keys := _by_turn()
	if Romance.partner() != "":
		keys.erase(Romance.partner())
		keys.push_front(Romance.partner())
	for key: String in keys:
		var s := Romance.ready_scene(key)
		if not s.is_empty() and s.at == at and Romance.in_hours(s, h) and _asked(s):
			return key
	return ""


## A scene somewhere else waits until she has read about it; one with no note
## simply happens to her.
func _asked(s: Dictionary) -> bool:
	return not s.has("note") or Romance.data().read.has(s.id)


func _waiting(key: String) -> bool:
	var s := Romance.ready_scene(key)
	return not s.is_empty() and s.at != "shop" and _asked(s) and Romance.in_hours(s, WorldTime.hour()) and _going.get(key, "") == s.at


func _live(key: String, h: float) -> void:
	var a: Adventurer = bodies[key]
	var at := _whereabouts(key, h)
	_mark(key, h)
	if at == "":
		_going[key] = ""
		_show(a, false)
		return
	var want: Vector3 = place(at, key).them
	if player.global_position.distance_to(want) > SIGHT and player.global_position.distance_to(a.global_position) > SIGHT:
		_going[key] = at
		_show(a, false)
		a.global_position = want
		return
	var brain := a.get_node("GuideBrain") as GuideBrain
	if not a.visible:
		_show(a, true)
		brain.town = hosts.town()
		brain.place(want)
		_going[key] = at
		_told_about(key, at)
		return
	if _going.get(key, "") != at or (a.global_position.distance_to(want) > 4.0 and not brain.is_moving()):
		_going[key] = at
		brain.town = hosts.town()
		brain.go_to(want)


## Somebody in the garden at night should not be a surprise found by accident.
func _told_about(key: String, at: String) -> void:
	var s := Romance.ready_scene(key)
	if at == "garden" and not s.is_empty() and s.at == "garden" and _near_home() and not _told.has(s.id):
		_told[s.id] = true
		hosts.toast("There's somebody in the garden.")


func _show(a: Adventurer, on: bool) -> void:
	if a.visible == on and a.process_mode != Node.PROCESS_MODE_DISABLED == on:
		return
	a.visible = on
	a.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	var col := a.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if col:
		col.set_deferred("disabled", not on)


func _near_home() -> bool:
	return player.global_position.distance_to(home.front_door) < HOME


## A pin on the compass while somebody waits for her.
func _mark(key: String, h: float) -> void:
	var s := Romance.ready_scene(key)
	var want: bool = not QuestCorner.hidden() and not s.is_empty() and s.has("note") and _asked(s) and Romance.in_hours(s, h) and _whose(s.at, h) == key
	if want == _marks.has(key):
		return
	if not want:
		(_marks[key] as Node).queue_free()
		_marks.erase(key)
		return
	var mk := Marker3D.new()
	mk.set_meta("compass_kind", "pin")
	mk.set_meta("compass_label", Suitors.named(key))
	mk.add_to_group("compass_markers")
	main.add_child(mk)
	mk.global_position = place(s.at, key).them + Vector3(0, 1.4, 0)
	_marks[key] = mk


# ---------------------------------------------------------------------- places

## Where two people talk at a place: {them, lily, side (which way the camera
## looks from, or none), sit (how high the seat is, if they sit)}.
func place(at: String, key := "") -> Dictionary:
	if at in ["shop", "inside", "garden"]:
		return _spot(at, key)
	var id := at + key
	if at == "odric" or at == "shrine":      # beside somebody who may have moved
		id += str((_spot(at, key).them as Vector3).snapped(Vector3.ONE * 0.5))
	if not _found.has(id):
		_found[id] = _roomy(_spot(at, key), 1.5 if at in ["odric", "shrine"] else 3.0)
	return _found[id]


## The same two places, moved as little as it takes (up to `far` metres) for
## both to stand free on level ground, with nothing between them and room for a
## camera beside them. The town is still being rearranged; this keeps up.
func _roomy(p: Dictionary, far: float) -> Dictionary:
	var best := p
	var most := -1.0
	var step := 0.0
	while step <= far:
		for i in (1 if step == 0.0 else 10):
			var off := Vector3(step, 0, 0).rotated(Vector3.UP, TAU * i / 10.0)
			for turn: float in ([0.0] if step == 0.0 else [0.0, 0.7, -0.7, 1.5, -1.5]):
				var q := p.duplicate()
				q.them = _down(p.them + off)
				q.lily = _down(p.them + off + (p.lily - p.them).rotated(Vector3.UP, turn))
				var room := _room_for(q.them, q.lily)
				if room > most:
					most = room
					best = q
				if room >= 0.95:
					return q
		step += 0.5
	return best


## 0 (not at all) to 1: how well two people could talk here and be watched.
func _room_for(them: Vector3, lily: Vector3) -> float:
	var space := main.get_viewport().world_3d.direct_space_state
	var shape := CapsuleShape3D.new()
	shape.radius = 0.3
	shape.height = 1.3
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.exclude = _everyone()
	for at: Vector3 in [them, lily]:
		q.transform = Transform3D(Basis(), at + Vector3(0, 1.05, 0))
		for hit: Dictionary in space.intersect_shape(q, 6):
			if not hit.collider is CharacterBody3D:      # people move along
				return 0.0
	if absf(them.y - lily.y) > 0.12:
		return 0.05
	var eyes := Vector3(0, 1.4, 0)
	if _clear(space, them + eyes, lily + eyes) < 1.0:
		return 0.1
	var to := (lily - them).normalized()
	var mid := (them + lily) * 0.5 + eyes
	var best := 0.0
	for side: float in [1.0, -1.0]:
		var right := to.cross(Vector3.UP) * side
		best = maxf(best, minf(_clear(space, mid, mid + right * 2.7), minf(_clear(space, them + eyes, lily + eyes + to * 0.8 + right * 0.6),
			_clear(space, lily + eyes, them + eyes - to * 0.8 + right * 0.6))))
	return 0.2 + best * 0.8


func _clear(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.exclude = _everyone()
	var hit := space.intersect_ray(q)
	return 1.0 if hit.is_empty() else from.distance_to(hit.position) / from.distance_to(to)


func _spot(at: String, key: String) -> Dictionary:
	var jog := (Suitors.KEYS.find(key) - 1.5) * 0.7
	match at:
		"shop", "inside":
			var s: Vector3 = home.stand(0)
			var d: Vector3 = home.global_basis.z
			var x: Vector3 = home.global_basis.x
			if at == "inside":
				return {"them": home.stand(1), "lily": home.stand(1) + d * APART}
			return {"them": s + d * 1.45 - x * 0.15, "lily": s, "from": home.from_door(Vector3(0, 0, 1.7))}
		"garden":
			return {"them": _things.beside_bench(0.0), "lily": _things.beside_bench(APART), "bench": _things.on_bench()}
		"lookout":
			return {"them": _down(Vector3(-1.4, 0, 38.9)), "lily": _down(Vector3(-2.9, 0, 38.6)), "town_side": Vector3(-2, 0, 30)}
		"hearttree":
			return _facing(Vector3(-12, 0, -98), Vector3(0.75, 0, 1.0).normalized(), 10.6 + jog)
		"stand":
			var st := main.get_node_or_null("PlayersStand") as Node3D
			if st:
				return {"them": _down(st.to_global(Vector3(-0.5, 0, 3.4))), "lily": _down(st.to_global(Vector3(0.5, 0, 4.5)))}
			return _facing(Vector3(6, 0, -80), Vector3(-1, 0, 0), 3.0)
		"shrine":
			var m := _maren()
			if m:
				var f: Vector3 = -m.global_basis.z
				var r := f.cross(Vector3.UP)
				return {"them": _down(m.global_position + f * 1.5 + r * 0.45), "lily": _down(m.global_position + f * 1.75 - r * 0.6)}
			return _facing(Vector3(10, 0, -92), Vector3(0, 0, 1), 7.0)
		"odric":
			if is_instance_valid(hosts.guide):
				var g := hosts.guide.global_position
				var f: Vector3 = -hosts.guide.global_basis.z
				var r := f.cross(Vector3.UP)
				return {"them": _down(g + f * 1.55 + r * 0.4), "lily": _down(g + f * 1.7 - r * 0.9)}
			return _by_door("LastHearthInn", jog)
		"forge":
			return _by_door("Emberforge", 1.4)
		"wallgate":
			return _facing(hosts.spot("TourWallGate"), Vector3(0.6, 0, 1).normalized(), 5.0)
	var door: String = {"bakery": "Bakery", "tavern": "LedgeTavern", "chapel": "Chapel", "lodge": "WardenLodge", "scribe": "Scribe",
		"bath": "Bathhouse", "plot": "LanternGarden"}.get(at, "LedgeTavern")
	return _by_door(door, 1.6 + jog * 0.5)


func _by_door(building: String, aside: float) -> Dictionary:
	for n in get_tree().get_nodes_in_group("building_doors"):
		if String(n.name) == building + "_Door":
			var door := (n as Node3D).global_position
			var b := main.find_child(building, true, false) as Node3D
			var out := (door - b.global_position) if b else Vector3(0, 0, 1)
			out.y = 0.0
			out = out.normalized()
			var side := Vector3(out.z, 0, -out.x)
			var them := door + out * 1.9 + side * aside
			return {"them": _down(them), "lily": _down(them + (out + side * 0.5).normalized() * APART)}
	return _facing(Vector3.ZERO, Vector3(0, 0, 1), 2.0)


func _facing(mid: Vector3, out: Vector3, far: float) -> Dictionary:
	return {"them": _down(mid + out * far), "lily": _down(mid + out * (far + APART))}


## The ground under a point, from above but under any roof or crown of leaves
## higher than a house storey.
func _down(p: Vector3) -> Vector3:
	var town: TownBuilder = hosts.town()
	var gy: float = town.ground.height(p.x, p.z) if town and town.ground else p.y
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, gy + 2.6, p.z), Vector3(p.x, gy - 3.0, p.z), 1)
	q.exclude = _everyone()
	var hit := main.get_viewport().world_3d.direct_space_state.intersect_ray(q)
	return hit.position if hit else Vector3(p.x, gy, p.z)


func _everyone() -> Array[RID]:
	var out: Array[RID] = [player.get_rid()]
	for a: Adventurer in bodies.values():
		out.append(a.get_rid())
	return out


func _maren() -> Adventurer:
	var so := main.get_node_or_null("StoryOutpost")
	return so.maren if so and is_instance_valid(so.maren) else null


# --------------------------------------------------------------- the front door

func _look_at_the_door(h: float) -> void:
	if not _near_home() or hosts.dialogue.is_open or hosts.intro_active or Combat.accord_failing:
		return
	if not is_instance_valid(_note):
		for key: String in Suitors.KEYS:
			var s := Romance.ready_scene(key)
			if not s.is_empty() and s.has("note") and not _asked(s):
				_push_note(key, s)
				return
	if _knocking != "" or _peace > 0.0 or _bench_open():
		return
	for key: String in _by_turn():
		var s := Romance.ready_scene(key)
		if not s.is_empty() and s.at == "shop" and Romance.in_hours(s, h):
			_knock(key)
			return
	_shop_for_something(h)


## Whoever has waited longest first.
func _by_turn() -> Array:
	var keys: Array = Suitors.KEYS.duplicate()
	keys.sort_custom(func(a: String, b: String) -> bool:
		var da := int(Romance.person(a).scene_day)
		var db := int(Romance.person(b).scene_day)
		return da < db if da != db else Suitors.KEYS.find(a) < Suitors.KEYS.find(b))
	return keys


func _work() -> Node:
	return home.get_node_or_null("ApothecaryWork")


func _bench_open() -> bool:
	var w := _work()
	return w != null and w.get("menu") != null and w.menu.is_open


func _knock(key: String) -> void:
	_knocking = key
	_knock_left = KNOCK_WAIT
	_rap = 0.0
	var a: Adventurer = bodies[key]
	_show(a, true)
	var brain := a.get_node("GuideBrain") as GuideBrain
	brain.stop()
	brain.place(home.from_door(Vector3(0.55, 0, 1.7)))
	brain.face_point(home.front_door)
	if not _told.has("knock " + key):
		_told["knock " + key] = true
		hosts.toast("There's somebody at the door.")


func _at_the_door(delta: float) -> void:
	_knock_left -= delta
	_rap -= delta
	if _rap <= 0.0 and not hosts.dialogue.is_open:
		_rap = 22.0
		Sounds.play_at(bodies[_knocking], "knock")
	if _knock_left <= 0.0 or not _near_home() or Combat.accord_failing:
		_peace = BETWEEN
		_show(bodies[_knocking], false)
		_knocking = ""


func _door_at() -> Vector3:
	return home.front_door if _knocking != "" else HEARD_NOTHING


func _answer() -> void:
	var key := _knocking
	await _play_scene(key, Romance.ready_scene(key))
	_knocking = ""


# ----------------------------------------------------------------------- notes

func _push_note(key: String, s: Dictionary) -> void:
	_note = _things.note(home.from_door(Vector3(0.35, 0, -1.0)))
	_note.set_meta("key", key)
	_note.set_meta("scene", s.id)
	Sounds.play_at(_note, "paper")
	hosts.toast("Somebody has pushed a note under your door.")


func _note_at() -> Vector3:
	return _note.global_position if is_instance_valid(_note) else HEARD_NOTHING


func _read_note() -> void:
	var key: String = _note.get_meta("key")
	var id: String = _note.get_meta("scene")
	Sounds.play(self, "paper")
	_note.queue_free()
	_note = null
	Romance.data().read[id] = WorldTime.day()
	var s := Romance.next_scene(key)
	if s.get("id", "") != id:
		return
	await hosts.dialogue.say([[Suitors.named(key) if Romance.met(key) else "A note", s.note]])
	hosts.toast("%s: %s, %s" % [Suitors.named(key), WHERE.get(s.at, "in town"), _when(s)])


static func _when(s: Dictionary) -> String:
	var from := float(s.hours[0])
	var to := float(s.hours[1])
	if from >= 19.0:
		return "after dark"
	return "from %s to %s" % [WorldTime.clock_text(from), WorldTime.clock_text(fmod(to, 24.0))]


# ---------------------------------------------------------------------- scenes

func _play_scene(key: String, s: Dictionary) -> void:
	if s.is_empty():
		return
	_busy_with = key
	_pause_shop(true)
	var spots := place(s.at, key)
	var extras := {}
	var hired: Array = []
	for who: String in _cast(s.do, key):
		var e := _real(who)
		if e == null:
			e = _hire(who)
			hired.append(e)
			spots[who] = _beside(spots)
		extras[who] = e
	for other: String in bodies:             # nobody stands about listening
		if other != key and not extras.has(other) and bodies[other].global_position.distance_to(spots.them) < 14.0:
			_show(bodies[other], false)
			_going[other] = ""
	_show(bodies[key], true)
	await stage.play(key, bodies[key], s.do, spots, extras)
	for e: Adventurer in hired:
		e.queue_free()
	Romance.see(key, s.id)
	Romance.data().read.erase(s.id)
	if s.id == key + "_8":
		_keepsake(key)
	_busy_with = ""
	_peace = BETWEEN
	_pause_shop(false)
	_things.refresh()
	people.voice.stop()
	SaveGame.save()
	_after(key, s)


## If the night before the Beacon went by without them, the keepsake comes now.
func _keepsake(key: String) -> void:
	var id: StringName = {"juno": &"fogged_bottle", "bastian": &"goat_bell", "cass": &"cart_poem", "thess": &"tuning_fork"}[key]
	if not Romance.person(key).seen.has(key + "_7"):
		stage.give(id)


func _after(key: String, _s: Dictionary) -> void:
	if Romance.partner() == key and int(Romance.data().get("since", -1)) == WorldTime.day() and not _told.has("since"):
		_told["since"] = true
		hosts.toast("You and %s are together." % Suitors.named(key))
	var going := _whereabouts(key, WorldTime.hour())
	if going == "" or player.global_position.distance_to(place(going, key).them) > 20.0:
		_walk_off(key)


## Out of the door and round the corner, then back to their own day.
func _walk_off(key: String) -> void:
	var a: Adventurer = bodies[key]
	var brain := a.get_node("GuideBrain") as GuideBrain
	_busy_with = key
	brain.town = null
	brain.mannered = true
	brain.watch = player
	var out: Array = []
	var from_shop := a.global_position.distance_to(home.stand(0)) < 5.0
	if from_shop:
		out = home.way_in()
		out.reverse()
		out.append(home.lane(1.0))
	else:
		out = [a.global_position + (a.global_position - player.global_position).normalized() * 7.0]
	for p: Vector3 in out:
		await brain.go_to(p)
		if not is_instance_valid(a) or stage.playing:
			_busy_with = "" if _busy_with == key else _busy_with
			if is_instance_valid(a):
				brain.mannered = false
			return
	if from_shop:      # on down the street till nobody sees them go
		brain.town = hosts.town()
		brain.go_to(home.far_lane(1.0))
		await brain.out_of_sight()
		if not is_instance_valid(a) or stage.playing:
			return
		brain.stop()
	brain.mannered = false
	if _busy_with == key:
		_busy_with = ""


func _pause_shop(on: bool) -> void:
	var w := _work()
	if w and "paused" in w:
		w.paused = on


## Everyone else with a line in these steps.
func _cast(steps: Array, key: String) -> Array:
	var out := []
	for l: Array in _lines_in(steps):
		if l[0] != "" and l[0] != key and l[0] != "lily" and not out.has(l[0]):
			out.append(l[0])
	return out


func _lines_in(steps: Array) -> Array:
	var out := []
	Romance._gather(steps, out)
	return out


## Somebody who is already standing there, for scenes that go to them.
func _real(who: String) -> Adventurer:
	match who:
		"maren":
			return _maren()
		"odric":
			return hosts.guide if is_instance_valid(hosts.guide) else null
	return null


## Dorran and Hask step into the shop as themselves; the one in the street
## does not have to be fetched across town for it.
func _hire(who: String) -> Adventurer:
	var i := PeopleRoster.info(who)
	var a: Adventurer = OutpostHosts.ADVENTURER.instantiate()
	a.name = ("Regular_" + who) if PeopleRoster.is_regular(who) else str(i.name)   # their name decides their face
	a.display_name = i.name
	a.class_id = i.cls
	a.sex = i.sex
	a.set_meta("people_key", who)
	a.add_to_group("npcs")
	var brain := GuideBrain.new()
	brain.name = "GuideBrain"
	a.add_child(brain)
	main.add_child(a)
	if PeopleRoster.is_regular(who):
		Wardrobe.regular(a, who)
	return a


func _beside(spots: Dictionary) -> Vector3:
	var to: Vector3 = (spots.lily - spots.them).normalized()
	return spots.them + to.cross(Vector3.UP) * 1.25 + to * 0.15


# --------------------------------------------------------------------- talking

func _talk(key: String) -> void:
	var s := Romance.ready_scene(key)
	if _waiting(key):
		await _play_scene(key, s)
		return
	_busy_with = key
	var a: Adventurer = bodies[key]
	var brain := a.get_node("GuideBrain") as GuideBrain
	brain.stop()
	brain.face_point(player.global_position)
	var L: Script = Romance.LINES[key]
	var p := Romance.person(key)
	var who := Suitors.named(key)
	if int(p.chat_day) != WorldTime.day():
		p.chat_day = WorldTime.day()
		Romance.warm(key, 1.0)
	var line: String = Romance.chat(key)
	if Romance.partner() not in ["", key] and int(p.flirts) >= Romance.FLIRTS and not p.get("heard", false):
		p["heard"] = true
		line = L.HEARD
	while is_inside_tree():
		var opts := ["How are things?"]
		var acts := ["chat"]
		var icons := {}
		if Romance.partner() == key and WorldTime.hour() >= 17.0 and int(Romance.data().get("evening", -1)) != WorldTime.day():
			icons[opts.size()] = ScenePlayer.HEART
			opts.append("Spend the evening with me.")
			acts.append("evening")
		if not _presents(key).is_empty():
			opts.append("I brought you something.")
			acts.append("gift")
		if Romance.can_tell(key):
			icons[opts.size()] = ScenePlayer.HEART
			opts.append("There's something I want to tell you.")
			acts.append("tell")
		if Romance.partner() == key:
			opts.append("I think we should go back to being friends.")
			acts.append("part")
		opts.append("Goodbye.")
		acts.append("bye")
		match acts[await hosts.dialogue.ask(who, line, opts, icons)]:
			"chat":
				line = Romance.chat(key)
			"evening":
				await _evening(key)
				break
			"gift":
				var said := await _give(key)
				if said != "":
					line = said
			"tell":
				await _stage_here(key, L.LATE)
				Romance.commit(key)
				hosts.toast("You and %s are together." % who)
				break
			"part":
				if await hosts.dialogue.ask("", "Do you mean it? It can't be unsaid today.", ["Yes. It's time.", "No. Stay."]) == 0:
					Romance.part(key)
					await _stage_here(key, L.PART)
					break
			"bye":
				break
	_busy_with = ""


## A few lines with the scene camera, right where they stand.
func _stage_here(key: String, steps: Array) -> void:
	var a: Adventurer = bodies[key]
	var d := player.global_position - a.global_position
	d.y = 0.0
	d = d.normalized() if d.length() > 0.2 else -a.global_basis.z
	await stage.play(key, a, steps, {"them": a.global_position, "lily": _down(a.global_position + d * APART)})
	_things.refresh()
	SaveGame.save()


func _evening(key: String) -> void:
	Romance.data()["evening"] = WorldTime.day()
	var all: Array = Romance.LINES[key].EVENINGS
	var n := int(Romance.data().get("evenings", 0))
	Romance.data()["evenings"] = n + 1
	await _stage_here(key, [{"close": true}] + (all[n % all.size()] as Array))
	Romance.warm(key, 3.0)
	var h := WorldTime.hour()
	if h < 22.0:
		WorldTime.advance_to_hour(minf(h + 1.5, 23.0))
	if player.has_node("Health"):
		player.get_node("Health").heal(9999.0)


# -------------------------------------------------------------------- presents

## What she might give: their own flower from her field, one of her potions,
## and the best thing in her bag. [[what, id or bag index, name], ...]
func _presents(key: String) -> Array:
	var out := []
	var herb: String = Suitors.WHO[key].herb
	if Brewing.stored(herb) >= 3:
		out.append(["herb", herb, "A bunch of %s" % str(AlchemyItems.HERBS[herb].name).to_lower()])
	var best := {}
	for i in PlayerData.bag.size():
		var it := PlayerData.item(PlayerData.bag[i].id)
		if it.kind == "quest" or Suitors.ITEMS.has(StringName(PlayerData.bag[i].id)):
			continue
		var kind := "potion" if AlchemyItems.RECIPES.has(str(PlayerData.bag[i].id)) else "thing"
		if not best.has(kind) or int(it.value) > int(best[kind][3]):
			best[kind] = [kind, i, str(it.name), int(it.value)]
	return out + best.values()


func _give(key: String) -> String:
	var L: Script = Romance.LINES[key]
	var p := Romance.person(key)
	if int(p.gift_day) == WorldTime.day():
		return L.GIFT.again
	var list := _presents(key)
	var names := list.map(func(g: Array) -> String: return g[2])
	names.append("Never mind.")
	var pick: int = await hosts.dialogue.ask("", "What will you give %s?" % Suitors.named(key), names)
	if pick >= list.size():
		return ""
	var g: Array = list[pick]
	p.gift_day = WorldTime.day()
	if g[0] == "herb":
		Brewing.stock(g[1], -3)
		Romance.warm(key, PRESENT)
		return L.GIFT.herb
	PlayerData.remove_item(PlayerData.bag[g[1]].id, 1)
	var good: bool = g[0] == "potion" or int(g[3]) >= 60
	Romance.warm(key, PRESENT * (0.8 if good else 0.4))
	return L.GIFT.good if good else L.GIFT.fine


# ------------------------------------------------------------ as one of the customers

## Now and then one of them simply needs a potion.
func _shop_for_something(h: float) -> void:
	var w := _work()
	if w == null or h < 8.0 or h > 19.0 or w.customers.size() > 0 or int(Romance.data().get("order_day", -1)) == WorldTime.day():
		return
	var known: Array = Brewing.known()
	for key: String in _by_turn():
		var wants: Array = (Suitors.WHO[key].orders as Array).filter(func(r: String) -> bool: return known.has(r))
		if not Romance.met(key) or wants.is_empty() or int(Romance.person(key).get("order_day", -9)) > WorldTime.day() - 3:
			continue
		var L: Script = Romance.LINES[key]
		var i: Dictionary = Suitors.ROSTER[key]
		var recipe: String = wants[WorldTime.day() % wants.size()]
		var who := {"name": i.name, "cls": i.cls, "sex": i.sex, "age": i.age, "voice": key, "thrift": 0.4,
			"features": Suitors.WHO[key].features, "needs": L.ORDER, "tale": Romance.chat(key), "thanks": L.THANKS}
		who.merge(L.SHOP)
		var c: Dictionary = w.come_in(who, recipe)
		if c.is_empty():
			return
		Romance.person(key)["order_day"] = WorldTime.day()
		Romance.data()["order_day"] = WorldTime.day()
		_as_themselves(c.body, key)
		_busy_with = key
		_show(bodies[key], false)
		(c.body as Node).tree_exited.connect(func() -> void:
			if _busy_with == key:
				_busy_with = "")
		if w.has_signal("served") and not w.is_connected("served", _served):
			w.connect("served", _served)
		return


func _served(who: String, _recipe: String, quality: int) -> void:
	var key := PeopleRoster.key_for_name(who)
	if Suitors.ROSTER.has(key):
		Romance.warm(key, 1.0 + quality)


func _as_themselves(a: Adventurer, key: String) -> void:
	a.set_meta("people_key", key)
	for n in a.find_children("Armor_*", "Node3D", true, false):
		n.queue_free()
	Suitors.dress(a, key)


# ------------------------------------------------------------- the small things

func _barks() -> void:
	if hosts.dialogue.is_open:
		return
	for key: String in bodies:
		_bark[key] = float(_bark[key]) - 0.8
		var a: Adventurer = bodies[key]
		if not a.visible or float(_bark[key]) > 0.0 or key == _knocking or not Romance.met(key) or a.global_position.distance_to(player.global_position) > 7.0:
			continue
		_bark[key] = BARK_EVERY * randf_range(0.8, 1.5)
		var L: Script = Romance.LINES[key]
		_call(key, (L.BARK_LOVE if Romance.partner() == key and randf() < 0.7 else L.BARK).pick_random())
		return


func _call(key: String, line: String) -> void:
	var a: Adventurer = bodies[key]
	(a.get_node("GuideBrain") as GuideBrain).face_point(player.global_position)
	PeopleHud.bubble(a, line)
	people.voice.say_at(PeopleRoster.display(key), line, a, player)


## Something on the counter, some mornings.
func _morning() -> void:
	var key := Romance.partner()
	if key == "" or int(Romance.data().get("help_day", -1)) >= WorldTime.day() or int(Romance.data().get("since", 0)) >= WorldTime.day():
		return
	Romance.data()["help_day"] = WorldTime.day()
	var helps: Array = Suitors.WHO[key].helps
	var h: Array = helps[WorldTime.day() % helps.size()]
	Brewing.stock(h[0], h[1])
	var what: String = AlchemyItems.HERBS[h[0]].name if AlchemyItems.HERBS.has(h[0]) else PlayerData.item(StringName(h[0])).name
	await get_tree().create_timer(4.0, false).timeout
	if is_inside_tree():
		people.notice.emit("%s left something for you in the shop: %d %s" % [Suitors.named(key), h[1], what])


func on_new_day() -> void:
	_told.clear()
	_morning()


## She is home from beyond, and somebody has been listening for her.
func _welcome() -> void:
	var key := Romance.partner()
	if key == "" or Combat.accord_failing:
		return
	_busy_with = key
	var a: Adventurer = bodies[key]
	var f := -player.global_basis.z
	_show(a, true)
	var brain := a.get_node("GuideBrain") as GuideBrain
	brain.place(_down(player.global_position + f * 9.0))
	for i in 60:
		await get_tree().create_timer(0.5, false).timeout
		if not is_inside_tree() or hosts.dialogue.is_open:
			break
		var to := player.global_position - a.global_position
		if to.length() > 2.4:
			brain.go_to(player.global_position - to.normalized() * 1.6)
			continue
		brain.stop()
		_call(key, Romance.LINES[key].HOME.pick_random())
		Romance.warm(key, 1.0)
		await get_tree().create_timer(6.0, false).timeout
		break
	if _busy_with == key:
		_busy_with = ""
