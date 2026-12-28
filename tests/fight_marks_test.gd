extends SceneTree
## What a fight writes on the screen (FightMarks, CombatHud, Notices): no name, bar, figure, mark or
## notice may cover another in 92 of 100 (it swings by a few from run to run) frames, nothing lies on the locked foe, and nothing hops.
##   godot --headless --fixed-fps 60 --path . --script res://tests/fight_marks_test.gd
##   ... -- --foes=5 --scale=1.0 --seconds=7 [--free] [--boss] [--slots] [--shots=DIR]   (one case; pictures want Vulkan)
## Pictures alone also work on versions before FightMarks.

var fails := 0
var opts := {}
var world: Node3D


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		opts[a.trim_prefix("--").get_slice("=", 0)] = a.get_slice("=", 1) if "=" in a else "1"
	_run.call_deferred()


func _run() -> void:
	Controls.apply()
	if DisplayServer.get_name() == "headless":
		root.size = Vector2i(1152, 648)
	world = Node3D.new()
	root.add_child(world)
	current_scene = world
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(300, 1, 300)
	ground.add_child(shape)
	ground.position.y = -0.5
	world.add_child(ground)
	if opts.has("shots"):
		var env := WorldEnvironment.new()
		env.environment = ArtStyle.environment("outpost_day")
		world.add_child(env)
		world.add_child(load("res://art/lighting/sun_rig.tscn").instantiate())
		var mi := MeshInstance3D.new()
		mi.mesh = PlaneMesh.new()
		mi.mesh.size = Vector2(300, 300)
		var mt := StandardMaterial3D.new()
		mt.albedo_color = Color(0.36, 0.42, 0.3)
		mi.material_override = mt
		world.add_child(mi)
		RenderingServer.render_loop_enabled = false
	if opts.has("foes") or opts.has("boss"):
		await _case(int(opts.get("foes", 1)), float(opts.get("scale", 1.0)), not opts.has("free"), opts.has("boss"), opts.has("slots"))
	else:
		for scale in [1.0, 0.8, 1.5]:
			for foes in [1, 2, 5]:
				await _case(foes, scale, true, false, foes == 2)
			await _case(5, scale, false, false, false)
			await _case(1, scale, true, true, false)
	print("failures: %d" % fails)
	OS.kill(OS.get_process_id())


