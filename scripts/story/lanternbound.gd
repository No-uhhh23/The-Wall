class_name Lanternbound
extends RefCounted
## Vesper's followers: NPC crossers (the same npc.tscn rivals use) with a
## cold white lantern at the hip, who go straight for the player. The main
## questline uses them for the Mirefen ambush, the race for the Thorn spark
## and the night the Accord fails.
##
##   Lanternbound.spawn(parent, at, player, func(): count_one())

const NPC_SCENE := "res://scenes/characters/npc.tscn"
const KITS := ["sword", "spear", "axe", "dagger", "bow", "staff", "mace"]
const NAMES := ["Ashe", "Corwen", "Ivo", "Lisbet", "Morrow", "Pell", "Quenna", "Saro", "Tamsin", "Ulla", "Wren", "Yeva"]


## Spawns one Lanternbound on the ground at `at`, hunting `target`.
## on_death is called once when they die. Returns the body (or null).
static func spawn(parent: Node, at: Vector3, target: Node3D, on_death: Callable = Callable(), level := 1, vesper := false) -> Node3D:
	if not ResourceLoader.exists(NPC_SCENE):
		return null
	var npc: CharacterBody3D = load(NPC_SCENE).instantiate()
	npc.display_name = "%s the Lanternbound" % NAMES.pick_random()
	npc.set_meta("story", true)
	npc.set_meta("lanternbound", not vesper)
	if vesper:      # themselves, cloak thrown back to fight (Vesper)
		npc.display_name = "Vesper the Lamplighter"
		npc.class_id = "shadow"
		npc.sex = "female"
		npc.built_in_steps = true
		npc.visible = false
		npc.set_meta("vesper", true)
		npc.add_to_group("story_voice")
	parent.add_child(npc)
	npc.global_position = at + Vector3(0, 0.6, 0)
	var brain := npc.get_node_or_null("NpcBrain")
	if brain:
		var room := 25.0 if not vesper else 0.6      # Vesper waits
		brain.area_min = Vector2(at.x - room, at.z - room)
		brain.area_max = Vector2(at.x + room, at.z + room)
		brain.shaft_point = at
	var c := Combat.combatant_of(npc)
	if c:
		c.equip(WeaponData.make(KITS.pick_random() if not vesper else "sword"))
		c.pack.gold = randi_range(8, 30) * level
		c.pack.items.append(Combat.random_loot())
	var h := Combat.health_of(npc)
	if h:
		h.max_health *= 1.0 + 0.2 * (level - 1)
		h.health = h.max_health
		if on_death.is_valid():
			h.died.connect(func(_k: Node) -> void: on_death.call(), CONNECT_ONE_SHOT)
	if vesper:
		_dress(npc)
	else:
		Vesper.give_lantern(npc, true)
	var cb := npc.get_node_or_null("NpcCombatBrain")
	if cb:
		cb.aggression = 1.0
		cb.notice_range = 70.0
		if is_instance_valid(target) and cb.has_method("_fight"):
			cb.call_deferred("_fight", target)
	return npc


static func _dress(npc: Adventurer) -> void:
	await Vesper.read_ahead(npc.get_tree())
	if is_instance_valid(npc) and npc.is_inside_tree():
		await npc.look.build_in_steps()
	if is_instance_valid(npc) and npc.is_inside_tree():
		Vesper.give_lantern(npc, true)
		npc.visible = true


## A ring of `count` around `center`, each hunting target.
static func ambush(parent: Node3D, center: Vector3, count: int, target: Node3D, on_death: Callable, radius := 16.0, level := 1) -> Array:
	var out: Array = []
	var space := parent.get_world_3d().direct_space_state
	var base := randf() * TAU
	for i in count:
		var a := base + i * TAU / maxf(count, 1)
		var p := center + Vector3(cos(a) * radius, 0, sin(a) * radius)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 300, 0), p + Vector3(0, -300, 0)))
		if not hit.is_empty():
			p = hit["position"]
		var n := spawn(parent, p, target, on_death, level)
		if n:
			out.append(n)
	return out
