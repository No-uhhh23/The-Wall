extends SceneTree
## Headless budget check: one line per scene with load time, scene counts and
## CPU frame time, to compare with the baseline table in HANDOFF.md.
## Counts are steady between runs; times depend on what else the PC is doing.
## The GPU is not measured.
##   Godot --headless --path . --script res://tests/qa_perf.gd [-- --only=outpost|beyond]

const FRAMES := 300
var only := ""


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.substr(7)
	_run.call_deferred()


func _run() -> void:
	for scene: String in ["outpost", "beyond"]:
		if only != "" and only != scene:
			continue
		var t0 := Time.get_ticks_msec()
		if scene == "outpost":
			change_scene_to_file("res://scenes/main.tscn")
		else:
			load("res://scripts/beyond/beyond_travel.gd").enter(self, &"verdant_gate")
		await _wait_loading()
		while current_scene == null or ("ready_to_play" in current_scene and not current_scene.get("ready_to_play")):
			await process_frame
		var load_ms := Time.get_ticks_msec() - t0
		# let spawners and the Wall settle; by game time, so a busy PC waits longer
		await create_timer(8.0).timeout
		_report(scene, load_ms, await _frames())
	quit(0)


func _wait_loading() -> void:
	var loading: Node = root.get_node("Loading")
	await process_frame
	while loading.get("busy"):
		if loading.get("_waiting_key"):
			var k := InputEventKey.new()
			k.keycode = KEY_SPACE
			k.pressed = true
			root.push_input(k)
		await process_frame


func _frames() -> Array[float]:
	var out: Array[float] = []
	var last := Time.get_ticks_usec()
	for i in FRAMES:
		await process_frame
		var now := Time.get_ticks_usec()
		out.append((now - last) / 1000.0)
		last = now
	out.sort()
	return out


func _report(scene: String, load_ms: int, frames: Array[float]) -> void:
	var c := {"nodes": 0, "meshes": 0, "multimeshes": 0, "instances": 0, "no_range": 0, "lights": 0,
		"shadow_lights": 0, "particles": 0, "bodies": 0, "audio3d": 0, "processing": 0}
	var mats := {}
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		c.nodes += 1
		if n.is_processing() or n.is_physics_processing():
			c.processing += 1
		if n is GeometryInstance3D:
			if (n as GeometryInstance3D).visibility_range_end <= 0.0:
				c.no_range += 1
		if n is MeshInstance3D:
			c.meshes += 1
			var mi := n as MeshInstance3D
			if mi.mesh:
				for s in mi.mesh.get_surface_count():
					var m := mi.get_active_material(s)
					if m:
						mats[m.get_rid()] = true
		elif n is MultiMeshInstance3D:
			c.multimeshes += 1
			if (n as MultiMeshInstance3D).multimesh:
				c.instances += (n as MultiMeshInstance3D).multimesh.instance_count
		elif n is Light3D:
			c.lights += 1
			if (n as Light3D).shadow_enabled:
				c.shadow_lights += 1
		elif n is GPUParticles3D or n is CPUParticles3D:
			c.particles += 1
		elif n is PhysicsBody3D:
			c.bodies += 1
		elif n is AudioStreamPlayer3D:
			c.audio3d += 1
	var parts: Array[String] = []
	for k: String in c:
		parts.append("%s=%d" % [k, c[k]])
	print("[qa_perf] %s load_s=%.1f cpu_p50_ms=%.1f cpu_p95_ms=%.1f max_ms=%.1f objects=%d mem_mb=%d mesh_materials=%d %s" % [
		scene, load_ms / 1000.0, frames[FRAMES / 2], frames[int(FRAMES * 0.95)], frames[-1],
		Performance.get_monitor(Performance.OBJECT_COUNT), OS.get_static_memory_usage() / 1048576,
		mats.size(), " ".join(parts)])
