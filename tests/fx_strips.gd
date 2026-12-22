extends SceneTree
## Filmstrips of the spell and hit effects: the same cast a moment later in
## every picture, with a fighter for scale. Needs a renderer.
##   godot --rendering-driver opengl3 --audio-driver Dummy --fixed-fps 30 --path . --resolution 800x500 \
##     --script res://tests/fx_strips.gd -- --out=/tmp/fx [--only=fire_cone,wave] [--night] [--far] [--times=.05,.15,.3,.6,1.2,2.5]

var world: Node3D
var cam: Camera3D
var hero: Adventurer
var foe: Adventurer


func _initialize() -> void:
	_run.call_deferred()


func _effects() -> Dictionary:
	var b: Node3D = hero
	var c := b.global_position
	var up := Vector3(0, 1, 0)
	var f := Vector3(1, 0, 0)
	return {
		"fire_cone": func() -> void: SkillFx.cone(b, f, 8.0, 50.0, SkillFx.FIRE, 110, 0.13),
		"fire_burst": func() -> void:
			SkillFx.ring(b, c + f * 4, 5.0, SkillFx.FIRE)
			SkillFx.burst(b, c + f * 4 + up * 0.4, SkillFx.FIRE, 2.0),
		"fire_aura": func() -> void: SkillFx.aura(b, SkillFx.FIRE, 3.0, 0.95, true),
		"wave": func() -> void: SkillFx.wave(b, f, 12.0, 9.0),
		"water_lance": func() -> void:
			SkillFx.streak(b, c + up * 1.3, c + f * 7 + up * 1.2, SkillFx.WATER, 0.22, 0.45)
			SkillFx.particles(SkillFx._parent(b), c + f * 7 + up * 1.2, SkillFx.WATER, 16, 0.5, 3.0),
		"rain": func() -> void: SkillFx.rain(b, c, 3.5, 1.6),
		"waterform": func() -> void: SkillFx.waterform(b),
		"water_disc": func() -> void: SkillFx.disc(b, c + f * 3, 1.8, SkillFx.WATER, 3.0, 0.4),
		"thorns": func() -> void: SkillFx.spikes(b, SkillFx.line_points(c + f * 0.8, f, 8.0, 16, 0.9), SkillFx.LIFE, 1.3, Color(0.34, 0.24, 0.13), 0.02),
		"petals": func() -> void: SkillFx.petals(b, SkillFx.LIFE, 50),
		"spores": func() -> void:
			SkillFx.smoke_tinted(b, c + f * 4, 4.0, Color(0.55, 0.75, 0.3))
			SkillFx.burst(b, c + f * 4 + up * 0.5, SkillFx.LIFE, 1.2),
		"world_tree": func() -> void:
			SkillFx.world_tree(b, c + f * 4, 4.0)
			SkillFx.burst(b, c + f * 4 + up, SkillFx.LIFE, 2.2),
		"void_spikes": func() -> void:
			SkillFx.ring(b, c + f * 3, 5.0, SkillFx.VOID)
			SkillFx.spikes(b, SkillFx.ring_points(c + f * 3, 5.0, 14), SkillFx.VOID, 1.6, Color(0.08, 0.05, 0.12), 0.015),
		"void_step": func() -> void:
			SkillFx.afterimage(b, SkillFx.VOID)
			SkillFx.streak(b, c + up, c + f * 6 + up, SkillFx.VOID, 0.35, 0.3)
			SkillFx.burst(b, c + f * 6 + up, SkillFx.VOID, 0.8),
		"void_smoke": func() -> void: SkillFx.smoke(b, c, 3.0, 2.5),
		"void_aura": func() -> void: SkillFx.aura(b, SkillFx.VOID, 3.0, 1.0, true),
		"sigil": func() -> void: SkillFx.sigil(foe, SkillFx.VOID, 3.0),
		"shards": func() -> void: SkillFx.shards(b, f, 8.0, 50.0, SkillFx.METAL, 16),
		"statue": func() -> void: SkillFx.statue(b, 3.0),
		"mirror": func() -> void: SkillFx.mirror(b, 3.0),
		"arrow": func() -> void: _fly("arrow", Color.WHITE),
		"orb_void": func() -> void: _fly("orb", SkillFx.VOID),
		"orb_light": func() -> void: _fly("orb", ArtStyle.PALETTE.gold),
		"lance_water": func() -> void: _fly("lance", SkillFx.WATER),
		"mob_fire": func() -> void: _spit("fire", Color(1.0, 0.45, 0.12)),
		"mob_ice": func() -> void: _spit("ice", Color(0.55, 0.85, 1.0)),
		"mob_web": func() -> void: _spit("web", Color.WHITE),
		"mob_seed": func() -> void: _spit("seed", Color(0.6, 0.9, 0.3)),
		"mob_bile": func() -> void: _spit("bile", Color(0.55, 0.75, 0.15)),
		"boss_wave_fire": func() -> void: _boss("kharzul", func(h: Node3D) -> void: h.wave(Vector3(1, 0, 0), 5.0, 8.0, 0.0, 0.0, {})),
		"boss_wave_ice": func() -> void: _boss("rimecoil", func(h: Node3D) -> void: h.wave(Vector3(1, 0, 0), 5.0, 8.0, 0.0, 0.0, {})),
		"boss_pool": func() -> void: _boss("kharzul", func(h: Node3D) -> void: h.pool(Vector3(3, 0, 1), 2.4, 2.4, 0.0, &"fire")),
		"boss_beam": func() -> void: _boss("glasswarden", func(h: Node3D) -> void:
			h.mob._attack = {"_n": 1}
			h.beam({"dur": 2.0, "arc": 70.0, "range": 8.0, "_n": 1}, 0.0, {})),
		"mob_slam": func() -> void: MobFx.shockwave(world, Vector3(2, 0, 1), 3.5, Color(0.9, 0.8, 0.6)),
		"spikes_stone": func() -> void: MobFx.spikes(world, Vector3(3, 0, 1.5), 1.5, Color(0.6, 0.55, 0.5), "stone"),
		"spikes_ice": func() -> void: MobFx.spikes(world, Vector3(3, 0, 1.5), 1.5, Color(0.5, 0.85, 1.0), "ice"),
		"spikes_root": func() -> void: MobFx.spikes(world, Vector3(3, 0, 1.5), 1.5, Color(0.5, 0.8, 0.3), "root"),
		"die_shatter": func() -> void: _die(&"shatter", {"detail": Color(0.55, 0.8, 0.95), "glow": Color(0.6, 0.9, 1.0)}),
		"die_embers": func() -> void: _die(&"embers", {}),
		"die_spirit": func() -> void: _die(&"spirit", {"glow": Color(0.5, 1.0, 0.8)}),
		"die_petals": func() -> void: _die(&"petals", {}),
		"die_splash": func() -> void: _die(&"splash", {"belly": Color(0.45, 0.7, 0.3)}),
		"die_soul": func() -> void: MobFx.soul_release(world, Vector3(2.5, 0.2, 1), Color(1.0, 0.7, 0.3), 2.0),
		"hearth": func() -> void:      # chimney smoke, a town fire
			var old := world.get_node_or_null("Hearth")
			if old:
				old.free()
			var h := Node3D.new()
			h.name = "Hearth"
			world.add_child(h)
			h.add_child(load("res://scripts/outpost/town/town_fx.gd").smoke(Vector3(1.5, 0.2, -2)))
			var tm: Object = load("res://scripts/outpost/town/town_mesh.gd").new()
			tm.flame(Vector3(4.2, 0.0, 1.0), 1.4, 1.5)
			tm.commit(h, "Fire"),
		"duel": func() -> void:
			var r := CombatFX.duel_ring(world, Vector3(2.5, 0, 0), 4.5)
			create_timer(3.0).timeout.connect(CombatFX.duel_ring_end.bind(r)),
		"swing": func() -> void: _swing(false),
		"swing_heavy": func() -> void: _swing(true),
		"hit": func() -> void: CombatFX.on_hit(foe, b, 34.0, {"crit": true}),
		"parry": func() -> void: CombatFX.glint(b, ArtStyle.PALETTE.gold),
		"slam": func() -> void: CombatFX.shockwave(b, c + f * 2, 4.0),
		"nova": func() -> void: CombatFX.nova(b, c, 4.0, Color(0.45, 0.7, 1.0)),
	}


