extends MenuTab
## Friends: your companions (who is in the Outpost, who is beyond the Wall),
## crossers nearby, friend requests, and Grudges: those who killed and
## looted you. By Outpost law you may challenge them to a duel; win and the
## loot comes back, lose and they keep it.

const VIEWS := [["friends", "Companions"], ["nearby", "Nearby"], ["requests", "Requests"], ["grudges", "Grudges"]]
const STATUS := {
	"outpost": ["In the Outpost", Color(0.56, 0.86, 0.50)],
	"beyond": ["Beyond the Wall", Color(0.92, 0.55, 0.30)],
	"offline": ["Resting", Color(0.48, 0.45, 0.44)],
}

const Romance := preload("res://scripts/romance/romance.gd")
const HEART := preload("res://art/ui/heart.svg")

var _view := "friends"
var _view_buttons: Dictionary = {}
var _list: VBoxContainer
var _detail: VBoxContainer
var _search: LineEdit
var _selected := ""
var _notice := ""
var _picked_view := false
var _net: Node
var _net_word: Label
var _net_button: Button
var _net_deals: HFlowContainer     # trade, duel, and for Lily what a friend pays


func _ready() -> void:
	var row := UiTheme.hbox(24)
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(row)

	var left := UiTheme.vbox(10)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(left)
	var top := UiTheme.hbox(4)
	var group := ButtonGroup.new()
	for v in VIEWS:
		var b := UiTheme.button(v[1].to_upper(), "TabButton")
		b.toggle_mode = true
		b.button_group = group
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(func(): _view = v[0]; _picked_view = true; _selected = ""; _notice = ""; refresh())
		top.add_child(b)
		_view_buttons[v[0]] = b
	top.add_child(UiTheme.spacer())
	_search = LineEdit.new()
	_search.placeholder_text = "Find a crosser..."
	_search.custom_minimum_size.x = 200
	_search.text_changed.connect(func(_t): refresh())
	top.add_child(_search)
	left.add_child(top)
	left.add_child(UiTheme.divider(false))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(scroll)
	_list = UiTheme.vbox(4)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)

	var card := UiTheme.panel("Card")
	card.custom_minimum_size.x = 320
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var right := UiTheme.vbox(10)
	row.add_child(right)
	right.add_child(card)
	_build_together(right)
	_detail = UiTheme.vbox(8)
	card.add_child(_detail)


## Your world, open to somebody on the same Wi-Fi or not; or whose world you are in (scripts/net/together.gd).
func _build_together(to: Control) -> void:
	_net = get_node_or_null("/root/Together")
	if _net == null:
		return
	to.add_child(section("Play together"))
	_net_word = UiTheme.label("", "Italic", true)
	_net_word.custom_minimum_size.x = 320
	to.add_child(_net_word)
	_net_button = UiTheme.button("", "GhostButton")
	to.add_child(_net_button)
	_net_button.pressed.connect(func() -> void:
		if _net.role == 0:
			_net.open_world()
		else:
			_net.close("You are alone in your world again."))
	_net_deals = HFlowContainer.new()
	_net_deals.add_theme_constant_override("h_separation", 8)
	to.add_child(_net_deals)
	_net.changed.connect(_show_together)
	_show_together()


func _show_together() -> void:
	_net_word.text = _net.news if _net.news != "" else "Only you are in this world."
	if _net.joined and _net.quests.words() != "":
		_net_word.text += "\n" + _net.quests.words()
	_net_button.text = ["OPEN MY WORLD TO THE WI-FI", "CLOSE MY WORLD", "LEAVE THEIR WORLD"][_net.role]
	for c in _net_deals.get_children():
		c.queue_free()
	if not _net.joined or _net.friend.is_empty():
		return
	_deal("TRADE", func() -> void:
		var no: String = _net.trade.why_not()
		if no == "":
			menu.close()      # the page it opens stands over the world, not over this one
			no = _net.trade.ask()
		_say_deal(no))
	_deal("DUEL", func() -> void:
		var no: String = "Get closer to %s first." % _net.friend_name() if not is_instance_valid(_net.body) else Combat.challenge(_player(), _net.body)
		if no == "":
			menu.close()
		_say_deal(no if no != "" else "You challenge %s to a duel." % _net.friend_name()))
	if _net.shelf.i_am_lily():
		_deal("MY SHELF: " + String(_net.shelf.ASKS[_net.shelf.asks()][0]).to_upper(), func() -> void:
			_net.shelf.ask_next()
			_show_together())


