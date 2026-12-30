class_name TalkView
extends Node
## What you see while somebody talks to you: their face, over your own shoulder. DialogueBox makes one and tells it
## who speaks. The view eases there from wherever the camera is, goes on to whoever speaks next, and eases back when the
## box closes; keys, mouse and stick are yours again at once, with the view you had.
##
## The player's own camera is moved, after PlayerController has put it where it belongs, so letting go is all it takes
## to be back. Only for talks of two lines or more, or with a question. Never while another camera shows the picture
## (Lily's evenings, the telescope) or something turns the view itself (the great eye). Hurt, dead, mounted, in a duel
## or with a menu open: gone at once. Setting "talk_camera"; without camera shake it cuts instead of moving.

const EASE := 0.45             # seconds, longer where the way is long
const FASTEST := 8.4           # metres a second at most
const BALL := 0.4               # nothing solid nearer to the lens as it sets out: heads move a little
const SHOWN := 0.64            # half of what is seen at the speaker's distance, up and down, in metres
const ASIDE := 0.10            # how far off the middle the face is, of the picture's width
const STEPS := 24              # the way there is looked over at so many places
const HEAD := 0.17             # half a head with its hair, in metres
## [metres from your head away from the speaker, metres aside, metres up]: over the shoulder first, then past it, some
## lower, which sets a head against the town and the sky instead of the street. The dearer, the later in the row.
const PLACES := [[0.66, 0.60, 0.0], [0.45, 0.66, 0.05], [-0.35, 0.50, -0.05], [-0.45, 0.62, -0.32], [-0.9, 0.45, -0.22], [0.62, 0.45, 0.42]]
const DEARER := 0.05           # for each step along that row
const OTHER_SIDE := 0.06       # and for going round behind you
const AGAIN := 1.9             # seconds for the calm change of shoulder in a long talk
const LONG_TALK := 4           # lines
const LANE := 1.3              # metres that walkers keep from the two who talk

## The same for a thing far above: past your shoulder, so that nothing of you stands in front of it.
const THING_PLACES := [[-0.45, 0.50, 0.15], [-0.45, 0.80, 0.30], [0.75, 0.75, 0.45], [-1.2, 0.30, 0.20], [-0.6, 1.5, 0.15], [-0.4, 2.3, 0.2]]
const APART := 0.30            # radians between the thing and whoever shows it: from here on they are beside each other
const THING_SHARE := 0.40      # of the picture's height
const THING_FAR := 18.0
const FIRE := 1 << 22           # physics layer 23: nothing but the bigger flames (TownMesh), for looking only

var box: DialogueBox
var on := false                # showing somebody, or on the way there

var _who: Node3D
var _tall := 0.0               # metres, when it is a thing that is shown and nobody's face
var _with: Node3D              # whoever spoke last looks at the thing too
var _place: Array = []         # [side, one of PLACES]
var _k := 1.0                  # how far along the way
var _time := EASE
var _from := {}                # {turn, out, up, see, fov}: where the way began, seen from your head
var _now := {}
var _aim := {}                 # softened, so nobody's nod moves the picture
var _off := false              # not again in this talk
var _yaw := 0.0
var _health := 0.0
var _hidden := 0.0
var _tag: Label3D              # their name over their head: the box says it already
var _tag_layers := 1
var _said := 0
var _shut_at := -1000      # the frame the box last closed
var _base_fov := 70.0
var _set_fov := -1.0
var _ball := SphereShape3D.new()
var _near := SphereShape3D.new()


var _clear_to := PackedFloat32Array()    # how much of the way out is free, at each of the STEPS
var _in := 1.0
var _run := 0                  # lines by the same speaker, seen from the same side
var _turned := false           # the one change of shoulder is made, or something was shown
var _calm := 0.0               # this way takes at least so long
var _reach := THING_FAR
static var _lane := PackedVector2Array()    # from the lens to behind the speaker, while somebody talks


func _ready() -> void:
	process_priority = 120      # after the controller, the bodies and the aim
	_ball.radius = BALL
	_near.radius = BALL * 0.85
	set_process(false)


func _exit_tree() -> void:
	_let_go()


