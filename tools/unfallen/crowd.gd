extends SceneTree
## Cuts the shadow strip of the people who were running the day the wave came
## (textures/unfallen/crowd.webp): real people of the game caught mid-stride,
## a cart, a ram and two courser. Everybody runs one way. Two walk the other way.
## Dark on light, 64 m x 6 m, tiles along its length (art/shaders/unfallen_inside.gdshader).
##   LOAD_PACE=0 xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --path . --script res://tools/unfallen/crowd.gd

const Wardrobe := preload("res://scripts/characters/wardrobe.gd")
const SIZE := Vector2i(4096, 384)
const LONG := 64.0
const OUT := "res://textures/unfallen/crowd.webp"

var rng := RandomNumberGenerator.new()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	RenderingServer.render_loop_enabled = false
	rng.seed = 41
	var w := Node3D.new()
	root.add_child(w)
	var ground := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = WorldBoundaryShape3D.new()
	ground.add_child(cs)
	w.add_child(ground)
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.background_mode = Environment.BG_COLOR
	we.environment.background_color = Color.WHITE
	w.add_child(we)
	# Places along the strip, metres; way: 1 = running (+x), -1 = the two who walk toward it.
	var people: Array = []
	var x := 1.6
	while x < LONG - 1.0:
		people.append([x, 1.0])
		x += rng.randf_range(1.1, 3.4) if rng.randf() < 0.75 else rng.randf_range(6.0, 9.5)
	people.append([18.4, -1.0])
	people.append([24.0, -1.0])
	var bodies: Array = []
	for i in people.size():
		var a: Adventurer = load("res://scenes/characters/npc.tscn").instantiate()
		a.class_id = ["life", "metal", "water", "shadow"][i % 4]
		a.sex = "male" if rng.randf() < 0.5 else "female"
		w.add_child(a)
		a.position = Vector3(0, 0.05, i * 6.0)
		a.get_node("NpcBrain").process_mode = Node.PROCESS_MODE_DISABLED
		var brain := a.get_node_or_null("NpcCombatBrain")
		if brain:
			brain.process_mode = Node.PROCESS_MODE_DISABLED
		a.get_node("NameLabel").visible = false
		Wardrobe.stranger(a, rng)
		a.scale = Vector3.ONE * rng.randf_range(0.93, 1.05) * (0.68 if i % 5 == 3 else 1.0)   # children among them
		a.rotation.y = -PI * 0.5 * float(people[i][1])
		bodies.append(a)
	var beasts: Array = []
	for b: Array in [["courser", 13.4, 1.0], ["", 27.2, 1.0], ["courser", 53.0, 1.0]]:
		if b[0] == "":
			continue
		var rig: Node3D = load("res://scripts/mounts/mount_rig.gd").new()
		w.add_child(rig)
		rig.setup(MountCatalog.get_mount(b[0]).look) if rig.has_method("setup") else rig.build(MountCatalog.get_mount(b[0]).look)
		rig.rotation.y = -PI * 0.5 * float(b[2])
		rig.move_speed = 12.0
		beasts.append([rig, b[1]])
	for f in 60 + 40:
		for i in bodies.size():
			var a: Adventurer = bodies[i]
			a.move_intent = Vector3(float(people[i][1]), 0, 0)
			a.wants_sprint = people[i][1] > 0.0
			if f == 40 + (i * 13) % 50:
				a.process_mode = Node.PROCESS_MODE_DISABLED   # caught mid-stride
		await physics_frame
		await process_frame
	for i in bodies.size():
		bodies[i].process_mode = Node.PROCESS_MODE_DISABLED
		bodies[i].position = Vector3(people[i][0], 0.0 if i % 3 else 0.08, -float(i % 4) * 1.2)
	for b: Array in beasts:
		b[0].process_mode = Node.PROCESS_MODE_DISABLED
		b[0].position = Vector3(b[1], 0, -5)
	var tm := TownMesh.new()
	# A handcart left standing, a lamp post, a chair on its side, a dropped bundle.
	tm.push_at(Vector3(27.4, 0, -4), 0.0)
	tm.box(Vector3(0, 1.0, 0), Vector3(2.6, 0.12, 1.3), "wood_dark", Vector3(0, 0, 9))
	for s in 7:
		tm.box(Vector3(-1.2 + s * 0.4, 1.3 + s * 0.06, 0.6), Vector3(0.09, 0.6, 0.06), "wood_dark", Vector3(0, 0, 9))
	TownDetails.cart_wheel(tm, Vector3(0.1, 0.62, 0.75), Vector3.RIGHT)
	tm.box(Vector3(-2.0, 0.78, 0.3), Vector3(1.8, 0.08, 0.08), "wood_dark", Vector3(0, 0, 9))
	TownDetails.sacks(tm, Vector3(0.1, 1.05, 0), rng)
	tm.pop()
	TownProps.lamp_post(tm, Vector3(20.2, 0, -6), 0.0, rng)
	TownProps.lamp_post(tm, Vector3(45.6, 0, -6), 180.0, rng)
	tm.commit(w, "Left")
	var black := StandardMaterial3D.new()
	black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	black.albedo_color = Color.BLACK
	black.cull_mode = BaseMaterial3D.CULL_DISABLED
	for m in w.find_children("*", "GeometryInstance3D", true, false):
		(m as GeometryInstance3D).material_override = black
		if m is Label3D:
			m.visible = false
	var vp := SubViewport.new()
	vp.size = SIZE
	vp.msaa_3d = Viewport.MSAA_8X
	vp.world_3d = root.world_3d
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = LONG * SIZE.y / SIZE.x
	cam.position = Vector3(LONG * 0.5, cam.size * 0.5 - 0.15, 60)
	cam.far = 200.0
	vp.add_child(cam)
	cam.make_current()
	for i in 3:
		await process_frame
	RenderingServer.force_draw(false)
	RenderingServer.force_draw(false)
	var img := vp.get_texture().get_image()
	img.convert(Image.FORMAT_L8)
	img.save_webp(OUT, true, 0.8)
	img.save_png("/tmp/crowd.png")
	print("CROWD ", img.get_size(), " ", bodies.size(), " ", Time.get_ticks_msec())
	OS.kill(OS.get_process_id())
