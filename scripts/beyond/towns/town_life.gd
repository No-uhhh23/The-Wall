class_name BeyondTownLife
extends Node3D
## The three towns in the land beyond: puts each up when the player comes within
## sight of it, wakes its people when they come close, and looks after what a
## town does: its first discovery, its rule on fighting, talk, trade and beds.
##
## beyond.gd: BeyondTownLife.attach(self) once the player is in.
## Tests: -- --no-towns skips it. Looks and shops: TownFolk. Words: TownLines.

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const BUILD := 900.0            # metres from the middle
const FORGET := 1500.0          # and gone again
const WAKE := 130.0
const SLEEP := 190.0
const SEEN := 60.0              # nobody further off than this is drawn
const HIRE := 78.0              # somebody at work is made when you come this close to their place
const BETWEEN := 0.28           # seconds between one person made and the next
const SHADOWS := 22.0           # nor do people further off than this cast one: half of what they cost to draw
const APPRENTICES := 2
const NEAR_TALK := 5.0
const BED_PRICE := 8

var beyond: Node3D
var player: Adventurer
var here := ""                  # the town the player stands in
var bodies := {}                # id -> BeyondTownBody
var _marks := {}                # id -> landmark Node3D
var _named := {}                # id -> Array[Adventurer]
var _walkers := {}              # id -> {i: Adventurer}
var _workers := {}              # id -> [Adventurer or null], one for each place of TownWork
var _walks := {}                # id -> {"from>to": PackedVector3Array}
var _making := false           # somebody is being built, out of sight
var _made := 0                 # ms; nobody new before this
var _busy := false
const FACES := 6
const FACE_LIGHT := {"candlewake": Color(1.0, 0.80, 0.58), "stillreed": Color(1.0, 0.97, 0.80), "nevertide": Color(1.0, 0.88, 0.74)}
var _faces: Array[OmniLight3D] = []
var _lit_who := {}                      # which light -> who it stands before
var _tick := 0.0
var _shade_check := 0
var _hush := 6.0                # seconds before anybody speaks up by themselves again
var _said := {}                 # who -> lines not heard yet
var _shop: ShopMenu
var _fade: ColorRect


static func attach(world: Node3D) -> BeyondTownLife:
	if "--no-towns" in OS.get_cmdline_user_args():
		return null
	var t := BeyondTownLife.new()
	t.name = "Towns"
	t.beyond = world
	t.player = world.get("player")
	world.add_child(t)
	return t


func _ready() -> void:
	TownFolk.register_goods()
	for id: String in BeyondTowns.TOWNS:
		_marks[id] = _mark(id)
	BeyondTowns.events.found.connect(_pin)


## What stands there from the start: the landmark, its places, its peace.
func _mark(id: String) -> Node3D:
	var m := Node3D.new()
	m.name = String(BeyondTowns.TOWNS[id].name)
	m.set_meta("landmark_kind", "town")
	m.set_meta("landmark_name", BeyondTowns.TOWNS[id].name)
	m.set_meta("town_id", id)
	m.set_meta("finds_made", true)       # its finds come with its houses (raise)
	m.add_to_group("beyond_landmarks")
	m.add_to_group("beyond_towns")
	add_child(m)
	m.global_transform = BeyondTowns.frame(id)
	for s: String in TownSpots.SPOTS[id]:
		var k := Marker3D.new()
		k.name = "%s_%s" % [id, s]
		k.add_to_group("town_spots")
		m.add_child(k)
		k.global_transform = BeyondTowns.spot(id, s)
	if BeyondTowns.TOWNS[id].rule != "truce":
		var zone := SafeZone.new()
		zone.name = "Peace"
		zone.monitorable = false
		var cs := CollisionShape3D.new()
		var c := CylinderShape3D.new()
		c.radius = BeyondTowns.PEACE
		c.height = 90.0
		cs.shape = c
		cs.position.y = 30.0
		zone.add_child(cs)
		m.add_child(zone)
	if BeyondTowns.is_found(id):
		_pin(id, m)
	return m


