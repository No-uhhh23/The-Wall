extends Control
## The quick slot, right of the four ability slots: one potion (or food) ready to use at a key. The key uses it
## (PlayerAssist.quick_use), another puts the next one in (next), and the pack has a button for it.
## Health and mana are told apart by a sign (heart, star) and a word, never by colour alone.
## Until the player picks something it holds the healing item that fits the wound. When the picked one is used up
## the best of the same sort stands in, and the picked one comes back as soon as you own it again.

const SIZE := 58.0          # as an ability slot
const TOLD := 2.6           # seconds the name stays after a change

var body: Node3D
var _glyph := ItemGlyph.new()
var _front := Control.new()      # what lies over the picture: the wait and the key
var _shown := &""
var _tell := 0.0


# --- What is in it --------------------------------------------------------------

static func heals(id: StringName) -> float:
	var it := PlayerData.item(id)
	return float(it.stats.get("heal", 0)) if it.kind == "consumable" else 0.0


static func mana_of(id: StringName) -> float:
	var it := PlayerData.item(id)
	return float(it.stats.get("mana", 0)) if it.kind == "consumable" else 0.0


## "+45 health", "+50 mana"
static func gives(id: StringName) -> String:
	return "+%d mana" % roundi(mana_of(id)) if mana_of(id) > 0.0 else "+%d health" % roundi(heals(id) * SkillRuntime.heal_item_mult())


## Everything in the pack that can go in, each once: what heals, then what gives mana, the weakest first.
## Kept until the pack changes: worked out every frame it was the dearest script in town (0.8 ms, Jan 1). Read only.
static func choices() -> Array[StringName]:
	var pack := PlayerData.bag.hash()
	if pack != _pack:
		_pack = pack
		_all = _sorted()
		_healing = _all.filter(func(id: StringName) -> bool: return heals(id) > 0.0)
	return _all


static var _pack := 0
static var _all: Array[StringName] = []
static var _healing: Array[StringName] = []


static func _sorted() -> Array[StringName]:
	var health: Array[StringName] = []
	var mana: Array[StringName] = []
	for e in PlayerData.bag:
		var id := StringName(str(e.id))
		if heals(id) > 0.0 and not id in health:
			health.append(id)
		elif mana_of(id) > 0.0 and not id in mana:
			mana.append(id)
	health.sort_custom(func(a: StringName, b: StringName) -> bool: return heals(a) < heals(b) or (heals(a) == heals(b) and String(a) < String(b)))
	mana.sort_custom(func(a: StringName, b: StringName) -> bool: return mana_of(a) < mana_of(b) or (mana_of(a) == mana_of(b) and String(a) < String(b)))
	return health + mana


## What the key uses now; empty when there is nothing.
static func current(of: Node) -> StringName:
	var picked := StringName(PlayerData.quick_item)
	if picked != &"" and PlayerData.count_of(picked) > 0:
		return picked
	var all := choices()
	if picked != &"" and mana_of(picked) > 0.0:
		all = all.filter(func(id: StringName) -> bool: return mana_of(id) > 0.0)
		return all.back() if not all.is_empty() else picked
	var health := _healing
	if health.is_empty():
		return picked if picked != &"" or all.is_empty() else all[0]
	var h := Combat.health_of(of)
	for id: StringName in health:      # the smallest that closes the wound, or the biggest there is
		if h == null or heals(id) >= h.max_health - h.health:
			return id
	return health.back()


static func put(id: StringName) -> void:
	PlayerData.quick_item = id
	PlayerData.notifier.changed.emit("items")


## The next one goes in. False when there is no other.
static func next(of: Node) -> bool:
	var all := choices()
	var now := current(of)
	if all.is_empty() or (all.size() == 1 and all[0] == now):
		return false
	put(all[(all.find(now) + 1) % all.size()])
	return true


# --- The picture ----------------------------------------------------------------

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2.ONE * SIZE
	_glyph.position = Vector2(9, 5)
	_glyph.size = Vector2.ONE * (SIZE - 16.0)
	_glyph.ghost_shape = "flask"
	add_child(_glyph)
	_front.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_front.draw.connect(_draw_front)
	add_child(_front)


## Shows the name for a moment, also when nothing changed.
func tell() -> void:
	_tell = TOLD
	queue_redraw()


