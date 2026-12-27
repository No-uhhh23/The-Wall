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

const FIRST_WORTH := 0.8      # the first one a hero ever fights, on top of the level less
const BLOW_MOST := 0.4         # of the health of whoever it hits
## What the kind of weapon is worth in their hands, evened out: [health, blow].
const KIT_WORTH := {"sword": [0.9, 0.88], "dagger": [0.84, 0.8], "spear": [0.92, 0.88], "greatsword": [1.0, 1.05], "axe": [1.0, 1.0], "hammer": [1.1, 1.1],
	"mace": [1.03, 1.02], "wand": [0.7, 0.7], "staff": [0.88, 0.88], "bow": [1.25, 1.55], "crossbow": [1.25, 1.6]}

@export var max_rivals: int = 3
@export var spawn_every: float = 25.0
@export var spawn_distance := Vector2(45.0, 75.0)
@export var despawn_distance: float = 160.0

var player: Node3D
var rivals: Array = []
var _t := 6.0
var _next := {}          # who comes next (_choose)
var _waits: Adventurer   # and that person, whole, out of sight
var _files := {}         # path -> Resource, kept so the next one finds it there


func _ready() -> void:
	Combat.events.killed.connect(_on_killed)


func _on_killed(victim: Node, killer: Node) -> void:
	if victim in rivals and Combat.is_local_player(killer) or killer in rivals and Combat.is_local_player(victim):
		PlayerData.rival_fought = true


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
		else:      # who they are and how strong shows before they are on you
			var far: float = (r as Node3D).global_position.distance_to(player.global_position)
			r.plate = far < FightMarks.FAR and not Combat.is_dead(r)
			if r.plate:
				FightMarks.watch(r)
	if _next.is_empty() and _t < 3.5:       # not in the first moments, when the whole land comes up
		_get_ready()
	_t -= delta
	if _t <= 0.0 and is_instance_valid(_waits):
		_t = spawn_every * randf_range(0.7, 1.3)
		if rivals.size() < (1 if EconomyBalance.is_green() else max_rivals):
			spawn_one()


## Decides who comes next, reads what they wear on a worker thread, and puts them
## together out of sight, one piece a frame. On the spot it stopped the game for
## 50 to 240 ms, and still for 20 to 60 on Noah's PC with everything read.
func _get_ready() -> void:
	_next = _choose()
	_waits = await build(_next)


## The whole person for `who` (_choose), out of sight and asleep, for release(). Null when the scene went meanwhile.
func build(who: Dictionary) -> Adventurer:
	_next = who
	await _read_files()
	if not is_inside_tree():
		return null
	for id: String in _arms(_next):
		var it := ItemCatalog.get_item(id)
		var type := str(it.get("weapon_type", ""))
		WeaponBuilder.design(id, type)
		await get_tree().process_frame
		if type in Equipment.HIP_BLADES:
			WeaponBuilder.scabbard_design(id, type)
			await get_tree().process_frame
		if not is_inside_tree():
			return null
	var npc := _new_person(_next)
	npc.built_in_steps = true
	npc.visible = false
	npc.process_mode = Node.PROCESS_MODE_DISABLED
	npc.position = Vector3(0, -2000, 0)
	get_parent().add_child(npc)
	var groups := npc.get_groups()
	for g in groups:      # nobody looks for them yet
		npc.remove_from_group(g)
	await get_tree().process_frame
	if not is_instance_valid(npc) or not npc.is_inside_tree():
		return null
	await npc.look.build_in_steps()
	_arm(npc, _next)
	Wardrobe.dress(npc, _next.wears)
	for i in _next.wears.size() + 3:      # one piece each frame
		if is_inside_tree():
			await get_tree().process_frame
	if not is_inside_tree() or not is_instance_valid(npc) or not npc.is_inside_tree():
		return null
	npc.set_meta("groups", groups)
	return npc


