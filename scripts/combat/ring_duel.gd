class_name RingDuel
extends Node
## A duel in the outpost, as Noah wants it (Dec 31): once it is accepted, both stand on the two round floors of the Duel
## Ring, facing each other, helms on; you choose a weapon from what you carry; people come in to watch; then it is an
## ordinary duel (Combat.start_duel). Combat.answer sends every duel of yours in the outpost here. The land beyond, the
## practice bout and duels of the story start on the spot as before.
## Afterwards the crowd goes its way, whoever you fought walks out and goes home, and you hold what you held before.

const Crowd := preload("res://scripts/combat/ring_crowd.gd")
const Pick := preload("res://scripts/ui/weapon_pick.gd")
const CIRCLE := 5.4            # from the middle to each floor (places/duel_ring.gd)
const DARK := 0.18             # seconds down
const LIGHT := 0.4             # and up again
const STAYS := 5.0             # after the last blow, before anybody goes

static var _now: RingDuel

var you: Adventurer
var foe: Adventurer
var offer := {}
var ring: Vector3
var crowd: Node
var _pick: CanvasLayer
var _home: Vector3
var _home_yaw := 0.0
var _hosts: Node
var _paused: Array[Node] = []
var _hands := {}               # what you held, and in which weapon slot
var _set := 0
var _d := {}                   # the duel itself, while it is fought
var _over := false


## Is this somebody a ring duel has brought here? Whoever looks after them lets them be until it is over.
static func holds(who: Variant) -> bool:
	return is_instance_valid(_now) and is_instance_valid(who) and (who == _now.you or who == _now.foe or _now.crowd != null and _now.crowd.has(who))


## From the word given to the last blow.
static func busy() -> bool:
	return is_instance_valid(_now) and not _now._over


## Takes the duel to the ring. False where there is none: then it is fought where they stand.
static func begin(challenger: Node3D, target: Node3D, reclaim: bool) -> bool:
	var me := challenger if Combat.is_local_player(challenger) else target
	if busy() or not Combat.is_local_player(me) or not challenger is Adventurer or not target is Adventurer \
			or not Equipment.in_outpost(me) or not Combat.in_safe_zone(me):
		return false
	var hosts := me.get_parent().get_node_or_null("OutpostHosts")
	if hosts == null or hosts.intro_active:
		return false
	var at := Vector3.INF
	for n in me.get_tree().get_nodes_in_group("tour_stops"):
		if n.name == &"TourDuelRing":
			at = (n as Node3D).global_position - Vector3(15.8, 0, 0)
	if not at.is_finite():
		return false
	if is_instance_valid(_now):      # the last one is still on their way home
		_now._clear_up()
		_now.free()                 # from outside: nothing can free itself from its own function
	var d := RingDuel.new()
	d.name = "RingDuel"
	d.you = me
	d.foe = target if me == challenger else challenger
	d.offer = {"a": challenger, "b": target, "reclaim": reclaim}
	d.ring = at
	d._hosts = hosts
	_now = d
	me.get_parent().add_child(d)
	return true


func _ready() -> void:
	Combat.events.duel_ended.connect(_on_ended)
	_run()


func _exit_tree() -> void:
	if Combat.events.duel_ended.is_connected(_on_ended):
		Combat.events.duel_ended.disconnect(_on_ended)
	_let_be(false)
	if is_instance_valid(_hosts):
		_hosts._busy = false
	if _now == self:
		_now = null


