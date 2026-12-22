extends Node
## Plays one scene between Lily and somebody (the steps are described at the
## top of romance.gd): puts them in their places behind a short fade, watches
## them with its own slow camera instead of the game's, gives them faces and
## small gestures, and hands everything back when it is over.

const Romance := preload("res://scripts/romance/romance.gd")
const Suitors := preload("res://scripts/romance/suitors.gd")
const Sounds := preload("res://scripts/romance/romance_sounds.gd")
const VrmFace := preload("res://scripts/characters/vrm_face.gd")
const HEART := preload("res://art/ui/heart.svg")
## Layers that stay on screen while the rest of the game's display is put away.
const KEEP := ["ColorFilter", "LoadingScreen"]
const AWAY := Vector2(0, 100000)
const EYES := 1.52           # eye height of somebody 1.0 tall, if their head can't be found
const PUSH := 0.022          # the camera creeps in this many metres a second
## Arms while talking, as PoseDriver poses. Only what the mood needs, and
## low: the camera is on their faces, and a raised arm shows the inside of Lily's sleeve.
const GESTURES := {
	"joy": {"_name": "g_joy", "shoulder_r": Vector3(0.3, 0.1, 0.24), "elbow_r": Vector3(1.0, 0, 0), "hand_r": Vector3(-0.2, 0, 0),
		"shoulder_l": Vector3(0.26, -0.1, -0.24), "elbow_l": Vector3(0.92, 0, 0), "hand_l": Vector3(-0.2, 0, 0)},
	"fun": {"_name": "g_fun", "shoulder_r": Vector3(0.22, 0.1, 0.3), "elbow_r": Vector3(1.1, 0, 0), "hand_r": Vector3(-0.3, 0, 0), "head": Vector3(0, 0, 0.09)},
	"soft": {"_name": "g_soft", "head": Vector3(-0.05, 0, 0.06)},
	"sorrow": {"_name": "g_sorrow", "head": Vector3(-0.24, 0.1, 0), "spine": Vector3(-0.06, 0, 0)},
	"surprised": {"_name": "g_surprised", "shoulder_r": Vector3(0.35, 0.2, 0.12), "elbow_r": Vector3(1.2, 0, 0), "head": Vector3(0.07, 0, 0)},
}

## Sitting on a bench: shins down, hands on the knees. The driver keeps the feet
## on the ground, which brings the hips down to the seat.
const SIT := {"_name": "g_sit", "thigh_l": Vector3(1.5, 0, -0.05), "thigh_r": Vector3(1.5, 0, 0.05), "knee_l": Vector3(-1.5, 0, 0), "knee_r": Vector3(-1.5, 0, 0),
	"spine": Vector3(-0.05, 0, 0), "shoulder_l": Vector3(0.42, 0, -0.04), "shoulder_r": Vector3(0.42, 0, 0.04), "elbow_l": Vector3(0.7, 0, 0), "elbow_r": Vector3(0.7, 0, 0)}
const HEAD_TURN := 0.62      # how far they look round at each other, side by side

var hosts: Node              # OutpostHosts
var player: Adventurer
var actor: Adventurer        # the one the scene is about
var extras := {}             # roster key -> Adventurer, others who have a part
var key := ""
var playing := false
var hurry := false           # tests: no waiting for fades

var cam: Camera3D
var _layer: CanvasLayer
var _dark: ColorRect
var _bars: Array = []
var _lamp: OmniLight3D
var _was: Camera3D
var _put_by := {}            # layers of the display, signs over heads -> where they belong
var _side := 1.0
var _shot := ""
var _drift := Vector3.ZERO
var _bench := {}             # {them, lily, look} while the two of them are sitting
var _places := {}
var _bound_for := Vector3.INF     # where they are walking to while they come in


