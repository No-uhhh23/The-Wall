class_name OneMenu
extends Node
## One page at a time, and always a way out (Noah, Jan 2). The pages keep their own opening and closing; this stands
## over all of them (one node, in Essentials) and every frame sets right what slipped through:
##   * the in-game menu gives way to whatever else opens (a talk, a shop, a card, a scene); of two other pages the newer stays,
##   * Esc (B, Menu) that no page took closes the newest one; "talk / use" never reaches the world behind a page,
##   * your death shuts every page,
##   * a page is gone, but the pointer still loose or the hands still tied LOOSE seconds later: both are given back.
##
## A new page needs no more than the group "modal_ui", `is_open` and, if it may be shut from outside, `close()`.

const LOOSE := 0.5

var _came := {}              # instance id of an open page -> when it opened (a running number)
var _count := 0
var _stuck := 0.0
var _owed := false          # a page was open, and your hands have not been seen free since
var _fell := false


func _init() -> void:
	name = "OneMenu"
	process_mode = Node.PROCESS_MODE_ALWAYS


## Everything that has the screen now, talks left out.
static func opened(tree: SceneTree) -> Array[Node]:
	var out: Array[Node] = []
	for n in tree.get_nodes_in_group("game_menu") + tree.get_nodes_in_group("modal_ui"):
		if n.get("is_open") == true and not n.is_queued_for_deletion() and not n in out:
			out.append(n)
	return out


static func talking(tree: SceneTree) -> bool:
	return tree.get_nodes_in_group("dialogue_boxes").any(func(n: Node) -> bool: return n.get("is_open") == true)


## May the in-game menu open? Not over anything else, and not on the way through a gate, in the dark or in death.
static func free_for(menu: Node) -> bool:
	var tree := menu.get_tree()
	if talking(tree) or DeathCard.up or Blackout.is_dark() or _travelling(tree):
		return false
	return not opened(tree).any(func(n: Node) -> bool: return n != menu)


## Does a page lie over this layer?
static func covers(under: CanvasLayer) -> bool:
	return opened(under.get_tree()).any(func(n: Node) -> bool: return n is CanvasLayer and (n as CanvasLayer).layer > under.layer)


static func _travelling(tree: SceneTree) -> bool:
	var loading := tree.root.get_node_or_null("Loading")
	if loading and loading.get("busy") == true:
		return true
	return tree.current_scene != null and tree.current_scene.get("ready_to_play") == false      # (null: not a land beyond)


## Shuts every page that can be shut (setting out through a gate, death).
static func shut_all(tree: SceneTree) -> void:
	for n in opened(tree):
		if n.has_method("close"):
			n.close()


func _process(delta: float) -> void:
	var tree := get_tree()
	var open := opened(tree)
	for id: int in _came.keys():
		if not open.any(func(n: Node) -> bool: return n.get_instance_id() == id):
			_came.erase(id)
	for n in open:
		if not _came.has(n.get_instance_id()):
			_count += 1
			_came[n.get_instance_id()] = _count
	if DeathCard.up and not _fell:
		shut_all(tree)
	_fell = DeathCard.up
	if not open.is_empty():
		_owed = true
		_one_only(open, talking(tree))
	elif _owed:
		_give_back(delta)


func _one_only(open: Array[Node], talk: bool) -> void:
	# "Keys & accessibility" belongs to the settings page it was opened from
	var others := open.filter(func(n: Node) -> bool: return not n is EssentialsPanel)
	if others.size() < 2 and not talk:
		return
	var menus := others.filter(func(n: Node) -> bool: return n is GameMenu)
	var rest := others.filter(func(n: Node) -> bool: return not n is GameMenu)
	var shut: Array = []
	if talk or not rest.is_empty():
		shut = menus
	else:
		shut = _all_but_newest(menus)
	shut.append_array(_all_but_newest(rest.filter(func(n: Node) -> bool: return n.has_method("close"))))
	for n: Node in shut:
		n.close()


func _all_but_newest(pages: Array) -> Array:
	pages.sort_custom(func(a: Node, b: Node) -> bool: return _came[a.get_instance_id()] < _came[b.get_instance_id()])
	return pages.slice(0, -1)


## After every page and every button had its turn.
func _shortcut_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return
	var open := opened(get_tree())
	if open.is_empty():
		return
	if event.is_action("interact") or event.is_action("loot_pickup"):
		get_viewport().set_input_as_handled()
	elif Controls.leaves(event):
		var pages := open.filter(func(n: Node) -> bool: return n.has_method("close") and _came.has(n.get_instance_id()))
		if not pages.is_empty():
			_all_but_newest(pages)      # (sorts)
			pages[-1].close()
			get_viewport().set_input_as_handled()


## The page is gone, yet you can't look or walk: whoever forgot it, it is put right.
func _give_back(delta: float) -> void:
	var ctl := _bound()
	if ctl == null:
		_stuck = 0.0
		_owed = talking(get_tree()) or _travelling(get_tree()) or DeathCard.up or get_tree().paused
		return
	_stuck += delta
	if _stuck < LOOSE:
		return
	_stuck = 0.0
	_owed = false
	if ctl.process_mode == Node.PROCESS_MODE_DISABLED:
		push_warning("No page is open, but the player was still held: let go.")
		ctl.process_mode = Node.PROCESS_MODE_INHERIT
	if Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## The player's controller, if something holds it that no open page answers for.
func _bound() -> Node:
	var tree := get_tree()
	var scene := tree.current_scene
	if scene == null or tree.paused or not scene.scene_file_path in [GameFlow.GAME, BeyondTravel.BEYOND_SCENE]:
		return null
	var body: Variant = scene.get("player")
	if not is_instance_valid(body) or not body is Node or not (body as Node).can_process():
		return null
	var ctl := (body as Node).get_node_or_null("PlayerController")
	if ctl == null:
		return null
	var loose := Input.mouse_mode == Input.MOUSE_MODE_VISIBLE and DisplayServer.get_name() != "headless" and get_window().has_focus()
	if ctl.process_mode != Node.PROCESS_MODE_DISABLED and not loose:
		return null
	return null if not opened(tree).is_empty() or talking(tree) or _travelling(tree) or DeathCard.up else ctl
