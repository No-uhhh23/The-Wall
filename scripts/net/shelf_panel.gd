extends "res://scripts/net/net_panel.gd"
## Lily's shelf as the other player sees it at her counter: bottles she brewed, at her own price (shelf.gd).

signal gone(to_the_counter: bool)

const Items := preload("res://scripts/alchemy/alchemy_items.gd")

var shelf: Node

var _list: VBoxContainer
var _said: Label
var _other: Button
var _word := ""


func _ready() -> void:
	super()
	var v := card("%s's shelf" % net.friend_name())
	var row := UiTheme.hbox(18)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(row)
	_list = column(row, "")
	v.add_child(UiTheme.divider())
	var foot := UiTheme.hbox(12)
	v.add_child(foot)
	_said = UiTheme.label("", "Italic", true)
	_said.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(_said)
	_other = button(foot, "The shop's other goods", func() -> void: _go(true), "GhostButton", "Other")
	button(foot, "Leave", func() -> void: _go(false), "GhostButton", "Leave")
	shelf.changed.connect(_fill)
	_fill()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("menu_back"):
		get_viewport().set_input_as_handled()
		_go(false)


func _go(to_the_counter: bool) -> void:
	if not is_open:
		return
	shelf.changed.disconnect(_fill)
	leave()
	gone.emit(to_the_counter)


func _fill() -> void:
	if not net.joined:      # she has gone home
		_go(false)
		return
	var lit := lit_now()
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	_heads[0].text = "You have %d gold" % PlayerData.gold
	var ids: Array = shelf.stock.keys()
	ids.sort_custom(func(a: String, b: String) -> bool: return String(PlayerData.item(StringName(a)).name) < String(PlayerData.item(StringName(b)).name))
	for b: String in ids:
		var price: int = shelf.stock[b][1]
		thing(_list, StringName(b), shelf.stock[b][0], "Take it" if price == 0 else "Buy, %d gold" % price, func(_all: bool) -> void:
			_word = shelf.buy(StringName(b))
			_fill(), false)
	if ids.is_empty():
		_list.add_child(UiTheme.label("The shelf is empty. She brews at the back of the shop.", "Caption"))
	_said.text = _word if _word != "" else ("%s hands it over..." % net.friend_name() if shelf.busy() else "Brewed by %s. The gold goes to her." % net.friend_name())
	_word = ""
	light(lit, _other)