func _ready() -> void:
	name = "ScenePlayer"
	_layer = CanvasLayer.new()
	_layer.layer = 16        # over the prompts, under the dialogue box
	add_child(_layer)
	for top: bool in [true, false]:
		var b := ColorRect.new()
		b.color = Color.BLACK
		b.set_anchors_preset(Control.PRESET_TOP_WIDE if top else Control.PRESET_BOTTOM_WIDE)
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_layer.add_child(b)
		_bars.append(b)
	_dark = ColorRect.new()
	_dark.color = Color(0.02, 0.012, 0.016, 0.0)
	_dark.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_dark)
	_layer.visible = false
	set_process(false)


func _process(delta: float) -> void:
	if cam and _drift != Vector3.ZERO:
		cam.global_position += _drift * delta


func _exit_tree() -> void:
	if playing and is_instance_valid(hosts) and hosts.dialogue:
		hosts.dialogue.held = false


# ------------------------------------------------------------------- the stage

## places: {"lily": Vector3, "them": Vector3, "from": Vector3 (they walk in from
## here), "<roster key>": Vector3 for each extra}. Everybody faces each other.
func play(p_key: String, p_actor: Adventurer, steps: Array, places: Dictionary, p_extras := {}) -> void:
	key = p_key
	actor = p_actor
	extras = p_extras
	playing = true
	_places = places
	var box: DialogueBox = hosts.dialogue
	await fade(1.0, 0.45)
	_put_display_away()
	_layer.visible = true
	_freeze(true)
	var them: Vector3 = places.them
	var lily: Vector3 = places.lily
	player.add_collision_exception_with(actor)   # they may stand closer than strangers
	player.velocity = Vector3.ZERO
	player.global_position = lily + Vector3(0, 0.1, 0)
	_brain(actor).stop()
	_brain(actor).place(places.get("from", them))
	for k: String in extras:
		var e: Adventurer = extras[k]
		_brain(e).stop()
		if places.has(k):
			_brain(e).place(places[k])
	_turn(player, them)
	for a: Adventurer in [actor] + extras.values():
		_turn(a, lily if places.get("from", them) == them or a != actor else them)
	_was = get_viewport().get_camera_3d()
	cam = Camera3D.new()
	cam.name = "RomanceCamera"
	cam.near = 0.05
	cam.far = _was.far if _was else 2000.0
	if RenderingServer.get_current_rendering_method() != "gl_compatibility":
		var at := CameraAttributesPractical.new()
		at.dof_blur_far_enabled = true
		at.dof_blur_far_distance = 6.0
		at.dof_blur_far_transition = 9.0
		at.dof_blur_amount = 0.06
		cam.attributes = at
	add_child(cam)
	_lamp = OmniLight3D.new()   # a little warmth on the faces
	_lamp.light_color = Color(1.0, 0.9, 0.78)
	_lamp.light_energy = lerpf(0.25, 1.4, clampf(WorldTime.night_amount() * 1.5, 0.0, 1.0))
	_lamp.omni_range = 4.5
	_lamp.light_specular = 0.0
	_lamp.distance_fade_enabled = false
	cam.add_child(_lamp)
	_lamp.position = Vector3(0.5, 0.35, 0.2)
	await _settle()
	_own_bodies(true)
	_side = _open_side()
	if places.has("from"):
		_frame("door", actor)
	elif not steps.is_empty() and steps[0] is Dictionary and steps[0].has("sit"):
		await _sit_down()    # already sitting when the picture comes up
	else:
		_frame("two", actor)
	cam.make_current()
	set_process(true)
	box.held = true
	_slide_bars(true)
	if places.has("from"):
		_walk_in(them, lily)
	await fade(0.0, 0.7)
	await run(steps)
	await _end(box)


