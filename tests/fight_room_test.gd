extends SceneTree
## Everything the screen shows in a fight at once (your bars, the foe's or the boss's, ability slots, experience, compass,
## minimap, quest panel, clock, a notice, the keys to press): nothing covers anything else or the locked foe, at interface sizes
## 0.8, 1.0 and 1.5 on three screens; text and the bars' height are the same at all of them.
##   godot --headless --fixed-fps 60 --path . --script res://tests/fight_room_test.gd
##   ... -- --scale=1.5 [--boss] --shots=DIR      (one picture; wants Vulkan)

const BossBar := preload("res://scripts/bosses/boss_fight_bar.gd")

var fails := 0
var opts := {}
var world: Node3D


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		opts[a.trim_prefix("--").get_slice("=", 0)] = a.get_slice("=", 1) if "=" in a else "1"
	_run.call_deferred()


func _run() -> void:
	Controls.apply()
	SaveGame.new_game("metal", "male")
	world = Node3D.new()
	root.add_child(world)
	current_scene = world
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	ground.add_child(shape)
	world.add_child(ground)
	if opts.has("shots"):
		var env := WorldEnvironment.new()
		env.environment = ArtStyle.environment("outpost_day")
		world.add_child(env)
		world.add_child(load("res://art/lighting/sun_rig.tscn").instantiate())
		var mi := MeshInstance3D.new()
		mi.mesh = PlaneMesh.new()
		mi.mesh.size = Vector2(300, 300)
		world.add_child(mi)
		RenderingServer.render_loop_enabled = false
		root.disable_3d = true      # until the picture
	var clock := ClockHud.new()
	var holder := Node.new()
	world.add_child(holder)
	holder.add_child(clock)
	for boss: bool in ([opts.has("boss")] if opts.has("scale") else [false, true]):
		var p: CharacterBody3D = load("res://scenes/characters/player.tscn").instantiate()
		world.add_child(p)
		PlayerData.ability_slots = [&"shadow_veilstep", &"", &"", &""]
		var hud := EssentialsHud.new()
		hud.player = p
		hud.controller = p.get_node("PlayerController")
		world.add_child(hud)
		var part := QuestCorner.of(world).part(Color.GOLD, true)
		part.put("What the Wall Remembers", "Hold the Beacon against what the light has woken (2 of 5)")
		for i in 40:
			await physics_frame
		var life := Combat.health_of(p)
		life.max_health = 90000.0
		life.health = 60000.0
		var cb := Combat.combatant_of(p)
		cb.equip(WeaponData.make("staff"))
		var fwd: Vector3 = (-(p.get_node("CameraPivot") as Node3D).global_basis.z * Vector3(1, 0, 1)).normalized()
		var m := Mob.create(&"old_gnasher" if boss else &"shardling", 2)
		m.position = p.global_position + fwd * (6.0 if boss else 3.0) + Vector3(0, 0.3, 0)
		m.home = m.position
		m.ground_height = func(_x: float, _z: float) -> float: return 0.0
		world.add_child(m)
		m.max_health = 40000.0
		m.health = 26000.0
		m.target = p
		m._show_plate()
		for i in 30:
			await physics_frame
		cb.lock_target = m
		for scale: float in ([float(opts.scale)] if opts.has("scale") else [0.8, 1.0, 1.5]):
			for px: Vector2i in ([root.size] if opts.has("scale") else [Vector2i(1152, 648), Vector2i(1920, 1080), Vector2i(3840, 2160)]):
				root.size = px
				root.content_scale_factor = scale
				await _case(p, boss, scale, px)
		# The foe gone: what stood aside in the fight comes back, and lies on nothing either.
		m.free()
		cb.lock_target = null
		cb._last_action_msec = -100000
		for scale: float in ([] if boss else [float(opts.scale)] if opts.has("scale") else [0.8, 1.0, 1.5]):
			for px: Vector2i in ([root.size] if opts.has("scale") else [Vector2i(1152, 648), Vector2i(1920, 1080), Vector2i(3840, 2160)]):
				root.size = px
				root.content_scale_factor = scale
				for i in 60:
					await process_frame
				await _case(p, false, scale, px, "nobody")
		hud.free()
		p.free()
		for i in 5:
			await process_frame
	print("failures: %d" % fails)
	OS.kill(OS.get_process_id())