## A mark on the compass and the minimap once a town is known (the map draws its own).
func _pin(id: String, on: Node3D = null) -> void:
	var m: Node3D = on if on else _marks[id]
	m.set_meta("compass_kind", "town")
	m.set_meta("compass_label", BeyondTowns.TOWNS[id].name)
	m.add_to_group("compass_markers")


var _since_arrival := 0.0


func _process(delta: float) -> void:
	_since_arrival += delta
	if not is_instance_valid(player) or not beyond.get("ready_to_play"):
		return
	_hush -= delta
	_tick -= delta
	if _tick <= 0.0:
		_tick = 0.4
		_look_round()
	for id: String in _named:
		_live(id, delta)
	_light_faces(delta)


## A soft light before the faces nearest to you, so that nobody is a shadow with
## a name over it, by night or indoors.
func _light_faces(delta: float) -> void:
	if _faces.is_empty():
		for i in FACES:
			var o := OmniLight3D.new()
			o.name = "Face%d" % i
			o.omni_range = 2.4
			o.omni_attenuation = 0.8
			o.light_specular = 0.1
			o.light_energy = 0.0
			o.visible = false
			add_child(o)
			_faces.append(o)
	if _tick == 0.4:                        # just looked round
		var cam := get_viewport().get_camera_3d()
		var p := cam.global_position if cam else player.global_position
		var near: Array = []
		for id: String in _named:
			for a: Variant in _named[id] + _walkers[id].values() + _workers.get(id, []):
				if is_instance_valid(a) and a.visible and a.global_position.distance_squared_to(p) < 196.0:
					near.append(a)
		near.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.global_position.distance_squared_to(p) < b.global_position.distance_squared_to(p))
		near.resize(mini(near.size(), FACES))
		for i in FACES:                     # whoever has one keeps it
			if near.has(_lit_who.get(i)):
				near.erase(_lit_who[i])
			else:
				_lit_who.erase(i)
		for i in FACES:
			if not _lit_who.has(i) and not near.is_empty() and _faces[i].light_energy < 0.02:
				_lit_who[i] = near.pop_front()
	var want := lerpf(0.35, 1.0, WorldTime.night_amount())
	for i in FACES:
		var o := _faces[i]
		var who: Variant = _lit_who.get(i)
		var on := is_instance_valid(who)
		o.light_energy = move_toward(o.light_energy, want if on else 0.0, delta * 1.5)
		o.visible = o.light_energy > 0.01
		if on:
			var a := who as Adventurer
			o.light_color = FACE_LIGHT.get(here, Color(1, 0.86, 0.7))
			o.global_position = a.global_position + Vector3(0, 1.75, 0) - a.global_basis.z


func _look_round() -> void:
	var p := player.global_position
	var now := BeyondTowns.town_at(p, BeyondTowns.PEACE)
	if now != here:
		here = now
		if now != "" and bodies.has(now):
			_arrive(now)
		elif now != "":
			here = ""                       # not standing yet: ask again
	for id: String in _marks:
		var d := (_marks[id] as Node3D).global_position.distance_to(p)
		if bodies.has(id):
			var up: bool = bodies[id].ready_to_use
			if d > FORGET and up:
				_sleep(id)
				bodies[id].queue_free()
				bodies.erase(id)
			elif d < WAKE and up and not _named.has(id):
				_wake(id)
			elif d > SLEEP and _named.has(id):
				_sleep(id)
			elif _named.has(id):
				_shift(id)
		elif d < BUILD and not _busy and (_since_arrival > 2.5 or d < 200.0):      # the land round you comes up first
			raise(id)


## Puts a town up. Tests call it themselves.
func raise(id: String) -> void:
	_busy = true
	var t := BeyondTowns.make(id)
	bodies[id] = t
	add_child(t)
	t.global_transform = BeyondTowns.frame(id)
	t.watcher = player
	await t.build()
	if not is_inside_tree():      # the land was left meanwhile
		return
	await get_tree().physics_frame
	if is_instance_valid(t) and t.is_inside_tree():
		await PlaceFinds.fill(t, TownFinds.spots(id), {"gently": true})
	_busy = false


