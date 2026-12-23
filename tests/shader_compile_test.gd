extends SceneTree
## Compiles every spatial, canvas, particle and sky shader for real, the way a
## player's graphics card gets them. Headless runs never do, so a shader that
## Godot accepts but the driver refuses only shows up in play: as a crash
## ("variant_stages.is_empty()", then "Index out of bounds").
## Needs the Forward+ renderer, not opengl3. About a minute in the cloud:
##   VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a godot --path . \
##       --audio-driver Dummy --resolution 160x90 --script res://tests/shader_compile_test.gd [-- part_of_name]
## The last line says how many were refused; the engine's own "Error compiling"
## comes right after the "SHADER" line of the one to blame.

var bad: PackedStringArray = []
var now := ""


class Ear extends Logger:
	var of: SceneTree
	func _log_error(_f: String, _file: String, _line: int, code: String, why: String, _n: bool, type: int, _bt: Array) -> void:
		if type == ERROR_TYPE_SHADER or (code + why).contains("compil") or (code + why).contains("variant_stages"):
			of.call_deferred("blame", (why if why else code).left(160))


func blame(what: String) -> void:
	if not bad.has(now):
		bad.append(now)
	print("FAIL  ", now, ": ", what)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var ear := Ear.new()
	ear.of = self
	OS.add_logger(ear)
	var only := "" if OS.get_cmdline_user_args().is_empty() else OS.get_cmdline_user_args()[0]
	var cam := Camera3D.new()
	cam.position.z = 3.0
	root.add_child(cam)
	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = true
	root.add_child(sun)
	var files := _find("res://", [])
	var n := 0
	for f: String in files:
		if only and not f.contains(only):
			continue
		now = f
		n += 1
		var t := Time.get_ticks_msec()
		print("SHADER ", f)
		var sh: Shader = load(f)
		if sh == null:
			blame("does not load")
			continue
		await _draw(sh)
		t = Time.get_ticks_msec() - t
		if t > 3000:
			print("  took ", t, " ms")
	for i in 30:
		await process_frame
	print("shaders %d, refused %d %s" % [n, bad.size(), str(bad) if bad else ""])
	OS.kill(OS.get_process_id())   # quitting the normal way hangs for minutes in script runs


func _draw(sh: Shader) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = sh
	var n: Node
	match sh.get_mode():
		Shader.MODE_SPATIAL:
			n = MeshInstance3D.new()
			n.mesh = SphereMesh.new()
			n.material_override = mat
		Shader.MODE_CANVAS_ITEM:
			n = ColorRect.new()
			n.size = Vector2(20, 20)
			n.material = mat
		Shader.MODE_PARTICLES:
			n = GPUParticles3D.new()
			n.process_material = mat
			n.draw_pass_1 = SphereMesh.new()
		Shader.MODE_SKY:
			n = WorldEnvironment.new()
			n.environment = Environment.new()
			n.environment.background_mode = Environment.BG_SKY
			n.environment.sky = Sky.new()
			n.environment.sky.sky_material = mat
	if n:
		root.add_child(n)
	for i in 3:
		await process_frame
	if n:
		n.queue_free()


func _find(dir: String, into: Array) -> Array:
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gdshader"):
			into.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		if not d.begins_with("."):
			_find(dir.path_join(d), into)
	return into
