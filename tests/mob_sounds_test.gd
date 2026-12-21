extends SceneTree
## Monster sounds (scripts/polish/mob_voices.gd): every monster has a recorded
## voice and a recording for every attack, the right ones play at the right
## moment, and they pan and fade with where the monster is.
##   xvfb-run -a godot --audio-driver Dummy --rendering-driver opengl3 --path . --script res://tests/mob_sounds_test.gd
## (headless works too, without the listening part)

const Voices := preload("res://scripts/polish/voices.gd")
const MobVoices := preload("res://scripts/polish/mob_voices.gd")
var _bad := 0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("  ok    " if ok else "FAIL  ", what)
	if not ok:
		_bad += 1


func _run() -> void:
	var mv: Node = MobVoices.new()
	for id: StringName in MobCatalog.ids():
		var m := Mob.create(id)
		m.def = MobCatalog.get_def(id)
		m.is_boss = m.def.get("boss", false)
		var kind := Voices.kind_of(m.def, id)
		for act: String in Voices.ACTS:
			if not Voices.recorded(kind, act):
				check(false, "%s (%s) has a recorded %s" % [id, kind, act])
		var body: Dictionary = mv._body(m)
		var line := []
		for a: Dictionary in m.def.attacks:
			var names: Array[String] = MobVoices.blow_sounds(body, a)
			line.append("%s=%s" % [a.id, ",".join(names)])
			for n in names:
				if not Voices.recorded("fx", n):
					check(false, "%s: %s has a recording" % [id, n])
		print("        %s: %s, %s | %s" % [id, kind, body.stuff, "  ".join(line)])
		m.free()
	check(_bad == 0, "every monster has a voice and a sound for each attack")

	# A stage: flat ground, someone listening at the origin looking north (-z).
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	var floor_ := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	floor_.add_child(shape)
	world.add_child(floor_)
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.position = Vector3(0, 1.6, 0)
	cam.make_current()
	mv.player = cam
	world.add_child(mv)
	for id: StringName in [&"glassblade_mantis", &"shardling", &"hrimgar", &"rimefang_wolf"]:
		var m := Mob.create(id)
		m.ai_enabled = false
		world.add_child(m)
		m.global_position = Vector3(0, 0.2, -8)
		mv.said.clear()
		mv.played.clear()
		await create_timer(0.8).timeout
		m.preview_attack(0)
		await create_timer(2.5).timeout
		check(mv.said.get("strike", 0) >= 1 and mv.played.size() >= 1, "%s: strains and strikes %s %s" % [id, mv.said, mv.played])
		m.take_damage(3.0, null, {})
		await create_timer(0.3).timeout
		check(mv.said.get("hurt", 0) == 1, "%s: cries out when hit" % id)
		m.take_damage(1.0e9, null, {})
		await create_timer(0.3).timeout
		check(mv.said.get("death", 0) == 1, "%s: dies aloud" % id)
		m.queue_free()
		await create_timer(0.7).timeout
	if DisplayServer.get_name() != "headless":
		await _listen(world, mv)
	print("RESULT: ", "PASS" if _bad == 0 else "%d FAILED" % _bad)
	OS.kill(OS.get_process_id())


## Plays the same growl from several places and reads what reaches each ear.
func _listen(world: Node3D, mv: Node) -> void:
	# A bus of their own, or the title music is measured along with them.
	AudioServer.add_bus()
	var bus := AudioServer.bus_count - 1
	AudioServer.set_bus_name(bus, "MobTest")
	for p: AudioStreamPlayer3D in mv._pool + mv._fx_pool:
		p.bus = &"MobTest"
	var heard := {}
	for spot: Array in [["2m", Vector3(0, 0.2, -2)], ["8m", Vector3(0, 0.2, -8)], ["20m", Vector3(0, 0.2, -20)], ["44m", Vector3(0, 0.2, -44)], ["right", Vector3(8, 0.2, 0)]]:
		for id: StringName in [&"glassblade_mantis", &"hrimgar"]:
			var m := Mob.create(id)
			m.ai_enabled = false
			world.add_child(m)
			m.global_position = spot[1]
			await create_timer(0.9).timeout
			for p: AudioStreamPlayer3D in mv._pool + mv._fx_pool:
				p.stop()
			await create_timer(0.3).timeout
			var kind := Voices.kind_of(m.def, id)
			mv._play(mv._pool, Voices.get_stream(kind, "call", 0), m, float(mv.LEVEL["call"]), 1.0, 0.8)
			var l := -200.0
			var r := -200.0
			var until := Time.get_ticks_msec() + 1100
			while Time.get_ticks_msec() < until:
				await process_frame
				l = maxf(l, AudioServer.get_bus_peak_volume_left_db(bus, 0))
				r = maxf(r, AudioServer.get_bus_peak_volume_right_db(bus, 0))
			heard["%s %s" % [id, spot[0]]] = Vector2(l, r)
			print("        %s call at %s: left %.1f dB, right %.1f dB" % [id, spot[0], l, r])
			m.free()
	for id in ["glassblade_mantis", "hrimgar"]:
		check(heard[id + " 2m"].x < -1.0, "%s never blares" % id)
		check(heard[id + " 8m"].x > heard[id + " 20m"].x + 3.0, "%s fades with distance" % id)
		check(heard[id + " right"].y > heard[id + " right"].x + 6.0, "%s is heard from its side" % id)
	check(heard["glassblade_mantis 44m"].x < -34.0, "a small monster is all but gone at 44 m")