# ------------------------------------------------------------------ finding it

func _arrive(id: String) -> void:
	var t: Dictionary = BeyondTowns.TOWNS[id]
	if BeyondTowns.mark_found(id):
		var s := get_node_or_null("/root/Secrets")
		if s:
			s.banner("A town beyond the Wall", t.name, _first_words(id))
		UiSfx.play("open")
	elif beyond.has_method("_flash"):
		beyond._flash(t.name)
	if t.rule == "still":
		_hush = 12.0


func _first_words(id: String) -> String:
	return {
		"stillreed": "The town that makes no sound. Put your steel away, and walk softly.",
		"candlewake": "The town that never sleeps. Steel may be drawn here, but never on a person.",
		"nevertide": "A fleet aground in a desert. Duels are fought in the Sand Ring, and nowhere else.",
	}[id]


# ------------------------------------------------------------------ the people

func _wake(id: String) -> void:
	_named[id] = []
	_walkers[id] = {}
	_workers[id] = []
	var here: Array = _named[id]
	if not _walks.has(id):                # on a worker: a large file, it held the picture for 70 ms at every town
		var got := []
		await Pace.on_worker(BeyondTownLife._read_walks.bind(id, got), "town: ways")
		if not got.is_empty():
			_walks[id] = got[0]
		if not is_same(_named.get(id), here):
			return
	for key: String in BeyondTowns.TOWNS[id].people:
		await get_tree().create_timer(BETWEEN).timeout
		if not is_same(_named.get(id), here):
			return
		var a := TownFolk.named(id, key)
		add_child(a)
		_go_home(a)
		if not await _made_whole(a, func() -> bool: return is_same(_named.get(id), here)):
			return
		here.append(a)
		_talk_spot(a)
		_indoors(id, a)
		_watch(id, a)
	_bed(id)
	_to_work(id)


## Waits its turn (one person at a time), then builds them out of sight. False, and nobody there, once their town sleeps.
func _made_whole(a: Adventurer, still: Callable) -> bool:
	a.visible = false
	a.process_mode = Node.PROCESS_MODE_DISABLED
	while _making and is_inside_tree():
		await get_tree().process_frame
	_making = true
	var whole: bool = is_inside_tree() and still.call() and await TownFolk.make(a)
	_making = false
	if whole and still.call():
		return true
	if is_instance_valid(a):
		a.queue_free()
	return false


func _sleep(id: String) -> void:
	for a: Variant in _named.get(id, []) + _walkers.get(id, {}).values() + _workers.get(id, []):
		if is_instance_valid(a):
			a.queue_free()
	_named.erase(id)
	_walkers.erase(id)
	_workers.erase(id)
	var bed := get_node_or_null("Bed_" + id)
	if bed:
		bed.queue_free()


## To the place where this person is always found.
func _go_home(a: Adventurer) -> void:
	var t := BeyondTowns.spot(a.get_meta("town_id"), a.get_meta("person"))
	a.global_transform = Transform3D(t.basis, t.origin + Vector3(0, 0.05, 0))
	a.set_meta("post", t)


