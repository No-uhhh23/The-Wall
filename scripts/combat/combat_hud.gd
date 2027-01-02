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
const BossBar := preload("res://scripts/bosses/boss_fight_bar.gd")
const HP_COL := Color(0.74, 0.10, 0.13)
const ST_COL := Color(0.86, 0.60, 0.16)
const MP_COL := Color(0.10, 0.56, 0.60)
var _hp: VitalBar
var _vitals: Control
var _calm := CalmFade.new()
var _coming_back := false
var _was_quiet := false
var _st: VitalBar
var _mp: VitalBar
var _danger: ColorRect
var _weapon_label: Label
var _banner: VBoxContainer
var _banner_title: Label
var _banner_sub: Label
var _target_box: VBoxContainer
var _target_name: Label
var _target_bar: VitalBar
var _target: Node3D
var _target_until := 0
var _overlay: Control
var _death: DeathCard
var _banner_tw: Tween
var _target_stance: VitalBar
var _target_tag: Label
var _target_known: Label
var _known_of: Node3D
var _known_shine := 0.0
var _marks: FightMarks
var friends: FriendMarks      # beyond the Wall, with companions
var other: FriendMarks        # and the other player (scripts/net/traveller_mark.gd)


func _ready() -> void:
	layer = 5
	add_to_group(DialogueBox.HUD_GROUP)
	_combatant = player.get_node("Combatant")
	_combatant.winded.connect(_on_winded)
	_health = Combat.health_of(player)
	_build()
	var lessons := FightLessons.new()
	lessons.combatant = _combatant
	add_child(lessons)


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
	_vitals = vit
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

	_forged = forged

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

	# The crosshair draws itself.
	_overlay = Control.new()
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.draw.connect(_draw_overlay)
	root.add_child(_overlay)

	_marks = FightMarks.new()
	_marks.hud = self
	root.add_child(_marks)

	# Top-centre: target.
	_target_box = VBoxContainer.new()
	_place(_target_box, Vector4(0.5, 0, 0.5, 0), Vector4(-200, 54, 200, 148))      # under the compass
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
	_target_known = _font_label(14, Color(ArtStyle.PALETTE.ivory, 0.85))
	_target_known.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_target_box.add_child(_target_known)
	_target_box.add_child(_target_tag)      # last: it comes and goes, and nothing moves for it

	get_viewport().size_changed.connect(_fit)
	_fit()

	# Messages.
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

	_death = DeathCard.on(self)


var _forged: Control
var _wide := 350.0          # your health bar now

## At a large interface size the picture is fewer points wide: the bars get shorter then, never lower, and
## stop well before whoever you fight. Where they fit they are as drawn.
func _fit() -> void:
	var picture := _overlay.get_viewport_rect().size.x
	_wide = 350.0 if 350.0 <= picture * 0.31 else picture * 0.30
	for e: Array in [[_hp, 350.0], [_st, 276.0], [_mp, 238.0]]:
		_long(e[0], float(e[1]) * _wide / 350.0)
	_forged.custom_minimum_size.x = _wide
	var foe := minf(400.0, picture * 0.45)
	_long(_target_bar, foe)
	_long(_target_stance, foe * 0.625)
	_target_box.offset_left = -foe * 0.5
	_target_box.offset_right = foe * 0.5


func _long(bar: Control, w: float) -> void:
	bar.custom_minimum_size.x = w
	bar.size.x = w


var _shaken := 0.0
var _st_x := 0.0


## No breath for that blow or that roll: the bar shakes its head, and you hear it.
func _on_winded() -> void:
	if _shaken == 0.0:
		_st_x = _st.position.x
	_shaken = 1.0
	CombatSounds.play_2d("winded", {"volume_db": -13.0, "pitch": 1.12 if str(player.get("sex")) == "female" else 0.96})


