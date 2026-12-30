extends "res://scripts/outpost/stores/store_station.gd"
## Trying a bow over the Grey Goose's sill: hold to draw, aim as the arrow's weight and
## one's own arm allow, let go. Ten lent arrows a round, three butts and a wooden goose.
## Wenna lends the bows she sells; one's own may come along. Each draws, flies and looks
## as it does beyond the Wall (ItemCatalog.weapon_data), so one can feel it before buying.
## Nothing here is a weapon: arrows are only the station's, and nobody can be hit.
## What a round is good for: range_prize.gd.

const Hud := preload("res://scripts/outpost/stores/range_hud.gd")
const Prize := preload("res://scripts/outpost/stores/range_prize.gd")
const Yard := preload("res://scripts/outpost/stores/goose_yard.gd")
const ARROWS := 10
const LENT: Array[StringName] = [&"hunters_shortbow", &"yew_longbow", &"steppe_recurve"]
const EYE := Vector3(0.0, 1.70, -3.50)
const TURN := 0.42              # how far one can turn, radians
const UP := 0.30
const DOWN := 0.16
const LEAST := 0.30             # drawn less than this, the arrow stays on the string
const TIRES := 2.4              # seconds at full draw before the arm shakes
const PULL := 0.40              # how far the string comes back
const FAR_BONUS := [0, 2, 4]
const GOOSE_POINTS := 15
## the bow before the eye: at one's side, and raised
const SIDE := Vector3(0.30, -0.50, -0.74)
const HELD := Vector3(0.115, -0.150, -0.80)

signal finished(points: int)

var bows: Array[StringName] = []
var which := 0
var shot := 0                   # arrows gone
var points := 0
var marks: Array[int] = []      # what each arrow brought
var holes: Array = []           # [butt, where on its face (x, y)] of this round
var last_butt := -1
var told := ""
var state := 0                  # 3 while drawn: BowString asks
var draw_amount := 0.0
var hold_test := false          # tests hold the string with this
var _yaw := 0.0
var _pitch := 0.03
var _drawn_for := 0.0
var _up := 0.0                  # the bow, 0 at one's side .. 1 raised
var _rest_t := 0.0              # after a shot, until the next arrow is on the string
var _held := false
var _need_let_go := false
var _t := 0.0
var _kick := 0.0
var _arrows: Array = []         # {n, at, v, done}
var _bow: Node3D
var _finger: Node3D
var _nock := 0.2                # where its string rests
var _wd: Resource
var _faces: Array[Transform3D] = []
var _bell_t := 99.0


func setup(p_rooms: Node3D, p_player: Node) -> void:
	name = "RangeStation"
	_hud = Hud.new()
	super(p_rooms, p_player)
	for i in Yard.BUTTS.size():
		_faces.append(Yard.face(i, rooms.low))


## Where one stands to begin.
func spot() -> Vector3:
	return rooms.to_global(Vector3(rooms.spots.range[0].x, 0.1, rooms.spots.range[0].z))


func round_() -> int:
	if is_open:
		return 0
	shot = 0
	points = 0
	marks.clear()
	holes.clear()
	last_butt = -1
	told = ""
	done_t = 0.0
	_yaw = 0.0
	_pitch = 0.03
	_up = 0.0
	_rest_t = 0.6
	_held = false
	_need_let_go = true
	bows = LENT.duplicate()
	var own := _own_bow()
	which = 0
	if own != &"":
		if not own in bows:
			bows.push_front(own)
		which = bows.find(own)
	_enter(58.0)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_aim_view()
	_view_from = cam.transform
	_view_t = 0.0
	_finger = Node3D.new()
	rooms.add_child(_finger)
	_take(which)
	for p: String in ["BowHand", "PullHand"]:
		rooms.parts[p].visible = true
	step = "shoot"
	_pose(0.0)
	return await finished


func _own_bow() -> StringName:
	var eq: Node = player.get_node_or_null("Equipment") if is_instance_valid(player) else null
	if eq and eq.has_method("get_item"):
		var it: Dictionary = eq.get_item("main_hand")
		if it.get("weapon_type", "") == "bow":
			return StringName(it.id)
	for e: Dictionary in PlayerData.bag:
		if PlayerData.item(e.id).get("weapon_type", "") == "bow":
			return StringName(e.id)
	return &""