## As many people about as the hour asks for.
func _shift(id: String) -> void:
	if not _walks.has(id):
		return
	var w: Dictionary = TownFolk.WALKERS[id]
	var want: int = w.night if WorldTime.night_amount() > 0.45 else w.n
	if id == "nevertide" and BeyondTowns.state(id) == "sea":
		want = w.n                          # nobody is afraid of the water any more
	var all: Dictionary = _walkers[id]
	for i in int(w.n) + APPRENTICES:
		if i >= w.n:                        # the young ones, in bed by night
			want = 0 if WorldTime.night_amount() > 0.45 else 99
		if i < want and not all.has(i) and _workers.has(id) and not _making and _made < Time.get_ticks_msec():
			var from := _any_stop(id, "")
			if from == "":
				return
			var a := TownFolk.walker(id, i) if i < w.n else TownFolk.apprentice(id, i)
			add_child(a)
			var at: Vector3 = _stops(id)[from]
			a.global_position = BeyondTowns.frame(id) * at + Vector3(0, 0.05, 0)
			a.set_meta("stop", from)
			a.set_meta("wait", randf_range(0.0, 6.0))
			if not await _made_whole(a, func() -> bool: return is_same(_walkers.get(id), all) and not all.has(i)):
				return
			TownWork.load_up(a, i)
			all[i] = a
			_made = Time.get_ticks_msec() + int(BETWEEN * 1000.0)
			_watch(id, a)
			return                          # one at a time
		if i >= want and all.has(i):
			# Gone in once nobody is looking.
			var a: Adventurer = all[i]
			var cam := get_viewport().get_camera_3d()
			if cam == null or not cam.is_position_in_frustum(a.global_position + Vector3.UP) or cam.global_position.distance_to(a.global_position) > 45.0:
				a.queue_free()
				all.erase(i)


func _live(id: String, delta: float) -> void:
	var p := player.global_position
	for a: Adventurer in _named[id]:
		if a.get_meta("quest_held", false):
			continue
		var key: String = a.get_meta("person")
		if key == "osk":
			_osk(a)
		var to := p - a.global_position
		var d := Vector2(to.x, to.z).length()
		if d > 40.0:
			continue
		var post: Transform3D = a.get_meta("post")
		var off := post.origin - a.global_position
		off.y = 0.0
		if off.length() > 0.6 and d > 2.0:   # pushed, or a quest has let them go somewhere else
			a.nav_goal = post.origin
			a.move_intent = off.normalized() * minf(1.0, off.length())
			a.face_dir = Vector3.ZERO
			continue
		a.move_intent = Vector3.ZERO
		a.face_dir = Vector3(to.x, 0, to.z) if d < NEAR_TALK and absf(to.y) < 2.5 else -post.basis.z
		if d < NEAR_TALK and _hush <= 0.0 and absf(to.y) < 2.0 and not BeyondTowns.talk_hooks.has(key) and not _shop_open():
			_hush = randf_range(35.0, 70.0)
			_say(a, _small_talk(id, key, randf() < 0.45))
	var t := Time.get_ticks_msec() * 0.001
	var eye := get_viewport().get_camera_3d()
	var from := eye.global_position if eye else p
	for a: Adventurer in _walkers[id].values():
		_walk(id, a, delta)
		if a.has_meta("held"):
			_work(a, t, from, Vector3.INF)
	for a: Variant in _workers[id]:
		if a != null:
			_work(a, t, from, p + Vector3.UP * 1.5 if a.global_position.distance_squared_to(p) < 16.0 else Vector3.INF)
	var who: Array = _named[id] + _walkers[id].values() + _workers[id]
	for i in mini(2, who.size()):               # two a frame
		_shade_check += 1
		var a: Variant = who[_shade_check % who.size()]
		if a != null:
			_watch(id, a)
			if a.visible:
				_shade(a, from)
				_pause(a, eye)


## Their hands move when their body does (CharacterLook skips frames for those
## further off, and more for those out of the picture).
func _work(a: Adventurer, t: float, from: Vector3, look_to: Vector3) -> void:
	if a.visible and a.look and a.look.anim_frame and a.look.process_mode != Node.PROCESS_MODE_DISABLED and a.global_position.distance_squared_to(from) < 2500.0:
		TownWork.act(a, t, look_to)


