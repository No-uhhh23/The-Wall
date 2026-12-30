class_name SkillBar
extends CanvasLayer
## The ability bar: four rune slots at the bottom of the screen (keys 1-4)
## with cooldown sweeps and costs, a thin experience line under them, the XP
## you are carrying home while beyond the Wall, and level-up banners.

const VitalBar := preload("res://scripts/ui/vital_bar.gd")
const QuickSlot := preload("res://scripts/ui/quick_slot.gd")
const SLOT := 58.0
const GAP := 10.0

var _xp: VitalBar
var quick: QuickSlot            # the potion at hand, right of the four
var caster: SkillCaster
var _draw: Control
var _banner: VBoxContainer
var _badge: PanelContainer
var _badge_text: Label
var _banner_title: Label
var _banner_sub: Label
var _flash: Dictionary = {}     # skill id -> 0..1
var _deny: Dictionary = {}      # skill id -> {t, text}
var _time := 0.0
var _calm := CalmFade.new()
var _last := []


func _ready() -> void:
	visibility_changed.connect(func() -> void:      # a talk or a title hides the bar: the rest of the time comes after
		if _banner_tw and _banner_tw.is_valid():
			if visible:
				_banner_tw.play()
			else:
				_banner_tw.pause())
	layer = 5
	add_to_group(DialogueBox.HUD_GROUP)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_draw = Control.new()
	_draw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_draw.anchor_left = 0.5
	_draw.anchor_right = 0.5
	_draw.anchor_top = 1.0
	_draw.anchor_bottom = 1.0
	var w := SLOT * 4 + GAP * 3 + 40
	_draw.offset_left = -w * 0.5
	_draw.offset_right = w * 0.5
	_draw.offset_top = -118
	_draw.offset_bottom = -16
	_draw.draw.connect(_paint)
	root.add_child(_draw)
	_xp = VitalBar.new()
	_xp.setup(Color(0.80, 0.66, 0.38), SLOT * 4 + GAP * 3 + 16, 15, 11, false, 10.0, 2.3)
	_xp.position = Vector2(12, 22.0 + SLOT + 16.0 - 7.5)
	_xp.size = _xp.custom_minimum_size
	_draw.add_child(_xp)
	quick = QuickSlot.new()
	_draw.add_child(quick)

	# a point to spend: the key and a few words, still, for as long as it waits
	_badge = PanelContainer.new()
	_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_badge.anchor_left = 0.5
	_badge.anchor_right = 0.5
	_badge.anchor_top = 1.0
	_badge.anchor_bottom = 1.0
	_badge.grow_vertical = Control.GROW_DIRECTION_BOTH
	_badge.offset_left = w * 0.5 + GAP * 2.0 + SLOT - 8.0      # past the quick slot
	_badge.offset_top = -118.0 + 22.0 + SLOT + 10.0      # clear of the lower edge
	_badge.offset_bottom = _badge.offset_top
	_badge.add_theme_stylebox_override("panel", UiTheme.box(Color(UiTheme.C.ink, 0.72), Color(UiTheme.C.gold, 0.5), 1, 4))
	_badge_text = _label(15, UiTheme.C.ivory, "body")
	_badge_text.add_theme_constant_override("outline_size", 0)
	_badge.add_child(_badge_text)
	_badge.modulate.a = 0.0
	root.add_child(_badge)

	_banner = VBoxContainer.new()
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.anchor_left = 0.5
	_banner.anchor_right = 0.5
	_banner.anchor_top = 0.2
	_banner.anchor_bottom = 0.2
	_banner.offset_left = -320
	_banner.offset_right = 320
	_banner.alignment = BoxContainer.ALIGNMENT_CENTER
	_banner.modulate.a = 0.0
	root.add_child(_banner)
	_banner_title = _label(34, UiTheme.C.gold_bright, "heading_bold")
	_banner_sub = _label(16, UiTheme.C.ivory, "body")
	_banner.add_child(_banner_title)
	_banner.add_child(_banner_sub)


