extends Node3D
## The towns' questlines on their feet, a part of quest_beyond.gd: people who
## have something to say (offers, turn-ins, rounds of the town, a word after it
## is over) and the kinds of step only these stories use:
##   round  hear several people in any order, or talk them round
##   hush   find things without being heard (a bar that fills with noise)
##   tones  listen to a tune and play it back on four reeds
##   dark   light things one after another; between lights the dark has hold of you
##   tide   swim up through a sea with no water in it and catch what drifts by
##   duel   one person, one ring, as often as it takes
##   stage  a scene: people come together, something large happens
## Nothing here can fail for good or kill you: it puts you back where you began
## and keeps what you had done.

const Tales := preload("res://scripts/quests/towns/town_tales.gd")
const Sounds := preload("res://scripts/quests/towns/town_sounds.gd")
const Shows := preload("res://scripts/quests/towns/town_shows.gd")
const Meter := preload("res://scripts/quests/towns/town_meter.gd")
const Props := preload("res://scripts/quests/quest_props.gd")

const TALK := 3.2
const LIT := 9.0             # metres a ring lamp holds the dark off
const REED_COLORS := [Color(0.35, 1.0, 0.62), Color(0.45, 0.85, 1.0), Color(0.95, 0.9, 0.45), Color(1.0, 0.6, 0.75)]
## Who comes to a finale besides the one who asked: [person, right, forward] from the spot.
const CROWD := {
	"candle_bright": [["edda", -2.2, 3.0], ["hob", 2.4, 2.6], ["petra", 4.4, 1.2], ["pike", -4.4, 1.6], ["mirren", 3.6, 4.2], ["lumen", -3.4, 4.6], ["osk", 0.6, 5.0]],
	"candle_lit": [["edda", -1.6, 2.6], ["pike", 3.4, 1.4], ["lumen", -3.6, 1.6]],
	"candle_out": [["edda", -2.4, 2.4], ["hob", 3.2, 1.8], ["petra", 4.6, 3.0], ["pike", -4.4, 2.6], ["lumen", 2.0, 4.4]],
	"tide_stays": [], "tide_leaves": [["ysabeau", -2.4, -2.0], ["tobias", 2.6, -2.4], ["barnaby", 4.2, -1.0]],
	"lighthouse": [["ysabeau", -1.8, 1.6]],
	"hark_answers": [["hesk", 2.6, 2.4], ["tilly", -2.8, 2.0]], "hark_leaves": [["tilly", 2.6, 0.8], ["hesk", -3.0, 1.0]], "hark_looks": [],
}

var q: Node3D                # quest_beyond.gd
var uses := {}               # person key -> what E does near them
var meter: CanvasLayer
var shows: Node3D

var _signs := {}             # person key -> Label3D
var _no := {}                # people you turned down, until you walk away
var _held := {}              # person key -> where they were
var _step: Array = []       # what stands by your own door in Candlewake
var _claimed := {}           # talk hooks that are ours
var _t := 0.0
var _floating := false       # the night tide has your weight
var _eye: Camera3D           # looks them in the face while you choose
var _eye_from: Camera3D
var _put_by := {}            # what was on the screen before it -> where it belongs
var _lamp: OmniLight3D       # the light you carry in the dark


func _ready() -> void:
	meter = Meter.new()
	add_child(meter)
	shows = Shows.new()
	shows.side = self
	add_child(shows)


func _exit_tree() -> void:
	for key in _claimed:
		BeyondTowns.talk_hooks.erase(key)
	_weight(false)
	_step_back()


# -------------------------------------------------------------------- people

func _process(delta: float) -> void:
	if q == null or not is_instance_valid(q.player):
		return
	for key in _held:
		_keep(key)
	SkillBar.keep_clear(_signs.values(), delta)
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.25
	var here := BeyondTowns.town_at(q.player.global_position, 120.0)
	for key in _signs.keys():
		if Tales.town_of(key) != here:
			_unsign(key)
	for key in _claimed.keys():
		if Tales.town_of(key) != here:
			_let_go(key)
	_own_step(here)
	if here == "":
		return
	for key: String in BeyondTowns.TOWNS[here].people:
		var who := BeyondTowns.person(here, key)
		if who == null or _left(key, who):
			_let_go(key)
			_unsign(key)
			continue
		if _no.has(key) and who.global_position.distance_to(q.player.global_position) > 14.0:
			_no.erase(key)
		var b := {} if _no.has(key) or Combat.is_dead(who) else business(key)
		if b.is_empty():
			_let_go(key)
			_unsign(key)
			continue
		_claimed[key] = true
		if not BeyondTowns.talk_hooks.has(key):
			BeyondTowns.talk_hooks[key] = func(_who = null, _you = null) -> void: pass
		uses[key] = {"at": who.global_position, "who": who, "r": TALK, "text": b.text, "run": b.run, "on": func() -> bool: return true}
		_sign(key, who, b.get("sign", ""))


