extends SceneTree
## Dead bodies on real slopes in the land beyond, from gentle to steep, with their loot:
##   LOAD_PACE=0 xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --path . \
##     --script res://tests/rest_shots.gd -- --out=/tmp/rest [--ids=thornkin,rimeclaw,player,person] [--slopes=12,25,38] [--seed=1]
## One sheet per id: a column per slope, seen from the side, a little from above.

const W := 520
const H := 400

var gen: BeyondWorldGen


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := {"out": "/tmp/rest", "ids": "thornkin,rimeclaw", "slopes": "12,25,38", "seed": "1"}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		if kv.size() > 1:
			args[kv[0]] = kv[1]
	DirAccess.make_dir_recursive_absolute(args.out)
	root.size = Vector2i(W, H)
	RenderingServer.render_loop_enabled = false
	WorldTime.set_time(2, 12.0)
	var scene: Node = load(BeyondTravel.BEYOND_SCENE).instantiate()
	BeyondTravel.pending_spawn = &"verdant_gate"
	root.add_child(scene)
	current_scene = scene
	await scene.world_ready
	gen = scene.gen
	for i in 60:
		await process_frame
	var me: Node3D = get_first_node_in_group("players")
	if me:
		me.visible = false
		me.process_mode = Node.PROCESS_MODE_DISABLED
	var cam := Camera3D.new()
	cam.far = 3000.0
	cam.fov = 45
	scene.add_child(cam)
	ArtStyle.add_post(cam)
	cam.make_current()
	var spots := []
	for s in String(args.slopes).split(","):
		spots.append(_spot(float(s), int(args.seed)))
	print("REST spots ", spots)
	for id in String(args.ids).split(","):
		var sheet := Image.create(W * spots.size(), H, false, Image.FORMAT_RGB8)
		for k in spots.size():
			var at: Vector3 = spots[k]
			cam.global_position = at + Vector3(0, 6, 10)      # the land near it loads
			if me:      # what is far from the player gets cleared away
				me.global_position = at + Vector3(0, 1, 25)
			for i in 20:
				await process_frame
			var it := _put(scene, StringName(id), at)
			for i in 15:
				await physics_frame
			var n := gen_normal(at.x, at.z, 1.5)
			var across := n.cross(Vector3.UP).normalized()
			# Struck from uphill, so it is knocked out over the slope.
			var foe := Node3D.new()
			scene.add_child(foe)
			foe.global_position = at - Vector3(n.x, 0, n.z).normalized() * 2.0
			if it is Mob:
				it.take_damage(it.max_health * 5.0, foe, {})
				Combat.on_monster_death(it, foe)
			else:
				Combat.deal_damage(null, it, 9999.0, {})
			var boss: bool = it is Mob and it.is_boss
			for i in (420 if boss else 270):
				await physics_frame
			var rest: GroundRest = it.rest if it is Mob else Combat.combatant_of(it).rest
			var r := maxf(rest._reach, 1.0)
			var mid := rest.middle + Vector3(0, r * 0.25, 0)
			cam.global_position = mid + (across + Vector3(0, 0.45, 0) + Vector3(n.x, 0, n.z) * 0.6).normalized() * (r * 3.2 + 1.2)
			cam.look_at(mid)
			RenderingServer.render_loop_enabled = true
			for i in 4:
				await process_frame
			await RenderingServer.frame_post_draw
			var im := root.get_texture().get_image()
			RenderingServer.render_loop_enabled = false
			im.convert(Image.FORMAT_RGB8)
			im.resize(W, H)
			sheet.blit_rect(im, Rect2i(0, 0, W, H), Vector2i(k * W, 0))
			print("REST %s %.0f deg, tilted %.0f, slid %.1f m, still %s" % [id, rad_to_deg(gen_normal(rest.middle.x, rest.middle.z, 1.5).angle_to(Vector3.UP)),
					rad_to_deg(rest.normal.angle_to(Vector3.UP)), rest._slid, rest.still])
			for b in get_nodes_in_group("loot_bags"):
				b.queue_free()
			it.queue_free()
			foe.queue_free()
		sheet.save_jpg("%s/%s.jpg" % [args.out, id], 0.9)
	quit()


func gen_normal(x: float, z: float, d: float) -> Vector3:
	return Vector3(gen.height_at(x - d, z) - gen.height_at(x + d, z), d * 2.0, gen.height_at(x, z - d) - gen.height_at(x, z + d)).normalized()


## A piece of open land this steep, not too far from the gate.
func _spot(deg: float, a_seed: int) -> Vector3:
	var rng := RandomNumberGenerator.new()
	rng.seed = a_seed * 100 + int(deg)
	var best := Vector3.ZERO
	var off := INF
	for i in 6000:
		var x := rng.randf_range(-900, 900)
		var z := rng.randf_range(-200, 1200)
		var y := gen.height_at(x, z)
		if y < 4.0:
			continue
		var e := 0.0
		for d: float in [1.5, 4.0]:
			e += absf(rad_to_deg(gen_normal(x, z, d).angle_to(Vector3.UP)) - deg)
		if e < off:
			off = e
			best = Vector3(x, y, z)
	return best


func _put(scene: Node, id: StringName, at: Vector3) -> Node3D:
	if id in [&"player", &"person"]:
		var a: Adventurer = load("res://scenes/characters/adventurer.tscn").instantiate()
		a.sex = "female" if id == &"player" else "male"
		a.position = at + Vector3(0, 0.2, 0)
		scene.add_child(a)
		load("res://scripts/characters/wardrobe.gd").fighter(a, 2)
		return a
	var m := Mob.create(id, 1)
	m.ai_enabled = false
	m.ground_height = gen.height_at
	m.position = at + Vector3(0, 2.5 if m.flying else 0.1, 0)
	scene.add_child(m)
	m.rotation.y = 0.6
	return m
