class_name Equipment
extends Node
## What a character is wearing and holding. Lives as a child named
## "Equipment" under an Adventurer (player or NPC). Get it with
## Equipment.of(adventurer): that creates it on first use, so no scene has
## to be edited to add it.
##
##   var eq := Equipment.of(player)
##   eq.equip("wallsteel_longsword")      # replaces whatever was in that slot
##   eq.equip("wallwarden_chest")         # chest armour hides the class cloak
##   eq.set_drawn(true)                   # weapon from the sheath into the hand
##   eq.unequip("main_hand")
##
## It builds the models (WeaponBuilder / ArmorBuilder), hangs them on the
## body's bones, re-hangs them if the body is rebuilt, and tells combat:
##   - Combatant child: equip(WeaponData) when the main hand changes
##     (WeaponData comes from ItemCatalog.weapon_data(id))
##   - Health child: armor (0..0.8 damage reduction) and resistances
## Both are optional; nothing breaks if combat is not there yet.

signal equipment_changed(slot: String, item_id: String)
signal drawn_changed(drawn: bool)
signal helm_changed      # the helm came off or went back on (it stays equipped)

const SLOTS := ["main_hand", "off_hand", "head", "chest", "hands", "legs", "feet"]
const ARMOR_SLOTS := ["head", "chest", "hands", "legs", "feet"]
## Armour points that give half the maximum reduction.
const ARMOR_HALF := 150.0
const MAX_REDUCTION := 0.8

## Item ids put on in _ready (handy for NPCs and tests).
@export var starting_items: PackedStringArray = PackedStringArray()
## Start with the weapon in hand instead of sheathed.
@export var start_drawn: bool = false
## Sheathe inside the outpost and draw beyond it, following the parent's
## in_safe_zone flag. Calling set_drawn() yourself turns this off.
@export var auto_draw: bool = true

var _items: Dictionary = {}        # slot -> item id
var _armor_nodes: Dictionary = {}  # slot -> Array[Node3D]
var _weapon_nodes: Dictionary = {} # "main_hand"/"off_hand" -> Node3D
var _scabbards: Dictionary = {}    # slot -> Node3D, stays on the hip while the blade is out
var _drawn := false
var _look: CharacterLook


## The Equipment node of a character, created on first use.
static func of(character: Node) -> Equipment:
	if character == null:
		return null
	var eq := character.get_node_or_null("Equipment") as Equipment
	if eq == null:
		eq = Equipment.new()
		eq.name = "Equipment"
		character.add_child(eq)
	return eq


func _ready() -> void:
	_drawn = start_drawn
	# After the Combatant (50) and the PoseDriver (60) have posed the arms:
	# ranged weapons line up with the aim here, on top of the pose.
	process_priority = 65
	set_process(true)
	GameSettings.changed().connect(_on_setting)
	_bind_look.call_deferred()
	for id in starting_items:
		equip(id)


# --- queries -------------------------------------------------------------------------

func get_item_id(slot: String) -> String:
	return _items.get(slot, "")


func get_item(slot: String) -> Dictionary:
	if slot == "main_hand" and not _lent.is_empty():
		return _lent
	var id: String = _items.get(slot, "")
	return ItemCatalog.get_item(id) if id != "" else {}


## slot -> item id for everything worn (what the menus and saves want).
func get_all() -> Dictionary:
	return _items.duplicate()


func is_drawn() -> bool:
	return _drawn


## Total armour points from worn pieces.
func total_armor() -> float:
	var total := 0.0
	for slot in ARMOR_SLOTS:
		total += float(get_item(slot).get("stats", {}).get("armor", 0.0))
	return total


## Damage reduction 0..0.8 from armour points (diminishing returns).
func armor_reduction() -> float:
	var a := total_armor()
	return clampf(a / (a + ARMOR_HALF), 0.0, MAX_REDUCTION)


## Summed resistances per damage type, each capped at 0.75.
func resistances() -> Dictionary:
	var out := {}
	for slot in ARMOR_SLOTS:
		var res: Dictionary = get_item(slot).get("resistances", {})
		for k in res:
			out[k] = minf(float(out.get(k, 0.0)) + float(res[k]), 0.75)
	return out


## Movement multiplier from heavy armour (1.0 = no penalty).
func move_speed_multiplier() -> float:
	var m := 1.0
	for slot in ARMOR_SLOTS:
		m += float(get_item(slot).get("stats", {}).get("move_speed", 0.0))
	return clampf(m, 0.75, 1.0)


func total_poise() -> float:
	var p := 0.0
	for slot in ARMOR_SLOTS:
		p += float(get_item(slot).get("stats", {}).get("poise", 0.0))
	return p


func total_weight() -> float:
	var w := 0.0
	for slot in _items:
		w += float(get_item(slot).get("weight", 0.0))
	return w