## Takes up bow i.
func _take(i: int) -> void:
	which = posmod(i, bows.size())
	if is_instance_valid(_bow):
		_bow.queue_free()
	var it := ItemCatalog.get_item(bows[which])
	_wd = ItemCatalog.weapon_data(bows[which])
	_bow = WeaponBuilder.build(it)
	rooms.add_child(_bow)
	var s: Node3D = _bow.get_node_or_null("String")
	_nock = s.position.z if s else 0.2
	# seen from so near, the string and its arrow are drawn as thin as they are
	var string := _bow.get_node("BowString") as BowString
	string._make()
	for half in string._half:
		half.material_override = _thread()
		half.scale = Vector3.ONE
		(half.mesh as CylinderMesh).top_radius = 0.0016
		(half.mesh as CylinderMesh).bottom_radius = 0.0016
	for c: Node3D in string._arrow.get_children():
		c.transform = Transform3D(Basis.from_scale(Vector3(0.5, 0.5, 1.0)), Vector3.ZERO) * c.transform
	_up = 0.0
	_let_down()


func _thread() -> Material:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.80, 0.73, 0.60)
	m.roughness = 0.8
	return m


func bow_name() -> String:
	return str(ItemCatalog.get_item(bows[which]).get("name", ""))


func draw_time() -> float:
	return maxf(0.25, float(_wd.bow_draw_time))


func _put_down() -> void:
	for p: String in ["BowHand", "PullHand"]:
		rooms.parts[p].visible = false
		rooms.parts[p].transform = rooms._rest[p]
	for i in ARROWS:
		rooms.parts["Arrow%d" % i].visible = true
	rooms.parts.Bell.transform = rooms._rest.Bell
	state = 0
	for a: Dictionary in _arrows:
		if is_instance_valid(a.n):
			a.n.queue_free()
	_arrows.clear()
	if is_instance_valid(_bow):
		_bow.queue_free()
	if is_instance_valid(_finger):
		_finger.queue_free()


func _left() -> void:
	finished.emit(points if marks.size() >= ARROWS else 0)


# ------------------------------------------------------------------------ the hands

func _press(ev: InputEvent) -> bool:
	if ev is InputEventMouseMotion:
		turn(-ev.relative.x * 0.0016, -ev.relative.y * 0.0016)
		return true
	if step == "done":
		if done_t > 0.9 and ev.is_pressed() and (ev is InputEventMouseButton or ev is InputEventJoypadButton or ev is InputEventKey and not ev.echo):
			_leave()
			return true
		return false
	if ev is InputEventMouseButton and ev.pressed:
		if ev.button_index in [MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_WHEEL_DOWN]:
			swap(1)
		elif ev.button_index == MOUSE_BUTTON_WHEEL_UP:
			swap(-1)
	elif ev is InputEventKey and ev.pressed and not ev.echo:
		if ev.physical_keycode in [KEY_Q, KEY_TAB]:
			swap(1)
	elif ev is InputEventJoypadButton and ev.pressed:
		if ev.button_index in [JOY_BUTTON_Y, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_RIGHT_SHOULDER]:
			swap(1)
		elif ev.button_index in [JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_LEFT_SHOULDER]:
			swap(-1)
	return ev is InputEventMouseButton


func turn(yaw: float, pitch: float) -> void:
	var heavy := lerpf(1.0, 0.62, draw_amount)      # a drawn bow turns slower
	_yaw = clampf(_yaw + yaw * heavy, -TURN, TURN)
	_pitch = clampf(_pitch + pitch * heavy, -DOWN, UP)


## Another of the bows, while none is drawn.
func swap(by: int) -> void:
	if step == "shoot" and state == 0 and bows.size() > 1:
		CombatSounds.play("sheathe", rooms.to_global(EYE), {"volume_db": -14.0})
		_take(which + by)


func _holding() -> bool:
	if hold_test:
		return true
	if DisplayServer.get_name() == "headless":
		return false
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_physical_key_pressed(KEY_SPACE):
		return true
	for pad in Input.get_connected_joypads():
		if Input.get_joy_axis(pad, JOY_AXIS_TRIGGER_RIGHT) > 0.45 or Input.is_joy_button_pressed(pad, JOY_BUTTON_A):
			return true
	return false


func _let_down() -> void:
	state = 0
	draw_amount = 0.0
	_drawn_for = 0.0


func _work(delta: float) -> void:
	_t += delta
	_bell_t += delta
	if step == "":
		return
	for pad in Input.get_connected_joypads():
		var s := Vector2(Input.get_joy_axis(pad, JOY_AXIS_RIGHT_X), Input.get_joy_axis(pad, JOY_AXIS_RIGHT_Y))
		if s.length() > 0.18:
			turn(-s.x * absf(s.x) * 0.9 * delta, -s.y * absf(s.y) * 0.7 * delta)
	if step == "done":
		done_t += delta
	elif step == "shoot":
		_rest_t = maxf(0.0, _rest_t - delta)
		var hold := _holding()
		if not hold:
			_need_let_go = false
		if state == 0 and hold and not _need_let_go and _rest_t <= 0.0 and shot < ARROWS and _view_t >= 1.0:
			state = 3
			_drawn_for = 0.0
			CombatSounds.play("bow_draw", rooms.to_global(EYE), {"volume_db": -8.0})
		elif state == 3 and not hold:
			if draw_amount >= LEAST:
				_loose()
			else:
				_let_down()
		if state == 3:
			_drawn_for += delta
			draw_amount = smoothstep(0.0, 1.0, minf(1.0, _drawn_for / draw_time()))
		if shot >= ARROWS and _arrows.all(func(a: Dictionary) -> bool: return a.done) and _rest_t <= 0.0:
			step = "done"
			done_t = 0.0
			told = Prize.settle(points)
			_up = minf(_up, 0.99)
	_fly(delta)
	_aim_view()
	_pose(delta)
	_ring()


