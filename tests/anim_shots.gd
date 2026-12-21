extends SceneTree
## Renders the character animations as frame strips (one PNG per motion,
## frames left to right) into user://shots/anim_*.png, for tuning by eye.
## Needs a renderer (not --headless). Run at a fixed frame rate so the
## timing is exact:
##   godot --audio-driver Dummy --path . --fixed-fps 60 --resolution 480x640 --script res://tests/anim_shots.gd
##   optional: -- --only=walk,run,sword   (scenario names, see SCENARIOS)
##             --cells=10                  (frames per strip)

const ADV := "res://scenes/characters/adventurer.tscn"

## name: [class, item id ("" = fists), kind of motion]
const SCENARIOS := {
	"idle": ["metal", "", "idle"],
	"walk": ["life", "", "walk"],
	"run": ["dragon", "", "run"],
	"strafe": ["water", "arming_sword", "strafe"],
	"backpedal": ["shadow", "arming_sword", "backpedal"],
	"turn": ["metal", "", "turn"],
	"jump": ["water", "", "jump"],
	"roll": ["shadow", "arming_sword", "roll"],
	"backstep": ["metal", "arming_sword", "backstep"],
	"flinch": ["life", "arming_sword", "flinch"],
	"death_front": ["dragon", "arming_sword", "death_front"],
	"death_back": ["metal", "arming_sword", "death_back"],
	"sword": ["metal", "arming_sword", "combo"],
	"sword_heavy": ["metal", "arming_sword", "heavy"],
	"dagger": ["shadow", "rondel_dagger", "combo"],
	"greatsword": ["dragon", "highland_claymore", "combo"],
	"greatsword_heavy": ["dragon", "highland_claymore", "heavy"],
	"axe": ["life", "bearded_axe", "combo"],
	"greataxe": ["metal", "headsmans_greataxe", "combo"],
	"hammer": ["dragon", "war_hammer", "combo"],
	"maul": ["metal", "iron_maul", "combo"],
	"maul_heavy": ["metal", "iron_maul", "heavy"],
	"mace": ["water", "flanged_mace", "combo"],
	"spear": ["water", "boar_spear", "combo"],
	"spear_heavy": ["water", "boar_spear", "heavy"],
	"halberd": ["metal", "wardens_halberd", "combo"],
	"staff": ["water", "tidecaller_staff", "cast"],
	"staff_heavy": ["water", "tidecaller_staff", "heavy_cast"],
	"wand": ["shadow", "glimmer_wand", "cast"],
	"bow": ["life", "yew_longbow", "bow"],
	"crossbow": ["shadow", "arbalest", "crossbow"],
	"fists": ["dragon", "", "combo"],
	"shield": ["metal", "arming_sword+heater_shield", "block"],
	"guards": ["metal", "", "guards"],
	"wake": ["life", "", "wake"],
	"wakem": ["metal", "", "wake"],
}

var world: Node3D
var cam: Camera3D
var cells := 10


func _initialize() -> void:
	await process_frame
	var only: PackedStringArray = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.substr(7).split(",")
		elif a.begins_with("--cells="):
			cells = int(a.substr(8))
	_build_world()
	DirAccess.make_dir_recursive_absolute("user://shots")
	for name in SCENARIOS:
		if only.size() > 0 and not only.has(name):
			continue
		await _scenario(name, SCENARIOS[name])
	quit()


func _build_world() -> void:
	world = Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	env.environment = ArtStyle.environment("outpost_day")
	world.add_child(env)
	world.add_child(load("res://art/lighting/sun_rig.tscn").instantiate())
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(400, 1, 400)
	shape.shape = box
	shape.position.y = -0.5
	floor_body.add_child(shape)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(400, 400)
	ground.mesh = pm
	ground.material_override = load("res://art/materials/ground_grass.tres")
	floor_body.add_child(ground)
	# Lines every metre so foot sliding shows.
	for i in range(-60, 61, 1):
		var line := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(400, 0.004, 0.03)
		line.mesh = bm
		line.position = Vector3(0, 0.002, i)
		line.material_override = load("res://art/materials/dirt_path.tres")
		floor_body.add_child(line)
	world.add_child(floor_body)
	cam = Camera3D.new()
	cam.fov = 40
	world.add_child(cam)
	ArtStyle.add_post(cam)