func _end(box: DialogueBox) -> void:
	box.held = false
	await fade(1.0, 0.5)
	set_process(false)
	_slide_bars(false)
	for a: Node in [player, actor] + extras.values():
		if is_instance_valid(a):
			VrmFace.set_mood(a, "")
			VrmFace.shut_eyes(a, false)
			_pose(a, {})
	_stand_up()
	_own_bodies(false)
	if is_instance_valid(actor):
		player.remove_collision_exception_with(actor)
		_brain(actor).slip_by(player)      # they may be closer than two bodies fit: no shove
	if is_instance_valid(_was):
		_was.make_current()
	cam.queue_free()
	cam = null
	_bound_for = Vector3.INF
	for l: Variant in _put_by:
		if is_instance_valid(l):
			l.set("offset" if l is CanvasLayer else "layers", _put_by[l])
	_put_by.clear()
	_freeze(false)
	playing = false
	await fade(0.0, 0.7)
	_layer.visible = false


func fade(to: float, time: float) -> void:
	_layer.visible = true
	if hurry:
		_dark.color.a = to
		return
	var tw := create_tween()
	tw.tween_property(_dark, "color:a", to, time)
	await tw.finished


func _settle() -> void:
	for i in 3:
		await get_tree().physics_frame


func _walk_in(them: Vector3, lily: Vector3) -> void:
	_brain(actor).town = null
	_bound_for = them
	await _brain(actor).go_to(them)
	_bound_for = Vector3.INF
	if playing and is_instance_valid(actor):
		_turn(actor, lily)


func _put_display_away() -> void:
	for n: Node in get_tree().root.find_children("*", "CanvasLayer", true, false):
		var l := n as CanvasLayer
		if l != _layer and l != hosts.dialogue and l.visible and not KEEP.has(String(l.name)):
			# Moved off the screen, not hidden: some of them (the clock) decide
			# for themselves every frame whether they show.
			_put_by[l] = l.offset
			l.offset = AWAY
	for n: Node in hosts.main.find_children("*", "Label3D", true, false):
		var l := n as Label3D
		if l.billboard != BaseMaterial3D.BILLBOARD_DISABLED:   # drawn on no layer, for the same reason
			_put_by[l] = l.layers
			l.layers = 0


func _slide_bars(on: bool) -> void:
	var h := get_viewport().get_visible_rect().size.y * 0.085
	(_bars[0] as ColorRect).offset_bottom = h if on else 0.0
	(_bars[1] as ColorRect).offset_top = -h if on else 0.0


func _freeze(on: bool) -> void:
	var ctl := player.get_node_or_null("PlayerController")
	if ctl:
		ctl.set_physics_process(not on)
		ctl.set_process_unhandled_input(not on)
	player.move_intent = Vector3.ZERO
	player.wants_sprint = false


static func _brain(a: Adventurer) -> GuideBrain:
	return a.get_node("GuideBrain") as GuideBrain


func _turn(a: Adventurer, to: Vector3) -> void:
	var d := to - a.global_position
	var yaw := atan2(-d.x, -d.z)
	var b := a.get_node_or_null("GuideBrain") as GuideBrain
	if b:
		b.face_point(to)
	a.rotation.y = yaw


# ------------------------------------------------------------------ the camera

func _eye(a: Adventurer) -> Vector3:
	var s := a.look.scale.y if a.look else 1.0
	var on := a.global_position
	if a == actor and _bound_for != Vector3.INF and not _shot.begins_with("door"):
		on = _bound_for      # still walking in: be there first
	var skull := a.look.get("_bones") as Dictionary if a.look else {}
	var head := skull.get("head") as Node3D
	if head and head.is_inside_tree():      # men's bodies are taller at the same scale
		return Vector3(on.x, head.global_position.y + 0.09 * s, on.z)
	return on + Vector3(0, EYES * s, 0)


## Cameras stay on one side of the two of them, whichever has more room.
func _open_side() -> float:
	var best := 1.0
	var most := -1.0
	for s: float in [1.0, -1.0]:
		_side = s
		var room := 0.0
		for shot: String in ["two", "over", "lily"]:
			var want := _place(shot, actor)
			room += _reach(want[1], want[0])
		if room > most:
			most = room
			best = s
	return best


