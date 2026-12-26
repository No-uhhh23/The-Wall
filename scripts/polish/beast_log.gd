extends Node
## Remembers which creatures you have met and how many you have felled:
## SaveGame.extra["beasts"] = {id: {"seen": n, "killed": n}}. The Creatures
## page reads it; what each is weak to comes from CombatDepth.bestiary().

const MEET := 28.0
var player: Node3D
var _t := 0.0


static func book() -> Dictionary:
	if not SaveGame.extra.get("beasts") is Dictionary:
		SaveGame.extra["beasts"] = {}
	return SaveGame.extra["beasts"]


static func met(id: String) -> bool:
	return book().has(id) or CombatDepth.bestiary().has(id)


static func killed(id: String) -> int:
	var e: Dictionary = book().get(id, {})
	return int(e.get("killed", 0))


static func note(id: String, key: String) -> void:
	if id == "" or not MobCatalog.has(StringName(id)):
		return
	var b := book()
	var e: Dictionary = b.get(id, {"seen": 0, "killed": 0})
	e[key] = int(e.get(key, 0)) + 1
	b[id] = e


func _ready() -> void:
	Combat.events.killed.connect(_on_killed)


func _exit_tree() -> void:
	if Combat.events.killed.is_connected(_on_killed):
		Combat.events.killed.disconnect(_on_killed)


func _on_killed(victim: Node, killer: Node) -> void:
	if victim is Mob and killer == player and player != null:
		note(String(CombatDepth.species_of(victim)), "killed")


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0 or player == null or not is_instance_valid(player):
		return
	_t = 1.0
	if Notices.land_shown():      # the name of the land first; whatever it is will still be there
		return
	for m in get_tree().get_nodes_in_group("mobs"):
		if not m is Mob or (m as Node3D).global_position.distance_squared_to(player.global_position) > MEET * MEET:
			continue
		var id := String(CombatDepth.species_of(m))
		if not book().has(id):
			note(id, "seen")
			Combat.events.notice.emit("New in your journal: %s" % MobCatalog.MOBS[StringName(id)].name)
			return   # one at a time
