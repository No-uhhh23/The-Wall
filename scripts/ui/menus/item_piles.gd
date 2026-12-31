class_name ItemPiles
extends RefCounted
## Everything you own sorts into seven piles, the same ones in the bag, at a
## chest and at a counter. Each has a heading that folds it away. A small bag
## lies open; one with many different things in it comes folded, so it is seven
## lines to look at and not forty. What the player opens or folds by hand stays
## so (SaveGame.extra["piles"]). Nothing moves in the bag itself: piles are only
## how it is shown.
##
##     ItemPiles.of(item)                    # "ore"
##     ItemPiles.sort(PlayerData.bag)        # [{pile, entries: [[index, item, count]]}], no empty ones
##     ItemPiles.is_open("bag", "ore", many) / ItemPiles.fold("bag", "ore", many)

const ORDER := ["weapon", "armor", "supply", "ore", "part", "treasure", "keep"]
const NAMES := {
	"weapon": "Weapons", "armor": "Armour & jewellery", "supply": "Supplies", "ore": "Ore & gems",
	"part": "Herbs & hides", "treasure": "Loot & relics", "keep": "Maps & keepsakes",
}
## More different things than this and the piles come folded.
const MANY := 14
const _OF_CATEGORY := {"ore": "ore", "gem": "ore", "herb": "part", "material": "part"}
const _OF_KIND := {"weapon": "weapon", "ammo": "weapon", "armor": "armor", "consumable": "supply",
		"map": "keep", "quest": "keep"}
## Monster loot that is really stone or crystal.
const _STONES := [&"ember_shard", &"slag_core", &"obsidian_chunk", &"shimmer_shard", &"prism_dust", &"runestone"]


static func of(it: Dictionary) -> String:
	var kind: String = it.get("kind", "")
	if _OF_KIND.has(kind):
		return _OF_KIND[kind]
	var id := StringName(str(it.get("id", "")))
	if id in _STONES or ShopCatalog.is_ore(id):
		return "ore"
	if _OF_CATEGORY.has(it.get("category", "")):
		return _OF_CATEGORY[it.category]
	if kind == "loot" and (PlayerData.MOB_LOOT.has(id) or PlayerData.SAMPLE_ITEMS.has(id) or not PlayerData.AlchemyItems.get_item(id).is_empty()):
		return "part"
	return "treasure"


## The piles of a list of {id, count}, in order, each entry with its place in the list.
static func sort(list: Array) -> Array:
	var by := {}
	for i in list.size():
		var it := PlayerData.item(StringName(str(list[i].id)))
		var pile := of(it)
		if not by.has(pile):
			by[pile] = []
		by[pile].append([i, it, int(list[i].count)])
	var out := []
	for pile: String in ORDER:
		if by.has(pile):
			out.append({"pile": pile, "entries": by[pile]})
	return out


## `folded`: how it comes when the player has not touched it.
static func is_open(place: String, pile: String, folded: bool) -> bool:
	return bool(_chosen().get(place + "/" + pile, not folded))


static func fold(place: String, pile: String, folded: bool) -> void:
	_chosen()[place + "/" + pile] = not is_open(place, pile, folded)


static func _chosen() -> Dictionary:
	if not SaveGame.extra.get("piles") is Dictionary:
		SaveGame.extra["piles"] = {}
	return SaveGame.extra["piles"]


static func things(entries: Array) -> int:
	return entries.reduce(func(n: int, e: Array) -> int: return n + int(e[2]), 0)


## The line a pile folds under: an arrow, its name, how many, and while it is
## folded a glimpse of what lies in it. `extra` stands at the right end.
class Heading extends Button:
	const GLIMPSE := 7
	var _name: Label
	var _count: Label
	var _icons: Control
	var _end: HBoxContainer
	var _open := true
	var _fresh := false
	var _shown := []

	func _init() -> void:
		theme_type_variation = "ListButton"
		custom_minimum_size = Vector2(0, 40)
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var h := UiTheme.hbox(8)
		h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		h.offset_left = 26
		h.offset_right = -10
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(h)
		_name = UiTheme.label("", "Subheading")
		_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(_name)
		_count = UiTheme.label("", "Caption")
		_count.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(_count)
		_icons = Control.new()
		_icons.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_icons.resized.connect(_lay_icons)
		_icons.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(_icons)
		_end = UiTheme.hbox(6)
		_end.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(_end)

	func show_pile(pile: String, entries: Array, open: bool, glimpse := GLIMPSE) -> void:
		_open = open
		_fresh = entries.any(func(e: Array) -> bool: return PlayerData.is_new(e[1].id))
		_name.text = String(ItemPiles.NAMES[pile]).to_upper()
		_count.text = str(ItemPiles.things(entries))
		var best := []
		if not open:
			var seen := {}
			for e: Array in entries:
				if not seen.has(e[1].id) and seen.size() < glimpse:
					seen[e[1].id] = true
					best.append(e[1])
		var ids := best.map(func(it: Dictionary) -> StringName: return it.id)
		if ids != _shown:
			_shown = ids
			for c in _icons.get_children():
				_icons.remove_child(c)
				c.queue_free()
			for it: Dictionary in best:
				var g := ItemGlyph.new()
				g.pips = false      # a glimpse of what lies in the pile
				g.item = it
				g.size = Vector2(26, 26)
				g.mouse_filter = Control.MOUSE_FILTER_IGNORE
				_icons.add_child(g)
			_lay_icons()
		queue_redraw()

	## Right-aligned, only as many as the line has room for.
	func _lay_icons() -> void:
		var all := _icons.get_children()
		var fit := mini(all.size(), int(_icons.size.x / 28.0))
		for i in all.size():
			all[i].visible = i < fit
			all[i].position = Vector2(_icons.size.x - (fit - i) * 28.0, _icons.size.y * 0.5 - 13.0)

	## A small button at the right end, for the whole pile. A controller presses X instead.
	func add_action(text: String, what: Callable) -> void:
		var b := UiTheme.button(text, "ChipButton")
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.pressed.connect(what)
		_end.add_child(b)

	func _draw() -> void:
		var c := Vector2(14, size.y * 0.5)
		var pts := PackedVector2Array([Vector2(-4, -2.5), Vector2(4, -2.5), Vector2(0, 3.5)]) if _open \
				else PackedVector2Array([Vector2(-2.5, -4), Vector2(3.5, 0), Vector2(-2.5, 4)])
		draw_colored_polygon(Transform2D(0, c) * pts, UiTheme.C.gold)
		if _fresh and not _open:
			draw_circle(Vector2(4, size.y * 0.5), 2.8, UiTheme.C.gold_bright, true, -1.0, true)
