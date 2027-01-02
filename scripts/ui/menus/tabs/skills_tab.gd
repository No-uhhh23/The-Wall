extends MenuTab
## Skills: one constellation at a time. Your class tree (three branches that
## meet in an ultimate) and the three disciplines anyone can learn are picked
## on the left, under your level, points and the ability bar. Hover a star to
## read it, click to choose it: its card stays, and only IMPROVE on it spends a
## point (Noah, Jan 2). Actives can be put on keys 1-4.

const WeaponMastery := preload("res://scripts/skills/weapon_mastery.gd")
const MasteryPage := preload("res://scripts/ui/menus/tabs/mastery_page.gd")

var _canvas: SkillCanvas
var _sky: ScrollContainer      # the tree scrolls when large letters make it taller than the page
var _mastery: MasteryPage
var _on_mastery := false
var _family := ""
var _points: Label
var _level: Label
var _xpbar: ProgressBar
var _carried: Label
var _tree_list: VBoxContainer
var _slots: HBoxContainer
var _detail: VBoxContainer
var _respec: Button
var _focus: StringName = &""          # the star on the card
var _picked: StringName = &""         # ... and chosen: the card stays on it, whatever the pointer passes over
var _tree_index := 0


func _ready() -> void:
	var row := UiTheme.hbox(18)
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(row)

	# Left: level, trees, ability bar, unlearn.
	var left := UiTheme.vbox(10)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var side_scroll := ScrollContainer.new()      # with experience at stake or large letters it is taller than the page
	side_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	side_scroll.follow_focus = true
	side_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side_scroll.add_child(left)
	var column := UiTheme.vbox(10)
	column.custom_minimum_size.x = 236
	column.add_child(side_scroll)
	row.add_child(column)
	var lv_card := UiTheme.panel("Card")
	left.add_child(lv_card)
	var lv := UiTheme.vbox(4)
	lv_card.add_child(lv)
	var pt_row := UiTheme.hbox(12)
	_points = UiTheme.label("0", "TitleLabel")
	_points.add_theme_color_override("font_color", UiTheme.C.gold_bright)
	pt_row.add_child(_points)
	var ptxt := UiTheme.vbox(0)
	ptxt.alignment = BoxContainer.ALIGNMENT_CENTER
	ptxt.add_child(UiTheme.label("SKILL POINTS", "Subheading"))
	_level = UiTheme.label("", "Caption")
	ptxt.add_child(_level)
	pt_row.add_child(ptxt)
	lv.add_child(pt_row)
	_xpbar = ProgressBar.new()
	_xpbar.show_percentage = false
	_xpbar.custom_minimum_size = Vector2(0, 6)
	_xpbar.max_value = 1.0
	_xpbar.step = 0.0
	_xpbar.add_theme_stylebox_override("background", UiTheme.box(UiTheme.C.inset, UiTheme.C.gold_line, 1, 2))
	_xpbar.add_theme_stylebox_override("fill", UiTheme.box(UiTheme.C.gold, Color(0, 0, 0, 0), 0, 2))
	lv.add_child(_xpbar)
	_carried = UiTheme.label("", "Muted", true)
	lv.add_child(_carried)

	left.add_child(UiTheme.label("TREES", "Subheading"))
	_tree_list = UiTheme.vbox(4)
	left.add_child(_tree_list)

	left.add_child(UiTheme.label("ABILITY BAR", "Subheading"))
	_slots = UiTheme.hbox(6)
	left.add_child(_slots)
	_respec = UiTheme.button("UNLEARN ALL", "GhostButton")
	_respec.pressed.connect(_on_respec)
	column.add_child(_respec)

	_canvas = SkillCanvas.new()
	_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_canvas.hovered.connect(func(id: StringName) -> void:
		if _picked == &"":
			_focus = id
			_show_detail())
	_canvas.clicked.connect(_pick)
	_sky = ScrollContainer.new()
	_sky.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sky.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_sky.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var sheet := UiTheme.vbox(0)
	sheet.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sheet.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sheet.add_child(_canvas)
	_sky.add_child(sheet)
	row.add_child(_sky)
	_canvas.walked.connect(func(id: StringName) -> void:      # by keys or pad: on to another star
		if _picked != &"":
			_pick(&"")
			_focus = id
			_show_detail()
		_show_star(id))
	_sky.resized.connect(_canvas._layout)
	_sky.draw.connect(_draw_more)
	_sky.get_v_scroll_bar().value_changed.connect(func(_y: float) -> void: _sky.queue_redraw())
	_sky.get_v_scroll_bar().changed.connect(_sky.queue_redraw)
	_mastery = MasteryPage.new()
	_mastery.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mastery.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_mastery.visible = false
	_mastery.hovered.connect(func(f: String): _family = f; _show_detail())
	sheet.add_child(_mastery)

	var side := UiTheme.vbox(10)
	side.custom_minimum_size.x = 280
	row.add_child(side)
	var card := UiTheme.panel("Card")
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side.add_child(card)
	_detail = UiTheme.vbox(8)
	_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# In a box of its own height: a card being written would stretch the page for a moment and send the tree back to its top.
	var card_scroll := ScrollContainer.new()
	card_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	card_scroll.follow_focus = true
	card_scroll.add_child(_detail)
	card.add_child(card_scroll)


