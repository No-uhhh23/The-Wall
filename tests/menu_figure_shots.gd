extends SceneTree
## The figure in the inventory beside the same character in the world, at 4K, and
## whether they are the same person. Saves menu.png, menu_figure.png, world.png
## and tones.png (every skin tone on offer, in the world's light) in --out:
##   xvfb-run -s "-screen 0 3840x2160x24" godot --resolution 3840x2160 --rendering-driver opengl3 --audio-driver Dummy --path . \
##     --script res://tests/menu_figure_shots.gd -- --out=/tmp/figure

const Body := preload("res://scripts/characters/vrm_body.gd")
const WORN := {"head": "outrider_head", "chest": "gravewatch_chest", "hands": "bogiron_hands", "legs": "crowfoot_legs", "feet": "traveler_feet"}

var _fails := 0
var _out := "/tmp/figure"


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print("ok   " if ok else "FAIL ", what)
	_fails += 0 if ok else 1


func _frames(n: int) -> void:
	for i in n:
		await process_frame


## Everything that makes one person look different from another.
func _person(look: CharacterLook) -> Array:
	var out := [look.sex, look.class_id]   # not the height: CharacterLook._follow_smoothly drops it in the world (HANDOFF.md, "The menu's figure")
	for mi: MeshInstance3D in look.find_children("*", "MeshInstance3D", true, false):
		for i in mi.get_surface_override_material_count():
			var m := mi.get_surface_override_material(i) as ShaderMaterial
			if m and (m.resource_name.contains("_SKIN") or m.resource_name.contains("EyeIris") or m.resource_name.contains("_HAIR")):
				var part := [m.resource_name.get_slice(" ", 0), m.get_shader_parameter("tint"), m.get_shader_parameter("recolor")]
				if not part in out:
					out.append(part)
	return out


func _skin_of(look: CharacterLook) -> Color:
	for p: Variant in _person(look):
		if p is Array and String(p[0]).contains("Face_00_SKIN"):
			return p[1]
	return Color.BLACK


## What the base model's own skin material multiplies every tone by.
func _model_tint() -> Color:
	var plain := CharacterLook.new()
	plain.class_id = "life"
	plain.features = {"skin": Color.WHITE}
	root.add_child(plain)
	var c := _skin_of(plain)
	plain.queue_free()
	return c


func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(_out)
	# a character from before looks were kept in the save, as Noah's is
	PlayerChoice.class_id = "shadow"
	PlayerChoice.sex = "male"
	PlayerChoice.features = {}
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	var env := WorldEnvironment.new()
	env.environment = ArtStyle.environment("outpost_day")
	world.add_child(env)
	world.add_child(load("res://art/lighting/sun_rig.tscn").instantiate())
	var ground := StaticBody3D.new()
	ground.add_child(CollisionShape3D.new())
	(ground.get_child(0) as CollisionShape3D).shape = WorldBoundaryShape3D.new()
	world.add_child(ground)
	var you: Node3D = load("res://scenes/characters/player.tscn").instantiate()
	world.add_child(you)
	PlayerData.ensure_started()
	for slot: String in WORN:
		PlayerData.equipment[slot] = StringName(WORN[slot])
	var menu := GameMenu.new()
	world.add_child(menu)
	await _frames(5)
	menu.open("inventory")
	var tab: Node = menu._tabs["inventory"]
	tab._spin = 0.0   # facing us
	await _frames(50)
	var mine: CharacterLook = tab._preview_look
	if _person(mine) != _person(you.look):
		print("menu:  ", _person(mine), "\nworld: ", _person(you.look))
	_check(_person(mine) == _person(you.look), "menu and world show the same person")
	_check(tab._preview_view.size.y >= 900, "figure drawn at screen pixels at 4K: %s" % tab._preview_view.size)
	root.get_texture().get_image().save_png(_out + "/menu.png")
	tab._preview_view.get_texture().get_image().save_png(_out + "/menu_figure.png")
	menu.close()
	await _frames(30)
	_check(tab._preview_view.render_target_update_mode == SubViewport.UPDATE_DISABLED, "figure not drawn while the menu is shut")
	GameMenu.sync_equipment(you)
	await _frames(10)
	menu.queue_free()
	var cam := Camera3D.new()
	cam.fov = 30
	world.add_child(cam)
	cam.look_at_from_position(you.global_position + Vector3(0.6, 1.3, -3.6), you.global_position + Vector3(0, 0.95, 0))
	cam.make_current()
	await _frames(20)
	root.get_texture().get_image().save_png(_out + "/world.png")

	# Tones: what the player may pick, then the darkest an older save can hold.
	var select := preload("res://scripts/ui/character_select.gd").new()
	var tones: Array = select._skins()
	select.free()
	tones.append(Color(0.36, 0.25, 0.19))
	you.visible = false
	var darkest := (Body.DEEPEST_SKIN * _model_tint()).get_luminance()
	for i in tones.size():
		var look := CharacterLook.new()
		look.class_id = "life"
		look.features = {"hair_style": 5, "skin": tones[i], "beard": 0, "height": 1.0}
		look.position = Vector3(20.0 + i * 0.75, 0, 0)
		world.add_child(look)
		_check(_skin_of(look).get_luminance() >= darkest - 0.001, "tone %d is no darker than the limit" % i)
	cam.look_at_from_position(Vector3(20.0 + (tones.size() - 1) * 0.375, 1.5, -5.0), Vector3(20.0 + (tones.size() - 1) * 0.375, 1.45, 0))
	await _frames(20)
	root.get_texture().get_image().save_png(_out + "/tones.png")
	quit(1 if _fails else 0)
