extends SceneTree
## Creatures, mounts and dressed people on an empty stage, in the light and the renderer players see
## (Vulkan, AgX, the day's own sun). opengl3 shows darker, harsher colours: never judge a colour there.
##   VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a godot --rendering-driver vulkan --audio-driver Dummy --path . \
##     --resolution 640x480 --script res://tests/cast_shots.gd -- --out=/tmp/cast --who=bog_lurker,mount:pony,set:pilgrim:female,garb:shadow:male
## One picture each: three quarters, side, back, and the head from ahead and aside. About 2 s apiece.
## People by name: who:kes, who:Edda_Marsh, who:stall_gems. Clothes: folk:folk_coat:male:5f6d49.
## boss:sandmaw:2 is the boss in its second stage, boss:sandmaw:tell with a blow
## wound up, boss:sandmaw:dead2.5 that many seconds into its death.
##   --hour=12        time of day (23: night)     --env=beyond_day|outpost_day
##   --ground=RRGGBB  colour of the ground
##   --from=yaw,pitch where the first of them stands
##   --close=1.5      metres in the two close pictures
##   --aim=x,y,z,size the two close pictures look at this spot instead of the head

const Motions := preload("res://tests/cloth_motions.gd")
const BIG := 900

var opt := {"out": "/tmp/cast", "who": "", "hour": "12", "env": "beyond_day", "ground": "6f7a52"}
var world: Node3D


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		opt[kv[0]] = kv[1] if kv.size() > 1 else "1"
	DirAccess.make_dir_recursive_absolute(opt.out)
	root.disable_3d = true
	world = Node3D.new()
	world.name = "Stage"
	root.add_child(world)
	current_scene = world
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = ArtStyle.environment(opt.env)
	we.environment.ssao_enabled = false      # half the time on a processor
	world.add_child(we)
	world.add_child(load("res://art/lighting/sun_rig.tscn").instantiate())
	DayNight.attach(world)
	WorldTime.set_time(5, float(opt.hour))
	var ground := MeshInstance3D.new()
	ground.mesh = PlaneMesh.new()
	(ground.mesh as PlaneMesh).size = Vector2(400, 400)
	ground.material_override = ArtStyle.toon(Color(opt.ground))
	world.add_child(ground)
	var body := StaticBody3D.new()
	body.add_child(CollisionShape3D.new())
	(body.get_child(0) as CollisionShape3D).shape = WorldBoundaryShape3D.new()
	world.add_child(body)
	(load("res://scripts/bosses/boss_look.gd") as GDScript).set("build_now", true)
	for who: String in String(opt.who).split(",", false):
		var p := who.split(":")
		var made: Array
		match p[0]:
			"mount":
				made = await _mount(p[1])
			"set", "garb":
				made = await _person(p)
			"who":
				made = await _known(p[1].replace("_", " ") if p[1] != p[1].to_lower() else p[1])
			"folk":
				made = await _folk(p)
			"boss":
				made = await _mob(p[1], p[2] if p.size() > 2 else "")
			_:
				made = await _mob(p[0])
		await _shoot(who.replace(":", "_"), made[0], made[1], made[2], made[3])
		(made[0] as Node).queue_free()
		await process_frame
	OS.kill(OS.get_process_id())   # quit() waits for the loading thread


