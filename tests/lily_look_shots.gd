extends SceneTree
## Lily alone, standing, walking, running, sitting and in bed, from a few sides (Vulkan, xvfb):
##   godot --path . --rendering-method forward_plus --script res://tests/lily_look_shots.gd -- --out=<dir> [stand,walk,run,sit,bed] [--views=front,side,back,bust]
## Prints how far the hem of her skirt strays above where it hangs when she stands ("HEM").

const Motions := preload("res://tests/cloth_motions.gd")
const VIEWS := {"front": [PI, 0.9, 2.0], "three": [PI * 0.8, 0.9, 2.0], "side": [PI * 0.5, 0.9, 2.0], "back": [0.2, 0.9, 2.0],
	"bust": [PI * 0.8, 1.3, 0.75], "bustside": [PI * 0.5, 1.3, 0.75], "hem": [PI * 0.8, 0.45, 0.95]}
const W := 520
const H := 820


func _initialize() -> void:
	await process_frame
	var out := "/tmp"
	var states: PackedStringArray = ["stand", "walk", "bed"]
	var views: PackedStringArray = ["front", "side", "back"]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--views="):
			views = a.substr(8).split(",")
		else:
			states = a.split(",")
	DirAccess.make_dir_recursive_absolute(out)
	var w := Motions.world(root)
	var env := WorldEnvironment.new()
	env.environment = ArtStyle.environment("outpost_day")
	w.add_child(env)
	w.add_child(load("res://art/lighting/sun_rig.tscn").instantiate())
	var ground := MeshInstance3D.new()
	ground.mesh = PlaneMesh.new()
	(ground.mesh as PlaneMesh).size = Vector2(300, 300)
	ground.material_override = load("res://art/materials/ground_grass.tres")
	w.add_child(ground)
	var sv := SubViewport.new()
	sv.size = Vector2i(W, H)
	sv.world_3d = root.world_3d
	sv.msaa_3d = Viewport.MSAA_4X
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(sv)
	var cam := Camera3D.new()
	cam.fov = 24
	sv.add_child(cam)
	cam.make_current()
	for state in states:
		var a: Adventurer = load(Motions.ADV).instantiate()
		a.display_name = "Lily"
		a.class_id = "apothecary"
		a.sex = "female"
		w.add_child(a)
		a.get_node("NameLabel").visible = false
		a.look._is_local = 1
		var brain := a.get_node_or_null("NpcCombatBrain")
		if brain:
			brain.set_physics_process(false)
			brain.set_process(false)
		for k in 40:
			await physics_frame
		var body: Node = a.look.get_node("VrmBody")
		match state:
			"walk":
				a.move_intent = Vector3(0, 0, -0.5)
			"run":
				a.move_intent = Vector3(0, 0, -1)
				a.wants_sprint = true
			"sit":
				a.look.seated = true
				a.look.seat_height = 0.5
				a.set_physics_process(false)
				body.lap(true)
			"bed":
				a.set_physics_process(false)
				a.look.get_driver().begin_wake(true)
		var sheet := Image.create(W * views.size(), H, false, Image.FORMAT_RGB8)
		var worst := -9.0
		for k in 50:
			await physics_frame
			await process_frame
			worst = maxf(worst, _hem(body))
		print("HEM %s: %.3f above its hanging height at worst" % [state, worst])
		for i in views.size():
			var v: Array = VIEWS[views[i]]
			for k in 5:
				await physics_frame
				await process_frame
				var at: Vector3 = a.global_position + Vector3(0, v[1], 0)
				var dist := float(v[2]) * 0.5 / tan(deg_to_rad(12.0))
				if state == "bed":
					at = a.look.get_slot("hips").global_position + Vector3(0, 0.0, 0)
					cam.look_at_from_position(at + [Vector3(3.4, 3.2, 0), Vector3(4.8, 0.3, 0), Vector3(0.6, 4.8, 0)][i % 3], at, Vector3.BACK if i % 3 == 2 else Vector3.UP)
				else:
					cam.look_at_from_position(at + Vector3(sin(v[0]) * dist, 0.1 * v[2], cos(v[0]) * dist), at)
			await RenderingServer.frame_post_draw
			var im := sv.get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(im, Rect2i(0, 0, W, H), Vector2i(i * W, 0))
		sheet.save_jpg("%s/lily_%s.jpg" % [out, state], 0.92)
		print("SHOT ", state)
		a.queue_free()
		await process_frame
	quit()


## How far the highest skirt tip is above its rest, in the frame of the hips (metres, model space).
func _hem(body: Node) -> float:
	var sk: Skeleton3D = body.skel
	var most := -9.0
	var hips := sk.find_bone("J_Bip_C_Hips")
	var to := sk.get_bone_global_rest(hips) * sk.get_bone_global_pose(hips).affine_inverse()
	for b in sk.get_bone_count():
		var n := sk.get_bone_name(b)
		if n.contains("Skirt") and n.contains("2_0") and not n.contains("Coat"):
			most = maxf(most, (to * sk.get_bone_global_pose(b).origin).y - sk.get_bone_global_rest(b).origin.y)
	return most