## Gone from the town for good, because of how a story ended.
func _left(key: String, who: Node3D) -> bool:
	if key != "osk" or not Journey.flags.get("wake_osk_gone", false):
		return false
	who.visible = false
	who.process_mode = Node.PROCESS_MODE_DISABLED
	who.remove_from_group("npcs")
	return true


func _let_go(key: String) -> void:
	uses.erase(key)
	if _claimed.erase(key):
		BeyondTowns.talk_hooks.erase(key)


## What there is to settle with somebody: {text, run, sign}, or nothing.
func business(key: String) -> Dictionary:
	for id in SideQuests.active():
		var st := SideQuests.step(id)
		if not SideQuests.def(id).has("town"):
			continue
		if st.get("kind", "") == "talk" and st.npc == key:
			return {"text": "%s   ◇" % st.text, "run": _turn_in.bind(id, key), "sign": "?"}
		if st.get("kind", "") == "round":
			for i in st.people.size():
				if st.people[i].npc == key and not i in SideQuests.state(id).found:
					return {"text": "Talk to %s   ◇" % Tales.short(key), "run": _hear.bind(id, st, i), "sign": "?"}
	var offer := SideQuests.town_offer(key)
	if offer != &"":
		return {"text": "%s has something to ask you   ◇" % Tales.short(key), "run": _offer.bind(offer, key), "sign": "!"}
	var words := Tales.after(key)
	if words != "" and int(SideQuests.book().get("told", {}).get(key, -1)) < WorldTime.day():
		return {"text": "Talk to %s" % Tales.short(key), "run": _after.bind(key, words)}
	return {}


func _say(lines: Array) -> void:
	await q.dialogue.say(Tales.said(lines))


func _ask(who: String, text: String, options: Array) -> int:
	return await q.dialogue.ask(Tales.speaker(who), text, options)


func _face(key: String) -> void:
	var a := BeyondTowns.person(Tales.town_of(key), key)
	if a:
		q.face(a, q.player.global_position)


## A choice that matters is asked face to face: over your shoulder, with their
## face above the text box, a soft light on it, and nothing else on the screen.
func _close_up(key: String) -> void:
	var a := BeyondTowns.person(Tales.town_of(key), key)
	var from := get_viewport().get_camera_3d()
	if a == null or from == null or is_instance_valid(_eye):
		return
	var head := a.global_position + Vector3(0, 1.42, 0)
	var rig := a.find_children("*", "Skeleton3D", true, false)
	for sk: Skeleton3D in rig:
		var b := maxi(sk.find_bone("Head"), sk.find_bone("J_Bip_C_Head"))
		if b >= 0:
			head = sk.global_transform * sk.get_bone_global_pose(b).origin
			break
	var d: Vector3 = q.player.global_position - a.global_position
	d.y = 0.0
	d = d.normalized() if d.length() > 0.1 else a.global_basis.z
	var side: Vector3 = d.cross(Vector3.UP)
	var space: PhysicsDirectSpaceState3D = q.player.get_world_3d().direct_space_state
	var best := head + d * 1.6
	var far := 0.0
	for turn: float in [0.5, -0.5, 0.75, -0.75, 0.3, -0.3, 1.1, -1.1]:
		var way := (d + side * turn).normalized()
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(head, head + way * 2.3, 1, [q.player.get_rid()]))
		var n: float = 2.0 if hit.is_empty() else head.distance_to(hit.position) - 0.3
		if n > far + 0.2:
			far = n
			best = head + way * n + Vector3(0, 0.05, 0)
	if far < 0.8:
		return                                 # no room: the usual view will do
	q.face(q.player, a.global_position)
	if q.player.look:
		q.player.look.visible = false
	for l: CanvasLayer in get_tree().root.find_children("*", "CanvasLayer", true, false):
		if l != q.dialogue and l.visible:      # moved, not hidden: some decide every frame whether they show
			_put_by[l] = l.offset
			l.offset = Vector2(0, 100000)
	for l: Label3D in a.find_children("*", "Label3D", true, false):
		_put_by[l] = l.layers
		l.layers = 0
	_eye = Camera3D.new()
	_eye.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_eye.attributes = from.attributes
	_eye.environment = from.environment
	_eye.near = 0.05
	_eye.far = from.far
	_eye.fov = from.fov
	add_child(_eye)
	_eye.global_transform = from.global_transform
	_eye.make_current()
	_eye_from = from
	var glow := OmniLight3D.new()              # on the face, from beside the camera
	glow.light_color = Color(1.0, 0.93, 0.82)
	glow.omni_range = 3.2
	glow.light_energy = 0.0
	glow.light_specular = 0.2
	_eye.add_child(glow)
	glow.position = Vector3(-0.5, 0.45, -0.5)
	glow.create_tween().tween_property(glow, "light_energy", 0.9 if WorldTime.night_amount() > 0.3 else 0.45, 0.8)
	var to := Transform3D(Basis(), best).looking_at(head - Vector3(0, 0.42, 0))
	var t := _eye.create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.tween_property(_eye, "global_transform", to, 0.8)
	t.tween_property(_eye, "fov", 42.0, 0.8)


