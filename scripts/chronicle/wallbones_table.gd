extends Node
## Puts a Wallbones game at The Ledge tavern: "E  Throw the bones with the
## regulars" a couple of steps from the barkeep, toward the door (so trading
## with Dunstan keeps its own prompt). Added by Chronicle.attach (outpost).

const Wallbones := preload("res://scripts/chronicle/wallbones.gd")

var scene: Node
var game: CanvasLayer
var _at := Vector3.INF


func _ready() -> void:
	name = "WallbonesTable"
	game = Wallbones.new()
	game.name = "Wallbones"
	add_child(game)
	_setup.call_deferred()


func _setup() -> void:
	var hosts: Node = null
	var keep: Node3D = null
	var door: Node3D = null
	for i in 600:
		if not is_inside_tree() or scene == null or not is_instance_valid(scene):
			return
		for n in get_tree().get_nodes_in_group("npc_spots"):
			if String(n.name) == "LedgeTavern_Barkeep":
				keep = n
		for n in get_tree().get_nodes_in_group("building_doors"):
			if String(n.name) == "LedgeTavern_Door":
				door = n
		hosts = scene.get_node_or_null("OutpostHosts")
		if keep and hosts and hosts.has_method("add_interaction"):
			break
		await get_tree().process_frame
	if keep == null or hosts == null or not hosts.has_method("add_interaction"):
		return
	var k := keep.global_position
	var toward := (door.global_position - k) if door else Vector3(-1, 0, 0)
	toward.y = 0.0
	_at = k + toward.normalized() * minf(2.8, toward.length() * 0.5)
	hosts.call("add_interaction",
		func() -> Vector3: return _at,
		1.8,
		func() -> String: return "Throw the bones with the regulars (Wallbones)",
		func() -> void: game.call("open"),
		func() -> bool: return not hosts.get("intro_active") and not game.get("is_open"))
