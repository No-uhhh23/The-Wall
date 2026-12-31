extends MenuTab
## Inventory: what you wear (slots on either side of an arch your character
## stands in, live in 3D), what you carry (the satchel grid) and a card describing the
## selected item, compared with what you have on.

const Outfitting := preload("res://scripts/items/outfitting.gd")
const QuickSlot := preload("res://scripts/ui/quick_slot.gd")
const OutfitPanel := preload("res://scripts/ui/menus/outfit_panel.gd")
const LEFT_SLOTS := ["head", "chest", "hands", "legs", "feet"]
const RIGHT_SLOTS := ["main_hand", "off_hand", "back", "ring", "amulet"]
const DOLL_WIDTH := 362.0
const SHOWN_STATS := [["damage", "Damage"], ["magic", "Spellpower"], ["armor", "Armour"], ["block", "Block"],
		["health", "Health"], ["stamina", "Stamina"]]

var _selected_role := ""
var _selected_key: Variant = null

var _equip_slots: Dictionary = {}
var _set_slots: Array = []           # weapon slots I to IV: {"main_hand", "off_hand": ItemSlot, "number": Label}
var _set_hint: Label
var _scroll: ScrollContainer
var _piles: Dictionary = {}          # pile -> {"box", "head": ItemPiles.Heading, "grid": GridContainer}
var _empty_bag: Label
var _bigger: Button                  # the pack to come: press it to see what it takes
var _many := false                   # whether the piles came folded, settled when the page opens
var _weight_bar: ProgressBar
var _weight_label: Label
var _count_label: Label
var _stats_box: GridContainer
var _detail: VBoxContainer
var _detail_actions: VBoxContainer   # stays in view below the scrolling card
var _preview_pivot: Node3D
var _preview_look: Node3D
var _preview_view: SubViewport
var _preview_rect: TextureRect
var _spin := 0.35
var _dragging := false


func _ready() -> void:
	var row := UiTheme.hbox(24)
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(row)
	row.add_child(_build_doll())
	row.add_child(_build_bag())
	row.add_child(_build_detail())


func hints() -> Array:
	return [["Dbl-click", "Equip / use"], ["Drag", "Move"], ["{favorite}", "Favourite"], ["Tab", "Close bag"]]


func _unhandled_input(event: InputEvent) -> void:
	if is_visible_in_tree() and PlayerData.is_favorite_key(event):
		_star_selected()
		get_viewport().set_input_as_handled()


func _star_selected() -> void:
	var it := _selected_item()
	if not it.is_empty():
		PlayerData.toggle_favorite(it.id)
		UiSfx.play("click")


func _process(delta: float) -> void:
	if _preview_pivot and is_visible_in_tree() and not _dragging:
		_preview_pivot.rotation.y += _spin * delta


# --- Left: paper doll -------------------------------------------------------

func _build_doll() -> Control:
	var col := UiTheme.vbox(0)
	col.custom_minimum_size.x = DOLL_WIDTH

	var doll := Control.new()
	doll.custom_minimum_size = Vector2(DOLL_WIDTH, 5 * 60)
	doll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(doll)

	# The arch the figure stands in, down to the box with the attributes.
	var niche := Niche.new()
	doll.add_child(niche)

	var vpc := TextureRect.new()
	vpc.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vpc.mouse_filter = Control.MOUSE_FILTER_STOP
	vpc.mouse_default_cursor_shape = Control.CURSOR_DRAG
	vpc.gui_input.connect(_on_preview_input)
	doll.add_child(vpc)
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	vpc.add_child(vp)
	vpc.texture = vp.get_texture()
	_preview_view = vp
	_preview_rect = vpc
	vpc.resized.connect(_fit_preview)
	visibility_changed.connect(_fit_preview)
	get_viewport().size_changed.connect(_fit_preview)
	_fit_preview()
	_build_preview(vp)

	for slot: String in LEFT_SLOTS + RIGHT_SLOTS:
		_add_equip_slot(doll, slot, Vector2.ZERO)
	doll.resized.connect(func() -> void:
		niche.position = Vector2(70, 0)
		niche.size = Vector2(DOLL_WIDTH - 140, doll.size.y)
		vpc.position = niche.position + Vector2(7, 14)
		vpc.size = niche.size - Vector2(14, 16)
		var step := minf((doll.size.y - 34.0) / 5.0, 70.0)
		for i in 5:
			_equip_slots[LEFT_SLOTS[i]].position = Vector2(2, 26 + i * step)
			_equip_slots[RIGHT_SLOTS[i]].position = Vector2(DOLL_WIDTH - 58, 26 + i * step))

	var card := UiTheme.panel("Card")
	_stats_box = GridContainer.new()
	_stats_box.columns = 2
	_stats_box.add_theme_constant_override("h_separation", 28)
	_stats_box.add_theme_constant_override("v_separation", 1)
	card.add_child(_stats_box)
	col.add_child(card)
	return col


## Draws the figure with one pixel per pixel of the screen. The menu is laid out
## in small units and scaled up to the window, so a picture as large as its box
## was blown up more than three times on a 4K screen. Drawn only while in sight.
func _fit_preview() -> void:
	var on := is_visible_in_tree()
	_preview_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	if on:
		var px := (_preview_rect.size * get_viewport().get_screen_transform().get_scale()).ceil()
		_preview_view.size = Vector2i(px.clamp(_preview_rect.size, Vector2(1408, 2528)))


