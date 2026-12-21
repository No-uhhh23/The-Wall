extends SceneTree
## Eye-level and raised views from deep inside each of the 8 regions beyond the
## Wall, with no monsters, HUD or player in the way. Saves <out>/<biome>_<view>.png.
## Run (needs a window; opengl3 + xvfb in the cloud):
##   godot --rendering-driver opengl3 --audio-driver Dummy --path . \
##     --script res://tests/region_survey.gd -- --no-mobs --no-mount [--out=/tmp/survey] [--only=0,5]

var out_dir := "user://survey"
var only: Array = []


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.substr(6)
		elif a.begins_with("--only="):
			for s in a.substr(7).split(","):
				only.append(int(s))
	root.size = Vector2i(1280, 720)
	var scene: Node = load(BeyondTravel.BEYOND_SCENE).instantiate()
	root.add_child(scene)
	await scene.world_ready
	DirAccess.make_dir_recursive_absolute(out_dir)
	var hud := scene.get_node_or_null("HUD") as CanvasItem
	if hud:
		hud.visible = false
	for c in root.find_children("*", "CanvasLayer", true, false):
		(c as CanvasLayer).visible = false
	var p: Node3D = scene.player
	p.get_node("PlayerController").set_physics_process(false)
	p.set_physics_process(false)
	p.visible = false
	var cam := Camera3D.new()
	cam.far = 6000.0
	cam.fov = 62.0
	scene.add_child(cam)
	cam.current = true
	var gen: BeyondWorldGen = scene.gen
	for b in BeyondWorldGen.Biome.size():
		if not only.is_empty() and not b in only:
			continue
		var at := _heart(gen, b)
		var y := gen.height_at(at.x, at.y)
		p.global_position = Vector3(at.x, y + 1.0, at.y)
		scene.terrain.viewer = cam
		var tag: String = BeyondWorldGen.BIOME_NAMES[b].trim_prefix("The ").replace(" ", "_").to_lower()
		var views := {
			"eye_a": [Vector3(at.x, y + 1.8, at.y), 0.0, -0.06],
			"eye_b": [Vector3(at.x, y + 1.8, at.y), PI * 0.85, -0.06],
			"high": [Vector3(at.x, y + 45.0, at.y), PI * 0.4, -0.3],
		}
		for v in views:
			var d: Array = views[v]
			cam.global_position = d[0]
			cam.rotation = Vector3(d[2], d[1], 0.0)
			scene.terrain.refresh_now(cam.global_position)
			for i in 40:
				await process_frame
			await RenderingServer.frame_post_draw
			var path := "%s/%d_%s_%s.png" % [out_dir, b, tag, v]
			root.get_texture().get_image().save_png(path)
			print("saved ", path, " at ", at)
	quit()


## The most "inside" spot of a biome: a flat-ish dry sample whose ring of
## neighbours 160 m out all share the biome.
func _heart(gen: BeyondWorldGen, b: int) -> Vector2:
	var best := Vector2.ZERO
	var best_score := -1.0
	var step := 96.0
	var lim := BeyondWorldGen.HALF - 300.0
	var x := -lim
	while x <= lim:
		var z := -lim
		while z <= lim:
			if gen.biome_at(x, z) == b and gen.height_at(x, z) > 3.0 and gen.normal_at(x, z).y > 0.93:
				var score := 0.0
				for k in 12:
					var a := k * TAU / 12.0
					for r in [80.0, 160.0, 260.0]:
						if gen.biome_at(x + cos(a) * r, z + sin(a) * r) == b:
							score += 1.0
				score += gen.normal_at(x, z).y * 4.0
				if score > best_score:
					best_score = score
					best = Vector2(x, z)
			z += step
		x += step
	return best
