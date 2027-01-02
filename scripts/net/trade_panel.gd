extends "res://scripts/net/net_panel.gd"
## The two piles of a trade with the other player, and your bag to lay out from (trade.gd does the trading).

var trade: Node

var _you: VBoxContainer
var _they: VBoxContainer
var _bag: VBoxContainer
var _said: Label
var _yes: Button


func _ready() -> void:
	super()
	_build()
	trade.changed.connect(_fill)
	PlayerData.notifier.changed.connect(_bag_changed)
	_fill()


func leave() -> void:
	if is_open:
		trade.changed.disconnect(_fill)
		PlayerData.notifier.changed.disconnect(_bag_changed)
	super()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("menu_back"):
		get_viewport().set_input_as_handled()
		trade.stop()


func _bag_changed(what: Variant = "") -> void:
	if str(what) in ["items", "gold"]:
		_fill()


func _build() -> void:
	var v := card("Trade with %s" % trade.net.friend_name())
	var row := UiTheme.hbox(18)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(row)
	_bag = column(row, "Your bag")
	_you = column(row, "You give")
	_they = column(row, "You get")
	v.add_child(UiTheme.divider())
	var foot := UiTheme.hbox(12)
	v.add_child(foot)
	_said = UiTheme.label("", "Italic", true)
	_said.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(_said)
	button(foot, "Leave", func() -> void: trade.stop(), "GhostButton")
	_yes = button(foot, "", func() -> void: trade.agree(not trade.i_agree), "PrimaryButton")
	_yes.name = "Agree"
	_yes.custom_minimum_size.x = 210


func _fill() -> void:
	var lit_name := lit_now()
	for list: Control in [_bag, _you, _they]:
		for c in list.get_children():
			list.remove_child(c)
			c.queue_free()
	_gold()
	var seen := {}
	for e: Dictionary in PlayerData.bag:
		var id := StringName(str(e.id))
		if seen.has(id) or trade.keeps(id) != "":
			continue
		seen[id] = true
		var laid: int = trade.mine.items.get(String(id), 0)
		var left := PlayerData.count_of(id) - laid
		if left > 0:
			thing(_bag, id, left, "Give", func(all: bool) -> void: trade.lay(id, laid + (left if all else 1)))
	if seen.is_empty():
		_bag.add_child(UiTheme.label("Nothing in it you could give.", "Caption"))
	for id: String in trade.mine.items:
		var n: int = trade.mine.items[id]
		thing(_you, StringName(id), n, "Take back", func(all: bool) -> void: trade.lay(StringName(id), 0 if all else n - 1))
	if int(trade.mine.gold) > 0:
		_you.add_child(UiTheme.label("%d gold" % trade.mine.gold))
	for id: String in trade.theirs.items:
		thing(_they, StringName(id), trade.theirs.items[id])
	if int(trade.theirs.gold) > 0:
		_they.add_child(UiTheme.label("%d gold" % trade.theirs.gold))
	if trade.is_empty(trade.mine):
		_you.add_child(UiTheme.label("Nothing yet.", "Caption"))
	if trade.is_empty(trade.theirs):
		_they.add_child(UiTheme.label("Nothing yet.", "Caption"))
	var who: String = trade.net.friend_name()
	_yes.text = "Think again" if trade.i_agree else "Agree"
	if trade.word != "":
		_said.text = trade.word
	elif trade.i_agree:
		_said.text = "You agree. Waiting for %s." % who
	elif trade.they_agree:
		_said.text = "%s agrees. Do you?" % who
	else:
		_said.text = "It changes hands once you both agree. Any change asks you both again."
	light(lit_name, _root.find_child("Gold1", true, false))      # never by itself on Agree


func _gold() -> void:
	_heads[0].text = "Your bag, %d gold" % (PlayerData.gold - int(trade.mine.gold))
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 6)
	_bag.add_child(row)
	for n: int in [1, 10, 100, 1000]:
		button(row, "+%d" % n, func() -> void: trade.lay_gold(int(trade.mine.gold) + n), "GhostButton", "Gold%d" % n).disabled = PlayerData.gold <= int(trade.mine.gold)
	button(row, "None", func() -> void: trade.lay_gold(0), "GhostButton", "Gold0").disabled = int(trade.mine.gold) == 0