func _add_equip_slot(parent: Control, slot: String, pos: Vector2) -> void:
	var s := ItemSlot.new()
	s.role = "equip"
	s.key = slot
	s.slot_name = slot
	s.position = pos
	s.size = Vector2(56, 56)
	s.selected.connect(_on_slot_selected)
	s.activated.connect(_on_slot_activated)
	s.dropped_on.connect(_on_dropped)
	parent.add_child(s)
	_equip_slots[slot] = s


func _build_preview(vp: SubViewport) -> void:
	# The town's midday light and tones (art/lighting/env_outpost_day.tres) without
	# its sky, haze and shade passes: skin and cloth look here as they do outside.
	var town := ArtStyle.environment("outpost_day")
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = town.ambient_light_color
	e.ambient_light_energy = town.ambient_light_energy
	e.tonemap_mode = town.tonemap_mode
	e.tonemap_white = town.tonemap_white
	e.adjustment_enabled = town.adjustment_enabled
	e.adjustment_contrast = town.adjustment_contrast
	e.adjustment_saturation = town.adjustment_saturation
	env.environment = e
	vp.add_child(env)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-30, 150, 0)
	key.light_color = Color(1.0, 0.95, 0.86)   # sun_rig.tscn
	key.light_energy = 1.25
	vp.add_child(key)
	var rim := OmniLight3D.new()
	rim.position = Vector3(0.8, 2.0, 1.4)
	rim.omni_range = 5.0
	rim.light_color = UiTheme.C.gold_bright
	rim.light_energy = 0.7
	vp.add_child(rim)
	_preview_pivot = Node3D.new()
	_preview_pivot.rotation.y = 0.35
	vp.add_child(_preview_pivot)
	if _has_class(&"CharacterLook"):
		_preview_look = CharacterLook.new()
		PlayerChoice.dress(_preview_look)   # before it is built: once, not a stand-in first
		_preview_look.set_meta("me", [PlayerChoice.class_id, PlayerChoice.sex, PlayerChoice.features])
		_preview_pivot.add_child(_preview_look)
	var cam := Camera3D.new()
	cam.fov = 30
	vp.add_child(cam)
	cam.look_at_from_position(Vector3(0, 1.08, -4.3), Vector3(0, 0.98, 0))
	cam.current = true


static func _has_class(n: StringName) -> bool:
	for c in ProjectSettings.get_global_class_list():
		if c["class"] == n:
			return true
	return false


func _on_preview_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.pressed
	elif event is InputEventMouseMotion and _dragging:
		_preview_pivot.rotation.y += event.relative.x * 0.012


# --- Middle: the satchel ----------------------------------------------------

func _build_bag() -> Control:
	var card := UiTheme.panel("Card")
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var col := UiTheme.vbox(10)
	card.add_child(col)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	_take_drops(scroll)
	col.add_child(scroll)
	_scroll = scroll
	var list := UiTheme.vbox(4)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.mouse_filter = Control.MOUSE_FILTER_PASS
	scroll.add_child(list)
	_empty_bag = UiTheme.label("Your satchel is empty.", "Italic")
	list.add_child(_empty_bag)
	for pile: String in ItemPiles.ORDER:
		var box := UiTheme.vbox(4)
		box.mouse_filter = Control.MOUSE_FILTER_PASS
		var head := ItemPiles.Heading.new()
		head.pressed.connect(_fold.bind(pile))
		_take_drops(head)
		box.add_child(head)
		var grid := GridContainer.new()
		grid.columns = 6
		grid.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		grid.mouse_filter = Control.MOUSE_FILTER_PASS
		grid.add_theme_constant_override("h_separation", 4)
		grid.add_theme_constant_override("v_separation", 5)
		box.add_child(grid)
		list.add_child(box)
		_piles[pile] = {"box": box, "head": head, "grid": grid}
	_bigger = UiTheme.button("", "ListButton")
	_bigger.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_bigger.add_theme_color_override("font_color", UiTheme.C.dim)
	_bigger.pressed.connect(func():
		_selected_role = "locked"
		_selected_key = ["pack", Outfitting.level("pack")]
		_mark_selected()
		_show_detail({}, false))
	list.add_child(_bigger)
	visibility_changed.connect(func():
		if is_visible_in_tree():
			_many = _kinds() > ItemPiles.MANY)

	col.add_child(_build_sets())

	var foot := UiTheme.hbox(10)
	var wl := UiTheme.label("CARRY", "Subheading")
	wl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	foot.add_child(wl)
	_weight_bar = ProgressBar.new()
	_weight_bar.show_percentage = false
	_weight_bar.custom_minimum_size = Vector2(50, 4)
	_weight_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_weight_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(_weight_bar)
	_weight_label = UiTheme.label("", "Caption")
	foot.add_child(_weight_label)
	_count_label = UiTheme.label("", "Caption")
	foot.add_child(_count_label)
	var sort := UiTheme.button("SORT", "ChipButton")
	sort.focus_mode = Control.FOCUS_NONE
	sort.pressed.connect(_sort_bag)
	foot.add_child(sort)
	col.add_child(foot)
	return card