## The model in the main (or off) hand, and its markers for combat.
func get_weapon_node(slot := "main_hand") -> Node3D:
	return _weapon_nodes.get(slot)


func get_tip(slot := "main_hand") -> Node3D:
	var w := get_weapon_node(slot)
	return w.get_node_or_null("Tip") if w else null


func get_muzzle(slot := "main_hand") -> Node3D:
	var w := get_weapon_node(slot)
	return w.get_node_or_null("Muzzle") if w else null


# --- changing gear -----------------------------------------------------------------------

## Puts an item on. Returns false if the id is unknown or not wearable.
## Two-handed weapons take the off hand too.
func equip(item_id: String) -> bool:
	var it := ItemCatalog.get_item(item_id)
	if it.is_empty():
		push_warning("Equipment: unknown item " + item_id)
		return false
	if it.get("slot", "") in ["main_hand", "off_hand"]:
		give_back()
	var slot: String = it.get("slot", "")
	if slot not in SLOTS:
		return false
	if slot == "off_hand":
		var main := get_item("main_hand")
		if main.get("two_handed", false):
			_clear("main_hand")
	if slot == "main_hand" and it.get("two_handed", false):
		_clear("off_hand")
	_clear(slot)
	_items[slot] = item_id
	_build(slot)
	_after_change(slot)
	return true


var _lent: Dictionary = {}
var _own: Dictionary = {}

## Something in the hand that isn't theirs, nor a thing one can own (PracticeBout's wooden sword): an item like the
## catalogue's, with "made" (a Callable giving its model) and "data" (its WeaponData). What they carry waits meanwhile.
func lend(item: Dictionary) -> void:
	give_back()
	for slot in ["main_hand", "off_hand"]:
		if _items.has(slot):
			_own[slot] = _items[slot]
			_clear(slot)
	_lent = item
	_items["main_hand"] = String(item.id)
	_build("main_hand")
	var c := get_parent().get_node_or_null("Combatant")
	if c:
		c.unequip_offhand()
		c.equip(item.data)


func give_back() -> void:
	if _lent.is_empty():
		return
	_lent = {}
	_clear("main_hand")
	for slot: String in _own:
		_items[slot] = _own[slot]
		_build(slot)
	_own = {}
	_notify_combat("main_hand")


func is_lent() -> bool:
	return not _lent.is_empty()


## What somebody with only a kind of weapon (WeaponData.make) has in hand. Each
## person keeps to one of them. Their numbers in a fight stay those of the kind.
const CARRIED := {
	"dagger": ["rondel_dagger", "parrying_dagger", "skinning_knife"],
	"sword": ["arming_sword", "wardens_shortsword", "climbers_bastard_sword", "cavalry_saber", "butchers_falchion"],
	"greatsword": ["iron_greatsword", "highland_claymore"], "axe": ["woodsmans_hatchet", "bearded_axe", "twinbit_axe"],
	"hammer": ["stone_maul", "iron_maul"], "mace": ["knotted_cudgel", "flanged_mace", "morning_star"],
	"spear": ["hunting_spear", "boar_spear"], "staff": ["apprentice_staff", "gnarled_oak_staff"],
	"wand": ["birch_wand", "bone_wand"], "bow": ["hunters_shortbow", "yew_longbow"], "crossbow": ["light_crossbow"],
	"shield": ["buckler", "painted_roundshield", "heater_shield"],
}
var _show_only := false

## Which one of its kind this person has.
static func carried(kind: String, who: String) -> String:
	var some: Array = CARRIED.get(kind, [])
	return some[posmod((who + kind).hash(), some.size())] if not some.is_empty() else ""


func carry(kind: String) -> void:
	var who := get_parent()
	var id := carried(kind, str(who.get("display_name")) if who else "")
	if who and who.has_meta("who"):      # a rival carries what goes with their level
		for own: String in who.get_meta("who").get("arms", []):
			if ItemCatalog.get_item(own).get("moveset", "") == kind:
				id = own
	if id == "":
		return
	_show_only = true
	equip(id)
	_show_only = false


func unequip(slot: String) -> void:
	if not _items.has(slot):
		return
	_clear(slot)
	_after_change(slot)


func unequip_all() -> void:
	for slot in _items.keys():
		unequip(slot)


## Puts on a full loadout: Array/PackedStringArray of ids or {slot: id}.
func equip_many(items: Variant) -> void:
	var ids := []
	if items is Dictionary:
		ids = (items as Dictionary).values()
	else:
		ids = Array(items)
	for id in ids:
		if str(id) != "":
			equip(str(id))


var _owed := 0.0


