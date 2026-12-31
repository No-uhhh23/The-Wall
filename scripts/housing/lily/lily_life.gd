extends Node
## Living in the house over the shop, for a player who is Lily: her bed (sleep
## until morning, or doze until evening) and her chest (Stash.LILY). Added by
## ApothecaryHome.
##
## Sleep has no black screen in the middle: she lies down, the room dims, the
## night goes by outside the windows and the morning comes up on her.

const Plan := preload("res://scripts/housing/lily/lily_plan.gd")
const Sfx := preload("res://scripts/alchemy/alchemy_sfx.gd")
const EVENING := 19.0
const NIGHT_SECONDS := 6.5      # how long the hours take to pass

signal lay_down
signal got_up

var home: Node3D
var hosts: Node
var player: Node3D
var asleep := false

var _held: Array[Node] = []
var _cam: Camera3D
var _hid: Array = []


func setup(p_home: Node3D) -> void:
	home = p_home
	name = "LilyLife"
	home.add_child(self)
	_wire.call_deferred()


func _wire() -> void:
	var main := home.get_parent()
	for i in 3000:
		hosts = main.get_node_or_null("OutpostHosts")
		if hosts and hosts.get("dialogue"):
			break
		await get_tree().process_frame
		if not is_inside_tree():
			return
	if hosts == null:
		return
	player = main.get_node("Player")
	hosts.add_interaction(_bed_at, 1.5, bed_prompt, use_bed, func() -> bool: return not asleep)
	hosts.add_interaction(func() -> Vector3: return at(Plan.CHEST), 1.7, func() -> String: return "Open your chest", use_chest, func() -> bool: return not asleep)


## A place in the house (LilyPlan) in the world.
func at(p: Vector3) -> Vector3:
	return home.front_door + home.global_basis * (p - Vector3(0, 0, 4.0))


# ------------------------------------------------------------------- the chest

func use_chest() -> void:
	var menu: StashMenu = get_node("/root/Essentials").stash_menu
	if menu == null:
		return
	home.get_tree().call_group("lily_chest", "open_lid", true)
	Sfx.play(self, "cork", 0.6, -14.0)
	await menu.visit(Stash.LILY)
	home.get_tree().call_group("lily_chest", "open_lid", false)


# --------------------------------------------------------------------- the bed

func _bed_at() -> Vector3:
	return BedSide.meets(player, Transform3D(home.global_basis, at(Plan.BED) - Vector3(0, 0.6, 0)), Plan.BED_HALF)


static func bedtime() -> bool:
	return WorldTime.hour() >= EVENING - 0.5 or WorldTime.hour() < 5.0


func bed_prompt() -> String:
	return "Sleep until morning" if bedtime() else "Lie down"


func use_bed() -> void:
	if asleep:
		return
	if bedtime():
		await sleep_until(WorldTime.WAKE_HOUR, true)
		return
	match await hosts.dialogue.ask("", "It is %s. Your own bed, and nobody at the door." % WorldTime.clock_text(),
			["Doze until evening.", "Sleep until morning.", "Not yet."]):
		0: await sleep_until(EVENING, false)
		1: await sleep_until(WorldTime.WAKE_HOUR, true)


## Lies down, lets the hours pass, gets up at `hour`. A whole night counts as
## one (shops restock, the story moves on); a doze only moves the clock.
func sleep_until(hour: float, night: bool) -> void:
	asleep = true
	_hold(true)
	await hosts.fade_to(1.0, 0.7)
	_lie_down()
	lay_down.emit()
	await hosts.fade_to(0.0, 1.3)
	Sfx.play(self, "chime", 0.5, -20.0)
	await get_tree().create_timer(1.4, false).timeout
	var from := WorldTime.minutes
	var span := fposmod(hour - WorldTime.hour(), 24.0) * 60.0
	var tw := create_tween()
	tw.tween_method(func(k: float) -> void: WorldTime.minutes = from + span * k, 0.0, 0.9995, NIGHT_SECONDS * clampf(span / 600.0, 0.55, 1.0)) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tw.finished
	if night:
		# GameClock sees the night and moves on to the hour itself, within three seconds
		SaveGame.nights_slept += 1
	else:
		WorldTime.advance_to_hour(hour)
	var h := Combat.health_of(player)
	if h and not h.is_dead():
		h.heal(h.max_health, false)
	_eyes(0.0)
	Sfx.play(self, "chime", 1.0, -20.0)
	await _sit_up()
	await hosts.fade_to(1.0, 0.45)
	_get_up()
	got_up.emit()
	await hosts.fade_to(0.0, 0.8)
	_hold(false)
	asleep = false
	Journey.save()
	hosts.toast("%s. You feel rested." % WorldTime.clock_text(hour))