func _label(size: int, col: Color, font: String) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", UiTheme.font(font))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", UiTheme.C.ink)
	l.add_theme_constant_override("outline_size", 8)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## A new level. Waits for a story title, and then for whatever talk or fight has begun meanwhile; two levels at once are
## one banner, the last. What still waits when you leave comes up on the other side.
func banner(title: String, sub: String, sound := "") -> void:
	_owed = [title, sub, sound]
	_held = not visible      # looked at in the next frame: the same news often begins a story as well


static var _owed: Array = []
static var _banner_tw: Tween
var _held := false


func _pay_owed() -> void:
	_held = _held or TitleCard.due > 0
	if _held and (TitleCard.due > 0 or not visible or _fighting()):
		return
	var b := _owed
	_owed = []
	_held = false
	_show_banner(b[0], b[1])
	if b[2] != "":
		Moments.ring(b[2])


func _fighting() -> bool:
	return caster != null and is_instance_valid(caster.body) and Combat.combatant_of(caster.body) != null and Combat.combatant_of(caster.body).in_combat()


## Is a level being told, or about to be?
static func telling() -> bool:
	return not _owed.is_empty() or (_banner_tw != null and _banner_tw.is_valid())


static var _over: Control      # the banner, while it is up


## Marks over people's heads step aside for the news: call it every frame with the marks that are up.
static func keep_clear(marks: Array, delta: float) -> void:
	var up := is_instance_valid(_over) and _over.is_visible_in_tree() and _over.modulate.a > 0.01
	var box := Rect2()
	var cam: Camera3D = null
	for m: Label3D in marks:
		if not up and m.modulate.a == 1.0:
			continue
		if up and cam == null:
			cam = m.get_viewport().get_camera_3d()
			box = (_over.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, _over.size)).grow(24.0)
		var under := up and cam != null and not cam.is_position_behind(m.global_position) and box.has_point(cam.unproject_position(m.global_position))
		m.modulate.a = move_toward(m.modulate.a, 0.0 if under else 1.0, delta * 5.0)
		m.outline_modulate.a = m.modulate.a


