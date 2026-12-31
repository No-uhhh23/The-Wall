extends SceneTree
## Helms are off in the outpost (setting "bare_heads"), on in a duel and beyond, and always count as worn:
##   godot --headless --path . --script res://tests/helm_rule_test.gd
## With a screen and -- --out=<dir> it also draws the same people with the setting on and off.

const Wardrobe := preload("res://scripts/characters/wardrobe.gd")
const SETS := ["wallwarden", "stormcrag", "argent_bastion", "hushweave", "wyrmscale", "gravewatch", "outrider", "pilgrim"]
var bad := 0
var _folk := []


func _initialize() -> void:
	_go.call_deferred()


func _check(ok: bool, what: String) -> void:
	print("[helm] ", "ok    " if ok else "FAIL  ", what)
	bad += 0 if ok else 1


func _place(path: String) -> Node3D:
	var w := Node3D.new()
	w.scene_file_path = path      # as Equipment.in_outpost reads it, without building the whole town
	root.add_child(w)
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	ground.add_child(shape)
	w.add_child(ground)
	return w


func _person(w: Node3D, i: int, me := false) -> Adventurer:
	var a: Adventurer = load("res://scenes/characters/%s.tscn" % ("player" if me else "npc")).instantiate()
	a.position = Vector3(i * 1.1, 0.05, 0)
	if not me:
		a.sex = ["male", "female"][i % 2]
		for c in a.get_children():
			if c.name.contains("Brain"):
				c.set_physics_process(false)
	w.add_child(a)
	if not me:
		a.set_physics_process(false)      # they stay where they are put
		a.look.rotation.y = 0.0
	return a


func _wait(n: int) -> void:
	for i in n:
		await process_frame


func _shown(a: Node) -> bool:
	return not a.find_children("Armor_head*", "Node3D", true, false).filter(func(n): return not n.is_queued_for_deletion()).is_empty()


func _go() -> void:
	GameSettings._values = GameSettings.DEFAULTS.duplicate()
	var out := ""
	for arg in OS.get_cmdline_user_args():
		out = arg.trim_prefix("--out=")
	_check(GameSettings.get_value("bare_heads") == true, "on by default")
	var town := _place("res://scenes/main.tscn")
	var folk := _folk
	for i in SETS.size():
		var a := _person(town, i)
		folk.append(a)
		Wardrobe.dress(a, ["%s_head" % SETS[i], "%s_chest" % SETS[i], "%s_legs" % SETS[i], "%s_feet" % SETS[i]])
	var me := _person(town, SETS.size(), true)
	Equipment.of(me).equip("crowfoot_head")
	await _wait(60)
	var everyone := folk + [me]
	_check(everyone.all(func(a): return not _shown(a) and not a.look._covered.has("head")), "nobody shows a helm in the outpost")
	_check(everyone.all(func(a): return Equipment.of(a).get_item_id("head") != "" and Equipment.of(a).get_item("head").stats.armor > 0), "it is still worn")
	var points := Equipment.of(me).total_armor()
	if out != "":
		await _draw(town, out + "/helms_off.png")
	Equipment.of(folk[0]).call_helm(true)
	Equipment.of(me).call_helm(true)
	_check(_shown(folk[0]) and _shown(me) and not _shown(folk[1]), "a duel puts them back on, for those two")
	Equipment.of(folk[0]).call_helm(false)
	Equipment.of(me).call_helm(false)
	_check(not _shown(folk[0]) and not _shown(me), "and off again after it")
	GameSettings.set_value("bare_heads", false)
	await _wait(30)
	_check(_shown(me) and Equipment.of(me).total_armor() == points, "setting off: my helm shows, same armour")
	for i in SETS.size():
		_check(_shown(folk[i]) == not ArmorBuilder.covers_face(SETS[i] + "_head"), "setting off: %s" % SETS[i])
	if out != "":
		await _draw(town, out + "/helms_on.png")
	GameSettings.set_value("bare_heads", true)
	await _wait(30)
	_check(everyone.all(func(a): return not _shown(a)), "setting on again: all off")
	var beyond := _place("res://scenes/beyond/beyond.tscn")
	beyond.position.z = 60
	var far := _person(beyond, 0)
	Wardrobe.dress(far, ["gravewatch_head"])
	await _wait(20)
	_check(_shown(far), "beyond the Wall the helm shows")
	print("[helm] ", "PASSED" if bad == 0 else "%d FAILED" % bad)
	OS.kill(OS.get_process_id())


func _draw(world: Node3D, file: String) -> void:
	for i in _folk.size():      # away from the guests the town's own scripts bring in
		_folk[i].position = Vector3(-i * 1.1, 0.0, -200)
		_folk[i].rotation = Vector3.ZERO
	if not world.has_node("Air"):
		var env := WorldEnvironment.new()
		env.name = "Air"
		env.environment = ArtStyle.environment("outpost_day")
		world.add_child(env)
		world.add_child(load("res://art/lighting/sun_rig.tscn").instantiate())
	var sv := SubViewport.new()
	sv.size = Vector2i(1800, 420)
	sv.world_3d = root.world_3d
	root.add_child(sv)
	var cam := Camera3D.new()
	sv.add_child(cam)
	cam.fov = 11
	cam.look_at_from_position(Vector3(-3.85, 1.6, -211), Vector3(-3.85, 1.45, -200))
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	await _wait(40)
	sv.get_texture().get_image().save_png(file)
	sv.queue_free()
