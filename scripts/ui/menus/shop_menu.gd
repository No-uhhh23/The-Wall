class_name ShopMenu
extends CanvasLayer
## The trade screen: a merchant's wares on the left, your pack on the right,
## the item up close in the middle. Same glass and gold as the GameMenu.
##
##     var shop := ShopMenu.new()
##     add_child(shop)
##     await shop.trade(ShopCatalog.get_shop("emberforge"))   # returns when closed
##
## Click (or arrow keys) to look, double-click / Enter / right-click to buy or
## sell one, Shift sells or buys the whole stack. Esc or E to leave.
## Rules and prices live in ShopCatalog; this file is only the screen.
## The smith's screen has a second list, UPGRADE (key U): your weapons, with
## the recipe for the next level in the middle (forge_panel.gd). Better racks
## you haven't earned yet are listed under the wares with what opens them.

signal closed

const WeaponUpgrade := preload("res://scripts/items/weapon_upgrade.gd")
const ForgePanel := preload("res://scripts/ui/menus/forge_panel.gd")
const Outfitting := preload("res://scripts/items/outfitting.gd")
const OutfitPanel := preload("res://scripts/ui/menus/outfit_panel.gd")
const InventoryTab := preload("res://scripts/ui/menus/tabs/inventory_tab.gd")
const BACKDROP_SHADER := "res://scenes/ui/menus/menu_backdrop.gdshader"

var shop: Dictionary = {}
var is_open := false
## Frame the last trade screen closed on, so the key that closed it does not
## also open the GameMenu.
static var closed_frame := -1

var _root: Control
var _backdrop: ColorRect
var _sheet: Control
var _keeper: Label
var _title: Label
var _greeting: Label
var _gold_box: HBoxContainer
var _wares: VBoxContainer
var _pack: VBoxContainer
var _theirs: RowList
var _yours: RowList
var _sell_loot: Button
var _more_for_loot: Label      # Quillon pays more
var _detail: VBoxContainer
var _detail_foot: VBoxContainer      # stays in sight under the detail, however long that is
var _note: Label
var _pack_caption: Label
var _group := ButtonGroup.new()
var _sel := {}            # {side: "wares"|"back"|"pack"|"locked"|"forge", index, id}
var _forging := false     # the left list shows your weapons instead of the wares
var _tabs: HBoxContainer
var _wares_heading: Label
var _tab_hint: Control
var _body: HBoxContainer
var _tab_home: HBoxContainer      # where the tabs stand when there is room
var _narrow := false              # a large interface: one list and the middle; the tabs in the header turn to the other
var _on_pack := false             # there, your side is up
var _margins: MarginContainer
var _wide_hints: Array[Control] = []
var _tween: Tween
var _note_tween: Tween
var _controller: Node
var _saved_mouse := Input.MOUSE_MODE_CAPTURED
var _last_click := {"msec": 0, "key": ""}


func _init() -> void:
	layer = 52
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("modal_ui")


func _ready() -> void:
	_build()
	_theirs = RowList.new(_wares, _is_picked)
	_yours = RowList.new(_pack, _is_picked)
	_root.visible = false
	get_viewport().size_changed.connect(func() -> void:
		if is_open:
			_fit()
			_shown = []
			_detail_due = true
			set_process(true))
	PlayerData.notifier.changed.connect(func(_s: String) -> void:
		if is_open:
			_queue_refresh())
	var tree := get_tree()
	var at := 0
	while ShopCatalog.learn(at, 6):
		at += 6
		await tree.process_frame
	for one: Dictionary in ShopCatalog.SHOPS:
		await tree.process_frame
		ShopCatalog.locked(one)
		ShopCatalog.wares(one)


## A trade changes gold, the bag and the shop's stock at once: rebuild the
## lists once, at the end of the frame, and keep keyboard focus on the same row.
var _refresh_queued := false


func _queue_refresh() -> void:
	if _refresh_queued:
		return
	_refresh_queued = true
	(func() -> void:
		_refresh_queued = false
		if not is_open:
			return
		var on := _root.get_viewport().gui_get_focus_owner()
		var had_focus := on is Button and _root.is_ancestor_of(on) and not on is ItemPiles.Heading      # a heading keeps it by itself
		_refresh()
		if had_focus:
			_focus_selected()).call_deferred()


func _focus_selected() -> void:
	if _sel.is_empty() or not (_theirs.focus(_sel.side, _sel.index) or _yours.focus(_sel.side, _sel.index)):
		_focus_first()


## Opens the screen for `which` and returns when the player leaves.
func trade(which: Dictionary) -> void:
	open(which)
	await closed


func open(which: Dictionary) -> void:
	shop = which
	_folds = {}
	_wanted = {}
	PlayerData.ensure_started()
	_sel = {}
	_forging = _has_work() and shop.get("sells", []).is_empty()      # nothing on the counter: straight to the work
	_keeper.text = String(shop.get("keeper", "Merchant")).to_upper()
	_title.text = shop.get("title", "")
	_greeting.text = "\u201c%s\u201d" % shop.get("greeting", "") if shop.get("greeting", "") != "" else ""
	_note.text = ""
	if not is_open:
		is_open = true
		_saved_mouse = Input.mouse_mode
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_hold_player(true)
		_root.visible = true
		_on_pack = _forging == false and shop.get("sells", []).is_empty()
		_fit()
		_animate(true)
		UiSfx.play("open")
	_refresh_wares()
	_pack_due = true
	_focus_first.call_deferred()


func close() -> void:
	if not is_open:
		return
	is_open = false
	closed_frame = Engine.get_process_frames()
	PlayerData.save()
	_hold_player(false)
	Input.mouse_mode = _saved_mouse
	_animate(false)
	UiSfx.play("close")
	closed.emit()


