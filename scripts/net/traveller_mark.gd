extends FriendMarks
## The other player on your screen: name and health under your own bars while they fight or are hurt, and a hand over their
## head, or at the edge of the picture, while they are down (rescue.gd).

var who: Adventurer
var below: FriendMarks         # your companions' rows, which come first
var _a := 0.0
var _life := 1.0


func _process(delta: float) -> void:
	if not is_instance_valid(who) or not who.is_inside_tree():
		queue_free()
		return
	_clock += delta
	places.clear()
	var down: bool = who.is_down() and not who.is_dead()
	var on: bool = not who.is_dead() and (down or who.life < 0.995)
	_a = move_toward(_a, 1.0 if on else 0.0, delta * (6.0 if on else 0.8))
	_life = move_toward(_life, 0.0 if down else who.life, delta * 0.9)
	rows = Rect2(_left(), _top(), LINE.x + 8.0, ROW) if _a > 0.0 else Rect2()
	if down:
		_place("them", who)
	if _a > 0.0 or _drawn:
		_drawn = _a > 0.0
		queue_redraw()


func _top() -> float:
	return size.y - _foot() + (below.rows.size.y if is_instance_valid(below) else 0.0)


func _draw() -> void:
	if _a <= 0.0 or not is_instance_valid(who):
		return
	var ink: Color = ArtStyle.PALETTE.ink
	var fd := FriendDown.of(who)
	var x := _left()
	var y := _top()
	var col := KIND if _life >= FriendDown.HURT else LOW
	draw_string_outline(_font, Vector2(x, y + 10.0), who.display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE, 5, Color(ink, _a * 0.9))
	draw_string(_font, Vector2(x, y + 10.0), who.display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE, Color(ArtStyle.PALETTE.ivory, _a))
	var bar := Rect2(x, y + 14.0, LINE.x, LINE.y)
	draw_rect(bar.grow(1.5), Color(ink, 0.8 * _a))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * _life, bar.size.y)), Color(col, _a))
	if places.has("them") and fd:
		_mark(places.them[0], places.them[1], fd, ink)