## Into the world with somebody build() made.
static func release(npc: Adventurer, at: Vector3) -> void:
	for g: StringName in npc.get_meta("groups", []):
		npc.add_to_group(g)
	npc.remove_meta("groups")
	npc.global_position = at
	npc.visible = true
	npc.process_mode = Node.PROCESS_MODE_INHERIT


func _read_files() -> void:
	var sex: String = _next.sex
	var people := CharacterLook.PEOPLE
	var need := [NPC_SCENE, people + "body_%s.res" % sex, people + "head_%s.res" % sex]
	for slot: String in CharacterLook.GARB_SLOTS:
		need.append(people + "garb_%s_%s_%s.res" % [_next.class_id, slot, sex])
	for piece: String in _next.wears:
		need.append(people + "%s_%s.res" % [piece, sex])
	for id: String in _arms(_next):
		need.append(WeaponBuilder.BAKED + id + ".res")
		need.append(WeaponBuilder.BAKED + id + "_scabbard.res")
	need.append(VrmBody.HOOD_HAIR)
	for table: Dictionary in [CharacterMaterials.BODY_SHADERS, CharacterMaterials.CLOAK_SHADERS]:
		if table.has(_next.class_id):
			need.append(CharacterMaterials.DIR + String(table[_next.class_id]))
	if sex == "male":   # which hair and beard they draw shows only once they stand there
		need.append_array(VrmBody.HAIR_STYLES.male.filter(func(p: String) -> bool: return p.ends_with(".res")))
		need.append_array(VrmBody.BEARDS.slice(1))
		need.append(VrmBody.BEARD_SHADE)
	for path: String in need:
		if _files.has(path) or not ResourceLoader.exists(path):
			continue
		if Reads.ask(path) != OK:
			continue
		while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			await get_tree().process_frame
			if not is_inside_tree():
				return
		_files[path] = ResourceLoader.load_threaded_get(path)
	await CloakBuilder.warm(_next.class_id, sex)


func _choose() -> Dictionary:
	var kit: String = KITS.pick_random()
	return at_level({"first": not PlayerData.rival_fought, "name": NameTags.unused(NpcBrain.NAMES), "class_id": ClassCatalog.random_id(), "sex": ClassCatalog.random_sex(),
		"kit": kit, "shield": kit in ["sword", "mace", "axe", "dagger"] and randf() < 0.4, "look": randi()},
		EconomyBalance.rival_level(-1, not PlayerData.rival_fought))


## Gives `who` a level, and the weapon and clothes that go with it.
static func at_level(who: Dictionary, level: int, rng: RandomNumberGenerator = null) -> Dictionary:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var tier := EconomyBalance.gear_tier_for_level(level)
	who["level"] = level
	if not who.has("wears"):
		who["wears"] = Wardrobe.fighter_kit(tier, rng, maxi(tier - 1, 1))
	who["arms"] = [_of_tier(who.kit, tier, rng)]
	if who.get("shield", false):
		who["arms"].append(_of_tier("shield", tier, rng))
	return who


## A weapon of this kind and tier, or of the nearest lower one there is.
static func _of_tier(kit: String, tier: int, rng: RandomNumberGenerator) -> String:
	var best := []
	var best_tier := 0
	for id: String in ItemCatalog.all_ids():
		var it := ItemCatalog.get_item(id)
		if it.kind != "weapon" or it.get("moveset", "") != kit or it.get("smith_only", false) or it.get("hidden", false):
			continue
		var t := int(it.tier)
		if best.is_empty() or (t > best_tier and t <= tier) or (best_tier > tier and t < best_tier):
			best_tier = t
			best = [id]
		elif t == best_tier:
			best.append(id)
	return best[rng.randi() % best.size()] if not best.is_empty() else ""


## The designs of what they carry.
static func _arms(who: Dictionary) -> Array:
	if who.has("arms"):
		return who.arms.filter(func(id: String) -> bool: return id != "")
	var out := [Equipment.carried(who.kit, who.name)]
	if who.shield:
		out.append(Equipment.carried("shield", who.name))
	return out