func hints() -> Array:
	return ([["Stick", "Read"], ["A", "Choose"]] if Controls.on_pad else [["Hover", "Read"], ["Click", "Choose"]]) + [["%s to %s" % [Controls.key("skill_1"), Controls.key("skill_4").get_slice(" + ", 1) if Controls.on_pad else Controls.key("skill_4")], "Use powers in the field"]]


func refresh() -> void:
	if _canvas == null:
		return
	_points.text = str(PlayerData.skill_points)
	if PlayerData.level >= PlayerData.MAX_LEVEL:
		_level.text = "Level %d  ·  the summit" % PlayerData.level
		_xpbar.value = 1.0
	else:
		_level.text = "Level %d  ·  %d / %d" % [PlayerData.level, PlayerData.xp, PlayerData.xp_to_next()]
		_xpbar.value = float(PlayerData.xp) / maxf(PlayerData.xp_to_next(), 1)
	_carried.text = ("%d XP at stake until home" % PlayerData.carried_xp) if PlayerData.carried_xp > 0 else ""
	_carried.visible = PlayerData.carried_xp > 0
	var trees := SkillTreeData.trees()
	_tree_index = clampi(_tree_index, 0, trees.size() - 1)
	_build_tree_list(trees)
	_build_slots()
	var cost := PlayerData.respec_cost()
	_respec.text = "UNLEARN ALL  ·  FREE" if cost == 0 else "UNLEARN ALL  ·  %d GOLD" % cost
	_respec.disabled = PlayerData.points_spent() == 0 or not _respec_allowed() or PlayerData.gold < cost
	_respec.tooltip_text = "Only in the outpost." if not _respec_allowed() else ""
	if _focus == &"" and not _on_mastery and _tree_index == 0 and PlayerData.points_spent() == 0 and PlayerData.skill_points > 0:
		_focus = _first_power(trees[0])      # a new hero reads about a power first, and is free to choose another
	if _picked != _focus:
		_picked = &""
	_canvas.picked = _picked
	_canvas.set_tree(trees[_tree_index])
	if _focus != &"" and _canvas._pos.has(_focus) and _canvas._hover == &"":
		_canvas._hover = _focus
	_canvas.visible = not _on_mastery
	_mastery.visible = _on_mastery
	var p := SkillRuntime.player()
	var c := Combat.combatant_of(p) if p else null
	_mastery.held = WeaponMastery.family_of(String(c.weapon.kind)) if c and c.weapon else ""
	_mastery.queue_redraw()
	_show_detail()


## There is more of the tree below: a small arrow at the foot of the page.
func _draw_more() -> void:
	var bar := _sky.get_v_scroll_bar()
	if _on_mastery or bar.max_value - bar.page - bar.value < 8.0:
		return
	var at := Vector2(_sky.size.x * 0.5 + 22.0, _sky.size.y - 9.0)
	for i in 2:
		var c := at + Vector2(0, i * 6.0 - 3.0)
		_sky.draw_polyline(PackedVector2Array([c + Vector2(-9, -4), c + Vector2(0, 3), c + Vector2(9, -4)]), Color(UiTheme.C.gold_bright, 0.55 + 0.4 * i), 1.6, true)


## A star chosen with keys or pad comes into view, its name too.
func _show_star(id: StringName) -> void:
	var y: float = _canvas._pos[id].y
	_sky.scroll_vertical = clampi(_sky.scroll_vertical, ceili(y + 70.0 - _sky.size.y), maxi(floori(y - 50.0), 0))


## With a controller, a new hero starts on the star the page has opened on.
func first_focus() -> Control:
	return _canvas if _focus != &"" and _canvas.visible and PlayerData.points_spent() == 0 else null


func _first_power(tree: Dictionary) -> StringName:
	for n: Dictionary in tree.nodes:
		if n.has("ability") and SkillTreeData.can_learn(n.id):
			return n.id
	return &""


func _respec_allowed() -> bool:
	return not SkillRuntime.beyond