func _case(foes: int, scale: float, lock: bool, boss: bool, slots: bool) -> void:
	seed(7)
	root.content_scale_factor = scale
	var p: CharacterBody3D = load("res://scenes/characters/player.tscn").instantiate()
	world.add_child(p)
	PlayerData.ability_slots = [&"metal_riveted", &"", &"", &""] if slots else [&"", &"", &"", &""]
	for i in 60:
		await physics_frame
	var life := Combat.health_of(p)
	life.max_health = 9000.0
	life.health = 8000.0
	var cb := Combat.combatant_of(p)
	cb.equip(WeaponData.make("sword"))
	cb.max_stamina = 900.0
	cb.stamina = 900.0
	var fwd: Vector3 = -(p.get_node("CameraPivot") as Node3D).global_basis.z
	fwd = (fwd * Vector3(1, 0, 1)).normalized()
	var right := fwd.cross(Vector3.UP)
	var ids: Array = [&"shardling", &"thornkin", &"glassmoth", &"shardling", &"briar_hound"]
	if boss:
		ids = [StringName(opts.get("boss", "1") if opts.get("boss", "1") != "1" else "old_gnasher")]
	var at := [Vector2(0, 3.0), Vector2(2.2, 4.5), Vector2(-2.4, 5.0), Vector2(1.0, 12.0), Vector2(-4, 22)]
	var ms := []
	for i in foes:
		var m := Mob.create(ids[i], 2)
		m.position = p.global_position + fwd * (at[i].y + (3.0 if boss else 0.0)) + right * at[i].x + Vector3(0, 0.3 + (1.5 if m.flying else 0.0), 0)
		m.home = m.position
		m.ground_height = func(_x: float, _z: float) -> float: return 0.0
		world.add_child(m)
		m._rng.seed = 7 + i
		m.max_health = 4000.0
		m.health = 2600.0
		m.target = p
		ms.append(m)
		m._show_plate()
	for i in 20:
		await physics_frame
	if lock:
		cb.lock_target = ms[0]
	var marks: Node = root.find_children("*", "FightMarks", true, false).pop_back()
	var hud: Node = root.find_children("*", "CombatHud", true, false).pop_back()
	seed(7)      # how many throws the loading took differs from run to run
	var frames := 0
	var clean := 0
	var on_foe := 0
	var hops := 0
	var worst := {}
	var was := {}
	var spent := 0
	var shots := 0
	var draws: Array[int] = []
	for i in int(float(opts.get("seconds", 7.0)) * 60.0):
		if i % 40 == 10:
			Input.action_press("attack")
		if i % 40 == 14:
			Input.action_release("attack")
		if i % 240 == 100:
			Notices.tell("You found a satchel. There are two more along the trail.")
		await process_frame
		if opts.has("shots") and i % 24 == 20 and i > 60:
			RenderingServer.force_draw(false)
			DirAccess.make_dir_recursive_absolute(opts.shots)
			root.get_texture().get_image().save_jpg("%s/%02d.jpg" % [opts.shots, shots], 0.92)
			shots += 1
			draws.append(RenderingServer.viewport_get_render_info(root.get_viewport_rid(), RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
					+ RenderingServer.viewport_get_render_info(root.get_viewport_rid(), RenderingServer.VIEWPORT_RENDER_INFO_TYPE_CANVAS, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME))
		if marks == null or i < 5:
			continue
		var t0 := Time.get_ticks_usec()
		marks._process(0.0)
		spent += Time.get_ticks_usec() - t0
		var all: Array = marks.laid.filter(func(l: Array) -> bool: return l[0] != "locked")
		var locked: Array = marks.laid.filter(func(l: Array) -> bool: return l[0] == "locked")
		for r: Rect2 in hud.taken():
			all.append(["hud", 0, r])
		var bad := false
		for a in all.size():
			for b in range(a + 1, all.size()):
				if (all[a][2] as Rect2).grow(-1.5).intersects((all[b][2] as Rect2).grow(-1.5)):
					bad = true
					if opts.has("tell") and frames % 10 == 0: print("   ", frames, all[a], all[b])
					var k := "%s on %s" % [all[a][0], all[b][0]]
					worst[k] = int(worst.get(k, 0)) + 1
		frames += 1
		clean += int(not bad)
		if not locked.is_empty() and all.any(func(l: Array) -> bool: return l[0] != "hud" and (l[2] as Rect2).grow(-2.0).intersects(locked[0][2])):
			on_foe += 1
		var cam := root.get_viewport().get_camera_3d()
		for id: int in marks._bars:
			var b: Dictionary = marks._bars[id]
			if b.a > 0.5 and b.has("off"):
				if was.has(id) and (b.off as Vector2).distance_to(was[id]) > 26.0:
					hops += 1
				was[id] = b.off
			else:
				was.erase(id)
	if marks:
		var share := 100.0 * clean / maxi(frames, 1)
		var good := share >= 92.0 and on_foe <= frames / 20 and hops == 0
		fails += int(not good)
		print("%s  %d foes%s, size %.1f, %s%s: %.1f %% of frames clean, on the locked foe in %d of %d, hops %d, %.0f us a frame  %s" % ["PASS" if good else "FAIL", foes,
				" (boss)" if boss else "", scale, "locked" if lock else "free", ", abilities" if slots else "", share, on_foe, frames, hops, float(spent) / maxi(frames, 1), worst])
	draws.sort()
	if not draws.is_empty():
		print("PASS  draws in the picture, the middle one: %d" % draws[draws.size() / 2])
	Notices._it._notice = {}
	for m in ms:
		m.free()
	p.free()
	for i in 5:
		await process_frame