func _step_back() -> void:
	if is_instance_valid(_eye):
		if is_instance_valid(_eye_from):
			_eye_from.make_current()
		_eye.queue_free()
		if q.player.look:
			q.player.look.visible = true
	_eye = null
	for l: Variant in _put_by:
		if is_instance_valid(l):
			l.set("offset" if l is CanvasLayer else "layers", _put_by[l])
	_put_by.clear()


func _offer(id: StringName, key: String) -> void:
	_face(key)
	var d := SideQuests.def(id)
	await _say(d.offer)
	if await _ask(key, d.ask, [d.yes, d.no]) == 0:
		SideQuests.accept(id)
		await _say(d.get("yes_lines", []))
	else:
		_no[key] = true
		await _say(d.get("no_lines", []))


func _turn_in(id: StringName, key: String) -> void:
	_face(key)
	var st := SideQuests.step(id)
	if st.has("options"):
		_close_up(key)
	await _say(st.get("lines", []))
	var o := {}
	if st.has("options"):
		o = st.options[await _ask(key, st.get("ask", "..."), st.options.map(func(x): return x.text))]
		await _say(o.get("lines", []))
	_step_back()
	SideQuests.complete_step(id, o)


## One of the people in a round. Some must be talked into it: an answer that
## isn't `ok` leaves them to be asked again.
func _hear(id: StringName, st: Dictionary, i: int) -> void:
	var p: Dictionary = st.people[i]
	_face(p.npc)
	await _say(p.get("lines", []))
	if p.has("options"):
		var o: Dictionary = p.options[await _ask(p.npc, p.get("ask", "..."), p.options.map(func(x): return x.text))]
		await _say(o.get("lines", []))
		if p.options.any(func(x): return x.has("ok")) and not o.get("ok", false):
			_no[p.npc] = true
			return
	if SideQuests.progress(id, i):
		SideQuests.complete_step(id)


func _after(key: String, words: String) -> void:
	_face(key)
	var book: Dictionary = SideQuests.book()
	if not book.has("told"):
		book["told"] = {}
	book.told[key] = WorldTime.day()
	await _say([[key, words]])


func _sign(key: String, who: Node3D, mark: String) -> void:
	if mark == "":
		_unsign(key)
		return
	if not _signs.has(key):
		var l := Label3D.new()
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.font_size = 96
		l.pixel_size = 0.005
		l.outline_size = 22
		l.modulate = Color(1.0, 0.84, 0.4)
		l.outline_modulate = Color(0.2, 0.1, 0.03)
		l.visibility_range_end = 60.0
		add_child(l)
		_signs[key] = l
	_signs[key].text = mark
	_signs[key].visible = not QuestCorner.hidden()
	_signs[key].global_position = who.global_position + Vector3(0, 2.55, 0)


func _unsign(key: String) -> void:
	if _signs.has(key):
		_signs[key].queue_free()
		_signs.erase(key)


## Borrows a townsperson for a scene. Their own habits rest while the meta is there.
func hold(key: String, at: Vector3, toward: Vector3) -> Node3D:
	var a := BeyondTowns.person(Tales.town_of(key), key)
	if a == null or _left(key, a):
		return null
	if not _held.has(key):
		_held[key] = {"home": a.global_transform}
	a.set_meta("quest_held", true)
	_held[key].at = at
	_held[key].toward = toward
	a.global_position = at
	a.velocity = Vector3.ZERO
	q.face(a, toward)
	return a


func _keep(key: String) -> void:
	var a := BeyondTowns.person(Tales.town_of(key), key)
	if a == null or Combat.duel_of(a):
		return
	a.move_intent = Vector3.ZERO
	if a.global_position.distance_to(_held[key].at) > 0.8:
		a.global_position = _held[key].at
		q.face(a, _held[key].toward)


