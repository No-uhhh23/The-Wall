class_name Health
extends Node
## Hit points for anything that can be hurt. Lives as a child named "Health"
## (Combat.health_of(node) finds it). Do not call take_damage directly for
## attacks: go through Combat.deal_damage(attacker, target, amount, info),
## which applies the outpost rules, blocks, parries and dodges first.

signal damaged(amount: float, source: Node, info: Dictionary)
signal healed(amount: float)
signal died(killer: Node)
signal revived

@export var max_health: float = 100.0:
	set(v):
		max_health = v
		_mending()
## "player" (players and their NPC stand-ins), "monster", or "neutral".
@export var faction: StringName = &"player"
## Flat damage reduction from worn armour, 0..0.8. Set by the Equipment node.
var armor: float = 0.0:
	set(v):
		armor = clampf(v, 0.0, 0.8)
## Per damage type reduction, e.g. {"fire": 0.3}. Negative = weakness.
## armor and resistances belong to worn gear (the Equipment node sets them).
var resistances: Dictionary = {}
## Class and skill bonuses, added on top of the gear values.
var trait_armor: float = 0.0
var trait_resistances: Dictionary = {}
## Health per second, only after `regen_delay` seconds without being hit.
@export var regen_per_second: float = 1.5:
	set(v):
		regen_per_second = v
		_mending()
@export var regen_delay: float = 6.0

var health: float = 100.0:
	set(v):
		health = v
		_mending()
var dead: bool = false:
	set(v):
		dead = v
		_mending()
## While true nothing hurts (cutscenes, the intro, invulnerable NPCs).
var invulnerable: bool = false
## Who hit us last and when (Combat.now_msec()). Used for kill credit.
var last_attacker: Node
var last_hit_msec: int = -100000
## Asked before they would die, with whoever did it: true when they are down but not dead (FriendDown).
var last_stand := Callable()


func _ready() -> void:
	health = max_health
	_mending()


## Only the hurt have anything to do each frame.
func _mending() -> void:
	set_process(not dead and health < max_health and regen_per_second > 0.0)


func _process(delta: float) -> void:
	if Combat.now_msec() - last_hit_msec > int(regen_delay * 1000.0):
		heal(regen_per_second * delta, false)


## Armour and resistances only; the combat rules ran before this.
## info["true_damage"] skips armour. Returns the damage actually taken.
func take_damage(amount: float, source: Node = null, info: Dictionary = {}) -> float:
	if dead or invulnerable or amount <= 0.0:
		return 0.0
	var dmg := amount
	if not info.get("true_damage", false):
		var t := String(info.get("type", ""))
		# armor_pierce (WeaponEffects): that share of armour is ignored.
		var pierce := clampf(float(info.get("armor_pierce", 0.0)), 0.0, 1.0)
		dmg *= 1.0 - clampf((armor + trait_armor) * (1.0 - pierce), 0.0, 0.85)
		dmg *= 1.0 - clampf(float(resistances.get(t, 0.0)) + float(trait_resistances.get(t, 0.0)), -1.0, 0.9)
	dmg = clampf(dmg, 0.0, float(info.get("most", INF)))
	# A duel never kills: the loser yields on 1 hit point (Combat handles it).
	var floor_hp := float(info.get("min_health", 0.0))
	if health - dmg < floor_hp:
		dmg = maxf(health - floor_hp, 0.0)
	health -= dmg
	last_attacker = source
	last_hit_msec = Combat.now_msec()
	damaged.emit(dmg, source, info)
	if health <= 0.0:
		health = 0.0
		if last_stand.is_valid() and last_stand.call(source):
			health = 1.0
			return dmg
		dead = true
		died.emit(source)
	return dmg


func heal(amount: float, announce: bool = true) -> void:
	if dead or amount <= 0.0:
		return
	var before := health
	health = minf(health + amount, max_health)
	if announce and health > before:
		healed.emit(health - before)


## Back on your feet with a share of max health.
func revive(fraction: float = 1.0) -> void:
	dead = false
	health = max_health * clampf(fraction, 0.01, 1.0)
	revived.emit()


func ratio() -> float:
	return health / maxf(max_health, 0.001)


func is_dead() -> bool:
	return dead
