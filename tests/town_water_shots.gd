extends SceneTree
## The town's small waters up close, day and night, without building the town:
## the bathhouse's foot-bath, the stable's trough, the Moonwell,
## the ruins' rainwater.
## With --wade someone crosses the foot-bath first. Under a minute in the cloud:
##   VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a godot --audio-driver Dummy --path . \
##     --script res://tests/town_water_shots.gd -- --out=/tmp/water [--hours=12,23] [--only=bath,trough,well,ruin] [--wade]

const Water := preload("res://scripts/water/water_world.gd")
const HOUSES := {"bath": "Bathhouse", "trough": "Stables"}

var args := {"out": "/tmp/water", "hours": "12,23", "only": "bath,trough,well,ruin"}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(args.out)
	root.size = Vector2i(960, 540)
	RenderingServer.render_loop_enabled = false
	WorldTime.frozen = true
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	var env := WorldEnvironment.new()
	env.name = "WorldEnvironment"
	env.environment = ArtStyle.environment("outpost_day")
	world.add_child(env)
	world.add_child(load("res://art/lighting/sun_rig.tscn").instantiate())
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(600, 600)
	ground.mesh = pm
	ground.position.y = -0.02
	ground.material_override = TownMats.get_mat("cobble")
	world.add_child(ground)
	var cam := Camera3D.new()
	cam.fov = 60.0
	world.add_child(cam)
	ArtStyle.add_post(cam)
	cam.make_current()
	var town := TownBuilder.new()
	town._define_roads()
	town._rng.seed = town.town_seed
	var holder := Node3D.new()
	holder.name = "Town"
	world.add_child(holder)
	var spots := {}      # name -> [eye, target]
	for what: String in args.only.split(","):
		if what == "well":
			var tm := TownMesh.new()
			var sp := Vector3(68, 0.8, -178)
			tm.lathe(sp + Vector3(0, -0.24, 0), [Vector2(0, -0.5), Vector2(4.15, -0.5), Vector2(4.3, 0.5), Vector2(3.95, 0.5), Vector2(3.9, 0.0), Vector2(0, 0.0)], 22, "stone_blue", Vector3.ZERO, true)
			tm.cyl(sp + Vector3(0, 0.2, 0), 3.85, 0.04, "spring", 22)
			tm.commit(holder, "Well")
			TownFx.light(holder, sp + Vector3(0, 1.5, 0), Color(0.35, 0.95, 0.85), 2.5, 14.0)
			spots[what] = [sp + Vector3(3.0, 3.2, 6.0), sp]
			continue
		if what == "ruin":      # the sunken court's rainwater, and an islet's pool beyond
			var tm := TownMesh.new()
			tm.quad(Vector3(-76, 0.01, 9), Vector3(-60, 0.01, 9), Vector3(-60, 0.01, -3), Vector3(-76, 0.01, -3), "ancient_slab")
			tm.cyl(Vector3(-69.5, 0.04, 5), 1.5, 0.05, "water", 24)
			tm.cyl(Vector3(-65.5, 0.05, 5), 1.7, 0.4, "still_water", 28)
			tm.commit(holder, "Ruin")
			spots[what] = [Vector3(-67.5, 2.4, 10), Vector3(-67.5, 0, 5)]
			continue
		for s: Dictionary in town._building_specs():
			if s.name == HOUSES[what]:
				var d := s.duplicate()
				d.pos = Vector3(s.at.x, 0, s.at.y)
				d.yaw = 0.0
				var b: Dictionary = await TownBuilding.build(holder, d)
				var at := _water(b.node)
				var out: Vector3 = (at - d.pos) * Vector3(1, 0, 1)
				out = Vector3(signf(out.x), 0, 0)
				spots[what] = [at + out * 2.2 + Vector3(0, 2.6, 1.6), at - out * 0.2]
	town.free()
	var water: Node3D = Water.attach(world, [holder])
	for i in 20:
		await physics_frame
	print("pools ", water.pools)
	var dn: Node = null
	for hour: String in args.hours.split(","):
		WorldTime.set_time(2, float(hour))
		if dn == null:
			dn = DayNight.attach(world)
			await process_frame
			dn.hud.visible = false
			dn.set_process(false)
		dn._scan_lamps()
		dn._update_lamps()
		dn.update_now()
		for nm: String in spots:
			cam.look_at_from_position(spots[nm][0], spots[nm][1])
			if args.has("wade") and nm == "bath":
				await _wade(world, spots[nm][1])
				RenderingServer.render_loop_enabled = false
			for i in 3:
				await process_frame
			for i in 3:
				RenderingServer.force_draw(false)
			root.get_texture().get_image().save_jpg("%s/%s_%s.jpg" % [args.out, nm, hour], 0.92)
			print("saved %s_%s at %.0f s" % [nm, hour, Time.get_ticks_msec() / 1000.0])
	OS.kill(OS.get_process_id())   # a normal quit hangs for minutes in the cloud


## The middle of a house's outdoor water.
func _water(node: Node3D) -> Vector3:
	for mi: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh is ArrayMesh:
			for s in mi.mesh.get_surface_count():
				if mi.mesh.surface_get_name(s) in ["water", "spring"]:
					var box := AABB()
					for v: Vector3 in mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
						if v.y < 1.0:
							box = AABB(v, Vector3.ZERO) if box == AABB() else box.expand(v)
					return mi.global_transform * box.get_center()
	return node.global_position


func _wade(world: Node3D, mid: Vector3) -> void:
	var who := Node3D.new()
	var pc := Node.new()
	pc.name = "PlayerController"
	who.add_child(pc)
	who.add_to_group("players")
	world.add_child(who)
	RenderingServer.render_loop_enabled = false
	for f in 60:
		who.position = mid + Vector3(0.0, -0.18, 1.2 - f * 0.03)
		await physics_frame
	who.queue_free()