func release(key: String) -> void:
	if not _held.has(key):
		return
	var a := BeyondTowns.person(Tales.town_of(key), key)
	if a:
		a.global_transform = _held[key].home
		a.remove_meta("quest_held")
	_held.erase(key)


# -------------------------------------------------------------------- places

## A step's place in a town: a named spot, and metres right and forward of it.
func place(site: Dictionary) -> Transform3D:
	var t := BeyondTowns.spot(site.town, site.spot)
	var off: Vector2 = site.get("off", Vector2.ZERO)
	if off != Vector2.ZERO:
		var p := t * Vector3(off.x, 0, off.y)
		var xz: Vector2 = q.gen.find_flat(Vector2(p.x, p.z), 16.0, 1.0)
		t.origin = Vector3(xz.x, q.gen.height_at(xz.x, xz.y), xz.y)
	return t


## Somebody's place now, for the marker.
func where(key: String) -> Vector3:
	var town := Tales.town_of(key)
	var a := BeyondTowns.person(town, key)
	return a.global_position if a else BeyondTowns.spot(town, key).origin


## Where the marker should point for a step that is all talk.
func marker(id: StringName, st: Dictionary) -> Array:
	if st.kind == "talk":
		return [where(st.npc), Tales.full(st.npc)]
	var best := Vector3.INF
	var label := ""
	for i in st.people.size():
		if i in SideQuests.state(id).found:
			continue
		var p := where(st.people[i].npc)
		if not best.is_finite() or p.distance_to(q.player.global_position) < best.distance_to(q.player.global_position):
			best = p
			label = Tales.full(st.people[i].npc)
	return [best, label]


## Some things are only there at night. In daylight you may wait for it.
func _dark_enough(st: Dictionary) -> bool:
	return not st.get("night", false) or WorldTime.is_night()


func _wait_for_night() -> void:
	await shows.blink(func() -> void: WorldTime.advance_to_hour(WorldTime.NIGHT_FROM + 1.0))


# --------------------------------------------------------------------- steps

func set_up(id: StringName, st: Dictionary, l: Dictionary) -> void:
	var t := place(st.site)
	l["face"] = t.basis
	if st.get("night", false):
		l.uses.append({"at": l.at, "r": 6.0, "text": "Wait for nightfall", "run": _wait_for_night, "on": func() -> bool: return not WorldTime.is_night()})
	match st.kind:
		"hush", "dark", "tide":
			q._set_up_find(id, st, l)
			for u in l.uses:
				if u.has("node"):
					u.on = func() -> bool: return _dark_enough(st)
			if st.kind == "tide":
				_drift(st, l)
			elif st.kind == "dark":
				for i in SideQuests.state(id).found:
					_burn(st, l, l.spots[i])
			l["loud"] = 0.0
			l["deep"] = 0.0
		"tones":
			_set_up_reeds(id, st, l)
		"duel":
			var a := hold(st.npc, l.at, l.at - t.basis.z * 4.0)
			if a:
				l.uses.append({"at": l.at, "who": a, "r": 4.0, "text": "Speak to %s   ◇" % Tales.short(st.npc), "run": _duel.bind(id, st, l), "on": func() -> bool: return Combat.duel_of(q.player).is_empty()})
		"stage":
			_gather_round(st, l)
			l.uses.append({"at": l.at, "r": 4.5, "text": "%s   ◇" % st.verb, "run": _stage.bind(id, st, l), "on": func() -> bool: return _dark_enough(st)})
	if st.has("with"):
		hold(st["with"], q.ground(l.at + t.basis * Vector3(1.7, 1.0, 0.4), 1.5), l.at - t.basis.z * 5.0)


func clear(st_id: String, l: Dictionary) -> void:
	for key in _held.keys():
		release(key)
	meter.hide_bar()
	meter.dark(0.0)
	_weight(false)
	shows.eyes(0.0)
	if _lamp:
		_lamp.queue_free()
		_lamp = null


## A thing in a find-like step has been taken (or lit, or caught).
func taken(st: Dictionary, l: Dictionary, i: int) -> void:
	if st.kind == "dark":
		_burn(st, l, l.spots[i])