## How unsteady the aim is: much while drawing, little once drawn, more again as the arm tires.
func sway() -> Vector2:
	if state != 3:
		return Vector2.ZERO
	var tired := maxf(0.0, _drawn_for - draw_time() - TIRES)
	var much := 0.0035 + 0.010 * (1.0 - draw_amount) + 0.006 * minf(tired, 2.5)
	return Vector2(sin(_t * 1.13) + 0.5 * sin(_t * 2.71 + 1.0), 0.8 * sin(_t * 0.87 + 2.0) + 0.5 * sin(_t * 2.23)) * much \
			+ Vector2(sin(_t * 31.0), sin(_t * 37.0)) * 0.0011 * minf(tired, 2.0)


## Which way the arrow would go now, in the rooms' space.
func aim() -> Vector3:
	var s := sway()
	return Basis.from_euler(Vector3(_pitch + s.y, _yaw + s.x, 0)) * Vector3.FORWARD


func _aim_view() -> void:
	_view_to = Transform3D(Basis.looking_at(aim()), EYE)
	if cam:
		cam.fov = lerpf(58.0, 47.0, draw_amount * draw_amount)


## Tests: turns at once to where butt i (3: the wooden goose) would be hit with a full draw.
func aim_at(i: int) -> void:
	var from := EYE
	var to: Vector3 = _faces[i].origin if i < 3 else rooms.flyer.position + Vector3(0, 0.05, 0)
	var t := from.distance_to(to) / float(_wd.bolt_speed)
	if i == 3:
		to.x = -cos((rooms.flight + t) / Yard.FLIGHT * TAU) * Yard.LINE_X
	to.y += 0.5 * Projectile.DROP.arrow * t * t
	var d := (to - from).normalized()
	var s := sway()
	_pitch = clampf(asin(d.y) - s.y, -DOWN, UP)
	_yaw = clampf(atan2(-d.x, -d.z) - s.x, -TURN, TURN)


# ------------------------------------------------------------------------ the arrows

func speed() -> float:
	return float(_wd.bolt_speed) * (0.6 + 0.4 * draw_amount)


func _loose() -> void:
	var dir := aim()
	var from := EYE + Basis.looking_at(dir) * Vector3(0.115, -0.12, -0.75)
	# it leaves beside the eye and meets the line of sight some way out, like any archer's
	var v := (EYE + dir * 14.0 - from).normalized() * speed()
	var n := Projectile.arrow_model("arrow")
	rooms.add_child(n)
	n.transform = Transform3D(Basis.looking_at(v), from)
	_arrows.append({"n": n, "at": from, "v": v, "done": false})
	(rooms.parts["Arrow%d" % (ARROWS - 1 - shot)] as Node3D).visible = false
	shot += 1
	CombatSounds.play("bow_release", rooms.to_global(EYE), {"volume_db": -5.0})
	_let_down()
	_kick = 1.0
	_shake = 0.6
	_need_let_go = true
	_rest_t = 0.75


func _fly(delta: float) -> void:
	for a: Dictionary in _arrows:
		if a.done:
			continue
		var left := delta
		while left > 0.0 and not a.done:
			var dt := minf(left, 1.0 / 120.0)
			left -= dt
			a.v.y -= Projectile.DROP.arrow * dt
			var to: Vector3 = a.at + a.v * dt
			if not _meets(a, a.at, to):
				a.at = to
			if a.at.z < -60.0 or a.at.y < -12.0:
				_mark(a, 0, "Wide")
		if is_instance_valid(a.n):
			a.n.transform = Transform3D(Basis.looking_at(a.v), a.at)