## Slow, so the camera sees it on its way.
func _swing(heavy: bool) -> void:
	var c: Node = Combat.combatant_of(hero)
	if c.weapon == null or c.weapon.kind != "sword":
		c.equip(WeaponData.make("sword"))
	c.set_physics_process(true)
	c._start_attack(heavy)


func _fly(kind: String, col: Color) -> void:
	Projectile.fire(hero, Vector3(0.6, 1.4, 1.2), Vector3(1, 0, 0), 7.0, 1.0, {}, kind, col)


func _spit(kind: String, col: Color) -> void:
	var p := MobProjectile.new()
	p.kind = kind
	p._color = col
	p.velocity = Vector3(7, 0.7 if kind in ["seed", "bile"] else 0.0, 0)
	world.add_child(p)
	p.global_position = Vector3(0.6, 1.5, 1.2)
	p._build()


func _die(kind: StringName, colors: Dictionary) -> void:
	MobFx.death_burst(world, Vector3(2.5, 0.4, 1), kind, colors, 1.2)


## A boss's own hazards, with the boss itself out of the picture.
func _boss(id: String, act: Callable) -> void:
	if not MobCatalog.MOBS.has(id):
		for k: String in MobCatalog.MOBS:
			if MobCatalog.MOBS[k].get("boss", false) and (id in k or id in String(MobCatalog.MOBS[k].name).to_lower()):
				id = k
	print("BOSS ", id)
	var m := Mob.create(id, 10)
	world.add_child(m)
	m.global_position = Vector3(-1, 0, 0)
	m.rotation.y = -PI * 0.5
	m.visible = false
	m.set_physics_process(false)
	m.process_mode = Node.PROCESS_MODE_DISABLED
	var h: Node3D = load("res://scripts/bosses/boss_fight_hazards.gd").new()
	h.mob = m
	world.add_child(h)
	act.call(h)
	create_timer(3.4).timeout.connect(func() -> void:
		h.queue_free()
		m.queue_free())


