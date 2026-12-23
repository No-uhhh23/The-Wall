extends SceneTree
## Sparks, puffs and world text: what the second one of a kind costs once the first is gone.
## Needs a renderer, the picture is 64 x 64:
##   xvfb-run -a godot --path . --rendering-driver vulkan --resolution 64x64 --script res://tests/kept_looks_test.gd
## -- --text-not-ready shows what the text on the grave's board costs without it.
## Headless it only checks that the kinds are told apart and kept.

var failed := 0


func _initialize() -> void:
	_go.call_deferred()


func _check(ok: bool, what: String) -> void:
	if not ok:
		failed += 1
		print("FAILED ", what)


func _longest(n: int) -> float:
	var worst := 0.0
	for i in n:
		var t := Time.get_ticks_usec()
		await process_frame
		worst = maxf(worst, (Time.get_ticks_usec() - t) / 1000.0)
	return worst


func _spark(picture: Texture2D) -> GeometryInstance3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.albedo_texture = picture
	var b := MeshInstance3D.new()
	b.mesh = QuadMesh.new()
	b.material_override = m
	return b


func _puff(picture: Texture2D) -> GeometryInstance3D:
	var p := GPUParticles3D.new()
	var m := ParticleProcessMaterial.new()
	m.turbulence_enabled = true
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	var ramp := GradientTexture1D.new()
	ramp.gradient = Gradient.new()
	m.color_ramp = ramp
	p.process_material = m
	p.draw_pass_1 = QuadMesh.new()
	return p


func _go() -> void:
	var drawn := DisplayServer.get_name() != "headless"
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.current = true
	var picture := GradientTexture2D.new()
	picture.gradient = Gradient.new()
	await _longest(30)
	for made: Array in [["spark", _spark], ["puff", _puff]]:
		var ms := []
		for round in 4:                        # nobody keeps it, nobody, seen here, seen before
			var g: GeometryInstance3D = made[1].call(picture)
			KeptLooks.off = round < 2
			g.position = Vector3(0, 0, -4)
			if round == 2:
				var had := KeptLooks.count()
				KeptLooks.see(g)
				_check(KeptLooks.count() == had + 1, "%s: its kind is kept" % made[0])
			elif round == 3:
				var had := KeptLooks.count()
				KeptLooks.see(g)
				_check(KeptLooks.count() == had, "%s: another of the kind is not kept too" % made[0])
			root.add_child(g)
			ms.append(await _longest(3))
			g.free()
			await _longest(6)
		print("KEPT %s: first %.0f ms, again %.0f ms, again and kept from here %.0f ms, with one kept %.1f ms" % ([made[0]] + ms))
		if drawn:
			_check(ms[3] < ms[1] * 0.5, "%s: kept, it costs less than half" % made[0])
	var plain := StandardMaterial3D.new()
	var lit := StandardMaterial3D.new()
	lit.emission_enabled = true
	_check(KeptLooks.kind_of(plain) != KeptLooks.kind_of(lit), "glowing is another kind")
	lit.emission_enabled = false
	lit.albedo_color = Color.RED
	_check(KeptLooks.kind_of(plain) == KeptLooks.kind_of(lit), "red is the same kind")

	var texts := 0
	var bare := "--text-not-ready" in OS.get_cmdline_user_args()
	while not bare and KeptLooks.ready_text(root):
		texts += 1
		await _longest(4)
	_check(bare or texts == KeptLooks.TEXTS.size(), "all kinds of text made ready")
	await create_timer(1.5).timeout            # what the others began on workers is done by then
	var l := Label3D.new()
	l.shaded = true
	l.double_sided = false
	l.font = load("res://scenes/ui/fonts/Cinzel-Bold.ttf")
	l.font_size = 96
	l.outline_size = 0                       # as on the grave; an outline has letters of its own to paint
	l.text = "ALDRIC VANE"
	l.visible = false
	root.add_child(l)
	print("KEPT text on a board, %s: longest frame %.1f ms" % ["not made ready" if bare else "made ready before", await _longest(3)])
	print("kept_looks_test: %d failed" % failed)
	OS.kill(OS.get_process_id())