## Who is too far off to make out, or behind a shut door, isn't drawn and costs
## nothing; walkers go on along their way all the same (_walk).
func _watch(id: String, a: Adventurer) -> void:
	if a.get_meta("quest_held", false) and not a.get_meta("gone", false):
		_show(a, true)
		if a.look:
			a.look.process_mode = Node.PROCESS_MODE_INHERIT
		return
	var eye := get_viewport().get_camera_3d()
	var d := a.global_position.distance_to(eye.global_position if eye else player.global_position)
	var room: String = a.get_meta("room", "")
	_show(a, d < SEEN + (3.0 if a.visible else 0.0) and not a.get_meta("gone", false) and not (room != "" and bodies.has(id) and bodies[id].is_shut_away(room)))


## Whoever is behind you holds still until you turn round: nobody sees them breathe.
func _pause(a: Adventurer, eye: Camera3D) -> void:
	if a.look == null or eye == null:
		return
	var to := a.global_position + Vector3.UP - eye.global_position
	var off: bool = to.length_squared() > 64.0 and to.normalized().dot(-eye.global_basis.z) < 0.35 and not a.get_meta("quest_held", false)
	var mode := Node.PROCESS_MODE_DISABLED if off else Node.PROCESS_MODE_INHERIT
	if a.look.process_mode != mode:
		a.look.process_mode = mode


func _show(a: Adventurer, on: bool) -> void:
	if on == a.visible:
		return
	a.visible = on
	a.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED


## Somebody whose place is in a room, under its roof, goes with that room.
func _indoors(id: String, a: Adventurer) -> void:
	var room: String = bodies[id].room_at(a.global_position) if bodies.has(id) else ""
	if room == "":
		return
	var up := PhysicsRayQueryParameters3D.create(a.global_position + Vector3.UP * 2.0, a.global_position + Vector3.UP * 14.0, 1, [a.get_rid()])
	if not get_world_3d().direct_space_state.intersect_ray(up).is_empty():
		a.set_meta("room", room)