func _process(delta: float) -> void:
	if _combatant == null:
		return
	_hp.value = _health.ratio()
	_danger.visible = _hp.warning > 0.01
	if _danger.visible:
		(_danger.material as ShaderMaterial).set_shader_parameter("strength", _hp.warning)
	_st.value = clampf(_combatant.stamina / _combatant.max_stamina, 0.0, 1.0)
	if _shaken > 0.0:
		_shaken = maxf(_shaken - delta * 3.2, 0.0)
		_st.position.x = _st_x + sin(_shaken * 26.0) * 7.0 * _shaken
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
	var news := _weapon_label.text != wt       # a weapon switched, arrows found
	_weapon_label.text = wt
	var quiet := RoadQuiet.on and not EssentialsSettings.chosen(CalmFade.KEY, false)      # the climb: only while you run or are hurt
	if quiet and not _was_quiet:
		_calm.put_away()
	_coming_back = (_coming_back or _was_quiet) and not RoadQuiet.on      # switched on in the settings on the way: at once
	_was_quiet = quiet
	_weapon_label.visible = not quiet
	var fight := CalmFade.fighting(_combatant)
	var back := RoadQuiet.much("vitals") if _coming_back and not fight else 1.0      # after the greeting they come softly, stay a while, then rest as always
	_coming_back = _coming_back and back < 1.0
	_vitals.modulate.a = back * _calm.step(delta, (news and not quiet) or fight or _coming_back, quiet or _combatant.arms_away(), 2.0 if quiet else CalmFade.LINGER)
	var eyes_on := locked()
	if eyes_on != null and _target != eyes_on:
		show_target(eyes_on)
	if _target and is_instance_valid(_target) and (Time.get_ticks_msec() < _target_until or _combatant.lock_target == _target) and not Combat.is_dead(_target) and _target != BossBar.on_top():
		_target_box.visible = true
		var from := 54.0 if BossBar.on_top() == null else BossBar.rect().end.y + 4.0      # under the compass, or a boss
		if _target_box.offset_top != from:
			_target_box.offset_top = from
			_target_box.offset_bottom = from + 94.0
		_target_name.text = Combat.display_name_of(_target)
		if _target is Adventurer and _target.level > 0:
			_target_name.text += "  ·  Lv %d" % _target.level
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
				tag = "Begging for mercy  -  [%s] spare" % Controls.key("duel_accept")
		_target_tag.text = tag
		_target_tag.modulate = Color(1.0, 0.35, 0.3) if tag.begins_with("!") else Color.WHITE
		var known := CombatDepth.known_line(_target)
		if known != _target_known.text:      # just found out: it shines for a moment
			_known_shine = 1.0 if _known_of == _target else 0.0
			_target_known.text = known
			_target_known.visible = known != ""
		_known_of = _target
		_known_shine = maxf(_known_shine - delta * 0.45, 0.0)
		_target_known.modulate = Color.WHITE.lerp(Color(1.7, 1.25, 0.55), smoothstep(0.0, 0.4, _known_shine))
	else:
		_target_box.visible = false
	Notices.fight_top = (top_ends() if _target_tag.text != "" else top_ends() + 27.0) if _target_box.visible or BossBar.on_top() != null or _combatant.in_combat() or _marks.busy() else 0.0
	if Notices.fight_top > 0.0:
		Notices.fought_msec = Combat.now_msec()
	Notices.fight_left = 0.0 if PlayerData.ability_slots.all(func(a: Variant) -> bool: return String(a) == "") else 410.0
	Notices.fight_wide = maxf(BossBar.rect().size.x + 50.0, 560.0) if BossBar.on_top() != null else _target_box.size.x if _target_box.visible else 0.0
	_overlay.queue_redraw()


func _exit_tree() -> void:
	Notices.fight_top = 0.0
	Notices.fight_wide = 0.0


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


## The foe you keep your eyes on.
func locked() -> Node3D:
	var t := _combatant.lock_target
	return t if t != null and is_instance_valid(t) and t.is_inside_tree() and not Combat.is_dead(t) else null


## Whose health the bar at the top shows, if it is up.
func top_target() -> Node3D:
	return _target if _target_box.visible and is_instance_valid(_target) else BossBar.on_top()


## The parts of the screen that are spoken for.
func taken() -> Array[Rect2]:
	var out: Array[Rect2] = []
	if _target_box.visible:
		out.append(Rect2(_target_box.global_position.x, 0, _target_box.size.x, top_ends()))
	if BossBar.on_top():
		out.append(BossBar.rect())
	if _vitals.modulate.a > 0.1:
		out.append(Rect2(_vitals.global_position, Vector2(_wide + 18.0, 112)))
	if is_instance_valid(friends) and friends.rows.has_area():
		out.append(friends.rows)
	if is_instance_valid(other) and other.rows.has_area():
		out.append(other.rows)
	out.append_array(Notices.taken())
	return out


## How far down the bar at the top reaches with all that is written under it now.
func top_ends() -> float:
	if not _target_box.visible:
		return 60.0 if BossBar.on_top() == null else BossBar.rect().end.y      # the compass
	for c: Control in [_target_tag, _target_known, _target_stance]:
		if c is not Label or (c as Label).text != "":
			return c.global_position.y + c.size.y
	return 60.0


func show_target(t: Node3D) -> void:
	var eyes_on := locked()
	if eyes_on != null and t != eyes_on:
		return      # a blow that caught somebody else too
	if not is_instance_valid(_target):
		_target = null      # gone from the world while its bar was up
	if t != _target and eyes_on == null and top_target() != null and not Combat.is_dead(_target) and Time.get_ticks_msec() < _target_until - 3400:
		return      # one sweep through two of them: it stays with the first
	if t != _target:
		_target_bar.forget()
		_target_stance.forget()
	_target = t
	_target_until = Time.get_ticks_msec() + 4000


func notice(text: String) -> void:
	Notices.tell(text)


func prompt(text: String) -> void:
	Notices.ask(self, "", text, 5)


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


## You fell; `how` goes under the word. What you lost comes from PlayerAssist (DeathCard.cost).
func death(how: String) -> void:
	_death.fall(how)


func death_clear() -> void:
	_death.clear()
