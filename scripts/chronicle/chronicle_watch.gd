extends Node
## Listens for the things the Chronicle counts (kills, deaths, duels, packs)
## and, beyond the Wall, keeps the trip's distance walked and health.

var player: Node3D
var beyond := false
var _t := 0.0
var _last := Vector3.INF


func _ready() -> void:
	Combat.events.killed.connect(_on_killed)
	Combat.events.duel_ended.connect(_on_duel_ended)
	Combat.events.grudge_settled.connect(_on_grudge_settled)
	Combat.events.loot_dropped.connect(_on_loot_dropped)


func _exit_tree() -> void:
	for pair in [[Combat.events.killed, _on_killed], [Combat.events.duel_ended, _on_duel_ended],
			[Combat.events.grudge_settled, _on_grudge_settled], [Combat.events.loot_dropped, _on_loot_dropped]]:
		if (pair[0] as Signal).is_connected(pair[1]):
			(pair[0] as Signal).disconnect(pair[1])


func _on_killed(victim: Node, killer: Node) -> void:
	if victim == null or not is_instance_valid(victim):
		return
	if victim == player or Combat.is_local_player(victim):
		if beyond:
			Chronicle.note_death()
		return
	if killer != player and not Combat.is_local_player(killer):
		return
	if victim is Mob:
		Chronicle.note_kill(victim)
	elif victim.is_in_group("npcs") or victim.get("display_name") != null:
		Chronicle.add("people")


func _on_duel_ended(winner: Node, loser: Node, _duel: Dictionary) -> void:
	if Combat.is_local_player(winner):
		Chronicle.add("duels_won")
		Chronicle.award("duel_win")
		if Chronicle.stat("duels_won") >= 10:
			Chronicle.award("duel_10")
	elif Combat.is_local_player(loser):
		Chronicle.add("duels_lost")


func _on_grudge_settled(_g: Dictionary, won: bool) -> void:
	if won:
		Chronicle.award("reclaim")


func _on_loot_dropped(bag: Node) -> void:
	if beyond and bag != null and bag.get("dropped_by_local_player") == true:
		Chronicle.note_pack_dropped(bag.get("items"), int(bag.get("gold")))


func _process(delta: float) -> void:
	if not beyond or Chronicle.trip.is_empty():
		return
	_t -= delta
	if _t > 0.0 or player == null or not is_instance_valid(player):
		return
	_t = 0.5
	var p := player.global_position
	if _last != Vector3.INF:
		var step := Vector2(p.x - _last.x, p.z - _last.z).length()
		if step < 12.0:   # ignore teleports and fast travel
			Chronicle.trip.walked = float(Chronicle.trip.walked) + step
			Chronicle.add("walked", step)
			if Chronicle.stat("walked") >= 10000.0:
				Chronicle.award("walk_10k")
	_last = p
	var h := Combat.health_of(player)
	if h and h.max_health > 0.0 and not h.dead:
		Chronicle.trip.health = h.health / h.max_health