## A line appears. `more`: how many come with it, or a question. `thing`: what the words are about. `left`: how many follow.
## `opens`: the box opens with it. Only then may a new talk begin: a first line told by nobody, or by somebody the view
## finds no place for, doesn't cost the rest of the talk its faces.
func line(who: String, more: int, thing: Node3D = null, left := 0, opens := true) -> void:
	if opens and Engine.get_process_frames() - _shut_at > 8 and not on:
		_said = 0
		_off = false
		_turned = false
	_said += more
	if _off or _said < 2 or not GameSettings.get_value("talk_camera"):
		return
	var me := box.player as Adventurer
	if me == null or not me.is_inside_tree() or not _may(me):
		return
	var speaker: Node3D = null if who == "" or who.to_lower() == "you" else PeopleVoice.body_of(who, me, true)
	if thing != null and is_instance_valid(thing) and thing.is_visible_in_tree():
		if speaker:
			_with = speaker
		if on and _who == thing:
			return
		_reach = thing.get_meta("seen_from", THING_FAR)
		if thing.global_position.distance_to(me.global_position) < _reach:
			_show_thing(me, thing)
		return
	var them := speaker
	if them == null or them == me:
		return
	if on and them == _who:
		_run += 1
		if not _turned and _said >= LONG_TALK and _run >= 3 and left >= 1 and _k >= 1.0:
			_other_shoulder(me)
		return
	var to := (them.global_position - me.global_position)
	if to.length() > 7.0 or to.length() < 0.5:
		return
	var place := _choose(me, them)
	if place.is_empty():
		return
	_tall = 0.0
	_with = null
	_begin(me, them, place)
	_hide_tag(them)


func _begin(me: Adventurer, them: Node3D, place: Array) -> void:
	if not on:
		var ctl := _controller(me)
		_yaw = ctl._yaw
		ctl.look_held = true
		_health = _life(me)
		_base_fov = ctl.camera.fov
		_now = _seen_from(me, ctl.camera.global_transform, ctl.camera.fov, them.global_position.distance_to(me.global_position))
	on = true
	_who = them
	_run = 1
	_place = place
	_aim = {}
	_hidden = 0.0
	_set_out(me)
	set_process(true)


## Once in a long talk, as a new line begins, slowly.
func _other_shoulder(me: Adventurer) -> void:
	_turned = true
	var place := _choose(me, _who, true)
	if place.is_empty():
		return
	_place = place
	_aim = {}
	_set_out(me)
	_calm = AGAIN


## Up to the shard, or whatever else somebody points at. If it can't be seen from here, the view stays where it is.
func _show_thing(me: Adventurer, thing: Node3D) -> void:
	var cam := _controller(me).camera
	var to := (thing.global_position - me.global_position) * Vector3(1, 0, 1)
	var side := signf((cam.global_position - me.global_position).dot(to.cross(Vector3.UP)))
	var best := []
	var most := -INF
	for i in THING_PLACES.size():
		for s: float in [1.0, -1.0]:
			var place := [s if side == 0.0 else s * side, THING_PLACES[i]]
			var at := _spot(me, thing, place)
			var worth := -0.03 * i - (0.0 if s > 0.0 else 0.04)
			if is_instance_valid(_with):      # whoever shows it stands beside it in the picture, not in front
				worth += minf((thing.global_position - at).angle_to(eyes(_with) - at), APART)
			if worth > most and _clear(me, thing, at):
				most = worth
				best = place
	if best.is_empty():
		return
	_turned = true
	_tall = _height_of(thing)
	_begin(me, thing, best)
	_hide_tag(_with if is_instance_valid(_with) else null)


static func _height_of(thing: Node3D) -> float:
	if thing.has_meta("tall"):
		return thing.get_meta("tall")
	var box_ := AABB()
	for m: MeshInstance3D in thing.find_children("*", "MeshInstance3D", true, false):
		var b := thing.global_transform.affine_inverse() * m.global_transform * m.get_aabb()
		box_ = b if not box_.has_volume() else box_.merge(b)
	return maxf(box_.size.y * thing.global_basis.get_scale().y, 0.5)


## The box closes: back, while you already walk.
func done() -> void:
	_shut_at = Engine.get_process_frames()
	if not on:
		return
	on = false
	_lane.clear()
	_hide_tag(null)
	var me := box.player as Adventurer
	if me == null or not is_instance_valid(me) or _now.is_empty():
		_let_go()
		return
	var ctl := _controller(me)
	if ctl:
		ctl.look_held = false
	_set_out(me)


## Other people's names fade while the view is on (NameTags asks).
static func names_away() -> bool:
	return not _lane.is_empty()


