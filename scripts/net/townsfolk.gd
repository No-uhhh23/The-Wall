extends Node
## The people who stroll through the town are the same ones, in the same place, in both games (child of Together).
##
## Their looks and clothes are drawn from one number (`seed_`), and their names are listed (`cast`): the guest hears both at
## the door, before its town is built. Where they go is the host's affair: it tells four times a second where each is and what it is at, and the guest's
## own walk there on their own feet (NpcBrain.follow). Nothing told for a while, or a fight: they go their own way again.
## Whoever lives by the hour (householders, shopkeepers, the regulars) has the host's hour already, and what they think of
## you is each player's own.
##
## On the line, Kind.FOLK: [[number, position, yaw, errand or -1], ...]

const EVERY := 0.25

static var seed_ := 0        # of the town that stands, or of the host's for a guest
static var cast := []        # their names, by number: whose are free depends on each player's own rivals, so they are told

var net: Node
var _t := 0.0


func _init(together: Node) -> void:
	net = together
	name = "Townsfolk"


## For main.gd: the draw for this town's strollers. New people at every visit, unless the two of you are together.
static func draw(together: Node) -> RandomNumberGenerator:
	if together == null or not together.joined or seed_ == 0:
		seed_ = (randi() >> 1) + 1
		cast = []
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	return rng


## Their name in the host's town, or the one they were given here.
static func named(i: int, here: String) -> String:
	if i < cast.size():
		return cast[i]
	cast.append(here)
	return here


## Guest, at the door.
static func told(number: Variant, names: Variant) -> void:
	if not number is int or number == 0:
		return
	seed_ = number
	cast = []
	if names is Array and names.size() <= 64:
		for n: Variant in names:
			cast.append((n as String).strip_escapes().left(28) if n is String else "")
		if "" in cast:
			cast = []


func _strollers() -> Array:
	var at := get_tree().current_scene.get_node_or_null("NPCs") if get_tree().current_scene else null
	return at.get_children() if at else []


## Host, at every beat of the line.
func beat(delta: float) -> void:
	_t -= delta
	if _t > 0.0 or net.role != net.Role.HOST or net._place() != 1 or net.friend_place != 1:
		return
	_t = EVERY
	var out := []
	for a: Node in _strollers():
		var brain := a.get_node_or_null("NpcBrain") as NpcBrain
		if a.has_meta("stroller") and brain and brain.is_free():
			out.append([a.get_meta("stroller"), a.global_position, snappedf(a.rotation.y, 0.01), brain.errand_now()])
	net._send(net.Kind.FOLK, out, false)


func hear(all: Array) -> void:
	if net.role != net.Role.GUEST or net._place() != 1 or all.size() > 64:
		return
	var by := {}
	for a: Node in _strollers():
		by[a.get_meta("stroller", -1)] = a
	for s: Variant in all:
		if not (s is Array and s.size() == 4 and s[0] is int and s[1] is Vector3 and s[1].is_finite() and s[2] is float and is_finite(s[2]) and s[3] is int):
			continue
		var a: Node = by.get(s[0])
		var brain := a.get_node_or_null("NpcBrain") as NpcBrain if a else null
		if brain and brain.is_free():
			brain.follow(s[1], s[2], s[3])
