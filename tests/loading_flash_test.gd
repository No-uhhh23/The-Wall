extends SceneTree
## Nothing on a loading screen may flash: flashing light can set off a seizure.
## Plays every toy hard (a quick tapping, sweeping hand) and looks at the picture 15 times a second, in
## 16 x 9 patches. A flash is a patch going up and down again by a tenth of full brightness or more with
## the darker side below 0.8 (WCAG 2.3.1). Fails when more than two flashes in any second cover a tenth of
## the screen or more (stricter than the three flashes and quarter of the view the guideline allows).
##   xvfb-run godot --audio-driver Dummy --rendering-driver opengl3 --fixed-fps 60 --resolution 480x270 \
##     --path . -s tests/loading_flash_test.gd [-- vignette ...]

const SEC := 8.0
const PATCHES := Vector2i(16, 9)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	RenderingServer.render_loop_enabled = false      # drawn by hand below; needs --fixed-fps
	var loading: LoadingScreen = root.get_node("Loading")
	loading.busy = true
	for i in 3:
		await process_frame
	loading._toys.wait_to_finish()
	loading._toys = Thread.new()
	var bad := 0
	var args := OS.get_cmdline_user_args()
	for n: String in (args if args.size() > 0 else PackedStringArray(LoadingScreen.VIGNETTES)):
		loading._build("res://scenes/main.tscn", {"vignette": n})
		loading._curtain.modulate.a = 1.0
		var v: LoadingVignette = loading._vignette
		while not v.painting_ready():
			await process_frame
		for i in 30:
			await process_frame
		var was: Array = []          # per patch: [the last turning point, going up?]
		var turns: Array = []        # [second, patch] of every half flash
		var steepest := 0.0
		var before := PackedFloat32Array()
		for f in int(SEC * 60.0):
			var at := f / 60.0
			var p := v.art(0.5 + 0.42 * sin(at * 2.3), 0.55 + 0.38 * sin(at * 3.7 + 1.0))
			v.mouse = p
			if f % 12 == 0 and at < SEC * 0.5:      # first half: tapping five times a second
				v.mouse_down = true
				v._on_press(p)
			elif f % 12 == 6 and at < SEC * 0.5:
				v.mouse_down = false
				v._on_release(p)
			elif f == int(SEC * 30.0):              # second half: one long hold
				v.mouse_down = true
				v._on_press(p)
			else:
				v._on_move(p, Vector2(8, 5))
			await process_frame
			if f % 4:
				continue
			RenderingServer.force_draw(false)
			var img := root.get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			img.resize(PATCHES.x, PATCHES.y, Image.INTERPOLATE_TRILINEAR)
			var now := PackedFloat32Array()
			for y in PATCHES.y:
				for x in PATCHES.x:
					now.append(img.get_pixel(x, y).srgb_to_linear().get_luminance())
			if was.is_empty():
				for l in now:
					was.append([l, l])           # lowest and highest since the last turn
			else:
				var jump := 0.0
				for i in now.size():
					jump += absf(now[i] - before[i]) / now.size()
					var w: Array = was[i]
					w[0] = minf(w[0], now[i])
					w[1] = maxf(w[1], now[i])
					if w[0] < 0.8 and (now[i] - w[0] >= 0.1 or w[1] - now[i] >= 0.1):
						turns.append([at, i])
						was[i] = [now[i], now[i]]
				steepest = maxf(steepest, jump)
			before = now
		# the worst second: patches with more than two flashes (four half ones) in it
		var worst := 0
		for s in int(SEC * 4.0):
			var count := {}
			for h in turns:
				if h[0] >= s * 0.25 and h[0] < s * 0.25 + 1.0:
					count[h[1]] = count.get(h[1], 0) + 1
			worst = maxi(worst, count.values().filter(func(c: int) -> bool: return c > 4).size())
		var fine := worst < PATCHES.x * PATCHES.y / 10
		bad += 0 if fine else 1
		print("%s  %s: %d of %d patches flash in the worst second, %d half flashes in all, biggest change of the whole picture in 1/15 s %.3f" % [
				"ok  " if fine else "FAIL", n, worst, PATCHES.x * PATCHES.y, turns.size(), steepest])
		loading._curtain.free()
		loading._curtain = null
		loading._vignette = null
	print("LOADING FLASH TEST ", "PASSED" if bad == 0 else "FAILED")
	OS.kill(OS.get_process_id())
