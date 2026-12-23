extends SceneTree
## Does a new kind of material still stop the game when it is first drawn, if the
## thing wearing it stood hidden for a second and a half before?
##   godot --audio-driver Dummy --path . --script res://tests/first_draw.gd
## Every shader gets a number of its own each run, so neither Godot's store nor the
## graphics card's can know it. One half is shown at once, the other half hidden
## first; both halves take turns, and swap shaders in the second round.
## -- --holds=0,1500,3000,6000 compares those waiting times (ms) instead, each kind with each of
## them in turn, and tells the first four frames after showing.
## -- --crowd=3000 puts that many plain boxes in the scene: over 1000 the engine sorts what it draws on
## its worker threads, where the pipelines are made too. "nothing new" is the longest frame without a new kind.
## Only a real card answers this: the cloud's lavapipe compiles once more when it draws.

const KINDS := ["wonder_ware", "wonder_grave", "wonder_sitter", "wonder_puff", "wonder_rain", "wonder_page", "wonder_halo", "wonder_cloth"]

var _holds := [0, 1500]
var _crowd := 0

var _w := Node3D.new()


func _initialize() -> void:
	_run.call_deferred()


func _made() -> Array:
	return [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION)]


## The longest frame in the next `ms` milliseconds (and at least 12 frames).
func _longest(ms: int, frames := 12) -> float:
	var worst := 0.0
	var from := Time.get_ticks_msec()
	var n := 0
	while n < frames or Time.get_ticks_msec() - from < ms:
		var t := Time.get_ticks_usec()
		await process_frame
		worst = maxf(worst, (Time.get_ticks_usec() - t) / 1000.0)
		n += 1
	return worst


func _run() -> void:
	OS.low_processor_usage_mode_sleep_usec = 0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--holds="):
			_holds = Array(a.get_slice("=", 1).split(",")).map(func(h: String) -> int: return int(h))
		elif a.begins_with("--crowd="):
			_crowd = int(a.get_slice("=", 1))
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
	var box := BoxMesh.new()
	for i in _crowd:
		var b := MeshInstance3D.new()
		b.mesh = box
		b.material_override = ground.material_override
		b.position = Vector3(i % 60 - 30, 0.5, -(i / 60))
		b.scale = Vector3.ONE * 0.5
		_w.add_child(b)
	await _longest(12000)        # the title's own work, off this scene's clock
	var got := {}
	var calm := []
	for i in 6:
		calm.append(await _longest(500))
	print("FIRST DRAW nothing new, %d boxes: longest frames %s" % [_crowd, calm.map(func(v: float) -> String: return "%.0f" % v)])
	var rng := RandomNumberGenerator.new()
	for turn in KINDS.size() * _holds.size():
		var kind: String = KINDS[turn % KINDS.size()]
		var hold: int = _holds[(turn % KINDS.size() + turn / KINDS.size()) % _holds.size()]
		var how := "at once" if hold == 0 else "hidden %d ms" % hold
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
		mi.visible = hold == 0
		var waiting := 0.0
		_w.add_child(mi)
		if hold > 0:
			waiting = await _longest(hold)
			before = _made()
			mi.visible = true
		var firsts := []
		for i in 4:
			firsts.append(roundi(await _longest(0, 1)))
		var shown := maxf(firsts.max(), await _longest(1200))
		got.get_or_add(how, []).append(maxf(waiting, shown))
		var after := _made()
		print("FIRST DRAW %-14s %-14s shown: longest frame %6.1f ms, while hidden %6.1f ms, made when shown (surface/draw/special) %d/%d/%d, first frames %s" % [
			kind, how, shown, waiting, after[0] - before[0], after[1] - before[1], after[2] - before[2], firsts])
		mi.queue_free()
	for how: String in got:
		var a: Array = got[how]
		a.sort()
		print("FIRST DRAW RESULT %-14s median %.1f ms, worst %.1f ms, %d kinds" % [how, a[a.size() / 2], a[-1], a.size()])
	OS.kill(OS.get_process_id())