## The way of somebody who walks at `at` toward `dir`: round the two who talk, not between them or through the lens.
static func round_us(at: Vector3, dir: Vector3) -> Vector3:
	if _lane.is_empty():
		return dir
	var p := Vector2(at.x, at.z)
	var d := Vector2(dir.x, dir.z)
	var near := Geometry2D.get_closest_point_to_segment(p, _lane[0], _lane[1])
	var off := p - near
	var far := off.length()
	if far > LANE + 0.7 or far < 0.05 or d.dot(off) >= 0.0:
		return dir
	var cross := Geometry2D.get_closest_points_between_segments(p, p + d * 4.0, _lane[0], _lane[1])
	if cross[0].distance_to(cross[1]) >= LANE:
		return dir
	off /= far
	var along := off.orthogonal()
	var end := _lane[0] - _lane[1]      # round the end that is nearer to where they would cross
	if cross[1].distance_to(_lane[0]) > cross[1].distance_to(_lane[1]):
		end = -end
	if along.dot(end) < 0.0:
		along = -along
	var way := (along + off * clampf(LANE - far, 0.0, 1.0)).normalized() * d.length()
	return Vector3(way.x, dir.y, way.y)


func _hide_tag(of: Node3D) -> void:
	if is_instance_valid(_tag):
		_tag.layers = _tag_layers
	_tag = of.get_node_or_null("NameLabel") as Label3D if of else null
	if _tag:
		_tag_layers = _tag.layers
		_tag.layers = 0


func _set_out(_me: Adventurer) -> void:
	_from = _now.duplicate()
	_k = 0.0
	_calm = 0.0
	_time = 0.0       # the first frame knows how far it is


func _controller(me: Node) -> PlayerController:
	return me.get_node_or_null("PlayerController") as PlayerController


func _life(me: Node) -> float:
	var h := Combat.health_of(me)
	return h.health if h else 0.0


func _may(me: Adventurer) -> bool:
	var ctl := _controller(me)
	if ctl == null or ctl.camera == null or get_viewport().get_camera_3d() != ctl.camera or ctl.eye_blend > 0.01:
		return false
	var c := Combat.combatant_of(me)
	if Combat.is_dead(me) or me.mount != null or (c and (c.in_duel() or is_instance_valid(c.lock_target))):
		return false
	return not get_tree().get_nodes_in_group("modal_ui").any(func(n: Node) -> bool: return n.get("is_open") == true)


func _let_go() -> void:
	on = false
	_lane.clear()
	_hide_tag(null)
	_now = {}
	_who = null
	_tall = 0.0
	_with = null
	set_process(false)
	if box and is_instance_valid(box.player) and box.player.is_inside_tree():
		var ctl := _controller(box.player)
		if ctl:
			ctl.look_held = false
			if _set_fov > 0.0 and ctl.camera.fov == _set_fov:
				ctl.camera.fov = _base_fov
	_set_fov = -1.0


func _process(delta: float) -> void:
	var me := box.player as Adventurer if is_instance_valid(box.player) else null
	if me == null or not me.is_inside_tree():
		_let_go()
		return
	var ctl := _controller(me)
	if not _may(me) or _life(me) < _health - 0.01 or (on and (not is_instance_valid(_who) or not _who.is_visible_in_tree() or absf(ctl._yaw - _yaw) > 0.02)):
		_off = true
		_let_go()
		return
	_health = _life(me)
	var cam := ctl.camera
	if cam.fov != _set_fov:
		_base_fov = cam.fov
	var home := _seen_from(me, cam.global_transform, _base_fov, 4.0)
	var goal := home
	if on:
		if _who.global_position.distance_to(me.global_position) > (8.0 if _tall == 0.0 else _reach + 2.0):
			done()
		else:
			_face_each_other(me, delta)
			goal = _wanted(me, delta)
			_keep_clear(me, delta)
			var from := _spot(me, _who, _place)
			var to := _who.global_position
			if _tall > 0.0 and to.distance_to(from) > 14.0:
				to = (_with if is_instance_valid(_with) else me as Node3D).global_position
			var past := Vector2(to.x - from.x, to.z - from.z).normalized() * 0.8
			_lane = PackedVector2Array([Vector2(from.x, from.z) - past * 0.5, Vector2(to.x, to.z) + past])
	if _time <= 0.0:
		var turn := absf(wrapf(goal.turn - _from.turn, -PI, PI))
		var way := Vector2(turn * maxf(goal.out, _from.out), Vector2(goal.out - _from.out, goal.up - _from.up).length()).length()
		_time = clampf(way * 1.6 / FASTEST, maxf(EASE, _calm), maxf(1.5, _calm))
		if not GameSettings.get_value("camera_shake"):
			_k = 1.0
		_look_ahead(me, _from, goal)
	_k = minf(_k + delta / _time, 1.0)
	if not on and _k >= 1.0:
		_let_go()
		return
	_now = _between(_from, goal, smoothstep(0.0, 1.0, _k)) if _k < 1.0 else goal
	_show(me, cam)