func _input(event: InputEvent) -> void:
	if is_open and PlayerData.is_favorite_key(event) and _sel.get("side", "") == "pack":
		PlayerData.toggle_favorite(_sel.id)
		_queue_refresh()
		get_viewport().set_input_as_handled()
		return
	if is_open and event is InputEventJoypadButton and event.pressed:
		_pad_input(event)
	if not is_open or not event is InputEventKey or not event.pressed or event.echo:
		return
	var k: int = event.physical_keycode
	if k == KEY_ESCAPE or k == KEY_E or k == KEY_TAB:
		close()
		get_viewport().set_input_as_handled()
	elif k == KEY_U and _pages().size() > 1:
		_turn(1)
		get_viewport().set_input_as_handled()
	elif k == KEY_ENTER or k == KEY_KP_ENTER or k == KEY_SPACE:
		_act(event.shift_pressed)
		get_viewport().set_input_as_handled()


## A trades one, X the whole stack, the shoulder buttons turn the page, B leaves. A on anything but goods presses it.
func _pad_input(event: InputEventJoypadButton) -> void:
	var on := _root.get_viewport().gui_get_focus_owner()
	var goods: bool = on != null and on.has_meta("side") and on.get_meta("side") != "pile"
	if Controls.leaves(event):
		close()
	elif event.button_index in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER] and _pages().size() > 1:
		if _narrow:
			_turn(1 if event.button_index == JOY_BUTTON_RIGHT_SHOULDER else -1)
		else:
			_set_forging(event.button_index == JOY_BUTTON_RIGHT_SHOULDER)
	elif goods and event.button_index in [JOY_BUTTON_A, JOY_BUTTON_X]:
		_act(event.button_index == JOY_BUTTON_X)
	else:
		return
	get_viewport().set_input_as_handled()


# --- A large interface ------------------------------------------------------

const ROOM_FOR_THREE := 1010.0      # narrower than that, two parts at a time


## What the tabs turn to: "wares", "work" (upgrades, harnesses, packs), and your side where it has no place of its own.
func _pages() -> Array:
	var out := []
	if not _narrow or not shop.get("sells", []).is_empty():
		out.append("wares")
	if _has_work():
		out.append("work")
	if _narrow:
		out.append("pack")
	return out


func _page() -> String:
	return "pack" if _narrow and _on_pack else ("work" if _forging else "wares")


func _turn(by: int) -> void:
	var all := _pages()
	_show_page(all[posmod(all.find(_page()) + by, all.size())])


func _show_page(page: String) -> void:
	var was := _on_pack
	_on_pack = page == "pack"
	if not _on_pack and _forging != (page == "work"):
		_set_forging(page == "work")
	_dress_tabs()
	if was != _on_pack:
		_focus_first()


func _dress_tabs() -> void:
	var all := _pages()
	for b: Button in _tabs.get_children():
		b.visible = b.get_meta("page") in all
		b.set_pressed_no_signal(b.get_meta("page") == _page())
	_tabs.visible = all.size() > 1
	_tab_hint.visible = all.size() > 1
	_wares_heading.visible = _narrow or not _has_work()
	_wares_heading.text = "WARES" if not (_narrow and _forging) else "YOUR WEAPONS" if not shop.has("outfits") else "MADE FOR YOU"
	_body.get_child(0).visible = not (_narrow and _on_pack)
	_body.get_child(2).visible = not _narrow or _on_pack


func _fit() -> void:
	_narrow = _root.get_viewport_rect().size.x < ROOM_FOR_THREE
	for side in ["left", "right"]:
		_margins.add_theme_constant_override("margin_" + side, 20 if _narrow else 54)
	_margins.add_theme_constant_override("margin_top", 10 if _narrow else 28)
	_margins.add_theme_constant_override("margin_bottom", 8 if _narrow else 14)
	_title.visible = not _narrow
	_greeting.visible = not _narrow
	_body.get_child(1).custom_minimum_size.x = 335.0 if _narrow else 380.0
	for c in _wide_hints:
		c.visible = not _narrow
	var home := _keeper.get_parent().get_parent() if _narrow else _tab_home
	if _tabs.get_parent() != home:
		_tabs.reparent(home, false)
		if _narrow:
			home.move_child(_tabs, 1)
	_dress_tabs()


# --- The anvil --------------------------------------------------------------

func _set_forging(on: bool) -> void:
	if _forging == on:
		return
	_forging = on
	_on_pack = false
	_sel = {}
	_refresh()
	_focus_first()


## Whether this keeper makes things to order: weapon upgrades, harnesses, packs.
func _has_work() -> bool:
	return shop.get("forge", false) or shop.has("outfits")


func _sew() -> void:
	var kind: String = shop.outfits
	if int(_sel.index) != Outfitting.level(kind):
		_say("That one is yours already." if int(_sel.index) < Outfitting.level(kind) else "First comes the %s." % Outfitting.next(kind).name, false)
		UiSfx.play("deny")
		return
	var err := Outfitting.buy(kind)
	if err != "":
		_say(err, false)
		UiSfx.play("deny")
		return
	ShopCatalog._after_trade()
	_say("%s: %s." % [Outfitting.STEPS[kind][_sel.index].name, Outfitting.gives(kind, _sel.index)], true)
	UiSfx.play("equip")
	_pulse_gold()
	_queue_refresh()


func _forge() -> void:
	var list := WeaponUpgrade.owned()
	if _sel.index >= list.size():
		return
	var entry: Dictionary = list[_sel.index]
	var err := WeaponUpgrade.upgrade(entry)
	if err != "":
		_say(err, false)
		UiSfx.play("deny")
		return
	ShopCatalog._after_trade()
	var id := ItemCatalog.upgraded_id(entry.id, WeaponUpgrade.level_of(entry.id) + 1)
	_say("%s, fresh off the anvil." % ItemCatalog.get_item(id).name, true)
	_sel.id = id
	UiSfx.play("coin")
	_pulse_gold()
	_keep_selection()
	_queue_refresh()


## The anvil one can work oneself (AnvilStation), if there is one here.
func _anvil() -> Node:
	return get_tree().get_first_node_in_group("anvil_station")