func _case(p: Node3D, boss: bool, scale: float, px: Vector2i, who := "") -> void:
	var hud: Node = root.find_children("*", "CombatHud", true, false).pop_back()
	var marks: Node = root.find_children("*", "FightMarks", true, false).pop_back()
	var skills: Node = root.find_children("*", "SkillBar", true, false).pop_back()
	var map: Control = root.find_children("*", "Minimap", true, false).pop_back()
	Notices.tell("You found a satchel. There are two more along the trail.")
	var bad := {}
	var frames := 0
	var seen := {}
	for i in 100:
		await process_frame
		if i < 40:
			continue
		var all := {}
		for e: Array in [["health", hud._hp], ["stamina", hud._st], ["mana", hud._mp], ["weapon", hud._weapon_label], ["foe's name", hud._target_name], ["foe's bar", hud._target_bar],
				["foe's stance", hud._target_stance], ["foe's resistances", hud._target_known], ["foe's state", hud._target_tag], ["minimap", map], ["quests", QuestCorner.of(world)._panel]]:
			var c: Control = e[1]
			if c and c.is_visible_in_tree() and c.modulate.a > 0.05 and not (c is Label and (c as Label).text == ""):
				all[e[0]] = _ink(c)
		if boss and BossBar.on_top():
			all["boss"] = Rect2(BossBar.rect().position + Vector2(0, 54), BossBar.rect().size - Vector2(0, 54))
		var clock: Control = root.find_children("*", "ClockHud", true, false).pop_back()._plate
		if clock.is_visible_in_tree():
			all["clock"] = clock.get_global_rect()
		if skills:
			var d: Control = skills._draw
			all["ability slots"] = Rect2(d.global_position + Vector2(20, 22), Vector2(d.size.x - 40, 58))
			all["quick slot"] = Rect2(skills.quick.global_position - Vector2(0, 18), Vector2(58, 76))
			all["experience"] = skills._xp.get_global_rect()
		var k := 0
		for r: Rect2 in Notices.taken():
			all["notice %d" % k] = r
			k += 1
		var strip: Control = root.find_children("*", "EssentialsHud", true, false).pop_back()._strip
		all["compass"] = Rect2(strip.global_position, Vector2(strip.size.x, 40))
		var foe := marks.laid.filter(func(l: Array) -> bool: return l[0] == "locked") as Array
		if not foe.is_empty():
			all["THE FOE"] = foe[0][2]
		var picture := root.get_visible_rect()
		frames += 1
		var names := all.keys()
		for a in names.size():
			seen[names[a]] = all[names[a]]
			if names[a] != "THE FOE" and not picture.grow(1.0).encloses(all[names[a]]):
				bad[names[a] + " off the picture"] = int(bad.get(names[a] + " off the picture", 0)) + 1
			for b in range(a + 1, names.size()):
				if boss and names[b] == "THE FOE" and not names[a] in ["health", "stamina", "mana", "weapon", "ability slots", "experience"]:
					continue      # as tall as the picture: what is written at the top lies over its back
				if (all[names[a]] as Rect2).grow(-2.0).intersects((all[names[b]] as Rect2).grow(-2.0)):
					var what := "%s on %s" % [names[a], names[b]]
					bad[what] = int(bad.get(what, 0)) + 1
	fails += int(not bad.is_empty())
	print("%s  %s, size %.1f, %d x %d (%d wide): health %d x %d, foe's %d, %d things  %s" % ["FAIL" if not bad.is_empty() else "PASS", who if who else "boss" if boss else "foe", scale, px.x, px.y, root.get_visible_rect().size.x,
			hud._hp.size.x, hud._hp.size.y, hud._target_bar.size.x, seen.size(), bad])
	if opts.has("tell"):
		print(seen)
	if opts.has("shots"):
		root.disable_3d = false
		RenderingServer.force_draw(false)
		RenderingServer.force_draw(false)
		DirAccess.make_dir_recursive_absolute(opts.shots)
		root.get_texture().get_image().save_jpg("%s/%s_%.1f.jpg" % [opts.shots, who if who else "boss" if boss else "foe", scale], 0.92)


## What of a label is written, not its whole box.
func _ink(c: Control) -> Rect2:
	var r := c.get_global_rect()
	if c is Label:
		var w := (c as Label).get_minimum_size().x
		if (c as Label).horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER:
			r.position.x += (r.size.x - w) * 0.5
		r.size.x = w
	return r
