extends SceneTree
## Monsters in the real land beyond:
##   godot --audio-driver Dummy --path . --script res://tests/mob_beyond_test.gd [-- --shots]
## Loads the beyond scene at a few spawns, checks packs appear around the
## player (none right at the way-back shaft), that boss lairs exist, and with
## --shots saves user://shots/beyond_mobs_<spawn>.png looking at the nearest pack.

const SPAWNS := [&"verdant_gate", &"deepwood_hollow", &"frostpeak_ledge", &"sunscar_mesa", &"cinder_hollow", &"glasswind_steppe", &"mirefen_shallows", &"stonehorn_rise"]
var fails: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var shots := "--shots" in OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute("user://shots")
	for sp in SPAWNS:
		BeyondTravel.pending_spawn = sp
		var scene: Node3D = load("res://scenes/beyond/beyond.tscn").instantiate()
		root.add_child(scene)
		current_scene = scene
		while not scene.ready_to_play:
			await process_frame
		var spawner: MobSpawner = scene.get_node_or_null("Mobs")
		if spawner == null:
			fails.append("%s: no spawner" % sp)
			continue
		scene.player.set_physics_process(false)
		for i in 90:
			await physics_frame
		var mobs := spawner.all_mobs()
		var p: Vector3 = scene.player.global_position
		var nearest: Mob = null
		var kinds := {}
		for m: Mob in mobs:
			kinds[m.mob_id] = true
			if nearest == null or m.global_position.distance_to(p) < nearest.global_position.distance_to(p):
				nearest = m
			if Vector2(m.home.x, m.home.z).distance_to(Vector2(p.x, p.z)) < MobSpawner.SAFE_RADIUS - 1.0:
				fails.append("%s: %s spawned in the safe circle" % [sp, m.mob_id])
		print("%s: %d mobs %s, nearest %.0f m" % [sp, mobs.size(), kinds.keys(), nearest.global_position.distance_to(p) if nearest else -1.0])
		if mobs.size() < 3:
			fails.append("%s: only %d mobs" % [sp, mobs.size()])
		if shots and nearest:
			var cam: Camera3D = scene.player.get_node("CameraPivot/SpringArm3D/Camera3D")
			var tp := nearest.global_position
			var look := cam.duplicate() as Camera3D
			scene.add_child(look)
			var dir := Vector3(0.6, 0.0, 0.8).normalized()
			var dist := 6.0 + nearest.collision_size().y * 3.0
			var cp := tp + dir * dist
			cp.y = scene.gen.height_at(cp.x, cp.z) + 1.5 + nearest.collision_size().y
			look.global_position = cp
			look.look_at(tp + Vector3(0, nearest.collision_size().y * 0.5, 0))
			look.current = true
			scene.terrain.refresh_now(tp)
			for i in 40:
				await process_frame
			await RenderingServer.frame_post_draw
			var img := root.get_texture().get_image()
			img.resize(img.get_width() / 2, img.get_height() / 2)
			img.save_png("user://shots/beyond_mobs_%s.png" % sp)
		if sp == SPAWNS[0]:
			# Smaller places (BeyondStructures) get keepers.
			var pois := spawner.poi_sites()
			if pois.size() < 20:
				fails.append("only %d smaller places known to the spawner" % pois.size())
			var empty := 0
			for g: Dictionary in pois:
				if spawner.poi_keepers(String(g.kind), scene.gen.biome_at(g.pos.x, g.pos.z), RandomNumberGenerator.new()).is_empty():
					empty += 1
			if empty > 0:
				fails.append("%d smaller places have nobody to keep them" % empty)
			if not pois.is_empty():
				spawner._fill_poi(pois[0])
				await physics_frame
				var kept: Array = pois[0].mobs
				print("%s (%s): kept by %s" % [pois[0].name, pois[0].kind, kept.map(func(m): return "%s%s" % [m.mob_id, (" [" + m.elite + "]") if m.elite != "" else ""])])
				if kept.is_empty():
					fails.append("filling %s spawned nobody" % pois[0].name)
		if sp == &"cinder_hollow" or sp == &"deepwood_hollow":
			if spawner.lair_positions().size() < 2:
				fails.append("boss lairs missing")
		scene.queue_free()
		await process_frame
		await process_frame
	if fails.is_empty():
		print("MOB BEYOND TEST: PASS")
		quit(0)
	else:
		for f in fails:
			printerr("FAIL: ", f)
		print("MOB BEYOND TEST: FAIL")
		quit(1)