## The upgrade is made and paid for first, so nothing that happens at the anvil can cost anything.
func _by_hand() -> void:
	var list := WeaponUpgrade.owned()
	var station := _anvil()
	if station == null or station.is_open or _sel.get("side", "") != "forge" or _sel.index >= list.size():
		return
	var entry: Dictionary = list[_sel.index]
	var needs := WeaponUpgrade.needs(entry.id)
	var err := WeaponUpgrade.upgrade(entry)
	if err != "":
		_say(err, false)
		UiSfx.play("deny")
		return
	ShopCatalog._after_trade()
	close()
	_root.visible = false
	station.work(ItemCatalog.upgraded_id(entry.id, WeaponUpgrade.level_of(entry.id) + 1), needs.items[0].id, int(needs.items[0].count))


# --- Trading ----------------------------------------------------------------

func _sell_all_loot() -> void:
	var sold := ShopCatalog.sell_loot(shop)
	if sold[0] == 0:
		return
	_say("Sold %d piece%s of loot for %d gold." % [sold[0], "" if sold[0] == 1 else "s", sold[1]], true)
	UiSfx.play("coin")
	_pulse_gold()
	if not _sel.is_empty():
		_keep_selection()
	_queue_refresh()


func _act(whole_stack := false) -> void:
	if _sel.is_empty():
		return
	if _sel.side == "forge":
		_forge()
		return
	if _sel.side == "outfit":
		_sew()
		return
	if _sel.side == "locked":
		_say(_unlock_text(int(_sel.index)), false)
		UiSfx.play("deny")
		return
	if _sel.side == "pack" and _sel.index < PlayerData.bag.size() and StringName(PlayerData.bag[_sel.index].id) != _sel.id:
		_keep_selection()      # the bag has moved under it: look again first
		_queue_refresh()
		return
	var err := ""
	var it := PlayerData.item(_sel.id)
	match _sel.side:
		"wares":
			var n := 1
			if whole_stack:
				n = _stack_count("wares", _sel.index)
				n = mini(n, PlayerData.gold / maxi(ShopCatalog.buy_price(it), 1))
				if it.kind == "ammo":
					n = mini(n, ShopCatalog.ARROW_BUNDLE)
				n = maxi(n, 1)
			err = ShopCatalog.buy(shop, _sel.id, n)
			if err == "":
				_say("Bought %s%s for %d gold." % [it.name, "" if n == 1 else " x%d" % n, ShopCatalog.buy_price(it) * n], true)
		"back":
			var n := _stack_count("back", _sel.index) if whole_stack else 1
			var price := int(ShopCatalog.buyback(shop)[_sel.index].price) if _sel.index < ShopCatalog.buyback(shop).size() else 0
			err = ShopCatalog.buy_back(shop, _sel.index, n)
			if err == "":
				_say("Bought back %s for %d gold." % [it.name, price * n], true)
		"pack":
			var n := _stack_count("pack", _sel.index) if whole_stack else 1
			var price := ShopCatalog.sell_price(shop, it)
			err = ShopCatalog.sell(shop, _sel.index, n)
			if err == "":
				_say("Sold %s%s for %d gold." % [it.name, "" if n == 1 else " x%d" % n, price * n], true)
	if err != "":
		_say(err, false)
		UiSfx.play("deny")
		return
	UiSfx.play("coin")
	_pulse_gold()
	_keep_selection()
	_queue_refresh()


func _stack_count(side: String, index: int) -> int:
	match side:
		"wares":
			var w := ShopCatalog.wares(shop)
			return int(w[index].count) if index < w.size() else 1
		"back":
			var b := ShopCatalog.buyback(shop)
			return int(b[index].count) if index < b.size() else 1
		"pack":
			return int(PlayerData.bag[index].count) if index < PlayerData.bag.size() else 1
	return 1


## After a trade the lists shift; keep pointing at the same item if it is still
## there, otherwise at whatever took its place.
func _keep_selection() -> void:
	var list := _side_ids(_sel.side)
	if _sel.side == "pack" and not _sel.id in list:      # the next one in sight, not the next in the bag
		var next := _yours.beside("pack", _sel.index)
		_sel = {} if next.is_empty() or not next.id in list else {"side": "pack", "index": list.find(next.id), "id": next.id}
		return
	var i: int = _sel.index if _sel.index < list.size() and list[_sel.index] == _sel.id else list.find(_sel.id)
	if i < 0:
		i = mini(_sel.index, list.size() - 1)
	if i < 0:
		_sel = {}
	else:
		_sel = {"side": _sel.side, "index": i, "id": list[i]}


func _side_ids(side: String) -> Array:
	match side:
		"wares":
			return ShopCatalog.wares(shop).map(func(e): return StringName(e.id))
		"back":
			return ShopCatalog.buyback(shop).map(func(e): return StringName(e.id))
		"pack":
			return PlayerData.bag.map(func(e): return StringName(e.id))
		"outfit":
			return Outfitting.STEPS[shop.outfits].map(func(e): return e.id)
		"forge":
			return WeaponUpgrade.owned().map(func(e): return StringName(e.id))
		"locked":
			return ShopCatalog.locked(shop).map(func(e): return StringName(e.id))
	return []


# --- Refresh ----------------------------------------------------------------

func _refresh() -> void:
	_refresh_wares()
	_refresh_pack()


func _refresh_wares() -> void:
	for c in _gold_box.get_children():
		c.queue_free()
	_gold_box.add_child(UiTheme.gold_amount(PlayerData.gold, 22))

	_tabs.get_child(1).text = {"arms": "HARNESSES", "pack": "PACKS"}.get(shop.get("outfits", ""), "UPGRADE")
	_dress_tabs()
	if _forging and shop.has("outfits"):
		_fill_outfits()
	elif _forging:
		_fill_forge()
	else:
		_fill_wares()

	_theirs.lay()
	set_process(true)
	_detail_due = true


