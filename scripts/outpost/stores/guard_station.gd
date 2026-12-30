extends "res://scripts/outpost/stores/store_station.gd"
## Holding a shield against the Armory's practice arm: its beam swings in from the left
## or the right, its flail drops from above. Bring the shield there as the blow lands.
## Twelve blows, faster and faster. What it's good for: armory_fit.gd.

const Hud := preload("res://scripts/outpost/stores/guard_hud.gd")
const Fit := preload("res://scripts/outpost/stores/armory_fit.gd")
const BLOWS := 12
const SLOW := 1.45              # seconds from drawing back to landing, first blow and last
const FAST := 0.80
const CLEAN := 0.085            # seconds either side of the moment
const FAIR := 0.19
const DRAW := 0.52              # part of a blow that is drawing back
## side -> where the shield goes (from the arm's foot), turned (yaw, pitch); where the arm's part ends up
const SIDES := {
	"left": {"at": Vector3(-0.40, 1.34, 1.10), "yaw": 48.0, "pitch": 0.0, "part": "Beam", "axis": Vector3.UP, "land": 62.0, "through": 84.0},
	"right": {"at": Vector3(0.40, 1.34, 1.10), "yaw": -48.0, "pitch": 0.0, "part": "Beam", "axis": Vector3.UP, "land": -62.0, "through": -84.0},
	"high": {"at": Vector3(0.0, 1.74, 1.12), "yaw": 0.0, "pitch": 52.0, "part": "Flail", "axis": Vector3.RIGHT, "land": 84.0, "through": 104.0},
}
const EYE := Vector3(0.0, 1.62, 1.86)
const LOW := Vector3(0.0, 1.06, 1.36)       # the shield between two blows

signal finished(score: float)

var blow := 0
var side := ""
var told := ""                  # what it brought, for the last words
var marks: Array[String] = []   # each blow's judgement
var _foot := Vector3.ZERO
var _t := 0.0                   # seconds into this blow; before 0 a breath
var _long := SLOW               # its length
var _met := ""                  # the side the shield went to for this blow
var _off := 0.0                 # how far from the moment
var _settled := false
var _back := 0.0                # seconds since it was thrown back or went through
var _through := false
var _raise := 0.0               # the shield, 0 low .. 1 up
var _at := ""                   # which side it is up on
var _kick := 0.0
var _rng := RandomNumberGenerator.new()
var _swung := false
var _guard_rest := Transform3D()
var _beam_rest := Transform3D()
var _flail_rest := Transform3D()


func setup(p_rooms: Node3D, p_player: Node) -> void:
	name = "GuardStation"
	_hud = Hud.new()
	super(p_rooms, p_player)
	_foot = rooms.spots.arm[0] - Vector3(0, 1.36, 0)
	_rng.randomize()


## Where one stands to begin.
func spot() -> Vector3:
	return rooms.to_global(Vector3(rooms.spots.guard[0].x, 0.1, rooms.spots.guard[0].z))


func bout() -> float:
	if is_open:
		return 0.0
	marks.clear()
	blow = 0
	told = ""
	done_t = 0.0
	_enter(66.0)
	_guard_rest = rooms.parts.Guard.transform
	_beam_rest = rooms.parts.Beam.transform
	_flail_rest = rooms.parts.Flail.transform
	rooms.parts.Guard.visible = true
	_look(_foot + EYE, _foot + Vector3(0, 1.42, 0))
	step = "guard"
	_raise = 0.0
	_kick = 0.0
	_next(1.5)
	return await finished


func _put_down() -> void:
	rooms.parts.Guard.visible = false
	rooms.parts.Guard.transform = _guard_rest
	rooms.parts.Beam.transform = _beam_rest
	rooms.parts.Flail.transform = _flail_rest


func _left() -> void:
	finished.emit(total() if marks.size() >= BLOWS else 0.0)


func _press(ev: InputEvent) -> bool:
	var s := ""
	if ev is InputEventMouseButton:
		s = {MOUSE_BUTTON_LEFT: "left", MOUSE_BUTTON_RIGHT: "right", MOUSE_BUTTON_MIDDLE: "high"}.get(ev.button_index, "")
	elif ev is InputEventKey and not ev.echo:
		s = {KEY_A: "left", KEY_LEFT: "left", KEY_D: "right", KEY_RIGHT: "right", KEY_W: "high", KEY_UP: "high", KEY_SPACE: "high", KEY_ENTER: "high", KEY_E: "high"}.get(ev.physical_keycode, "")
	elif ev is InputEventJoypadButton:
		s = {JOY_BUTTON_DPAD_LEFT: "left", JOY_BUTTON_X: "left", JOY_BUTTON_DPAD_RIGHT: "right", JOY_BUTTON_A: "right", JOY_BUTTON_DPAD_UP: "high", JOY_BUTTON_Y: "high"}.get(ev.button_index, "")
	if s != "" and ev.is_pressed():
		raise(s)
	return s != ""


## The shield goes to that side. The first time during a swing is the one that counts.
func raise(where: String) -> void:
	if step == "done":
		if done_t > 0.9:
			_leave()
		return
	if step != "guard":
		return
	_at = where
	_raise = maxf(_raise, 0.25)
	if _settled or _met != "" or _t < _long * DRAW * 0.8:
		return
	_met = where
	_off = _t - _long
	if _off >= 0.0:
		_land()