func _show_banner(title: String, sub: String) -> void:
	_over = _banner
	_banner_title.text = title
	_banner_sub.text = sub
	if _banner_tw:
		_banner_tw.kill()
	_banner.scale = Vector2(0.92, 0.92)
	_banner.pivot_offset = Vector2(320, 30)
	_banner_tw = create_tween()
	_banner_tw.tween_property(_banner, "modulate:a", 1.0, 0.35)
	_banner_tw.parallel().tween_property(_banner, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_banner_tw.tween_interval(3.2)
	_banner_tw.tween_property(_banner, "modulate:a", 0.0, 0.8)


func flash(id: StringName) -> void:
	_flash[id] = 1.0


func deny(id: StringName, text: String) -> void:
	_deny[id] = {"t": 1.0, "text": text}


func _process(delta: float) -> void:
	_time += delta
	if not _owed.is_empty():
		_pay_owed()
	for k in _flash.keys():
		_flash[k] = float(_flash[k]) - delta * 2.5
		if _flash[k] <= 0.0:
			_flash.erase(k)
	for k in _deny.keys():
		_deny[k].t = float(_deny[k].t) - delta * 1.4
		if _deny[k].t <= 0.0:
			_deny.erase(k)
	var c := caster.combatant if caster else null
	var now := [PlayerData.xp, PlayerData.carried_xp, PlayerData.level, PlayerData.ability_slots.hash(), PlayerData.quick_item, quick._shown, PlayerData.count_of(quick._shown)]
	_draw.modulate.a = _calm.step(delta, now != _last or quick._tell > 0.0 or not _flash.is_empty() or not _deny.is_empty() or CalmFade.fighting(c) or _cooling(), c != null and c.arms_away()) * RoadQuiet.much("level")
	_show_badge(delta)
	# Drawn afresh when there is something to see move; else ten times a second is plenty.
	_redraw -= delta
	if caster:
		quick.body = caster.body
	quick.refresh(delta)
	_place_quick()
	if _redraw <= 0.0 or now != _last or not _flash.is_empty() or not _deny.is_empty() or _cooling():
		_redraw = 0.1
		_draw.queue_redraw()
	_last = now


## Right of the ability slots. At a large interface size the quest text hangs down to there: then over your
## health, past the row of weapons (WeaponStrip).
func _place_quick() -> void:
	var picture := _draw.get_viewport_rect().size
	if picture.x >= 900.0:
		quick.position = Vector2(_draw.size.x - 20.0 + GAP * 2.0, 22.0)
		return
	var sets := PlayerData.weapon_sets.size()
	quick.global_position = Vector2(28.0 + (sets * 47.0 + 20.0 if sets > 1 else 0.0), picture.y - 196.0 - SLOT)


func _show_badge(delta: float) -> void:
	var points := PlayerData.skill_points
	_badge.modulate.a = move_toward(_badge.modulate.a, 1.0 if points > 0 else 0.0, delta * 2.0) if RoadQuiet.much("level") >= 1.0 else minf(_badge.modulate.a, RoadQuiet.much("level"))
	_badge.visible = _badge.modulate.a > 0.0
	if _badge.visible and points > 0:
		var t := "%s   %d skill point%s" % [FirstPower.sign_of(), points, "" if points == 1 else "s"]
		if _badge_text.text != t:
			_badge_text.text = t


var _redraw := 0.0


func _cooling() -> bool:
	if caster:
		for s in PlayerData.ability_slots:
			if StringName(s) != &"" and caster.cooldown_left(StringName(s)) > 0.0:
				return true
	return false


func _any_slot() -> bool:
	for s in PlayerData.ability_slots:
		if StringName(s) != &"":
			return true
	return false


func _paint() -> void:
	if caster == null or caster.combatant == null:
		return
	var C := UiTheme.C
	var hf := UiTheme.font("heading_bold")
	var bf := UiTheme.font("body")
	var w := _draw.size.x
	var x0 := (w - (SLOT * 4 + GAP * 3)) * 0.5
	var y0 := 22.0
	var show_slots := _any_slot()
	# Carried XP while beyond the Wall.
	if SkillRuntime.beyond and PlayerData.carried_xp > 0:
		var t := "Carrying %d XP home" % PlayerData.carried_xp
		var tsz := bf.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
		var ty := y0 - 8.0 if show_slots else y0 + SLOT - 8.0
		_text(bf, Vector2(w * 0.5 - tsz.x * 0.5, ty), t, 13, C.gold_bright)
	if show_slots:
		for i in 4:
			_paint_slot(Rect2(x0 + i * (SLOT + GAP), y0, SLOT, SLOT), i, hf, bf)
	# Experience line.
	var ly := y0 + SLOT + 16.0
	var lw := SLOT * 4 + GAP * 3
	var k := 1.0 if PlayerData.level >= PlayerData.MAX_LEVEL else clampf(float(PlayerData.xp) / maxf(PlayerData.xp_to_next(), 1), 0.0, 1.0)
	_xp.value = k
	var lv := "LV %d" % PlayerData.level
	_text(hf, Vector2(x0 - 56, ly + 5), lv, 12, C.gold)


func _text(f: Font, p: Vector2, t: String, size: int, col: Color) -> void:
	_draw.draw_string_outline(f, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 5, Color(UiTheme.C.ink, 0.9))
	_draw.draw_string(f, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


func _paint_slot(r: Rect2, i: int, hf: Font, bf: Font) -> void:
	var C := UiTheme.C
	var id := StringName(PlayerData.ability_slots[i])
	var c := r.get_center()
	_draw.draw_rect(r, Color(C.ink, 0.78))
	var n := SkillTreeData.get_node_info(id) if id != &"" else {}
	var tree := SkillTreeData.tree_of(id) if id != &"" else {}
	var acc: Color = tree.get("accent", C.gold)
	if n.is_empty():
		_draw.draw_rect(r, Color(C.faint, 0.35), false, 1.0)
	else:
		var left := caster.cooldown_left(id)
		var cost := caster.cost_of(id)
		var res: String = n.ability.get("res", "mana")
		var have := caster.combatant.mana if res == "mana" else caster.combatant.stamina
		var ready := left <= 0.0
		var afford := have >= cost
		_draw.draw_rect(r.grow(-3), Color(acc, 0.16 if ready else 0.06))
		var rune_col: Color = C.ivory if ready and afford else Color(C.faint, 0.9)
		SkillGlyph.draw(_draw, c + Vector2(0, -3), SLOT * 0.28, String(id), rune_col, n.get("kind", ""))
		if not ready:
			var k := caster.cooldown_ratio(id)
			_pie(c, SLOT * 0.72, k, Color(0, 0, 0, 0.55))
			var s := "%d" % int(ceil(left))
			var ssz := hf.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 18)
			_text(hf, c + Vector2(-ssz.x * 0.5, 7), s, 18, C.ivory)
		var charges := caster._charges(id)
		if charges > 1:
			for j in charges:
				UiTheme.draw_diamond(_draw, Vector2(r.end.x - 8 - j * 8, r.position.y + 8), 2.6,
						acc if j < caster.charges_ready(id) else Color(C.faint, 0.6), j < caster.charges_ready(id))
		# Cost, coloured by resource.
		var cc: Color = Color(0.45, 0.85, 1.0) if res == "mana" else C.gold
		if not afford:
			cc = C.bad
		_text(bf, Vector2(r.position.x + 4, r.end.y - 4), str(int(round(cost))), 11, cc)
		if not afford:      # crossed out, not only red
			var wide := bf.get_string_size(str(int(round(cost))), HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
			_draw.draw_line(Vector2(r.position.x + 2, r.end.y - 5), Vector2(r.position.x + 6 + wide, r.end.y - 11), cc, 1.6, true)
		var border := acc.lerp(C.gold_bright, 0.3) if ready and afford else Color(C.gold, 0.4)
		_draw.draw_rect(r, border, false, 1.5)
		if _flash.has(id):
			var f: float = _flash[id]
			_draw.draw_rect(r.grow(2 + (1.0 - f) * 10), Color(C.gold_bright, f), false, 2.0)
		if _deny.has(id):
			var dt: Dictionary = _deny[id]
			_draw.draw_rect(r, Color(C.bad, float(dt.t)), false, 2.0)
			var tsz := bf.get_string_size(dt.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12)
			_text(bf, Vector2(c.x - tsz.x * 0.5, r.position.y - 10), dt.text, 12, Color(C.bad.lightened(0.3), float(dt.t)))
	# Key number.
	var key: String = "ABXY"[i] if Controls.on_pad else str(i + 1)
	if i == 0 and Controls.on_pad:
		_text(hf, Vector2(r.position.x - 30, r.get_center().y + 5), "LB", 14, C.gold)
	_text(hf, Vector2(r.end.x - 12, r.end.y - 4), key, 12, C.gold)


func _pie(c: Vector2, r: float, k: float, col: Color) -> void:
	if k <= 0.0:
		return
	var pts := PackedVector2Array([c])
	var steps := 24
	for s in steps + 1:
		var a := -PI * 0.5 + TAU * k * float(s) / steps
		var p := c + Vector2(cos(a), sin(a)) * r
		p.x = clampf(p.x, c.x - SLOT * 0.5 + 3, c.x + SLOT * 0.5 - 3)
		p.y = clampf(p.y, c.y - SLOT * 0.5 + 3, c.y + SLOT * 0.5 - 3)
		pts.append(p)
	_draw.draw_colored_polygon(pts, col)