func _run() -> void:
	var opt := {"out": "/tmp/fx", "only": "", "times": "0.05,0.15,0.3,0.6,1.2,2.5"}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		opt[kv[0]] = kv[1] if kv.size() > 1 else "1"
	DirAccess.make_dir_recursive_absolute(opt.out)
	world = Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	env.environment = ArtStyle.environment("beyond_night" if opt.has("night") else "beyond_day")
	world.add_child(env)
	var sun: Node3D = load("res://art/lighting/sun_rig.tscn").instantiate()
	world.add_child(sun)
	world.add_child(load("res://scripts/plants/plant_field.gd").new())      # trees need one to know where the viewer is
	if opt.has("night"):
		RenderingServer.global_shader_parameter_set("night_amount", 1.0)
		sun.queue_free()
		var moon := DirectionalLight3D.new()
		moon.light_color = Color(0.6, 0.72, 1.0)
		moon.light_energy = 0.3
		moon.shadow_enabled = true
		moon.rotation = Vector3(-0.8, 0.6, 0)
		world.add_child(moon)
		env.environment = env.environment.duplicate()
		env.environment.background_energy_multiplier = 0.05
		env.environment.ambient_light_energy *= 0.12
		env.environment.fog_light_energy *= 0.05
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80, 1, 80)
	shape.shape = box
	shape.position.y = -0.5
	body.add_child(shape)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(80, 80)
	ground.mesh = pm
	ground.material_override = load("res://art/materials/ground_grass.tres")
	if opt.has("snow"):      # does a pale effect still show on white?
		var white := StandardMaterial3D.new()
		white.albedo_color = Color(0.86, 0.89, 0.94)
		ground.material_override = white
	body.add_child(ground)
	world.add_child(body)
	cam = Camera3D.new()
	cam.fov = 45
	world.add_child(cam)
	ArtStyle.add_post(cam)
	hero = _fighter(opt.get("hero", "water"), Vector3(0, 0.05, 0))
	foe = _fighter("metal", Vector3(5, 0.05, 0))
	hero.rotation.y = -PI * 0.5
	foe.rotation.y = PI * 0.5
	var look := Vector3(3.0, 1.1, 0)
	var eye := look + (Vector3(-3.5, 4.0, 14.0) if opt.has("far") else Vector3(-2.0, 1.6, 8.5))
	cam.look_at_from_position(eye, look)
	for i in 40:
		await process_frame
	var fx := _effects()
	var times: Array = Array(String(opt.times).split_floats(","))
	for id: String in fx:
		if opt.only != "" and not id in String(opt.only).split(","):
			continue
		(fx[id] as Callable).call()
		var strip: Image = null
		var t := 0.0
		for i in times.size():
			while t < float(times[i]) - 0.001:
				await process_frame
				t += root.get_process_delta_time()
			await RenderingServer.frame_post_draw
			var im := root.get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			if strip == null:
				strip = Image.create(im.get_width() * 3, im.get_height() * int(ceil(times.size() / 3.0)), false, Image.FORMAT_RGB8)
			strip.blit_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), Vector2i((i % 3) * im.get_width(), (i / 3) * im.get_height()))
		strip.save_jpg("%s/%s.jpg" % [opt.out, id], 0.85)
		print("FX ", id)
		for i in 45:
			await process_frame
	OS.kill(OS.get_process_id())


func _fighter(cls: String, at: Vector3) -> Adventurer:
	var a: Adventurer = load("res://scenes/characters/adventurer.tscn").instantiate()
	a.display_name = ""
	a.class_id = cls
	a.sex = "male" if cls == "metal" else "female"
	world.add_child(a)
	a.global_position = at
	a.get_node("NpcCombatBrain").set_physics_process(false)
	return a