func _refresh_pack() -> void:
	_pack_due = false
	var sellable := 0
	for p: Dictionary in ItemPiles.sort(PlayerData.bag):
		var prices: Array = p.entries.map(func(e: Array) -> int: return 0 if PlayerData.is_favorite(e[1].id) else ShopCatalog.sell_price(shop, e[1]))
		var wanted := prices.any(func(n: int) -> bool: return n > 0)
		if wanted:
			_wanted[p.pile] = true
		# What this keeper buys lies open, the rest comes folded; by hand it holds for this visit.
		var open: bool = _folds.get(p.pile, _wanted.has(p.pile))
		_yours.heading(p.pile, [open, p.entries.map(func(e: Array) -> Array: return [e[1].id, e[2], PlayerData.is_new(e[1].id)])], _heading.bind(p.pile, p.entries, open))
		for k in p.entries.size():
			var it: Dictionary = p.entries[k][1]
			var price: int = prices[k]
			if price > 0:
				sellable += 1
			if open:
				_line("pack", p.entries[k][0], it, p.entries[k][2], price, price > 0, true,
						"best price" if shop.has("ore_rate") and ShopCatalog.is_ore(it.id)
						else ("collector's bounty" if ShopCatalog.collector_bounty(shop, it) else ""))
	if PlayerData.bag.is_empty():
		_yours.other(_empty.bind("Your pack is empty."))
	_yours.lay()
	set_process(true)
	var loot := ShopCatalog.loot_for(shop)
	_sell_loot.visible = not loot.is_empty()
	var here: int = loot.reduce(func(sum: int, e: Dictionary) -> int: return sum + e.gold, 0)
	var there: int = loot.reduce(func(sum: int, e: Dictionary) -> int: return sum + int(PlayerData.item(e.id).value) * e.count, 0)
	_sell_loot.text = "SELL ALL LOOT  ·  %d GOLD" % here
	_more_for_loot.visible = there > here
	_more_for_loot.text = "Quillon at the Loot Exchange gives %d for it." % there
	_pack_caption.text = "%d / %d slots  ·  %s" % [PlayerData.bag.size(), PlayerData.bag_capacity,
			("%d %s will buy" % [sellable, "thing they" if sellable == 1 else "things they"]) if sellable > 0 else "nothing they want"]


## Your weapons, worn ones first, for the anvil.
func _fill_forge() -> void:
	var list := WeaponUpgrade.owned()
	if list.is_empty():
		_theirs.other(_empty.bind("Bring a weapon, worn or in your pack, and %s will look at it." % shop.get("keeper", "the smith")))
	for i in list.size():
		var id: StringName = list[i].id
		var level := WeaponUpgrade.level_of(id)
		var tag := ("ready" if list[i].has("set") else "in hand") if list[i].slot != "" else ""
		if level >= WeaponUpgrade.MAX_LEVEL:
			tag = "fully upgraded"
		elif WeaponUpgrade.blocker(id) == "":
			tag = "ready for +%d" % (level + 1)
		var cost := int(WeaponUpgrade.needs(id).get("gold", 0))
		_line("forge", i, PlayerData.item(id), 1, cost, PlayerData.gold >= cost, false, tag)


## What Gideon and Bram sew: the ones you have, the next, and the rest.
func _fill_outfits() -> void:
	var kind: String = shop.outfits
	var have := Outfitting.level(kind)
	for i in Outfitting.STEPS[kind].size():
		var it := Outfitting.as_item(kind, i)
		var tag := "yours" if i < have else ("ready to be sewn" if i == have and Outfitting.blocker(kind) == "" else "")
		_line("outfit", i, it, 1, 0 if i < have else int(it.value), i == have and PlayerData.gold >= int(it.value), false, tag, i > have)


func _unlock_text(index: int) -> String:
	var list := ShopCatalog.locked(shop)
	if index >= list.size():
		return ""
	var r: Dictionary = ShopCatalog.RANKS[list[index].rank]
	return "%s: opens once you have earned %d gold in all. %d to go." % [r.name, r.earned, int(r.earned) - PlayerData.gold_earned]


func _fill_wares() -> void:
	var wares := ShopCatalog.wares(shop)
	var back := ShopCatalog.buyback(shop)
	if wares.is_empty() and shop.get("sells", []).is_empty():
		_theirs.other(_empty.bind("%s doesn't sell anything. Bring what you found beyond the Wall." % shop.get("keeper", "This merchant")))
	elif wares.is_empty():
		_theirs.other(_empty.bind("Sold out for today. New stock arrives after a night's rest."))
	for i in wares.size():
		var it := ShopCatalog._fact(StringName(wares[i].id))
		var price := ShopCatalog.buy_price(it)
		_line("wares", i, it, int(wares[i].count), price, PlayerData.gold >= price, wares[i].count > 1 or it.kind in ["consumable", "map"])
	if not back.is_empty():
		_theirs.other(UiTheme.spacer.bind(8))
		_theirs.other(_section_label.bind("Buy back"))
		for i in back.size():
			var it := PlayerData.item(StringName(back[i].id))
			_line("back", i, it, int(back[i].count), int(back[i].price), PlayerData.gold >= int(back[i].price), true)
	# The racks still closed, each under what opens it.
	var shut := ShopCatalog.locked(shop)
	var last := -1
	for i in shut.size():
		if shut[i].rank != last:
			last = shut[i].rank
			var r: Dictionary = ShopCatalog.RANKS[last]
			_theirs.other(UiTheme.spacer.bind(8))
			_theirs.other(_section_label.bind("%s  ·  %d gold earned" % [r.name, r.earned]))
			_theirs.other(UiTheme.label.bind("You have earned %d in all. Spending doesn't count against you." % PlayerData.gold_earned, "Caption", true))
		var it := ShopCatalog._fact(shut[i].id)
		_line("locked", i, it, 1, ShopCatalog.buy_price(it), false, false, "locked")


# --- The two lists (RowList) ------------------------------------------------

const BUILD_MS := 3.0          # for new rows, in one frame

var _detail_due := false
var _pack_due := false                # on opening your side follows a frame later