func _process(delta: float) -> void:
	_owed += delta
	var p := get_parent()
	if p == null:
		return
	var body_look: Variant = p.get("look")
	if body_look is CharacterLook and not (body_look as CharacterLook).anim_frame:
		return      # the body itself holds still this frame (far off or unseen)
	delta = _owed
	_owed = 0.0
	var c: Node = p.get_node_or_null("Combatant")
	if auto_draw:
		var want := _drawn
		if "in_safe_zone" in p:
			# Outpost: always sheathed, except during an accepted duel (or
			# once the Accord has failed). Beyond: always in hand.
			want = not Combat.arms_away(p)
		_set_drawn(want)
	_aim_weapon(c, delta)
	_face_shield(c, delta)
	_draw_string(c)


## How the weapon wants to point when no blow is turning it, in the world:
##  - carry: out of combat it rests (blades low at the side, great weapons on the
##    shoulder, spears and staves upright, crossbow lowered)
##  - aim: bows, crossbows, wands and staves point where the shot goes while
##    aiming, casting or firing.
## The PoseDriver turns the hand and forearm to it, never the weapon in the fist.
var _aim_w := 0.0
var _carry_w := 0.0
var _rest_basis := Basis.IDENTITY
var _aim_dir_now := Vector3.FORWARD
var _grip_xf: Dictionary = {}   # slot -> plain grip/sheath transform on its bone


## 0..1: how much the out-of-combat rest is applied now.
func carry_weight() -> float:
	return smoothstep(0.0, 1.0, _carry_w)


## 0..1: how much a bow, crossbow, wand or staff is pointed at its target now.
func aim_weight() -> float:
	return smoothstep(0.0, 1.0, _aim_w)


func resting_basis() -> Basis:
	return _rest_basis


## Radians the aim points above the horizon.
func aim_pitch() -> float:
	return asin(clampf(_aim_dir_now.y, -0.95, 0.95)) * smoothstep(0.0, 1.0, _aim_w)


func _aim_weapon(c: Node, delta: float) -> void:
	var model: Node3D = _weapon_nodes.get("main_hand")
	if model == null or not is_instance_valid(model) or not model.is_inside_tree() or not _drawn:
		_aim_w = 0.0
		_carry_w = 0.0
		return
	var type: String = get_item("main_hand").get("weapon_type", "")
	var aimed := type in ["bow", "crossbow", "wand", "staff"]
	var want_aim := 1.0 if c != null and aimed and _is_aiming(c, type) else 0.0
	var want_carry := 1.0 if c == null or (int(c.get("state")) == 0 and want_aim == 0.0 and not (c.has_method("in_combat") and c.in_combat())) else 0.0
	_aim_w = move_toward(_aim_w, want_aim, delta * (9.0 if want_aim > _aim_w else 5.0))
	_carry_w = move_toward(_carry_w, want_carry, delta * (2.5 if want_carry > _carry_w else 7.0))
	if not aimed and _carry_w <= 0.001:
		return
	var p := get_parent() as Node3D
	var fwd := -p.global_basis.z if p else Vector3.FORWARD
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length_squared() > 0.001 else Vector3.FORWARD
	_rest_basis = _carry_basis(type, fwd, 1.0 - carry_weight())
	if _aim_w > 0.001:
		var dir: Vector3 = c.call("_aim_dir", model.global_position) if c.has_method("_aim_dir") else fwd
		if dir.length_squared() > 0.001:
			_aim_dir_now = dir.normalized()
			var aim := Basis.looking_at(_aim_dir_now, Vector3.UP if absf(_aim_dir_now.y) < 0.98 else Vector3.BACK)
			if type in ["wand", "staff"]:
				aim = _point(_aim_dir_now, Vector3.DOWN)     # tip toward the target
			if type == "staff":      # leads with its head but stays half upright: a caster, not a lancer
				aim = _rest_basis.slerp(aim, 0.6)
			_rest_basis = _rest_basis.slerp(aim, smoothstep(0.0, 1.0, _aim_w)).orthonormalized()


## Hands the bow's string to the drawing hand while an arrow is drawn.
func _draw_string(c: Node) -> void:
	if c == null or int(c.get("state")) != 3 or not _drawn or _look == null:   # Combatant.State.DRAW
		return
	var model: Node3D = _weapon_nodes.get("main_hand")
	if model == null or not is_instance_valid(model) or not model.is_inside_tree():
		return
	var string := model.get_node_or_null("BowString") as BowString
	if string:
		string.draw_with(c, _look.get_slot("hand_r"))


## While blocking, the shield stands upright in front of the arm with its face
## to the enemy. The raised forearm alone would turn its inside outward.
var _shield_w := 0.0