func _build_tree_list(trees: Array) -> void:
	# The list is rebuilt on every refresh: remember which row had pad /
	# keyboard focus so pressing a tree doesn't drop the focus on the floor.
	var foc := get_viewport().gui_get_focus_owner() if get_viewport() else null
	var keep := foc.get_index() if foc and foc.get_parent() == _tree_list else -1
	for c in _tree_list.get_children():
		_tree_list.remove_child(c)
		c.queue_free()
	for i in trees.size():
		var t: Dictionary = trees[i]
		var b := UiTheme.button("", "GhostButton")
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var spent := SkillTreeData.points_in(t)
		b.text = ("%s%s   %d" % ["CLASS  ·  " if t.get("is_class", false) else "", String(t.name).to_upper(), spent])
		b.add_theme_color_override("font_color", (t.accent as Color).lerp(UiTheme.C.ivory, 0.35) if i == _tree_index and not _on_mastery else UiTheme.C.dim)
		if i == _tree_index and not _on_mastery:
			_mark_selected(b, t.accent)
		var idx := i
		b.pressed.connect(func():
			_tree_index = idx
			_on_mastery = false
			_focus = &""
			refresh())
		_tree_list.add_child(b)
	var sum := 0
	for f: String in WeaponMastery.FAMILIES:
		sum += WeaponMastery.rank(f)
	var mb := UiTheme.button("WEAPON MASTERY   %d" % sum, "GhostButton")
	mb.alignment = HORIZONTAL_ALIGNMENT_LEFT
	mb.add_theme_color_override("font_color", UiTheme.C.ivory if _on_mastery else UiTheme.C.dim)
	if _on_mastery:
		_mark_selected(mb, UiTheme.C.gold)
	mb.pressed.connect(func():
		_on_mastery = true
		_family = ""
		_focus = &""
		refresh())
	_tree_list.add_child(mb)
	if keep >= 0 and keep < _tree_list.get_child_count():
		(_tree_list.get_child(keep) as Control).grab_focus.call_deferred()


## The open tree's button wears a tinted fill and an accent bar on its left,
## so it reads as selected at a glance (not just by its text colour).
func _mark_selected(b: Button, acc: Color) -> void:
	var sb := UiTheme.box(Color(acc, 0.14), Color(acc, 0.75), 0, 3)
	sb.border_width_left = 3
	sb.content_margin_left = 14
	for st in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		if st == "focus":
			continue
		b.add_theme_stylebox_override(st, sb)


func _build_slots() -> void:
	for c in _slots.get_children():
		c.queue_free()
	for i in 4:
		var id := StringName(PlayerData.ability_slots[i])
		var s := SlotChip.new()
		s.index = i
		s.skill = id
		s.custom_minimum_size = Vector2(52, 52)
		s.tooltip_text = SkillTreeData.get_node_info(id).get("name", "Empty") if id != &"" else "Empty: learn an active skill, then put it here."
		s.pressed.connect(func():
			if id != &"":
				_focus = id
				_picked = id
				var t := SkillTreeData.tree_of(id)
				_tree_index = SkillTreeData.trees().find(t)
				_on_mastery = false
				refresh())
		_slots.add_child(s)


func _on_respec() -> void:
	if not _respec_allowed():
		return
	if PlayerData.respec():
		_focus = &""
		if menu and menu.has_method("toast"):
			menu.call("toast", "Every skill unlearned. Your points are back.")


## The first click: this star, or none (the sky between them).
func _pick(id: StringName) -> void:
	_picked = id
	_canvas.picked = id
	if id != &"":
		_focus = id
		UiSfx.play("click")
	_show_detail()
	var b := _improve_button()
	if id != &"" and b and not b.disabled and (Controls.on_pad or _canvas.by_keys):
		b.grab_focus()      # the next press improves it; B goes back to the stars


func _improve_button() -> Button:
	for c in _detail.get_children():
		if c.name == &"Improve" and not c.is_queued_for_deletion():
			return c
	return null


## B on a chosen star: back among the stars first.
func step_back() -> bool:
	if _picked == &"" or not Controls.on_pad or _on_mastery:
		return false
	_pick(&"")
	_canvas.grab_focus()
	return true


func _try_learn(id: StringName) -> void:
	if PlayerData.learn(id):
		_canvas.flash(id)


func _show_detail() -> void:
	var old := _improve_button()
	var lit := old != null and old.has_focus()
	for c in _detail.get_children():
		_detail.remove_child(c)
		c.queue_free()
	_write_detail()
	if lit:      # the card was written anew under the same button
		var b := _improve_button()
		if b and not b.disabled:
			b.grab_focus()
		elif _canvas.visible:
			_canvas.grab_focus()


