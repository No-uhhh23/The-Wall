class_name Sip
extends Node
## Eating and drinking what heals or gives mana, for the quick slot's key and the bag alike: the free hand takes the flask from the
## belt and brings it to the mouth, the swallow (TAKES) is where the thing is used up and health starts to flow back.
## Meanwhile you walk, and don't strike. A roll or a raised guard before the swallow breaks it off, and nothing is lost;
## a blow doesn't break it. PoseDriver moves the hand (_sip_layer), Combatant asks holds() before it does anything.
##
##   Sip.of(body).take(&"minor_tonic")   -> "" when it begins, or why it doesn't

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const Bottles := preload("res://scripts/alchemy/bottles.gd")
const HandGrip := preload("res://scripts/characters/anim/hand_grip.gd")

signal swallowed(id: StringName, amount: float)

const OUT := 0.14            # the flask leaves the belt
const TAKES := 0.68          # the swallow
const DOWN := 0.8            # the hand sinks again
const ENDS := 1.05
const FLOWS := 0.6           # seconds in which the health comes back
const EVERY := 3.0           # from one to the next
const WAITS := 2.0           # so long a press in the middle of a blow or a roll is remembered
const WARM := Color(0.5, 0.34, 0.17)
const COOL := Color(0.17, 0.32, 0.55)
const EATEN := ["bread", "bundle", "fish", "meat", "mushroom", "fruit"]
## Food and drink of the towns beyond that has no picture of its own.
const TOWN := {
	&"cold_eel": ["bundle", "#6a7a5a", "#e8dcc0"], &"moss_cake": ["bread", "#5f7a3a", "#a8b87a"],
	&"wakebread": ["bread", "#4a3020", "#8a6a48"], &"ships_biscuit": ["bread", "#c8a870", "#e8d8a8"],
	&"night_catch": ["bundle", "#3a4a6a", "#c8d0e0"], &"standing_stew": ["jar", "#8a4a2a", "#e8dcc0"],
	&"ember_honey": ["jar", "#e07a28", "#e8dcc0"], &"tide_broth": ["jar", "#4a8a9a", "#e8dcc0"],
}

var body: Node3D
var combatant: Combatant
var id: StringName            # what is being taken; empty when nothing is
var t := 0.0
var eaten := false            # food, not drink
var side := "l"               # the hand that does it
var thing: Node3D
var lip := 0.09               # from the middle of the fist to the rim of the flask

var _waiting := false         # asked for in the middle of a blow
var _guard_was := false       # the guard was up when it was asked for: that one doesn't break it
var _next_at := 0
var _flow := 0.0              # health still on its way
var _flow_rate := 0.0
var _mana_flow := 0.0         # mana still on its way
var gave_mana := 0.0          # what the last swallow gave (for whoever hears `swallowed`)
var _sounded := 0
var _tucked := false          # what that hand carried hangs at its rest place meanwhile


static func of(b: Node3D) -> Sip:
	if b == null:
		return null
	var s := b.get_node_or_null("Sip") as Sip
	if s == null:
		s = Sip.new()
		s.name = "Sip"
		s.body = b
		s.combatant = b.get_node_or_null("Combatant") as Combatant
		b.add_child(s)
	return s


func _ready() -> void:
	set_physics_process(false)
	if combatant:
		combatant.sip = self
	var h := Combat.health_of(body)
	if h:
		h.died.connect(func(_k: Node) -> void:
			_flow = 0.0
			_mana_flow = 0.0
			put_away())


## Seconds until the next one, 0 when ready.
func wait_left() -> float:
	return maxf((_next_at - Combat.now_msec()) / 1000.0, 0.0)


func busy() -> bool:
	return id != &""


## Asked for, and the running blow or roll is not over yet.
func waiting() -> bool:
	return id != &"" and _waiting


## Is the hand still on its way to the swallow?
func before_swallow() -> bool:
	return id != &"" and t < TAKES


