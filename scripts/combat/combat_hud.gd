class_name CombatHud
extends CanvasLayer
## The fighting HUD: health, stamina and mana bars, weapon, crosshair,
## lock-on marker, the target's health, duel prompts and banners, notices,
## and the death screen. Built in code; restyle freely (menus thread).
## Colours: midnight panels, gold trim, ivory text, crimson health.

var player: CharacterBody3D
var _combatant: Combatant
var _health: Health
const VitalBar := preload("res://scripts/ui/vital_bar.gd")
const HP_COL := Color(0.74, 0.10, 0.13)
const ST_COL := Color(0.86, 0.60, 0.16)
const MP_COL := Color(0.10, 0.56, 0.60)
var _hp: VitalBar
var _st: VitalBar
var _mp: VitalBar
var _danger: ColorRect
var _weapon_label: Label
var _notice: Label
var _prompt: Label
var _banner: VBoxContainer
var _banner_title: Label
var _banner_sub: Label
var _hint: Label
var _target_box: VBoxContainer
var _target_name: Label
var _target_bar: VitalBar
var _target: Node3D
var _target_until := 0
var _overlay: Control
var _death: ColorRect
var _death_label: Label
var _notice_tw: Tween
var _banner_tw: Tween
var _target_stance: VitalBar
var _target_tag: Label
var _target_known: Label


func _ready() -> void:
	layer = 5
	add_to_group(DialogueBox.HUD_GROUP)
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


func _bar(fill: Color, w: float, h: float, frame_h: float, gem := false, notches := 4.0, rim := 3.0) -> VitalBar:
	var b := VitalBar.new()
	b.setup(fill, w, h, frame_h, gem, notches, rim)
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
	# The gems hang in one line, the bars step back like a blade's edge.
	var forged := Control.new()
	forged.custom_minimum_size = Vector2(350, 80)
	forged.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vit.add_child(forged)
	_hp = _bar(HP_COL, 350, 36, 21, true, 4.0, 3.2)
	_hp.warn_below = 0.3
	_st = _bar(ST_COL, 276, 26, 15, true, 4.0, 2.7)
	_mp = _bar(MP_COL, 238, 24, 13, true, 4.0, 2.5)
	var y := 0.0
	for b: VitalBar in [_hp, _st, _mp]:
		b.position = Vector2(18.0 - b.custom_minimum_size.y * 0.5, y)
		b.size = b.custom_minimum_size
		forged.add_child(b)
		y += b.custom_minimum_size.y - 1.0

	# Close to death the edges of the world go dark red, in time with the bar.
	_danger = ColorRect.new()
	_danger.set_anchors_preset(Control.PRESET_FULL_RECT)
	_danger.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_danger.visible = false
	var dm := ShaderMaterial.new()
	dm.shader = preload("res://art/shaders/danger_edge.gdshader")
	_danger.material = dm
	root.add_child(_danger)
	root.move_child(_danger, 0)

	# Crosshair and lock marker draw themselves.
	_overlay = Control.new()
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.draw.connect(_draw_overlay)
	root.add_child(_overlay)

	# Top-centre: target.
	_target_box = VBoxContainer.new()
	_place(_target_box, Vector4(0.5, 0, 0.5, 0), Vector4(-200, 26, 200, 120))
	_target_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_target_box.visible = false
	root.add_child(_target_box)
	_target_name = _font_label(18)
	_target_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_target_box.add_child(_target_name)
	_target_bar = _bar(HP_COL, 400, 22, 17)
	_target_box.add_child(_target_bar)
	# Stance: when it runs out they're Exposed (CombatDepth).
	_target_stance = _bar(ST_COL, 250, 13, 10, false, 0.0, 2.2)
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
	# A narrow column that ends above the ability slots and the experience bar and
	# grows upwards, so it meets neither them nor the health bars at any interface size.
	_place(_hint, Vector4(1, 1, 1, 1), Vector4(-364, -260, -24, -134))
	_hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hint.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_hint.text = "\n".join([
		"LMB attack   hold for a heavy blow",
		"RMB block   parry on the flash   feint in a heavy",
		"Ctrl dodge",
		"Q lock on / let go   Wheel other target",
		"Hit an Exposed foe for a riposte",
		"E take pack   G duel"])
	root.add_child(_hint)
	var tw := _hint.create_tween()
	tw.tween_interval(14.0)
	tw.tween_property(_hint, "self_modulate:a", 0.0, 2.0)    # `modulate` is for Minimap.veil
	_hint.add_to_group(Minimap.VEILED)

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


func _process(_delta: float) -> void:
	if _combatant == null:
		return
	_hp.value = _health.ratio()
	_danger.visible = _hp.warning > 0.01
	if _danger.visible:
		(_danger.material as ShaderMaterial).set_shader_parameter("strength", _hp.warning)
	_st.value = clampf(_combatant.stamina / _combatant.max_stamina, 0.0, 1.0)
	_mp.value = _combatant.mana / _combatant.max_mana
	_mp.visible = _combatant.weapon != null and _combatant.weapon.is_magic() or _mp.value < 0.999
	var w := _combatant.weapon
	var wt := w.display_name if w else ""
	if w and w.kind == "crossbow":
		wt += "  -  " + ("loaded" if _combatant.loaded else "reloading" if _combatant.has_arrows() else "empty")
	var shoots := w != null and w.kind in WeaponData.RANGED_KINDS
	var arrows := PlayerData.count_of(PlayerData.ARROW) if shoots else 0
	if shoots:
		wt += "  -  " + ("no arrows" if arrows == 0 else "1 arrow" if arrows == 1 else "%d arrows" % arrows)
	_weapon_label.modulate = Color(1.0, 0.45, 0.38) if shoots and arrows == 0 else Color.WHITE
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
	if _combatant.uses_aim() and not _combatant.is_dead() and not _combatant.arms_away():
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
	if t != _target:
		_target_bar.forget()
		_target_stance.forget()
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


func death(killer_name: String, how := "") -> void:
	_death.visible = true
	_death_label.text = "Fallen" + ("\n\nSlain by %s" % killer_name if killer_name != "" else ("\n\n" + how if how != "" else ""))
	_death_label.add_theme_font_size_override("font_size", 56)
	_death.create_tween().tween_property(_death, "color:a", 0.72, 1.6)


func death_clear() -> void:
	_death.visible = false
	_death.color.a = 0.0