func _deal(text: String, does: Callable) -> void:
	var b := UiTheme.button(text, "GhostButton")
	b.pressed.connect(does)
	_net_deals.add_child(b)


func _say_deal(words: String) -> void:
	if words != "":
		_net_word.text = words
		Notices.tell(words)


func hints() -> Array:
	return [["Click", "Select"]]


func on_shown() -> void:
	# Nobody to call a companion yet: start on who is around instead.
	if not _picked_view and _view == "friends" and PlayerData.friends.is_empty() and _hearts().is_empty():
		_view = "nearby"
	refresh()


func refresh() -> void:
	if _list == null:
		return
	for v in _view_buttons:
		var n := _count(v)
		_view_buttons[v].text = VIEWS.filter(func(x): return x[0] == v)[0][1].to_upper() + ("  %d" % n if n > 0 else "")
		_view_buttons[v].button_pressed = v == _view
	for c in _list.get_children():
		c.queue_free()
	var q := _search.text.strip_edges().to_lower()
	var rows := _people()
	rows = rows.filter(func(p): return q == "" or q in String(p.name).to_lower())
	if _selected == "" and not rows.is_empty():
		_selected = rows[0].name
	if rows.is_empty():
		_list.add_child(UiTheme.spacer(30))
		var msg: String = {"friends": "No companions yet. Share a fire at The Ledge.", "nearby": "Nobody close by.",
				"requests": "No one is asking.", "grudges": "No one has wronged you. Yet."}[_view]
		var l := UiTheme.label(msg, "Italic")
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_list.add_child(l)
	var group := ButtonGroup.new()
	for p in rows:
		_list.add_child(_row(p, group))
	_show_detail(_find(rows, _selected))


func _count(view: String) -> int:
	match view:
		"friends": return PlayerData.friends.filter(func(f): return f.status != "offline").size()
		"requests": return PlayerData.requests.size()
		"grudges": return PlayerData.grudges.filter(func(g): return g.state == "open").size()
	return 0


func _people() -> Array:
	match _view:
		"friends":
			var order := {"outpost": 0, "beyond": 1, "offline": 2}
			var fs: Array = PlayerData.friends.map(_live)
			fs.sort_custom(func(a, b): return order.get(a.status, 3) < order.get(b.status, 3) if a.status != b.status else a.name < b.name)
			return _hearts() + fs
		"nearby":
			return _nearby()
		"requests":
			return PlayerData.requests.map(func(n): return {"name": n, "class_id": ClassCatalog.IDS[absi(String(n).hash()) % 5],
					"level": 1 + absi(String(n).hash()) % 9, "status": "outpost", "where": "", "request": true})
		"grudges":
			return PlayerData.grudges.map(func(g): return {"name": g.killer, "class_id": g.get("class_id", "dragon"),
					"level": 0, "status": "beyond", "where": g.where, "grudge": g})
	return []


## The four in Lily's life she has met so far, dearest first (scripts/romance/).
func _hearts() -> Array:
	var out: Array = []
	if not ClassCatalog.starts_in_town(PlayerChoice.class_id):
		return out
	for key: String in Romance.Suitors.KEYS:
		if Romance.met(key):
			var p := _live({"name": Romance.Suitors.ROSTER[key].name, "class_id": Romance.Suitors.ROSTER[key].cls, "level": 0})
			p["suitor"] = key
			out.append(p)
	out.sort_custom(func(a, b): return Romance.person(a.suitor).fond > Romance.person(b.suitor).fond)
	return out


## A friend as they are right now: in this scene and how far, or away.
func _live(f: Dictionary) -> Dictionary:
	var out := f.duplicate()
	var node := _node_named(f.name)
	var me := _player()
	if node:
		out.status = "beyond" if _in_beyond() else "outpost"
		out.where = "%d m away" % roundi(me.global_position.distance_to(node.global_position)) if me else ""
	else:
		out.status = "offline"
		out.where = ""
	return out


func _node_named(n: String) -> Node3D:
	for npc in get_tree().get_nodes_in_group("npcs"):
		if npc is Node3D and is_instance_valid(npc):
			var nm: String = npc.get("display_name") if npc.get("display_name") else String(npc.name)
			if nm == n and not Combat.is_dead(npc):
				return npc
	return null


