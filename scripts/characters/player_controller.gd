class_name PlayerController
extends Node
## Reads keyboard and mouse and turns them into intent for the parent
## Adventurer. Also drives the third-person camera.
## Only the local player has one of these.

@export var mouse_sensitivity: float = 0.0025
@export var min_pitch_deg: float = -70.0
@export var max_pitch_deg: float = 35.0

@onready var body: Adventurer = get_parent()
@onready var pivot: Node3D = $"../CameraPivot"
@onready var camera: Camera3D = $"../CameraPivot/SpringArm3D/Camera3D"

var _yaw: float = 0.0
var _pitch: float = -0.25
var _cam_y := 0.0
var _cam_ready := false

## Aiming hooks, written by PlayerCombatInput every frame:
## aim_sens_scale slows the mouse while zoomed in; eye_blend moves the camera
## pivot from over the shoulders (0) into the eyes (1) for first-person aim.
var aim_sens_scale := 1.0
var look_held := false       # somebody talks and their face is shown (TalkView): the view you had waits for you
var eye_blend := 0.0
## And while locked on, eased there already: metres further aside and higher, radians of tilt, and how much (0 to 1)
## the view turns in to put a foe `lock_gap` metres away just right of the middle, with you on the left.
var lock_side := 0.0
var lock_lift := 0.0
var lock_tilt := 0.0
var lock_turn := 0.0
var lock_gap := 0.0
var _fallen := 0.0          # you lie there: the view rises over you, and you are in the middle of it
var _eye := Vector3.INF
const SIDE := 0.62           # metres to the right of your own back
var _side := SIDE
var _arm: CameraArm
var _unseen := 0.0           # seconds you walk about hidden


func _ready() -> void:
	# Run after the body's look has placed itself for this frame, so the
	# camera follows the smooth (in-between-ticks) position, not the stepped one.
	process_priority = 10
	# Read the keys before the body moves in the same physics tick (the body
	# is our parent, so by default it would tick first and use last tick's
	# input: one frame of lag on every press). PlayerAssist (-20) still runs
	# before this so its sprint hint lands in time.
	process_physics_priority = -10
	# Snappier starts, stops and turns for the local player only (NPCs keep
	# the softer defaults). Mounts save and restore these while riding.
	body.acceleration = 60.0
	body.turn_speed = 16.0
	# The pivot is top_level so the camera does not spin when the body turns.
	pivot.top_level = true
	_arm = CameraArm.new(body, pivot, $"../CameraPivot/SpringArm3D", camera)
	camera.current = true
	var plate := body.get_node_or_null("NameLabel") as Node3D
	if plate:
		plate.visible = false   # you know who you are
	# Player options from the settings screen (GameSettings).
	camera.add_to_group("player_camera")
	camera.fov = GameSettings.get_value("fov")
	# Hear from your character, facing where the camera looks.
	var ears := PlayerEars.new()
	ears.name = "PlayerEars"
	ears.camera = camera
	ears.body = body
	body.add_child.call_deferred(ears)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and look_held:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var sens: float = mouse_sensitivity * float(GameSettings.get_value("mouse_sensitivity")) * aim_sens_scale
		var invert := -1.0 if GameSettings.get_value("invert_y") else 1.0
		_yaw -= event.relative.x * sens
		_pitch -= event.relative.y * sens * invert
		_pitch = clampf(_pitch, deg_to_rad(min_pitch_deg), deg_to_rad(max_pitch_deg))
	elif event.is_action_pressed("toggle_mouse") and get_tree().get_first_node_in_group("game_menu") == null:      # (Esc is the menu's, even while it may not open)
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		else:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _physics_process(_delta: float) -> void:
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var dir := Vector3(input.x, 0.0, input.y).rotated(Vector3.UP, _yaw)
	body.move_intent = dir
	body.hands_on = Engine.get_physics_frames()
	body.wants_sprint = Input.is_action_pressed("sprint")
	if Input.is_action_just_pressed("jump") and not Controls.is_spent():
		body.wants_jump = true
	body.wants_rise = Input.is_action_pressed("jump")