## [node, middle of the body, how much must fit in the picture, the head]
func _mob(id: String, moment := "") -> Array:
	var def: Dictionary = MobCatalog.get_def(StringName(id))
	var r := MobRig.new()
	world.add_child(r)
	r.setup(def)
	MobDetail.dress(r)
	r.set_process(false)
	var look := r.get_node_or_null("BossLook")
	if look and moment != "":
		look.set_process(false)
		look._awake = true
		look._sleep = 0.0
		if moment == "2" or moment == "3" or moment.begins_with("dead"):
			look.set_phase(2)
		if moment == "3" or moment.begins_with("dead"):
			look.set_phase(3)
		if moment == "tell":
			look.telegraph(&"slam", 1.0)
		if moment.begins_with("dead"):
			for i in 60:
				look._process(0.03)
			r.die()
			for i in int(float(moment.trim_prefix("dead")) / 0.03):
				r._process(0.03)
				look._process(0.03)
		else:
			for i in 33 if moment == "tell" else 90:
				look._process(0.03)
	for i in 24:
		if not moment.begins_with("dead") and moment != "tell":
			r._process(0.03)
	if def.plan == "flyer":
		r.position.y = float(def.get("hover", 1.0))
	if r.sculpt:
		r.sculpt.follow(true)
	var c: Vector2 = r.collision_size()
	var box := _box(r)
	var head := box.get_center() + Vector3(0, box.size.y * 0.3, -box.size.z * 0.4)
	if r.mouth:
		head = r.mouth.global_position
	if def.plan == "serpent" and box.size.z > c.y * 3.0:      # the front half; the tail may leave the picture
		return [r, Vector3(0, head.y * 0.55, box.position.z * 0.52), 0.42 * box.size.z, head]
	return [r, Vector3(0, r.position.y + c.y * 0.5, 0) if box.size.y > c.y * 2.5 else Vector3(0, box.get_center().y, box.get_center().z), 0.74 * maxf(box.size.y, minf(box.size.z, c.y * 2.6)), head]


func _mount(id: String) -> Array:
	var rig: Node3D = load("res://scripts/mounts/mount_rig.gd").new()
	world.add_child(rig)
	rig.setup(load("res://scripts/mounts/mount_catalog.gd").get_mount(id).look)
	rig.set_process(false)
	for i in 60:
		rig._process(0.033)
	for i in 3:
		await process_frame
	var box := _box(rig)
	return [rig, box.get_center(), box.size.y * 0.92, Vector3(0, box.end.y - box.size.y * 0.22, box.position.z + box.size.z * 0.14)]


func _person(p: PackedStringArray) -> Array:
	var b := CharacterBody3D.new()
	var look := CharacterLook.new()
	look.name = "Look"
	if p[0] == "garb":
		look.class_id = p[1]
		look.sex = p[2]
	else:
		look.class_id = "metal"
		look.sex = p[2]
	b.add_child(look)
	var feet := CollisionShape3D.new()
	feet.shape = CapsuleShape3D.new()
	feet.position.y = 1.0
	b.add_child(feet)
	world.add_child(b)
	await process_frame
	if p[0] == "set":
		for s in look.GARB_SLOTS:
			Equipment.of(b).equip("%s_%s" % [p[1], s])
	for k in 24:
		await physics_frame
		b.velocity = Vector3(0, -1, 0)
		b.move_and_slide()
		b.velocity = Vector3.ZERO
	var tall := 1.98 if p[2] == "male" else 1.72
	return [b, Vector3(0, tall * 0.5, 0), tall * 1.12, Vector3(0, tall * 0.88, 0)]


## Somebody with a name as the game dresses them: who:kes, who:juno, who:Edda_Marsh, or a shop, who:stall_gems.
func _known(key: String) -> Array:
	var wardrobe: GDScript = load("res://scripts/characters/wardrobe.gd")
	var suitors: GDScript = load("res://scripts/romance/suitors.gd")
	var a: Adventurer
	var dress := func(b: Node) -> void: wardrobe.regular(b, key)
	if key in suitors.KEYS:
		a = suitors.body(key)
		dress = func(b: Node) -> void: suitors.dress(b, key)
	else:
		a = load("res://scenes/characters/adventurer.tscn").instantiate()
		var i: Dictionary = PeopleRoster.info(key)
		for w: Dictionary in load("res://scripts/alchemy/explorers.gd").PEOPLE:
			if w.name == key:
				i = w
				dress = func(b: Node) -> void: wardrobe.regular(b, key, String(w.get("wear", "")))
		for s: Dictionary in ShopCatalog.SHOPS:
			if s.id == key:
				var classes: Array = load("res://scripts/ui/menus/outpost_merchants.gd").CLASSES
				i = {"name": s.keeper, "sex": ShopCatalog.keeper_sex(s.keeper), "cls": s.get("class", classes[absi(String(s.id).hash()) % classes.size()])}
				if s.has("features"):
					i.features = s.features
				dress = func(b: Node) -> void: (wardrobe.dress(b, s.wear) if s.has("wear") else wardrobe.keeper(b, key))
		if i.has("traits"):
			a.set_meta("people_key", key)
		a.display_name = i.name
		a.class_id = i.cls
		a.sex = i.sex
		if i.has("age") and not i.has("traits"):
			a.set_meta("age", float(i.age))
		if i.has("features"):
			a.set_meta("features", i.features)
	world.add_child(a)
	dress.call(a)
	for k in 40:
		await physics_frame
	a.global_position = Vector3.ZERO
	a.rotation = Vector3.ZERO
	var tall := (1.98 if a.sex == "male" else 1.72) * a.look.scale.y
	return [a, Vector3(0, tall * 0.5, 0), tall * 1.12, Vector3(0, tall * 0.88, 0)]