func _write_detail() -> void:
	if _on_mastery and _family != "":
		var f: Dictionary = WeaponMastery.FAMILIES[_family]
		var fr := WeaponMastery.rank(_family)
		_detail.add_child(UiTheme.label("WEAPON MASTERY", "Subheading"))
		_detail.add_child(UiTheme.label(f.name, "HeadingLarge", true))
		_detail.add_child(UiTheme.label("Rank %d of %d   ·   +%s%% damage" % [fr, WeaponMastery.MAX_RANK, String.num(WeaponMastery.PER_RANK * 100.0 * fr, 1)], "Caption"))
		for i in 3:
			var have: bool = fr >= int(WeaponMastery.PERK_RANKS[i])
			_detail.add_child(UiTheme.divider(false))
			var pl := UiTheme.label("RANK %d  ·  %s" % [WeaponMastery.PERK_RANKS[i], String(f.perks[i][0]).to_upper()], "Subheading", true)
			pl.add_theme_color_override("font_color", UiTheme.C.gold_bright if have else UiTheme.C.dim)
			_detail.add_child(pl)
			_detail.add_child(UiTheme.label(String(f.perks[i][1]), "" if have else "Muted", true))
		return
	if _on_mastery:
		_detail.add_child(UiTheme.label("WEAPON MASTERY", "Subheading"))
		_detail.add_child(UiTheme.label("The hand learns what the hand does.", "Italic", true))
		_detail.add_child(UiTheme.divider(false))
		_detail.add_child(UiTheme.label("You get better at the weapons you really use. Every blow that lands on something that fights back counts; heavy blows, criticals and kills count for more.", "", true))
		_detail.add_child(UiTheme.label("Each rank adds 1.5% damage with that kind of weapon. Ranks 3, 6 and 10 each teach a technique, which works while the weapon is in your hand.", "Caption", true))
		_detail.add_child(UiTheme.label("Mastery costs no skill points and is never unlearned.", "Muted", true))
		return
	var n := SkillTreeData.get_node_info(_focus)
	var tree: Dictionary = _canvas.tree
	if n.is_empty():
		var head := UiTheme.label(String(tree.get("name", "")).to_upper(), "Subheading")
		head.add_theme_color_override("font_color", tree.get("accent", UiTheme.C.gold))
		_detail.add_child(head)
		_detail.add_child(UiTheme.label(String(tree.get("blurb", "")), "Italic", true))
		_detail.add_child(UiTheme.divider(false))
		if tree.get("is_class", false):
			for b in tree.get("branches", []):
				_detail.add_child(UiTheme.label(String(b.name).to_upper(), "Subheading"))
				_detail.add_child(UiTheme.label(String(b.blurb), "Caption", true))
			_detail.add_child(UiTheme.spacer(4))
			_detail.add_child(UiTheme.label("Deeper rows open as you level: 1, 3, 7, 12, 18. The ultimate opens at 25 once you hold a keystone.", "Muted", true))
		else:
			_detail.add_child(UiTheme.label("Every class can learn these. Rows open at levels 1, 3, 7, 12 and 18. At 25 you may swear an oath: a strong promise with a price. Only one, across all three trees.", "Muted", true))
		_detail.add_child(UiTheme.spacer(4))
		_detail.add_child(UiTheme.label("One point a level, two at 10, 20, 30 and 40. Experience earned beyond the Wall only counts once you bring it home.", "Muted", true))
		return
	var rank := PlayerData.rank_of(_focus)
	var kick := UiTheme.label(_kind_line(n, tree), "Subheading")
	kick.add_theme_color_override("font_color", tree.get("accent", UiTheme.C.gold))
	_detail.add_child(kick)
	_detail.add_child(UiTheme.label(n.name, "HeadingLarge", true))
	_detail.add_child(UiTheme.label("Rank %d of %d   ·   Level %d" % [rank, n.max, int(n.get("level", 1))], "Caption"))
	_detail.add_child(UiTheme.divider(false))
	_detail.add_child(UiTheme.label(SkillTreeData.describe(n, maxi(rank, 1)), "", true))
	if rank > 0 and rank < int(n.max) and "{v}" in String(n.text):
		_detail.add_child(UiTheme.label("Next rank: " + SkillTreeData.describe(n, rank + 1), "Muted", true))
	if n.has("ability"):
		var ab: Dictionary = n.ability
		var res := "mana" if ab.get("res", "mana") == "mana" else "stamina"
		_detail.add_child(UiTheme.label("%d %s   ·   %d s cooldown" % [int(ab.cost), res, int(ab.cd)], "Caption"))
		var slot := PlayerData.ability_slots.find(&"" if rank == 0 else _focus)
		if slot >= 0:
			var use := UiTheme.label(("You will use it with  %s" if rank == 0 else "You use it with  %s") % Controls.key("skill_%d" % (slot + 1)), "", true)
			use.name = "UseWith"
			use.add_theme_color_override("font_color", UiTheme.C.gold_bright)
			_detail.add_child(use)
	var why := SkillTreeData.blocker(_focus)
	if why != "" and why != "Mastered.":
		var l := UiTheme.label(why, "Muted", true)
		l.add_theme_color_override("font_color", UiTheme.C.bad)
		_detail.add_child(l)
	_detail.add_child(UiTheme.spacer(6))
	if rank < int(n.max):
		if _picked == _focus:
			var b := UiTheme.button("SWEAR IT" if n.get("kind", "") == "oath" else "IMPROVE", "PrimaryButton")
			b.name = "Improve"
			b.disabled = why != "" or PlayerData.skill_points <= 0
			var id := _focus
			b.pressed.connect(func(): _try_learn(id))
			_detail.add_child(b)
			_detail.add_child(UiTheme.label("Costs 1 skill point. You have %d." % PlayerData.skill_points, "Caption", true))
		else:
			_detail.add_child(UiTheme.label("%s to choose it. Costs 1 skill point." % ("Press A" if Controls.on_pad else "Click"), "Caption", true))
	else:
		_detail.add_child(UiTheme.label("MASTERED", "Subheading"))
	if n.has("ability") and rank > 0:
		_detail.add_child(UiTheme.label("PUT ON KEY", "Subheading"))
		var keys := UiTheme.hbox(6)
		for i in 4:
			var kb := UiTheme.button(str(i + 1), "PrimaryButton" if StringName(PlayerData.ability_slots[i]) == _focus else "GhostButton")
			kb.custom_minimum_size = Vector2(44, 0)
			var idx := i
			var id2 := _focus
			kb.pressed.connect(func(): PlayerData.set_ability_slot(idx, id2))
			keys.add_child(kb)
		_detail.add_child(keys)