## How many squares the bag takes: the same thing twice is one.
static func _kinds() -> int:
	var seen := {}
	for e in PlayerData.bag:
		seen[e.id] = true
	return seen.size()


func _fold(pile: String) -> void:
	ItemPiles.fold("bag", pile, _many)
	UiSfx.play("click")
	refresh()


## Worn things can be dropped anywhere on the satchel to take them off.
func _take_drops(on: Control) -> void:
	on.set_drag_forwarding(Callable(),
			func(_at: Vector2, data: Variant) -> bool: return data is Dictionary and data.get("from_role", "bag") != "bag",
			func(_at: Vector2, data: Variant) -> void: _drop_on_bag(data))


## Every square of the bag in sight.
func bag_slots() -> Array:
	var out := []
	for pile: String in _piles:
		if _piles[pile].box.visible and _piles[pile].grid.visible:
			out.append_array(_piles[pile].grid.get_children())
	return out


## Shows the square that holds this place of the bag, unfolding its pile. Null when there is none.
func reveal(bag_index: int) -> ItemSlot:
	if bag_index < 0 or bag_index >= PlayerData.bag.size():
		return null
	var id: StringName = PlayerData.bag[bag_index].id
	var pile := ItemPiles.of(PlayerData.item(id))
	if not ItemPiles.is_open("bag", pile, _many):
		_fold(pile)
	for s: ItemSlot in _piles[pile].grid.get_children():
		if s.item.id == id:
			return s
	return null


## The weapon slots: each a weapon with its shield or second blade beside it.
func _build_sets() -> Control:
	var col := UiTheme.vbox(6)
	var head := UiTheme.hbox(10)
	head.add_child(UiTheme.label("WEAPON SLOTS", "Subheading"))
	_set_hint = UiTheme.label("", "Caption")
	_set_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_set_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	head.add_child(_set_hint)
	col.add_child(head)
	var row := UiTheme.hbox(0)
	for i in Outfitting.max_weapon_slots():
		if i > 0:
			var gap := UiTheme.spacer()
			gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(gap)
		var one := UiTheme.hbox(2)
		var entry := {}
		entry["main_hand"] = _set_slot(i, "main_hand", 50)
		one.add_child(entry.main_hand)
		var side := UiTheme.vbox(0)
		side.alignment = BoxContainer.ALIGNMENT_END
		entry["number"] = UiTheme.label(Outfitting.NUMERALS[i], "Caption")
		entry.number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		entry.number.custom_minimum_size.y = 18
		side.add_child(entry.number)
		entry["off_hand"] = _set_slot(i, "off_hand", 32)
		side.add_child(entry.off_hand)
		one.add_child(side)
		row.add_child(one)
		_set_slots.append(entry)
	col.add_child(row)
	return col


func _set_slot(index: int, hand: String, px: int) -> ItemSlot:
	var s := ItemSlot.new()
	s.role = "set"
	s.key = [index, hand]
	s.slot_name = hand
	s.custom_minimum_size = Vector2(px, px)
	s.selected.connect(_on_slot_selected)
	s.activated.connect(_on_slot_activated)
	s.dropped_on.connect(_on_dropped)
	return s


func _sort_bag() -> void:
	var rar := ["legendary", "epic", "rare", "uncommon", "common"]
	PlayerData.bag.sort_custom(func(a, b):
		var ia := PlayerData.item(a.id)
		var ib := PlayerData.item(b.id)
		var ka := ItemPiles.ORDER.find(ItemPiles.of(ia))
		var kb := ItemPiles.ORDER.find(ItemPiles.of(ib))
		if ka != kb:
			return ka < kb
		var ra := rar.find(ia.rarity)
		var rb := rar.find(ib.rarity)
		if ra != rb:
			return ra < rb
		return String(ia.name) < String(ib.name))
	_selected_role = ""
	PlayerData.notifier.changed.emit("items")


# --- Right: the item card ---------------------------------------------------

func _build_detail() -> Control:
	var card := UiTheme.panel("Card")
	card.custom_minimum_size.x = 288
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var col := UiTheme.vbox(10)
	card.add_child(col)
	col.add_child(scroll)
	_detail = UiTheme.vbox(8)
	_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(UiTheme.off_bar(_detail))
	_detail_actions = UiTheme.vbox(6)
	col.add_child(_detail_actions)
	return card


