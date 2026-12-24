extends SceneTree
## Fast rides (35 m/s) along the rim's cliffs and lakes, then leaving in the moment a block is being made.
## Fails on a hang, a hole, ground above the player, a script error or "Invalid Task ID". Headless, about 90 s a trip,
## without --fixed-fps and without LOAD_PACE=0 (either one hides what the workers do):
##   godot --headless --path . --script res://tests/rim_ride_test.gd -- [--hops=2] [--rides=4] [--seed=1]
const Pace := preload("res://scripts/ui/loading/load_pace.gd")
var bad := 0
var errs := 0
var lost := 0
class Ear extends Logger:
	var of: SceneTree
	func _log_error(_f: String, file: String, line: int, code: String, why: String, _n: bool, type: int, _bt: Array) -> void:
		var m := why if why else code
		if m.contains("Invalid Task"): of.lost += 1
		if type == ERROR_TYPE_SCRIPT:
			of.errs += 1; print("SCRIPTERR ", file, ":", line, " ", m)
func _initialize() -> void: _r.call_deferred()
func arg(k: String, d: float) -> float:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + k + "="): return float(a.get_slice("=", 1))
	return d
func there(p: String, secs := 150.0) -> bool:
	var t := Time.get_ticks_msec()
	while current_scene == null or current_scene.scene_file_path != p or root.get_node("Loading").busy:
		if Time.get_ticks_msec() - t > secs * 1000.0: return false
		await process_frame
	return true
func fail(s: String) -> void: bad += 1; print("FAIL ", s)
func _end() -> void:
	print("RIMRIDE %s: %d wrong, %d script errors, %d lost jobs" % ["PASS" if bad == 0 and errs == 0 and lost == 0 else "FAIL", bad, errs, lost])
	OS.kill(OS.get_process_id())
