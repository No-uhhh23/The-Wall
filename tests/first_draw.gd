extends SceneTree
## Does a new kind of material still stop the game when it is first drawn, if the
## thing wearing it stood hidden for a second and a half before?
##   godot --audio-driver Dummy --path . --script res://tests/first_draw.gd
## Every shader gets a number of its own each run, so neither Godot's store nor the
## graphics card's can know it. One half is shown at once, the other half hidden
## first; both halves take turns, and swap shaders in the second round.
## Only a real card answers this: the cloud's lavapipe compiles once more when it draws.

const KINDS := ["wonder_ware", "wonder_grave", "wonder_sitter", "wonder_puff", "wonder_rain", "wonder_page", "wonder_halo", "wonder_cloth"]
const HIDDEN_MS := 1500

var _w := Node3D.new()


func _initialize() -> void:
	_run.call_deferred()


func _made() -> Array:
	return [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION)]


## The longest frame in the next `ms` milliseconds (and at least 12 frames).
func _longest(ms: int) -> float:
	var worst := 0.0
	var from := Time.get_ticks_msec()
	var n := 0
	while n < 12 or Time.get_ticks_msec() - from < ms:
		var t := Time.get_ticks_usec()
		await process_frame
		worst = maxf(worst, (Time.get_ticks_usec() - t) / 1000.0)
		n += 1
	return worst


func _run() -> void:
	OS.low_processor_usage_mode_sleep_usec = 0
	root.add_child(_w)
	var cam := Camera3D.new()
	_w.add_child(cam)
	cam.position = Vector3(0, 3, 14)
	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.rotation = Vector3(-1.0, 0.4, 0)
	_w.add_child(sun)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(60, 60)
	ground.mesh = plane
	ground.material_override = StandardMaterial3D.new()
	_w.add_child(ground)
	await _longest(12000)        # the title's own work, off this scene's clock
	var got := {"at once": [], "hidden first": []}
	var rng := RandomNumberGenerator.new()
	for turn in KINDS.size() * 2:
		var kind: String = KINDS[turn % KINDS.size()]
		var how := "at once" if (turn + turn / KINDS.size()) % 2 == 0 else "hidden first"
		var sh := Shader.new()
		var code := (load("res://art/shaders/%s.gdshader" % kind) as Shader).code
		var own := code.replace("void fragment() {", "void fragment() {\n\tif (FRAGCOORD.x < -%d.0) { discard; }\n" % rng.randi_range(1000, 9999999))
		if own == code:
			print("FIRST DRAW %s has no fragment() to mark, left out" % kind)
			continue
		sh.code = own
		var mat := ShaderMaterial.new()
		mat.shader = sh
		await _longest(1500)       # the shader itself compiles, as it does on the title
		var mi := MeshInstance3D.new()
		mi.mesh = load("res://models/beyond/wonder_ship.res")
		mi.material_override = mat
		var before := _made()
		mi.visible = how == "at once"
		var waiting := 0.0
		_w.add_child(mi)
		if how != "at once":
			waiting = await _longest(HIDDEN_MS)
			before = _made()
			mi.visible = true
		var shown := await _longest(400)
		got[how].append(maxf(waiting, shown))
		var after := _made()
		print("FIRST DRAW %-14s %-13s shown: longest frame %6.1f ms, while hidden %6.1f ms, made when shown (surface/draw/special) %d/%d/%d" % [
			kind, how, shown, waiting, after[0] - before[0], after[1] - before[1], after[2] - before[2]])
		mi.queue_free()
	for how: String in got:
		var a: Array = got[how]
		a.sort()
		print("FIRST DRAW RESULT %-13s median %.1f ms, worst %.1f ms, %d kinds" % [how, a[a.size() / 2], a[-1], a.size()])
	OS.kill(OS.get_process_id())
