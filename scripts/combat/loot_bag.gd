class_name LootBag
extends Node3D
## The pack someone drops when they die beyond the wall. Anyone who walks up
## and presses E (or an NPC brain calling take()) gets everything in it.
## If the bag was the local player's, whoever takes it earns a grudge: beat
## them in a duel back at the outpost to win it back.

const PICKUP_RANGE := 2.6

var items: Array = []
var gold: int = 0
var owner_name := ""
var killer_name := ""
var dropped_by_local_player := false
## What it is called in notices. No words float over it.
var title := ""
var _t := 0.0


func _ready() -> void:
	add_to_group("loot_bags")
	var pouch := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.32
	s.height = 0.5
	pouch.mesh = s
	pouch.position.y = 0.22
	pouch.material_override = ArtStyle.toon(Color(0.45, 0.32, 0.22), {"outline": true})
	add_child(pouch)
	var tie := MeshInstance3D.new()
	var t := CylinderMesh.new()
	t.top_radius = 0.07
	t.bottom_radius = 0.12
	t.height = 0.16
	tie.mesh = t
	tie.position.y = 0.5
	tie.material_override = ArtStyle.toon(ArtStyle.PALETTE.gold)
	add_child(tie)
	# A thin light column so a pack can be found from a distance.
	var beam := MeshInstance3D.new()
	var b := CylinderMesh.new()
	b.top_radius = 0.02
	b.bottom_radius = 0.06
	b.height = 7.0
	beam.mesh = b
	beam.position.y = 3.6
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.material_override = ArtStyle.glow(ArtStyle.PALETTE.gold if not dropped_by_local_player else ArtStyle.PALETTE.crimson, 1.5)
	add_child(beam)
	if title == "":
		title = "%s's pack" % owner_name if owner_name != "" else "A pack"


func _process(delta: float) -> void:
	_t += delta
	get_child(0).rotation.y = sin(_t * 1.3) * 0.15


func summary() -> String:
	var parts: Array = []
	if not items.is_empty():
		parts.append("%d item%s" % [items.size(), "" if items.size() == 1 else "s"])
	if gold > 0:
		parts.append("%d gold" % gold)
	return ", ".join(parts) if not parts.is_empty() else "nothing"


## How far someone can be and still take it: you lean down from the saddle.
static func reach_of(taker: Node) -> float:
	var look: Variant = taker.get("look") if taker else null
	return PICKUP_RANGE + (1.4 if look != null and look.get("seated") == true else 0.0)


## Hands everything to `taker`. Returns false if they're too far or dead.
func take(taker: Node3D) -> bool:
	if taker == null or Combat.is_dead(taker) or taker.global_position.distance_to(global_position) > reach_of(taker):
		return false
	var got := summary()
	if dropped_by_local_player and Combat.is_local_player(taker):
		PlayerData.already_earned(gold)   # your own purse back is not new income
	Combat.give_loot(taker, items, gold)
	var taker_name := Combat.display_name_of(taker)
	if dropped_by_local_player and not Combat.is_local_player(taker) and (not items.is_empty() or gold > 0):
		Combat.add_grudge(taker_name, items.duplicate(), gold)
		Combat.events.notice.emit("%s took your pack. Find them at the outpost and challenge them to win it back." % taker_name)
	elif Combat.is_local_player(taker):
		Combat.events.notice.emit("You took %s (%s)." % [title.to_lower(), got] if owner_name != Combat.display_name_of(taker) else "You recovered your pack (%s)." % got)
	Combat.events.loot_taken.emit(self, taker)
	items = []
	gold = 0
	queue_free()
	return true