func _in_beyond() -> bool:
	var sc := get_tree().current_scene
	return sc != null and sc.scene_file_path == BeyondTravel.BEYOND_SCENE


## Offers `who` a duel through the combat rules. Returns what to tell the player.
func _challenge(who: String, reclaim: bool) -> String:
	var node := _node_named(who)
	var me := _player()
	if node == null or me == null:
		return "%s isn't here right now. Watch for them in the outpost." % who
	var err := Combat.challenge(me, node, reclaim)
	if err != "":
		return err
	return "Challenge sent. %s has a few seconds to answer. Meet in the Duel Ring." % who


## Real NPC stand-ins in the scene, closest first.
func _nearby() -> Array:
	var out: Array = []
	var me := _player()
	for npc in get_tree().get_nodes_in_group("npcs"):
		if not npc is Node3D or npc == me:
			continue
		var d: float = me.global_position.distance_to(npc.global_position) if me else 0.0
		var nm: String = npc.get("display_name") if npc.get("display_name") else npc.name
		out.append({"name": nm, "class_id": npc.get("class_id") if npc.get("class_id") in ClassCatalog.NPC_IDS else "shadow",
				"level": 1 + absi(nm.hash()) % 12, "status": "outpost", "where": "%d m away" % roundi(d), "distance": d})
	out.sort_custom(func(a, b): return a.distance < b.distance)
	return out.slice(0, 24)


func _player() -> Node3D:
	var s := get_tree().current_scene
	var ctl := s.find_child("PlayerController", true, false) if s else null
	return ctl.get_parent() as Node3D if ctl else null


func _find(rows: Array, n: String) -> Dictionary:
	for r in rows:
		if r.name == n:
			return r
	return {}


func _row(p: Dictionary, group: ButtonGroup) -> Control:
	var b := Button.new()
	b.theme_type_variation = "ListButton"
	b.toggle_mode = true
	b.button_group = group
	b.button_pressed = p.name == _selected
	b.custom_minimum_size.y = 52
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.pressed.connect(func(): _selected = p.name; _notice = ""; _show_detail(p))
	var h := UiTheme.hbox(14)
	h.set_anchors_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 10
	h.offset_right = -12
	var crest := Crest.new()
	crest.class_id = p.class_id
	crest.dim = p.status == "offline"
	crest.custom_minimum_size = Vector2(34, 34)
	crest.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(crest)
	var txt := UiTheme.vbox(0)
	txt.alignment = BoxContainer.ALIGNMENT_CENTER
	txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var nm := UiTheme.label(p.name, "")
	UiTheme.letters(nm, 18)
	nm.add_theme_color_override("font_color", UiTheme.C.ivory if p.status != "offline" else UiTheme.C.faint)
	txt.add_child(nm)
	var info := ClassCatalog.get_info(p.class_id)
	var line := ""
	if p.has("grudge"):
		line = "Robbed you in the night" if p.grudge.get("how", "") == "theft" else "Slew you at %s" % p.where
		if p.grudge.get("when", "") != "":
			line += "  ·  " + p.grudge.when
	else:
		var st: Array = STATUS.get(p.status, STATUS.offline)
		line = Romance.standing(p.suitor) if p.has("suitor") else "%s %d" % [info.get("name", ""), p.level]
		if p.get("where", "") != "":
			line += "   ·   " + p.where
		elif p.get("last_seen", "") != "":
			line += "   ·   last seen " + p.last_seen
	var sub := UiTheme.label(line, "Muted")
	UiTheme.letters(sub, 14)
	txt.add_child(sub)
	h.add_child(txt)
	if p.has("grudge"):
		var state: String = p.grudge.state
		var tag := UiTheme.label({"open": "UNANSWERED", "challenged": "CHALLENGED", "won": "AVENGED", "lost": "SETTLED"}.get(state, ""), "Subheading")
		tag.add_theme_color_override("font_color", UiTheme.C.crimson_bright if state == "open" else UiTheme.C.dim)
		tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(tag)
	elif not p.has("request"):
		var dot := StatusDot.new()
		dot.col = STATUS.get(p.status, STATUS.offline)[1]
		dot.custom_minimum_size = Vector2(10, 10)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		dot.tooltip_text = STATUS.get(p.status, STATUS.offline)[0]
		h.add_child(dot)
	for c in h.find_children("*", "Control", true, false):
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h)
	return b


