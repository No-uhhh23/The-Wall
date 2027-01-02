class_name EssentialsHud
extends CanvasLayer
## The small HUD pieces every game in the genre has and The Wall lacked:
##   * a compass strip at the top with a few signs, told apart by shape
##     (MarkSigns): the tracked quest's star, the gate home, a town, a castle.
##     CompassChoice keeps them to none or one most of the time,
##   * the round minimap in the top right corner (Minimap),
##   * a "Saving" sign when the game autosaves,
##   * first-time tips (one card at a time, each shown once per save),
##   * a "what you lost" line after you die beyond the Wall.
## Essentials adds one to the outpost (main.tscn) and the land beyond.

const STRIP_W := 560.0
const STRIP_H := 40.0
const TOWN_NEAR := 300.0      # m: a town beyond is on the compass only from this near (the map has them all)
const FIELD := 200.0          # degrees visible across the strip
const MarkSigns := preload("res://scripts/ui/mark_signs.gd")      # what each mark looks like
const CompassChoice := preload("res://scripts/essentials/compass_choice.gd")      # which few of them the compass shows

var player: Node3D
var controller: Node
## Set by PlayerAssist (T / D-pad down).
var pin = null               # Vector3 or null

var _strip: Control
var _plate: Node2D          # of the strip: what stands still
var _band: Node2D           # letters and ticks all the way round
var _band_mat: ShaderMaterial
var _signs: Node2D          # marks and their names
var minimap: Minimap
const SAME_SPOT := 30.0
var _markers: Array = []      # [{kind, pos: Vector3, label}]: all there are, for the minimap
var shown: Array = []         # the few of them on the compass
var _scan_t := 0.0
var _save_sign: Control
var _save_label: Label
var _save_tw: Tween
var _tip: PanelContainer
var _tip_title: Label
var _tip_body: Label
var _tip_tw: Tween
var _tip_queue: Array = []
var _tip_busy := false
var _tip_now: Array = []       # the card that is up
var _beyond_label: Control


func _init() -> void:
	layer = 8
	add_to_group(DialogueBox.HUD_GROUP)
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	visibility_changed.connect(func() -> void:      # a tip hidden by a talk or a title is read afterwards
		if _tip_tw and _tip_tw.is_valid():
			if visible:
				_tip_tw.play()
			else:
				_tip_tw.pause())
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UiTheme.get_theme()
	add_child(root)

	_strip = Control.new()
	_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_strip.anchor_left = 0.5
	_strip.anchor_right = 0.5
	_strip.offset_left = -STRIP_W * 0.5
	_strip.offset_right = STRIP_W * 0.5
	_strip.offset_top = 14
	_strip.offset_bottom = 14 + STRIP_H + 22
	root.add_child(_strip)
	# Three layers, so that turning your head only slides the letters and draws the few signs again.
	_plate = _layer(_draw_plate)
	_band = _layer(_draw_band)
	_band_mat = ShaderMaterial.new()
	_band_mat.shader = preload("res://scripts/essentials/compass_band.gdshader")
	_band_mat.set_shader_parameter("middle", STRIP_W * 0.5)
	_band.material = _band_mat
	_signs = _layer(_draw_signs)

	minimap = Minimap.new()
	minimap.name = "Minimap"
	minimap.hud = self
	minimap.visible = false
	root.add_child(minimap)

	_save_sign = UiTheme.hbox(8)
	_save_sign.anchor_left = 1.0
	_save_sign.anchor_right = 1.0
	_save_sign.anchor_top = 1.0
	_save_sign.anchor_bottom = 1.0
	_save_sign.offset_left = -190
	_save_sign.offset_right = -24
	_save_sign.offset_top = -52
	_save_sign.offset_bottom = -24
	_save_sign.alignment = BoxContainer.ALIGNMENT_END
	_save_sign.modulate.a = 0.0
	var spin := _Spinner.new()
	spin.custom_minimum_size = Vector2(18, 18)
	spin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_save_sign.add_child(spin)
	_save_label = UiTheme.label("Saving", "Caption")
	_save_label.add_theme_color_override("font_color", UiTheme.C.gold)
	_save_sign.add_child(_save_label)
	root.add_child(_save_sign)

	_tip = UiTheme.panel("TooltipCard")
	_tip.add_to_group("tip_card")
	_tip.anchor_top = 0.5
	_tip.anchor_bottom = 0.5
	_tip.offset_left = 28
	_tip.offset_right = 28 + 380
	_tip.offset_top = 0
	_tip.offset_bottom = 0         # and up from there: under it is where Notices speaks
	_tip.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_tip.custom_minimum_size.x = 380
	_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip.modulate.a = 0.0
	var tv := UiTheme.vbox(4)
	tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip_title = UiTheme.label("", "Subheading")
	_tip_title.add_theme_color_override("font_color", UiTheme.C.gold)
	tv.add_child(_tip_title)
	_tip_body = UiTheme.label("", "", true)
	_tip_body.custom_minimum_size.x = 350
	tv.add_child(_tip_body)
	_tip.add_child(tv)
	root.add_child(_tip)

	EssentialsSettings.changed().connect(func(k: String, _v: Variant) -> void:
		if k == "compass":
			_signs.queue_redraw()
		elif k == "text_contrast":
			_plate.queue_redraw()
		elif k == "quests_hidden":
			_scan_t = 0.05)      # their marks go (or come back) at once


