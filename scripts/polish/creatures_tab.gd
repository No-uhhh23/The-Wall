extends MenuTab
## The Creatures page: every beast beyond the Wall, by region. Those you have
## not met are only a shape. Meeting one shows it; fighting it teaches what
## it is weak to; felling one tells what it drops. Once met, the map can show
## where it lives (Habitats).

const Log := preload("res://scripts/polish/beast_log.gd")
const REGIONS: Array = BeyondWorldGen.BIOME_NAMES
## From this chance a kill on (after EconomyBalance), and the word for it.
const OFTEN := [[0.95, "always"], [0.2, "often"], [0.08, "sometimes"], [0.0, "rarely"]]

var _list: VBoxContainer
var _detail: VBoxContainer
var _count: Label
var _view: SubViewport
var _pic: TextureRect
var _rig: Node3D
var _cam: Camera3D
var _shown_id := ""
var _selected := ""


func _ready() -> void:
	var row := UiTheme.hbox(24)
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(row)
	var left := UiTheme.vbox(8)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(left)
	_count = UiTheme.label("", "Subheading")
	left.add_child(_count)
	left.add_child(UiTheme.divider(false))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(scroll)
	_list = UiTheme.vbox(10)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)
	var card := UiTheme.panel("Card")
	card.custom_minimum_size.x = 400
	row.add_child(card)
	var fold := ScrollContainer.new()
	fold.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	fold.follow_focus = true
	card.add_child(fold)
	_detail = UiTheme.vbox(8)
	_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var clear := MarginContainer.new()      # off the scroll bar
	clear.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clear.add_theme_constant_override("margin_right", 14)
	clear.add_child(_detail)
	fold.add_child(clear)
	_build_view()


func hints() -> Array:
	return [["Click", "Read about a creature"]]


func _build_view() -> void:
	_view = SubViewport.new()
	_view.own_world_3d = true
	_view.transparent_bg = true
	_view.size = Vector2i(720, 520)
	_view.msaa_3d = Viewport.MSAA_4X
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_view)
	_cam = Camera3D.new()
	_cam.fov = 28.0
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.66, 0.8)
	env.ambient_light_energy = 0.7
	_cam.environment = env
	_view.add_child(_cam)
	for l: Array in [[Vector3(-0.7, PI + 0.8, 0), 1.6, Color(1.0, 0.93, 0.8)], [Vector3(-0.3, 0.5, 0), 0.9, Color(0.6, 0.72, 1.0)]]:
		var d := DirectionalLight3D.new()
		d.rotation = l[0]
		d.light_energy = l[1]
		d.light_color = l[2]
		_view.add_child(d)


func _process(_delta: float) -> void:
	if _view:
		_view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE if is_visible_in_tree() else SubViewport.UPDATE_DISABLED
	if _rig and is_visible_in_tree():
		_rig.rotation.y = PI + 0.5 + sin(Time.get_ticks_msec() * 0.0005) * 0.6


func refresh() -> void:
	if _list == null:
		return
	for c in _list.get_children():
		c.queue_free()
	var total := 0
	var known := 0
	var groups: Array = []
	for r in REGIONS:
		groups.append([r, []])
	groups.append(["Castles and ruins", []])
	for id: StringName in MobCatalog.ids():
		var d: Dictionary = MobCatalog.MOBS[id]
		total += 1
		if Log.met(String(id)):
			known += 1
			if _selected == "":
				_selected = String(id)
		var bs: Array = d.get("biomes", [])
		var g: int = REGIONS.size() if d.get("garrison", false) or bs.is_empty() else clampi(int(bs[0]), 0, REGIONS.size() - 1)
		(groups[g][1] as Array).append(String(id))
	_count.text = "CREATURES MET   %d OF %d" % [known, total]
	for g: Array in groups:
		if (g[1] as Array).is_empty():
			continue
		_list.add_child(section(g[0]))
		# A grid whose cells share the full width (a flow left a ragged gap
		# down the right side).
		var flow := GridContainer.new()
		flow.columns = 4
		flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		flow.add_theme_constant_override("h_separation", 8)
		flow.add_theme_constant_override("v_separation", 6)
		_list.add_child(flow)
		for id: String in g[1]:
			flow.add_child(_entry(id))
	_show_detail()


