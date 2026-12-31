extends SceneTree
## Whatever takes the picture away gives it back level, with you in it: the notice board opened out of a talk at any
## moment of the way back, a talk cut short by the mouse, and a camera, a lens or a body somebody left askew.
##   godot --headless --fixed-fps 60 --path . --script res://tests/view_comes_back_test.gd

var fails := 0
var p: Adventurer
var ctl: PlayerController
var box: DialogueBox
var board: CanvasLayer
var world: Node3D


func ok(good: bool, what: String) -> void:
	print(("ok    " if good else "FAIL  ") + what)
	fails += int(not good)


func _initialize() -> void:
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


## Level, looking where you look, and you in the picture.
func _right(what: String) -> void:
	var cam := root.get_camera_3d()
	var roll := rad_to_deg(asin(clampf(cam.global_basis.x.normalized().y, -1.0, 1.0)))
	var off := rad_to_deg((-cam.global_basis.z).angle_to(-ctl.pivot.global_basis.z))
	var chest := p.global_position + Vector3.UP * 1.2
	var seen := not cam.is_position_behind(chest) and root.get_visible_rect().has_point(cam.unproject_position(chest)) and p.is_visible_in_tree() and p.look.is_visible_in_tree()
	ok(cam == ctl.camera and absf(roll) < 0.1 and off < 0.1 and seen, "%s: tilted %.1f, turned away %.1f degrees, you are %s" % [what, roll, off, "in it" if seen else "NOT in it"])


func _talk(who: Node3D) -> void:
	box.say([[who.display_name, "One."], [who.display_name, "Two."]])
	await _frames(70)
	for i in 2:
		box._finish_typing()
		box._advanced.emit()
		await process_frame


func _run() -> void:
	Controls.apply()
	SaveGame.new_game("metal", "male")
	root.get_node("Journey").finish_intro()
	PlayerData._start_fresh(0)
	PlayerData.started = true
	world = Node3D.new()
	root.add_child(world)
	current_scene = world
	var floor_ := StaticBody3D.new()
	var c := CollisionShape3D.new()
	c.shape = BoxShape3D.new()
	(c.shape as BoxShape3D).size = Vector3(200, 1, 200)
	floor_.add_child(c)
	floor_.position.y = -0.5
	world.add_child(floor_)
	p = load("res://scenes/characters/player.tscn").instantiate()
	world.add_child(p)
	ctl = p.get_node("PlayerController")
	box = DialogueBox.new()
	box.player = p
	world.add_child(box)
	board = load("res://scripts/quests/bounty_board.gd").new()
	world.add_child(board)
	var a: Adventurer = load("res://scenes/characters/adventurer.tscn").instantiate()
	a.display_name = "Odric"
	a.position = Vector3(1.2, 0, -2.0)
	world.add_child(a)
	a.add_to_group("npcs")
	for n in a.get_children():
		if n is NpcCombatBrain or n is NpcBrain:
			n.process_mode = Node.PROCESS_MODE_DISABLED
	await _frames(60)
	_right("before anything")
	for yaw: float in [0.0, 2.2]:
		for late: int in [0, 6, 14, 24]:
			ctl._yaw = yaw
			ctl._pitch = -0.25
			await _frames(30)
			await _talk(a)
			await _frames(late)
			board.read(p)
			await _frames(20)
			board.close()
			await _frames(3)
			_right("board opened %d frames after a talk, looking %.1f" % [late, yaw])
			await _frames(60)
	ctl._yaw = 0.0
	await _talk(a)
	await _frames(150)
	_right("a talk that ends by itself")
	# And it stays right wherever you look afterwards: up, down and all the way round.
	for yaw: float in [0.0, 1.6, 3.1, -1.6]:
		for pitch: float in [-1.1, -0.25, 0.5]:
			ctl._yaw = yaw
			ctl._pitch = pitch
			await _frames(20)
			_right("after that talk, looking %.1f and %.1f" % [yaw, pitch])
	box.say([["Odric", "One."], ["Odric", "Two."]])
	await _frames(12)
	ctl._yaw += 0.3
	await _frames(4)
	_right("a talk the mouse cuts short")
	for i in 2:
		box._finish_typing()
		box._advanced.emit()
		await process_frame
	await _frames(100)
	for left: Node3D in [p.look, p]:
		left.visible = false
		await _frames(40)
		_right("%s left hidden by somebody" % left.name)
	ctl.camera.rotation = Vector3(0.2, 0.4, 0.5)
	ctl.camera.get_parent().rotation = Vector3(0, 0, 0.4)
	await _frames(2)
	_right("the camera left askew")
	print("view comes back: %d failure(s)" % fails)
	OS.kill(OS.get_process_id())