var _strip_seen := []


func _process(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		_strip.visible = false
		minimap.visible = false
		return
	var play := _gameplay_view()
	_strip.modulate.a = RoadQuiet.much("compass", "compass")
	minimap.modulate.a = RoadQuiet.much("map", "minimap")
	var show: bool = EssentialsSettings.get_value("compass") and play and _strip.modulate.a > 0.0
	_strip.visible = show
	minimap.visible = EssentialsSettings.get_value("minimap") and play and minimap.modulate.a > 0.0
	if _beyond_label == null:
		var scene := get_tree().current_scene
		_beyond_label = scene.get_node_or_null("HUD/CompassLabel") as Control if scene else null
	if _beyond_label:
		_beyond_label.visible = not EssentialsSettings.get_value("compass")
	if not show and not minimap.visible:
		return
	_scan_t -= delta
	if _scan_t <= 0.0:
		_scan_t = 0.5
		_scan()
		minimap.rescan()
	if minimap.visible:
		minimap.refresh(delta)
	if not show:
		return
	# Standing and looking the same way: nothing on it has moved. (Twice a second it is drawn anyway, for
	# what the scan found and the names that gave way to a foe's.)
	var now := [snappedf(heading(), 0.02), player.global_position.snapped(Vector3(0.1, 100.0, 0.1)), Notices.fight_wide, _scan_t == 0.5]
	if now != _strip_seen:
		_strip_seen = now
		_band.position.x = STRIP_W * 0.5 - heading() * STRIP_W / FIELD
		_band_mat.set_shader_parameter("at", _band.position.x)
		_signs.queue_redraw()


## True when nothing covers the world (no menu, shop, dialogue or death).
func _gameplay_view() -> bool:
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return false
	for n in get_tree().get_nodes_in_group("modal_ui"):
		if n.get("is_open"):
			return false
	var scene := get_tree().current_scene
	if scene and scene.get("ready_to_play") == false:
		return false
	if Combat.is_dead(player):
		return false
	return true


# --- Compass ------------------------------------------------------------------

func heading() -> float:
	var yaw: float = controller._yaw if controller and "_yaw" in controller else player.rotation.y
	return fposmod(-rad_to_deg(yaw), 360.0)   # 0 = north (-Z), 90 = east (+X)


static func bearing(from: Vector3, to: Vector3) -> float:
	var d := to - from
	return fposmod(rad_to_deg(atan2(d.x, -d.z)), 360.0)


var _door: Node3D
var _door_scene: Node
var _door_msec := -100000


## The Stash House door, searched for once per scene (a search of the whole scene took
## several ms every half second, beyond the Wall where there is no such door), then
## again only every 10 s while missing.
func _stash_door(scene: Node) -> Node3D:
	if scene == _door_scene and (is_instance_valid(_door) or Time.get_ticks_msec() - _door_msec < 10000):
		return _door if is_instance_valid(_door) and _door.is_inside_tree() else null
	_door_scene = scene
	_door_msec = Time.get_ticks_msec()
	_door = scene.find_child("StashHouse_Door", true, false) as Node3D
	return _door


func _scan() -> void:
	_markers.clear()
	var scene := get_tree().current_scene
	if scene == null:
		return
	var p := player.global_position
	var hosts := scene.get_node_or_null("OutpostHosts")
	if hosts:
		var wp: Variant = hosts.get("_waypoint_target")
		var wl = hosts.get("_waypoint")
		if wp != null and wl and is_instance_valid(wl) and wl.visible:
			var at: Variant = wp.global_position if wp is Node3D and is_instance_valid(wp) else wp
			if at is Vector3:
				_markers.append({"kind": "quest", "pos": at, "label": String(wl.get_meta("label", ""))})
	# Beyond the Wall the story keeps its own waypoint (StoryBeyond).
	var story := scene.get_node_or_null("StoryBeyond")
	if story:
		var sw = story.get("_waypoint")
		if sw is Node3D and is_instance_valid(sw) and sw.visible and sw.has_meta("target"):
			_markers.append({"kind": "quest", "pos": sw.get_meta("target"), "label": String(sw.get_meta("label", ""))})
	var stash_door := _stash_door(scene)
	if stash_door:
		_markers.append({"kind": "stash", "pos": stash_door.global_position, "label": "Stash"})
	# Anything else that wants a marker (your land: scripts/housing/).
	for n in get_tree().get_nodes_in_group("compass_markers"):
		if n is Node3D and n.is_inside_tree():
			var label := String(n.get_meta("compass_label", ""))
			if n.get_meta("compass_kind", "pin") == "town" and (n as Node3D).global_position.distance_to(p) > TOWN_NEAR:
				continue
			if n.get_meta("compass_kind", "pin") == "quest" and QuestCorner.hidden():
				continue
			# Two quests through the same gate, or to the same person: one mark will do.
			if n.get_meta("compass_kind", "pin") in ["pin", "side"] and label != "" and _markers.any(func(m: Dictionary) -> bool: return m.label == label):
				continue
			_markers.append({"kind": String(n.get_meta("compass_kind", "pin")),
				"pos": n.get_meta("compass_at", (n as Node3D).global_position), "label": label})
	var best_d := INF
	var best: Node3D = null
	for s in get_tree().get_nodes_in_group("shafts"):
		if s is ShaftEntrance and GateLocks.is_open(s.spawn):
			var d: float = (s as Node3D).global_position.distance_to(p)
			if d < best_d:
				best_d = d
				best = s
	# A quest that goes through the same shaft has marked it already.
	if best and best_d < 400.0 and not _markers.any(func(m: Dictionary) -> bool: return m.label == (best as ShaftEntrance).shaft_name):
		_markers.append({"kind": "shaft", "pos": best.global_position, "label": (best as ShaftEntrance).shaft_name})
	# Beyond the Wall: the nearest open gate home by its name, the beacon, packs and bosses.
	var gate := GateLocks.nearest_open(get_tree(), p)
	if gate:
		var arch := gate.get_node_or_null("WayBack") as Node3D      # far gates are built later
		_markers.append({"kind": "home", "pos": (arch if arch else gate).global_position, "label": GateLocks.title(StringName(gate.name))})
	var beacon = scene.get("_beacon")
	if beacon is Node3D and is_instance_valid(beacon) and not QuestCorner.hidden():
		_markers.append({"kind": "beacon", "pos": (beacon as Node3D).global_position, "label": "Beacon"})
	for l in get_tree().get_nodes_in_group("beyond_landmarks"):
		if l is Node3D and l.get_meta("landmark_kind", "") == "castle":
			_markers.append({"kind": "castle", "pos": (l as Node3D).global_position, "label": String(l.get_meta("landmark_name", "Castle"))})
	for b in get_tree().get_nodes_in_group("loot_bags"):
		if not b is Node3D or b is PlaceFind:      # small finds are for the eye, not the compass
			continue
		# Your own fallen pack shows at any distance; other loot only nearby.
		if b.is_in_group("fallen_packs"):
			_markers.append({"kind": "fallen", "pos": (b as Node3D).global_position, "label": "Your fallen pack"})
		elif (b as Node3D).global_position.distance_to(p) < 80.0:
			_markers.append({"kind": "pack", "pos": (b as Node3D).global_position, "label": "Loot"})
	for b in get_tree().get_nodes_in_group("bosses"):
		if b is Node3D and not Combat.is_dead(b) and (b as Node3D).global_position.distance_to(p) < 220.0:
			_markers.append({"kind": "boss", "pos": (b as Node3D).global_position, "label": String(b.get("display_name")) if b.get("display_name") else "Boss"})
	TreasureMaps.sweep()
	if minimap.beyond:
		MapSeen.look_round(get_tree(), p)
	if minimap.beyond:      # the X marks from map fragments
		for m: Dictionary in TreasureMaps.nearest(Vector2(p.x, p.z)):
			_markers.append({"kind": "treasure", "pos": Vector3(m.x, p.y, m.z), "label": TreasureMaps.label(m)})
	_one_star()
	# Where the story waits, the sign of the place itself would only say it twice.
	var goals := _markers.filter(func(m: Dictionary) -> bool: return m.kind == "quest")
	_markers = _markers.filter(func(m: Dictionary) -> bool:
		return not m.kind in ["beacon", "shaft", "stash", "home", "boss", "town", "castle"] or not goals.any(func(q: Dictionary) -> bool:
			return Vector2(q.pos.x - m.pos.x, q.pos.z - m.pos.z).length() < SAME_SPOT))
	if pin is Vector3:
		_markers.append({"kind": "pin", "pos": pin, "label": "Marked"})
	var hp := Combat.health_of(player)
	var on := get_node_or_null("/root/Journey")
	# (what you carry is only counted beside the Stash House, with nothing else to follow)
	var loot: bool = not minimap.beyond and goals.is_empty() and stash_door != null and stash_door.global_position.distance_to(p) < 200.0 and on != null and on.loot_value() > 0
	shown = CompassChoice.pick(_markers, p, {"beyond": minimap.beyond, "health": hp.ratio() if hp else 1.0, "loot": loot}, shown)


## One star: the quest tracked in the journal. The story's when that is no side quest, else the side quest's.
func _one_star() -> void:
	var story := _markers.filter(func(m: Dictionary) -> bool: return m.kind == "quest")
	var side := _markers.filter(func(m: Dictionary) -> bool: return m.kind == "side")
	if story.is_empty() and side.is_empty():
		return
	var quests := get_node_or_null("/root/SideQuests")
	var by_side: bool = not side.is_empty() and (story.is_empty() or (quests != null and quests.is_active(PlayerData.tracked_quest)))
	var star: Dictionary = side[0] if by_side else story[-1]      # (a lost pack of the first trip comes after the waypoint)
	_markers = _markers.filter(func(m: Dictionary) -> bool: return not m.kind in ["quest", "side"])
	star.kind = "quest"
	_markers.push_front(star)


## (No Control: one whose own corner has left the picture isn't drawn at all.)
func _layer(draws: Callable) -> Node2D:
	var c := Node2D.new()
	c.draw.connect(draws)
	_strip.add_child(c)
	return c


func _draw_plate() -> void:
	var w := STRIP_W
	var h := STRIP_H
	var cx := w * 0.5
	var bg := Color(0.045, 0.04, 0.07, 0.62 if not EssentialsSettings.get_value("text_contrast") else 0.88)
	# Soft-ended plate: opaque in the middle, fading out at both ends.
	var clear := Color(bg, 0.0)
	var mid := [0.0, w * 0.22, w * 0.78, w]
	var cols := [clear, bg, bg, clear]
	for i in 3:
		_plate.draw_polygon(PackedVector2Array([Vector2(mid[i], 0), Vector2(mid[i + 1], 0), Vector2(mid[i + 1], h), Vector2(mid[i], h)]),
				PackedColorArray([cols[i], cols[i + 1], cols[i + 1], cols[i]]))
	var gold: Color = UiTheme.C.gold
	_plate.draw_line(Vector2(cx * 0.25, h), Vector2(cx * 1.75, h), Color(gold, 0.35), 1.0)
	# Centre notch.
	UiTheme.draw_diamond(_plate, Vector2(cx, h + 1), 4.0, gold)


## Ticks every 15 degrees, letters on the cardinals and quarter points: the whole round, and
## as much again at both ends as shows on one side of the middle.
func _draw_band() -> void:
	var h := STRIP_H
	var font := UiTheme.font("heading")
	var px_per_deg := STRIP_W / FIELD
	var names := {0: "N", 45: "NE", 90: "E", 135: "SE", 180: "S", 225: "SW", 270: "W", 315: "NW"}
	for d in range(-120, 481, 15):
		var x := d * px_per_deg
		var s: String = names.get(posmod(d, 360), "")
		if s != "":
			var size := 20 if s.length() == 1 else 14
			var col: Color = UiTheme.C.crimson_bright if s == "N" else UiTheme.C.ivory
			var tw := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
			_band.draw_string(font, Vector2(x - tw * 0.5, h * 0.5 + size * 0.36), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
		else:
			_band.draw_line(Vector2(x, h * 0.62), Vector2(x, h * 0.86), Color(UiTheme.C.dim, 0.8), 1.0)


func _draw_signs() -> void:
	if player == null or not is_instance_valid(player):
		return   # a redraw can land just after a scene change freed the player
	var h := STRIP_H
	var cx := STRIP_W * 0.5
	var head := heading()
	var px_per_deg := STRIP_W / FIELD
	var p := player.global_position
	var body := UiTheme.font("body")
	var rows: Array = [[], []]   # label spans already drawn, so labels never sit on each other
	if Notices.fight_wide > 0.0:      # a foe's name and bar stand there
		for row: Array in rows:
			row.append(Vector2(cx - Notices.fight_wide * 0.5, cx + Notices.fight_wide * 0.5))
	var y := h * 0.5
	var stood: Array[float] = []      # the first in `shown` matter most: later ones make way
	for m: Dictionary in shown:
		var star: bool = m.kind == "quest"
		var r := 11.0 if star else 9.0
		var off := wrapf(bearing(p, m.pos) - head, -180.0, 180.0)
		var edge := absf(off) > FIELD * 0.5 - 12.0
		if edge and not star and not m.kind in CompassChoice.GUIDES and m.kind != "home":
			continue      # a castle behind you is no news
		var dir := -1.0 if off < 0 else 1.0
		var x := cx + clampf(off, -FIELD * 0.5 + 12.0, FIELD * 0.5 - 12.0) * px_per_deg
		if edge:
			while stood.any(func(o: float) -> bool: return absf(o - x) < 27.0):
				x -= dir * 4.0
		else:      # two the same way: the lesser stands beside, on the side it is really on
			for o: float in stood:
				if absf(o - x) < 25.0:
					x = o + (25.0 if x >= o else -25.0)
		stood.append(x)
		MarkSigns.draw(_signs, m.kind, Vector2(x, y), r * (0.85 if edge else 1.0))
		if edge:      # behind you: an arrow says which way to turn
			var tip := x + dir * 19.0
			_signs.draw_colored_polygon(PackedVector2Array([Vector2(tip, y), Vector2(tip - dir * 6, y - 6), Vector2(tip - dir * 6, y + 6)]), MarkSigns.STAR if star else MarkSigns.LIGHT)
			continue
		if absf(off) < 14.0 or m.kind in ["quest", "pin", "robber", "friend"]:
			var dist := Vector2(m.pos.x - p.x, m.pos.z - p.z).length()
			var txt := "%s  %d m" % [m.label, int(dist)] if m.label != "" else "%d m" % int(dist)
			var tw := body.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
			var row := -1
			for i in rows.size():
				var free := true
				for span: Vector2 in rows[i]:
					free = free and (x + tw * 0.5 + 8.0 < span.x or x - tw * 0.5 - 8.0 > span.y)
				if free:
					row = i
					break
			if row < 0:
				continue
			(rows[row] as Array).append(Vector2(x - tw * 0.5, x + tw * 0.5))
			var ly := h + 17.0 + row * 17.0
			_signs.draw_string_outline(body, Vector2(x - tw * 0.5, ly), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 4, Color(0, 0, 0, 0.8))
			_signs.draw_string(body, Vector2(x - tw * 0.5, ly), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, MarkSigns.STAR if star else MarkSigns.LIGHT)


# --- Autosave sign ------------------------------------------------------------

func show_saving() -> void:
	if _save_tw:
		_save_tw.kill()
	_save_label.text = "Saving"
	_save_tw = create_tween()
	_save_tw.tween_property(_save_sign, "modulate:a", 1.0, 0.25)
	_save_tw.tween_interval(1.1)
	_save_tw.tween_callback(func(): _save_label.text = "Saved")
	_save_tw.tween_interval(0.8)
	_save_tw.tween_property(_save_sign, "modulate:a", 0.0, 0.6)


# --- Tips ---------------------------------------------------------------------

## What helps in the fight itself comes in the fight. Every other card waits until it is over.
const FIGHT_TIPS := ["heal", "no_heal", "hasty_guard", "from_water", "from_air"]


## Shows a tip card unless it was seen before in this save (or tips are off). It counts as seen once it is up.
func tip(id: String, title: String, body: String, force := false) -> bool:
	if not force and (not EssentialsSettings.get_value("tips") or Tips.seen(id)) or _tip_queue.any(func(t: Array) -> bool: return t[2] == id):
		return false
	_tip_queue.append([title, body, id])
	if not _tip_busy:
		_next_tip()
	return true


func _next_tip() -> void:
	_tip_now = []
	if not is_inside_tree():
		return
	if _tip_queue.is_empty():
		_tip_busy = false
		return
	_tip_busy = true
	# One thing to read at a time, and the song's name stands where a long card would.
	var busy: bool = TitleCard.due > 0 or SkillBar.telling() or not visible or Notices.busy() or Blackout.is_dark() or DeathCard.up or get_tree().get_nodes_in_group("now_playing").any(func(n: Control) -> bool: return n.is_visible_in_tree())
	var at := -1
	if not busy:
		at = _tip_queue.find_custom(func(t: Array) -> bool: return t[2] in FIGHT_TIPS)
		if at < 0 and Notices.quiet_for() >= Notices.FIGHT_OVER:
			at = 0
	if at < 0:
		get_tree().create_timer(0.8).timeout.connect(_next_tip)
		return
	var t: Array = _tip_queue.pop_at(at)
	_tip_now = t
	Tips.mark(t[2])
	_tip_title.text = t[0].to_upper()
	_tip_body.text = t[1]
	if _tip_tw:
		_tip_tw.kill()
	_tip.position.x = 8
	var long := clampf(4.0 + t[1].length() * 0.045, 6.0, 11.0)
	_tip_tw = create_tween().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	_tip_tw.tween_property(_tip, "modulate:a", 1.0, 0.35)
	_tip_tw.parallel().tween_property(_tip, "position:x", 28.0, 0.45)
	if t[2] in FIGHT_TIPS:
		_tip_tw.tween_interval(long)
	else:
		for i in ceili(long / 0.25):
			_tip_tw.tween_interval(0.25)
			if i * 0.25 < long * 0.7:       # who has had it that long has read it
				_tip_tw.tween_callback(_yield_to_fight)
	_tip_tw.tween_property(_tip, "modulate:a", 0.0, 0.6)
	_tip_tw.tween_interval(0.4)
	_tip_tw.tween_callback(_next_tip)


## A fight begins under a card that has nothing to do with it: it goes, and comes back whole when that is over.
func _yield_to_fight() -> void:
	if not Notices.in_fight() or _tip_now.is_empty():
		return
	Tips.unmark(_tip_now[2])
	_tip_queue.push_front(_tip_now)
	_tip_now = []
	_tip_tw.kill()
	_tip_tw = create_tween()
	_tip_tw.tween_property(_tip, "modulate:a", 0.0, 0.25)
	_tip_tw.tween_callback(_next_tip)


## A tip that has been followed goes at once: it would only be old news.
func done_with(title: String) -> void:
	_tip_queue = _tip_queue.filter(func(t: Array) -> bool: return t[0] != title)
	if _tip_title.text != title.to_upper() or _tip.modulate.a < 0.05 or not _tip_tw or not _tip_tw.is_valid():
		return
	_tip_tw.kill()
	_tip_tw = create_tween()
	_tip_tw.tween_property(_tip, "modulate:a", 0.0, 0.4)
	_tip_tw.tween_interval(0.4)
	_tip_tw.tween_callback(_next_tip)


func tip_visible() -> bool:
	return _tip_busy


## Is one up now? (tip_visible is also true while one waits for the end of a fight.)
func card_up() -> bool:
	return not _tip_now.is_empty()


class _Spinner:
	extends Control
	var _t := 0.0

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.42
		var a := _t * 3.0
		var pts := PackedVector2Array()
		for i in 4:
			pts.append(c + Vector2(r, 0).rotated(a + i * PI * 0.5))
		draw_colored_polygon(pts, Color(0.85, 0.66, 0.30, 0.9))