func _show_detail(p: Dictionary) -> void:
	for c in _detail.get_children():
		c.queue_free()
	if p.is_empty():
		return
	var info := ClassCatalog.get_info(p.class_id)
	var head := UiTheme.hbox(14)
	var crest := Crest.new()
	crest.class_id = p.class_id
	crest.custom_minimum_size = Vector2(58, 58)
	head.add_child(crest)
	var names := UiTheme.vbox(0)
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	names.add_child(UiTheme.label(p.name, "HeadingLarge"))
	var cls := UiTheme.label("%s%s" % [info.get("name", ""), ("  ·  Level %d" % p.level) if p.level > 0 else ""], "Caption")
	cls.add_theme_color_override("font_color", info.get("accent", UiTheme.C.dim).lerp(UiTheme.C.ivory, 0.4))
	for key: String in Romance.Suitors.KEYS:
		if Romance.Suitors.ROSTER[key].name == p.name:
			var role: String = Romance.Suitors.ROSTER[key].role
			cls.text = role.left(1).to_upper() + role.substr(1)
			cls.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			cls.custom_minimum_size.x = 230.0
	names.add_child(cls)
	head.add_child(names)
	_detail.add_child(head)
	_detail.add_child(UiTheme.divider(false))
	if _notice != "":
		var nl := UiTheme.label(_notice, "Caption", true)
		nl.add_theme_color_override("font_color", UiTheme.C.gold_bright)
		_detail.add_child(nl)

	if p.has("grudge"):
		_grudge_detail(p.grudge)
		return

	var st: Array = STATUS.get(p.status, STATUS.offline)
	var where := UiTheme.hbox(8)
	var dot := StatusDot.new()
	dot.col = st[1]
	dot.custom_minimum_size = Vector2(10, 10)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	where.add_child(dot)
	where.add_child(UiTheme.label(st[0] + (("  ·  " + p.where) if p.get("where", "") != "" else ""), ""))
	_detail.add_child(where)
	if p.has("duels"):
		var d: Vector2i = p.duels
		_detail.add_child(UiTheme.label("Duels with you: %d won, %d lost" % [d.x, d.y], "Caption"))
	for key: String in Romance.Suitors.KEYS:
		if Romance.Suitors.ROSTER[key].name == p.name:
			_heart_detail(key)
			return
	_detail.add_child(UiTheme.label(info.get("tagline", ""), "Italic", true))
	_bond_detail(p)
	_detail.add_child(UiTheme.spacer(6))

	var actions := UiTheme.vbox(6)
	if p.has("request"):
		var acc := UiTheme.button("ACCEPT", "PrimaryButton")
		acc.pressed.connect(func():
			PlayerData.requests.erase(p.name)
			PlayerData.add_friend({"name": p.name, "class_id": p.class_id, "level": p.level, "status": "outpost", "where": "Market Row"}))
		actions.add_child(acc)
		var dec := UiTheme.button("DECLINE", "GhostButton")
		dec.pressed.connect(func():
			PlayerData.requests.erase(p.name)
			_selected = ""
			PlayerData.notifier.changed.emit("friends"))
		actions.add_child(dec)
	else:
		var online: bool = p.status != "offline"
		var whisper := UiTheme.button("WHISPER", "GhostButton")
		whisper.disabled = not online
		whisper.tooltip_text = "Chat arrives with online play."
		actions.add_child(whisper)
		var party := UiTheme.button("INVITE TO CROSS TOGETHER", "GhostButton")
		party.disabled = not online
		party.tooltip_text = "Parties arrive with online play."
		var people := get_node_or_null("/root/People")
		var rkey: String = PeopleRoster.key_for_name(p.name) if people else ""
		if rkey != "" and PeopleRoster.is_regular(rkey):
			# The outpost's regulars (scripts/people/) can cross with you now.
			var joined: bool = people.in_party(rkey)
			party.text = "LEAVE THE NEXT CROSSING OUT" if joined else "INVITE TO CROSS TOGETHER"
			party.disabled = false
			party.tooltip_text = "They'll wait at the Wall gate and cross with you."
			party.pressed.connect(func():
				if people.in_party(rkey):
					people.leave_party(rkey)
					_notice = "%s will stay behind." % PeopleRoster.short(rkey)
				else:
					var no: String = people.ask_to_join(rkey)
					_notice = ("%s will cross with you." % PeopleRoster.short(rkey)) if no == "" else ("%s: \"%s\"" % [PeopleRoster.short(rkey), no])
				refresh())
		actions.add_child(party)
		var duel := UiTheme.button("CHALLENGE TO A DUEL", "PrimaryButton")
		duel.disabled = p.status != "outpost" or _node_named(p.name) == null
		duel.tooltip_text = "Duels are fought in the outpost. Both must agree; walk up close first."
		duel.pressed.connect(func():
			_notice = _challenge(p.name, false)
			refresh())
		actions.add_child(duel)
		if _view == "friends":
			var rm := UiTheme.button("PART WAYS", "GhostButton")
			rm.pressed.connect(func(): PlayerData.remove_friend(p.name); _selected = "")
			actions.add_child(rm)
		elif not PlayerData.friends.any(func(f): return f.name == p.name):
			var add := UiTheme.button("OFFER FRIENDSHIP", "GhostButton")
			add.pressed.connect(func(): PlayerData.add_friend({"name": p.name, "class_id": p.class_id, "level": p.level, "status": "outpost", "where": "Nearby"}))
			actions.add_child(add)
	_detail.add_child(actions)


