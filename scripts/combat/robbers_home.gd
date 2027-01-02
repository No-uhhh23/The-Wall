class_name RobbersHome
extends Node
## Whoever killed you beyond the Wall and walked off with your pack goes home, too: the same person, with the same
## face and kit, waits by the Duel Ring (RobberWait) until you have settled it, and until the morning after. PlayerCombatInput
## adds this to the outpost. Built in steps out of sight (RivalSpawner.build); steps in when you are not looking.
## One of the regulars has a life in town already: they only get the mark.

const MOST := 3
const EVERY := 0.7
const NEAR := 7.0             # they speak to you from here
const FROM_VIEW := 70.0       # further off nobody sees them come
const LINES := ["Your %s? Mine now. Win it back, if you can.", "Looking for your %s? There is the ring.", "You want your %s back? Then draw."]

var player: Node3D
var _here := {}               # killer -> Node3D
var _spoke := {}              # killer -> true, until you have been away
var _t := 1.5
var _busy := false
var _builder: RivalSpawner


func _ready() -> void:
	_builder = RivalSpawner.new()
	_builder.set_physics_process(false)
	add_child(_builder)


static func is_open(g: Dictionary) -> bool:
	return g.state in PlayerData.UNSETTLED


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0 or not is_instance_valid(player) or get_parent().get("is_built") == false:
		return
	_t = EVERY
	var wanted := PlayerData.grudges.filter(func(g: Dictionary) -> bool:
		return is_open(g) or int(g.get("settled_day", -1)) == WorldTime.day())
	var open := wanted.filter(is_open)      # who still has your things comes before who only stays for the day
	wanted = (open + wanted.filter(func(g: Dictionary) -> bool: return not is_open(g))).slice(0, MOST)
	for who: String in _here.keys():
		var n: Node3D = _here[who]
		var g := _of(wanted, who)
		if not is_instance_valid(n):
			_here.erase(who)
		elif g.is_empty() or not is_open(g):
			_mark(n, false)
			if g.is_empty() and not _is_regular(who) and not Combat.duel_of(n) and _is_unseen(n.global_position):
				_here.erase(who)
				n.queue_free()
			elif g.is_empty() and _is_regular(who):
				_here.erase(who)
		else:
			_mark(n, n.visible)
			_speak(n, g)
	if _busy:
		return
	for g: Dictionary in wanted:
		if not _here.has(g.killer):
			if _is_regular(g.killer):
				for n in get_tree().get_nodes_in_group("npcs"):
					if Combat.display_name_of(n) == g.killer:
						_here[g.killer] = n
				if _here.has(g.killer):
					_mark(_here[g.killer], is_open(g))
			else:
				_bring(g)
				return
	_tell(open.filter(func(g: Dictionary) -> bool: return _here.has(g.killer)))


static func _of(list: Array, who: String) -> Dictionary:
	for g: Dictionary in list:
		if g.killer == who:
			return g
	return {}


static func _is_regular(who: String) -> bool:
	var key := PeopleRoster.key_for_name(who)
	return PeopleRoster.is_regular(key) and PeopleRoster.display(key) == who


## The person of a grudge, as RivalSpawner builds them. Grudges from before Dec 27 don't say who it was: then the name
## decides, the same every time.
static func looks_of(g: Dictionary) -> Dictionary:
	var who: Dictionary = (g.get("who", {}) as Dictionary).duplicate(true)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(g.killer)
	if not who.get("class_id", "") in ClassCatalog.NPC_IDS:
		who["class_id"] = ClassCatalog.NPC_IDS[rng.randi() % ClassCatalog.NPC_IDS.size()]
	if not who.get("sex", "") in ClassCatalog.SEXES:
		who["sex"] = ClassCatalog.SEXES[rng.randi() % 2]
	if not who.get("kit", "") in RivalSpawner.KITS:
		who["kit"] = "sword"
	who["name"] = g.killer
	who.merge({"shield": false, "look": rng.randi()})
	if not who.has("arms"):      # from before rivals had a level: yours of now, near enough
		RivalSpawner.at_level(who, int(who.get("level", maxi(PlayerData.level - 1, 1))), rng)
	return who