func _r() -> void:
	var ear := Ear.new(); ear.of = self; OS.add_logger(ear)
	OS.low_processor_usage_mode_sleep_usec = 0
	var rng := RandomNumberGenerator.new(); rng.seed = int(arg("seed", 1))
	for hop in int(arg("hops", 3)):
		var t := Time.get_ticks_msec()
		if hop == 0: BeyondTravel.enter(self, GateLocks.FIRST_GATE)
		if not await there(BeyondTravel.BEYOND_SCENE): fail("hop %d: land never came" % hop); _end(); return
		var out_s := (Time.get_ticks_msec() - t) / 1000.0
		var land = current_scene
		var p: CharacterBody3D = land.player
		var rl = land.rim_land
		var parts := []
		for c in rl.find_children("*", "", true, false): if c.get("_rocks") != null and c.get("_bodies") != null: parts.append(c)
		var cl = parts[0] if parts else null
		if cl == null: fail("no cliffs node"); _end(); return
		for k in 900:
			if not cl._rocks.is_empty(): break
			await process_frame
		var keys: Array = cl._rocks.keys()
		var made := 0; var longest := 0.0; var worst := 0.0; var stuck := 0.0; var under := 0; var solid := 0; var frames := 0; var over50 := 0
		for ride in int(arg("rides", 5)):
			var key: Vector2i = keys[rng.randi() % keys.size()]
			var o: Vector2 = land.gen.rim.origin + (Vector2(key) + Vector2(0.5, 0.5)) * BeyondRimLand.BLOCK
			for tr in 60:      # a place on the world, above water
				if land.gen.rim.inside_by(o.x, o.y) > 25.0 and land.gen.height_at(o.x, o.y) > BeyondWorldGen.SEA_LEVEL + 1.0: break
				o += Vector2(rng.randf_range(-90, 90), rng.randf_range(-90, 90)) - o.normalized() * 15.0
			var dir := o.orthogonal().normalized() * (1.0 if rng.randf() < 0.5 else -1.0)
			p.global_position = Vector3(o.x, land.gen.height_at(o.x, o.y) + 1.5, o.y); p.velocity = Vector3.ZERO
			for leg in 3:
				for f in 150:      # 2.5 s at 35 m/s, faster than any mount
					var h := Vector2(p.global_position.x, p.global_position.z) + dir * 35.0 / 60.0
					if land.gen.rim.inside_by(h.x, h.y) < 20.0: dir = (dir * 0.7 - h.normalized() * 0.7).normalized(); h += dir * 0.6
					p.global_position = Vector3(h.x, maxf(land.gen.height_at(h.x, h.y) + 0.6, p.global_position.y - 0.5), h.y); p.velocity = Vector3.ZERO
					var a := Time.get_ticks_usec()
					var was: bool = rl._making
					await physics_frame
					var ms := (Time.get_ticks_usec() - a) / 1000.0
					worst = maxf(worst, ms); frames += 1
					if ms > 50.0: over50 += 1
					if rl._making and not was: made += 1
					stuck = stuck + ms / 1000.0 if rl._making and was else 0.0
					longest = maxf(longest, stuck)
				for f in 75: await physics_frame      # let go: gravity and the ground
				var at := p.global_position
				var ground: float = land.gen.height_at(at.x, at.z)
				var above: Dictionary = p.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 40.0, at + Vector3.UP * 1.9, 1, [p.get_rid()]))
				if above and not String(above.collider.name).contains("Ground"): above = {}      # on steep ground the map and what is solid lie up to 2 m apart: only the solid counts
				if land.gen.rim.inside_by(at.x, at.z) > 5.0 and at.y < ground - 1.5 and above: under += 1; fail("under the ground at %s, ground %.1f" % [at.round(), ground])
			var q := PhysicsRayQueryParameters3D.create(p.global_position + Vector3(0, 80, 0), p.global_position - Vector3(0, 600, 0), 1)
			q.exclude = [p.get_rid()]
			if p.get_world_3d().direct_space_state.intersect_ray(q).is_empty(): fail("a hole under %s" % p.global_position.round())
			solid = maxi(solid, cl._bodies.size())
			if p.is_dead(): print("  died at ", p.global_position.round()); break
		if longest > 5.0: fail("a block has been in the making for %.1f s" % longest)
		var wait_ := Time.get_ticks_msec()
		while (rl._making or Pace.in_play > 0) and Time.get_ticks_msec() - wait_ < 20000: await process_frame
		print("HOP %d: land in %.1f s, blocks made %d, longest making %.2f s, rock solid at most %d, frames over 50 ms %d of %d, worst %.0f; at rest: making %s in_play %d jobs %d" % [hop, out_s, made, longest, solid, over50, frames, worst, rl._making, Pace.in_play, Pace.jobs])
		# leave while blocks are being made: jump far so new ones are wanted, go the moment one starts
		p.set_physics_process(false)
		var far: Vector2i = keys[rng.randi() % keys.size()]
		var fo: Vector2 = land.gen.rim.origin + (Vector2(far) + Vector2(0.5, 0.5)) * BeyondRimLand.BLOCK
		p.global_position = Vector3(fo.x, land.gen.height_at(fo.x, fo.y) + 3.0, fo.y)
		var began := false
		for f in 600:
			await process_frame
			if rl._making or Pace.jobs > 0: began = true; break
		BeyondTravel.return_to_outpost(self)
		t = Time.get_ticks_msec()
		if not await there(BeyondTravel.OUTPOST_SCENE): fail("hop %d: never got home" % hop); _end(); return
		print("  left while making: %s, home in %.1f s, held %d" % [began, (Time.get_ticks_msec() - t) / 1000.0, Pace._held.size()])
		await create_timer(1.0 + rng.randf() * 3.0).timeout
		if hop < int(arg("hops", 3)) - 1:
			BeyondTravel.enter(self, BeyondTravel.SPAWNS.keys()[rng.randi() % 16])
			await create_timer(0.3).timeout
	_end()