## Everyday clothes on nobody in particular: folk:folk_coat:male[:hex of the dye]
func _folk(p: PackedStringArray) -> Array:
	var made := await _person(PackedStringArray(["garb", "life", p[2]]))
	var look: CharacterLook = (made[0] as Node).get_node("Look")
	look.set_cloak_visible(false)
	look.set_garb(p[1], Color(p[3] if p.size() > 3 else "5f6d49"))
	for k in 12:
		await physics_frame
	return made


func _box(n: Node3D) -> AABB:
	var out := AABB()
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		if m.is_visible_in_tree() and m.mesh:
			var b := m.global_transform * (m.mesh.get_aabb() if m.skeleton.is_empty() else m.custom_aabb if m.custom_aabb.has_volume() else m.mesh.get_aabb())
			out = b if not out.has_volume() else out.merge(b)
	return out


func _shoot(name: String, _node: Node, mid: Vector3, tall: float, head: Vector3) -> void:
	# [yaw of the camera from straight ahead, pitch, aim, metres in the picture, pixels, where]
	var h := maxf(tall * 0.5, 0.3)
	if opt.has("aim"):
		var q := String(opt.aim).split_floats(",")
		head = Vector3(q[0], q[1], q[2])
		h = q[3]
	h = float(opt.get("close", h))
	var side := String(opt.get("from", "0.12,0.02")).split_floats(",")
	var views := [[0.62, 0.16, mid, tall * 1.18, BIG, Vector2i(0, 0)], [PI * 0.5, 0.06, mid, tall * 1.25, BIG / 2, Vector2i(BIG, 0)],
		[PI + 0.55, 0.25, mid, tall * 1.25, BIG / 2, Vector2i(BIG + BIG / 2, 0)], [side[0], side[1], head, h, BIG / 2, Vector2i(BIG, BIG / 2)],
		[1.1, 0.05, head, h, BIG / 2, Vector2i(BIG + BIG / 2, BIG / 2)]]
	var sheet := Image.create(BIG * 2, BIG, false, Image.FORMAT_RGB8)
	var ports := []
	for v: Array in views:
		var sv := SubViewport.new()
		sv.size = Vector2i(v[4], v[4])
		sv.world_3d = root.world_3d
		sv.msaa_3d = Viewport.MSAA_4X
		sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(sv)
		var cam := Camera3D.new()
		cam.fov = 26
		cam.far = 900
		sv.add_child(cam)
		var d := float(v[3]) * 0.5 / tan(deg_to_rad(13.0))
		cam.look_at_from_position(v[2] + Vector3(sin(v[0]) * cos(v[1]), sin(v[1]), -cos(v[0]) * cos(v[1])) * d, v[2])
		cam.current = true
		ports.append(sv)
	for i in 5:
		await process_frame
	await RenderingServer.frame_post_draw
	for i in views.size():
		var im: Image = ports[i].get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		sheet.blit_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), views[i][5])
		ports[i].queue_free()
	sheet.save_jpg("%s/%s.jpg" % [opt.out, name], 0.9)
	print("SHOT ", name, " ", Time.get_ticks_msec())