func _shade(a: Adventurer, from: Vector3) -> void:
	var d := a.global_position.distance_to(from)
	var on := d < SHADOWS + (3.0 if a.get_meta("shaded", true) else 0.0)
	if on == a.get_meta("shaded", true):
		return
	a.set_meta("shaded", on)
	if on:
		for g: Variant in a.get_meta("casters", []):
			if is_instance_valid(g):
				(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		return
	var casters := a.find_children("*", "GeometryInstance3D", true, false).filter(
		func(g: GeometryInstance3D) -> bool: return g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
	a.set_meta("casters", casters)
	for g: GeometryInstance3D in casters:
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Somebody at every place of work, a few of them after dark. One by one, the
## nearest first.
func _to_work(id: String) -> void:
	var jobs := TownWork.places(bodies[id].plan)
	var all: Array = _workers[id]
	all.resize(jobs.size())
	while is_same(_workers.get(id), all) and is_inside_tree():
		var night := WorldTime.night_amount() > 0.45 and not (id == "nevertide" and BeyondTowns.state(id) == "sea")
		var frame := BeyondTowns.frame(id)
		var near := -1
		var least := INF
		for i in jobs.size():
			var wanted: bool = not night or TownWork.BY_NIGHT[id].has(jobs[i][0])
			var at: Vector3 = frame * (jobs[i][1] as Transform3D).origin
			if wanted and all[i] == null:
				var d := at.distance_squared_to(player.global_position)
				if d < minf(least, HIRE * HIRE):
					least = d
					near = i
			elif not wanted and all[i] != null:
				var cam := get_viewport().get_camera_3d()    # gone in once nobody is looking
				if cam == null or not cam.is_position_in_frustum(at + Vector3.UP) or cam.global_position.distance_to(at) > 45.0:
					all[i].queue_free()
					all[i] = null
		if near >= 0:
			var a := TownFolk.worker(id, near, jobs[near][0])
			add_child(a)
			a.global_transform = frame * (jobs[near][1] as Transform3D)
			if not await _made_whole(a, func() -> bool: return is_same(_workers.get(id), all)):
				return
			TownWork.begin(a, jobs[near][0], frame * (jobs[near][1] as Transform3D), near)
			all[near] = a
			_made = Time.get_ticks_msec() + int(BETWEEN * 1000.0)
			_watch(id, a)
		await get_tree().create_timer(BETWEEN * 2.0 if near >= 0 else 0.7).timeout      # the others come in between (_shift)


## Osk leaves his place empty when a story takes him away (Journey flag).
func _osk(a: Adventurer) -> void:
	var gone: bool = get_node("/root/Journey").flags.has("wake_osk_gone")
	if gone != a.get_meta("gone", false):
		a.set_meta("gone", gone)
		a.collision_layer = 0 if gone else 1 | Adventurer.PERSON
		_watch("candlewake", a)


# ---- walking about

static func _read_walks(id: String, got: Array) -> void:
	var out := {}
	var all: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://scripts/beyond/towns/town_walks.json"))
	for k: String in all.get(id, {}):
		var pts := PackedVector3Array()
		var v: Array = all[id][k]
		for i in range(0, v.size(), 3):
			pts.append(Vector3(v[i], v[i + 1], v[i + 2]))
		out[k] = pts
		var ends := k.split(">")
		var back := pts.duplicate()
		back.reverse()
		out[ends[1] + ">" + ends[0]] = back
	got.append(out)


func _stops(id: String) -> Dictionary:
	var out := {}
	for k: String in _walks[id]:
		out[k.get_slice(">", 0)] = _walks[id][k][0]
	return out


## A place to go where nobody else is or is going.
func _any_stop(id: String, but: String) -> String:
	var free := _stops(id).keys()
	free.erase(but)
	for a: Adventurer in _walkers[id].values():
		free.erase(a.get_meta("stop", ""))
	return free.pick_random() if not free.is_empty() else ""


func _walk(id: String, a: Adventurer, delta: float) -> void:
	if a.get_meta("quest_held", false):
		return
	if id == "stillreed" and a.global_position.y < BeyondTowns.frame(id).origin.y - 3.2:    # jostled off a walk: back where they came from
		a.velocity = Vector3.ZERO
		a.global_position = BeyondTowns.frame(id) * (_stops(id)[a.get_meta("stop")] as Vector3) + Vector3(0, 0.05, 0)
		a.set_meta("way", PackedVector3Array())
		a.set_meta("wait", 3.0)
	var wait: float = a.get_meta("wait", 0.0)
	if wait > 0.0:
		a.set_meta("wait", wait - delta)
		a.move_intent = Vector3.ZERO
		var to := player.global_position - a.global_position
		a.face_dir = Vector3(to.x, 0, to.z) if to.length() < 3.5 else a.get_meta("look", Vector3.ZERO)
		return
	a.face_dir = Vector3.ZERO
	var way: PackedVector3Array = a.get_meta("way", PackedVector3Array())
	var n: int = a.get_meta("leg", 0)
	if n >= way.size():
		var from: String = a.get_meta("stop")
		var to := _any_stop(id, from)
		if to == "" or not _walks[id].has(from + ">" + to):
			a.set_meta("wait", 5.0)
			return
		a.set_meta("way", _walks[id][from + ">" + to])
		a.set_meta("leg", 1)
		a.set_meta("stop", to)
		return
	var goal := BeyondTowns.frame(id) * way[n]
	if not a.visible:                       # nobody sees them: straight along, without a step
		a.global_position = a.global_position.move_toward(goal + Vector3(0, 0.05, 0), a.walk_speed * delta)
	var go := goal - a.global_position
	go.y = 0.0
	if go.length() < 0.45:
		a.set_meta("leg", n + 1)
		if n + 1 >= way.size():
			a.set_meta("wait", randf_range(6.0, 22.0))
			a.set_meta("look", Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)))
		return
	# Makes room for the player.
	var me := player.global_position - a.global_position
	me.y = 0.0
	if me.length() < 1.1 and me.dot(go) > 0.0:
		a.move_intent = Vector3.ZERO
		return
	a.nav_goal = goal
	a.move_intent = go.normalized()


# ------------------------------------------------------------- talk and trade

