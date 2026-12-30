class_name RowList
extends RefCounted
## The rows of a counter or a chest. A refresh writes down what should stand there (row, other) and lays it
## (lay): a row that says the same as before stays, with its focus and place. New and changed ones are built a
## few per frame (build), a changed one standing as it was until then, and the room of those still to come is
## kept, so nothing on the screen jumps. A row's place in the goods is its meta "index": it moves up with them.

const TALL := 50.0             # a row; ShopMenu and StashMenu make them that high

var box: Container
var _picked: Callable          # (side, index) -> bool
var _next: Array[Dictionary] = []      # being written down: {key, says, side, index, id, make, node, done}
var _rows: Array[Dictionary] = []
var _gone: Array[Control] = []         # taken down a few per frame
var _room: Control
static var _laid := -1


func _init(on: Container, picked := Callable()) -> void:
	box = on
	_picked = picked
	_room = Control.new()
	_room.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_room.visible = false
	box.add_child(_room)


## `says`: all that is written on it. `make`: builds it.
func row(side: String, index: int, id: StringName, says: Array, make: Callable) -> void:
	_next.append({"key": "%s %s" % [side, id], "says": says, "side": side, "index": index, "id": id, "node": null, "done": false, "make": make})


## The heading of a pile (ItemPiles.Heading): takes the focus, but is none of the goods.
func heading(pile: String, says: Array, make: Callable) -> void:
	row("pile", -1, StringName(pile), says, make)


## A heading, or a word where there is nothing.
func other(make: Callable) -> void:
	_next.append({"key": str(make.get_method(), make.get_bound_arguments()), "says": [], "side": "", "index": -1, "id": &"", "node": null, "done": false, "make": make})


func lay() -> void:
	var before := {}
	for e in _rows:
		if e.node:
			before[e.key] = e
	var seen := {}
	var at := 0
	for e in _next:
		seen[e.key] = seen.get(e.key, 0) + 1
		e.key = "%s #%d" % [e.key, seen[e.key]]
		var was: Dictionary = before.get(e.key, {})
		if was.is_empty():
			continue
		before.erase(e.key)
		e.node = was.node
		e.done = was.done and was.says == e.says
		_mark(e)
		if e.node.get_index() != at:
			box.move_child(e.node, at)
		at += 1
	for was: Dictionary in before.values():
		was.node.visible = false
		_gone.append(was.node)
	_rows = _next
	_next = []
	_laid = Engine.get_process_frames()
	_keep_room()


## Some list was laid in this very frame.
static func laid_now() -> bool:
	return _laid == Engine.get_process_frames()


## Builds what is missing, in turn, for about so long.
static func build(lists: Array, ms: float) -> void:
	var t := Time.get_ticks_usec()
	var more := true
	while more and Time.get_ticks_usec() - t < ms * 1000.0:
		more = false
		for l: RowList in lists:
			for e in l._rows:
				if not e.done:
					l._stand(e)
					more = true
					break


func take_down() -> void:
	for i in mini(4, _gone.size()):
		_gone.pop_back().queue_free()


func busy() -> bool:
	return not _gone.is_empty() or _rows.any(func(e: Dictionary) -> bool: return not e.done)


## The first of the goods, or {}.
func first() -> Dictionary:
	for e in _rows:
		if e.index >= 0:
			return e
	return {}


func count() -> int:
	return _rows.reduce(func(n: int, e: Dictionary) -> int: return n + int(e.index >= 0), 0)


## Which of the goods in sight this is, counted from the top; -1 when it is not there.
func place_of(side: String, index: int) -> int:
	var n := 0
	for e in _rows:
		if e.index >= 0:
			if e.side == side and e.index == index:
				return n
			n += 1
	return -1


## The goods next to this one in sight (below, else above), or {}.
func beside(side: String, index: int) -> Dictionary:
	var goods := _rows.filter(func(e: Dictionary) -> bool: return e.index >= 0)
	var at := place_of(side, index)
	if at < 0 or goods.size() < 2:
		return {}
	return goods[at + 1] if at + 1 < goods.size() else goods[at - 1]


## The focus to the so-manieth of the goods in sight, else to the first heading.
func focus_place(n: int) -> bool:
	var goods := _rows.filter(func(e: Dictionary) -> bool: return e.index >= 0)
	if not goods.is_empty():
		var e: Dictionary = goods[clampi(n, 0, goods.size() - 1)]
		return focus(e.side, e.index)
	for e in _rows:
		if e.side != "":
			_stand(e)
			e.node.grab_focus()
			return true
	return false


## Gives that row the focus; false when there is none.
func focus(side: String, index: int) -> bool:
	for e in _rows:
		if e.side == side and e.index == index:
			_stand(e)
			e.node.grab_focus()
			return true
	return false


func _mark(e: Dictionary) -> void:
	if e.index < 0:
		return
	e.node.set_meta("index", e.index)
	if _picked.is_valid():
		e.node.set_pressed_no_signal(_picked.call(e.side, e.index))


## Builds this one now, or anew where it stands.
func _stand(e: Dictionary) -> void:
	if e.done:
		return
	var n: Control = e.make.call()
	var at := 0
	for o in _rows:
		if is_same(o, e):
			break
		at += int(o.node != null)
	var had: Control = e.node
	var focused := had != null and had.has_focus()
	if had:
		box.remove_child(had)
		had.queue_free()
	box.add_child(n)
	box.move_child(n, at)
	e.node = n
	e.done = true
	_mark(e)
	if focused:
		n.grab_focus()
	_keep_room()


func _keep_room() -> void:
	var missing := _rows.filter(func(e: Dictionary) -> bool: return e.node == null).size()
	_room.visible = missing > 0
	_room.custom_minimum_size.y = missing * (TALL + box.get_theme_constant("separation"))