func _physics_process(delta: float) -> void:
	if q == null or not is_instance_valid(q.player):
		return
	var tide := false
	for id in q._live:
		var l: Dictionary = q._live[id]
		var st := SideQuests.step(id)
		if st.is_empty() or st.id != l.step:
			continue
		match st.kind:
			"hush":
				_listen_for_you(st, l, delta)
			"dark":
				_lean_in(st, l, delta)
			"tide":
				tide = _swim(st, l, delta) or tide
	if _floating and not tide:
		_weight(false)


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Put back somewhere safe with a word about it. What you had done stays done.
func _put_back(to: Vector3, lines: Array, between := Callable()) -> void:
	q._run(func() -> void:
		await shows.blink(func() -> void:
			if between.is_valid():
				between.call()
			q.player.global_position = to + Vector3(0, 0.6, 0)
			q.player.velocity = Vector3.ZERO)
		await _say(lines))


# --------------------------------------------------------------- hush: be quiet

func _listen_for_you(st: Dictionary, l: Dictionary, delta: float) -> void:
	var p: Adventurer = q.player
	if _flat(p.global_position, l.at) > float(st.get("spread", 10.0)) + 14.0 or q._busy:
		l.loud = maxf(l.loud - delta * 0.3, 0.0)
		if l.get("bar", false):
			l["bar"] = false
			meter.hide_bar()
		return
	l["bar"] = true
	var v := Vector2(p.velocity.x, p.velocity.z).length()
	var made := -0.30 if v < 0.6 else (0.075 if v < p.walk_speed + 0.8 else 0.46)
	if not p.is_on_floor():
		made = maxf(made, 0.5)
	var c := Combat.combatant_of(p)
	if c and c.state == Combatant.State.ATTACK:
		made = 0.7
	if made > 0.0 and Equipment.of(p).get_item_id("feet") == "hushweave_feet":
		made *= 0.5
	l.loud = clampf(l.loud + made * delta, 0.0, 1.0)
	meter.bar("The water is listening", l.loud, Color(0.45, 1.0, 0.72).lerp(Color(1.0, 0.45, 0.35), l.loud))
	if l.loud > 0.6 and not l.get("warned", false):
		l["warned"] = true
		SideQuests.said.emit("The frogs have stopped.")
		shows.ripple(l.at, 1.0)
	elif l.loud < 0.3:
		l["warned"] = false
	if l.loud >= 1.0:
		l.loud = 0.0
		var side: Vector3 = (p.global_position - l.at).normalized() * 9.0
		shows.rear_up(q.ground(p.global_position + Vector3(side.x, 0, side.z)))
		var back := BeyondTowns.spot(st.site.town, "gate").origin
		q._run(func() -> void:
			await get_tree().create_timer(1.5, false).timeout
			await shows.blink(func() -> void:
				p.global_position = back + Vector3(0, 0.6, 0)
				p.velocity = Vector3.ZERO)
			await _say([["", "The whole mere stands up and looks for you. It doesn't look angry. It looks like somebody who has heard their name called in a crowd."],
				["", "Then it's only water again, and you're back on the causeway, wet to the ears. Softer, this time."]]))


# ---------------------------------------------------------- dark: keep to the light

## A lamp or a candle that is burning now.
func _burn(st: Dictionary, l: Dictionary, p: Vector3) -> void:
	var kind: String = "ring_lamp_lit" if not st.prop is Array and st.prop == "ring_lamp" else "candle_lit"
	q._prop(l, kind, p)
	if not l.has("lit"):
		l["lit"] = []
	l.lit.append(p)