func _face_shield(c: Node, delta: float) -> void:
	var model: Node3D = _weapon_nodes.get("off_hand")
	if model == null or not is_instance_valid(model) or not model.is_inside_tree() or not _drawn \
			or _tucked == "off_hand" or get_item("off_hand").get("weapon_type", "") != "shield":
		_shield_w = 0.0
		return
	var blocking := c != null and int(c.get("state")) == 5   # Combatant.State.BLOCK
	if not blocking and _shield_w <= 0.0:
		return
	_shield_w = move_toward(_shield_w, 1.0 if blocking else 0.0, delta * (10.0 if blocking else 6.0))
	var grip: Transform3D = _grip_xf.get("off_hand", model.transform)
	model.transform = grip
	if _shield_w <= 0.0:
		return
	var p := get_parent() as Node3D
	var hand := model.get_parent() as Node3D
	if p == null or hand == null:
		return
	var fwd := -p.global_basis.z
	fwd.y = 0.0
	if fwd.length_squared() < 0.001:
		return
	fwd = fwd.normalized()
	var size := model.global_basis.get_scale()
	var k := smoothstep(0.0, 1.0, _shield_w)
	# The top leans back a little; big shields hang lower so the eyes stay clear.
	var up := (Vector3.UP - fwd * 0.12).normalized()
	var big: float = clampf(float(get_item("off_hand").get("weight", 4.0)) / 8.0, 0.0, 1.0)
	var at := hand.global_position + fwd * 0.07 - Vector3.UP * lerpf(-0.07, 0.36, big)
	var b := model.global_basis.orthonormalized().slerp(Basis.looking_at(fwd, up), k)
	model.global_transform = Transform3D(b.scaled(size), model.global_position.lerp(at, k))


## The resting angle for a weapon type, in world space. fwd is the body's facing,
## ready 0..1 how far it is from strolling to being on guard.
static func _carry_basis(type: String, fwd: Vector3, ready := 0.0) -> Basis:
	match type:
		"spear", "halberd", "staff":
			return _point(Vector3.UP + fwd * lerpf(0.1, 0.28, ready), fwd)
		"wand":
			return _point(fwd * 0.9 + Vector3.UP * lerpf(-0.35, 0.7, ready), Vector3.DOWN + fwd * 0.3)
		"bow":      # slanting past the leg, the lower limb out to the side, clear of skirt and cloak; on guard it comes up
			var right := fwd.cross(Vector3.UP)
			var along := (fwd + Vector3.UP * lerpf(0.95, 1.6, ready) + right * lerpf(0.42, 0.0, ready)).normalized()
			var shot := (fwd * lerpf(0.5, 1.0, ready) + (Vector3.DOWN * 0.4 - right * 0.75) * (1.0 - ready)).normalized()
			shot = (shot - along * shot.dot(along)).normalized()
			return Basis(along.cross(-shot).normalized(), along, -shot)
		"crossbow":
			return Basis.looking_at(fwd * 0.8 + Vector3.DOWN * lerpf(0.5, 0.15, ready), Vector3.UP)
		"greatsword", "greatblade", "greataxe", "maul":      # laid back over the shoulder
			return _point(Vector3.UP * 0.52 - fwd * 0.85, Vector3.UP + fwd)
	return _point(fwd * 0.8 + Vector3.DOWN * 0.6, Vector3.DOWN + fwd)


## Blade (+Y) along `way`, edge (+X) leaning toward `edge`.
static func _point(way: Vector3, edge: Vector3) -> Basis:
	var y := way.normalized()
	var x := edge - y * edge.dot(y)
	if x.length_squared() < 1e-5:
		x = Vector3.UP.cross(y)
	x = x.normalized()
	return Basis(x, y, x.cross(y))


static func _is_aiming(c: Node, type: String) -> bool:
	var st: int = int(c.get("state"))
	# Combatant.State: IDLE 0, ATTACK 1, CAST 2, DRAW 3, RELOAD 4, BLOCK 5, DODGE 6, STAGGER 7, YIELD 8, DEAD 9
	if st in [6, 7, 8, 9]:
		return false
	var aiming_rmb: bool = bool(c.get("want_block")) and c.has_method("uses_aim") and c.uses_aim()
	match type:
		"bow":
			return st == 3 or st == 1 or aiming_rmb
		"crossbow":
			return st == 1 or aiming_rmb or (st == 0 and c.has_method("in_combat") and c.in_combat())
		_:
			if st == 2:
				var m: Dictionary = c.get("_move")
				return str(m.get("spell", "bolt")) != "nova"
			return aiming_rmb


## Weapon in hand (true) or sheathed on the back or hip (false).
## Taking manual control turns auto_draw off.
func set_drawn(value: bool) -> void:
	auto_draw = false
	_set_drawn(value)