var _folds := {}         # pile -> opened or folded by hand on this visit
var _wanted := {}        # piles this keeper buys from: they stay open when the last such thing is sold


func _heading(pile: String, entries: Array, open: bool) -> Button:
	var h := ItemPiles.Heading.new()
	h.show_pile(pile, entries, open, 5)
	h.set_meta("side", "pile")
	h.set_meta("index", -1)
	h.pressed.connect(func() -> void:
		_folds[pile] = not open
		UiSfx.play("click")
		_queue_refresh())
	return h


func _line(side: String, index: int, it: Dictionary, count: int, price: int, ok: bool, show_count: bool, tag := "", faint := false) -> void:
	var says := [it.name, count, price, ok, show_count, tag, faint]
	if side in ["pack", "wares", "back"]:
		says.append_array([PlayerData.is_favorite(it.id), GearCompare.beats_worn(it.id)])
	(_yours if side == "pack" else _theirs).row(side, index, it.id, says, _row.bind(side, index, it, count, price, ok, show_count, tag, faint))


func _is_picked(side: String, index: int) -> bool:
	return not _sel.is_empty() and _sel.side == side and _sel.index == index


func _process(_delta: float) -> void:
	_theirs.take_down()
	_yours.take_down()
	if not is_open:
		set_process(_theirs.busy() or _yours.busy())
		return
	if RowList.laid_now():
		return      # enough for one frame
	if _pack_due:
		_refresh_pack()
		if _sel.is_empty():      # nothing on the counter
			_focus_first()
		return
	if _detail_due:      # a frame of its own
		_detail_due = false
		_show_detail()
		return
	RowList.build([_theirs, _yours], BUILD_MS)
	if not _theirs.busy() and not _yours.busy():
		set_process(false)


func _clear(box: Container) -> void:
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()


func _empty(text: String) -> Label:
	var l := UiTheme.label(text, "Italic", true)
	l.add_theme_color_override("font_color", UiTheme.C.dim)
	l.custom_minimum_size.x = 200
	return l


func _section_label(text: String) -> Control:
	var v := UiTheme.vbox(0)
	v.add_child(UiTheme.label(text.to_upper(), "Subheading", true))      # wraps: a long rank name used to widen the whole column
	v.add_child(UiTheme.divider(false))
	return v


## One line in a list: icon, name, count, price.
func _row(side: String, index: int, it: Dictionary, count: int, price: int, ok: bool, show_count: bool, tag := "", faint := false) -> Button:
	var b := Button.new()
	b.theme_type_variation = "ListButton"
	b.toggle_mode = true
	b.button_group = _group
	b.custom_minimum_size = Vector2(0, 50)
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.set_meta("side", side)
	b.set_meta("index", index)
	var h := UiTheme.hbox(10)
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 8
	h.offset_right = -10
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h)
	var g := ItemGlyph.new()
	g.item = it
	g.custom_minimum_size = Vector2(36, 36)
	g.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if side in ["pack", "wares", "back"]:
		g.mark(it.id, side == "pack")
	h.add_child(g)
	var names := UiTheme.vbox(-2)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	names.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var nm := UiTheme.label(it.name + (("  x%d" % count) if show_count and count > 1 else ""), "")
	nm.add_theme_color_override("font_color", UiTheme.rarity_color(it.rarity).lerp(UiTheme.C.ivory, 0.3))
	nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	names.add_child(nm)
	var sub := UiTheme.label(_kind_line(it) + ("  ·  " + tag if tag != "" else ""), "Caption")
	sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if tag.begins_with("best") or tag.begins_with("ready ") or tag == "yours":
		sub.add_theme_color_override("font_color", UiTheme.C.gold)
	if side == "locked" or faint:
		b.modulate = Color(1, 1, 1, 0.55)
	sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	names.add_child(sub)
	h.add_child(names)
	if price > 0:
		var p := UiTheme.gold_amount(price, 16)
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if not ok:
			p.modulate = Color(1.0, 0.55, 0.5, 0.85) if side != "pack" else Color(1, 1, 1, 0.35)
		h.add_child(p)
	elif side in ["forge", "outfit"]:
		pass   # fully upgraded: nothing left to pay
	else:
		var no := UiTheme.label("favourite" if side == "pack" and PlayerData.is_favorite(it.id) else "not wanted", "Caption")
		no.add_theme_color_override("font_color", UiTheme.C.faint)
		h.add_child(no)
		b.modulate = Color(1, 1, 1, 0.6)
	b.focus_entered.connect(func(): _select(side, b.get_meta("index"), it.id))
	b.pressed.connect(func():
		var at: int = b.get_meta("index")      # it may have moved up since
		var key := "%s:%d" % [side, at]
		_select(side, at, it.id)
		var now := Time.get_ticks_msec()
		if _last_click.key == key and now - int(_last_click.msec) < 400:
			_act(Input.is_key_pressed(KEY_SHIFT))
			_last_click = {"msec": 0, "key": ""}
		else:
			_last_click = {"msec": now, "key": key})
	b.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_RIGHT:
			_select(side, b.get_meta("index"), it.id)
			_act(ev.shift_pressed))
	return b


static func _kind_line(it: Dictionary) -> String:
	if it.kind == "outfit":
		var step := int(String(it.id).right(1)) - 1
		return Outfitting.gives("arms", step) if String(it.id).contains("arms") else "%d more spaces" % Outfitting.STEPS.pack[step].room
	var parts: Array = [String(it.rarity).capitalize()]
	if it.weapon_type != "":
		parts.append(String(it.weapon_type).capitalize())
	elif it.slot != "":
		parts.append(PlayerData.SLOT_NAMES.get(it.slot, ""))
	else:
		parts.append(PlayerData.KIND_NAMES.get(it.kind, "Item"))
	if it.has("tier"):
		parts.append("Tier %d" % int(it.tier))
	return "  ·  ".join(parts)


