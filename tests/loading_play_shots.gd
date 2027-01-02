extends SceneTree
## Plays loading screens and takes one picture of each after every act, quickly: nothing is drawn in
## between, and the clock is the game's own (--fixed-fps 60), so a minute of play takes seconds.
##   godot --audio-driver Dummy --rendering-driver opengl3 --fixed-fps 60 --resolution 1920x1080 --path . \
##     -s tests/loading_play_shots.gd -- <out_dir> [vignette ...]
## Acts: lists of [what, seconds, points on the painting (u, v)...]: "idle", "click" each point, "drag" through them, "hold" at the first.

const ACTS := {
	"lantern_night": [["idle", 2.0], ["hold", 2.0, .3, .5], ["click", 1.0, .2, .6, .4, .45, .15, .4], ["idle", 6.0]],
	"starfall": [["idle", 1.0], ["stars", 2.0], ["click", 0.5, .25, .12]],
	"deepwood_fireflies": [["idle", 2.0], ["hold", 3.6, .5, .45], ["hold", 3.6, .35, .45]],
	"frostpeak_aurora": [["idle", 2.0], ["drag", 2.5, .1, .5, .3, .38, .5, .52, .7, .42, .9, .5], ["idle", 2.0]],
	"mirefen_waters": [["idle", 2.0], ["click", 1.8, .5, .8, .68, .83], ["pads", 2.0]],
	"shimmer_prism": [["idle", 1.0], ["drag", 1.5, .2, .2, .3, .5], ["click", 0.2, .231, .5, .746, .5, .37, .7]],
	"sunscar_mesas": [["idle", 1.0], ["drag", 2.0, .5, .5, .4, .62], ["drag", 2.0, .4, .62, .4, .8], ["click", 0.5, .42, .90, .5, .87, .62, .93]],
	"ashen_embers": [["idle", 2.0], ["drag", 2.0, .15, .6, .35, .3, .6, .55, .85, .25], ["hold", 3.0, .5, .48], ["idle", 1.0]],
	"floating_isles": [["idle", 2.0], ["click", 3.0, .1, .3, .2, .2], ["hold", 5.0, .6, .25]],
	"sea_of_clouds": [["idle", 2.0], ["drag", 2.5, .15, .5, .35, .25, .6, .5, .75, .2, .9, .4], ["idle", 1.0]],
	"verdant_petals": [["idle", 2.0], ["click", 0.3, .2, .88, .35, .8, .5, .92, .6, .82, .75, .9, .9, .95], ["drag", 1.2, .1, .4, .8, .5]],
	"relic_shrine": [["idle", 1.0], ["runes", 1.0], ["idle", 3.0]],
}
var _out := ""


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0]
	DirAccess.make_dir_recursive_absolute(_out)
	# drawn only for the pictures; needs --fixed-fps
	RenderingServer.render_loop_enabled = false
	var loading: LoadingScreen = root.get_node("Loading")
	loading.busy = true                 # no warming-up of its own in between
	for i in 3:
		await process_frame
	loading._toys.wait_to_finish()      # the toys' pictures and sounds
	loading._toys = Thread.new()
	for n: String in (args.slice(1) if args.size() > 1 else LoadingScreen.VIGNETTES):
		loading._build("res://scenes/main.tscn", {"vignette": n})
		loading._curtain.modulate.a = 1.0
		loading._progress = 0.55
		var v: LoadingVignette = loading._vignette
		while not v.painting_ready():
			await process_frame
		v._art.modulate.a = 1.0
		await _wait(0.4)
		var k := 0
		var worst := 0
		for act: Array in ACTS[n]:
			var pts: Array = []
			for i in range(2, act.size(), 2):
				pts.append(v.art(act[i], act[i + 1]))
			match act[0]:
				"idle": await _wait(act[1])
				"hold":
					_press(v, pts[0], true)
					await _wait(act[1])
				"click", "pads", "runes":
					if act[0] == "pads":
						for p: Vector2 in v.PADS:
							pts.append(v.art(p.x, p.y))
					if act[0] == "runes":
						for r in v._runes:
							pts.append(v._rune_pos(r))
					for p: Vector2 in pts:
						_press(v, p, true)
						await _wait(0.05)
						_press(v, p, false)
						await _wait(act[1] / pts.size())
				"drag", "stars":
					if act[0] == "stars":
						for s in v._stars.slice(0, 5):
							pts.append(s.pos)
					_press(v, pts[0], true)
					var steps := int(act[1] * 60.0)
					for i in steps:
						var at := float(i + 1) / steps * (pts.size() - 1)
						var j := mini(int(at), pts.size() - 2)
						_move(v, (pts[j] as Vector2).lerp(pts[j + 1], at - j))
						await process_frame
			await _shot("%s_%d" % [n, k])
			if act[0] in ["hold", "drag", "stars"]:
				_press(v, v.mouse, false)
				await _wait(0.5)
			k += 1
		# what one frame of the toy costs the processor
		for i in 60:
			var t0 := Time.get_ticks_usec()
			v._process(1.0 / 60.0)
			worst += Time.get_ticks_usec() - t0
		print("%s tick %.2f ms a frame" % [n, worst / 60000.0])
		loading._curtain.free()
		loading._curtain = null
	OS.kill(OS.get_process_id())


func _wait(sec: float) -> void:
	for i in int(sec * 60.0):
		await process_frame


func _shot(name: String) -> void:
	RenderingServer.render_loop_enabled = true
	for i in 2:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(_out.path_join(name + ".jpg"), 0.9)
	RenderingServer.render_loop_enabled = false


func _press(v: LoadingVignette, p: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.position = v._stage.get_transform() * p
	v._gui_input(e)


func _move(v: LoadingVignette, p: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = v._stage.get_transform() * p
	e.relative = e.position - v._stage.get_transform() * v.mouse
	v._gui_input(e)