func _run() -> void:
	while _something_open():      # a menu or a talk: when you are done with it
		await get_tree().process_frame
	_hosts._busy = true
	_home = foe.global_position
	_home_yaw = foe.rotation.y
	var sheet := Blackout.sheet(you)
	await _fade(sheet, 1.0, DARK)
	if not _both():
		sheet.get_parent().queue_free()
		queue_free()
		return
	if you.mount:
		you.mount.dismount(false)
	_let_be(true)
	_stand(you, _net().duel.side() if _afar() else 1.0)
	if not _afar():
		_stand(foe, -1.0)
	for a: Adventurer in [you, foe]:
		Equipment.of(a).call_helm(true)
	var pc := you.get_node("PlayerController")
	pc._yaw = you.rotation.y
	pc._pitch = -0.12
	crowd = Crowd.new()
	crowd.ring = ring
	add_child(crowd)
	crowd.call_in([you, foe])
	for i in 3:                   # the camera is there before the light is
		await get_tree().physics_frame
	await _fade(sheet, 0.0, LIGHT)
	sheet.get_parent().queue_free()
	await _choose()
	var both: bool = not _afar() or await _net().duel.both_ready()
	_let_be(false)
	_hosts._busy = false
	if not _both() or not both:
		_own_weapon()
		for a: Variant in [you, foe]:
			if is_instance_valid(a):
				Equipment.of(a).call_helm(false)
		queue_free()
		return
	_d = Combat.start_duel(offer.a, offer.b, offer.reclaim)


## Whoever you fought is gone altogether, and nobody has won.
func _process(_delta: float) -> void:
	if not _d.is_empty() and not Combat.duels.has(_d):
		_finish(false)


## The other player: they stand where their own game puts them, and choose their weapon there (net_duel.gd).
func _afar() -> bool:
	return is_instance_valid(foe) and foe.has_meta(Combat.AFAR)


func _net() -> Node:
	return get_node("/root/Together")


func _something_open() -> bool:
	return _hosts._busy or _hosts.dialogue.is_open or _afar() and get_tree().get_nodes_in_group("game_menu").any(func(n: Node) -> bool: return n.get("is_open") == true) \
			or get_tree().get_nodes_in_group("modal_ui").any(func(n: Node) -> bool: return n.get("is_open") == true)


func _both() -> bool:
	return is_instance_valid(you) and is_instance_valid(foe) and not Combat.is_dead(you) and not Combat.is_dead(foe)


func _fade(sheet: ColorRect, to: float, secs: float) -> void:
	var t := create_tween()
	t.tween_property(sheet, "color:a", to, secs)
	await t.finished


func _stand(a: Adventurer, side: float) -> void:
	var at := ring + Vector3(0, 0, CIRCLE * side)
	var hit := a.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 2.5, at + Vector3.DOWN * 3.0, 1))
	if not hit.is_empty() and not hit.collider is CharacterBody3D:
		at.y = hit.position.y
	a.velocity = Vector3.ZERO
	a.move_intent = Vector3.ZERO
	a.global_position = at + Vector3.UP * 0.05
	a.rotation.y = 0.0 if side > 0.0 else PI      # -Z is ahead: towards the other
	a.reset_physics_interpolation()
	if a.fall:
		a.fall.moved()


## Nobody else moves the two while they get ready.
func _let_be(on: bool) -> void:
	if on:
		for n: Node in [you.get_node_or_null("PlayerController"), foe.get_node_or_null("NpcBrain"), foe.get_node_or_null("GuideBrain")]:
			if n and n.is_physics_processing():
				n.set_physics_process(false)
				_paused.append(n)
	else:
		for n in _paused:
			if is_instance_valid(n):
				n.set_physics_process(true)
		_paused.clear()


# ------------------------------------------------------------------ the weapon

func _choose() -> void:
	_set = PlayerData.active_set
	_hands = PlayerData.hands_of(_set).duplicate()
	if _afar() and _net().duel.is_off():
		return
	var arms := weapons()
	if arms.size() < 2:
		await get_tree().create_timer(1.0, false).timeout      # a breath, to see where you are
		return
	_pick = Pick.new()
	add_child(_pick)
	var i: int = await _pick.ask(arms, Combat.display_name_of(foe))
	_pick.queue_free()
	if i > 0 and i < arms.size():
		take(arms[i])
		GameMenu.sync_equipment(you)


## The other player has called it off: the page closes, and you keep what you hold.
static func no_need_to_choose() -> void:
	if is_instance_valid(_now) and is_instance_valid(_now._pick) and not _now._pick.is_queued_for_deletion() and _now._afar():
		_now._pick._done(0)