func _select(side: String, index: int, id: StringName) -> void:
	if not _sel.is_empty() and _sel.side == side and _sel.index == index:
		return
	_sel = {"side": side, "index": index, "id": id}
	for list in [_wares, _pack]:
		for c in list.get_children():
			if c is Button:
				c.set_pressed_no_signal(c.get_meta("side") == side and c.get_meta("index") == index)
	_detail_due = true
	set_process(true)


func _focus_first() -> void:
	for list: RowList in ([_yours] if _on_pack else [_theirs]) if _narrow else [_theirs, _yours]:
		var e := list.first()
		if not e.is_empty():
			list.focus(e.side, e.index)
			_select(e.side, e.index, e.id)      # it may have had the focus since the last visit
			return
	if not _narrow or _on_pack:      # every pile is folded: the first heading
		_yours.focus_place(0)


# --- Detail -----------------------------------------------------------------

## What the page in the middle was last written for: after a trade only its foot changes.
var _shown := []
var _actions: Control


func _show_detail() -> void:
	var worn_there: Array = PlayerData.equipment.values()
	var now := [shop.get("id", ""), _sel.get("side", ""), _sel.get("id", &""), worn_there] if _sel.get("side", "") in ["wares", "back", "pack", "locked"] else []
	if now.is_empty() or now != _shown or not is_instance_valid(_actions):
		_shown = now
		_write_detail()
		if now.is_empty() or _sel.is_empty():
			return
	elif _actions:
		_actions.get_parent().remove_child(_actions)
		_actions.queue_free()
	_actions = _write_actions(PlayerData.item(_sel.id))
	(_detail_foot if _narrow else _detail).add_child(_actions)      # little room: the button stays in sight


func _write_detail() -> void:
	_clear(_detail)
	_clear(_detail_foot)
	if _sel.is_empty():
		_detail.add_child(UiTheme.spacer(80))
		var hint := UiTheme.label("Pick something from either side to see it up close.", "Italic", true)
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_detail.add_child(hint)
		var hint2 := UiTheme.label("", "Muted", true)
		Controls.say(hint2, "Press A to buy or sell one, X for the whole stack." if Controls.on_pad else "Double-click to buy or sell one. Hold Shift for the whole stack.")
		hint2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_detail.add_child(hint2)
		return
	var it := PlayerData.item(_sel.id) if _sel.side != "outfit" else Outfitting.as_item(shop.outfits, _sel.index)
	PlayerData.look_at(it.id)
	var rc := UiTheme.rarity_color(it.rarity)
	var head := UiTheme.hbox(12)
	var bg := PanelContainer.new()
	bg.theme_type_variation = "Inset"
	bg.custom_minimum_size = Vector2(70, 70)
	var g := ItemGlyph.new()
	g.item = it
	g.custom_minimum_size = Vector2(52, 52)
	bg.add_child(g)
	head.add_child(bg)
	var names := UiTheme.vbox(0)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var t := UiTheme.label(it.name, "Heading", true)
	t.add_theme_color_override("font_color", rc.lerp(UiTheme.C.ivory, 0.25))
	names.add_child(t)
	if _sel.side != "outfit":
		names.add_child(UiTheme.label(_kind_line(it), "Caption"))
	if it.get("two_handed", false):
		names.add_child(UiTheme.label("Two-handed", "Caption"))
	head.add_child(names)
	_detail.add_child(head)
	_detail.add_child(UiTheme.divider())
	if _sel.side == "outfit":
		OutfitPanel.fill(_detail, shop.outfits, _sel.index, func(): _act(false), _detail_foot)
		return
	if _sel.side == "forge":
		ForgePanel.fill(_detail, _sel.id, func(): _act(false), _by_hand if shop.get("id", "") == "emberforge" and _anvil() else Callable())
		return

	# Stats against what you wear in that slot.
	var worn: Dictionary = {}
	if it.slot != "" and PlayerData.equipment.has(it.slot):
		worn = PlayerData.item(PlayerData.equipment[it.slot])
	var keys: Array = it.stats.keys()
	for k in worn.get("stats", {}).keys():
		if not k in keys:
			keys.append(k)
	if not keys.is_empty():
		var grid := GridContainer.new()
		grid.columns = 3
		grid.add_theme_constant_override("h_separation", 14)
		grid.add_theme_constant_override("v_separation", 2)
		for k in keys:
			var v := float(it.stats.get(k, 0))
			var nm := UiTheme.label(PlayerData.STAT_NAMES.get(k, String(k).capitalize()), "Caption")
			nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			grid.add_child(nm)
			grid.add_child(UiTheme.label(_fmt(k, v), "StatValue"))
			var diff := UiTheme.label("", "Caption")
			if not worn.is_empty() and worn.id != it.id:
				var d := v - float(worn.stats.get(k, 0))
				if absf(d) > 0.001:
					diff.text = ("+" if d > 0 else "") + _fmt(k, d)
					diff.add_theme_color_override("font_color", UiTheme.C.good if (d < 0) == (k in InventoryTab.LOWER_IS_BETTER) else UiTheme.C.bad)
					diff.text += " better" if (d < 0) == (k in InventoryTab.LOWER_IS_BETTER) else " worse"
			grid.add_child(diff)
		_detail.add_child(grid)
		if not worn.is_empty() and worn.id != it.id:
			var cmp := UiTheme.label("Compared with your %s" % worn.name, "Muted", true)
			UiTheme.letters(cmp, 13)
			_detail.add_child(cmp)
	if it.description != "":
		_detail.add_child(UiTheme.label(it.description, "Italic", true))
	_detail.add_child(UiTheme.spacer(6))


