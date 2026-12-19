class_name CombatHud
extends CanvasLayer
## The fighting HUD: health, stamina and mana bars, weapon, crosshair,
## lock-on marker, the target's health, duel prompts and banners, notices,
## and the death screen. Built in code; restyle freely (menus thread).
## Colours: midnight panels, gold trim, ivory text, crimson health.

var player: CharacterBody3D
var _combatant: Combatant
var _health: Health
var _hp: ProgressBar
var _hp_ghost: ProgressBar
var _st: ProgressBar
var _mp: ProgressBar
var _weapon_label: Label
var _notice: Label
var _prompt: Label
var _banner: VBoxContainer
var _banner_title: Label
var _banner_sub: Label
var _hint: Label
var _target_box: VBoxContainer
var _target_name: Label
var _target_bar: ProgressBar
var _target: Node3D
var _target_until := 0
var _overlay: Control
var _death: ColorRect
var _death_label: Label
var _notice_tw: Tween
var _banner_tw: Tween
var _target_stance: ProgressBar
var _target_tag: Label
var _target_known: Label


func _ready() -> void:
	layer = 5
	_combatant = player.get_node("Combatant")
	_health = Combat.health_of(player)
	_build()


func _font_label(size: int, col: Color = ArtStyle.PALETTE.ivory) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", UiTheme.font("heading_bold" if size >= 24 else "body_bold"))
	l.add_theme_font_size_override("font_size", size + (2 if size < 20 else 0))
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", ArtStyle.PALETTE.ink)
	l.add_theme_constant_override("outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _bar(fill: Color, w: float, h: float) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.custom_minimum_size = Vector2(w, h)
	b.max_value = 1.0
	b.step = 0.0
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(ArtStyle.PALETTE.midnight, 0.85)
	bg.border_color = ArtStyle.PALETTE.gold
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(2)
	var fg := StyleBoxFlat.new()
	fg.bg_color = fill
	fg.set_corner_radius_all(1)
	fg.content_margin_top = 2
	b.add_theme_stylebox_override("background", bg)
	b.add_theme_stylebox_override("fill", fg)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b


static func _place(c: Control, anchors: Vector4, offsets: Vector4) -> void:
	c.anchor_left = anchors.x
	c.anchor_top = anchors.y
	c.anchor_right = anchors.z
	c.anchor_bottom = anchors.w
	c.offset_left = offsets.x
	c.offset_top = offsets.y
	c.offset_right = offsets.z
	c.offset_bottom = offsets.w


func _build() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# Bottom-left: vitals.
	var vit := VBoxContainer.new()
	_place(vit, Vector4(0, 1, 0, 1), Vector4(28, -190, 328, -84))
	vit.add_theme_constant_override("separation", 5)
	vit.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(vit)
	_weapon_label = _font_label(16, ArtStyle.PALETTE.gold)
	vit.add_child(_weapon_label)
	var hp_stack := Control.new()
	hp_stack.custom_minimum_size = Vector2(300, 16)
	hp_stack.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	hp_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vit.add_child(hp_stack)
	_hp_ghost = _bar(Color(0.95, 0.85, 0.7, 0.8), 300, 16)
	hp_stack.add_child(_hp_ghost)
	_hp = _bar(ArtStyle.PALETTE.crimson.lightened(0.15), 300, 16)
	(_hp.get_theme_stylebox("background") as StyleBoxFlat).bg_color = Color(0, 0, 0, 0)
	hp_stack.add_child(_hp)
	for b in [_hp_ghost, _hp]:
		_place(b, Vector4(0, 0, 1, 1), Vector4.ZERO)
	_st = _bar(ArtStyle.PALETTE.gold, 240, 9)
	_st.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	vit.add_child(_st)
	_mp = _bar(ArtStyle.PALETTE.relic_teal.darkened(0.15), 200, 7)
	_mp.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	vit.add_child(_mp)

	# Crosshair and lock marker draw themselves.
	_overlay = Control.new()
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.draw.connect(_draw_overlay)
	root.add_child(_overlay)

	# Top-centre: target.
	_target_box = VBoxContainer.new()
	_place(_target_box, Vector4(0.5, 0, 0.5, 0), Vector4(-180, 26, 180, 120))
	_target_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_target_box.visible = false
	root.add_child(_target_box)
	_target_name = _font_label(18)
	_target_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_target_box.add_child(_target_name)
	_target_bar = _bar(ArtStyle.PALETTE.crimson.lightened(0.1), 360, 10)
	_target_box.add_child(_target_bar)
	# Stance: when it runs out they're Exposed (CombatDepth).
	_target_stance = _bar(ArtStyle.PALETTE.gold, 240, 5)
	_target_stance.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_target_box.add_child(_target_stance)
	_target_tag = _font_label(16, ArtStyle.PALETTE.gold)
	_target_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_target_box.add_child(_target_tag)
	_target_known = _font_label(14, Color(ArtStyle.PALETTE.ivory, 0.85))
	_target_known.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_target_box.add_child(_target_known)

	# Messages.
	_notice = _font_label(20)
	_place(_notice, Vector4(0.5, 0.7, 0.5, 0.7), Vector4(-450, 0, 450, 60))
	_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(_notice)
	_prompt = _font_label(22, ArtStyle.PALETTE.gold)
	_place(_prompt, Vector4(0.5, 0.6, 0.5, 0.6), Vector4(-450, 0, 450, 40))
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(_prompt)
	_banner = VBoxContainer.new()
	_place(_banner, Vector4(0.5, 0.24, 0.5, 0.24), Vector4(-400, 0, 400, 120))
	_banner.pivot_offset = Vector2(400, 60)
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.modulate.a = 0.0
	root.add_child(_banner)
	_banner_title = _font_label(64, ArtStyle.PALETTE.gold)
	_banner_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_title.add_theme_constant_override("outline_size", 12)
	_banner.add_child(_banner_title)
	_banner_sub = _font_label(22)
	_banner_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.add_child(_banner_sub)

	_hint = _font_label(14, Color(ArtStyle.PALETTE.ivory, 0.8))
	_place(_hint, Vector4(1, 1, 1, 1), Vector4(-620, -104, -24, -58))   # above the experience bar
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.text = "LMB attack (hold: heavy)   RMB block, parry on the flash   Ctrl dodge   Q lock on\nRMB during a heavy: feint   Hit Exposed foes for a riposte   G duel   E take pack"
	root.add_child(_hint)
	var tw := _hint.create_tween()
	tw.tween_interval(14.0)
	tw.tween_property(_hint, "modulate:a", 0.0, 2.0)

	_death = ColorRect.new()
	_death.set_anchors_preset(Control.PRESET_FULL_RECT)
	_death.color = Color(ArtStyle.PALETTE.ink, 0.0)
	_death.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_death.visible = false
	root.add_child(_death)
	_death_label = _font_label(56, ArtStyle.PALETTE.crimson.lightened(0.25))
	_death_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_death_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_death_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_death.add_child(_death_label)


func _process(delta: float) -> void:
	if _combatant == null:
		return
	_hp.value = _health.ratio()
	_hp_ghost.value = move_toward(_hp_ghost.value, _hp.value, delta * (0.35 if _hp_ghost.value > _hp.value else 5.0))
	_st.value = clampf(_combatant.stamina / _combatant.max_stamina, 0.0, 1.0)
	_mp.value = _combatant.mana / _combatant.max_mana
	_mp.visible = _combatant.weapon != null and _combatant.weapon.is_magic() or _mp.value < 0.999
	var w := _combatant.weapon
	var wt := w.display_name if w else ""
	if w and w.kind == "crossbow":
		wt += "  -  " + ("loaded" if _combatant.loaded else "reloading")
	if _combatant.offhand:
		wt += "  +  " + _combatant.offhand.display_name
	_weapon_label.text = wt
	if _target and is_instance_valid(_target) and (Time.get_ticks_msec() < _target_until or _combatant.lock_target == _target) and not Combat.is_dead(_target):
		_target_box.visible = true
		_target_name.text = Combat.display_name_of(_target)
		var th := Combat.health_of(_target)
		if th:
			_target_bar.value = th.ratio()
		elif "health" in _target and "max_health" in _target:
			_target_bar.value = float(_target.health) / maxf(float(_target.max_health), 1.0)
		_target_stance.value = CombatDepth.stance_ratio(_target)
		var tag := ""
		if CombatDepth.is_exposed(_target):
			tag = "EXPOSED  -  strike now"
		elif CombatDepth.is_perilous(_target):
			tag = "! Perilous  -  roll"
		else:
			var tb := _target.get_node_or_null("NpcCombatBrain") as NpcCombatBrain
			if tb and tb.is_begging():
				tag = "Begging for mercy  -  [Y] spare"
		_target_tag.text = tag
		_target_tag.modulate = Color(1.0, 0.35, 0.3) if tag.begins_with("!") else Color.WHITE
		_target_known.text = CombatDepth.known_line(_target)
	else:
		_target_box.visible = false
		if _combatant.lock_target:
			show_target(_combatant.lock_target)
	_overlay.queue_redraw()


func _draw_overlay() -> void:
	var vp := _overlay.get_viewport_rect().size
	var c := vp * 0.5
	var gold: Color = ArtStyle.PALETTE.gold
	if _combatant.uses_aim() and not _combatant.is_dead():
		# Four hairlines round an open middle, and a pinpoint. A faint dark edge
		# keeps it readable against snow and sky.
		var gap := 3.0 if _combatant.want_block else 5.0
		for dir: Vector2 in [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]:
			_overlay.draw_line(c + dir * gap, c + dir * (gap + 3.5), Color(0, 0, 0, 0.25), 1.6, true)
			_overlay.draw_line(c + dir * gap, c + dir * (gap + 3.5), Color(ArtStyle.PALETTE.ivory, 0.75), 0.7, true)
		_overlay.draw_circle(c, 0.7, Color(ArtStyle.PALETTE.ivory, 0.85), true, -1.0, true)
		if _combatant.state == Combatant.State.DRAW:
			_overlay.draw_arc(c, 13.0, -PI * 0.5, -PI * 0.5 + TAU * _combatant.draw_amount, 32, Color(gold, 0.6), 1.0, true)
		if _combatant.state == Combatant.State.RELOAD and _combatant.weapon:
			var k := 1.0 - _combatant.reload_left / maxf(_combatant.weapon.reload_time, 0.01)
			_overlay.draw_arc(c, 13.0, -PI * 0.5, -PI * 0.5 + TAU * k, 32, Color(ArtStyle.PALETTE.ivory, 0.4), 1.0, true)
	var t := _combatant.lock_target
	var cam := _overlay.get_viewport().get_camera_3d()
	if t and is_instance_valid(t) and cam and not cam.is_position_behind(Combat.aim_point_of(t)):
		var p := cam.unproject_position(Combat.aim_point_of(t))
		var s := 9.0
		var diamond := PackedVector2Array([p + Vector2(0, -s), p + Vector2(s, 0), p + Vector2(0, s), p + Vector2(-s, 0)])
		_overlay.draw_colored_polygon(diamond, Color(ArtStyle.PALETTE.crimson, 0.85))
		diamond.append(p + Vector2(0, -s))
		_overlay.draw_polyline(diamond, gold, 1.5, true)


func show_target(t: Node3D) -> void:
	_target = t
	_target_until = Time.get_ticks_msec() + 4000


func notice(text: String) -> void:
	_notice.text = text
	_notice.modulate.a = 1.0
	if _notice_tw:
		_notice_tw.kill()
	_notice_tw = _notice.create_tween()
	_notice_tw.tween_interval(3.5)
	_notice_tw.tween_property(_notice, "modulate:a", 0.0, 0.8)


func prompt(text: String) -> void:
	_prompt.text = text


## Big centred title: "En garde", "Victory", "Defeat".
func banner(title: String, sub: String) -> void:
	_banner_title.text = title
	_banner_sub.text = sub
	_banner.scale = Vector2(1.15, 1.15)
	if _banner_tw:
		_banner_tw.kill()
	var tw := _banner.create_tween()
	_banner_tw = tw
	tw.tween_property(_banner, "modulate:a", 1.0, 0.12)
	tw.parallel().tween_property(_banner, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_interval(1.8)
	tw.tween_property(_banner, "modulate:a", 0.0, 0.6)


func death(killer_name: String) -> void:
	_death.visible = true
	_death_label.text = "Fallen" + ("\n\nSlain by %s" % killer_name if killer_name != "" else "")
	_death_label.add_theme_font_size_override("font_size", 56)
	_death.create_tween().tween_property(_death, "color:a", 0.72, 1.6)


func death_clear() -> void:
	_death.visible = false
	_death.color.a = 0.0