## What you can fight with: in your hand (first), in the other weapon slots, in the bag. [{"id", "set" or "bag"}]
static func weapons() -> Array:
	var out: Array = []
	var seen := {}
	var add := func(id: Variant, from: Dictionary) -> void:
		var it := PlayerData.item(StringName(str(id)))
		if not seen.has(str(id)) and it.get("kind", "") == "weapon" and it.get("slot", "") == "main_hand":
			seen[str(id)] = true
			out.append({"id": StringName(str(id))}.merged(from))
	add.call(PlayerData.equipment.get("main_hand", ""), {"set": PlayerData.active_set})
	for k in PlayerData.weapon_sets.size():
		if k != PlayerData.active_set:
			add.call(PlayerData.hands_of(k).get("main_hand", ""), {"set": k})
	for i in PlayerData.bag.size():
		add.call(PlayerData.bag[i].id, {"bag": i})
	return out


static func take(w: Dictionary) -> void:
	if w.has("set"):
		PlayerData.switch_set(w.set)
	else:
		PlayerData.equip(w.bag)


## Your own again, as far as you still have it.
static func hold_again(set_index: int, hands: Dictionary) -> void:
	PlayerData.switch_set(set_index)
	for hand: String in ["main_hand", "off_hand"]:
		if not hands.has(hand):
			if PlayerData.equipment.has(hand):
				PlayerData.unequip(hand)
			continue
		if str(PlayerData.equipment.get(hand, "")) == str(hands[hand]):
			continue
		for i in PlayerData.bag.size():
			if str(PlayerData.bag[i].id) == str(hands[hand]):
				PlayerData.equip(i)
				break


# -------------------------------------------------------------------- the end

func _on_ended(winner: Node, _loser: Node, d: Dictionary) -> void:
	if not _d.is_empty() and is_same(d, _d):
		_finish(winner != null)


func _finish(won: bool) -> void:
	_d = {}
	if won:
		crowd.cheer(3.2)
	await get_tree().create_timer(1.2, false).timeout
	_own_weapon()
	_over = true
	await get_tree().create_timer(STAYS - 1.2, false).timeout
	crowd.send_off()
	await _see_off()
	while is_instance_valid(crowd) and not crowd.is_empty():
		await get_tree().create_timer(0.5, false).timeout
	queue_free()


func _own_weapon() -> void:
	if PlayerData.active_set != _set or str(PlayerData.hands_of(PlayerData.active_set)) != str(_hands):
		hold_again(_set, _hands)
		GameMenu.sync_equipment(you)


## At once: you go to the ring again already (it is dark, or about to be).
func _clear_up() -> void:
	if is_instance_valid(foe) and not _afar() and not Combat.is_dead(foe) and not crowd.strolls(foe) and not foe.has_node("GuideBrain"):
		_send_home()
	crowd.free()


func _send_home() -> void:
	foe.velocity = Vector3.ZERO
	foe.global_position = _home + Vector3.UP * 0.05
	foe.rotation.y = _home_yaw
	foe.reset_physics_interpolation()


## Whoever has a place of their own (a counter, a post) goes out by the gap in the kerb, and is back there once you don't
## see it. Townspeople who only stroll just stroll on.
func _see_off() -> void:
	if not is_instance_valid(foe) or Combat.is_dead(foe) or _afar():
		return
	crowd.lead_out(foe)
	var left := 40.0
	while left > 0.0 and is_instance_valid(foe) and crowd.has(foe):
		await get_tree().create_timer(0.25, false).timeout
		left -= 0.25
	if not is_instance_valid(foe) or crowd.strolls(foe) or foe.has_node("GuideBrain"):
		return
	left = 30.0
	while left > 0.0 and is_instance_valid(foe) and (Adventurer.in_view(foe, foe.global_position, 60.0) or Adventurer.in_view(foe, _home, 60.0)):
		await get_tree().create_timer(0.25, false).timeout
		left -= 0.25
	if is_instance_valid(foe) and not Combat.duel_of(foe):
		_send_home()
