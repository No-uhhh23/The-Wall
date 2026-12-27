class_name LootFeed
extends CanvasLayer
## What you just picked up: small icons with their names in the colour of their
## rarity, sliding in at the right edge and out again. The best things come first.
## Essentials owns the one instance; anything that hands over loot calls took().

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const MOST := 6                  # rows at once; the rest follow as these leave
const ROW := 37.0
const HOLD := 3.4
const HOLD_BETTER := 6.0         # time to read what it is, and for the key to the pack
const EVERY := 0.09              # one after the other
const SLIDE := 60.0
const RARITY := ["legendary", "epic", "rare", "uncommon", "common"]

static var _it: LootFeed

var _queue: Array[Dictionary] = []       # {item, count} or {gold}
var _rows: VBoxContainer
var _wait := 0.0


## `items`: [{"id", "count"}, ...] as in a pack. `but`: one that gets a card of its own now.
static func took(items: Array, gold := 0, but := &"") -> void:
	if _it == null:
		return
	var new: Array[Dictionary] = []
	for e: Dictionary in items:
		var it := PlayerData.item(StringName(str(e.get("id", "loot"))))
		if but != &"" and it.id == but:
			continue
		var same := new.filter(func(n: Dictionary) -> bool: return n.item.id == it.id)
		if same.is_empty():
			new.append({"item": it, "count": int(e.get("count", 1))})
		else:
			same[0].count += int(e.get("count", 1))
	new.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _rank(a.item) < _rank(b.item))
	if gold > 0:
		new.append({"gold": gold})
	_it._queue.append_array(new)


## What beats your own first, then the rarest.
static func _rank(it: Dictionary) -> int:
	return -1 if GearCompare.beats_worn(it.id) else RARITY.find(it.rarity)


func _ready() -> void:
	_it = self
	layer = 9
	process_mode = Node.PROCESS_MODE_PAUSABLE
	add_to_group(DialogueBox.HUD_GROUP)
	_rows = VBoxContainer.new()
	_rows.theme = UiTheme.get_theme()
	_rows.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_rows.offset_left = -330.0
	_rows.offset_right = -24.0
	_rows.offset_bottom = -140.0       # over the ability slots
	_rows.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_rows.add_theme_constant_override("separation", 5)
	_rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_rows)


func _process(delta: float) -> void:
	_wait -= delta
	if _queue.is_empty() or _wait > 0.0 or _rows.get_child_count() >= _room() or Pace.screen:
		return
	_wait = EVERY
	_show(_queue.pop_front())


## How many rows there are places for, under the map and the quests. With a large interface they go down
## beside the ability slots, as far as the skill points.
func _room() -> int:
	var high := _rows.get_viewport_rect().size.y
	_rows.offset_bottom = -140.0 if high >= 600.0 else -60.0
	var corner: QuestCorner = _corner()
	var top := corner.ends() if corner else 0.0
	return clampi(floori((high + _rows.offset_bottom - top) / ROW), 2, MOST)


func _corner() -> QuestCorner:
	var scene := get_tree().current_scene
	return scene.get_meta("quest_corner") if scene and scene.has_meta("quest_corner") else null


func _show(what: Dictionary) -> void:
	var holder := Control.new()              # stays put in the list while its row slides
	holder.custom_minimum_size.y = 32.0
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rows.add_child(holder)
	var row := UiTheme.hbox(9)
	row.alignment = BoxContainer.ALIGNMENT_END
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(row)
	var name_l := UiTheme.label("")
	name_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_l.size_flags_vertical = Control.SIZE_FILL
	name_l.add_theme_font_size_override("font_size", 17)
	name_l.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.05, 0.85))
	name_l.add_theme_constant_override("outline_size", 6)
	var lines := VBoxContainer.new()
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	lines.add_theme_constant_override("separation", -4)
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(lines)
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lines.add_child(name_l)
	var hold := HOLD
	var box := PanelContainer.new()
	box.custom_minimum_size = Vector2(32, 32)
	row.add_child(box)
	var edge: Color = UiTheme.C.gold
	if what.has("gold"):
		name_l.text = "%d gold" % what.gold
		var coin := UiTheme.Coin.new()
		coin.custom_minimum_size = Vector2(18, 18)
		coin.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		coin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		box.add_child(coin)
	else:
		edge = UiTheme.rarity_color(what.item.rarity)
		name_l.text = what.item.name + ("  ×%d" % what.count if what.count > 1 else "")
		var g := ItemGlyph.new()
		g.item = what.item
		g.mark(what.item.id)
		box.add_child(g)
		if g.better:
			hold = HOLD_BETTER
			holder.custom_minimum_size.y = 46.0
			box.custom_minimum_size = Vector2(44, 44)
			var up := UiTheme.label("")
			up.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			up.add_theme_font_size_override("font_size", 14)
			up.add_theme_color_override("font_color", UiTheme.C.good)
			up.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.05, 0.85))
			up.add_theme_constant_override("outline_size", 5)
			up.text = "Better than yours"
			var under := UiTheme.hbox(7)
			under.alignment = BoxContainer.ALIGNMENT_END
			under.mouse_filter = Control.MOUSE_FILTER_IGNORE
			lines.add_theme_constant_override("separation", 0)
			lines.add_child(under)
			under.add_child(up)
			var cap := PanelContainer.new()          # the key to the pack
			cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
			cap.add_theme_stylebox_override("panel", UiTheme.box(Color(0.03, 0.025, 0.05, 0.8), Color(UiTheme.C.ivory, 0.6), 1, 3, Vector4(6, 0, 6, 1)))
			var key := UiTheme.label("")
			key.add_theme_font_size_override("font_size", 13)
			Controls.say(key, "{menu_inventory}")
			cap.add_child(key)
			under.add_child(cap)
	name_l.add_theme_color_override("font_color", edge.lerp(UiTheme.C.ivory, 0.3))
	box.add_theme_stylebox_override("panel", UiTheme.box(Color(0.03, 0.025, 0.05, 0.72), Color(edge, 0.6), 1, 3, Vector4(4, 4, 4, 4)))

	row.modulate.a = 0.0
	row.position.x = SLIDE
	var tw := holder.create_tween().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tw.tween_property(row, "position:x", 0.0, 0.35)
	tw.parallel().tween_property(row, "modulate:a", 1.0, 0.25)
	tw.tween_interval(hold)
	tw.tween_property(row, "modulate:a", 0.0, 0.4)
	tw.tween_property(holder, "custom_minimum_size:y", 0.0, 0.15)      # the ones above come down gently
	tw.tween_callback(holder.queue_free)


func _exit_tree() -> void:
	if _it == self:
		_it = null