func _lean_in(st: Dictionary, l: Dictionary, delta: float) -> void:
	var p: Adventurer = q.player
	var ring: bool = st.has("ring")
	var middle := BeyondTowns.frame(st.site.town).origin
	var safe_r := 40.0 if ring else 3.5
	var home: Vector3 = middle if ring else l.at
	var reach := 78.0 if ring else float(st.get("spread", 6.0)) + 5.0
	var here: bool = _flat(p.global_position, home) < reach and _dark_enough(st) and not q._busy
	if here and _lamp == null:
		_lamp = OmniLight3D.new()
		_lamp.light_color = Color(1.0, 0.72, 0.38)
		_lamp.light_energy = 1.4
		_lamp.omni_range = 6.5
		_lamp.position = Vector3(0.35, 1.25, -0.4)
		p.add_child(_lamp)
	var lit: Array = l.get("lit", [])
	var safe := _flat(p.global_position, home) < safe_r or (ring and _flat(p.global_position, l.at) < LIT)
	for f: Vector3 in lit:
		if _flat(p.global_position, f) < (LIT if ring else 4.5):
			safe = true
	if not here or safe:
		l.deep = move_toward(l.deep, 0.0, delta * 0.9)
	else:
		l.deep = move_toward(l.deep, 1.0, delta / (9.0 if ring else 6.0))
	if _lamp:
		_lamp.light_energy = 1.4 * (1.0 - 0.75 * l.deep) * (1.0 + 0.12 * sin(Time.get_ticks_msec() * 0.011))
	meter.dark(l.deep * 0.92 if here else 0.0)
	if here and l.deep > 0.02:
		l["bar"] = true
		meter.bar("Get back to a light", l.deep, Color(1.0, 0.78, 0.4).lerp(Color(0.45, 0.4, 0.75), l.deep))
	elif l.get("bar", false):
		l["bar"] = false
		meter.hide_bar()
	shows.eyes(l.deep if here else 0.0)
	if l.deep > 0.35 and here:
		var h := Combat.health_of(p)
		if h and h.health > h.max_health * 0.15:
			h.health -= h.max_health * 0.035 * delta * l.deep
	if l.deep >= 1.0:
		l.deep = 0.0
		if not ring:
			_put_back(_back_to(st, l), [["", "The dark puts a hand over the lamp. Not roughly. The way you'd close someone's eyes."], ["", "You find the light again by feel."]])
			return
		_put_back(_back_to(st, l), [["", "Something takes you by the sleeve, quite politely, and starts to lead you away."],
			["", "Then there's a light, and the sleeve is only cold. You're standing by the last lamp you lit, and you can't remember walking back to it."] if not lit.is_empty() else
			["", "Then the sleeve is only cold. You're back where you started, and you can't remember walking there."]])


## Where the dark leaves you: beside the last lamp you lit on the ring (or where the quest
## starts), beside the nearest candle in a house (or where it starts).
func _back_to(st: Dictionary, l: Dictionary) -> Vector3:
	var p: Adventurer = q.player
	var lit: Array = l.get("lit", [])
	if lit.is_empty():
		return _beside(l.at, Vector3.ZERO)
	if st.has("ring"):
		return _beside(lit[-1], BeyondTowns.frame(st.site.town).origin - lit[-1])
	var nearest: Vector3 = l.at
	for f: Vector3 in lit:
		if p.global_position.distance_to(f) < p.global_position.distance_to(nearest):
			nearest = f
	return _beside(nearest, l.at - nearest)


## Free ground a step and a half from `at`, on the side of `toward` if there is room to walk off
## from there; on the very spot when no side is asked for.
func _beside(at: Vector3, toward: Vector3) -> Vector3:
	toward.y = 0.0
	var spots: Array = [at] if toward.length() < 0.1 else []
	var side := toward.normalized() if toward.length() >= 0.1 else Vector3.FORWARD
	for off: float in [1.5, 2.6]:
		for turn: float in [0.0, 0.8, -0.8, 1.6, -1.6, 2.4, -2.4, PI]:
			spots.append(at + side.rotated(Vector3.UP, turn) * off)
	var best := at
	var most := -1
	for spot: Vector3 in spots:
		var free: Vector3 = q.player._free_ground(spot)
		if not free.is_finite() or _flat(free, at) > 3.0 or absf(free.y - at.y) > 1.2:
			continue
		var ways := 0
		for i in 8:
			var out := Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 8.0) * 4.0
			ways += int([0.4, 1.3].all(func(high: float) -> bool:
				var ray := PhysicsRayQueryParameters3D.create(free + Vector3.UP * high, free + Vector3.UP * high + out, 1)
				return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()))
		if ways > most:
			most = ways
			best = free
		if ways >= 7:
			break
	return best


# --------------------------------------------------- tide: a sea with no water in it

const TIDE_TOP := 12.0