# ----------------------------------------------------------------------- the blows

func _next(breath: float) -> void:
	var was := side
	side = ["left", "right", "high"][_rng.randi() % 3]
	if side == was and _rng.randf() < 0.6:
		side = "left" if was != "left" else "right"
	_long = lerpf(SLOW, FAST, blow / float(BLOWS - 1))
	_t = -breath
	_met = ""
	_settled = false
	_through = false
	_swung = false
	_back = 0.0


## Seconds until it lands, for the picture of it.
func left() -> float:
	return _long - _t


func _land() -> void:
	_settled = true
	_back = 0.0
	judge_t = 0.0
	var a := absf(_off)
	var here: Vector3 = rooms.to_global(_foot + SIDES[side].at)
	if _met == "":
		judge = "Too late"
	elif _met != side:
		judge = "Wrong side"
	else:
		judge = "Clean" if a <= CLEAN else ("Good" if a <= FAIR else "Too soon")
	var s: float = {"Clean": 1.0, "Good": 0.7, "Too soon": 0.35}.get(judge, 0.0)
	scores.append(s)
	marks.append(judge)
	_through = s <= 0.0
	if _through:
		_shake = 7.0
		CombatSounds.play("hit_blunt", here, {"volume_db": -9.0})
	else:
		_kick = 1.4 if judge == "Too soon" else (0.55 if judge == "Clean" else 0.9)
		_shake = 1.2 + _kick
		CombatSounds.play("block_wood", here, {"volume_db": -6.0})
		if judge == "Clean":
			CombatSounds.play("block_metal", here, {"volume_db": -13.0, "pitch": 1.15})
		_dust(here)


func _dust(at: Vector3) -> void:
	var p: CPUParticles3D = rooms.sparks(18, 0.45, 0.009, Color(0.42, 0.33, 0.22))      # splinters
	p.one_shot = true
	p.explosiveness = 0.95
	p.direction = Vector3(0, 0.4, 1)
	p.spread = 70.0
	p.initial_velocity_max = 1.1
	rooms.add_child(p)
	p.global_position = at
	p.restart()
	get_tree().create_timer(0.9, false).timeout.connect(p.queue_free)


func _work(delta: float) -> void:
	if step == "done":
		done_t += delta
	elif step == "guard":
		_t += delta
		if not _swung and _t > _long * DRAW:
			_swung = true
			CombatSounds.play("swing_heavy", rooms.to_global(_foot + SIDES[side].at), {"volume_db": -11.0, "pitch": lerpf(0.8, 1.0, blow / 11.0)})
		if not _settled:
			if _met != "" and _t >= _long or _t > _long + FAIR:
				_land()
		else:
			_back += delta
			if _back > lerpf(0.55, 0.34, blow / float(BLOWS - 1)):
				blow += 1
				if blow >= BLOWS:
					step = "done"
					done_t = 0.0
					told = Fit.settle(total())
				else:
					_next(0.0 if blow > 6 and _rng.randf() < 0.45 else 0.3)
	_pose(delta)


## The arm and the shield, as they are now.
func _pose(delta: float) -> void:
	var s: Dictionary = SIDES[side]
	var draw := -20.0 * signf(s.land)
	var a := 0.0
	if step == "guard" and _t > 0.0:
		if _settled:
			var from: float = s.through if _through else s.land
			a = lerpf(from, 0.0, ease(clampf(_back / 0.34, 0.0, 1.0), 0.6 if _through else 0.35))
		else:
			var k := _t / _long
			if k < DRAW:
				a = draw * sin(k / DRAW * PI * 0.5)
			elif k <= 1.0:
				a = lerpf(draw, s.land, pow((k - DRAW) / (1.0 - DRAW), 2.2))
			else:
				a = lerpf(s.land, s.through, clampf((k - 1.0) * _long / FAIR, 0.0, 1.0))
	for part: String in ["Beam", "Flail"]:
		var rest: Transform3D = _beam_rest if part == "Beam" else _flail_rest
		_place(part, rest * Transform3D(Basis(s.axis, deg_to_rad(a)), Vector3.ZERO) if part == s.part else rest)
	# the shield: quick up, slower down
	var busy := _met != "" and (not _settled or _back < 0.16)
	_raise = move_toward(_raise, 1.0 if busy else 0.0, delta * (11.0 if busy else 4.0))
	_kick = move_toward(_kick, 0.0, delta * 5.0)
	var up := smoothstep(0.0, 1.0, _raise)
	var to: Dictionary = SIDES[_at if _at != "" else "left"]
	var sway := Vector3(0.008 * sin(judge_t * 1.7), 0.006 * sin(judge_t * 2.3), 0)
	var pos := LOW.lerp(to.at, up) + sway + Vector3(0, 0, 0.11) * _kick
	var turn := Basis(Vector3.UP, deg_to_rad(to.yaw * up)) * Basis(Vector3.RIGHT, deg_to_rad(lerpf(-14.0, to.pitch, up) - 7.0 * _kick))
	_place("Guard", Transform3D(turn, _foot + pos))


func _jolt() -> Vector3:
	return Vector3(0.012 * _shake * sin(judge_t * 60.0), -0.007 * _shake, 0.006 * _shake)