## [where the camera goes, what it looks at, field of view]
func _place(shot: String, who: Adventurer) -> Array:
	var other: Adventurer = player if who != player else actor
	var a := _eye(who)
	var b := _eye(other)
	if not _bench.is_empty():
		return _place_bench(shot, who, a, b)
	var to := b - a
	to.y = 0.0
	var gap := maxf(to.length(), 0.6)
	to = to.normalized()
	var right := to.cross(Vector3.UP) * _side * (1.0 if who != player else -1.0)
	match shot:
		"over":      # past Lily's shoulder, or theirs
			return [b + to * 0.62 + right * 0.5 + Vector3(0, 0.06, 0), a + Vector3(0, -0.12, 0) - right * 0.06, 33.0]
		"lily":
			return _place("over", player)
		"close":
			return [a + to * minf(1.45, gap * 0.94) + right * 0.46 + Vector3(0, 0.0, 0), a + Vector3(0, -0.13, 0), 31.0]
		"extra":     # somebody else in the room, from in front of them
			var f := -who.global_basis.z
			return [a + f * 1.7 + f.cross(Vector3.UP) * 0.35, a + Vector3(0, -0.08, 0), 32.0]
		"door":      # the way in, over Lily's shoulder
			return [_eye(player) - (-player.global_basis.z) * 0.9 + right * 0.75 + Vector3(0, 0.1, 0), a + Vector3(0, -0.2, 0), 46.0]
	var mid := (a + b) * 0.5
	var wide := 2.35 if extras.is_empty() else 3.1
	return [mid + right * wide + to * 0.35 + Vector3(0, -0.02, 0), mid + Vector3(0, -0.2, 0), 38.0]


## The same shots of two people side by side: from in front of the bench.
func _place_bench(shot: String, who: Adventurer, a: Vector3, b: Vector3) -> Array:
	var out: Vector3 = _bench.look
	var over := (b - a)
	over.y = 0.0
	over = over.normalized()
	match shot:
		"over", "lily":
			return [a + out * 1.5 + over * 0.85 + Vector3(0, 0.05, 0), a + over * 0.1 + Vector3(0, -0.14, 0), 34.0]
		"close":
			return [a + out * 1.15 + over * 0.62 + Vector3(0, 0.02, 0), a + Vector3(0, -0.12, 0), 31.0]
	var mid := (a + b) * 0.5
	return [mid + out * 2.5 + over * (0.5 if who == actor else -0.5) + Vector3(0, 0.1, 0), mid + Vector3(0, -0.24, 0), 36.0]


