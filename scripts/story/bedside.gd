extends "res://scripts/housing/garden/fountain_seat.gd"
## Sitting with one of those who don't wake (LongSleep.sit_with). You walk over to the stool, sit down beside the bed,
## the picture comes round to their face, somebody says who they are, and then it is quiet for as long as you stay.
## All of the sitting is the fountain bench's; here are only the place, the picture and the words.

const SleeperBed := preload("res://scripts/story/sleeper_bed.gd")

const EYE := Vector3(0.95, 1.45, 0.34)          # over the far side of the bed, their face and yours in one picture
const FACE := Vector3(-0.32, 0.80, -0.66)
const FOV := 40.0

var _words := ""
var _low := 1.0           # 1 while the words stand at the foot of the picture: their face is kept clear above them


func _ready() -> void:
	add_to_group("modal_ui")
	set_process(false)
	set_process_input(false)       # the first presses belong to the words


func sit_by(bed: Node3D, p_hosts: Node, words: String) -> void:
	if is_open:
		return
	court = bed
	hosts = p_hosts
	player = hosts.player
	_words = words
	_low = 1.0
	bed.close = true
	_names(false)             # the words say it already
	await sit(0.0)
	_names(true)
	if is_instance_valid(bed):
		bed.close = false


func _names(on: bool) -> void:
	for bed: Variant in get_parent()._lying.values():
		if is_instance_valid(bed) and is_instance_valid(bed.body):
			(bed.body.get_node("NameLabel") as Node3D).visible = on


## The bench's measures, on a line from the bed's middle out over the stool.
func spot(_a: float, r: float, up := 0.0) -> Vector3:
	if not is_instance_valid(court):
		return player.global_position + Vector3(0, up, 0)
	var x := SleeperBed.SEAT.x + (SEAT_R - r) * 0.44
	return court.to_global(Vector3(x, up, SleeperBed.SEAT.z))


func _settled() -> void:
	while _k < 0.8 and is_inside_tree():
		await get_tree().process_frame
	if is_inside_tree() and is_instance_valid(court):
		await hosts.dialogue.say([["", _words]])
	_stay = 0.0


func _process(delta: float) -> void:
	if not is_instance_valid(court):       # they woke
		_leave = true
		return
	if hosts.dialogue.is_open:
		_stay = minf(_stay, 0.5)           # nobody walks off in the middle of a sentence
	super(delta)
	if seated and _k >= 1.0 and not hosts.dialogue.is_open:
		_low = move_toward(_low, 0.0, delta * 0.4)
	if get_parent().shard >= 0.0:          # the raid
		_leave = true


func _through(on: bool) -> void:
	if is_instance_valid(court):
		super(on)


func _pose(turn: float, rate: float, nod := 0.0) -> void:
	super(clampf(turn, -0.42, 0.42) * 0.4 + 0.18, rate, nod - 0.16)       # down at the face on the pillow


func _want() -> Array:
	if _hand > 0.0 or _shot < 0 or not is_instance_valid(court):
		return super()
	var creep := 0.5 - 0.5 * cos(_stay * 0.09)       # it never quite stands still
	var eye: Vector3 = court.to_global(EYE + Vector3(-0.16, -0.05, 0.16) * creep)
	var low := smoothstep(0.0, 1.0, _low)
	return [Transform3D(Basis.looking_at(court.to_global(FACE - Vector3(0, 0.21, 0) * low) - eye), eye), FOV - 3.0 * creep + 14.0 * low]


func _say_keys() -> void:
	Controls.say(_hint, "{interact}  stand up")
	_hint.modulate = Color(0.95, 0.91, 0.82, 0.0)
	var tw := _hint.create_tween()
	tw.tween_property(_hint, "modulate:a", 0.85, 1.2)
	tw.tween_interval(5.0)
	tw.tween_property(_hint, "modulate:a", 0.0, 2.0)
