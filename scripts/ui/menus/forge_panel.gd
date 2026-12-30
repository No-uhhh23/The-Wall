extends RefCounted
## The anvil side of the trade screen: what a weapon's next level gives, what it
## costs, what you have of it and which monster drops the rest. ShopMenu fills
## its middle column with this while the UPGRADE list is showing. Rules are in
## scripts/items/weapon_upgrade.gd.

const WeaponUpgrade := preload("res://scripts/items/weapon_upgrade.gd")


## Everything under the item's heading. on_upgrade runs when the button is pressed.
## by_hand: the same, and then the player works the anvil (AnvilStation); left out where there is none.
static func fill(box: VBoxContainer, id: StringName, on_upgrade: Callable, by_hand := Callable()) -> void:
	var now := ItemCatalog.get_item(id)
	var level := WeaponUpgrade.level_of(id)
	box.add_child(_pips(level))
	if level >= WeaponUpgrade.MAX_LEVEL:
		_stats(box, now, {})
		box.add_child(UiTheme.label("Fully upgraded. There is nothing more Holt can teach this steel.", "Italic", true))
		return
	_stats(box, now, ItemCatalog.get_item(ItemCatalog.upgraded_id(id, level + 1)))
	box.add_child(UiTheme.spacer(2))
	box.add_child(UiTheme.label("NEEDED FOR +%d" % (level + 1), "Subheading"))
	box.add_child(UiTheme.divider(false))
	var n := WeaponUpgrade.needs(id)
	for e in n.items:
		box.add_child(_need_row(e.id, int(e.count)))
	var b := UiTheme.button("UPGRADE TO +%d  ·  %d GOLD" % [level + 1, int(n.gold)], "PrimaryButton")
	var why := WeaponUpgrade.blocker(id)
	b.disabled = why != ""
	b.pressed.connect(on_upgrade)
	box.add_child(UiTheme.spacer(4))
	box.add_child(b)
	if by_hand.is_valid() and why == "":
		var own := UiTheme.button("WORK THE ANVIL YOURSELF", "GhostButton")
		own.tooltip_text = "The same upgrade for the same price, by your own hand. Clean work leaves ore over."
		own.pressed.connect(by_hand)
		box.add_child(own)
		box.add_child(UiTheme.label("Clean work leaves ore over.", "Caption", true))
	if why != "":
		box.add_child(_coloured(why, "Caption", UiTheme.C.bad))


## Five diamonds, one lit per level.
static func _pips(level: int) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, 18)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func() -> void:
		for i in WeaponUpgrade.MAX_LEVEL:
			UiTheme.draw_diamond(c, Vector2(10 + i * 22, 9), 6.0, UiTheme.C.gold if i < level else UiTheme.C.faint, i < level))
	return c


static func _stats(box: VBoxContainer, now: Dictionary, next: Dictionary) -> void:
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 2)
	for k in ["damage", "poise", "crit_chance", "block_reduction"]:
		var a := float(now.stats.get(k, 0.0))
		var b := float(next.get("stats", {}).get(k, a))
		# The two that always climb, and the others when this step changes them.
		if not k in ["damage", "poise"] and absf(b - a) < 0.0005:
			continue
		var nm := UiTheme.label({"crit_chance": "Critical", "block_reduction": "Block"}.get(k, PlayerData.STAT_NAMES.get(k, String(k).capitalize())), "Caption")
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(nm)
		grid.add_child(UiTheme.label(_num(k, a), "StatValue"))
		var then := _coloured("to " + _num(k, b) if b > a else "", "Caption", UiTheme.C.good)
		then.autowrap_mode = TextServer.AUTOWRAP_OFF      # a wrapping label in a grid shrinks to one letter a line
		grid.add_child(then)
	box.add_child(grid)


static func _num(stat: String, v: float) -> String:
	if stat in ["crit_chance", "block_reduction"]:
		return "%d%%" % roundi(v * 100.0)
	return ("%.1f" % v).trim_suffix(".0")


## Icon, name, "2 / 4", and underneath who drops it.
static func _need_row(id: StringName, count: int) -> Control:
	var it := PlayerData.item(id)
	var have := PlayerData.count_of(id)
	var h := UiTheme.hbox(10)
	var g := ItemGlyph.new()
	g.item = it
	g.custom_minimum_size = Vector2(34, 34)
	g.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	h.add_child(g)
	var v := UiTheme.vbox(-2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(_coloured(it.name, "", UiTheme.rarity_color(it.rarity).lerp(UiTheme.C.ivory, 0.3)))
	v.add_child(UiTheme.label("From " + WeaponUpgrade.source_text(id), "Caption", true))
	h.add_child(v)
	h.add_child(_coloured("%d / %d" % [have, count], "StatValue", UiTheme.C.good if have >= count else UiTheme.C.bad))
	return h


static func _coloured(text: String, variation: String, col: Color) -> Label:
	var l := UiTheme.label(text, variation, variation == "Caption")
	l.add_theme_color_override("font_color", col)
	return l