func _show_detail(it: Dictionary, equipped: bool) -> void:
	for c in _detail.get_children() + _detail_actions.get_children():
		c.queue_free()
	if _selected_role == "locked":
		_show_locked(_selected_key[0], _selected_key[1])
		return
	if _selected_role == "set" and it.is_empty():
		_show_empty_set()
		return
	if it.is_empty():
		var hint := UiTheme.label("Select an item to see it up close.", "Italic", true)
		_detail.add_child(UiTheme.spacer(90))
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_detail.add_child(hint)
		var hint2 := UiTheme.label("Drag gear onto your figure to wear it.", "Muted", true)
		hint2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_detail.add_child(hint2)
		var mine := ClassCatalog.get_info(SaveGame.class_id)
		_detail.add_child(UiTheme.spacer(36))
		for part: Array in [["Your " + mine.name + " cloak", "Caption"], [mine.cloak_name, "Heading"], [mine.cloak_description, "Italic"]]:
			var l := UiTheme.label(part[0], part[1], true)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_detail.add_child(l)
		return
	_detail.add_child(UiTheme.item_banner(it))
	var names := UiTheme.vbox(0)
	var title := UiTheme.label(it.name, "Heading", true)
	title.add_theme_color_override("font_color", UiTheme.C.gold_bright)
	names.add_child(title)
	var kind_line: String = it.rarity.capitalize()
	var wt: String = it.weapon_type
	kind_line += "  " + (wt.capitalize() if wt != "" else PlayerData.KIND_NAMES.get(it.kind, "Item"))
	names.add_child(UiTheme.label(kind_line, "Caption"))
	_detail.add_child(names)

	var slot_line: String = PlayerData.SLOT_NAMES.get(it.slot, "")
	if slot_line != "":
		var where := ("Worn  ·  " if equipped else "Fits  ·  ") + slot_line
		if _selected_role == "set":
			where = "Weapon slot " + Outfitting.NUMERALS[_selected_key[0]]
		names.add_child(UiTheme.label(where, "Caption"))

	# Stats, with the difference to what is worn in the same slot.
	var other: Dictionary = {}
	if not equipped and it.slot != "" and PlayerData.equipment.has(it.slot):
		other = PlayerData.item(PlayerData.equipment[it.slot])
	var stats: Dictionary = it.stats
	var keys: Array = stats.keys()
	for k in other.get("stats", {}).keys():
		if not k in keys:
			keys.append(k)
	if not keys.is_empty():
		var grid := UiTheme.vbox(1)
		for k in keys:
			var v: float = float(stats.get(k, 0))
			var diff: Control = null
			if not other.is_empty():
				var d := v - float(other.stats.get(k, 0))
				if absf(d) > 0.001:
					diff = UiTheme.difference(("+" if d > 0 else "") + _fmt(k, d), (d < 0) if k in LOWER_IS_BETTER else (d > 0))
			grid.add_child(_stat_row(PlayerData.STAT_NAMES.get(k, String(k).capitalize()), _fmt(k, v), diff))
		_detail.add_child(grid)
		if not equipped and _selected_role == "bag" and GearCompare.beats_worn(it.id):
			var up := UiTheme.label("Better than what you wear" if not other.is_empty() else "You wear nothing there yet", "Caption", true)
			up.add_theme_color_override("font_color", UiTheme.C.good)
			_detail.add_child(up)
		if not other.is_empty():
			var cmp := UiTheme.label("Compared with your %s" % other.name, "Muted", true)
			UiTheme.letters(cmp, 13)
			_detail.add_child(cmp)

	if it.description != "":
		var d := UiTheme.label(it.description, "Italic", true)
		_detail.add_child(d)
	if TreasureMaps.is_map(it.id):
		var x := UiTheme.label(TreasureMaps.promise(it.id), "Caption", true)
		x.add_theme_color_override("font_color", UiTheme.C.gold_bright)
		_detail.add_child(x)
	var wanted: String = preload("res://scripts/items/weapon_upgrade.gd").wanted_for(it.id) if it.kind in ["loot", "relic"] else ""
	if wanted != "":
		_detail.add_child(UiTheme.label("Holt at the Emberforge needs this to upgrade: %s." % wanted, "Caption", true))
	var sewn := Outfitting.wanted_for(it.id)
	if sewn != "":
		_detail.add_child(UiTheme.label("Needed for the %s." % sewn, "Caption", true))

	var meta := UiTheme.hbox(14)
	meta.add_child(UiTheme.gold_amount(it.value, 15))
	var w := UiTheme.label("%.1f wt" % it.weight, "Caption")
	meta.add_child(w)
	_detail.add_child(UiTheme.spacer(2, 1))
	_detail.add_child(meta)

	var actions := UiTheme.hbox(8)
	if _selected_role == "set":
		var take := UiTheme.button("TAKE IN HAND", "PrimaryButton")
		take.pressed.connect(func(): _switch_to(_selected_key[0]))
		actions.add_child(take)
		var away := UiTheme.button("TO PACK", "GhostButton")
		away.pressed.connect(func(): _empty_selected_set())
		actions.add_child(away)
	elif equipped:
		var b := UiTheme.button("UNEQUIP", "GhostButton")
		b.pressed.connect(func(): PlayerData.unequip(_selected_key); _selected_role = "")
		actions.add_child(b)
	elif it.slot != "":
		var b := UiTheme.button("EQUIP", "PrimaryButton")
		b.pressed.connect(func(): _equip_selected())
		actions.add_child(b)
	elif it.kind == "consumable":
		var b := UiTheme.button("USE", "PrimaryButton")
		b.pressed.connect(func(): _use_selected())
		actions.add_child(b)
		if QuickSlot.heals(it.id) > 0.0 or QuickSlot.mana_of(it.id) > 0.0:
			var here := StringName(PlayerData.quick_item) == StringName(it.id)
			var q := UiTheme.button("IN QUICK SLOT" if here else "PUT IN QUICK SLOT", "GhostButton")
			q.tooltip_text = Controls.fill("{quick_heal} uses it while you play. {quick_next} puts the next one in.")
			q.disabled = here
			q.pressed.connect(func(): QuickSlot.put(StringName(it.id)))
			_detail_actions.add_child(q)
	elif TreasureMaps.is_map(it.id):
		var b := UiTheme.button("USE", "PrimaryButton")
		b.pressed.connect(func(): _read_selected())
		actions.add_child(b)
	if actions.get_child_count() > 0:
		_detail_actions.add_child(actions)
	var lesser := UiTheme.hbox(8)
	var star := UiTheme.button("FAVOURITE" if not PlayerData.is_favorite(it.id) else "NO FAVOURITE", "GhostButton")
	star.tooltip_text = "No shop or store takes a favourite, and you can't drop it."
	star.pressed.connect(_star_selected)
	lesser.add_child(star)
	if not equipped and _selected_role == "bag" and not PlayerData.is_favorite(it.id):
		# Two presses: the first asks, the second leaves it on the ground in a
		# pack you (or anyone) can pick back up.
		var drop := UiTheme.button("DROP", "GhostButton")
		drop.pressed.connect(func():
			if not drop.has_meta("armed"):
				drop.set_meta("armed", true)
				drop.text = "PRESS AGAIN"
				drop.add_theme_color_override("font_color", UiTheme.C.bad)
				get_tree().create_timer(2.5).timeout.connect(func():
					if is_instance_valid(drop):
						drop.remove_meta("armed")
						drop.text = "DROP"
						drop.remove_theme_color_override("font_color"))
				return
			_drop_selected())
		lesser.add_child(drop)
	if _selected_role == "bag" and it.slot in PlayerData.HANDS and PlayerData.weapon_sets.size() > 1:
		_detail_actions.add_child(_slot_buttons(it.slot))
	if not equipped and it.value > 0:
		var worth := UiTheme.label("Merchants pay about %d" % maxi(int(it.value * 0.4), 1) if it.kind in ["weapon", "armor"] else "Worth %d at the Loot Exchange" % it.value if it.kind in ["loot", "map"] else "", "Muted")
		UiTheme.letters(worth, 13)
		if worth.text != "":
			_detail.add_child(worth)
	_detail_actions.add_child(lesser)
	for b: Control in actions.get_children() + lesser.get_children():
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for b: Control in lesser.get_children():
		UiTheme.letters(b, 12)