func _spawn(cls: String, item: String, pos: Vector3, sex := "male") -> Adventurer:
	var a: Adventurer = load(ADV).instantiate()
	a.display_name = ""
	a.class_id = cls
	a.sex = sex
	world.add_child(a)
	a.global_position = pos
	a.get_node("NameLabel").visible = false
	var brain := a.get_node_or_null("NpcCombatBrain")
	if brain:
		brain.set_physics_process(false)
		brain.set_process(false)
	var eq := Equipment.of(a)
	for id in item.split("+"):
		if id != "":
			eq.equip(id)
	eq.set_drawn(true)
	return a


func _scenario(name: String, spec: Array) -> void:
	var kind: String = spec[2]
	var a := _spawn(spec[0], spec[1], Vector3.ZERO, "female" if name.length() % 2 == 0 else "male")
	var c := Combat.combatant_of(a)
	var foe: Adventurer = null
	await _frames(12)
	var images: Array[Image] = []
	var cam_off := Vector3(-3.6, 1.2, 0.0)   # side view, character faces -Z
	var step := 3
	var lead := 0
	match kind:
		"idle":
			cam_off = Vector3(-1.6, 1.1, -3.4)
			step = 24
		"walk":
			a.move_intent = Vector3(0, 0, -1)
			lead = 40
			step = 2
		"run":
			a.move_intent = Vector3(0, 0, -1)
			a.wants_sprint = true
			lead = 50
			step = 2
		"strafe":
			c.lock_target = _dummy(Vector3(0, 0, -6))
			a.move_intent = Vector3(1, 0, 0)
			cam_off = Vector3(0.4, 1.3, -3.8)
			lead = 40
			step = 2
		"backpedal":
			c.lock_target = _dummy(Vector3(0, 0, -6))
			a.move_intent = Vector3(0, 0, 1)
			lead = 40
			step = 2
		"turn":
			a.move_intent = Vector3(0, 0, -1)
			a.wants_sprint = true
			cam_off = Vector3(0, 6.0, 4.0)
			lead = 30
			step = 3
		"jump":
			a.move_intent = Vector3(0, 0, -1)
			lead = 30
			step = 5
		"roll", "backstep":
			c.lock_target = _dummy(Vector3(0, 0, -6)) if kind == "backstep" else null
			a.move_intent = Vector3(0, 0, -1) if kind == "roll" else Vector3(0, 0, 1)
			await _frames(4)
			c.want_dodge = true
			step = 3
		"flinch":
			cam_off = Vector3(-2.6, 1.3, -2.6)
			foe = _spawn("dragon", "war_hammer", Vector3(0, 0, -1.6))
			foe.rotation.y = PI
			await _frames(4)
			Combat.deal_damage(foe, a, 18.0, {"heavy": true})
			step = 2
		"death_front", "death_back":
			cam_off = Vector3(-3.8, 1.4, 0.3)
			var at := Vector3(0, 0, -1.6) if kind == "death_front" else Vector3(0, 0, 1.6)
			foe = _spawn("shadow", "arming_sword", at)
			a.in_safe_zone = false
			foe.in_safe_zone = false
			await _frames(2)
			Combat.deal_damage(foe, a, 9999.0, {})
			step = 6
		"combo", "heavy", "cast", "heavy_cast":
			cam_off = Vector3(-2.2, 1.5, -3.2)
			c.lock_target = _dummy(Vector3(0, 0, -9))
			await _frames(20)
			if kind == "combo" or kind == "cast":
				for i in 3:
					_queue(c, "light", i * 18)
			else:
				c.want_heavy = true
			step = 3 if kind != "combo" else 4
		"bow":
			cam_off = Vector3(-3.2, 1.5, -1.5)
			c.lock_target = _dummy(Vector3(0, 0, -8))
			await _frames(20)
			c.hold_attack = true
			_release_later(c, 40)
			step = 5
		"crossbow":
			cam_off = Vector3(-3.0, 1.5, -1.5)
			c.lock_target = _dummy(Vector3(0, 0, -8))
			await _frames(20)
			c.want_block = true
			await _frames(10)
			c.want_light = true
			step = 6
		"block":
			cam_off = Vector3(-2.2, 1.5, -3.0)
			foe = _spawn("dragon", "war_hammer", Vector3(0, 0, -1.7))
			foe.rotation.y = PI
			a.in_safe_zone = false
			foe.in_safe_zone = false
			c.lock_target = foe
			c.want_block = true
			await _frames(16)
			Combat.combatant_of(foe).lock_target = a
			Combat.combatant_of(foe).want_light = true
			step = 4
		"guards":
			cam_off = Vector3(-1.8, 1.3, -3.2)
			step = 1
		"wake":   # waking in the Moonwell (PoseDriver "wake")
			cam_off = Vector3(-3.0, 1.0, -0.6)
			var pd: PoseDriver = a.look.get_node("PoseDriver")
			pd.begin_wake()
			await _frames(20)
			create_timer(0.6).timeout.connect(pd.release_wake)
			cam_off = Vector3(-3.4, 1.3, -0.4)
			step = 24
	for i in lead:
		if kind == "turn" and i == 10:
			a.move_intent = Vector3(1, 0, -0.2).normalized()
		await _follow(a, cam_off)
	for i in cells:
		if kind == "turn" and i == 2:
			a.move_intent = Vector3(1, 0, 0.8).normalized()
		if kind == "jump" and i == 1:
			a.wants_jump = true
		if kind == "guards":
			_guard_cell(a, c, i)
			await _frames(30)
		for f in step:
			await _follow(a, cam_off)
		await RenderingServer.frame_post_draw
		images.append(root.get_texture().get_image())
	_save_strip(name, images)
	a.queue_free()
	if foe:
		foe.queue_free()
	for d in world.get_children():
		if d.has_meta("dummy"):
			d.queue_free()
	await _frames(3)


