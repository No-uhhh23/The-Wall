extends RefCounted
## The page for harnesses and backpacks (scripts/items/outfitting.gd): what one
## gives, what it needs and what you have of that. The trade screen shows it with
## a button to buy; the bag shows it when you pick a closed slot, with who to see.

const Outfitting := preload("res://scripts/items/outfitting.gd")
const ForgePanel := preload("res://scripts/ui/menus/forge_panel.gd")


## Everything under the heading. on_buy: what the button does; leave it out where
## nothing can be bought, and the page says where to go instead. The button goes
## into foot, which the caller keeps in sight while the page scrolls.
static func fill(box: VBoxContainer, kind: String, index: int, on_buy := Callable(), foot: VBoxContainer = null) -> void:
	var step: Dictionary = Outfitting.STEPS[kind][index]
	var owned := Outfitting.level(kind)
	box.add_child(ForgePanel._coloured(Outfitting.gives(kind, index), "", UiTheme.C.good.lerp(UiTheme.C.ivory, 0.25)))
	if kind == "arms":
		box.add_child(UiTheme.label("One more weapon ready to hand, with its own shield or second blade. Switch in the middle of a fight with %s." % _key("swap_weapon"), "Caption", true))
	box.add_child(UiTheme.label(step.text, "Italic", true))
	if index < owned:
		box.add_child(ForgePanel._coloured("Yours.", "", UiTheme.C.gold))
		return
	if index > owned:
		box.add_child(UiTheme.label("First comes the %s." % Outfitting.STEPS[kind][owned].name, "Muted", true))
	box.add_child(UiTheme.spacer(2))
	box.add_child(UiTheme.label("NEEDED", "Subheading"))
	box.add_child(UiTheme.divider(false))
	if int(step.get("bosses", 0)) > 0:
		box.add_child(_boss_row(int(step.bosses)))
	for e in step["items"]:
		box.add_child(ForgePanel._need_row(e[0], int(e[1])))
	if on_buy.is_valid():
		if index > owned:
			return
		var b := UiTheme.button("HAVE IT SEWN  ·  %d GOLD" % int(step.gold), "PrimaryButton")
		var why := Outfitting.blocker(kind)
		b.disabled = why != ""
		b.pressed.connect(on_buy)
		foot = foot if foot else box
		foot.add_child(b)
		if why != "":
			foot.add_child(ForgePanel._coloured(why, "Caption", UiTheme.C.bad))
		return
	var price := UiTheme.hbox(8)
	var nm := UiTheme.label("Price", "Caption")
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	price.add_child(nm)
	price.add_child(UiTheme.gold_amount(int(step.gold), 16))
	box.add_child(price)
	box.add_child(UiTheme.label("%s sews it, on Lantern Way in the outpost." % Outfitting.keeper_text(kind), "Muted", true))


static func _key(action: String) -> String:
	return Controls.binding_text(action).split(" / ")[0]


static func _boss_row(need: int) -> Control:
	var have := PlayerData.bosses_slain.size()
	var h := UiTheme.hbox(10)
	var l := UiTheme.label(Outfitting.bosses_text(need), "", true)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	h.add_child(ForgePanel._coloured("%d / %d" % [mini(have, need), need], "StatValue", UiTheme.C.good if have >= need else UiTheme.C.bad))
	return h