## Why this one would be wasted now, or "".
func no_need(item_id: StringName) -> String:
	var st: Dictionary = PlayerData.item(item_id).stats
	var h := Combat.health_of(body)
	if float(st.get("heal", 0)) > 0.0:
		return "You are not hurt." if h and h.max_health - h.health < 1.0 else ""
	var missing := combatant.max_mana - combatant.mana if combatant else INF
	return "Your mana is full." if missing < 1.0 else "Your mana is almost full." if missing < 10.0 else ""      # it comes back by itself, 10 a second


func take(item_id: StringName) -> String:
	if Combat.is_dead(body):
		return "Too late for that."
	if busy():
		return "One at a time."
	if wait_left() > 0.0:
		return "Ready again in %d s." % ceili(wait_left())
	id = item_id
	t = 0.0
	_sounded = 0
	_waiting = true
	set_physics_process(true)
	return ""


## Asked every tick the hero could act: true while the act has the hands. A roll or a new guard before the swallow
## breaks it off; after the swallow nothing is held up any more.
func holds(wants_roll: bool, wants_guard: bool) -> bool:
	if id == &"" or _waiting:
		return false
	if t >= TAKES + 0.08:
		if wants_roll or wants_guard:
			put_away()
		return false
	_guard_was = _guard_was and wants_guard
	if wants_roll or (wants_guard and not _guard_was):
		put_away()
		return false
	return true


## The flask goes back to the belt. Before the swallow nothing has been used up.
func put_away() -> void:
	if id != &"" and not _waiting and t < TAKES:
		_next_at = 0
	id = &""
	_waiting = false
	if is_instance_valid(thing):
		thing.queue_free()
	thing = null
	if _tucked:
		_tucked = false
		var eq := body.get_node_or_null("Equipment") as Equipment
		if eq:
			eq.tuck("off_hand", false)
	if _flow <= 0.0 and _mana_flow <= 0.0:
		set_physics_process(false)


func _physics_process(delta: float) -> void:
	if _flow > 0.0:
		var part := minf(_flow_rate * delta, _flow)
		_flow -= part
		var h := Combat.health_of(body)
		if h:
			h.heal(part, _flow <= 0.0)
	if _mana_flow > 0.0:
		var some := minf(delta / FLOWS * gave_mana, _mana_flow)
		_mana_flow -= some
		if combatant:
			combatant.mana = minf(combatant.mana + some, combatant.max_mana)
	if id == &"":
		if _flow <= 0.0 and _mana_flow <= 0.0:
			set_physics_process(false)
		return
	t += delta
	if _waiting:
		if combatant == null or combatant.state in [Combatant.State.IDLE, Combatant.State.BLOCK]:
			_begin()
		elif t > WAITS:
			put_away()
			if Combat.is_local_player(body):
				UiSfx.play("deny")       # never dropped without a word
		return
	if t >= OUT and thing == null and t < DOWN:
		_take_out()
	if eaten:
		if _sounded == 0 and t >= 0.42:
			_sound("bite", -5.0)
	elif _sounded == 0 and t >= OUT:
		_sound("uncork", -9.0)
	if _sounded <= 1 and t >= TAKES - 0.06:
		_sounded = 1
		_sound("bite" if eaten else "swallow", -4.0)
	if t >= TAKES and t - delta < TAKES:
		_swallow()
	if t >= ENDS:
		put_away()


func _begin() -> void:
	_waiting = false
	t = 0.0
	_next_at = Combat.now_msec() + int(EVERY * 1000.0)
	var shape: Array = _shape(id)
	eaten = String(shape[0]) in EATEN
	_guard_was = combatant != null and combatant.want_block
	if combatant and combatant.state == Combatant.State.BLOCK:
		combatant._set_state(Combatant.State.IDLE)
	var eq := body.get_node_or_null("Equipment") as Equipment
	side = "l"
	if eq and eq.is_drawn() and eq.get_weapon_node("off_hand"):      # a shield goes to the back, a blade to the belt
		_tucked = true
		eq.tuck("off_hand", true)
	if eq and eq.is_drawn():
		var main := eq.get_weapon_node("main_hand")
		if main and str(main.get_meta("weapon_type", "")) == "bow":
			side = "r"


