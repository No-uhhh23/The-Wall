extends SceneTree
## Never stuck inside something solid: Veilstep, Charge and Wingbeat land where a body fits, and
## a player who is caught in a wall all the same is set free (WayBack), but nobody who only leans. In Candlewake. Run:
##   godot --headless --fixed-fps 60 --path . --script res://tests/stuck_test.gd [-- n=100]

const SKILLS := {"veilstep": 3, "quicksilver_charge": 14, "wingbeat": 36}      # ticks until they have landed
const TRAPS := [Vector3(262.2, 25.1, 430.9), Vector3(244.8, 24.5, 418.2)]      # inside houses: Veilstep once ended here

var failed := 0
var p: Adventurer
var controller: Node


func _initialize() -> void:
	_run.call_deferred()


func _check(good: bool, what: String) -> void:
	failed += int(not good)
	print("PASS  " if good else "FAIL  ", what)


func _walk(way: Vector3, ticks: int) -> void:
	for i in ticks:
		controller.set_physics_process(false)
		p.hands_on = Engine.get_physics_frames()
		p.move_intent = way
		await physics_frame
	p.move_intent = Vector3.ZERO


## Slabs in the sky: a deadly drop ends the way before the brink, everything else goes on.
func _drops(caster: SkillCaster) -> void:
	var sky := Vector3(-450, 400, -180)
	var here := _slab(sky, 10.0)
	var there := _slab(sky + Vector3.DOWN * 40.0, 80.0)
	await _walk(Vector3.ZERO, 2)
	for id: String in SKILLS:
		for start: float in [2.0, 4.6]:       # metres from the middle; the brink is at 5
			var to := await _cast_east(caster, id, sky + Vector3.RIGHT * start)
			_check(to.y > sky.y - 0.5 and to.x - sky.x > start - 0.2 and to.x - sky.x < 5.1,
				"%s toward a deadly drop from %.1f m before it: stands %.1f m before it" % [id, 5.0 - start, sky.x + 5.0 - to.x])
	var over := _slab(sky + Vector3.RIGHT * 14.0, 10.0)      # a gap of four metres
	await _walk(Vector3.ZERO, 2)
	for id: String in SKILLS:
		var to := await _cast_east(caster, id, sky + Vector3.RIGHT * 3.0)
		_check(to.x - sky.x > 9.0 and to.y > sky.y - 0.5, "%s over a deadly gap with ground beyond: %.1f m on" % [id, to.x - sky.x - 3.0])
	over.free()
	there.position.y = sky.y - 11.0                          # ten metres down: hurts, never kills
	await _walk(Vector3.ZERO, 2)
	for id: String in SKILLS:
		var to := await _cast_east(caster, id, sky + Vector3.RIGHT * 3.0)
		_check(to.x - sky.x > 6.0, "%s over a drop of 10 m goes on: %.1f m" % [id, to.x - sky.x - 3.0])
	here.free()
	there.free()


func _slab(top: Vector3, wide: float) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(wide, 1.0, wide)
	shape.shape = box
	shape.position.y = -0.5
	body.add_child(shape)
	current_scene.add_child(body)
	body.global_position = top
	return body


func _cast_east(caster: SkillCaster, id: String, from: Vector3) -> Vector3:
	p.global_position = from + Vector3.UP * 0.05
	p.velocity = Vector3.ZERO
	await _walk(Vector3.ZERO, 3)
	p.move_intent = Vector3.RIGHT
	SkillAbilities.cast(caster, id)
	await _walk(Vector3.ZERO, SKILLS[id])
	return p.global_position


func _run() -> void:
	var n := 100
	for a in OS.get_cmdline_user_args():
		if a.begins_with("n="):
			n = int(a.trim_prefix("n="))
	SaveGame.new_game("shadow", "male", "Test")
	var journey := root.get_node("Journey")
	journey.reset_for_new_game()
	journey.finish_intro()
	PlayerData.started = false
	PlayerData.ensure_started()
	load("res://scripts/beyond/beyond_travel.gd").pending_spawn = &"glasswind_steppe"
	LoadingScreen.go(self, "res://scenes/beyond/beyond.tscn", {})
	while not (current_scene and current_scene.get("ready_to_play") and root.get_node("Loading")._curtain == null):
		await process_frame
	p = current_scene.player
	Combat.health_of(p).invulnerable = true
	var caster: SkillCaster
	for c in p.find_children("*", "", true, false):
		if c is PlayerController:
			controller = c
		elif c is SkillCaster:
			caster = c
	var town: Vector3 = load("res://scripts/beyond/towns/beyond_towns.gd").frame("candlewake").origin
	p.global_position = town + Vector3.UP * 3.0
	await _walk(Vector3.ZERO, 900)

	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for id: String in SKILLS:
		var inside := 0
		var cast := 0
		for i in n:
			var at: Vector3 = p._free_ground(town + Vector3(rng.randf_range(6.0, 45.0), 0, 0).rotated(Vector3.UP, rng.randf() * TAU))
			if not at.is_finite():
				continue
			p.global_position = at
			p.velocity = Vector3.ZERO
			await _walk(Vector3.ZERO, 2)
			p.move_intent = Vector3.FORWARD.rotated(Vector3.UP, rng.randf() * TAU)
			if not SkillAbilities.cast(caster, id):
				continue
			cast += 1
			await _walk(Vector3.ZERO, SKILLS[id])
			inside += int(Standing.is_inside(p))
		_check(cast > n / 3 and inside == 0, "%s: %d casts, %d end inside something" % [id, cast, inside])

	await _drops(caster)

	for at: Vector3 in TRAPS:
		p.way_back._marks.clear()
		p.global_position = at
		p.velocity = Vector3.ZERO
		await _walk(Vector3.ZERO, 5)
		_check(Standing.is_inside(p), "the trap at %s still is one" % at)
		await _walk(Vector3.FORWARD, 300)
		_check(not Standing.is_inside(p), "free within 5 s, %.1f m from there" % p.global_position.distance_to(at))

	var jumps := 0
	for i in 12:
		var at: Vector3 = p._free_ground(town + Vector3(rng.randf_range(6.0, 45.0), 0, 0).rotated(Vector3.UP, rng.randf() * TAU))
		if not at.is_finite():
			continue
		p.global_position = at
		await _walk(Vector3.ZERO, 2)
		var way := Vector3.FORWARD.rotated(Vector3.UP, rng.randf() * TAU)
		for k in 420:
			var was := p.global_position
			await _walk(way, 1)
			jumps += int(p.global_position.distance_to(was) > 0.9)
	_check(jumps == 0, "leaning on whatever is there for 7 s, 12 times: moved %d times" % jumps)
	print("stuck_test: %d failed" % failed)
	OS.kill(OS.get_process_id())