func refresh(delta: float) -> void:
	_tell = maxf(_tell - delta, 0.0)
	var id := current(body)
	if id != _shown:
		_shown = id
		_glyph.item = PlayerData.item(id) if id != &"" else {}
	_glyph.modulate.a = 1.0 if id != &"" and PlayerData.count_of(id) > 0 else 0.35
	# Drawn afresh when something changed or the wait runs; else ten times a second is plenty.
	_redraw -= delta
	var now := [id, PlayerData.count_of(id), _tell > 0.0, size]
	var sip := body.get_node_or_null("Sip") as Sip if is_instance_valid(body) else null
	if _redraw <= 0.0 or now != _last or (sip and sip.wait_left() > 0.0):
		_redraw = 0.1
		_last = now
		queue_redraw()
		_front.queue_redraw()


var _redraw := 0.0
var _last := []


func _text(on: Control, f: Font, at: Vector2, t: String, px: int, col: Color) -> void:
	on.draw_string_outline(f, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 5, Color(UiTheme.C.ink, 0.9))
	on.draw_string(f, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)


func _middle(on: Control, f: Font, y: float, t: String, px: int, col: Color) -> void:
	_text(on, f, Vector2((SIZE - f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x) * 0.5, y), t, px, col)


func _draw() -> void:
	var C := UiTheme.C
	var bf := UiTheme.font("body_bold")
	var r := Rect2(Vector2.ZERO, size)
	var left := PlayerData.count_of(_shown) if _shown != &"" else 0
	draw_rect(r, Color(C.ink, 0.78))
	draw_rect(r, C.gold_bright if left > 0 else Color(C.faint, 0.35), false, 1.5)
	var is_mana := _shown != &"" and mana_of(_shown) > 0.0
	if _shown != &"":
		_sign(Vector2(11, 12), is_mana)
	var word := "Empty" if _shown == &"" else "None left" if left == 0 else gives(_shown) if _tell > 0.0 else "Mana" if is_mana else "Health"
	_middle(self, bf, -6, word, 13, C.ivory)
	if _tell > 0.0 and _shown != &"":
		_middle(self, bf, -23, PlayerData.item(_shown).name, 15, C.gold_bright)


func _draw_front() -> void:
	var C := UiTheme.C
	var hf := UiTheme.font("heading_bold")
	# The wait from one to the next: a shade that sinks, and the seconds.
	var sip := body.get_node_or_null("Sip") as Sip if is_instance_valid(body) else null
	var wait := sip.wait_left() if sip else 0.0
	if wait > 0.0:
		_front.draw_rect(Rect2(0, 0, SIZE, SIZE * clampf(wait / Sip.EVERY, 0.0, 1.0)), Color(0, 0, 0, 0.5))
		_middle(_front, hf, SIZE * 0.5 + 7, str(ceili(wait)), 18, C.ivory)
	if _shown != &"":
		_text(_front, UiTheme.font("body_bold"), Vector2(4, SIZE - 4), "x%d" % PlayerData.count_of(_shown), 13, C.ivory)
	_key(hf)


func _key(f: Font) -> void:
	if Controls.on_pad and Controls.pad_text("quick_heal") == Controls._pad_name(JOY_BUTTON_DPAD_UP):
		var c := Vector2(SIZE - 10, SIZE - 10)      # up on the d-pad
		for arm: Vector2 in [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]:
			_front.draw_rect(Rect2(c + arm * 4.0 - Vector2(2, 2), Vector2(4, 4)), UiTheme.C.gold_bright if arm == Vector2.UP else Color(UiTheme.C.gold, 0.35))
		return
	var k := Controls.key("quick_heal")
	var px := 12
	while px > 8 and f.get_string_size(k, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > 32.0:
		px -= 1
	_text(_front, f, Vector2(SIZE - 4 - f.get_string_size(k, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x, SIZE - 4), k, px, UiTheme.C.gold)


## A heart, or a star with four points.
func _sign(c: Vector2, is_mana: bool) -> void:
	var pts := PackedVector2Array()
	if is_mana:
		for i in 8:
			pts.append(c + Vector2.from_angle(-PI * 0.5 + i * TAU / 8.0) * (7.5 if i % 2 == 0 else 2.8))
	else:
		for i in 20:
			var a := TAU * i / 20.0
			pts.append(c + Vector2(16.0 * pow(sin(a), 3.0), -(13.0 * cos(a) - 5.0 * cos(2.0 * a) - 2.0 * cos(3.0 * a) - cos(4.0 * a))) * 0.42)
	draw_colored_polygon(pts, Color(0.55, 0.85, 1.0) if is_mana else Color(1.0, 0.5, 0.45))
	pts.append(pts[0])
	draw_polyline(pts, UiTheme.C.ink, 1.5, true)
