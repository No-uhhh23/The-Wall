extends SceneTree
## The market stalls with their keepers behind them, without building the town.
## Run: godot --audio-driver Dummy --path . --script res://tests/stall_shots.gd [-- rations,plate,stand --hour=18.6 --view=front|side|face|roof|counter|back --out=DIR]
## With no names: all of them, and the Players' Stand. Prints what each stall costs. Needs a renderer, not --headless.

const MERCHANTS := preload("res://scripts/ui/menus/outpost_merchants.gd")
const VIEWS := {   # from, to (the stall faces +Z)
	"front": [Vector3(-1.6, 2.3, 6.6), Vector3(0.1, 1.75, 0)],
	"side": [Vector3(5.2, 2.2, 4.4), Vector3(0, 1.6, 0)],
	"face": [Vector3(0.35, 1.75, 2.9), Vector3(0, 1.5, 0)],
	"roof": [Vector3(-2.6, 4.3, 4.8), Vector3(0, 2.6, 0)],
	"counter": [Vector3(-1.1, 1.9, 2.9), Vector3(0.1, 1.0, 0.8)],
	"near": [Vector3(1.5, 1.9, 4.0), Vector3(1.0, 2.8, 1.0)],
	"sign": [Vector3(-0.6, 3.0, 3.6), Vector3(-0.1, 3.2, 1.0)],
	"shop": [Vector3(0.5, 2.35, 4.7), Vector3(0.0, 1.55, 0)],
	"back": [Vector3(3.6, 2.4, -4.6), Vector3(0, 1.5, 0)],
}


func _initialize() -> void:
	var out := "user://shots"
	var only: Array = []
	var hours: Array = [13.0]
	var views: Array = ["front"]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
		elif a.begins_with("--hour="):
			hours = Array(a.trim_prefix("--hour=").split(",")).map(func(h): return float(h))
		elif a.begins_with("--view="):
			views = Array(a.trim_prefix("--view=").split(","))
		else:
			only.append_array(a.split(","))
	DirAccess.make_dir_recursive_absolute(out)
	RenderingServer.render_loop_enabled = false
	await process_frame
	var world := Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	env.name = "WorldEnvironment"
	env.environment = ArtStyle.environment("outpost_day")
	world.add_child(env)
	world.add_child(load("res://art/lighting/sun_rig.tscn").instantiate())
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(600, 600)
	ground.mesh = pm
	ground.material_override = TownMats.get_mat("cobble")
	world.add_child(ground)
	var floor_body := StaticBody3D.new()
	var fs := CollisionShape3D.new()
	fs.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(fs)
	world.add_child(floor_body)
	var street := Node3D.new()
	street.name = "Town"
	world.add_child(street)
	var cam := Camera3D.new()
	cam.fov = 60.0
	world.add_child(cam)
	ArtStyle.add_post(cam)
	cam.make_current()
	var town := TownBuilder.new()
	var k := 0
	var spots := {}
	for st: Array in town.STALLS:
		if not only.is_empty() and not (st[0] in only):
			continue
		var at := Vector3(k * 14.0, 0, 0)
		k += 1
		spots[st[0]] = at
		var t0 := Time.get_ticks_msec()
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(st[0])
		var tm := TownMesh.new()
		TownProps.stall(tm, at, 0.0, st[0], rng)
		town.stall_sign(street, at, 0.0, st[1], st[0])
		tm.commit(street, "Stall_" + st[0], false, 60.0)
		var shade := TownMesh.new()
		TownProps.MarketStall.shade(shade, at, 0.0, st[0])
		shade.commit(street, "Shade_" + st[0]).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		var tris := 0
		var surfaces := 0
		for m: MeshInstance3D in street.find_children("Stall_%s*" % st[0], "MeshInstance3D", true, false):
			for i in m.mesh.get_surface_count():
				surfaces += 1
				tris += m.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX].size() / 3
		print("STALL %-8s %3d surfaces %7d tris %4d ms" % [st[0], surfaces, tris, Time.get_ticks_msec() - t0])
		for shop: Dictionary in ShopCatalog.everybody():
			if shop.get("stall", "") == st[1]:
				var om = MERCHANTS.new()
				om._main = world
				var body = om._spawn({"shop": shop, "pos": at + Vector3(0, 0, 1.2 - MERCHANTS.STALL_STEP), "yaw": PI})
				om.free()
				body.set_physics_process(false)
				body.global_position.y = 0.0
	if only.is_empty() or "stand" in only:
		var stage := preload("res://scripts/outpost/town/players_stage.gd")
		var at := Vector3(k * 14.0, 0, 0)
		var tm := TownMesh.new()
		var t0 := Time.get_ticks_msec()
		stage.build(tm, at)
		tm.commit(street, "Stage", false, 60.0)
		var shade := TownMesh.new()
		stage.shade(shade, at)
		shade.commit(street, "StageShade").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		print("STAND %d ms" % (Time.get_ticks_msec() - t0))
		var stand := Node3D.new()
		stand.set_script(preload("res://scripts/essentials/players_stand.gd"))
		stand.position = at
		stand.rotation_degrees.y = stage.YAW
		street.add_child(stand)
		stand._build()
		spots["stand"] = at
	town.free()
	for i in 20:
		await process_frame
	for h: float in hours:
		WorldTime.set_time(2, h)
		var dn := world.get_node_or_null("DayNight")
		if dn == null:
			dn = DayNight.attach(world)
			await process_frame
			dn.hud.visible = false
		dn._scan_lamps()
		dn._update_lamps()
		dn.set_process(false)
		dn.update_now()
		for key: String in spots:
			for v: String in views:
				var turn := Basis(Vector3.UP, -PI / 2.0 if key == "stand" else 0.0)
				var back := 1.3 if key == "stand" else 1.0
				cam.global_position = spots[key] + turn * (VIEWS[v][0] * Vector3(back, 1, back))
				cam.look_at(spots[key] + turn * VIEWS[v][1])
				await process_frame
				RenderingServer.force_draw(false)
				RenderingServer.force_draw(false)
				root.get_texture().get_image().save_jpg("%s/%s_%s_%02d.jpg" % [out, key, v, int(h)], 0.9)
	OS.kill(OS.get_process_id())