static func _new_person(who: Dictionary) -> Adventurer:
	var npc: Adventurer = load(NPC_SCENE).instantiate()
	npc.display_name = who.name
	npc.class_id = who.class_id
	npc.sex = who.sex
	npc.set_meta("who", who)
	npc.face = who.look
	npc.level = int(who.get("level", 0))
	return npc


static func _arm(npc: Adventurer, who: Dictionary) -> void:
	var c := Combat.combatant_of(npc)
	if c:
		var by := EconomyBalance.rival_strength(int(who.level)) if who.has("level") else Vector2.ONE
		if who.has("level"):
			var worth: Array = KIT_WORTH.get(who.kit, [1.0, 1.0])
			by *= Vector2(worth[0], worth[1]) * (FIRST_WORTH if who.get("first", false) else 1.0)
		var hand := WeaponData.make(who.kit)
		hand.damage *= by.y
		if who.has("arms"):
			hand.display_name = ItemCatalog.get_item(who.arms[0]).get("name", hand.display_name)
		c.equip(hand)
		if who.shield:
			var off := WeaponData.make("shield")
			off.damage *= by.y
			c.equip(off)
		c.health.max_health *= by.x
		c.health.health = c.health.max_health


func spawn_one() -> Node3D:
	var pos := _find_ground()
	if pos == Vector3.INF:
		return null
	var npc: Adventurer
	if is_instance_valid(_waits):
		npc = _waits
		_waits = null
		_next = {}
	else:      # called before the next one was ready: all at once
		var who := _choose()
		npc = _new_person(who)
		get_parent().add_child(npc)
		_arm(npc, who)
		Wardrobe.dress(npc, who.wears)
	npc.add_to_group("rivals")
	npc.set_meta("stranger", true)      # what they kill is not yours (Mob.fell_to_others)
	release(npc, pos + Vector3(0, 0.6, 0))
	var brain := npc.get_node_or_null("NpcBrain")
	if brain:
		brain.area_min = Vector2(pos.x - 40, pos.z - 40)
		brain.area_max = Vector2(pos.x + 40, pos.z + 40)
		brain.shaft_point = pos
		brain._pick_target()
	var c := Combat.combatant_of(npc)
	if c:
		for i in randi_range(1, 3):
			c.pack.items.append(Combat.random_loot(npc.level))
		c.pack.gold = EconomyBalance.rival_gold(npc.level)
	var cb := npc.get_node_or_null("NpcCombatBrain")
	if cb:
		cb.style = ""      # they had bare fists when it was picked
		cb._pick_style()
		# Nobody hunts a green player: they defend themselves, no more.
		cb.aggression = 0.0 if EconomyBalance.is_green() else randf_range(0.25, 0.7)
	rivals.append(npc)
	return npc


func _find_ground() -> Vector3:
	var space := player.get_world_3d().direct_space_state
	var tries := 0
	for attempt in 40:
		var a := randf() * TAU
		var d := randf_range(spawn_distance.x, spawn_distance.y)
		var xz := player.global_position + Vector3(cos(a) * d, 0, sin(a) * d)
		if not NpcBrain.kept_at(xz, 5.0).is_empty():
			continue      # a fight waits there for the player
		tries += 1
		if tries > 8:
			break
		var q := PhysicsRayQueryParameters3D.create(xz + Vector3(0, 400, 0), xz + Vector3(0, -400, 0))
		var hit := space.intersect_ray(q)
		if not hit.is_empty() and Adventurer.Ways.has_land() and absf(hit.position.y - float(Adventurer.Ways.height.call(xz.x, xz.z))) > 1.0:
			continue      # a roof, a tower top, a tree
		if not hit.is_empty() and hit.normal.y > 0.75 and absf(hit.position.y - player.global_position.y) < 40.0:
			return hit.position
	return Vector3.INF