## One number and what it counts, over a thin line.
func _stat_row(what: String, value: String, diff: Control = null) -> Control:
	var v := UiTheme.vbox(0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var h := UiTheme.hbox(8)
	var nm := UiTheme.label(what, "Caption")
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(nm)
	if diff:
		h.add_child(diff)
	var n := UiTheme.label(value, "StatValue")
	h.add_child(n)
	v.add_child(h)
	var line := ColorRect.new()
	line.color = Color(UiTheme.C.iron_line, 0.35)
	line.custom_minimum_size.y = 1
	v.add_child(line)
	v.set_meta("value", n)
	return v


## "Keep ready in  II  III": puts the selected bag item in a slot not in hand.
func _slot_buttons(hand: String) -> Control:
	var row := UiTheme.hbox(6)
	var l := UiTheme.label("Keep ready in", "Caption")
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(l)
	for i in PlayerData.weapon_sets.size():
		if i == PlayerData.active_set:
			continue
		var b := UiTheme.button(Outfitting.NUMERALS[i], "ChipButton")
		b.tooltip_text = "Weapon slot %s%s" % [Outfitting.NUMERALS[i], "" if not PlayerData.hands_of(i).has(hand)
				else "\nNow: " + String(PlayerData.item(PlayerData.hands_of(i)[hand]).name)]
		b.pressed.connect(func(): _put_in_set(_selected_key, i))
		row.add_child(b)
	row.add_child(UiTheme.spacer(8))
	var v := UiTheme.vbox(0)
	v.add_child(row)
	v.add_child(UiTheme.spacer(8))
	return v


## A closed weapon slot or a row the pack doesn't have yet: what opens it.
func _show_locked(kind: String, index: int) -> void:
	var step: Dictionary = Outfitting.STEPS[kind][index]
	_detail.add_child(UiTheme.item_banner(Outfitting.as_item(kind, index)))
	var title := UiTheme.label(step.name, "Heading", true)
	title.add_theme_color_override("font_color", UiTheme.C.gold_bright)
	_detail.add_child(title)
	_detail.add_child(UiTheme.divider())
	OutfitPanel.fill(_detail, kind, index)


func _show_empty_set() -> void:
	_detail.add_child(UiTheme.label("Weapon slot " + Outfitting.NUMERALS[_selected_key[0]], "Heading", true))
	_detail.add_child(UiTheme.divider())
	var hand: String = _selected_key[1]
	_detail.add_child(UiTheme.label("Empty. Drag a weapon here from your satchel, or pick one there and choose this slot." if hand == "main_hand"
			else "Empty. A shield or a second blade goes here, next to a one-handed weapon.", "Italic", true))


## Stats where a lower number is better (shown green when they drop).
const LOWER_IS_BETTER := ["stamina_cost", "mana_cost", "weight", "cast_time", "cooldown"]
## Stats stored as 0..1 fractions, shown as percentages.
const PERCENT_STATS := ["crit_chance", "block_reduction", "crit", "lifesteal", "dodge"]


static func _fmt(stat: String, v: float) -> String:
	if stat in PERCENT_STATS and absf(v) <= 1.0:
		return "%d%%" % roundi(v * 100.0)
	if stat == "speed" or absf(v - roundf(v)) > 0.001:
		return ("%.2f" % v).trim_suffix("0") if absf(v) < 10.0 else "%.1f" % v
	if stat in ["crit", "block"]:
		return "%d%%" % roundi(v)
	return str(roundi(v))


# --- Refresh and actions ----------------------------------------------------

func refresh() -> void:
	if _piles.is_empty():
		return
	for slot in _equip_slots:
		var s: ItemSlot = _equip_slots[slot]
		var id = PlayerData.equipment.get(slot, null)
		s.set_item(PlayerData.item(id) if id != null else {})
		s.is_selected = _selected_role == "equip" and _selected_key == slot

	_refresh_sets()

	_refresh_piles()

	var w := PlayerData.carried_weight()
	_weight_bar.max_value = PlayerData.carry_limit
	_weight_bar.value = w
	_weight_bar.add_theme_stylebox_override("fill", UiTheme.box(UiTheme.C.bad, Color(0, 0, 0, 0), 0, 1, Vector4.ZERO) if w > PlayerData.carry_limit else UiTheme.fill_box())
	_weight_label.text = ("%.1f / %d !" if w > PlayerData.carry_limit else "%.1f / %d") % [w, int(PlayerData.carry_limit)]
	_count_label.text = "%d / %d spaces" % [PlayerData.bag.size(), PlayerData.bag_capacity]

	if _stats_box.get_child_count() == 0:
		for st in SHOWN_STATS:
			_stats_box.add_child(_stat_row(st[1], ""))
	for i in SHOWN_STATS.size():
		var v := str(roundi(_attribute(SHOWN_STATS[i][0])))
		var lab: Label = _stats_box.get_child(i).get_meta("value")
		if lab.text != v and lab.text != "":
			_pulse(lab)   # a number that just changed glows for a moment
		lab.text = v

	_show_detail(_selected_item(), _selected_role == "equip")
	if _preview_look:
		var me := [PlayerChoice.class_id, PlayerChoice.sex, PlayerChoice.features]
		if _preview_look.get_meta("me", []) != me:   # you, not a stand-in
			_preview_look.set_meta("me", me)
			PlayerChoice.dress(_preview_look)
			_preview_look.rebuild()
		GameMenu.sync_equipment(_preview_pivot)


## Slots are reused, not rebuilt: no blank frame, no lost scroll, and a
## refresh costs a few redraws instead of dozens of new nodes.
func _refresh_piles() -> void:
	var by := {}
	for p: Dictionary in ItemPiles.sort(PlayerData.bag):
		by[p.pile] = p.entries
	_empty_bag.visible = by.is_empty()
	var to_come := Outfitting.next("pack")
	_bigger.visible = not to_come.is_empty()
	_bigger.text = "" if to_come.is_empty() else "A bigger pack: %d more spaces" % int(to_come.room)
	for pile: String in _piles:
		var box: Control = _piles[pile].box
		var grid: GridContainer = _piles[pile].grid
		box.visible = by.has(pile)
		if not box.visible:
			_trim(grid, 0)
			continue
		var open := ItemPiles.is_open("bag", pile, _many)
		_piles[pile].head.show_pile(pile, by[pile], open)
		grid.visible = open
		if not open:
			continue
		# The same thing twice is one square with a number, whether or not it stacks in the bag.
		var squares := {}      # id -> [bag index, item, count]
		for e: Array in by[pile]:
			if squares.has(e[1].id):
				squares[e[1].id][2] += e[2]
				if _selected_role == "bag" and _selected_key == e[0]:
					squares[e[1].id][0] = e[0]
			else:
				squares[e[1].id] = e.duplicate()
		_trim(grid, squares.size())
		while grid.get_child_count() < squares.size():
			var s := ItemSlot.new()
			s.role = "bag"
			s.selected.connect(_on_slot_selected)
			s.activated.connect(_on_slot_activated)
			s.dropped_on.connect(_on_dropped)
			grid.add_child(s)
		var n := 0
		for sq: Array in squares.values():
			var s: ItemSlot = grid.get_child(n)
			n += 1
			s.key = sq[0]
			s.set_item(sq[1], maxi(sq[2], 1))
			s.is_new = PlayerData.is_new(sq[1].id)
			s.mark()
			s.is_selected = _selected_role == "bag" and _selected_key == sq[0]


func _trim(grid: Container, to: int) -> void:
	while grid.get_child_count() > to:
		var extra := grid.get_child(grid.get_child_count() - 1)
		grid.remove_child(extra)
		extra.queue_free()


## The number shown under Attributes: gear totals, except Health and Stamina,
## which read the player's real pools (level, skills and gear included) when
## the player is in the scene, instead of the gear bonus alone (usually 0).
func _attribute(stat: String) -> float:
	if stat in ["health", "stamina"]:
		var body := SkillRuntime.player()
		var c: Combatant = Combat.combatant_of(body) if is_instance_valid(body) else null
		if c:
			if stat == "health" and c.health:
				return c.health.max_health
			if stat == "stamina":
				return c.max_stamina
	return PlayerData.total_stat(stat)


func _pulse(c: CanvasItem) -> void:
	c.modulate = Color(1.6, 1.4, 0.8)
	c.create_tween().tween_property(c, "modulate", Color.WHITE, 0.5).set_trans(Tween.TRANS_SINE)


func _selected_item() -> Dictionary:
	if _selected_role == "equip" and PlayerData.equipment.has(_selected_key):
		return PlayerData.item(PlayerData.equipment[_selected_key])
	if _selected_role == "bag" and _selected_key is int and _selected_key >= 0 and _selected_key < PlayerData.bag.size():
		return PlayerData.item(PlayerData.bag[_selected_key].id)
	if _selected_role == "set":
		var id = PlayerData.hands_of(_selected_key[0]).get(_selected_key[1])
		return PlayerData.item(id) if id != null else {}
	return {}


func _refresh_sets() -> void:
	var open := PlayerData.weapon_sets.size()
	_set_hint.text = "%s switches in a fight" % Controls.binding_text("swap_weapon").split(" / ")[0] if open > 1 else ""
	for i in _set_slots.size():
		var held := i == PlayerData.active_set
		var hands := PlayerData.hands_of(i)
		for hand: String in PlayerData.HANDS:
			var s: ItemSlot = _set_slots[i][hand]
			s.locked = i >= open
			s.set_item(PlayerData.item(hands[hand]) if hands.has(hand) else {})
			s.is_selected = _is_selected(s)
		_set_slots[i].off_hand.modulate.a = 0.4 if i >= open else 1.0
		_set_slots[i].number.add_theme_color_override("font_color", UiTheme.C.gold_bright if held and open > 1 else UiTheme.C.dim)


func _is_selected(s: ItemSlot) -> bool:
	if _selected_role == "locked":
		return s.locked and ((s.role == "set" and _selected_key == ["arms", s.key[0] - 1]))
	return _selected_role == s.role and typeof(_selected_key) == typeof(s.key) and _selected_key == s.key


func _on_slot_selected(s: ItemSlot) -> void:
	if s.locked:
		_selected_role = "locked"
		_selected_key = ["arms", s.key[0] - 1]
		_mark_selected()
		_show_detail({}, false)
		return
	if s.role == "set" and s.key[0] == PlayerData.active_set and not s.item.is_empty():
		_on_slot_selected(_equip_slots[s.key[1]])      # the same weapon as on the figure
		return
	if s.item.is_empty() and s.role != "set":
		return
	if _selected_role == s.role and _selected_key == s.key:
		return
	s.look()
	_selected_role = s.role
	_selected_key = s.key
	_mark_selected()
	_show_detail(s.item, s.role == "equip")


func _mark_selected() -> void:
	var all: Array = bag_slots() + _equip_slots.values()
	for e in _set_slots:
		all.append_array([e.main_hand, e.off_hand])
	for c: ItemSlot in all:
		c.is_selected = _is_selected(c)


func _on_slot_activated(s: ItemSlot) -> void:
	if s.locked or s.item.is_empty():
		return
	if s.role == "set":
		if s.key[0] != PlayerData.active_set:
			_switch_to(s.key[0])
		return
	_selected_role = s.role
	_selected_key = s.key
	if s.role == "equip":
		PlayerData.unequip(s.key)
		_selected_role = ""
	elif s.item.slot != "":
		_equip_selected()
	elif s.item.kind == "consumable":
		_use_selected()
	elif TreasureMaps.is_map(s.item.id):
		_read_selected()


func _on_dropped(target: ItemSlot, data: Dictionary) -> void:
	if target.role == "set":
		if data.from_role == "set":
			PlayerData.exchange_sets(data.from_key[0], target.key[0])
		elif data.from_role == "equip":
			PlayerData.exchange_sets(PlayerData.active_set, target.key[0])
		else:
			_put_in_set(data.from_key, target.key[0])
		_selected_role = ""
	elif data.from_role == "set":
		if target.role == "equip":
			_switch_to(data.from_key[0])
		else:
			_drop_on_bag(data)
	elif target.role == "equip" and data.from_role == "bag":
		_selected_role = "bag"
		_selected_key = data.from_key
		_equip_selected()
	elif target.role == "bag":
		_drop_on_bag(data)


func _drop_on_bag(data: Dictionary) -> void:
	if data.from_role == "set":
		_selected_role = "set"
		_selected_key = data.from_key
		_empty_selected_set()
	elif data.from_role == "equip":
		PlayerData.unequip(data.from_key)
		_selected_role = ""


func _equip_selected() -> void:
	var slot: String = _selected_item().get("slot", "")
	if PlayerData.equip(_selected_key):
		_selected_role = "equip"
		_selected_key = slot


func _put_in_set(bag_index: int, index: int) -> void:
	var hand: String = PlayerData.item(PlayerData.bag[bag_index].id).slot
	if PlayerData.equip(bag_index, index):
		_selected_role = "set" if index != PlayerData.active_set else "equip"
		_selected_key = [index, hand] if index != PlayerData.active_set else hand


func _switch_to(index: int) -> void:
	_selected_role = ""
	PlayerData.switch_set(index)


func _empty_selected_set() -> void:
	if not PlayerData.empty_set(_selected_key[0], _selected_key[1]):
		UiSfx.play("deny")
		_flash("Your pack is full.")
	_selected_role = ""


func _use_selected() -> void:
	var it := _selected_item()
	if it.is_empty() or _selected_role != "bag":
		return
	var body := _player_body()
	var h := Combat.health_of(body)
	if h == null:
		return
	var sip := Sip.of(body)
	var no := sip.no_need(StringName(str(it.id)))
	if no == "":
		no = sip.take(StringName(str(it.id)))
	if no != "":
		UiSfx.play("deny")
		_flash(no)
	elif not sip.swallowed.is_connected(_on_swallowed):
		sip.swallowed.connect(_on_swallowed)


func _on_swallowed(id: StringName, healed: float) -> void:
	_flash("+%d mana" % roundi(Sip.of(_player_body()).gave_mana) if QuickSlot.mana_of(id) > 0.0 else "+%d health" % roundi(healed))
	if _selected_role == "bag" and (_selected_key >= PlayerData.bag.size() or StringName(str(PlayerData.bag[_selected_key].id)) != id):
		_selected_role = ""


## A map fragment: marks its X, then turns to the map to show it being drawn.
func _read_selected() -> void:
	if _selected_role != "bag":
		return
	var got := TreasureMaps.use(_selected_key)
	if got.mark.is_empty():
		UiSfx.play("deny")
		_flash(got.text)
		return
	_selected_role = ""
	if menu:
		menu.show_tab("map")
		menu._get_tab("map").show_mark(got.mark, got.text)


## Leaves the selected bag item on the ground as a pack (the combat thread's
## LootBag) at the player's feet, so a misclick can be undone by picking it up.
func _drop_selected() -> void:
	var it := _selected_item()
	if it.is_empty() or _selected_role != "bag" or PlayerData.is_favorite(it.id):
		return
	var count: int = PlayerData.bag[_selected_key].count
	var body := _player_body() as Node3D
	PlayerData.bag.remove_at(_selected_key)
	PlayerData.notifier.changed.emit("items")
	_selected_role = ""
	if body and body.get_parent():
		var pack := LootBag.new()
		pack.items = [{"id": String(it.id), "name": it.name, "count": count, "value": it.value}]
		pack.owner_name = PlayerData.player_name
		body.get_parent().add_child(pack)
		pack.lay(body.global_position + body.global_basis.z * -0.9)
		_flash("Dropped %s. It's in a pack at your feet." % it.name)


func _player_body() -> Node:
	var scene := get_tree().current_scene
	var ctl := scene.find_child("PlayerController", true, false) if scene else null
	return ctl.get_parent() if ctl else null


func _flash(text: String) -> void:
	var l := UiTheme.label(text, "Subheading")
	l.add_theme_color_override("font_color", UiTheme.C.gold_bright)
	l.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	l.grow_horizontal = Control.GROW_DIRECTION_BOTH
	l.position.y -= 30
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	var tw := l.create_tween()
	tw.tween_property(l, "position:y", l.position.y - 24, 1.6).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 1.6).set_delay(0.6)
	tw.tween_callback(l.queue_free)


