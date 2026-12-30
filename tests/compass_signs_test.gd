extends SceneTree
## Which marks the compass shows (CompassChoice) and, with a window, a sheet of every sign in colour and in grey:
##   godot --headless --path . --script res://tests/compass_signs_test.gd
##   xvfb-run godot --audio-driver Dummy --rendering-driver opengl3 --path . --script res://tests/compass_signs_test.gd -- OUTDIR

const Choice := preload("res://scripts/essentials/compass_choice.gd")
const Signs := preload("res://scripts/ui/mark_signs.gd")
var fails := 0


func _init() -> void:
	_run.call_deferred()


func ok(cond: bool, what: String) -> void:
	print("ok: " if cond else "FAIL: ", what)
	fails += 0 if cond else 1


func _m(kind: String, metres: float) -> Dictionary:
	return {"kind": kind, "pos": Vector3(0, 0, -metres), "label": "%s %d" % [kind, metres]}


func _kinds(all: Array, now := {"beyond": true}, was := []) -> Array:
	return Choice.pick(all, Vector3.ZERO, now, was).map(func(m: Dictionary) -> String: return m.kind)


func _run() -> void:
	var land := [_m("home", 900), _m("castle", 2000), _m("town", 1800), _m("treasure", 1500), _m("beacon", 1200), _m("pack", 20)]
	ok(_kinds(land) == ["home"], "nothing to follow: the gate home alone")
	ok(_kinds(land + [_m("quest", 700)]) == ["quest"], "a quest: its star alone")
	ok(_kinds(land + [_m("quest", 700)], {"beyond": true, "health": 0.2}) == ["quest", "home"], "badly hurt: the gate too")
	ok(_kinds([_m("home", 200), _m("quest", 700), _m("castle", 300)]) == ["quest", "home"], "two at most, the gate before a castle")
	ok(_kinds([_m("home", 900), _m("quest", 700), _m("castle", 300), _m("town", 250)]) == ["quest", "castle"], "a castle near the way")
	ok(_kinds([_m("quest", 700), _m("castle", 60)]) == ["quest"], "not the one you stand in")
	var full: Array = []
	for k: String in Signs.KINDS + ["home", "shaft"]:
		for d in [130, 200, 290]:
			full.append(_m(k, d))
	var got := _kinds(full, {"beyond": true, "health": 0.1})
	ok(got.size() <= Choice.MOST, "never more than %d: %s" % [Choice.MOST, got])
	ok(_kinds([_m("stash", 60), _m("shaft", 300), _m("land", 400)], {}) == [], "in town: none")
	ok(_kinds([_m("stash", 60), _m("shaft", 80)], {"loot": true}) == ["shaft"], "in town: one at the most")
	ok(_kinds([_m("stash", 60)], {"loot": true}) == ["stash"], "the stash when you carry things")
	var c := _m("castle", 640)
	ok(_kinds([c, _m("quest", 9)]) == ["quest"] and _kinds([c, _m("quest", 9)], {"beyond": true}, [c]) == ["quest", "castle"], "what is shown goes later than it comes")
	for k: String in Signs.KINDS:
		ok(k in ["quest", "land", "secret", "treasure"] or Signs.SHAPES.has(k), "%s has a sign" % k)
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		await _sheet(args[0])
	print("done, %d failed" % fails)
	OS.kill(OS.get_process_id())


func _sheet(out: String) -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(1200, 330)
	var on := Control.new()
	on.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(on)
	on.draw.connect(func() -> void:
		on.draw_rect(Rect2(0, 0, 1200, 330), Color(0.33, 0.36, 0.38))
		on.draw_rect(Rect2(0, 200, 1200, 130), Color(0.80, 0.72, 0.55))
		for i in Signs.KINDS.size():
			var x := 45.0 + i * 78.0
			Signs.draw(on, Signs.KINDS[i], Vector2(x, 45), 26.0)
			Signs.draw(on, Signs.KINDS[i], Vector2(x, 110), 11.0 if i == 0 else 9.0)
			Signs.draw(on, Signs.KINDS[i], Vector2(x, 160), 8.0 if i == 0 else 6.5)
			Signs.draw(on, Signs.KINDS[i], Vector2(x, 240), 9.0, Color(0.2, 0.11, 0.09), Color(0.96, 0.9, 0.74))
			on.draw_string(UiTheme.font("body"), Vector2(x - 24, 300), Signs.KINDS[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color.BLACK)
		Signs.draw(on, "home", Vector2(1185 - 60, 160), 6.5, Signs.LIGHT, Signs.DARK, true))
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(out)
	img.save_png(out + "/signs.png")