## Hangs what there is to catch up in the tide, and lets it bob.
func _drift(st: Dictionary, l: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(st.id)
	for u in l.uses:
		if not u.has("node"):
			continue
		var up := rng.randf_range(4.2, 8.5)
		u.at += Vector3(0, up - 1.0, 0)
		u.r = 3.0
		var n: Node3D = u.node
		n.global_position.y += up
		var tw := n.create_tween().set_loops()
		var y := n.global_position.y
		tw.tween_property(n, "global_position:y", y + 0.6, 2.4 + rng.randf()).set_trans(Tween.TRANS_SINE)
		tw.tween_property(n, "global_position:y", y - 0.4, 2.4 + rng.randf()).set_trans(Tween.TRANS_SINE)
		var spin := n.create_tween().set_loops()
		spin.tween_property(n, "rotation:y", TAU, 14.0).as_relative()
	l["sharks"] = shows.sharks(l.at, 3, float(st.get("spread", 20.0)))
	l.nodes.append_array(l.sharks)
	l.nodes.append(shows.motes(l.at, float(st.get("spread", 20.0)) + 8.0, TIDE_TOP))


func _weight(off: bool) -> void:
	if _floating == off or q == null or not is_instance_valid(q.player):
		return
	_floating = off
	q.player.gravity_scale = 0.0 if off else 1.0


## True while the tide is carrying you.
func _swim(st: Dictionary, l: Dictionary, delta: float) -> bool:
	var p: Adventurer = q.player
	var on := WorldTime.is_night()
	for n in l.nodes:
		if is_instance_valid(n) and (n in l.sharks or n.name == "Motes" or String(n.name).begins_with("Quest_")):
			n.visible = on
	if not on or _flat(p.global_position, l.at) > float(st.get("spread", 20.0)) + 14.0:
		return false
	_weight(true)
	if not p.is_on_floor() or p.wants_rise:
		var want := 4.6 if p.wants_rise and p.global_position.y < l.at.y + TIDE_TOP else -1.5
		p.velocity.y = move_toward(p.velocity.y, want, 16.0 * delta)
	if q._busy:
		return true
	var h := Combat.health_of(p)
	for s in l.sharks:
		if s.hunt(p, l.at.y, delta) and h:
			h.health = maxf(h.health - h.max_health * 0.08, h.max_health * 0.1)
			var push: Vector3 = (p.global_position - s.global_position).normalized() * 7.0
			p.velocity = Vector3(push.x, 6.5, push.z)
			SideQuests.said.emit("Up. They never look up.")
	return true


# ------------------------------------------------------------ tones: play it back

func _set_up_reeds(id: StringName, st: Dictionary, l: Dictionary) -> void:
	var bell: bool = st.site.spot == "belfry"
	l["voice"] = "bell" if bell else "reed"
	l["played"] = []
	l["heard"] = false
	l["reeds"] = []
	for i in 4:
		var side := (i - 1.5) * 1.35
		var p: Vector3 = q.ground(l.at + l.face * Vector3(side, 1.0, -1.5 + absf(side) * 0.25), 1.5)
		var n: Node3D = q._prop(l, "bell_pull" if bell else "blow_reed", p, l.face.get_euler().y)
		shows.tint(n, REED_COLORS[i])
		l.reeds.append(n)
		l.uses.append({"at": p, "r": 1.5, "text": "Sound this one", "run": _touch.bind(id, st, l, i), "on": func() -> bool: return l.heard and _dark_enough(st)})
	l.uses.append({"at": l.at, "r": 4.5, "text": "%s   ◇" % st.verb, "run": _teach.bind(id, st, l), "on": func() -> bool: return not l.heard and _dark_enough(st)})
	_gather_round(st, l)


func _phrase(id: StringName, st: Dictionary) -> Array:
	return st.phrases[mini(int(SideQuests.state(id).n), st.phrases.size() - 1)]


## It plays; you listen.
func _teach(id: StringName, st: Dictionary, l: Dictionary) -> void:
	l.played = []
	var voice: String = "bell" if l.voice == "bell" else "hark"
	for i: int in _phrase(id, st):
		var n: Node3D = l.reeds[i]
		shows.flare(n)
		await get_tree().create_timer(Sounds.play(voice, i, n), false).timeout
	l.heard = true


func _touch(id: StringName, st: Dictionary, l: Dictionary, i: int) -> void:
	shows.flare(l.reeds[i])
	var wait := Sounds.play(l.voice, i, l.reeds[i])
	l.played.append(i)
	var want := _phrase(id, st)
	if want[l.played.size() - 1] != i:
		await get_tree().create_timer(wait, false).timeout
		l.heard = false
		await _say(st.wrong_lines)
		await _teach(id, st, l)
		return
	if l.played.size() < want.size():
		return
	await get_tree().create_timer(wait + 0.3, false).timeout
	var k := int(SideQuests.state(id).n)
	var last := SideQuests.progress(id)
	l.heard = false
	if last:
		await shows.act(st.stage, l)
		await _say(st.after[k])
		_town_changes(st)
		SideQuests.complete_step(id)
		return
	shows.ripple(l.at - l.face.z * 8.0, 1.0 + k)
	await _say(st.after[k])
	await _teach(id, st, l)


# ----------------------------------------------------------------- duel and stage

func _duel(id: StringName, st: Dictionary, l: Dictionary) -> void:
	var a := BeyondTowns.person(Tales.town_of(st.npc), st.npc)
	if a == null:
		return
	if not l.get("met", false):
		l["met"] = true
		await _say(st.lines)
	if await _ask(st.npc, st.ask, st.options_start) != 0:
		return
	var kit: Equipment = Equipment.of(a)
	kit.equip("cavalry_saber")
	var h := Combat.health_of(a)
	var was := h.max_health
	h.max_health = (85.0 + 13.0 * q.level_at(l.at)) * float(st.get("tough", 1.0))
	h.health = h.max_health
	var brain := a.get_node_or_null("NpcCombatBrain") as NpcCombatBrain
	if brain:
		brain.style = "duelist"
		brain.courage = 1.0
	var out := {}
	var over := func(winner: Node, loser: Node, _d: Dictionary) -> void:
		if a in [winner, loser]:
			out["won"] = winner == q.player
	Combat.events.duel_ended.connect(over)
	Combat.start_duel(q.player, a)
	_after_duel.call_deferred(id, st, l, a, was, out, over)      # not awaited: a fight is no conversation


func _after_duel(id: StringName, st: Dictionary, l: Dictionary, a: Node3D, was: float, out: Dictionary, over: Callable) -> void:
	while is_inside_tree() and not out.has("won") and is_instance_valid(a) and not Combat.duel_of(a).is_empty():
		await get_tree().process_frame
	Combat.events.duel_ended.disconnect(over)
	if not is_inside_tree() or not is_instance_valid(a):
		return
	await get_tree().create_timer(2.0, false).timeout
	var h := Combat.health_of(a)
	h.max_health = was
	h.health = was
	Equipment.of(a).unequip("main_hand")
	if SideQuests.step(id).get("id", "") != st.id:
		return
	q._run(func() -> void:
		if out.get("won", false):
			await _say(st.win_lines)
			SideQuests.complete_step(id)
		else:
			await _say(st.lose_lines))


func _gather_round(st: Dictionary, l: Dictionary) -> void:
	for c: Array in CROWD.get(st.get("stage", ""), []):
		if c[0] != st.get("with", ""):
			hold(c[0], q.ground(l.at + l.face * Vector3(c[1], 1.0, -c[2]), 1.5), l.at)


func _town_changes(st: Dictionary) -> void:
	for town in st.get("fx", {}).get("town", {}):
		if BeyondTowns.state(town) != st.fx.town[town]:
			BeyondTowns.set_state(town, st.fx.town[town])


func _stage(id: StringName, st: Dictionary, l: Dictionary) -> void:
	await _say(st.lines)
	var o := {}
	if st.has("options"):
		o = st.options[await _ask("", st.ask, st.options.map(func(x): return x.text))]
		await _say(o.get("lines", []))
	await shows.act(st.stage, l)
	_town_changes(st)
	await _say(st.get("done_lines", []))
	SideQuests.complete_step(id, o)
	await shows.rest()


# --------------------------------------------------------------- a house of your own

## The bricked up house in Candlewake, once it is yours: a bed and a chest.
func home_use() -> Dictionary:
	if SaveGame.extra.get("town_home", "") != "candlewake" or not _held.is_empty():
		return {}
	var t := BeyondTowns.spot("candlewake", "bricked_house")
	return {"at": q.ground(t * Vector3(0, 1.0, -3.4), 1.5), "r": 1.9, "text": "Your house", "run": _at_home, "on": func() -> bool: return true}


## Candles somebody left by the door, so you know which one it is.
func _own_step(here: String) -> void:
	var want: bool = here == "candlewake" and SaveGame.extra.get("town_home", "") == "candlewake"
	if want == (not _step.is_empty()):
		return
	for n in _step:
		n.queue_free()
	_step.clear()
	if not want:
		return
	var t := BeyondTowns.spot("candlewake", "bricked_house")
	for x: Array in [["candle_lit", -1.15, 0.0], ["name_candle", 1.2, 0.5], ["candle_lit", 1.55, 1.0]]:
		var n: Node3D = Props.make(x[0], 5)
		add_child(n)
		n.global_position = q.ground(t * Vector3(x[1], 1.0, -0.55), 1.5)
		n.rotation.y = t.basis.get_euler().y + x[2]
		_step.append(n)


func _at_home() -> void:
	var pick := await _ask("", "Somebody has swept the step. There's a candle in the window, and it isn't yours, and it's lit.", ["Sleep until morning", "Open the chest", "Not now"])
	if pick == 0:
		await shows.blink(func() -> void:
			WorldTime.sleep_until_morning()
			var h := Combat.health_of(q.player)
			h.heal(h.max_health))
		SideQuests.said.emit("You slept well. You nodded to the flame first.")
	elif pick == 1:
		var menu: Node = shows.chest(q.player)
		await menu.visit("wake")