func _talk_spot(a: Adventurer) -> void:
	var town: String = a.get_meta("town_id")
	var key: String = a.get_meta("person")
	var trade: String = BeyondTowns.TOWNS[town].people[key][3]
	var s := SecretSpot.new()
	s.name = "Talk"
	s.radius = 3.4 if trade != "" else 2.6      # over a counter
	s.position.y = 1.0
	var first := _first_name(a.display_name)
	s.text = func() -> String:
		if BeyondTowns.talk_hooks.has(key) or a.get_meta("quest_held", false) or _shop_open():
			return ""
		return ("Trade with " if trade != "" else "Speak with ") + first
	s.action = func() -> void:
		if trade != "":
			_trade(town, key, a)
		else:
			_hush = 25.0
			_say(a, _small_talk(town, key, false))
	a.add_child(s)


## "Wakewarden Edda Brand" -> "Edda": the last name goes, and so does a title.
static func _first_name(full: String) -> String:
	var w := Array(full.split(" "))
	if w[0] in ["Sister", "Brother", "Vigil", "Reedmother", "Wakewarden", "Captain"]:
		w.pop_front()
	return w[0] if w.size() > 1 or full == "Nine" else full


func _small_talk(town: String, key: String, passing: bool) -> String:
	if passing:
		return TownLines.PASSING[town].pick_random()
	var lines := TownLines.of(town, key, "night" if WorldTime.night_amount() > 0.45 else "day")
	return "" if lines.is_empty() else _next(town + key, lines)


## Through all of somebody's lines before any comes twice.
func _next(who: String, lines: Array) -> String:
	var left: Array = _said.get(who, [])
	left = left.filter(func(l: String) -> bool: return l in lines)
	if left.is_empty():
		left = lines.duplicate()
		left.shuffle()
	_said[who] = left
	return left.pop_back()


func _say(a: Adventurer, line: String) -> void:
	if line == "":
		return
	PeopleHud.bubble(a, line, 2.0 + line.length() * 0.055)
	var people := get_node_or_null("/root/People")
	if people:
		people.voice.say_at(a.display_name, line, a, player)


func _shop_open() -> bool:
	return is_instance_valid(_shop) and _shop.is_open


func _trade(town: String, key: String, a: Adventurer) -> void:
	if _shop == null:
		_shop = ShopMenu.new()
		_shop.name = "ShopMenu"
		add_child(_shop)
	var s := TownFolk.shop(town, key)
	_hush = 30.0
	_say(a, s.greeting)
	await _shop.trade(s)


# ------------------------------------------------------------------------ beds

## The inn's guests sleep where its door lets them in.
func _bed(id: String) -> void:
	var s := SecretSpot.new()
	s.name = "Bed_" + id
	s.radius = 1.7
	s.text = func() -> String:
		if _shop_open() or (WorldTime.night_amount() < 0.05 and not _hurt()):
			return ""
		return "Take a bed until morning  (%d gold)" % BED_PRICE
	s.action = func() -> void: _rest()
	add_child(s)
	s.global_position = BeyondTowns.spot(id, "inn").origin + Vector3(0, 0.9, 0)


func _hurt() -> bool:
	var h := Combat.health_of(player)
	return h != null and h.health < h.max_health


func _rest() -> void:
	if PlayerData.gold < BED_PRICE:
		get_node("/root/Secrets").notice("A bed is %d gold." % BED_PRICE)
		return
	PlayerData.add_gold(-BED_PRICE)
	if _fade == null:
		_fade = Blackout.sheet(self, Color(0.01, 0.01, 0.015, 0.0))
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, 0.9)
	await tw.finished
	# Not SaveGame.nights_slept: that saves the game, and nothing is saved beyond the Wall.
	WorldTime.sleep_until_morning()
	var h := Combat.health_of(player)
	if h:
		h.health = h.max_health
	await get_tree().create_timer(0.7).timeout
	tw = create_tween()
	tw.tween_property(_fade, "color:a", 0.0, 1.4)