func _grudge_detail(g: Dictionary) -> void:
	var told := UiTheme.label("%s robbed you while you slept and took:" % g.killer if g.get("how", "") == "theft" else "%s killed you at %s and took:" % [g.killer, g.where], "", true)
	_detail.add_child(told)
	var loot := UiTheme.vbox(4)
	for e: Dictionary in g.items:
		var it := PlayerData.item(e.id)
		var h := UiTheme.hbox(8)
		var gl := ItemGlyph.new()
		gl.item = it
		gl.custom_minimum_size = Vector2(26, 26)
		h.add_child(gl)
		var l := UiTheme.label(it.name + ("  ×%d" % e.count if e.count > 1 else ""), "StatValue")
		l.add_theme_color_override("font_color", UiTheme.rarity_color(it.rarity))
		h.add_child(l)
		loot.add_child(h)
	if int(g.get("gold", 0)) > 0:
		loot.add_child(UiTheme.gold_amount(int(g.gold), 16))
	_detail.add_child(loot)
	_detail.add_child(UiTheme.spacer(4))
	var law := UiTheme.label("Outpost law: challenge them in the Duel Ring. Win, and all of it returns to you. Lose, and it is theirs to keep.", "Italic", true)
	_detail.add_child(law)
	_detail.add_child(UiTheme.spacer(6))
	match g.state:
		"open":
			var b := UiTheme.button("DEMAND A DUEL", "PrimaryButton")
			b.pressed.connect(func():
				_notice = _challenge(g.killer, true)
				if _notice.begins_with("Challenge sent"):
					g.state = "challenged"
				PlayerData.notifier.changed.emit("friends"))
			_detail.add_child(b)
			var f := UiTheme.button("LET IT GO", "GhostButton")
			f.pressed.connect(func():
				Combat.settle_grudge(g, false))
			_detail.add_child(f)
		"challenged":
			_detail.add_child(UiTheme.label("Challenge sent. Meet them at the Duel Ring.", "Subheading"))
			var again := UiTheme.button("CHALLENGE AGAIN", "GhostButton")
			again.pressed.connect(func():
				_notice = _challenge(g.killer, true)
				refresh())
			_detail.add_child(again)
		"won":
			_detail.add_child(UiTheme.label("Avenged. Your things came home.", "Subheading"))
		"lost":
			_detail.add_child(UiTheme.label("Settled. It is theirs now.", "Muted"))


