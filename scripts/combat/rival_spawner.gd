class_name RivalSpawner
extends Node
## Beyond the wall you are not alone. Until real players are online, this
## keeps a few rival adventurers (NPC stand-ins) roaming near you: armed,
## carrying loot, and some of them looking for a fight. Kill one and its
## pack is yours; let one kill you and it walks off with yours.
## PlayerCombatInput adds this to the beyond scene.

const NameTags := preload("res://scripts/characters/name_tags.gd")
const Wardrobe := preload("res://scripts/characters/wardrobe.gd")
const VrmBody := preload("res://scripts/characters/vrm_body.gd")
const NPC_SCENE := "res://scenes/characters/npc.tscn"
const KITS := ["sword", "sword", "greatsword", "axe", "hammer", "mace", "spear", "dagger", "crossbow", "bow", "staff", "wand"]

@export var max_rivals: int = 3
@export var spawn_every: float = 25.0
@export var spawn_distance := Vector2(45.0, 75.0)
@export var despawn_distance: float = 160.0

var player: Node3D
var rivals: Array = []
var _t := 6.0
var _next := {}          # who comes next: {class_id, sex, kit, wears}
var _read := false       # everything they need has been read
var _files := {}         # path -> Resource, kept so the next one finds it there


func _physics_process(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	var scene := get_parent()
	if "ready_to_play" in scene and not scene.ready_to_play:
		return
	for r in rivals.duplicate():
		if not is_instance_valid(r):
			rivals.erase(r)
		elif (r as Node3D).global_position.distance_to(player.global_position) > despawn_distance and not Combat.is_dead(r):
			rivals.erase(r)
			r.queue_free()
	if _next.is_empty():
		_get_ready()
	_t -= delta
	if _t <= 0.0 and _read:
		_t = spawn_every * randf_range(0.7, 1.3)
		if rivals.size() < (1 if EconomyBalance.is_green() else max_rivals):
			spawn_one()


## Decides who comes next and reads what they wear, one file after another on a
## worker thread. Read on the spot it stopped the game for 50 to 240 ms.
func _get_ready() -> void:
	_read = false
	_next = _choose()
	var sex: String = _next.sex
	var people := CharacterLook.PEOPLE
	var need := [NPC_SCENE, people + "body_%s.res" % sex, people + "head_%s.res" % sex]
	for slot: String in CharacterLook.GARB_SLOTS:
		need.append(people + "garb_%s_%s_%s.res" % [_next.class_id, slot, sex])
	for piece: String in _next.wears:
		need.append(people + "%s_%s.res" % [piece, sex])
	need.append(VrmBody.HOOD_HAIR)
	if sex == "male":   # which hair and beard they draw shows only once they stand there
		need.append_array(VrmBody.HAIR_STYLES.male.filter(func(p: String) -> bool: return p.ends_with(".res")))
		need.append_array(VrmBody.BEARDS.slice(1))
		need.append(VrmBody.BEARD_SHADE)
	for path: String in need:
		if _files.has(path) or not ResourceLoader.exists(path):
			continue
		if ResourceLoader.load_threaded_request(path) != OK:
			continue
		while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			await get_tree().process_frame
			if not is_inside_tree():
				return
		_files[path] = ResourceLoader.load_threaded_get(path)
	await CloakBuilder.warm(_next.class_id, sex)
	_read = true


func _choose() -> Dictionary:
	return {"class_id": ClassCatalog.random_id(), "sex": ClassCatalog.random_sex(),
		"kit": KITS.pick_random(), "wears": Wardrobe.fighter_kit(3)}


func spawn_one() -> Node3D:
	var pos := _find_ground()
	if pos == Vector3.INF:
		return null
	var who := _next if _read else _choose()
	if _read:
		_next = {}
		_read = false
	var npc: CharacterBody3D = load(NPC_SCENE).instantiate()
	npc.class_id = who.class_id
	npc.sex = who.sex
	npc.display_name = NameTags.unused(NpcBrain.NAMES)
	get_parent().add_child(npc)
	npc.global_position = pos + Vector3(0, 0.6, 0)
	var brain := npc.get_node_or_null("NpcBrain")
	if brain:
		brain.area_min = Vector2(pos.x - 40, pos.z - 40)
		brain.area_max = Vector2(pos.x + 40, pos.z + 40)
		brain.shaft_point = pos
	var c := Combat.combatant_of(npc)
	if c:
		var kit: String = who.kit
		c.equip(WeaponData.make(kit))
		if kit in ["sword", "mace", "axe", "dagger"] and randf() < 0.4:
			c.equip(WeaponData.make("shield"))
		for i in randi_range(1, 3):
			c.pack.items.append(Combat.random_loot())
		c.pack.gold = EconomyBalance.rival_gold()
	Wardrobe.dress(npc, who.wears)
	var cb := npc.get_node_or_null("NpcCombatBrain")
	if cb:
		# Nobody hunts a green player: they defend themselves, no more.
		cb.aggression = 0.0 if EconomyBalance.is_green() else randf_range(0.25, 0.7)
	rivals.append(npc)
	return npc


func _find_ground() -> Vector3:
	var space := player.get_world_3d().direct_space_state
	for attempt in 8:
		var a := randf() * TAU
		var d := randf_range(spawn_distance.x, spawn_distance.y)
		var xz := player.global_position + Vector3(cos(a) * d, 0, sin(a) * d)
		var q := PhysicsRayQueryParameters3D.create(xz + Vector3(0, 400, 0), xz + Vector3(0, -400, 0))
		var hit := space.intersect_ray(q)
		if not hit.is_empty() and absf(hit.position.y - player.global_position.y) < 40.0:
			return hit.position
	return Vector3.INF
