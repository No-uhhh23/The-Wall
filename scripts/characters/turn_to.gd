class_name TurnTo
extends Node
## People turn to you like people: the head goes first, the body follows with soft ends (half round in about 0.6 s), and
## past 60 degrees the feet step. Whoever starts a talk calls face() and goes on: nothing waits for the turn.
##   TurnTo.face(body, yaw)          turns by itself and is gone when it is done (nothing runs while nobody turns)
##   TurnTo.track(body, yaw, delta)  one tick, for those who follow you with their eyes every tick anyway
## One of the two at a time for the same person; asking again on the way only moves the goal.

const QUICK := 11.0           # how hard the spring pulls
const FASTEST := 9.5          # radians a second: 9 degrees a frame at 60
const THERE := 0.004
const STEPS_FROM := PI / 3.0

var goal := 0.0
var _body: Node3D


static func face(body: Node3D, yaw: float) -> void:
	if body is Adventurer and (body as Adventurer).look and (body as Adventurer).look.seated:
		return
	var t := at(body)
	if t == null:
		if absf(angle_difference(body.rotation.y, yaw)) < THERE:
			return
		t = TurnTo.new()
		t.name = "TurnTo"
		t._body = body
		body.add_child(t)
	t.goal = yaw


static func face_point(body: Node3D, p: Vector3) -> void:
	var to := p - body.global_position
	if Vector2(to.x, to.z).length() > 0.05:
		face(body, atan2(-to.x, -to.z))


## The turn under way, or null.
static func at(body: Node3D) -> TurnTo:
	var t := body.get_node_or_null(^"TurnTo") as TurnTo
	return t if t and not t.is_queued_for_deletion() else null


## One tick of it. true: there.
static func track(body: Node3D, yaw: float, delta: float) -> bool:
	var look: CharacterLook = (body as Adventurer).look if body is Adventurer else null
	var left := angle_difference(yaw, body.rotation.y)
	if look == null:
		body.rotation.y = rotate_toward(body.rotation.y, yaw, minf(absf(left) * 6.0, FASTEST) * delta)
		return absf(left) < THERE * 4.0
	if not look.is_turning():      # a turn broken off long ago leaves no swing behind
		look.turn_speed = 0.0
		look.turn_steps = false
	var speed := look.turn_speed
	if absf(left) < THERE and absf(speed) < 0.05:
		body.rotation.y = yaw
		look.turn_speed = 0.0
		return true
	if absf(left) > 2.8 and left * speed > 0.0:
		left -= signf(left) * TAU      # nearly half round: go on the way they were going
	look.turn_steps = look.turn_steps or absf(left) > STEPS_FROM
	# a critically damped spring, the same at any frame rate
	var pull := speed + QUICK * left
	var e := exp(-QUICK * delta)
	var now := (left + pull * delta) * e
	speed = clampf((speed - QUICK * pull * delta) * e, -FASTEST, FASTEST)
	var step := clampf(now - left, -FASTEST * delta, FASTEST * delta)
	body.rotation.y = wrapf(body.rotation.y + step, -PI, PI)
	look.turn_speed = speed
	look.turning(-(left + step))
	return false


func _physics_process(delta: float) -> void:
	if (_body is CharacterBody3D and (_body as CharacterBody3D).velocity.length() > 0.5) or track(_body, goal, delta):
		if _body is Adventurer and (_body as Adventurer).look:
			(_body as Adventurer).look.turn_speed = 0.0
		queue_free()