func _set_drawn(value: bool) -> void:
	if value == _drawn:
		return
	_drawn = value
	for slot in ["main_hand", "off_hand"]:
		if _weapon_nodes.has(slot):
			_place_weapon(slot)
	if not _ready_ids.is_empty():
		_hang_ready()
	if not _weapon_nodes.is_empty() and get_parent() is Node3D and is_inside_tree():
		CombatSounds.play("draw" if _drawn else "sheathe", (get_parent() as Node3D).global_position + Vector3(0, 1.0, 0),
				{"weapon_type": get_item("main_hand").get("weapon_type", "")})
		var c := get_parent().get_node_or_null("Combatant")
		if _drawn and c:
			c.on_weapon_swap()
	drawn_changed.emit(_drawn)


## A random tier-appropriate loadout (NPC stand-ins, loot tests).
static func random_loadout(tier: int, rng: RandomNumberGenerator = null) -> PackedStringArray:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var out := PackedStringArray()
	var weapons := ItemCatalog.ids_where("kind", "weapon")
	var pool := PackedStringArray()
	for id in weapons:
		var it := ItemCatalog.get_item(id)
		if int(it.tier) <= tier and it.slot == "main_hand" and not it.get("hidden", false):
			pool.append(id)
	if not pool.is_empty():
		out.append(pool[rng.randi_range(0, pool.size() - 1)])
	var sets := []
	for s in ItemCatalog.ARMOR_SETS:
		if int(s.tier) <= tier and not s.get("hidden", false):
			sets.append(s.id)
	if not sets.is_empty():
		var set_id: String = sets[rng.randi_range(0, sets.size() - 1)]
		for slot in ARMOR_SLOTS:
			if rng.randf() < 0.75:
				out.append("%s_%s" % [set_id, slot])
	return out


## The outpost with its cave, not the climb nor the land beyond.
static func in_outpost(who: Node) -> bool:
	var n := who   # the scene they stand in (current_scene may still be the loading screen)
	while n.get_parent() and n.get_parent() != who.get_tree().root:
		n = n.get_parent()
	return n.scene_file_path == "res://scenes/main.tscn"


## Noah's rule of the outpost: everyone goes bareheaded there, the player too (setting "bare_heads").
## Only the look: the helm stays equipped and protects. Masks and visors stay off the townspeople even
## with the setting off, unless the story needs one (meta "story_mask"). In a duel all helms are on.
func bareheaded() -> bool:
	var who := get_parent()
	if not _items.has("head") or helm_called or not who.is_inside_tree() or who.has_meta("story_mask") or not in_outpost(who):
		return false
	return bool(GameSettings.get_value("bare_heads")) \
			or (who.get("_is_npc") == true and ArmorBuilder.covers_face(_items.head))


var helm_called := false      # a duel: helms on, also in the outpost


func call_helm(on: bool) -> void:
	helm_called = on
	refresh_helm()


func refresh_helm() -> void:
	if not _items.has("head") or _look == null or not is_instance_valid(_look):
		return
	if bareheaded() == not _armor_nodes.has("head"):
		return
	_free_visual("head")
	_build("head")
	_update_cloak()
	helm_changed.emit()


func _on_setting(key: String, _value: Variant) -> void:
	if key != "bare_heads" or not _items.has("head"):
		return
	if get_parent().get("_is_npc") == true:      # not the whole town in one frame
		for i in 1 + get_instance_id() % 20:
			await get_tree().process_frame
			if not is_inside_tree():
				return
	refresh_helm()


# --- internals ---------------------------------------------------------------------------------

func _bind_look() -> void:
	var p := get_parent()
	if p == null:
		return
	var look: CharacterLook = p.get("look") if "look" in p else null
	if look == null:
		look = p.get_node_or_null("Look") as CharacterLook
	if look == null:
		for c in p.get_children():
			if c is CharacterLook:
				look = c
	if look == null:
		# The body may not exist yet (Adventurer builds it in _ready).
		get_tree().process_frame.connect(_bind_look, CONNECT_ONE_SHOT)
		return
	_look = look
	if not _look.rebuilt.is_connected(_rebuild_all):
		_look.rebuilt.connect(_rebuild_all)
	_rebuild_all()


func _rebuild_all() -> void:
	for slot in _items:
		_free_visual(slot)
		_build(slot)
	_update_cloak()
	for place: String in _stowed:      # they hung on the old body
		for n: Variant in _stowed[place].nodes:
			if is_instance_valid(n):
				(n as Node).queue_free()
	_stowed.clear()
	_hang_ready()


func _clear(slot: String) -> void:
	_free_visual(slot)
	_items.erase(slot)


func _free_visual(slot: String) -> void:
	for n in _armor_nodes.get(slot, []):
		if is_instance_valid(n):
			n.hide()      # or FarFolk, looking before this frame is over, still counts it as worn
			n.queue_free()
	_armor_nodes.erase(slot)
	var w: Node3D = _weapon_nodes.get(slot)
	if is_instance_valid(w):
		w.queue_free()
	_weapon_nodes.erase(slot)
	if is_instance_valid(_scabbards.get(slot)):
		(_scabbards[slot] as Node3D).queue_free()
	_scabbards.erase(slot)


