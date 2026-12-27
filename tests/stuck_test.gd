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