func _write_actions(it: Dictionary) -> Control:
	var actions := UiTheme.vbox(6)
	var count := _stack_count(_sel.side, _sel.index)
	match _sel.side:
		"locked":
			actions.add_child(_warn(_unlock_text(_sel.index)))
			actions.add_child(UiTheme.label("It will cost %d gold." % ShopCatalog.buy_price(it), "Muted", true))
		"wares", "back":
			var price := ShopCatalog.buy_price(it)
			if _sel.side == "back":
				var bb := ShopCatalog.buyback(shop)
				price = int(bb[_sel.index].price) if _sel.index < bb.size() else price
			if it.kind == "ammo":
				actions.add_child(UiTheme.label("You have %d." % PlayerData.count_of(it.id), "Muted", true))
			var buy := UiTheme.button(("BUY BACK" if _sel.side == "back" else "BUY") + "  ·  %d GOLD" % price, "PrimaryButton")
			buy.disabled = PlayerData.gold < price
			buy.pressed.connect(func(): _act(false))
			actions.add_child(buy)
			var afford := mini(count, PlayerData.gold / maxi(price, 1))
			if it.kind == "ammo":
				afford = mini(afford, ShopCatalog.ARROW_BUNDLE)
			if count > 1 and afford > 1:
				var all := UiTheme.button("BUY %d  ·  %d GOLD" % [afford, afford * price], "GhostButton")
				all.pressed.connect(func(): _act(true))
				actions.add_child(all)
			if PlayerData.gold < price:
				actions.add_child(_warn("You have %d gold. %d more needed." % [PlayerData.gold, price - PlayerData.gold]))
		"pack":
			var price := ShopCatalog.sell_price(shop, it)
			if ShopCatalog.is_ore(it.id):
				var best := ShopCatalog.best_buyer(it)
				if best.get("id", "") == shop.id:
					var tip := UiTheme.label("Nobody in the outpost pays more for ore. The Loot Exchange gives %d." % it.value, "Caption", true)
					tip.add_theme_color_override("font_color", UiTheme.C.good)
					actions.add_child(tip)
				elif price > 0 and not best.is_empty():
					actions.add_child(UiTheme.label("%s at the Emberforge pays %d for this." % [best.keeper, ShopCatalog.sell_price(best, it)], "Muted", true))
			var wanted := WeaponUpgrade.wanted_for(it.id)
			if wanted != "":
				actions.add_child(UiTheme.label("Needed to upgrade: %s." % wanted, "Muted", true))
			var sewn := Outfitting.wanted_for(it.id)
			if sewn != "":
				actions.add_child(UiTheme.label("Needed for the %s." % sewn, "Muted", true))
			if PlayerData.is_favorite(it.id):
				actions.add_child(UiTheme.label(PlayerData.favorite_error(it.id), "Muted", true))
			elif price <= 0:
				actions.add_child(_warn("%s doesn't deal in %s." % [shop.get("keeper", "This merchant"), PlayerData.KIND_NAMES.get(it.kind, "that").to_lower()]))
				var where := _who_buys(it)
				if where != "":
					actions.add_child(UiTheme.label("Try %s." % where, "Muted", true))
			else:
				var sell := UiTheme.button("SELL  ·  %d GOLD" % price, "PrimaryButton")
				sell.pressed.connect(func(): _act(false))
				actions.add_child(sell)
				if count > 1:
					var all := UiTheme.button("SELL ALL %d  ·  %d GOLD" % [count, count * price], "GhostButton")
					all.pressed.connect(func(): _act(true))
					actions.add_child(all)
				if price == ShopCatalog.SCRAP_PRICE and it.kind in ["weapon", "armor"]:
					actions.add_child(UiTheme.label("Starter gear is worth scrap. Real coin comes from beyond the Wall.", "Muted", true))
	return actions


func _warn(text: String) -> Label:
	var l := UiTheme.label(text, "Caption", true)
	l.add_theme_color_override("font_color", UiTheme.C.bad)
	return l


## A merchant who pays best for this kind of thing, for the "try ..." hint.
static func _who_buys(it: Dictionary) -> String:
	var best := ShopCatalog.best_buyer(it)
	if best.is_empty():
		return "the Loot Exchange" if it.kind in ["loot", "map"] else ""
	return "%s at %s" % [best.keeper, String(best.title).get_slice("  ·  ", 0)]


static func _fmt(stat: String, v: float) -> String:
	if stat in InventoryTab.PERCENT_STATS and absf(v) <= 1.0:
		return "%d%%" % roundi(v * 100.0)
	if stat == "speed" or absf(v - roundf(v)) > 0.001:
		return ("%.2f" % v).trim_suffix("0") if absf(v) < 10.0 else "%.1f" % v
	if stat in ["crit", "block"]:
		return "%d%%" % roundi(v)
	return str(roundi(v))


func _say(text: String, good: bool) -> void:
	_note.text = text
	_note.add_theme_color_override("font_color", UiTheme.C.good.lerp(UiTheme.C.ivory, 0.3) if good else UiTheme.C.bad)
	if _note_tween:
		_note_tween.kill()
	_note.modulate.a = 1.0
	_note_tween = create_tween()
	_note_tween.tween_interval(2.4)
	_note_tween.tween_property(_note, "modulate:a", 0.0, 0.6)


func _pulse_gold() -> void:
	_gold_box.pivot_offset = _gold_box.size * Vector2(1.0, 0.5)
	var tw := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_gold_box.scale = Vector2(1.18, 1.18)
	tw.tween_property(_gold_box, "scale", Vector2.ONE, 0.3)


# --- Open / close helpers ---------------------------------------------------

func _hold_player(hold: bool) -> void:
	if _controller == null or not is_instance_valid(_controller):
		var scene := get_tree().current_scene
		_controller = scene.find_child("PlayerController", true, false) if scene else null
	if _controller == null:
		return
	_controller.process_mode = Node.PROCESS_MODE_DISABLED if hold else Node.PROCESS_MODE_INHERIT
	var body = _controller.get_parent()
	if hold and body:
		if "move_intent" in body:
			body.move_intent = Vector3.ZERO
		if "wants_sprint" in body:
			body.wants_sprint = false


