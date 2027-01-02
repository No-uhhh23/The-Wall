extends Node
## A duel with the other player (Together, step 3). It is an ordinary duel of Combat's in both games at once, in the Duel
## Ring or where you stand beyond the Wall. Your blows go over the line as a share of full health, so a high level is no
## head start, and land in the other's own game: what they dodge, block or parry there is dodged, blocked or parried.
## Whoever is beaten says so. Child of Together.
##
## On the line, Kind.DUEL: ["ask"] ["answer", yes] ["ready"] ["blow", share, more] ["parried"] ["end", who won: "you", "me" or ""]

const FLAGS := ["stagger", "crit", "heavy", "dot", "unblockable", "undodgeable", "riposte", "projectile"]
const WAIT := 60.0           # s for them to choose a weapon

var net: Node
var _they_are_ready := false
var _called_off := false
var _beaten_at := -10000     # msec
var _from_them := false      # the end of a duel that they told of


func _init(together: Node) -> void:
	net = together
	name = "Duel"


func _ready() -> void:
	Combat.events.duel_ended.connect(_on_ended)
	Combat.events.duel_started.connect(_on_started)
	set_process(false)


## While it lasts your blows find them, as they find anybody you fight.
func _on_started(d: Dictionary) -> void:
	if is_instance_valid(net.body) and (d.a == net.body or d.b == net.body):
		net.body.add_to_group("damageable")


func _duel() -> Dictionary:
	return Combat.duel_of(net.body) if is_instance_valid(net.body) else {}


# ------------------------------------------------------------------ asking (Combat.challenge, Combat.answer)

## "" or why the two of you can't duel now.
func why_not() -> String:
	var hosts: Node = get_tree().current_scene.get_node_or_null("OutpostHosts")
	return "Not now." if hosts and hosts.get("intro_active") or net.trade.open or RingDuel.busy() else ""


func ask() -> void:
	_they_are_ready = false
	_called_off = false
	net._send(net.Kind.DUEL, ["ask"])


## Called off before it began.
func is_off() -> bool:
	return _called_off


func answer(yes: bool) -> void:
	_they_are_ready = false
	_called_off = false
	net._send(net.Kind.DUEL, ["answer", yes])


## In the ring, weapon in hand: true once they are too (RingDuel).
func both_ready() -> bool:
	net._send(net.Kind.DUEL, ["ready"])
	while Input.is_action_pressed("ui_cancel"):      # still down from the weapon choice, where it means something else
		await get_tree().process_frame
	await get_tree().process_frame
	var until := Time.get_ticks_msec() + int(WAIT * 1000)
	while not _they_are_ready and not _called_off and net.joined and is_instance_valid(net.body) and Time.get_ticks_msec() < until:
		Notices.ask(self, "ui_cancel", "call it off. %s is still choosing a weapon" % net.friend_name(), 9)
		await get_tree().process_frame
		if Input.is_action_just_pressed("ui_cancel"):
			break
	Notices.ask(self, "", "")
	var yes := _they_are_ready and not _called_off
	_they_are_ready = false
	if not yes:
		net._send(net.Kind.DUEL, ["end", ""])
		Notices.tell("The duel is off.")
	return yes


## Which end of the ring is yours: the host has the south.
func side() -> float:
	return 1.0 if net.role == net.Role.HOST else -1.0


# ------------------------------------------------------------------ fighting

## One of your blows has reached them (Combat.deal_damage).
func blow(share: float, info: Dictionary) -> void:
	var more := {"type": String(info.get("type", "slash"))}
	for k: String in FLAGS:
		if info.get(k, false) == true:
			more[k] = true
	for k: String in ["guard_break", "armor_pierce"]:
		if info.has(k):
			more[k] = float(info[k])
	if info.get("knockback") is Vector3:
		more["knockback"] = info.knockback
	net._send(net.Kind.DUEL, ["blow", share, more])


func _struck(share: float, more: Dictionary) -> void:
	var me: Adventurer = net._me()
	if me == null or not Combat.are_dueling(net.body, me):
		return
	var info := {"type": String(more.type) if more.get("type") is String else "slash"}
	for k: String in FLAGS:
		if more.get(k) is bool:
			info[k] = more[k]
	for k: String in ["guard_break", "armor_pierce"]:
		if more.get(k) is float and is_finite(more[k]):
			info[k] = clampf(more[k], 0.0, 3.0)
	if more.get("knockback") is Vector3 and more.knockback.is_finite():
		info["knockback"] = (more.knockback as Vector3).limit_length(12.0)
	info["most"] = Combat.health_of(me).max_health * RivalSpawner.BLOW_MOST
	Combat.from_their_game = true
	Combat.deal_damage(net.body, me, clampf(share, 0.0, 1.0) * Combat.health_of(me).max_health, info)
	Combat.from_their_game = false
	if info.get("parried", false):
		net._send(net.Kind.DUEL, ["parried"])


## Their health as they have it, for the bar over them.
func beat() -> void:
	if _duel().is_empty():
		return
	var h := Combat.health_of(net.body)
	h.health = clampf(net.body.life * h.max_health, 1.0, h.max_health)


# ------------------------------------------------------------------ the end

func _on_ended(winner: Node, _loser: Node, d: Dictionary) -> void:
	if not is_instance_valid(net.body) or (d.a != net.body and d.b != net.body):
		return
	net.body.remove_from_group("damageable")
	if _from_them:
		return
	if winner == net.body:
		_beaten_at = Time.get_ticks_msec()
	net._send(net.Kind.DUEL, ["end", "" if winner == null else ("you" if winner == net.body else "me")])


## They are gone, or it never began: nobody has won.
func call_off() -> void:
	_called_off = true
	RingDuel.no_need_to_choose()
	_they_are_ready = false
	if is_instance_valid(net.body):
		for o in Combat.offers.duplicate():
			if o.challenger == net.body or o.target == net.body:
				Combat.offers.erase(o)
		var d := _duel()
		if not d.is_empty():
			Combat.call_off(d)
			net.body.remove_from_group("damageable")


func hear(m: Array) -> void:
	var me: Adventurer = net._me()
	if m.is_empty() or not m[0] is String or me == null or not is_instance_valid(net.body):
		return
	match m[0]:
		"ask":
			if why_not() != "" or Combat.challenge(net.body, me) != "":
				answer(false)
		"answer":
			if m.size() == 2 and m[1] is bool:
				Combat.answer(me, net.body, m[1])
		"ready":
			_they_are_ready = true
		"blow":
			if m.size() == 3 and m[1] is float and is_finite(m[1]) and m[2] is Dictionary:
				_struck(m[1], m[2])
		"parried":
			if not _duel().is_empty():
				Combat.combatant_of(me).stagger(1.0, Vector3.ZERO)
		"end":
			var d := _duel()
			if d.is_empty() and m.size() == 2 and m[1] is String and m[1] == "you" and Time.get_ticks_msec() - _beaten_at < 3000:
				_beaten_at = -10000      # each of you has beaten the other at the same moment
				PlayerData.duel_record -= Vector2i(0, 1)
				Notices.tell("You both fell at once. Nobody has won.")
				return
			if d.is_empty() or m.size() != 2 or not m[1] is String or m[1] == "":
				call_off()
				return
			_from_them = true
			var won: bool = m[1] == "you"
			Combat.end_duel(d, me if won else net.body, net.body if won else me)
			_from_them = false
