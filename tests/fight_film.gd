extends SceneTree
## Pictures of fighting, quick to make: nothing is drawn except the frames kept.
## Needs a renderer:
##   godot --rendering-driver opengl3 --audio-driver Dummy --path . --fixed-fps 60 --resolution 640x640 --script res://tests/fight_film.gd -- --mode=grips
##
## --mode=grips    close-ups of the hands on each weapon (--items=a,b, --poses=guard,rest,block,<any pose>; default: one of each kind)
## --mode=moves    every blow of a weapon as a strip, whole body (--items=, --moves=light|heavy, --step=3, --view=side|front|game)
## --mode=film     a scripted fight as numbered JPEGs, for ffmpeg (--items=yours+foes, --every=2)
## --sex=female, --class=metal, --out=<name>
## Saves in user://shots/.

const ADV := "res://scenes/characters/adventurer.tscn"
const ONE_OF_EACH := ["arming_sword", "rondel_dagger", "highland_claymore", "bearded_axe", "iron_maul", "war_hammer", "flanged_mace",
	"boar_spear", "wardens_halberd", "tidecaller_staff", "glimmer_wand", "yew_longbow", "arbalest", "arming_sword+heater_shield", ""]

var world: Node3D
var cam: Camera3D
var sex := "male"
var cls := "metal"
var out_name := ""
var opt := {}


func _initialize() -> void:
	await process_frame
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and a.contains("="):
			opt[a.get_slice("=", 0).substr(2)] = a.substr(a.find("=") + 1)
	sex = opt.get("sex", sex)
	cls = opt.get("class", cls)
	out_name = opt.get("out", out_name)
	RenderingServer.render_loop_enabled = false
	_build_world()
	DirAccess.make_dir_recursive_absolute("user://shots")
	var items: Array = Array(str(opt.items).split(",")) if opt.has("items") else ONE_OF_EACH
	match str(opt.get("mode", "grips")):
		"grips":
			await _grips(items)
		"moves":
			await _moves(items)
		"film":
			await _film(items)
	OS.kill(OS.get_process_id())


func _build_world() -> void:
	world = Node3D.new()
	root.add_child(world)
	current_scene = world
	var env := WorldEnvironment.new()
	env.name = "WorldEnvironment"
	env.environment = ArtStyle.environment(str(opt.get("env", "outpost_day")))
	world.add_child(env)
	world.add_child(load("res://art/lighting/sun_rig.tscn").instantiate())
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(200, 1, 200)
	shape.shape = box
	shape.position.y = -0.5
	floor_body.add_child(shape)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(200, 200)
	ground.mesh = pm
	ground.material_override = load("res://art/materials/ground_grass.tres")
	floor_body.add_child(ground)
	world.add_child(floor_body)
	cam = Camera3D.new()
	cam.fov = 40
	world.add_child(cam)
	cam.current = true
	ArtStyle.add_post(cam)


func person(items: String, at := Vector3.ZERO, who := "metal", s := "male") -> Adventurer:
	var a: Adventurer = load(ADV).instantiate()
	a.display_name = ""
	a.class_id = who
	a.sex = s
	world.add_child(a)
	a.global_position = at
	a.in_safe_zone = false
	a.get_node("NameLabel").visible = false
	var brain := a.get_node_or_null("NpcCombatBrain")
	if brain:
		brain.set_physics_process(false)
		brain.set_process(false)
	var eq := Equipment.of(a)
	for id in items.split("+"):
		if id != "":
			eq.equip(id)
	eq.set_drawn(true)
	return a


## One picture now, `view` from `at`.
func snap(from: Vector3, at: Vector3, fov := 40.0) -> Image:
	cam.fov = fov
	cam.look_at_from_position(from, at)
	cam.force_update_transform()
	RenderingServer.force_draw(false)
	RenderingServer.force_draw(false)
	var im := root.get_texture().get_image()
	im.convert(Image.FORMAT_RGB8)
	return im