func _take_out() -> void:
	var look = body.get("look")
	if look == null or not look.has_method("get_slot") or look.get_slot("hand_" + side) == null:
		return
	thing = _model(id)
	var box := LootModels.bounds(thing)
	var tall := maxf(box.size.y, 0.01)
	var wide := maxf(box.size.x, box.size.z)
	var size := 0.15 / maxf(tall, wide) if eaten else minf(0.18 / tall, 0.1 / wide)
	thing.scale = Vector3.ONE * size
	var hand: Node3D = look.get_slot("hand_" + side)
	var up := Equipment.HAFT.normalized()
	var out := (Vector3.UP - up * up.y).normalized()
	var hold := Node3D.new()
	hold.name = "SipHold"
	hold.transform = Transform3D(Basis(out.cross(up).normalized(), up, out).orthonormalized(), HandGrip.seat(side, 0.03, 0.075))
	lip = (tall * 0.6) * size
	thing.position = -(box.position + Vector3(box.size.x * 0.5, tall * (0.4 if not eaten else 0.2), box.size.z * 0.5)) * size
	hold.add_child(thing)
	hand.add_child(hold)
	hold.set_meta(&"at", hold.position)
	thing = hold


func _swallow() -> void:
	var at := -1
	for i in PlayerData.bag.size():
		if StringName(str(PlayerData.bag[i].id)) == id:
			at = i
			break
	if at < 0:
		return
	gave_mana = float(PlayerData.item(id).stats.get("mana", 0)) if combatant else 0.0
	if gave_mana > 0.0:
		gave_mana = minf(gave_mana, combatant.max_mana - combatant.mana)
		_mana_flow = gave_mana
		_glow(COOL)
	var amount := PlayerData.use_up(at)
	var h := Combat.health_of(body)
	if h and amount > 0.0:
		_flow = minf(amount, h.max_health)
		_flow_rate = _flow / FLOWS
		_glow(WARM)
	swallowed.emit(id, minf(amount, h.max_health - h.health) if h else 0.0)


func _glow(tint: Color) -> void:
	if not body.is_inside_tree() or DisplayServer.get_name() == "headless":
		return
	SkillFx.aura(body, tint, 1.0, 0.7, true, 0.0)


func _sound(what: String, db: float) -> void:
	_sounded += 1
	CombatSounds.play(what, body.global_position + Vector3(0, 1.5, 0), {"volume_db": db})


static func _shape(item_id: StringName) -> Array:
	if TOWN.has(item_id):
		return TOWN[item_id]
	return LootCatalog.art_of(item_id, PlayerData.item(item_id))


static var _warmed := {}

## Shapes what is in the pack ahead of time, a piece a frame: Lily's bottles take 10 to 17 ms the first time.
static func warm(b: Node) -> void:
	for e in PlayerData.bag.duplicate():
		if Bottles.Items.RECIPES.has(str(e.id)) and not _warmed.has(str(e.id)):
			_warmed[str(e.id)] = true
			await Pace.rest("sip: " + str(e.id))
			if not is_instance_valid(b) or not b.is_inside_tree():
				return
			_model(StringName(str(e.id))).free()


## Everything that heals or gives mana and is no bottle of Lily's.
static func eatables() -> Array:
	return TOWN.keys() + [&"marsh_glow", &"hearthbread", &"minor_tonic", &"greater_tonic", &"minor_mana_vial", &"greater_mana_vial", &"trail_rations"] \
			+ LootCatalog.ITEMS.keys().filter(func(id: StringName) -> bool: return float(LootCatalog.get_item(id).get("stats", {}).get("heal", 0)) > 0.0)


static func _model(item_id: StringName) -> Node3D:
	if Bottles.Items.RECIPES.has(str(item_id)):
		return Bottles.make(str(item_id), 1, 0.7, false)
	return LootModels.build(item_id, true)      # the cork is out; baked: tests/loot_bake.gd makes everything on eatables()
