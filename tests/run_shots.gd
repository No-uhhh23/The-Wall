extends SceneTree
## One stride of walking and running in a row of pictures, a row per pace, for judging by eye (about 1.5 min):
##   VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a godot --audio-driver Dummy --path . --fixed-fps 60 --resolution 240x320 --script res://tests/run_shots.gd -- --out=/tmp/run.png
##   --pace=2.2,3.6,5,9   --view=side|front|back|three   --class=life   --sex=male   --cells=8   --armed=arming_sword   --garb=folk_vest   --age=70

var opt := {"out": "user://run.png", "pace": "3.6,5,9", "view": "side", "class": "life", "sex": "male", "cells": "8", "armed": "", "garb": "", "age": "0"}


func _initialize() -> void:
	await process_frame
	for a in OS.get_cmdline_user_args():
		opt[a.trim_prefix("--").get_slice("=", 0)] = a.get_slice("=", 1)
	RenderingServer.render_loop_enabled = false
	var world := Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	env.environment = ArtStyle.environment("outpost_day")
	world.add_child(env)
	world.add_child(load("res://art/lighting/sun_rig.tscn").instantiate())
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(400, 1, 1200)
	shape.shape = box
	shape.position.y = -0.5
	ground.add_child(shape)
	var seen := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(400, 1200)
	seen.mesh = plane
	var grey := StandardMaterial3D.new()
	grey.albedo_color = Color(0.42, 0.45, 0.4)
	seen.material_override = grey
	ground.add_child(seen)
	world.add_child(ground)
	var cam := Camera3D.new()
	cam.fov = 40
	world.add_child(cam)
	cam.current = true
	var cells := int(opt.cells)
	var paces: PackedStringArray = opt.pace.split(",")
	var size := Vector2i(root.size)
	var sheet := Image.create(size.x * cells, size.y * paces.size(), false, Image.FORMAT_RGB8)
	var who: Adventurer = load("res://scenes/characters/adventurer.tscn").instantiate()
	who.class_id = opt["class"]
	who.sex = opt.sex
	who.display_name = ""
	if float(opt.age) > 0.0:
		who.set_meta(&"age", float(opt.age))
	world.add_child(who)
	who.get_node("NameLabel").visible = false
	if opt.garb != "":
		who.look.set_garb(opt.garb, Color(0.5, 0.36, 0.2, 1.0))
	var brain := who.get_node_or_null("NpcCombatBrain")
	if brain:
		brain.process_mode = Node.PROCESS_MODE_DISABLED
	if opt.armed != "":
		var eq := Equipment.of(who)
		eq.equip(opt.armed)
		eq.set_drawn(true)
	for row in paces.size():
		who.walk_speed = float(paces[row])
		who.move_intent = Vector3(0, 0, -1)
		for i in 75:
			await process_frame
			_look(cam, who)
		var from: float = who.look._phase
		for c in cells:
			while who.look._phase < from + TAU * c / cells:
				await process_frame
				_look(cam, who)
			RenderingServer.force_draw(false)
			if row == 0 and c == 0:
				RenderingServer.force_draw(false)
			var img := root.get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(img, Rect2i(Vector2i.ZERO, size), Vector2i(size.x * c, size.y * row))
	sheet.save_png(opt.out)
	print("saved ", opt.out)
	OS.kill(OS.get_process_id())


func _look(cam: Camera3D, who: Node3D) -> void:
	var at: Vector3 = who.look.global_position + Vector3(0, 0.95, 0)
	var off: Vector3 = {"side": Vector3(3.1, 0.1, 0), "front": Vector3(0, 0.1, -3.1), "back": Vector3(0, 0.5, 3.1), "three": Vector3(2.2, 0.4, -2.2)}[opt.view]
	cam.look_at_from_position(at + off, at)