func _process(delta: float) -> void:
	var at := body.global_position
	if body.look and is_instance_valid(body.look):
		at = body.look.footing()
	# Height follows softly, so bumps, steps and slopes don't jolt the view;
	# big changes (jumps, falls, travel) still catch up fast.
	var gap := at.y - _cam_y
	if not _cam_ready or absf(gap) > 3.0:
		_cam_y = at.y
		_cam_ready = true
	else:
		var rate := 14.0 if absf(gap) < 0.6 else 24.0
		_cam_y += gap * (1.0 - exp(-rate * delta))
	# Over the right shoulder, so your own back is never under the crosshair.
	var lift := 0.0
	if body.look and is_instance_valid(body.look):
		lift = body.look.saddle_lift() * 0.75
	var shoulder := Vector3(at.x, _cam_y + 1.68 + lift, at.z)
	if lock_lift > 0.005 and body.is_inside_tree():
		var roof := _arm.ray(body.get_world_3d().direct_space_state, shoulder, shoulder + Vector3.UP * (lock_lift + 0.3))
		shoulder.y += lock_lift if roof.is_empty() else clampf(roof.position.y - shoulder.y - 0.3, 0.0, lock_lift)
	var room := _room_beside(shoulder)
	_side = minf(lerpf(_side, room, 1.0 - exp(-10.0 * delta)), room)      # never into the wall itself
	shoulder += Basis(Vector3.UP, _yaw).x * _side
	var eye := _eye_point()
	if eye_blend > 0.001 and eye != Vector3.INF:
		# Follow the head softly so the walk bob doesn't shake the sights.
		_eye = eye if _eye == Vector3.INF or _eye.distance_to(eye) > 1.0 \
				else _eye.lerp(eye, 1.0 - exp(-30.0 * delta))
		pivot.global_position = shoulder.lerp(_eye, eye_blend)
	else:
		_eye = Vector3.INF
		pivot.global_position = shoulder
	_fallen = lerpf(_fallen, 1.0, 1.0 - exp(-2.2 * delta)) if body.is_dead() else 0.0
	if _fallen > 0.0:
		pivot.global_position = pivot.global_position.lerp(_lying(at), _fallen)
	# Aiming may raise the pitch limit; ease back inside it afterwards.
	var hi := deg_to_rad(max_pitch_deg)
	if _pitch > hi:
		_pitch = lerpf(_pitch, hi, 1.0 - exp(-8.0 * delta))
	# The view turns, `_yaw` doesn't: forward still leads straight to the foe.
	var turn := lock_turn * (atan(_side / (_arm.arm.spring_length + lock_gap)) + 0.03) if lock_turn > 0.001 else 0.0
	pivot.rotation = Vector3(lerpf(_pitch + lock_tilt, clampf(_pitch, -0.9, -0.55), _fallen), _yaw + turn, 0.0)
	_arm.place(delta, _side * (1.0 - eye_blend) * (1.0 - _fallen))
	_be_seen(delta)


## Some work and scenes hide you while another camera looks. Whatever goes wrong there: once the keys and the view are
## yours again, so is your body.
func _be_seen(delta: float) -> void:
	var look: Node3D = body.look if is_instance_valid(body.look) else null
	if (body.visible and (look == null or look.visible)) or not is_physics_processing() or not camera.is_current():
		_unseen = 0.0
		return
	_unseen += delta
	if _unseen > 0.4:
		_unseen = 0.0
		push_warning("The player was left hidden: shown again.")
		body.visible = true
		if look:
			look.visible = true


## What the view turns about while you lie there: a little this side of you, so you and whoever stands over you are clear of the words.
func _lying(at: Vector3) -> Vector3:
	var hips: Node3D = body.look.get_slot("hips") if body.look and is_instance_valid(body.look) else null
	return (hips.global_position if hips and hips.is_inside_tree() else at) + Vector3(0, 0.1, 0) + Basis(Vector3.UP, _yaw).z * 0.35


## How far right of you the camera can sit: less when a wall is in the way.
func _room_beside(from: Vector3) -> float:
	var side := SIDE + lock_side
	if not body.is_inside_tree():
		return side
	var hit := _arm.ray(body.get_world_3d().direct_space_state, from, from + Basis(Vector3.UP, _yaw).x * (side + 0.3))
	return side if hit.is_empty() else clampf(from.distance_to(hit.position) - 0.3, 0.0, side)


## Just in front of the eyes, from the look's head bone (faces -Z).
func _eye_point() -> Vector3:
	if body.look == null or not is_instance_valid(body.look):
		return Vector3.INF
	var head := body.look.get_slot("head")
	if head == null or not head.is_inside_tree():
		return Vector3.INF
	var hd: Vector4 = CharacterLook.DIMS.get(body.look.sex, CharacterLook.DIMS["male"]).head
	return head.global_transform * Vector3(0.0, hd.w + 0.01, -hd.z - 0.06)