func _entry(id: String) -> Button:
	var d: Dictionary = MobCatalog.MOBS[StringName(id)]
	var met := Log.met(id)
	var b := UiTheme.button(String(d.name) if met else "? ? ?")
	b.focus_mode = Control.FOCUS_ALL if met else Control.FOCUS_NONE   # pad walks the ones you know
	b.custom_minimum_size = Vector2(140, 38)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.clip_text = true
	b.tooltip_text = String(d.name) if met else ""
	if not met:
		b.modulate.a = 0.45
		b.mouse_default_cursor_shape = Control.CURSOR_ARROW
	elif d.get("boss", false):
		b.add_theme_color_override("font_color", UiTheme.color("gold"))
	b.pressed.connect(func() -> void:
		_selected = id
		_show_detail())
	if met:
		b.focus_entered.connect(func() -> void:
			if _selected != id:
				_selected = id
				_show_detail())
	return b


func _show_detail() -> void:
	if _pic and _pic.get_parent():
		_pic.get_parent().remove_child(_pic)
	for c in _detail.get_children():
		c.queue_free()
	if _selected == "":
		var h := UiTheme.label("The Bestiary", "Heading")
		_detail.add_child(h)
		_detail.add_child(UiTheme.divider(false))
		_detail.add_child(UiTheme.label("Every creature you meet beyond the Wall is written down here: what it is, where it roams, how it fights and what it drops.", "Italic", true))
		_detail.add_child(UiTheme.label("Nothing here yet. Cross the Wall, and write down what you find.", "Muted", true))
		return
	var d: Dictionary = MobCatalog.get_def(StringName(_selected))
	var met := Log.met(_selected)
	_portrait(d, met)
	_detail.add_child(UiTheme.label(String(d.name) if met else "Not met yet", "Heading"))
	var place: Array = []
	for b in d.get("biomes", []):
		place.append(REGIONS[clampi(int(b), 0, REGIONS.size() - 1)])
	if place.is_empty():
		place = Habitats.places(StringName(_selected)).slice(0, 3).map(func(p: Array) -> String: return p[0])
	if place.is_empty() and (d.get("garrison", false) or d.get("boss", false)):
		place = ["Windhallow"] if Habitats.dens(StringName(_selected)).any(func(s: Dictionary) -> bool: return s.name == "Windhallow") else ["Castles and ruins"]
	if not place.is_empty():
		_detail.add_child(UiTheme.label(("A lord of " if d.get("boss", false) else "Lives in ") + ", ".join(place), "Muted", true))
	if not met:
		return
	var id := StringName(_selected)
	if Habitats.has_place(id):
		var show := UiTheme.button("Show on map")
		show.pressed.connect(_show_on_map)
		_detail.add_child(show)
	else:
		_detail.add_child(UiTheme.label(Habitats.note(id), "Italic", true))
	var n := Log.killed(_selected)
	_drops(d, n)
	_detail.add_child(UiTheme.divider(false))
	var temper: Dictionary = {"passive": "Leaves you alone until you strike it.", "territorial": "Attacks if you come too close.", "aggressive": "Hunts you on sight."}
	_detail.add_child(UiTheme.label(temper.get(String(d.get("temperament", "aggressive")), temper.aggressive), "", true))
	_detail.add_child(UiTheme.label("You have felled %d." % n if n > 0 else "You have never felled one.", "", true))
	var weak: Array = []
	var res: Array = []
	var e: Dictionary = CombatDepth.bestiary().get(_selected, {})
	for t: String in e:
		if e[t] == "weak":
			weak.append(CombatDepth.TYPE_NAMES.get(t, t))
		elif e[t] == "resist":
			res.append(CombatDepth.TYPE_NAMES.get(t, t))
	_detail.add_child(UiTheme.label("Weak to  " + (", ".join(weak) if not weak.is_empty() else "you have not found out"), "", true))
	_detail.add_child(UiTheme.label("Resists  " + (", ".join(res) if not res.is_empty() else "you have not found out"), "", true))


