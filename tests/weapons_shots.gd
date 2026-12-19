extends SceneTree
## Every weapon in the catalogue on a real fighter: guard, strike hold and
## sheathed. Eight fighters per sheet. Needs a renderer (not --headless).
## Run: godot --audio-driver Dummy --path . --resolution 1800x700 --script res://tests/weapons_shots.gd
##   optional: -- --only=<id,id>   --per=8
## Saves user://shots/weapons_<batch>_<view>.png

const ADV := "res://scenes/characters/adventurer.tscn"
const CLASSES := ["metal", "dragon", "shadow", "water", "life"]

var world: Node3D
var cam: Camera3D


func _initialize() -> void:
	await process_frame
	var only := PackedStringArray()
	var per := 8
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.substr(7).split(",")
		elif a.begins_with("--per="):
			per = int(a.substr(6))
	_setup_world()
	var ids := PackedStringArray()
	for id in ItemCatalog.ids_by_kind("weapon"):
		if only.is_empty() or id in only:
			ids.append(id)
	var batch := 0
	var i := 0
	while i < ids.size():
		await _sheet(ids.slice(i, i + per), batch)
		i += per
		batch += 1
	print("weapons_shots: done, %d sheets" % batch)
	quit()


func _setup_world() -> void:
	world = Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	env.environment = ArtStyle.environment("outpost_day")
	world.add_child(env)
	world.add_child(load("res://art/lighting/sun_rig.tscn").instantiate())
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(120, 1, 120)
	shape.shape = box
	shape.position.y = -0.5
	floor_body.add_child(shape)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(120, 120)
	ground.mesh = pm
	ground.material_override = load("res://art/materials/ground_grass.tres")
	floor_body.add_child(ground)
	world.add_child(floor_body)
	cam = Camera3D.new()
	cam.fov = 40
	world.add_child(cam)
	cam.current = true
	DirAccess.make_dir_recursive_absolute("user://shots")


func _sheet(ids: PackedStringArray, batch: int) -> void:
	var people: Array[Adventurer] = []
	var spacing := 2.2
	for k in ids.size():
		var a: Adventurer = load(ADV).instantiate()
		a.display_name = ids[k]
		a.class_id = CLASSES[k % CLASSES.size()]
		a.sex = "male" if k % 2 == 0 else "female"
		world.add_child(a)
		a.global_position = Vector3((k - (ids.size() - 1) * 0.5) * spacing, 0.05, 0)
		a.rotation.y = PI * 0.5   # face -X (left on screen when seen from +Z... see camera)
		var brain := a.get_node_or_null("NpcCombatBrain")
		if brain:
			brain.set_physics_process(false)
			brain.set_process(false)
		people.append(a)
	await _frames(3)
	for k in ids.size():
		var eq := Equipment.of(people[k])
		eq.equip(ids[k])
		eq.set_drawn(false)
	await _frames(20)
	for p in people:
		p.look.set_cloak_visible(false)   # cloaks hide the hip and back
	var mid := Vector3(0, 1.0, 0)
	var width := ids.size() * spacing
	var dist := width * 0.5 / tan(deg_to_rad(cam.fov * 0.5 * 2.4)) + 3.0
	# Sheathed, from behind-left so backs and hips show.
	for p in people:
		p.rotation.y = 0.0   # face -Z, camera behind at +Z
	cam.look_at_from_position(mid + Vector3(0, 0.6, dist), mid)
	await _save_each(people, "weapons_%02d_sheathed" % batch, Vector3(1.2, 0.5, 2.6))
	# Drawn guard, side view.
	for p in people:
		p.rotation.y = PI * 0.5
		Equipment.of(p).set_drawn(true)
		var c := Combat.combatant_of(p)
		c._last_action_msec = Time.get_ticks_msec()
	await _frames(30)
	await _save_each(people, "weapons_%02d_guard" % batch, Vector3(-1.9, 0.4, 2.6))
	# Strike: light attack, each fighter frozen in its hold.
	for p in people:
		var c := Combat.combatant_of(p)
		if c.weapon.kind == "bow":
			c.hold_attack = true
	for f in 40:
		await physics_frame
	for p in people:
		var c := Combat.combatant_of(p)
		if c.weapon.kind == "bow":
			c.hold_attack = false
		else:
			c.want_light = true
	var left := people.duplicate()
	for f in 400:
		for p in left.duplicate():
			var c := Combat.combatant_of(p)
			if c.state == Combatant.State.ATTACK or c.state == Combatant.State.CAST:
				if c._phase >= 2:
					c.set_physics_process(false)
					left.erase(p)
		if left.is_empty():
			break
		await physics_frame
	await _frames(12)
	await _save_each(people, "weapons_%02d_strike" % batch, Vector3(-2.0, 0.6, 2.8), true)
	for p in people:
		Combat.combatant_of(p).set_physics_process(true)
		p.queue_free()
	await _frames(3)


## One close shot per fighter (others hidden), tiled 4 across into one sheet.
func _save_each(people: Array[Adventurer], name: String, off: Vector3, freeze := false) -> void:
	var tiles: Array[Image] = []
	if freeze:
		Engine.time_scale = 0.0
	for p in people:
		for q in people:
			q.visible = q == p
		var c := p.global_position + Vector3(0, 1.0, 0)
		cam.look_at_from_position(c + off, c)
		await _frames(2)
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		var w := img.get_width()
		var h := img.get_height()
		var tw := mini(520, w)
		tiles.append(img.get_region(Rect2i((w - tw) / 2, 0, tw, h)))
	Engine.time_scale = 1.0
	for q in people:
		q.visible = true
	var cols := 4
	var tw2 := tiles[0].get_width()
	var th := tiles[0].get_height()
	var rows := ceili(tiles.size() / float(cols))
	var sheet := Image.create(tw2 * cols, th * rows, false, tiles[0].get_format())
	for i in tiles.size():
		sheet.blit_rect(tiles[i], Rect2i(0, 0, tw2, th), Vector2i((i % cols) * tw2, (i / cols) * th))
	sheet.resize(sheet.get_width() / 2, sheet.get_height() / 2)
	sheet.save_png("user://shots/%s.png" % name)


func _save(name: String) -> void:
	await _frames(3)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://shots/%s.png" % name)


func _frames(n: int) -> void:
	for i in n:
		await process_frame
