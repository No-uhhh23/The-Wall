extends SceneTree
## The new region scenery (BeyondShapes via BeyondScatter) where it really
## stands in the land beyond: for each kind, the camera goes to the instance
## nearest the middle of its region and looks at it from 18-30 m.
## Run (opengl3 + xvfb in the cloud):
##   godot --rendering-driver opengl3 --audio-driver Dummy --path . \
##     --script res://tests/region_features_shots.gd -- --no-mobs --no-mount --no-loot [--out=/tmp/f] [--kinds=HOODOO,VENT]

const KINDS := ["HOODOO", "SUCCULENT", "BONES", "BASALT", "VENT", "OBSIDIAN", "GLASSTREE", "POOL", "SHARD", "SPIRE"]
const DIST := {"HOODOO": 30.0, "SUCCULENT": 7.0, "BONES": 20.0, "BASALT": 16.0, "VENT": 20.0, "OBSIDIAN": 22.0,
	"GLASSTREE": 14.0, "POOL": 16.0, "SHARD": 24.0, "SPIRE": 45.0}


func _initialize() -> void:
	var out_dir := "user://features"
	var kinds: Array = KINDS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.substr(6)
		elif a.begins_with("--kinds="):
			kinds = Array(a.substr(8).split(","))
	root.size = Vector2i(1280, 720)
	var scene: Node = load(BeyondTravel.BEYOND_SCENE).instantiate()
	root.add_child(scene)
	await scene.world_ready
	DirAccess.make_dir_recursive_absolute(out_dir)
	for c in root.find_children("*", "CanvasLayer", true, false):
		(c as CanvasLayer).visible = false
	var p: Node3D = scene.player
	p.get_node("PlayerController").set_physics_process(false)
	p.set_physics_process(false)
	p.visible = false
	var cam := Camera3D.new()
	cam.far = 6000.0
	cam.fov = 60.0
	scene.add_child(cam)
	cam.current = true
	var gen: BeyondWorldGen = scene.gen
	for kind in kinds:
		var best := Transform3D()
		var best_d := INF
		for mmi in scene.scatter.get_children():
			if not mmi is MultiMeshInstance3D or not ("_%s_" % kind) in String(mmi.name):
				continue
			var mm: MultiMesh = mmi.multimesh
			for i in mm.instance_count:
				var xf := mm.get_instance_transform(i)
				var b := gen.biome_at(xf.origin.x, xf.origin.z)
				# Prefer ones well inside their region and on fairly level ground.
				var d := 0.0
				for k in 6:
					var a := k * TAU / 6.0
					if gen.biome_at(xf.origin.x + cos(a) * 150.0, xf.origin.z + sin(a) * 150.0) != b:
						d += 1000.0
				d += xf.origin.length() * 0.01 + i * 0.001
				if d < best_d:
					best_d = d
					best = xf
		if best_d == INF:
			print("no ", kind)
			continue
		var at := best.origin
		var dist: float = DIST.get(kind, 20.0)
		for view in 2:
			var a := 0.6 + view * 2.3
			var eye := at + Vector3(cos(a), 0, sin(a)) * dist
			eye.y = gen.height_at(eye.x, eye.z) + 1.8 + dist * 0.12
			p.global_position = Vector3(eye.x, gen.height_at(eye.x, eye.z) + 1.0, eye.z)
			cam.global_position = eye
			cam.look_at(at + Vector3.UP * dist * 0.15)
			scene.terrain.refresh_now(eye)
			for i in 30:
				await process_frame
			await RenderingServer.frame_post_draw
			var path := "%s/%s_%d.png" % [out_dir, kind.to_lower(), view]
			root.get_texture().get_image().save_png(path)
			print("saved ", path, " at ", at)
	quit()