func _build(slot: String) -> void:
	if _look == null or not is_instance_valid(_look):
		return
	var it := get_item(slot)
	if it.is_empty():
		return
	if slot == "head" and bareheaded():
		return
	if it.kind == "armor":
		var nodes: Array[Node3D] = ArmorBuilder.build(it, _look)
		_armor_nodes[slot] = nodes
	elif it.kind == "weapon":
		var model: Node3D = it.made.call() if it.has("made") else WeaponBuilder.build(it)
		model.name = "Weapon_" + slot
		_weapon_nodes[slot] = model
		if it.get("weapon_type", "") in HIP_BLADES and not it.has("made") and _look.get_slot("hip"):
			var sheath := WeaponBuilder.scabbard(it)
			sheath.name = "Scabbard_" + slot
			sheath.transform = hip_carry(slot == "off_hand", _look.full_skirt())
			_look.get_slot("hip").add_child(sheath)
			_scabbards[slot] = sheath
		_place_weapon(slot)


func _after_change(slot: String) -> void:
	if slot in ["chest", "legs"] and not _drawn:
		for w: String in _weapon_nodes:
			_place_weapon(w)
	_update_cloak()
	if not _ready_ids.is_empty():
		_hang_ready()
	_notify_combat(slot)
	equipment_changed.emit(slot, _items.get(slot, ""))


func _update_cloak() -> void:
	if _look and is_instance_valid(_look):
		_look.set_cloak_visible(not _items.has("chest") and (_look.garb == "" or _look.cloak_cut != ""))     # work clothes go without
		var helm := get_item("head") if not bareheaded() else {}
		var worn := str(helm.get("set", ""))
		_look.crown_band = float(ArmorBuilder.CROWNS.get(worn, 0.0))
		_look.open_faced = worn in ArmorBuilder.OPEN_FACED
		_look.hat_brim = float(ArmorBuilder.HATS.get(worn, 0.0))
		for slot: String in ARMOR_SLOTS:
			if slot == "head":
				_look.set_covered(slot, (not helm.is_empty() or _look.cloak_cut != "") and not ArmorBuilder.keeps_hair(helm))
			else:
				_look.set_covered(slot, _items.has(slot))


## Hand-space grip shared by bows and crossbows: model +Y (up) across the
## fist (hand -Z, the thumb side), model -Z (the shot) along the forearm
## (hand -Y). Melee weapons follow the CombatMoves rule: blade along hand -Z.
const FOREARM_LINE := Basis(Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0))
## A crossbow's stock runs halfway between the fingers and the thumb, its right side
## in the palm.
const STOCK_LINE := Basis(Vector3(1, 0, 0), Vector3(0, 0.695, -0.719), Vector3(0, 0.719, 0.695))
## How a haft lies across a closed fist, in the hand's frame: out at the thumb
## and a little toward the fingertips, from the heel of the hand to the forefinger.
const HAFT := Vector3(0.0, -0.4695, -0.8829)
## Blades made to thrust lie more along the arm.
const HAFT_POINT := Vector3(0.0, -0.6, -0.8)
const HandGrip := preload("res://scripts/characters/anim/hand_grip.gd")
const GRIPS := preload("res://scripts/items/weapons/grip_table.gd")


## Half the thickness of the handle at the main and the second hand, in metres.
static func thickness(it: Dictionary) -> Vector2:
	var type := str(it.get("weapon_type", ""))
	return GRIPS.R.get(WeaponBuilder.design_id(str(it.get("base_id", it.get("id", ""))), type), Vector2(0.017, 0.017))

const HIP_BLADES := ["dagger", "shortsword", "longsword", "saber", "rapier", "falchion"]


## Left hip, hilt forward for a cross draw, blade swept back past the thigh.
## A second blade hangs the same way on the right.
## Over a full skirt it lies along the skirt's slope instead of under its edge.
static func hip_carry(right := false, full_skirt := false) -> Transform3D:
	var s := -1.0 if right else 1.0
	if full_skirt:
		return Transform3D(_aim(Vector3(-0.32 * s, -0.86, 0.36), Vector3(0, 0.36, -0.93)), Vector3(-0.21 * s, 0.0, 0.01))
	return Transform3D(_aim(Vector3(0.22 * s, -0.82, 0.55), Vector3(0, 0.4, -0.9)), Vector3(-0.235 * s, 0.02, -0.04))


var _tucked := ""      # the slot whose weapon hangs at its rest place though the other is drawn