func _bring(g: Dictionary) -> void:
	_busy = true
	var npc: Adventurer = await _builder.build(looks_of(g))
	while npc and is_inside_tree() and is_instance_valid(npc):
		var at := _spot(npc)
		if at.is_finite() and _is_unseen(at):
			RivalSpawner.release(npc, at)
			var brain: NpcBrain = npc.get_node("NpcBrain")
			brain.post = at
			npc.rotation.y = atan2(at.x - _ring().x, at.z - _ring().z) + PI
			var wait := RobberWait.new()
			wait.ring = _ring()
			wait.player = player
			npc.add_child(wait)
			_here[g.killer] = npc
			_mark(npc, is_open(g))
			break
		await get_tree().create_timer(EVERY, false).timeout
	_busy = false


func _ring() -> Vector3:
	for n in get_tree().get_nodes_in_group("tour_stops"):
		if n.name == &"TourDuelRing":
			return (n as Node3D).global_position - Vector3(15.8, 0, 0)
	return Vector3(-58, 0, -112)


## Round the ring outside the seats, by the two ways in, with nobody and nothing there.
func _spot(npc: Adventurer) -> Vector3:
	var ring := _ring()
	for r: float in [17.0, 19.0, 21.5]:
		for a: float in [0.16, -0.16, 0.3, -0.3, PI + 0.16, PI - 0.16, PI + 0.3, PI - 0.3]:
			var at := Standing.ground(npc, ring + Vector3(cos(a) * r, 1.0, sin(a) * r))
			if at.is_finite() and absf(at.y - ring.y) < 2.5 and _here.values().all(func(n: Node3D) -> bool:
					return not is_instance_valid(n) or n.global_position.distance_to(at) > 3.0):
				return at
	return Vector3.INF


func _is_unseen(at: Vector3) -> bool:
	var cam := get_viewport().get_camera_3d()
	if cam == null or cam.global_position.distance_to(at) > FROM_VIEW:
		return true
	if player.global_position.distance_to(at) < 12.0:
		return false
	for up: float in [0.2, 1.0, 2.0]:
		if cam.is_position_in_frustum(at + Vector3.UP * up):
			return false
	return true


func _mark(n: Node3D, on: bool) -> void:
	if on == n.is_in_group("robbers"):
		return
	for group: String in ["robbers", "compass_markers"]:
		if on:
			n.add_to_group(group)
		else:
			n.remove_from_group(group)
	n.set_meta("compass_kind", "robber")
	n.set_meta("compass_label", Combat.display_name_of(n))


## Once for each of them, and all of them in one line.
func _tell(open: Array) -> void:
	var names: Array = []
	for g: Dictionary in open:
		if not g.get("told", false):
			g["told"] = true
			names.append(g.killer)
	if names.is_empty():
		return
	var last: String = names.pop_back()
	Notices.first("%s %s your things and %s back in the outpost. Face them and press %s." % [
			last if names.is_empty() else ", ".join(names) + " and " + last, "has" if names.is_empty() else "have",
			"is" if names.is_empty() else "are", Controls.key("duel_challenge")])


func _speak(n: Node3D, g: Dictionary) -> void:
	var far := n.global_position.distance_to(player.global_position)
	if far > NEAR * 3.0:
		_spoke.erase(g.killer)
	elif far < NEAR and not _spoke.has(g.killer) and n.visible and not Combat.duel_of(n) and not Combat.duel_of(player) and not Notices.speaking():
		_spoke[g.killer] = true
		var words := String(LINES[absi(hash(g.killer)) % LINES.size()]) % best_thing(g)
		preload("res://scripts/characters/vrm_face.gd").mime(n, words)
		Notices.shout(g.killer, words)


## What they took that you miss the most.
static func best_thing(g: Dictionary) -> String:
	var best := ""
	var worth := -1
	for e: Dictionary in g.items:
		var it := PlayerData.item(e.id)
		var v := int(it.get("value", 0)) * int(e.count)
		if v > worth:
			worth = v
			best = it.name
	return best if best != "" else "%d gold" % int(g.gold)
