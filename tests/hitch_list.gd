extends SceneTree
## How long the game stands still when something shows up for the first time, and
## the second: monsters appearing and dying (with loot), weapons, people, spells.
## Headless, so building time only, not the graphics card's.
##   godot --headless --path . --script res://tests/hitch_list.gd [-- --only=mobs,weapons,people,spells]

var _only := PackedStringArray(["mobs", "weapons", "people", "spells"])
var _stage: Node3D
var _me: Adventurer
var _rows := []


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			_only = a.substr(7).split(",")
	_run.call_deferred()


func _run() -> void:
	OS.low_processor_usage_mode = false
	OS.low_processor_usage_mode_sleep_usec = 0
	Engine.max_fps = 0
	SaveGame.new_game("shadow", "female")
	PlayerData.ensure_started()
	_stage = Node3D.new()
	root.add_child(_stage)
	current_scene = _stage
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	ground.add_child(shape)
	_stage.add_child(ground)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 3, 9)
	_stage.add_child(cam)
	cam.current = true
	_me = load("res://scenes/characters/adventurer.tscn").instantiate()
	_stage.add_child(_me)
	_me.global_position = Vector3(0, 0.1, 6)
	await _frames(30)
	if "mobs" in _only:
		for id: StringName in MobCatalog.ids():
			var got := []
			for round in 2:
				var m := [null]
				got.append(await _worst(func() -> void:
					m[0] = Mob.create(id, 1)
					m[0].position = Vector3(0, 0.2, -4)
					_stage.add_child(m[0]), 6))
				await _frames(4)
				var mob: Mob = m[0]
				got.append(await _worst(func() -> void: Combat.deal_damage(_me, mob, 1e7, {}), 50))
				for bag in _stage.find_children("*", "LootBag", true, false):
					bag.queue_free()
				mob.queue_free()
				await _frames(3)
			_row(String(id), {"appears": got[0], "dies": got[1], "appears again": got[2], "dies again": got[3]})
	if "weapons" in _only:
		var eq := Equipment.of(_me)
		for id in ItemCatalog.ids_by_kind("weapon"):
			var first := await _worst(func() -> void: eq.equip(id), 3)
			eq.equip("arming_sword")
			await _frames(3)
			_row(id, {"first": first, "again": await _worst(func() -> void: eq.equip(id), 3)})
	if "swap" in _only:      # your weapon slots in a fight, the waiting weapons on back and hip with them
		var ids := Array(ItemCatalog.ids_by_kind("weapon")).filter(func(id: String) -> bool: return ItemCatalog.get_item(id).slot == "main_hand")
		for k in range(0, ids.size() - 3, 4):
			PlayerData.active_set = 0
			PlayerData.equipment = {"main_hand": StringName(ids[k])}
			PlayerData.weapon_sets = [{}]
			for j in 3:
				PlayerData.weapon_sets.append({"main_hand": StringName(ids[k + 1 + j])})
			GameMenu.sync_equipment(_me)
			Equipment.of(_me).set_drawn(true)
			await _frames(60)
			var got := {}
			for turn in 8:
				got["%s %d" % ["first" if turn < 4 else "again", (turn + 1) % 4]] = await _worst(func() -> void:
					PlayerData.switch_set((turn + 1) % 4)
					GameMenu.sync_equipment(_me), 4)
				await _frames(20)
			_row("swap " + ids[k], got)
	if "people" in _only:
		for key: String in PeopleRoster.REGULARS:
			var who: Dictionary = PeopleRoster.REGULARS[key]
			_row(key, {"first": await _person(who, key), "again": await _person(who, key)})
	if "spells" in _only:
		var caster: SkillCaster = _me.get_node_or_null("SkillCaster")
		if caster == null:
			caster = SkillCaster.new()
			caster.name = "SkillCaster"
			_me.add_child(caster)
			await _frames(3)
		var abilities := []
		for cls: String in ["shadow", "life", "metal", "water", "dragon"]:
			abilities.append_array(ClassSkillTrees.nodes(cls).filter(func(n: Dictionary) -> bool: return n.has("ability")))
		for ability: Dictionary in abilities:
			for n: Dictionary in [ability]:
				var got := []
				for round in 2:
					var foe := Mob.create(&"thornkin", 1)
					foe.position = _me.position + Vector3(0, 0, -3)
					_stage.add_child(foe)
					await _frames(10)
					got.append(await _worst(func() -> void: SkillAbilities.cast(caster, String(n.ability.id)), 90))
					foe.queue_free()
					await _frames(30)
				_row(String(n.ability.id), {"first": got[0], "again": got[1]})
	_rows.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1])
	for r: Array in _rows:
		print(r[0])
	OS.kill(OS.get_process_id())


func _person(who: Dictionary, key: String) -> float:
	var made := [null]
	var ms := await _worst(func() -> void:
		var a: Adventurer = load("res://scenes/characters/adventurer.tscn").instantiate()
		a.display_name = who.name
		a.class_id = who.cls
		a.sex = who.sex
		_stage.add_child(a)
		load("res://scripts/characters/wardrobe.gd").regular(a, key)
		made[0] = a, 6)
	made[0].queue_free()
	await _frames(3)
	return ms


func _row(what: String, ms: Dictionary) -> void:
	var line := "HITCH %-26s" % what
	var most := 0.0
	for k: String in ms:
		line += "  %s %6.1f" % [k, ms[k]]
		most = maxf(most, ms[k])
	_rows.append([line, most])


## The longest frame, in ms, among this one and the next few.
func _worst(what: Callable, frames: int) -> float:
	await process_frame
	var t := Time.get_ticks_usec()
	what.call()
	var most := 0
	for i in frames:
		await process_frame
		var now := Time.get_ticks_usec()
		most = maxi(most, now - t)
		t = now
	return most / 1000.0


func _frames(n: int) -> void:
	for i in n:
		await process_frame