func _driver() -> Node:
	var look = player.get("look")
	return look.get_node_or_null("PoseDriver") if look else null


## Her arms lie at her sides, under the quilt.
const ARMS_IN := {"shoulder_l": Vector3(-0.02, 0, 0.22), "shoulder_r": Vector3(-0.02, 0, -0.22), "elbow_l": Vector3(0.12, 0, 0), "elbow_r": Vector3(0.12, 0, 0),
	"hand_l": Vector3.ZERO, "hand_r": Vector3.ZERO}


func _lie_down() -> void:
	var head: Vector3 = home.global_basis * Plan.BED_HEAD
	player.global_position = at(Plan.BED)
	player.rotation.y = atan2(head.x, head.z)
	player.set("velocity", Vector3.ZERO)
	player.reset_physics_interpolation()
	var d := _driver()
	if d:
		d.lie = d.BED_LIE.merged(ARMS_IN, true)
		d.begin_wake(true)
	_eyes(1.0)
	home.get_tree().call_group("lily_bed", "tuck_in", true)
	_covered(true)
	_cam = Camera3D.new()
	_cam.fov = 46.0
	_cam.near = 0.05
	home.add_child(_cam)
	_cam.global_position = at(Plan.BED_VIEW[0])
	_cam.look_at(at(Plan.BED_VIEW[1]))
	_cam.make_current()
	# the camera leans in a little while she sleeps
	var tw := _cam.create_tween()
	tw.tween_property(_cam, "global_position", at(Plan.BED_VIEW[0]).lerp(at(Plan.BED_VIEW[1]), 0.22), 12.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	# only the clock stays on screen: it is worth watching
	for l in home.get_parent().find_children("*", "CanvasLayer", true, false):
		if l != hosts.hud and not l is ClockHud and l.visible:
			l.visible = false
			_hid.append(l)


## Under the quilt, which is shaped over her legs alone, her wide skirt would come through: it is put away meanwhile.
func _covered(on: bool) -> void:
	var look = player.get("look")
	var worn: Node = look.get_node_or_null("VrmBody") if look else null
	if worn and worn.skirt:
		worn.skirt.tucked(on)


func _sit_up() -> void:
	var d := _driver()
	if d == null:
		return
	home.get_tree().call_group("lily_bed", "tuck_in", false)
	_covered(false)
	d.release_wake()
	for i in 240:
		await get_tree().process_frame
		if d._wake_cued >= 2:
			break


func _get_up() -> void:
	_covered(false)
	var d := _driver()
	if d:
		d.end_wake()
		d.lie = d.BED_LIE
	player.global_position = at(Plan.BED_SIDE)
	player.reset_physics_interpolation()
	var into: Vector3 = at(Plan.BED_SIDE) - at(Plan.BED)
	player.rotation.y = atan2(-into.x, -into.z)
	var pc := player.get_node_or_null("PlayerController")
	if pc:
		pc.set("_yaw", player.rotation.y)
		(pc.get("camera") as Camera3D).make_current()
	if _cam:
		_cam.queue_free()
		_cam = null
	for l in _hid:
		if is_instance_valid(l):
			l.visible = true
	_hid.clear()


## VRoid's own eyelids (Lily keeps the blink shapes: tools/slim_vrm.py).
func _eyes(shut: float) -> void:
	var look = player.get("look")
	if look == null:
		return
	for mi: MeshInstance3D in look.find_children("*", "MeshInstance3D", true, false):
		var i := mi.find_blend_shape_by_name(&"Fcl_EYE_Close") if mi.mesh is ArrayMesh else -1
		if i >= 0:
			var was := mi.get_blend_shape_value(i)
			var tw := create_tween()
			tw.tween_method(func(v: float) -> void: mi.set_blend_shape_value(i, v), was, shut, 0.35)


func _hold(on: bool) -> void:
	if on:
		for n in ["PlayerController", "PlayerCombatInput"]:
			var c := player.get_node_or_null(n)
			if c and c.is_physics_processing():
				c.set_physics_process(false)
				_held.append(c)
		player.set("move_intent", Vector3.ZERO)
		player.set("wants_jump", false)
		player.set("wants_sprint", false)
		if player.is_physics_processing():
			player.set_physics_process(false)
			_held.append(player)
	else:
		for c in _held:
			if is_instance_valid(c):
				c.set_physics_process(true)
		_held.clear()


func _exit_tree() -> void:
	if is_instance_valid(player):
		_hold(false)