# ---------------------------------------------------------------- where it stands

## Eyes of anybody: from their head as it stands, else as tall as they are.
static func eyes(a: Node3D) -> Vector3:
	var on_ := a.global_position
	var look: Node3D = a.get("look") if a.get("look") is Node3D else null
	if look:
		on_ = look.global_position
		var bones: Variant = look.get("_bones")
		var head := (bones as Dictionary).get("head") as Node3D if bones is Dictionary else null
		if head and head.is_inside_tree():
			return head.global_position + Vector3(0, 0.09 * look.scale.y, 0)
		return on_ + Vector3(0, 1.55 * look.scale.y, 0)
	return on_ + Vector3(0, 1.55 * a.scale.y, 0)


## The same place, told from the axis through your head: ways between two of them go round you, never through.
func _seen_from(me: Adventurer, at: Transform3D, fov: float, far: float) -> Dictionary:
	var mine := eyes(me)
	var d := at.origin - mine
	return {"turn": atan2(d.x, d.z), "out": Vector2(d.x, d.z).length(), "up": d.y, "see": at.basis.get_rotation_quaternion(), "fov": fov, "far": far}


func _between(a: Dictionary, b: Dictionary, k: float) -> Dictionary:
	return {"turn": a.turn + wrapf(b.turn - a.turn, -PI, PI) * k, "out": lerpf(a.out, b.out, k), "up": lerpf(a.up, b.up, k),
		"see": (a.see as Quaternion).slerp(b.see, k), "fov": lerpf(a.fov, b.fov, k), "far": lerpf(a.far, b.far, k)}


## Where to look: a face, or the middle of a thing.
func _face_of(them: Node3D) -> Vector3:
	return eyes(them) if them is Adventurer or them.get("look") else them.global_position


func _spot(me: Adventurer, them: Node3D, place: Array) -> Vector3:
	var mine := eyes(me)
	var to := (_face_of(them) - mine) * Vector3(1, 0, 1)
	to = to.normalized()
	var p: Array = place[1]
	var up: float = p[2]
	if up < -0.1 and _tall_of(them) == 0.0:      # the low ones are low for the one who is looked at, also from a step above
		up = clampf(_face_of(them).y - 0.2 - mine.y, up - 0.6, up)
	return mine - to * float(p[0]) + to.cross(Vector3.UP) * float(place[0]) * float(p[1]) + Vector3(0, up, 0)


static func _tall_of(them: Node3D) -> float:
	return 0.0 if them is Adventurer or them.get("look") else 1.0


func _wanted(me: Adventurer, delta: float) -> Dictionary:
	var at := _spot(me, _who, _place)
	var face := _face_of(_who) - Vector3(0, 0.03, 0)
	if _aim.is_empty():
		_aim = {"at": at, "face": face, "top": _top()}
	else:
		var k := 1.0 - exp(-7.0 * delta)
		_aim.at = (_aim.at as Vector3).lerp(at, k)
		_aim.face = (_aim.face as Vector3).lerp(face, k)
		_aim.top = lerpf(_aim.top, _top(), k)
	return _framed(me, _aim.at, _aim.face, _aim.top)


## How much of the picture is free over the box, 0 to 1.
func _top() -> float:
	return clampf((box.top() - 26.0) / maxf(get_viewport().get_visible_rect().size.y, 1.0), 0.2, 1.0)


## The face in the middle of what is free above the box, and off to the side your shoulder is not on.
func _framed(me: Adventurer, at: Vector3, face: Vector3, free: float) -> Dictionary:
	var far := maxf(at.distance_to(face), 0.4)
	var size := get_viewport().get_visible_rect().size
	var shown := maxf(SHOWN, HEAD * 1.25 / free) if _tall == 0.0 else _tall * 0.5 / THING_SHARE
	var half := clampf(shown / far, tan(deg_to_rad(9.0 if _tall == 0.0 else 5.0)), tan(deg_to_rad(29.0)))
	var down := 1.0 - 2.0 * clampf(free * 0.5, HEAD / (half * far) * 0.5 + 0.02, 0.42)       # -1 at the bottom, 1 at the top
	var side := float(_place[0]) * ASIDE * 2.0
	var d := face - at
	var yaw := atan2(-d.x, -d.z) + atan(side * half * size.x / maxf(size.y, 1.0))
	var pitch := atan2(d.y, Vector2(d.x, d.z).length()) - atan(down * half)
	return _seen_from(me, Transform3D(Basis.from_euler(Vector3(pitch, yaw, 0.0)), at), rad_to_deg(atan(half)) * 2.0, far)


