extends "res://scripts/outpost/stores/station_hud.gd"
## The words, the heat gauge and the ring over the anvil. It only reads
## anvil_station.gd and draws.

const NAMES := {"heat": "Heat", "strike": "Strike", "quench": "Quench"}
const HOW := {
	"heat": "Hold {the button} to work the bellows. Let go when the steel is gold",
	"strike": "{Click} as the ring closes on the mark",
	"quench": "Into the water",
}

func _draw() -> void:
	if not _ready_to_draw():
		return
	var k := size.y / 720.0
	var mid := size.x * 0.5
	_shade(0.0, 130 * k, 0.75, 0.0)
	_shade(size.y - 150 * k, size.y, 0.0, 0.8)
	if station.step == "done":
		_result(k, mid)
		return
	# heat, strike, heat, strike, quench: a row of marks, the one now in gold
	var now: int = 4 if station.step == "quench" else station.heats * 2 + (1 if station.step == "strike" else 0)
	for i in 5:
		var c := Vector2(mid + (i - 2) * 30 * k, 26 * k)
		UiTheme.draw_diamond(self, c, (7.0 if i == now else 5.0) * k, GOLD if i <= now else Color(PALE, 0.4), i < now or i == now)
	_text(Vector2(mid, 74 * k), NAMES[station.step], int(34 * k), GOLD)
	_text(Vector2(mid, size.y - 56 * k), Controls.fill(HOW[station.step]).replace("{the button}", "A" if Controls.on_pad else "the mouse button"), int(20 * k), PALE, _body)
	_text(Vector2(mid, size.y - 26 * k), Controls.fill("{close} lets Holt finish"), int(14 * k), Color(PALE, 0.7), _body)
	if station.step == "heat":
		_gauge(k)
	elif station.step == "strike" and station._gap <= 0.0:
		_ring(k)
	_judge(k, mid)


## A bar of steel's own colours with a gold band to stop in.
func _gauge(k: float) -> void:
	var r := Rect2(size.x * 0.5 - 210 * k, size.y - 122 * k, 420 * k, 16 * k)
	draw_rect(r.grow(4 * k), Color(0.05, 0.03, 0.03, 0.85))
	for i in 60:
		var f := i / 59.0
		var c: Vector3 = station.Rooms.iron(f)
		draw_rect(Rect2(r.position.x + r.size.x * i / 60.0, r.position.y, r.size.x / 60.0 + 1.0, r.size.y), Color(0.12 + c.x * 0.55, 0.10 + c.y * 0.55, 0.10 + c.z * 0.55))
	var h: float = station.GOLD_HALF[mini(station.heats, 1)]
	var band := Rect2(r.position.x + r.size.x * (station.GOLD - h), r.position.y - 7 * k, r.size.x * h * 2.0, r.size.y + 14 * k)
	draw_rect(band, Color(GOLD, 1.0 if station.in_gold() else 0.75), false, 3.0 * k)
	var x: float = r.position.x + r.size.x * clampf(station.warmth, 0.0, 1.0)
	draw_colored_polygon(PackedVector2Array([Vector2(x, r.position.y - 2 * k), Vector2(x - 8 * k, r.position.y - 18 * k), Vector2(x + 8 * k, r.position.y - 18 * k)]), PALE)
	draw_line(Vector2(x, r.position.y), Vector2(x, r.end.y), PALE, 2.5 * k)


func _ring(k: float) -> void:
	var c: Vector2 = station.cam.unproject_position(station.rooms.to_global(station.mark(station.blow)))
	var near := absf(station.ring - 1.0) * float(station.RING[station.heats])
	var col := GOLD if near <= station.CLEAN else (PALE if near <= station.FAIR else Color(PALE, 0.85))
	_closing(c, k, station.ring, col)


func _result(k: float, mid: float) -> void:
	var a := smoothstep(0.3, 0.9, station.done_t)
	var s: float = station.total()
	_text(Vector2(mid, 74 * k), String(station.weapon.name), int(34 * k), Color(UiTheme.rarity_color(station.weapon.rarity).lerp(PALE, 0.35), a))
	_text(Vector2(mid, 106 * k), "Masterful work" if s >= 0.85 else ("Good, honest work" if s >= 0.6 else "Holt straightened it out for you"), int(20 * k), Color(GOLD, a), _body)
	if station.ore_back > 0:
		_text(Vector2(mid, size.y - 66 * k), "%d %s left over, back in your pack" % [station.ore_back, PlayerData.item(station.ore_id).name], int(20 * k), Color(PALE, a), _body)
	_text(Vector2(mid, size.y - 30 * k), Controls.fill("{Click} to go on"), int(16 * k), Color(PALE, a * 0.8), _body)