func frames(n: int) -> void:
	for i in n:
		await process_frame
		RenderingServer.frame_pre_draw.emit()      # trails read the blade here


func sheet(images: Array, name: String, cols: int, size: Vector2i) -> void:
	var rows := int(ceil(images.size() / float(cols)))
	var s := Image.create(size.x * cols, size.y * rows, false, Image.FORMAT_RGB8)
	for i in images.size():
		var im: Image = images[i]
		im.resize(size.x, size.y, Image.INTERPOLATE_BILINEAR)
		s.blit_rect(im, Rect2i(Vector2i.ZERO, size), Vector2i((i % cols) * size.x, (i / cols) * size.y))
	var path := "user://shots/%s.png" % (out_name if out_name != "" else name)
	s.save_png(path)
	print("saved ", ProjectSettings.globalize_path(path))


func _grips(items: Array) -> void:
	var images := []
	for it: String in items:
		var a := person(it, Vector3.ZERO, cls, sex)
		var c := Combat.combatant_of(a)
		await frames(20)
		var poses: Array = Array(str(opt.poses).split(",")) if opt.has("poses") else ["guard"]
		for p: String in poses:
			c.set_physics_process(false)
			c.state = Combatant.State.IDLE if p == "guard" else Combatant.State.ATTACK
			c._last_action_msec = Combat.now_msec() + (100000 if p != "rest" else -100000)
			if p == "rest":            # strolling, out of a fight
				c.state = Combatant.State.IDLE
				await frames(60)
			elif p == "block":
				c.state = Combatant.State.BLOCK
			elif p == "draw_bow":
				c.state = Combatant.State.DRAW
				c.draw_amount = 1.0
				c._set_pose(CombatMoves.pose(p, CombatMoves.STANCE), 14.0)
			elif p != "guard":
				c._set_pose(CombatMoves.pose(p, CombatMoves.STANCE), 30.0)
			await frames(50)
			var b := a.global_basis
			var r: Vector3 = a.look.get_slot("hand_r").global_position
			var l: Vector3 = a.look.get_slot("hand_l").global_position
			images.append(snap(Vector3(1.5, 1.5, -2.4), Vector3(0, 1.0, 0)))
			images.append(snap(r + b * Vector3(0.35, 0.15, -0.5), r, 32.0))
			images.append(snap(r + b * Vector3(-0.45, 0.2, -0.35), r, 32.0))
			images.append(snap(l + b * Vector3(-0.4, 0.2, -0.45), l, 32.0))
		a.queue_free()
		await frames(2)
	sheet(images, "grips", 8, Vector2i(300, 300))


func _moves(items: Array) -> void:
	var step := int(opt.get("step", "3"))
	var view := str(opt.get("view", "game"))
	for it: String in items:
		var a := person(it, Vector3.ZERO, cls, sex)
		var c := Combat.combatant_of(a)
		var foe := Node3D.new()
		world.add_child(foe)
		foe.position = Vector3(0, 0, -7)
		c.lock_target = foe
		await frames(30)
		var images := []
		var n := int(opt.get("cells", "24"))
		var heavy: bool = opt.get("moves", "light") == "heavy"
		for i in n:
			if heavy:
				if i == 0:
					c.want_heavy = true
			elif c.state != Combatant.State.ATTACK or c._phase >= 2:
				c.want_light = true
			await frames(step)
			var p := a.global_position
			var from := {"side": Vector3(3.6, 1.3, -0.4), "front": Vector3(1.4, 1.5, -3.4), "game": Vector3(0.9, 1.9, 3.0)}[view] as Vector3
			images.append(snap(p + from, p + Vector3(0, 1.05, -0.4 if view != "game" else -0.9), 45.0))
		sheet(images, "moves_%s_%s_%s" % [it.replace("+", "_"), "heavy" if heavy else "light", view], 8, Vector2i(260, 260))
		a.queue_free()
		foe.queue_free()
		await frames(3)


func _film(_items: Array) -> void:
	pass