## Frees a hand for a moment (Sip): what it held goes to the back or the belt, and comes again.
func tuck(slot: String, on: bool) -> void:
	_tucked = slot if on else ""
	_place_weapon(slot)


## Where each weapon type hangs when sheathed and how it sits in the hand.
func _place_weapon(slot: String) -> void:
	var model: Node3D = _weapon_nodes.get(slot)
	if model == null or _look == null:
		return
	var it := get_item(slot)
	var type: String = it.get("weapon_type", "")
	var bone_name := ""
	var xf := Transform3D.IDENTITY
	if _drawn and slot != _tucked:
		# In the fist: the haft lies in the palm, not through the hand, and the edge
		# is on the knuckles' side.
		var thick := thickness(it)
		var knuckle: float = _look.hand_grip().knuckle if _look.hand_grip() else 0.075
		if slot == "main_hand":
			_look.set_meta(&"grip_r", thick)
		match type:
			"shield":
				bone_name = "hand_l"
				# Strapped to the forearm's outer side, clear of hip and thigh.
				var big: float = clampf(float(it.get("weight", 4.0)) / 8.0, 0.0, 1.0)
				xf = Transform3D(Basis(), Vector3(-0.07 - 0.11 * big, -0.065, -0.12 * big))
			"bow":
				bone_name = "hand_l"
				# Limbs across the fist (hand -Z), the shot along the forearm (hand -Y).
				xf = Transform3D(FOREARM_LINE, HandGrip.seat("l", thick.x, knuckle))
			"crossbow":
				bone_name = "hand_r"
				xf = Transform3D(STOCK_LINE, HandGrip.seat("r", thick.x, knuckle))
			_:
				var s := "r" if slot == "main_hand" else "l"
				bone_name = "hand_" + s
				xf = Transform3D(_aim(HAFT_POINT if type in ["dagger", "rapier"] else HAFT, Vector3(0, -1, 0)), HandGrip.seat(s, thick.x, knuckle))
	else:
		var rest := _rest_place(it, slot == "off_hand")
		bone_name = rest[0]
		xf = rest[1]
		if is_instance_valid(_scabbards.get(slot)):
			_scabbards[slot].transform = xf
	var bone := _look.get_slot(bone_name)
	if bone == null:
		return
	if model.get_parent() != bone:
		if model.get_parent():
			model.get_parent().remove_child(model)
		bone.add_child(model)
	model.transform = xf
	_grip_xf[slot] = xf


## Where a weapon hangs while it is not in hand: [bone, transform on it].
func _rest_place(it: Dictionary, off := false) -> Array:
	var type: String = it.get("weapon_type", "")
	var bone_name := ""
	var xf := Transform3D.IDENTITY
	var back := 0.19
	# Without a cloak in between, a slung weapon lies close to the back, its
	# head end a little out over the coat's flare.
	var bare := _items.has("chest")
	var slung := _aim(Vector3(-0.55, -0.83, 0.1 if bare else 0.0), Vector3(0.83, -0.55, 0.0))
	match type:
		"shield":
			bone_name = "back"
			xf = Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0.04, back + 0.05))
		"dagger", "shortsword", "longsword", "saber", "rapier", "falchion":
			bone_name = "hip"
			xf = hip_carry(off, _look.full_skirt())
		"axe", "hammer", "mace":
			# Slung flat across the back, haft over the right shoulder: on the
			# hip the head swung through the leg.
			bone_name = "back"
			xf = Transform3D(slung, Vector3(0.17, 0.3, back + (-0.055 if bare else 0.0)))
		"wand":
			bone_name = "hip"
			xf = Transform3D(_aim(Vector3(-0.1, -0.95, 0.2), Vector3(0, 0, -1)), Vector3(0.225, 0.02, 0.03))
		"greatsword", "greatblade", "greataxe", "maul":
			bone_name = "back"
			xf = Transform3D(slung, Vector3(0.16, 0.32, back + (-0.03 if bare else 0.03)))
		"crossbow":
			bone_name = "back"
			# Flat on the back: stock up by the shoulder, prod down at the waist.
			xf = Transform3D(Basis(Vector3.BACK, 0.35) * Basis(Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)), Vector3(0.02, 0.0, back + 0.07))
		"bow":
			bone_name = "back"
			xf = Transform3D(_aim(Vector3(0.6, 0.8, 0.0), Vector3(0, 0, 1)), Vector3(0, 0.05, back + 0.02))
		_:  # spears, halberds, staves
			bone_name = "back"
			xf = Transform3D(_aim(Vector3(-0.38, 0.93, 0.0), Vector3(0, 0, -1)), Vector3(0.12, -0.3, back + (0.0 if bare else 0.03)))
	return [bone_name, xf]


# --- weapons kept ready ------------------------------------------------------------------