## Does this step of an arrow end in something?
func _meets(a: Dictionary, from: Vector3, to: Vector3) -> bool:
	for i in _faces.size():
		var inv := _faces[i].affine_inverse()
		var p := inv * from
		var q := inv * to
		if p.z > 0.0 and q.z <= 0.0:
			var at := p.lerp(q, p.z / (p.z - q.z))
			var r := Vector2(at.x, at.y).length()
			if r > Yard.FACE_R:
				continue
			for ring: Array in Yard.RINGS:
				if r <= ring[0]:
					_stick(a, _faces[i] * at)
					holes.append([i, Vector2(at.x, at.y)])
					last_butt = i
					var more: int = FAR_BONUS[i] if ring[1] > 1 else 0
					_mark(a, ring[1] + more, "%s  +%d" % [ring[2], ring[1] + more], ring[1] == 10)
					return true
	var fly: Node3D = rooms.flyer
	var g := fly.transform.affine_inverse()
	var gp := g * from
	var gq := g * to
	if gp.z * gq.z <= 0.0 and gp.z != gq.z:
		var at := gp.lerp(gq, gp.z / (gp.z - gq.z))
		if Yard.hits_goose(Vector2(at.x, at.y)):
			_stick(a, fly.transform * at)
			a.n.reparent(fly)
			_mark(a, GOOSE_POINTS, "The goose!  +%d" % GOOSE_POINTS, true)
			return true
	if to.z > -5.15:      # still over the sill
		return false
	var hit: Dictionary = rooms.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(rooms.to_global(from), rooms.to_global(to)))
	var end: Vector3
	if not hit.is_empty():
		end = rooms.to_local(hit.position)
	elif to.y <= rooms.low(to.x, to.z):
		end = to
	else:
		return false
	_stick(a, end)
	_mark(a, 0, "Short" if end.z > -13.0 else "Wide")
	return true


func _stick(a: Dictionary, at: Vector3) -> void:
	a.done = true
	a.at = at - a.v.normalized() * 0.24
	a.n.transform = Transform3D(Basis.looking_at(a.v), a.at)
	CombatSounds.play("arrow_stick", rooms.to_global(at), {"volume_db": 2.0})


func _mark(a: Dictionary, worth: int, word: String, best := false) -> void:
	a.done = true
	marks.append(worth)
	scores.append(worth / 10.0)
	points += worth
	judge = word
	judge_t = 0.0
	if best:
		_bell_t = 0.0
		CombatSounds.play("block_metal", rooms.to_global(rooms.spots.range[0] + Vector3(1.9, 1.2, -0.7)), {"volume_db": -12.0, "pitch": 2.1})


## The bell on the sill swings when an arrow finds the gold.
func _ring() -> void:
	var swing := 0.6 * sin(_bell_t * 17.0) * exp(-_bell_t * 2.2) if _bell_t < 4.0 else 0.0
	var bell: Transform3D = rooms._rest.Bell
	rooms.parts.Bell.transform = bell * Transform3D(Basis(Vector3.BACK, swing), Vector3.ZERO)


# ---------------------------------------------------------------------- how it looks

func _pose(delta: float) -> void:
	if not is_instance_valid(_bow) or cam == null:
		return
	var ready := step == "shoot" and (shot < ARROWS or _rest_t > 0.35)
	_up = move_toward(_up, 1.0 if ready else 0.0, delta * 2.6)
	_kick = move_toward(_kick, 0.0, delta * 3.4)
	var up := smoothstep(0.0, 1.0, _up)
	var eye := Transform3D(cam.transform.basis, cam.transform.origin)
	var idle := Vector3(0.004 * sin(_t * 1.6), 0.006 * sin(_t * 1.1), 0) * (1.0 - draw_amount)
	var at := SIDE.lerp(HELD, up) + idle + Vector3(0, -0.035, -0.05) * _kick
	var cant := lerpf(-0.95, lerpf(-0.42, -0.16, draw_amount), up)
	var turn_ := Basis(Vector3.BACK, cant) * Basis(Vector3.RIGHT, 0.10 * _kick)
	var bow := eye * Transform3D(turn_, at)
	_bow.transform = bow
	(rooms.parts.BowHand as Node3D).transform = bow
	# the other hand: on the string while there is an arrow to draw, else gone for the next one
	var back := _nock + PULL * draw_amount
	var nock := bow * Vector3(0, 0, back)
	var hand := Transform3D(bow.basis, nock)
	var fetch := smoothstep(0.0, 1.0, clampf(_rest_t / 0.35, 0.0, 1.0)) if shot > 0 else 0.0
	if not ready:
		fetch = 1.0 - up
	hand.origin += eye.basis * Vector3(0.10, -0.42, 0.10) * fetch
	(rooms.parts.PullHand as Node3D).transform = hand
	_finger.transform = Transform3D(bow.basis, bow * (Vector3(0, 0, back) + Vector3(0, 0.065, 0)))
	if state == 3:
		(_bow.get_node("BowString") as BowString).draw_with(self, _finger)


func _jolt() -> Vector3:
	return Vector3(0, 0.004 * _shake, 0.010 * _shake)