## A small round crest in the class colour, with the class's sign.
class Crest extends Control:
	var class_id := "shadow"
	var dim := false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var r := minf(size.x, size.y) * 0.5 - 1
		var c := size * 0.5
		var acc: Color = ClassCatalog.get_info(class_id).get("accent", Color.WHITE)
		if dim:
			acc = acc.lerp(Color(0.4, 0.4, 0.4), 0.7)
		draw_circle(c, r, Color(0.05, 0.04, 0.08))
		draw_circle(c, r, Color(acc, 0.14))
		draw_arc(c, r, 0, TAU, 40, Color(acc, 0.85), 1.4, true)
		draw_arc(c, r - 3, 0, TAU, 40, Color(UiTheme.C.gold, 0.35), 1.0, true)
		var s := r * 0.5
		var col := acc.lerp(UiTheme.C.ivory, 0.3)
		match class_id:
			"shadow":   # crescent
				draw_circle(c, s, col)
				draw_circle(c + Vector2(s * 0.45, -s * 0.25), s * 0.85, Color(0.07, 0.05, 0.1))
			"life":     # leaf
				var pts := PackedVector2Array()
				for i in 17:
					var t := float(i) / 16.0
					pts.append(c + Vector2(sin(t * PI) * s * 0.6 * (1 if i < 9 else 1), lerpf(-s, s, t)))
				for i in range(15, 0, -1):
					var t := float(i) / 16.0
					pts.append(c + Vector2(-sin(t * PI) * s * 0.6, lerpf(-s, s, t)))
				draw_colored_polygon(pts, col)
				draw_line(c + Vector2(0, -s), c + Vector2(0, s * 1.2), Color(0.05, 0.04, 0.08), 1.2, true)
			"metal":    # shield
				var pts := PackedVector2Array([c + Vector2(-s * 0.8, -s * 0.8), c + Vector2(s * 0.8, -s * 0.8),
						c + Vector2(s * 0.7, s * 0.2), c + Vector2(0, s), c + Vector2(-s * 0.7, s * 0.2)])
				draw_colored_polygon(pts, col)
			"water":    # drop
				var pts := PackedVector2Array([c + Vector2(0, -s)])
				var steps := 20
				for i in steps + 1:
					var a := -PI * 0.5 + 0.75 + (TAU - 1.5) * float(i) / steps
					pts.append(c + Vector2(0, s * 0.25) + Vector2(cos(a), sin(a)) * s * 0.62)
				draw_colored_polygon(pts, col)
			"dragon":   # flame
				var pts := PackedVector2Array([c + Vector2(0, -s), c + Vector2(s * 0.35, -s * 0.2), c + Vector2(s * 0.6, -s * 0.5),
						c + Vector2(s * 0.7, s * 0.4), c + Vector2(0, s), c + Vector2(-s * 0.7, s * 0.4), c + Vector2(-s * 0.4, -s * 0.3),
						c + Vector2(-s * 0.15, 0)])
				draw_colored_polygon(pts, col)


class StatusDot extends Control:
	var col := Color.WHITE

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_PASS

	func _draw() -> void:
		var c := size * 0.5
		draw_circle(c, 5, Color(col, 0.2))
		draw_circle(c, 3, col)


## One of the four Lily may grow close to: hearts, what they are to each
## other, what they last had to say, and where to look for them.
func _heart_detail(key: String) -> void:
	var row := UiTheme.hbox(4)
	for i in Romance.HEARTS:
		var h := TextureRect.new()
		h.texture = HEART
		h.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		h.modulate = Color.WHITE if i < Romance.hearts(key) else Color(0.35, 0.33, 0.38, 0.55)
		row.add_child(h)
	_detail.add_child(row)
	var st := UiTheme.label(Romance.standing(key), "")
	st.add_theme_color_override("font_color", UiTheme.C.gold_bright if Romance.partner() == key else UiTheme.C.ivory)
	_detail.add_child(st)
	if Romance.met(key):
		_detail.add_child(UiTheme.label("\"%s\"" % Romance.opinion(key), "Italic", true))
		_detail.add_child(UiTheme.spacer(4))
		_detail.add_child(UiTheme.label(Romance.whereabouts(key), "Caption", true))


## How one of the outpost's regulars feels about you (scripts/people/).
func _bond_detail(p: Dictionary) -> void:
	var people := get_node_or_null("/root/People")
	if people == null:
		return
	var key := PeopleRoster.key_for_name(str(p.get("name", "")))
	if key == "":
		return
	var v: int = people.affinity(key)
	var line := UiTheme.label("%s  ·  %s%d" % [people.tier_name(key), "+" if v > 0 else "", v], "")
	var col := UiTheme.C.gold_bright if v >= 25 else (Color(0.95, 0.45, 0.4) if v <= -30 else UiTheme.C.ivory)
	line.add_theme_color_override("font_color", col)
	_detail.add_child(line)
	var info := PeopleRoster.info(key)
	if info.has("role"):
		_detail.add_child(UiTheme.label("They are " + str(info.role) + ".", "Caption", true))
	var mind: String = PeopleMind.memory_line(people, key)
	if mind != "":
		_detail.add_child(UiTheme.label("\"%s\"" % mind, "Italic", true))
	if people.in_party(key):
		_detail.add_child(UiTheme.label("Crossing the Wall with you. Waiting at the Wall gate.", "Caption", true))