var _ready_ids: Array = []        # what waits in the other weapon slots, next one first
var _stowed: Dictionary = {}      # "back" / "hip" -> {"id", "nodes"}


## Hangs the weapons of the other weapon slots (PlayerData.weapon_sets) where
## there is room for them: one on the back, one on the hip, and none where the
## weapon or shield in use hangs itself.
func set_ready_weapons(ids: Array) -> void:
	_ready_ids = ids.duplicate()
	_hang_ready()


func _hang_ready() -> void:
	var want := {}
	if _look and is_instance_valid(_look):
		var taken := {}
		for slot: String in ["main_hand", "off_hand"]:
			var it := get_item(slot)
			if it.is_empty():
				continue
			var place: String = _rest_place(it, slot == "off_hand")[0]
			# In the hand it leaves the back free; a blade's scabbard stays on the hip.
			if not _drawn or (place == "hip" and slot == "main_hand"):
				taken[place] = true
		for id: String in _ready_ids:
			var it := ItemCatalog.get_item(id)
			if it.is_empty():
				continue
			var rest := _rest_place(it)
			if rest[0] != "" and not taken.has(rest[0]):
				taken[rest[0]] = true
				want[rest[0]] = [id, rest[1]]
	for place: String in _stowed.keys():
		if not want.has(place) or want[place][0] != _stowed[place].id or not is_instance_valid(_stowed[place].nodes[0]):
			for n: Variant in _stowed[place].nodes:
				if is_instance_valid(n):
					(n as Node).queue_free()
			_stowed.erase(place)
	for place: String in want:
		if not _stowed.has(place):
			var bone := _look.get_slot(place)
			if bone == null:
				continue
			var it := ItemCatalog.get_item(want[place][0])
			var nodes: Array = [WeaponBuilder.build(it)]
			if it.get("weapon_type", "") in HIP_BLADES:
				nodes.append(WeaponBuilder.scabbard(it))
			for n: Node3D in nodes:
				n.name = "Ready_%s_%d" % [place, nodes.find(n)]
				bone.add_child(n)
			_stowed[place] = {"id": want[place][0], "nodes": nodes}
		for n: Node3D in _stowed[place].nodes:
			n.transform = want[place][1]


## A basis whose +Y points along y_dir. hint says where +X (the edge, or
## for shields the outward face) should lean. With z_hint, hint is used for -Z.
static func _aim(y_dir: Vector3, hint: Vector3, z_hint := false) -> Basis:
	var y := y_dir.normalized()
	var x: Vector3
	if z_hint:
		# Make -Z follow hint: z = -hint, x = y cross z.
		var z0 := -hint
		z0 = (z0 - y * z0.dot(y)).normalized()
		x = y.cross(z0).normalized()
		return Basis(x, y, x.cross(y).normalized())
	else:
		x = hint
	x = (x - y * x.dot(y)).normalized()
	var z := x.cross(y).normalized()
	return Basis(x, y, z)


func _notify_combat(slot: String) -> void:
	var p := get_parent()
	if p == null or _show_only:
		return
	if slot in ["main_hand", "off_hand"]:
		var combatant := p.get_node_or_null("Combatant")
		if combatant and combatant.has_method("equip"):
			# Empty main hand -> equip(null), combat gives fists.
			var id := get_item_id("main_hand")
			var wd: Resource = ItemCatalog.weapon_data(id) if id != "" else null
			if wd != null or id == "":
				combatant.call("equip", wd)
			# Shields go to the off hand on combat's side.
			var off := get_item_id("off_hand")
			if off != "":
				var swd := ItemCatalog.weapon_data(off)
				if swd:
					combatant.call("equip", swd)
			elif combatant.has_method("unequip_offhand"):
				combatant.call("unequip_offhand")
	var health: Node = null
	var combat_cls := _global_class("Combat")
	if combat_cls and combat_cls.has_method("health_of"):
		health = combat_cls.call("health_of", p)
	if health == null:
		health = p.get_node_or_null("Health")
	if health:
		if "armor" in health:
			health.set("armor", armor_reduction())
		if "resistances" in health:
			var res := resistances()
			var cur = health.get("resistances")
			if cur is Dictionary:
				# Keep keys other systems set (buffs), overwrite ours.
				for k in ["slash", "blunt", "pierce", "magic", "fire", "frost", "shadow"]:
					cur[k] = res.get(k, 0.0)
				health.set("resistances", cur)
			else:
				health.set("resistances", res)


static var _classes := {}      # name -> script: asking for the whole list takes long


static func _global_class(cls: String) -> Script:
	if not _classes.has(cls):
		_classes[cls] = null
		for c in ProjectSettings.get_global_class_list():
			if c["class"] == cls:
				_classes[cls] = load(c["path"])
				break
	return _classes[cls]