func _show(me: Adventurer, cam: Camera3D) -> void:
	var mine := eyes(me)
	var out := Vector3(sin(_now.turn), 0, cos(_now.turn))
	var at := mine + out * float(_now.out) + Vector3(0, _now.up, 0)
	_in = 1.0
	if _k < 1.0 and not _clear_to.is_empty():      # on the way: in front of what stands there
		var step := _k * STEPS
		_in = lerpf(_clear_to[int(step)], _clear_to[mini(int(step) + 1, STEPS)], fmod(step, 1.0))
	at = mine + (at - mine) * _in
	cam.global_transform = Transform3D(Basis(_now.see as Quaternion), at)
	cam.fov = _now.fov
	_set_fov = cam.fov
	var still := smoothstep(0.0, 1.0, _k) if on else 1.0 - smoothstep(0.0, 1.0, _k)
	cam.h_offset *= 1.0 - still
	cam.v_offset *= 1.0 - still


# ---------------------------------------------------------------- what is in the way

## The whole way is looked over as it begins, so that the camera draws in before it comes to a post and out
## again behind it, never at once. What it can't keep clear of at that pace it passes quickly.
func _look_ahead(me: Adventurer, from: Dictionary, to: Dictionary) -> void:
	var space := me.get_world_3d().direct_space_state
	var cast := PhysicsShapeQueryParameters3D.new()
	var small := SphereShape3D.new()
	small.radius = 0.14
	cast.shape = small
	cast.collision_mask = 1
	cast.exclude = _bodies(me)
	cast.transform.origin = eyes(me)
	var free := PackedFloat32Array()
	for i in STEPS + 1:
		var on_way := _between(from, to, smoothstep(0.0, 1.0, float(i) / STEPS))
		cast.motion = Vector3(sin(on_way.turn), 0, cos(on_way.turn)) * float(on_way.out) + Vector3(0, on_way.up, 0)
		free.append(clampf(space.cast_motion(cast)[0], 0.1, 1.0))
	free[STEPS] = 1.0
	if Array(free).min() < 1.0:
		_time = maxf(_time, 0.9)
	var slope := 5.0 * _time / STEPS / maxf(maxf(from.out, to.out), 0.5)      # five metres a second
	_clear_to = free.duplicate()
	for i in STEPS + 1:
		for j in STEPS + 1:
			_clear_to[i] = minf(_clear_to[i], free[j] + slope * absi(i - j))
	for i in STEPS + 1:
		_clear_to[i] = clampf(_clear_to[i], maxf(_in - slope * i, 1.0 - slope * (STEPS - i)), _in + slope * i)


func _bodies(me: Adventurer) -> Array[RID]:
	var out: Array[RID] = [me.get_rid()]
	if is_instance_valid(_who) and _who is CollisionObject3D:
		out.append((_who as CollisionObject3D).get_rid())
	return out


## Where to look from: the places a face can be seen from, by what stands behind the head there. The side the camera is
## on already counts a little more, and so does an earlier place in the row. [] when there is none. `other`: from
## behind the other shoulder only.
func _choose(me: Adventurer, them: Node3D, other := false) -> Array:
	var cam := _controller(me).camera
	var to := (them.global_position - me.global_position) * Vector3(1, 0, 1)
	var side := signf((cam.global_position - me.global_position).dot(to.cross(Vector3.UP)))
	if side == 0.0:
		side = 1.0
	if on and not _place.is_empty() and them == _who:
		side = -float(_place[0])
	var folk := _others(me, them)
	var best := []
	var most := -INF
	for i in PLACES.size():
		var p: Array = PLACES[i]
		if -float(p[0]) > to.length() - 0.75:
			continue      # nose to nose already
		for s: float in [side] if other else [side, -side]:
			var worth := 1.0 - DEARER * i - (0.0 if s == side else OTHER_SIDE)
			if worth <= most:
				continue
			var at := _spot(me, them, [s, p])
			if not _clear(me, them, at):
				continue
			worth += _behind(me, them, at, folk) - 1.0
			if worth > most:
				most = worth
				best = [s, p]
	return best


