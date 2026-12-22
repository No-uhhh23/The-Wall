extends SceneTree
## Mounts' feet: every mount at a walk, a trot and a gallop on every kind of
## ground. The right foot is heard, in time with the legs, never rattling.
## Run: godot --headless --path . --script res://tests/mount_sounds_test.gd [-- --log=<file.json>]
## --log writes down every sound with its time, to listen to a ride without the game.

const STEP := 1.0 / 60.0


## Stands in for Footsteps.
class Ground extends Node:
	var on := "dirt"
	func surface_under(_b: Node3D) -> String:
		return on


var fails := 0
var _t := 0.0
var _said: Array = []


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("  ok   " if ok else "  FAIL ", what)
	if not ok:
		fails += 1


func _run() -> void:
	var Foley: GDScript = load("res://scripts/polish/foley.gd")
	var Catalog: GDScript = load("res://scripts/mounts/mount_catalog.gd")
	var scene := Node3D.new()
	root.add_child(scene)
	var ground := Ground.new()
	ground.name = "Footsteps"
	scene.add_child(ground)
	var ms: Node = load("res://scripts/polish/mount_sounds.gd").new()
	scene.add_child(ms)
	ms.set_process(false)
	ms.heard.connect(func(s: AudioStream, db: float, pitch: float) -> void:
		_said.append([snappedf(_t, 0.001), s.resource_path if s else "", snappedf(db, 0.1), snappedf(pitch, 0.001)]))
	for f: String in Foley.FEET:
		check(Foley._steps(f).size() == 8, f + " has its takes")
	var log := {}
	for id: String in ["pony", "courser", "ram", "destrier", "swiftfang", "cragback", "starfire", "griffin", "drake"]:
		var m: Dictionary = Catalog.get_mount(id)
		var rig: MountRig = load("res://scripts/mounts/mount_rig.gd").new()
		scene.add_child(rig)
		rig.setup(m.look)
		rig.walk_speed = m.walk
		rig.gallop_speed = m.gallop
		rig.set_process(false)
		var beats := {}
		for pace: Array in [["walk", 2.0], ["trot", m.walk], ["gallop", m.gallop]]:
			for on: String in (Foley.GROUND if id in ["pony", "swiftfang"] else {"dirt": 0, "stone": 0}):
				ground.on = on
				ms._ground = on
				rig.move_speed = pace[1]
				for i in 90:
					rig._process(STEP)
				ms._steps(rig, STEP)
				_said.clear()
				_t = 0.0
				var before: int = ms.beats
				for i in 240:
					rig._process(STEP)
					ms._steps(rig, STEP)
					_t += STEP
				beats[pace[0]] = (ms.beats - before) / 4.0
				var own := _said.filter(func(e: Array) -> bool: return String(e[1]).contains("/hooves/"))
				var foot := "hoof" if rig.kind in MountRig.HOOVED else "paw"
				var right := own.all(func(e: Array) -> bool: return String(e[1]).contains("/" + foot) or String(e[1]).contains("/claw"))
				if on == "water":
					right = _said.is_empty()
				elif own.is_empty() or _said.any(func(e: Array) -> bool: return e[1] == "" or e[2] > -3.0):
					right = false
				if not right:
					check(false, "%s at a %s on %s: %s" % [id, pace[0], on, _said.slice(0, 3)])
				log["%s/%s/%s" % [id, pace[0], on]] = _said.duplicate()
		# Four footfalls to a stride: many more than this and the legs whirl and rattle.
		check(beats.walk > 2.0 and beats.trot < 13.0 and beats.gallop < 15.0, "%s: %s footfalls a second" % [id, beats])
		rig.queue_free()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--log="):
			FileAccess.open(a.trim_prefix("--log="), FileAccess.WRITE).store_string(JSON.stringify(log))
	print("RESULT mount sounds: %d failures" % fails)
	OS.kill(OS.get_process_id())