## The arch behind the figure: a round-headed niche in an iron frame, plain violet inside with light behind the
## shoulders and a step to stand on.
class Niche extends Control:
	static var _light: GradientTexture2D

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func _arch(inset: float) -> PackedVector2Array:
		var r := size.x * 0.5 - inset
		var c := Vector2(size.x * 0.5, size.x * 0.5)
		var pts := PackedVector2Array([Vector2(inset, size.y)])
		for i in 49:
			var a := PI + PI * i / 48.0
			pts.append(c + Vector2(cos(a), sin(a)) * r)
		pts.append(Vector2(size.x - inset, size.y))
		return pts

	func _draw() -> void:
		if size.x < 40.0 or size.y < size.x:
			return
		var C := UiTheme.C
		var face := _arch(5.0)
		var cols := PackedColorArray()
		for p in face:
			cols.append(Color(0.105, 0.080, 0.205).lerp(Color(0.300, 0.205, 0.560), smoothstep(0.0, 1.0, p.y / size.y)))
		draw_polygon(face, cols)
		if _light == null:
			var g := Gradient.new()
			g.colors = PackedColorArray([Color(0.62, 0.46, 1.0, 0.50), Color(0.55, 0.38, 1.0, 0.17), Color(0.5, 0.35, 1.0, 0.0)])
			g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
			_light = GradientTexture2D.new()
			_light.gradient = g
			_light.fill = GradientTexture2D.FILL_RADIAL
			_light.fill_from = Vector2(0.5, 0.5)
			_light.fill_to = Vector2(1.0, 0.5)
			_light.width = 256
			_light.height = 256
		var w := size.x - 12.0
		draw_texture_rect(_light, Rect2(6, size.y * 0.47 - w * 0.5, w, w), false)
		# Where the feet are.
		draw_set_transform(Vector2(size.x * 0.5, size.y - 22.0), 0, Vector2(1.0, 0.17))
		for i in 6:
			draw_circle(Vector2.ZERO, 88.0 - i * 9.0, Color(0.03, 0.02, 0.07, 0.11), true, -1.0, true)
		draw_set_transform(Vector2.ZERO)
		draw_polyline(_arch(3.0), C.iron, 5.0, true)
		draw_polyline(_arch(0.5), C.iron_line, 1.0, true)
		draw_polyline(_arch(6.0), Color(C.iron_line, 0.75), 1.0, true)
