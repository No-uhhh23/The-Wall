extends Control
## The Mastery page of the Skills tab: one card per weapon family, with ten
## notches and the three techniques practice teaches. The family in your hand
## is lit; hovering a card shows its techniques in the side panel.

const WeaponMastery := preload("res://scripts/skills/weapon_mastery.gd")
const COLS := 2
const GAP := 12.0

signal hovered(family: String)

var accent := Color(0.80, 0.72, 0.58)
var held := ""
var _hover := ""


func _init() -> void:
	resized.connect(queue_redraw)
	tree_entered.connect(_letters_changed)


## Large letters make the cards taller; the page they are on scrolls.
func _letters_changed() -> void:
	var least := UiTheme.least(self)
	var rows := ceili(WeaponMastery.FAMILIES.size() / float(COLS))
	custom_minimum_size.y = rows * (50.0 + 3.0 * (least + 3.0)) + (rows - 1) * GAP if least > 13 else 0.0
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion or event is InputEventMouseButton:
		var rows := ceili(WeaponMastery.FAMILIES.size() / float(COLS))
		var cell := Vector2i((event as InputEventMouse).position / Vector2((size.x + GAP) / COLS, (size.y + GAP) / rows))
		var i := clampi(cell.y, 0, rows - 1) * COLS + clampi(cell.x, 0, COLS - 1)
		var id: String = WeaponMastery.FAMILIES.keys()[mini(i, WeaponMastery.FAMILIES.size() - 1)]
		if id != _hover:
			_hover = id
			queue_redraw()
			hovered.emit(id)


func _draw() -> void:
	var C := UiTheme.C
	var hf := UiTheme.font("heading_bold")
	var bf := UiTheme.font("body")
	var least := UiTheme.least(self)
	var ids: Array = WeaponMastery.FAMILIES.keys()
	var rows := ceili(ids.size() / float(COLS))
	var cw := (size.x - GAP * (COLS - 1)) / COLS
	var ch := (size.y - GAP * (rows - 1)) / rows
	for i in ids.size():
		var id: String = ids[i]
		var f: Dictionary = WeaponMastery.FAMILIES[id]
		var r := Rect2(Vector2((i % COLS) * (cw + GAP), (i / COLS) * (ch + GAP)), Vector2(cw, ch))
		var p: Array = WeaponMastery.progress(id)
		var rank: int = p[0]
		var on := id == held
		draw_rect(r, Color(C.ink, 0.8 if id == _hover else 0.55))
		draw_rect(r, Color(accent, 0.9) if on else Color(C.faint, 0.28), false, 1.5 if on else 1.0)
		var x := r.position.x + 12.0
		var y := r.position.y + 21.0
		draw_string(hf, Vector2(x, y), String(f.name).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(13, least), C.ivory if rank > 0 or on else C.dim)
		var tail := "mastered" if rank >= WeaponMastery.MAX_RANK else "%d / %d" % [p[1], p[2]]
		if on:
			tail = "in hand   " + tail
		var tw := bf.get_string_size(tail, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(11, least)).x
		draw_string(bf, Vector2(r.end.x - 12.0 - tw, y if least < 14 else y + 35.0), tail, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(11, least), accent if on else C.faint)
		# Ten notches; the one being worked on fills up.
		var nw := (cw - 24.0 - 9.0 * 4.0) / 10.0
		y += 9.0
		for k in WeaponMastery.MAX_RANK:
			var nr := Rect2(x + k * (nw + 4.0), y, nw, 5.0)
			draw_rect(nr, Color(C.faint, 0.22))
			var fill := 1.0 if k < rank else (float(p[1]) / maxf(float(p[2]), 1.0) if k == rank else 0.0)
			if fill > 0.0:
				draw_rect(Rect2(nr.position, Vector2(nw * fill, 5.0)), C.gold_bright if k < rank else Color(C.gold, 0.8))
			if k + 1 in WeaponMastery.PERK_RANKS:
				UiTheme.draw_diamond(self, Vector2(nr.end.x, nr.get_center().y), 5.0, C.gold_bright if k < rank else C.faint)
		y += 22.0
		# The three techniques, name only: hover the card to read them.
		for k in 3:
			var have: bool = rank >= int(WeaponMastery.PERK_RANKS[k])
			var col: Color = C.gold_bright if have else (C.dim if id == _hover else C.faint)
			var ly := y + 4.0 + minf((r.end.y - y - 4.0) / 3.0, maxf(18.0, least + 3.0)) * k
			draw_string(bf, Vector2(x, ly), str(WeaponMastery.PERK_RANKS[k]), HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(12, least), Color(col, 0.7))
			draw_string(bf, Vector2(x + 11.0 + least, ly), String(f.perks[k][0]), HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(13, least), col)