func _animate(showing: bool) -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var mat := _backdrop.material as ShaderMaterial
	if showing:
		_sheet.modulate.a = 0.0
		_sheet.position.y = 14
		mat.set_shader_parameter("fade", 0.0)
		_tween.tween_property(_sheet, "modulate:a", 1.0, 0.22)
		_tween.tween_property(_sheet, "position:y", 0.0, 0.3).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
		_tween.tween_method(func(v): mat.set_shader_parameter("fade", v), 0.0, 1.0, 0.26)
	else:
		_tween.tween_property(_sheet, "modulate:a", 0.0, 0.15)
		_tween.tween_method(func(v): mat.set_shader_parameter("fade", v), 1.0, 0.0, 0.2)
		_tween.chain().tween_callback(func(): _root.visible = is_open)


# --- Build ------------------------------------------------------------------

func _build() -> void:
	_root = Control.new()
	_root.name = "ShopRoot"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = UiTheme.get_theme()
	add_child(_root)

	_backdrop = ColorRect.new()
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	var mat := ShaderMaterial.new()
	mat.shader = load(BACKDROP_SHADER)
	_backdrop.material = mat
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(_backdrop)

	_sheet = Control.new()
	_sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_sheet)

	var m := MarginContainer.new()
	_margins = m
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		m.add_theme_constant_override("margin_" + side, 54)
	m.add_theme_constant_override("margin_top", 28)
	m.add_theme_constant_override("margin_bottom", 14)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.add_child(m)
	var col := UiTheme.vbox(10)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(col)

	# Header: who you are trading with, and your purse.
	var head := UiTheme.hbox(16)
	var who := UiTheme.vbox(0)
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_keeper = UiTheme.label("", "HeadingLarge")
	who.add_child(_keeper)
	_title = UiTheme.label("", "Subheading")
	_title.add_theme_color_override("font_color", UiTheme.C.gold)
	who.add_child(_title)
	_greeting = UiTheme.label("", "Italic", true)
	_greeting.add_theme_color_override("font_color", UiTheme.C.dim)
	who.add_child(_greeting)
	head.add_child(who)
	var purse := UiTheme.vbox(0)
	purse.alignment = BoxContainer.ALIGNMENT_CENTER
	var pl := UiTheme.label("YOUR PURSE", "Caption")
	pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	purse.add_child(pl)
	_gold_box = UiTheme.hbox(6)
	_gold_box.alignment = BoxContainer.ALIGNMENT_END
	purse.add_child(_gold_box)
	head.add_child(purse)
	col.add_child(head)
	col.add_child(UiTheme.divider())

	# Body: wares | detail | pack.
	var body := UiTheme.hbox(18)
	_body = body
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(body)
	_wares = _list_panel(body, "Wares", null)
	var mid := UiTheme.panel("Card")
	mid.custom_minimum_size.x = 380
	var mid_scroll := ScrollContainer.new()
	mid_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	mid_scroll.follow_focus = true
	mid_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var mid_col := UiTheme.vbox(8)
	mid.add_child(mid_col)
	mid_col.add_child(mid_scroll)
	_detail_foot = UiTheme.vbox(6)
	mid_col.add_child(_detail_foot)
	_detail = UiTheme.vbox(8)
	_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var clear_of_bar := MarginContainer.new()
	clear_of_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clear_of_bar.add_theme_constant_override("margin_right", 10)
	clear_of_bar.add_child(_detail)
	mid_scroll.add_child(clear_of_bar)
	body.add_child(mid)
	_pack_caption = UiTheme.label("", "Caption")
	_pack = _list_panel(body, "Your pack", _pack_caption)
	_sell_loot = UiTheme.button("", "GhostButton")
	_sell_loot.tooltip_text = "Keeps your maps, and the parts your next upgrade needs. All of it can be bought back today."
	_sell_loot.pressed.connect(_sell_all_loot)
	var under := _pack.get_parent().get_parent()      # below the list, always in reach
	under.add_child(_sell_loot)
	_more_for_loot = UiTheme.label("", "Caption", true)
	_more_for_loot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	under.add_child(_more_for_loot)

	# Footer: last trade, key hints.
	var foot := UiTheme.hbox(18)
	_note = UiTheme.label("", "")
	_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_note.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	foot.add_child(_note)
	_tab_hint = UiTheme.key_hint("U", "Turn the page")
	foot.add_child(_tab_hint)
	for h in [["{pick}", "Buy / sell one"], ["{whole}", "Whole stack"], ["{favorite}", "Favourite"], ["{close}", "Leave"]]:
		var hint := UiTheme.key_hint(h[0], h[1])
		foot.add_child(hint)
		if h[0] in ["{whole}", "{favorite}"]:
			_wide_hints.append(hint)
	col.add_child(foot)


func _list_panel(parent: Control, heading: String, caption: Label) -> VBoxContainer:
	var p := UiTheme.panel("Card")
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(p)
	var v := UiTheme.vbox(6)
	p.add_child(v)
	var hrow := UiTheme.hbox(8)
	var hl := UiTheme.label(heading.to_upper(), "Subheading")
	hl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hrow.add_child(hl)
	if caption == null:
		# The wares side: at a forge the heading becomes two tabs.
		_wares_heading = hl
		_tabs = UiTheme.hbox(6)
		_tabs.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var g := ButtonGroup.new()
		_tab_home = hrow
		for t in [["WARES", "wares"], ["UPGRADE", "work"], ["YOUR PACK", "pack"]]:
			var tb := UiTheme.button(t[0], "GhostButton")
			tb.toggle_mode = true
			tb.button_group = g
			tb.focus_mode = Control.FOCUS_NONE
			var page: String = t[1]
			tb.set_meta("page", page)
			tb.pressed.connect(func(): _show_page(page))
			_tabs.add_child(tb)
		hrow.add_child(_tabs)
	if caption:
		# Gives way when the row is tight, instead of pushing the page off the screen.
		hl.size_flags_horizontal = Control.SIZE_FILL
		caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		hrow.add_child(caption)
	v.add_child(hrow)
	v.add_child(UiTheme.divider(false))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	v.add_child(scroll)
	var list := UiTheme.vbox(3)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	return list