func _kind_line(n: Dictionary, tree: Dictionary) -> String:
	var kind: String = n.get("kind", "passive")
	var word: String = {"passive": "Passive", "active": "Ability", "upgrade": "Upgrade", "keystone": "Keystone", "oath": "Oath, swear only one", "ultimate": "Ultimate"}.get(kind, "Skill")
	var branch := ""
	if tree.get("is_class", false) and kind != "ultimate":
		var bi := int(n.pos.x) / 3
		var br: Array = tree.get("branches", [])
		if bi < br.size():
			branch = String(br[bi].name).to_upper() + "  ·  "
	return branch + word.to_upper()


## One ability-bar slot in the menu.
class SlotChip extends Button:
	var index := 0
	var skill: StringName = &""

	func _init() -> void:
		flat = true
		focus_mode = Control.FOCUS_NONE

	func _draw() -> void:
		var C := UiTheme.C
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, Color(C.ink, 0.8))
		var n := SkillTreeData.get_node_info(skill) if skill != &"" else {}
		if n.is_empty():
			draw_rect(r.grow(-0.5), Color(C.faint, 0.4), false, 1.0)
		else:
			var acc: Color = SkillTreeData.tree_of(skill).get("accent", C.gold)
			draw_rect(r.grow(-2), Color(acc, 0.15))
			SkillGlyph.draw(self, r.get_center(), size.x * 0.26, String(skill), C.ivory, n.get("kind", ""))
			draw_rect(r, acc.lerp(C.gold_bright, 0.3), false, 1.5)
		var fs := UiTheme.least(self)
		draw_string(UiTheme.font("heading_bold"), Vector2(size.x - fs, size.y - 4), Controls.key("skill_%d" % (index + 1)).get_slice(" + ", 1) if Controls.on_pad else str(index + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, C.gold)


## The selected constellation.
class SkillCanvas extends Control:
	signal hovered(id: StringName)
	signal clicked(id: StringName)
	signal walked(id: StringName)      # by keys or pad

	var tree: Dictionary = {}
	var _pos: Dictionary = {}        # id -> Vector2 (centre)
	var _hover: StringName = &""
	var picked: StringName = &"":
		set(id):
			picked = id
			queue_redraw()
	var by_keys := false             # the last star was chosen with keys or pad
	var _flash_id: StringName = &""
	var _flash_t := 0.0
	var _time := 0.0
	var _top := 86.0
	var _row_h := 80.0
	var _unit := 60.0
	var _fs := 11                    # the letters under the stars
	## Extra space between the class tree's branches, in columns.
	const BRANCH_GAP := 0.7

	func _col_x(col: float) -> float:
		if not tree.get("is_class", false):
			return col + 0.5
		return col + 0.5 + BRANCH_GAP * floorf(col / 3.0)

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		# Pad / keyboard: the tree takes focus, the d-pad or arrows walk
		# between stars and A / Enter chooses the one under the ring.
		focus_mode = Control.FOCUS_ALL
		resized.connect(_layout)
		focus_entered.connect(func():
			if _hover == &"" and not tree.is_empty():
				_set_hover(_first_node()))

	func _first_node() -> StringName:
		var best: StringName = &""
		var by := INF
		for id in _pos:
			var p: Vector2 = _pos[id]
			if p.y + p.x * 0.001 < by:
				by = p.y + p.x * 0.001
				best = id
		return best

	func _set_hover(id: StringName) -> void:
		if id == &"" or id == _hover:
			return
		_hover = id
		hovered.emit(id)
		walked.emit(id)
		queue_redraw()

	## The nearest star in a direction (within a 60 degree cone, favouring
	## straight lines), or "" at the edge of the tree.
	func _step(dir: Vector2) -> StringName:
		if not _pos.has(_hover):
			return _first_node()
		var from: Vector2 = _pos[_hover]
		var best: StringName = &""
		var score := INF
		for id in _pos:
			if id == _hover:
				continue
			var d: Vector2 = _pos[id] - from
			var along := d.dot(dir)
			if along < 4.0:
				continue
			var side := absf(d.cross(dir))
			if side > along * 1.8:
				continue
			var sc := along + side * 2.2
			if sc < score:
				score = sc
				best = id
		return best

	func set_tree(t: Dictionary) -> void:
		tree = t
		_layout()

	func flash(id: StringName) -> void:
		_flash_id = id
		_flash_t = 1.0

	func _layout() -> void:
		_pos.clear()
		if tree.is_empty():
			return
		var cols := int(tree.get("cols", 3))
		var rows := int(tree.get("rows", 5))
		var gutter := 54.0
		var w := size.x - gutter - 10.0
		if not tree.get("is_class", false):
			w = minf(w, 660.0)
		var x0 := gutter + (size.x - gutter - 10.0 - w) * 0.5
		var gaps := BRANCH_GAP * 2.0 if tree.get("is_class", false) else 0.0
		var cw := w / (cols + gaps)
		_unit = cw
		_top = 92.0 if tree.get("is_class", false) else 70.0
		# Two lines of a name need their room below a star: small ones find it, large ones make the tree taller.
		_fs = UiTheme.least(self)
		var view: float = (get_parent().get_parent() as Control).size.y if get_parent() else size.y
		var row := 52.0 + 2.0 * _fs
		if _top + 64.0 + row * (rows - 1) > view:
			row = maxf(row, (view + 33.0 - _top) / maxf(rows - 1, 1))      # the page ends between two rows, not through a star
		custom_minimum_size.y = _top + 64.0 + row * (rows - 1) if _fs > 13 else 0.0
		_row_h = (maxf(size.y, custom_minimum_size.y) - _top - 64.0) / maxf(rows - 1, 1)
		for n in tree.nodes:
			var p: Vector2i = n.pos
			_pos[n.id] = Vector2(x0 + cw * (_col_x(p.x)), _top + _row_h * p.y)
		queue_redraw()

	func _letters_changed() -> void:
		_layout()

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		_time += delta
		_flash_t = maxf(_flash_t - delta * 1.6, 0.0)
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if event.is_action_pressed("ui_accept") and _hover != &"":
			by_keys = true
			clicked.emit(_hover)
			accept_event()
			return
		for pair in [["ui_left", Vector2.LEFT], ["ui_right", Vector2.RIGHT], ["ui_up", Vector2.UP], ["ui_down", Vector2.DOWN]]:
			if event.is_action_pressed(pair[0], true):
				var nxt := _step(pair[1])
				if nxt != &"":
					_set_hover(nxt)
					accept_event()
				elif pair[1] == Vector2.LEFT:
					# Off the left edge: hand focus back to the tree list.
					var prev := find_valid_focus_neighbor(SIDE_LEFT)
					if prev:
						prev.grab_focus()
						accept_event()
				return
		if event is InputEventMouseMotion:
			var h := _hit(event.position)
			if h != _hover:
				_hover = h
				mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if h != &"" else Control.CURSOR_ARROW
				if h != &"":
					hovered.emit(h)
		elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			var h := _hit(event.position)
			by_keys = false
			if h != picked:
				clicked.emit(h)      # "" for the sky: none

	func _hit(p: Vector2) -> StringName:
		for id in _pos:
			if p.distance_to(_pos[id]) < 24.0:
				return id
		return &""

	func _draw() -> void:
		if tree.is_empty():
			return
		var C := UiTheme.C
		var acc: Color = tree.accent
		var hf := UiTheme.font("heading_bold")
		var bf := UiTheme.font("body")
		var is_class: bool = tree.get("is_class", false)
		var cols := int(tree.get("cols", 3))
		# Row levels in the gutter; rows above your level are dimmed.
		var row_levels: Array = ClassSkillTrees.ROW_LEVEL if is_class else SkillTreeData.DISCIPLINE_ROW_LEVEL
		for r in row_levels.size():
			if r >= int(tree.get("rows", 5)):
				break
			var y := _top + _row_h * r
			var open := PlayerData.level >= int(row_levels[r])
			var lt := "LV %d" % int(row_levels[r])
			draw_string(hf, Vector2(6 if _fs < 14 else 0, y + 4), lt, HORIZONTAL_ALIGNMENT_LEFT, -1, _fs, C.gold if open else C.faint)
			_hline(46, size.x - 10, y, Color(C.gold, 0.05 if open else 0.025))
		# Branch headers and dividers.
		if is_class:
			var gutter := 54.0
			var cw := _unit
			var branches: Array = tree.get("branches", [])
			for b in branches.size():
				var cx := gutter + cw * _col_x(b * 3 + 1.0)
				var title := String(branches[b].name).to_upper()
				var spent := 0
				for n in tree.nodes:
					if int(n.pos.x) / 3 == b and n.get("kind", "") != "ultimate":
						spent += PlayerData.rank_of(n.id)
				var tsz := hf.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(15, _fs))
				draw_string(hf, Vector2(cx - tsz.x * 0.5, 24), title, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(15, _fs), acc.lerp(C.ivory, 0.35))
				var sub := "%d spent" % spent
				var ssz := bf.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(12, _fs))
				draw_string(bf, Vector2(cx - ssz.x * 0.5, 42), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(12, _fs), C.dim)
				if b > 0:
					_vline(gutter + cw * (_col_x(b * 3) - 0.5 - BRANCH_GAP * 0.5), 14, _top + _row_h * 4.4, Color(C.gold, 0.14))
		else:
			var title := String(tree.name).to_upper()
			var tsz := hf.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(15, _fs))
			draw_string(hf, Vector2(size.x * 0.5 + 22 - tsz.x * 0.5, 24), title, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(15, _fs), acc.lerp(C.ivory, 0.35))
		# Threads first.
		for n in tree.nodes:
			var reqs: Array = n.requires
			if n.get("kind", "") == "ultimate":
				reqs = []
				for o in tree.nodes:
					if o.get("kind", "") == "keystone":
						reqs.append(o.id)
			for r in reqs:
				if not _pos.has(r) or not _pos.has(n.id):
					continue
				var a: Vector2 = _pos[r]
				var b2: Vector2 = _pos[n.id]
				var dir := (b2 - a).normalized()
				a += dir * 24.0
				b2 -= dir * (28.0 if n.get("capstone", false) else 22.0)
				var lit := PlayerData.rank_of(r) > 0 and PlayerData.rank_of(n.id) > 0
				var open := PlayerData.rank_of(r) > 0
				var col := acc.lerp(C.gold_bright, 0.3) if lit else (Color(acc, 0.55) if open else Color(C.faint, 0.3))
				draw_line(a, b2, col, 2.0 if lit else 1.0, true)
		for n in tree.nodes:
			_draw_node(n, acc, bf)

	func _hline(x0: float, x1: float, y: float, col: Color) -> void:
		draw_line(Vector2(x0, y), Vector2(x1, y), col, 1.0)

	func _vline(x: float, y0: float, y1: float, col: Color) -> void:
		var n := 20
		for i in n:
			var a := float(i) / n
			var b := float(i + 1) / n
			var alpha := col.a * sin(PI * (a + b) * 0.5)
			draw_line(Vector2(x, lerpf(y0, y1, a)), Vector2(x, lerpf(y0, y1, b)), Color(col, alpha), 1.0)

	func _draw_node(n: Dictionary, acc: Color, bf: Font) -> void:
		var C := UiTheme.C
		if not _pos.has(n.id):
			return
		var c: Vector2 = _pos[n.id]
		var rank := PlayerData.rank_of(n.id)
		var avail := SkillTreeData.can_learn(n.id)
		var kind: String = n.get("kind", "passive")
		var cap: bool = n.get("capstone", false)
		var r := 23.0 if kind == "ultimate" else (21.0 if cap else 18.0)
		var hover: bool = n.id == _hover
		var level_ok := PlayerData.level >= int(n.get("level", 1))
		if rank > 0:
			for i in 8:
				draw_circle(c, r + 2 + i * 2.2, Color(acc, 0.035))
			draw_circle(c, r, Color(0.06, 0.05, 0.09))
			draw_circle(c, r, Color(acc, 0.28))
			draw_arc(c, r, 0, TAU, 48, acc.lerp(C.gold_bright, 0.35), 2.0, true)
		else:
			draw_circle(c, r, Color(0.03, 0.025, 0.05, 0.95))
			var ring := Color(acc, 0.5 + 0.35 * sin(_time * 3.0)) if avail and PlayerData.skill_points > 0 else Color(C.faint, 0.45 if level_ok else 0.22)
			draw_arc(c, r, 0, TAU, 48, ring, 1.3, true)
		if kind == "active" or kind == "ultimate":
			# Actives wear a square frame: they go on the ability bar.
			# Four corner brackets (a full box read as a stray outline).
			var s := r + 5.0
			var l := 7.0
			var fc := Color(acc, 0.75 if rank > 0 else 0.35)
			for sx in [-1.0, 1.0]:
				for sy in [-1.0, 1.0]:
					var k := c + Vector2(s * sx, s * sy)
					draw_polyline(PackedVector2Array([k - Vector2(0, l * sy), k, k - Vector2(l * sx, 0)]), fc, 1.2, true)
		if cap:
			var d := r + 8.0
			var dpts := PackedVector2Array([c + Vector2(0, -d), c + Vector2(d, 0), c + Vector2(0, d), c + Vector2(-d, 0), c + Vector2(0, -d)])
			draw_polyline(dpts, Color(acc, 0.7 if rank > 0 else 0.3), 1.0, true)
		if hover:
			for i in 5:
				draw_circle(c, r + 3 + i * 2.0, Color(C.gold_bright, 0.035))
			draw_arc(c, r + 4, 0, TAU, 48, C.gold_bright, 1.4, true)
		if n.id == picked:      # chosen: a heavy ring with four points, whatever the pointer does
			draw_arc(c, r + 7, 0, TAU, 48, C.gold_bright, 2.6, true)
			for dir in [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]:
				UiTheme.draw_diamond(self, c + dir * (r + 8), 3.6, C.gold_bright, true, 1.0)
		if n.id == _flash_id and _flash_t > 0.0:
			draw_arc(c, r + 4 + (1.0 - _flash_t) * 26.0, 0, TAU, 48, Color(C.gold_bright, _flash_t), 2.0, true)
		var rune_col: Color = C.ivory if rank > 0 else (Color(acc, 0.9) if avail else Color(C.faint, 0.7 if level_ok else 0.4))
		SkillGlyph.draw(self, c, r * 0.56, String(n.id), rune_col, kind)
		var mx: int = n.max
		# Name under each star.
		var fs := _fs
		var lines: Array = [String(n.name)]
		if bf.get_string_size(lines[0], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > _unit * ((2.0 if fs < 14 else 3.0) if kind == "keystone" else 1.05) and " " in lines[0]:   # nothing stands beside a keystone, and the ultimate sits close below
			# Long names break onto two lines at the middle space.
			var words: PackedStringArray = String(n.name).split(" ")
			var half := int(ceil(words.size() / 2.0))
			lines = [" ".join(words.slice(0, half)), " ".join(words.slice(half))]
		var ny := c.y + r + (23.0 if mx > 1 else 15.0) + (fs - 11) * 0.6
		var ncol: Color = C.ivory if rank > 0 else (C.dim if level_ok else C.faint)      # far off shows in the ring and the rune: words stay readable
		for li in lines.size():
			var nsz := bf.get_string_size(lines[li], HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
			# a dark breath behind it, so the lines between the stars don't cross the letters
			draw_string_outline(bf, Vector2(c.x - nsz.x * 0.5, ny + li * (fs + 1.0)), lines[li], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 7, Color(0.13, 0.145, 0.185, 0.96))
			draw_string(bf, Vector2(c.x - nsz.x * 0.5, ny + li * (fs + 1.0)), lines[li], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ncol)
		if mx > 1:
			for i in mx:
				var px := c + Vector2((i - (mx - 1) * 0.5) * 9.0, r + 9)
				UiTheme.draw_diamond(self, px, 2.6, acc.lerp(C.gold_bright, 0.3) if i < rank else Color(C.faint, 0.5), i < rank, 1.0)