## What it leaves behind, once you have felled one.
func _drops(d: Dictionary, felled: int) -> void:
	_detail.add_child(UiTheme.spacer(4))
	_detail.add_child(section("Drops"))
	if felled < 1:
		_detail.add_child(UiTheme.label("Fell one to learn what it drops.", "Muted", true))
		return
	for l: Array in drops_of(d):
		var it := PlayerData.item(StringName(l[0]))
		var row := UiTheme.hbox(10)
		var glyph := ItemGlyph.new()
		glyph.item = it
		glyph.custom_minimum_size = Vector2(34, 34)
		row.add_child(glyph)
		var name := UiTheme.label(String(it.get("name", l[0])), "", true)
		name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		name.add_theme_color_override("font_color", UiTheme.rarity_color(String(it.get("rarity", "common"))).lerp(UiTheme.C.ivory, 0.25))
		row.add_child(name)
		var word := UiTheme.label(OFTEN.filter(func(o: Array) -> bool: return l[1] >= o[0])[0][1], "Muted")
		word.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(word)
		_detail.add_child(row)
	var more := "Now and then also a weapon, armour or something from its region."
	if d.id == &"filch":
		more = "Everything in its sack: whatever a chest nearby might hold."
	elif d.id == &"mimic":
		more = "Whatever the chest it pretended to be was holding."
	elif d.get("boss", false):
		more = "Also gems and elixirs%s, and often a weapon or armour." % (", gold and treasure" if EconomyBalance.has_purse(d.id) else "")
	elif EconomyBalance.has_purse(d.id):
		more = "Carries gold. " + more
	_detail.add_child(UiTheme.label(more, "Italic", true))


## [[item id, chance a kill]], likeliest first: its own parts, and the ore some of them are made of.
static func drops_of(d: Dictionary) -> Array:
	var out: Array = []
	if d.get("boss", false):
		for l: Array in d.get("loot", []):
			out.append([String(l[0]), EconomyBalance.RELIC_REPEAT if String(l[0]).begins_with("relic_") else float(l[1])])
	else:
		out = EconomyBalance.part_chances(d.get("loot", []))
	for l: Array in LootTables.MOB_ORE.get(String(d.id), []):
		var same := out.filter(func(o: Array) -> bool: return o[0] == l[0])
		if same.is_empty():
			out.append([String(l[0]), float(l[1])])
		else:
			same[0][1] = 1.0 - (1.0 - float(same[0][1])) * (1.0 - float(l[1]))
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1])
	return out


func _show_on_map() -> void:
	if menu == null:
		return
	var id := _selected
	menu.show_tab("map")
	menu._get_tab("map").show_habitat(id)


func _portrait(d: Dictionary, met: bool) -> void:
	if _pic == null:
		_pic = TextureRect.new()
		_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_pic.custom_minimum_size = Vector2(360, 170)
		_pic.texture = _view.get_texture()
	_detail.add_child(_pic)
	_pic.modulate = Color.WHITE if met else Color(0.0, 0.0, 0.0, 0.85)
	if _shown_id == _selected:
		return
	_shown_id = _selected
	if _rig:
		_rig.queue_free()
	var r := MobRig.new()
	_rig = r
	_view.add_child(r)
	r.setup(d)
	MobDetail.dress(r)
	var c := r.collision_size()
	var long := 1.5 if String(d.plan) in ["quadruped", "serpent"] else 1.0
	var span := maxf(c.y * 1.15, c.x * 2.6 * long)
	var mid := c.y * 0.5
	_cam.position = Vector3(0, mid + span * 0.25, span * 0.62 / tan(deg_to_rad(14.0)))
	_cam.look_at_from_position(_cam.position, Vector3(0, mid, 0))


func _exit_tree() -> void:
	if _pic and is_instance_valid(_pic) and _pic.get_parent() == null:
		_pic.queue_free()
