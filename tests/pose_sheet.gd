extends SceneTree
## Renders held poses as a contact sheet (two views each: three-quarter front
## from the weapon side, and side on) into user://shots/poses_<set>.png.
## Needs a renderer:
##   godot --audio-driver Dummy --path . --fixed-fps 60 --resolution 480x640 --script res://tests/pose_sheet.gd -- --set=sword
## Sets: see SETS. --poses=a,b,c with --item=<id> renders any list.
## --height=1.05 and --sex=female: somebody taller or shorter than usual.

const ADV := "res://scenes/characters/adventurer.tscn"

const SETS := {
	"sword": ["arming_sword", ["guard", "sweep_wind", "sweep_strike", "back_wind", "back_strike", "over_wind", "over_strike", "block", "parry"]],
	"great": ["highland_claymore", ["guard_2h", "sweep_wind", "sweep_strike", "back_wind", "back_strike", "over_wind", "over_strike", "slam_wind", "slam_strike"]],
	"maul": ["iron_maul", ["guard_2h", "slam_wind", "slam_strike", "sweep_wind", "sweep_strike"]],
	"spear": ["boar_spear", ["guard_2h", "thrust_wind", "thrust_strike", "sweep_wind", "sweep_strike"]],
	"dagger": ["rondel_dagger", ["guard", "thrust_wind", "thrust_strike", "sweep_wind", "sweep_strike"]],
	"staff": ["tidecaller_staff", ["guard_staff", "cast_wind", "cast_strike", "nova_wind", "nova_strike"]],
	"fists": ["", ["guard_fists", "jab_l", "thrust_wind", "thrust_strike", "uppercut"]],
	"ranged": ["yew_longbow", ["guard_staff", "draw_bow", "loose_bow"]],
	"xbow": ["arbalest", ["guard_xbow", "aim_xbow", "fire_xbow", "reload_xbow"]],
	"shield": ["arming_sword+heater_shield", ["guard", "block_shield"]],
}

var world: Node3D
var cam: Camera3D
var height := 0.0
var sex := "male"


func _initialize() -> void:
	await process_frame
	var which := "sword"
	var poses: PackedStringArray = []
	var item := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--set="):
			which = a.substr(6)
		elif a.begins_with("--poses="):
			poses = a.substr(8).split(",")
		elif a.begins_with("--item="):
			item = a.substr(7)
		elif a.begins_with("--height="):
			height = float(a.substr(9))
		elif a.begins_with("--sex="):
			sex = a.substr(6)
	_build_world()
	var sets := {}
	if poses.size() > 0:
		sets["custom"] = [item, Array(poses)]
	elif which == "all":
		sets = SETS
	else:
		for w in which.split(","):
			sets[w] = SETS[w]
	for s in sets:
		await _sheet(s, sets[s][0], sets[s][1])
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
	box.size = Vector3(80, 1, 80)
	shape.shape = box
	shape.position.y = -0.5
	floor_body.add_child(shape)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(80, 80)
	ground.mesh = pm
	ground.material_override = load("res://art/materials/ground_grass.tres")
	floor_body.add_child(ground)
	world.add_child(floor_body)
	cam = Camera3D.new()
	cam.fov = 40
	world.add_child(cam)
	ArtStyle.add_post(cam)
	DirAccess.make_dir_recursive_absolute("user://shots")


func _sheet(set_name: String, item: String, poses: Array) -> void:
	var a: Adventurer = load(ADV).instantiate()
	a.display_name = ""
	a.class_id = "metal"
	a.sex = sex
	world.add_child(a)
	if height > 0.0:
		a.look.features["height"] = height
		a.look.rebuild()
	a.get_node("NameLabel").visible = false
	a.get_node("NpcCombatBrain").set_physics_process(false)
	var eq := Equipment.of(a)
	for id in item.split("+"):
		if id != "":
			eq.equip(id)
	eq.set_drawn(true)
	var c := Combat.combatant_of(a)
	await _frames(10)
	c.set_physics_process(false)
	c.state = Combatant.State.ATTACK
	var images: Array[Image] = []
	for pose in poses:
		var legs: Dictionary = CombatMoves.STANCE if not str(pose).begins_with("guard") else {}
		c._set_pose(CombatMoves.pose(pose, legs), 30.0)
		await _frames(45)
		for v in [Vector3(2.0, 1.45, -2.6), Vector3(3.4, 1.2, 0.0)]:
			cam.look_at_from_position(v, Vector3(0, 1.05, 0))
			await _frames(1)
			await RenderingServer.frame_post_draw
			images.append(root.get_texture().get_image())
	a.queue_free()
	await _frames(2)
	var w := images[0].get_width() / 2
	var h := images[0].get_height() / 2
	var cols := 6
	var rows := int(ceil(images.size() / float(cols)))
	var sheet := Image.create(w * cols, h * rows, false, Image.FORMAT_RGB8)
	for i in images.size():
		var im := images[i]
		im.convert(Image.FORMAT_RGB8)
		im.resize(w, h, Image.INTERPOLATE_BILINEAR)
		sheet.blit_rect(im, Rect2i(0, 0, w, h), Vector2i((i % cols) * w, (i / cols) * h))
	var path := "user://shots/poses_%s.png" % set_name
	sheet.save_png(path)
	print("saved ", ProjectSettings.globalize_path(path), "  ", ", ".join(poses))


func _frames(n: int) -> void:
	for i in n:
		await process_frame
