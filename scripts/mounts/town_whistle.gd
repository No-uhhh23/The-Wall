class_name TownWhistle
extends Node
## Listens for your whistle in the outpost (GameMenu adds it beside the stable). Nothing else of your mount is in
## town until you call it, so it costs nothing to those who would rather walk.

const ROOF := 9.0            # anything this close overhead: you are under a roof (the caves are higher)

var _player: Adventurer
var _model := ""             # being read in the background, so that the first whistle doesn't hold up the game


func _ready() -> void:
	name = "TownWhistle"
	Mount._ensure_input()
	_player = get_parent().get_node_or_null("Player") as Adventurer
	if _player == null or "--no-mount" in OS.get_cmdline_user_args():
		queue_free()
		return
	if MountCatalog.owns_any():
		_model = model_of(MountCatalog.active())
		if _model != "":
			ResourceLoader.load_threaded_request(_model)
		if not Tips.seen("town_mount"):
			Tips.mark("town_mount")
			Notices.tell(Controls.fill("{call_mount} whistles for your mount in town too."))


static func model_of(info: Dictionary) -> String:
	var look: Dictionary = info.get("look", {})
	return String(look.get("model", ""))


func here() -> TownMount:
	return get_parent().get_node_or_null("Mount") as TownMount


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("call_mount") and not event.is_echo() and here() == null and MountCatalog.owns_any():
		get_viewport().set_input_as_handled()
		call_it()


## Why it can't come just now, or "".
static func refusal(who: Adventurer) -> String:
	if who.is_dead() or not who.is_inside_tree():
		return " "
	var hosts := who.get_parent().get_node_or_null("OutpostHosts")
	if hosts and (hosts.intro_active or hosts._busy or hosts.dialogue.is_open):
		return " "
	var c := who.get_node_or_null("Combatant") as Combatant
	if is_instance_valid(RingDuel._now) or (c and c.in_duel()):
		return "Not during a duel."
	if under_roof(who):
		return "It can't come in here. Whistle again outside."
	return ""


static func under_roof(who: Adventurer) -> bool:
	var from := who.global_position + Vector3.UP * 1.5
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.UP * ROOF, 1, [who.get_rid()])
	return not who.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func call_it() -> TownMount:
	var why := refusal(_player)
	if why != "":
		Notices.quick(why.strip_edges())
		return null
	if _model != "" and ResourceLoader.load_threaded_get_status(_model) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		ResourceLoader.load_threaded_get(_model)
	_model = ""
	var m := TownMount.make(get_parent(), _player)
	m.whistle()
	return m