func _guard_cell(a: Adventurer, c: Combatant, i: int) -> void:
	var ids := ["arming_sword", "rondel_dagger", "highland_claymore", "iron_maul", "boar_spear",
		"tidecaller_staff", "glimmer_wand", "yew_longbow", "arbalest", ""]
	var eq := Equipment.of(a)
	eq.unequip("main_hand")
	if i < ids.size() and ids[i] != "":
		eq.equip(ids[i])
	eq.set_drawn(true)
	c._last_action_msec = Time.get_ticks_msec()


func _queue(c: Combatant, what: String, delay: int) -> void:
	for i in delay:
		await physics_frame
	if what == "light":
		c.want_light = true
	else:
		c.want_heavy = true


func _release_later(c: Combatant, delay: int) -> void:
	for i in delay:
		await physics_frame
	c.hold_attack = false


func _dummy(pos: Vector3) -> Node3D:
	var d := Node3D.new()
	d.set_meta("dummy", true)
	world.add_child(d)
	d.global_position = pos
	return d


func _follow(a: Node3D, off: Vector3) -> void:
	var p := a.global_position
	cam.look_at_from_position(p + off, p + Vector3(0, 0.95, 0))
	await process_frame


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _save_strip(name: String, images: Array[Image]) -> void:
	if images.is_empty():
		return
	var w := images[0].get_width() / 2
	var h := images[0].get_height() / 2
	var cols := mini(images.size(), 5)
	var rows := int(ceil(images.size() / float(cols)))
	var sheet := Image.create(w * cols, h * rows, false, Image.FORMAT_RGB8)
	for i in images.size():
		var im := images[i]
		im.convert(Image.FORMAT_RGB8)
		im.resize(w, h, Image.INTERPOLATE_BILINEAR)
		sheet.blit_rect(im, Rect2i(0, 0, w, h), Vector2i((i % cols) * w, (i / cols) * h))
	var path := "user://shots/anim_%s.png" % name
	sheet.save_png(path)
	print("saved ", ProjectSettings.globalize_path(path))