## Whoever stands near them, and could stand beside the head in the picture.
func _others(me: Adventurer, them: Node3D) -> Array:
	return get_tree().get_nodes_in_group("players").filter(func(n: Node) -> bool:
		return n is Node3D and n != me and n != them and n.is_visible_in_tree() and n.global_position.distance_to(them.global_position) < 6.0)


## What the head is seen against, 0 to 1: the street or a bank of grass is nothing, a wall right behind it little, a
## street of houses, the Wall or the sky everything. Less with another head beside it.
func _behind(me: Adventurer, them: Node3D, at: Vector3, folk: Array) -> float:
	var space := me.get_world_3d().direct_space_state
	var skip: Array[RID] = [me.get_rid()]
	if them is CollisionObject3D:
		skip.append((them as CollisionObject3D).get_rid())
	var face := _face_of(them)
	var to := (face - at).normalized()
	var right := to.cross(Vector3.UP).normalized()
	var good := 0.0
	for y: float in [0.0, 0.16]:
		for x: float in [-0.35, -0.16, 0.16, 0.35]:
			var on_way := (to + right * x + Vector3.UP * y).normalized()
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at, at + on_way * 60.0, 1, skip))
			if hit.is_empty():
				good += 1.0
			elif (hit.normal as Vector3).y < 0.6:
				good += clampf(at.distance_to(hit.position) / 12.0, 0.2, 1.0)
	good /= 8.0
	for n: Node3D in folk:
		if (eyes(n) - at).normalized().dot(to) > 0.95:
			good -= 0.35
	return good


func _clear(me: Adventurer, them: Node3D, at: Vector3) -> bool:
	var space := me.get_world_3d().direct_space_state
	var skip: Array[RID] = [me.get_rid()]
	if them is CollisionObject3D:
		skip.append((them as CollisionObject3D).get_rid())
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _ball
	q.collision_mask = 1 | FIRE
	q.exclude = skip
	q.transform.origin = at
	if not space.intersect_shape(q, 1).is_empty():
		return false
	var face := _face_of(them)
	for goal: Vector3 in [face + Vector3(0, 0.08, 0), face - Vector3(0, 0.22, 0)]:
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at, goal, 1 | FIRE, skip))
		if not hit.is_empty() and (them is Adventurer or hit.collider is Adventurer or (hit.position as Vector3).distance_to(goal) > float(them.get_meta("tall", 0.0))):
			return false
	# not through the wall your back is against
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(eyes(me), at, 1, skip)).is_empty()


## Somebody walked in between, or they walked behind a post: after a moment, from the other side.
func _keep_clear(me: Adventurer, delta: float) -> void:
	if _k < 1.0:
		return
	var skip := _bodies(me)
	var at := _spot(me, _who, _place)
	var hit := me.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at, _face_of(_who), 1 | FIRE, skip))
	if hit.is_empty() and _hidden >= 0.0:      # a passer-by about to walk through the lens
		var near := PhysicsShapeQueryParameters3D.new()
		near.shape = _near
		near.collision_mask = 1
		near.exclude = skip
		near.transform.origin = at
		if not me.get_world_3d().direct_space_state.intersect_shape(near, 1).is_empty():
			_hidden = 0.4
	_hidden = _hidden + delta if not hit.is_empty() else maxf(_hidden - delta, 0.0)
	if _hidden < 0.4:
		return
	_hidden = -1.5
	if _tall > 0.0:
		return
	var place := _choose(me, _who)
	if not place.is_empty() and place != _place:
		_place = place
		_aim = {}
		_set_out(me)


func _face_each_other(me: Adventurer, delta: float) -> void:
	var to := _who.global_position - me.global_position
	if me.look == null or not me.look.seated:
		TurnTo.track(me, atan2(-to.x, -to.z), delta)
	var them := (_who if _tall == 0.0 else _with if is_instance_valid(_with) else null) as Adventurer
	if _tall > 0.0 and them:      # they look at it as well
		to = them.global_position - _who.global_position
	if them == null or (them.look and them.look.seated) or them.velocity.length() > 0.3:
		return
	var brain := them.get_node_or_null("GuideBrain")
	if brain:
		brain.face_point(me.global_position if _tall == 0.0 else _who.global_position * Vector3(1, 0, 1) + Vector3(0, them.global_position.y, 0))
	elif absf(wrapf(atan2(to.x, to.z) - them.rotation.y, -PI, PI)) > 0.5 or TurnTo.at(them):
		TurnTo.face(them, atan2(to.x, to.z))