## How far a camera can back away from `eye` towards `want` before a wall (0..1).
func _reach(eye: Vector3, want: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(eye, want)
	var skip: Array[RID] = [player.get_rid(), actor.get_rid()]
	for e: Adventurer in extras.values():
		skip.append(e.get_rid())
	q.exclude = skip
	var hit := player.get_world_3d().direct_space_state.intersect_ray(q)
	return 1.0 if hit.is_empty() else clampf((eye.distance_to(hit.position) - 0.22) / maxf(eye.distance_to(want), 0.01), 0.12, 1.0)


func _frame(shot: String, who: Adventurer) -> void:
	_shot = shot + who.name
	var want := _place(shot, who)
	var at: Vector3 = want[0]
	var see: Vector3 = want[1]
	var room := _reach(see, at)
	cam.global_position = see.lerp(at, room)
	cam.fov = lerpf(minf(float(want[2]) * 1.5, 62.0), float(want[2]), room)
	cam.look_at(see)
	_drift = -cam.global_basis.z * PUSH if shot != "door" else Vector3.ZERO


## The right picture for a line. Cuts only when somebody else is to be seen.
func _watch(who: String, mood: String) -> void:
	if who == "":
		if not _shot.begins_with("two") and not _shot.begins_with("door"):
			_frame("two", actor)
		return
	var a := _body(who)
	if a == null:
		return
	var shot := "over"
	if a == player:
		shot = "over"
	elif a != actor:
		shot = "extra"
	elif mood in ["soft", "sorrow", "surprised"]:
		shot = "close"
	if _shot != shot + a.name:
		_frame(shot, a)


func _body(who: String) -> Adventurer:
	if who == key:
		return actor
	if who == "lily":
		return player
	return extras.get(who)


# ------------------------------------------------------------------- the steps

func run(steps: Array) -> void:
	for st: Variant in steps:
		if not is_inside_tree():
			return
		if st is Array:
			await _line(st)
			continue
		if st.has("ask"):
			await _ask(st)
		if st.has("if"):
			await run(st.then if Romance.holds(st["if"], key) else st.get("else", []))
		if st.has("give"):
			give(st.give)
		if st.has("take"):
			PlayerData.remove_item(StringName(st.take), 1)
		if st.has("set"):
			Romance.set_flag(st.set)
		if st.has("sfx"):
			Sounds.play(self, st.sfx)
		if st.has("sit") and _bench.is_empty() and _places.has("bench"):
			hosts.dialogue.show_panel(false)
			await fade(1.0, 0.7)
			await _sit_down()
			await fade(0.0, 0.9)
		if st.has("fade"):
			await fade(1.0, 1.1)
			await _tell(st.fade)
			_frame("two", actor)
			await fade(0.0, 1.1)
		if st.has("close"):
			hosts.dialogue.show_panel(false)
			await fade(0.86, 1.6)
		if st.has("kiss"):
			await _kiss(st.kiss)


func _line(l: Array) -> void:
	var who: String = l[0]
	var mood: String = l[2] if l.size() > 2 else ""
	_act(who, mood)
	await hosts.dialogue.say([[name_of(who), l[1]]])


func _tell(words: String) -> void:
	await hosts.dialogue.say([["", words]])


static func name_of(who: String) -> String:
	return "" if who == "" else ("Lily" if who == "lily" else PeopleRoster.short(who))


## Whoever speaks shows it; whoever listens softens.
func _act(who: String, mood: String) -> void:
	_watch(who, mood)
	if who == "":
		return
	var a := _body(who)
	if a == null:
		return
	VrmFace.set_mood(a, mood)
	_pose(a, GESTURES.get(mood, {}))
	if a != player:
		VrmFace.set_mood(player, {"joy": "fun", "fun": "fun", "soft": "soft", "sorrow": "sorrow"}.get(mood, ""))


func _sit_down() -> void:
	_bench = _places.bench
	for a: Adventurer in [actor, player]:
		var at: Vector3 = _bench.them if a == actor else _bench.lily
		a.velocity = Vector3.ZERO
		_through_bench(a, true)
		a.global_position = at + Vector3(0, 0.05, 0)
		var b := a.get_node_or_null("GuideBrain") as GuideBrain
		if b:
			b.stop()
			b.watch = null
		_turn(a, a.global_position + _bench.look)
		a.reset_physics_interpolation()
		_pose(a, {})
	await get_tree().create_timer(0.8).timeout      # until they are down, and the camera can find their eyes
	if playing:
		_frame("two", actor)


## Feet on the ground and hips on the seat: the plank itself must not push them up.
func _through_bench(a: Adventurer, on: bool) -> void:
	for wood: PhysicsBody3D in _bench.wood:
		if on:
			a.add_collision_exception_with(wood)
		else:
			a.remove_collision_exception_with(wood)
	var worn: Node = a.look.get_node_or_null("VrmBody") if a.get("look") else null
	if worn:
		worn.lap(on)


func _stand_up() -> void:
	if _bench.is_empty():
		return
	for a: Adventurer in [actor, player]:
		if is_instance_valid(a):
			_through_bench(a, false)
	_bench = {}
	player.global_position = _places.lily + Vector3(0, 0.1, 0)
	if is_instance_valid(actor):
		_brain(actor).place(_places.them)
		_brain(actor).watch = player
		_turn(actor, _places.lily)
		_turn(player, _places.them)
	for a: Adventurer in [actor, player]:
		if is_instance_valid(a):
			_pose(a, {})


## Long legs go out in front, or the hips would hang over the seat.
static func shins(tall: float) -> Dictionary:
	var out := acos(minf(1.0 / tall, 1.0))
	return {"knee_l": SIT.knee_l + Vector3(out, 0, 0), "knee_r": SIT.knee_r + Vector3(out, 0, 0)}


func _pose(a: Node, p: Dictionary) -> void:
	if not _bench.is_empty() and (a == player or a == actor):
		# which way the other one is, from here
		var other: Vector3 = _bench.lily if a == actor else _bench.them
		var here: Vector3 = _bench.them if a == actor else _bench.lily
		var side := signf((_bench.look as Vector3).cross(Vector3.UP).dot(other - here))
		var sat := SIT.merged(p, true)
		sat["_name"] = "g_sit" + str(p.get("_name", ""))
		sat.merge(shins(a.look.tall), true)
		sat["head"] = (p.get("head", Vector3.ZERO) as Vector3) + Vector3(0, -HEAD_TURN * side, 0)
		p = sat
	var d: Node = a.look.get_driver() if a.get("look") else null
	if d == null:
		return
	d.weight = 1.0
	if p.is_empty():
		d.clear()
	else:
		d.set_pose(p, 7.0)


## The Combatant drops any pose it didn't ask for, every frame. For the length
## of a scene the bodies are ours.
func _own_bodies(on: bool) -> void:
	for a: Adventurer in [player, actor]:
		var c: Node = a.get_node_or_null("Combatant") if is_instance_valid(a) else null
		if c:
			c.set_process(not on)


func _ask(st: Dictionary) -> void:
	var words := []
	var icons := {}
	for i in st.picks.size():
		words.append(st.picks[i][0])
		if st.picks[i][1].get("love", 0) or st.picks[i][1].get("commit", false):
			icons[i] = HEART
	_act(st.ask[0], st.ask[2] if st.ask.size() > 2 else "")
	var pick: Array = st.picks[await hosts.dialogue.ask(name_of(st.ask[0]), st.ask[1], words, icons)]
	var what: Dictionary = pick[1]
	Romance.warm(key, float(what.get("f", 0)))
	if what.get("love", 0):
		Romance.flirt(key)
	if what.has("flag"):
		Romance.set_flag(what.flag)
	if what.get("commit", false):
		Romance.commit(key)
	if not what.get("act", false):
		await _line(["lily", pick[0], "soft" if what.get("love", 0) or what.get("commit", false) else "fun"])
	await run(pick[2])


func give(id: StringName) -> void:
	if PlayerData.count_of(id) > 0 or PlayerData.equipment.values().has(id):
		return
	PlayerData.add_item(id)
	Sounds.play(self, "gift")


## They step close and close their eyes, and the picture goes dark before
## anybody has to look away. What happened is told, not shown.
func _kiss(words: String) -> void:
	hosts.dialogue.show_panel(false)
	var mid := (player.global_position + actor.global_position) * 0.5
	var d := actor.global_position - player.global_position
	d.y = 0.0
	d = d.normalized()
	_frame("two", actor)
	_drift *= 5.0
	VrmFace.set_mood(player, "soft")
	VrmFace.set_mood(actor, "soft")
	_pose(actor, {})
	var tw := create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	var t := 0.01 if hurry else 1.5
	tw.tween_property(player, "global_position:x", mid.x - d.x * 0.29, t)
	tw.tween_property(player, "global_position:z", mid.z - d.z * 0.29, t)
	tw.tween_property(actor, "global_position:x", mid.x + d.x * 0.29, t)
	tw.tween_property(actor, "global_position:z", mid.z + d.z * 0.29, t)
	await tw.finished
	VrmFace.shut_eyes(player, true)
	VrmFace.shut_eyes(actor, true)
	Sounds.play(self, "heart")
	await fade(1.0, 1.3)
	await _tell(words)
	VrmFace.shut_eyes(player, false)
	VrmFace.shut_eyes(actor, false)
	_frame("two", actor)
	await fade(0.0, 1.3)
