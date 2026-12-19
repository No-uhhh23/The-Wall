extends SceneTree
## Pictures of clothes in mid-motion, off screen and muted: one sheet per
## person and motion, a row each from the front, side and back.
##   OUT=<dir> bash tests/cloth_shots.sh run,roll garb:shadow:female sunforged:metal:male [--cells=5]

const Motions := preload("res://tests/cloth_motions.gd")
const VIEWS := [PI * 0.9, PI * 0.5, 0.2]
const W := 250
const H := 330


func _initialize() -> void:
	await process_frame
	var out := ""
	var motions: PackedStringArray = []
	var who: PackedStringArray = []
	var cells := 5
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--cells="):
			cells = int(a.substr(8))
		elif motions.is_empty():
			motions = a.split(",")
		else:
			who.append(a)
	var w := Motions.world(root)
	var env := WorldEnvironment.new()
	env.environment = ArtStyle.environment("outpost_day")
	w.add_child(env)
	w.add_child(load("res://art/lighting/sun_rig.tscn").instantiate())
	var ground := MeshInstance3D.new()
	ground.mesh = PlaneMesh.new()
	(ground.mesh as PlaneMesh).size = Vector2(200, 200)
	ground.material_override = load("res://art/materials/ground_grass.tres")
	w.add_child(ground)
	var eyes := []
	for v in VIEWS:
		var sv := SubViewport.new()
		sv.size = Vector2i(W, H) * 2
		sv.world_3d = root.world_3d
		sv.msaa_3d = Viewport.MSAA_4X
		sv.render_target_update_mode = SubViewport.UPDATE_DISABLED
		root.add_child(sv)
		var cam := Camera3D.new()
		cam.fov = 30
		sv.add_child(cam)
		cam.current = true
		eyes.append([sv, cam, v])
	var own := Camera3D.new()
	w.add_child(own)
	own.current = true
	var n := 0
	for m in motions:
		var spec: Array = Motions.MOTIONS[m]
		for id in who:
			var a := Motions.person(w, id, m)
			a.global_position = Vector3(0, 0.02, 0)
			var rig: Node3D = null
			if m == "ride":
				rig = load("res://scripts/mounts/mount_rig.gd").new()
				a.add_child(rig)
				rig.setup(load("res://scripts/mounts/mount_catalog.gd").get_mount("courser").look)
				rig.move_speed = 9.0
			var sheet := Image.create(W * cells, H * 3, false, Image.FORMAT_RGB8)
			var f := 0
			for cell in cells:
				var until: int = spec[0] + cell * spec[1]
				while f <= until:
					Motions.drive(a, m, f)
					if rig:
						a.look.seat_height = rig.seat_y + 0.05 - float(a.look._d.hip_y)
					own.global_position = a.global_position + Vector3(0, 1.4, 4)
					await physics_frame
					await process_frame
					f += 1
				var at: Vector3 = a.look.get_slot("hips").global_position
				at.y = maxf(a.global_position.y + 0.85, at.y - 0.1)
				for e in eyes:
					(e[1] as Camera3D).look_at_from_position(at + Vector3(sin(e[2]), 0.12, cos(e[2])) * 4.1, at)
					(e[0] as SubViewport).render_target_update_mode = SubViewport.UPDATE_ONCE
				await RenderingServer.frame_post_draw
				await process_frame
				await RenderingServer.frame_post_draw
				f += 1
				for r in 3:
					var im: Image = (eyes[r][0] as SubViewport).get_texture().get_image()
					im.convert(Image.FORMAT_RGB8)
					im.resize(W, H, Image.INTERPOLATE_LANCZOS)
					sheet.blit_rect(im, Rect2i(0, 0, W, H), Vector2i(cell * W, r * H))
			var path := "%s/%s_%s.png" % [out, m, id.replace(":", "_")]
			sheet.save_png(path)
			print("SHOT ", path.get_file())
			a.queue_free()
			n += 1
	quit()
