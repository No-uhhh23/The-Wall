extends SceneTree
## You and a pony, walking and running on every ground, for the ear and for step_contact.py:
## writes when each foot truly meets the ground, to lay beside the sound the game made.
##   xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 160x90 --fixed-fps 60 --write-movie /tmp/s.avi --script res://tests/step_contact.gd -- --log=/tmp/s.json


class Steps extends "res://scripts/polish/footsteps.gd":
	var on := "dirt"
	func surface_under(_b: Node3D) -> String:
		return on


const SEC := 2.0
const Gait := preload("res://scripts/mounts/mount_gait.gd")
const GROUNDS := ["grass", "dirt", "cobble", "wood"]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	GameSettings.set_value("sfx_volume", 0.9)
	GameSettings.set_value("master_volume", 1.0)
	var log := []
	var world := Node3D.new()
	root.add_child(world)
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(shape)
	world.add_child(floor_body)
	var cam := Camera3D.new()
	world.add_child(cam)
	var a: Adventurer = load("res://scenes/characters/adventurer.tscn").instantiate()
	a.class_id = "life"
	world.add_child(a)
	var brain := a.get_node_or_null("NpcCombatBrain")
	if brain:
		brain.queue_free()
	var steps := Steps.new()
	steps.name = "Footsteps"
	steps.player = a
	world.add_child(steps)
	for g: String in GROUNDS:
		for f in 20:
			load("res://scripts/polish/foley.gd").step(g)
	var t0 := Engine.get_process_frames()
	for pace: Array in [["walk", 0.4, false], ["jog", 1.0, false], ["sprint", 1.0, true]]:
		for g: String in GROUNDS:
			steps.on = g
			for b in AudioServer.bus_count:      # the feet alone
				AudioServer.set_bus_mute(b, not AudioServer.get_bus_name(b) in ["Master", "SFX"])
			a.move_intent = Vector3(0, 0, -pace[1])
			a.wants_sprint = pace[2]
			var from := (Engine.get_process_frames() - t0) / 60.0
			var downs := []
			var was := {}
			for i in int(SEC * 60):
				await process_frame
				cam.global_position = a.global_position + Vector3(0, 2.2, 4.5)
				for s: String in ["ankle_l", "ankle_r"]:
					var n: Node3D = a.look.get_slot(s)
					var heel := (n.global_transform * Vector3(0, -0.08, 0.06)).y - a.global_position.y
					var fwd := a.global_position.z - n.global_position.z
					if fwd > 0.0 and heel < 0.012 and float(was.get(s, 0.0)) >= 0.012:
						downs.append((Engine.get_process_frames() - t0) / 60.0)
					was[s] = heel
			log.append(["you", pace[0], g, from, from + SEC, downs])
	a.queue_free()
	var ms: Node = load("res://scripts/polish/mount_sounds.gd").new()
	world.add_child(ms)
	ms.set_process(false)
	var look: Dictionary = load("res://scripts/mounts/mount_catalog.gd").get_mount("pony")
	var m := {rig = load("res://scripts/mounts/mount_rig.gd").new()}
	var rig: MountRig = m.rig
	world.add_child(rig)
	rig.setup(look.look)
	rig.walk_speed = look.walk
	rig.gallop_speed = look.gallop
	cam.global_position = Vector3(0, 2.9, 5.5)
	var ridden := Mount.new()
	ridden.rig = rig
	ms._mount = ridden
	ms._ridden = true
	for pace: Array in [["trot", look.walk], ["gallop", look.gallop]]:
		for g: String in ["grass", "dirt", "cobble", "wood"]:
			steps.on = g
			for b in AudioServer.bus_count:      # the feet alone
				AudioServer.set_bus_mute(b, not AudioServer.get_bus_name(b) in ["Master", "SFX"])
			rig.move_speed = pace[1]
			var from := (Engine.get_process_frames() - t0) / 60.0
			var downs := []
			var was := [0.0, 0.0, 0.0, 0.0]
			for i in int(SEC * 60):
				await process_frame
				ms._steps(rig, 1.0 / 60.0)
				for leg in 4:
					var at := rig._phase + Gait.offset(ms.LEGS[leg], rig.hooved, rig._trot, rig._gallop)
					if floori(at) > floori(was[leg]):
						downs.append((Engine.get_process_frames() - t0) / 60.0)
					was[leg] = at
			log.append(["mount", pace[0], g, from, from + SEC, downs])
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--log="):
			FileAccess.open(arg.trim_prefix("--log="), FileAccess.WRITE).store_string(JSON.stringify({"t0": t0 / 60.0, "log": log}))
	ridden.free()
	quit()
