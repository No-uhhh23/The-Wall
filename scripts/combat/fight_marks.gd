class_name FightMarks
extends Control
## What a fight writes over the world: a slim bar over each foe, a name over the one
## that matters, and the figures that rise off a hit. All of it is laid out together,
## on the screen, so nothing covers anything else, the locked foe or the HUD.
## One of them, made by CombatHud.
##
##   FightMarks.hit(target, attacker, 17, true, gold)   # figures, from CombatFX.on_hit
##   FightMarks.watch(mob)                              # a Mob whose bar should show, or a rival (Adventurer.plate)
##
## The locked foe (and whoever the bar at the top belongs to) has no bar of its own.

const FAR := 34.0              # metres: bars are gone from here, or a little later if you hit them
const NAME_FAR := 16.0
const NAMED_FOR := 2.0         # seconds a name stays after you hit its owner
const ADD_UP := 0.15           # hits on one foe this close together are one figure
const LIFE := 0.88
const RISE := 26.0
const GLIDE := 13.0            # how fast marks move to a freer place, per second
const FASTEST := 1000.0        # and never faster than this, so it is seen to move
const STAY := 0.4              # a mark keeps its place this long after its own is free again
const NAME_SIZE := 14
const BAR := Vector2(74, 10.5)

static var it: FightMarks

var hud: CombatHud
var _bars := {}                # instance id -> {mob, a, off, want, back, name, hit, seen, shown, trail}
var _figures: Array[Dictionary] = []
var _named := 0
var _look := 0                 # whose sight is checked next
var _side := {}                # instance id -> which side its next figure steps to
var _drawn := false
var _clock := 0.0
var _hud_parts: Array[Rect2] = []
var _rise := RISE              # less where a large interface leaves little room
var _diamond := Vector2.INF    # on the foe you are locked on
var _font: Font
var _figure_font: Font
## For tests: what lay where in this frame, [what, owner's id, Rect2].
var laid: Array = []

static var _tex: Texture2D
static var _bar_ways: Array[Vector2] = []
static var _figure_ways: Array[Vector2] = []


static func watch(mob: Node3D) -> void:
	if it and not it._bars.has(mob.get_instance_id()):
		it._bars[mob.get_instance_id()] = {"mob": mob, "a": 0.0, "off": Vector2.ZERO, "want": Vector2.ZERO, "back": 0.0,
				"name": 0.0, "hit": -100.0, "seen": it._sees(mob), "shown": -1.0, "trail": 1.0, "new": true}


static func hit(target: Node3D, attacker: Node, amount: int, crit: bool, col: Color) -> void:
	if it == null or amount <= 0:
		return
	var id := target.get_instance_id()
	var now := it._clock
	if attacker == it.hud.player and it._bars.has(id):
		it._bars[id].hit = now
	for f: Dictionary in it._figures:
		if f.id == id and now - f.at < ADD_UP:
			f.amount += amount
			if crit and not f.crit:
				f.crit = true
				f.col = col
			f.pop = now
			it._measure(f)
			return
	var cam := it.get_viewport().get_camera_3d()
	if cam == null or cam.global_position.distance_to(target.global_position) > 45.0:
		return
	if target == it.hud.player and not crit:
		col = col.lerp(Color(1.0, 0.42, 0.36), 0.6)      # what it cost you
	it._side[id] = -float(it._side.get(id, -1.0))
	var f := {"id": id, "foe": target, "at": now, "pop": now, "amount": amount, "crit": crit, "col": col, "side": it._side[id],
			"off": Vector2.ZERO, "want": Vector2.ZERO, "new": true, "top": it._top_of(target), "size": Vector2.ZERO}
	it._measure(f)
	it._figures.append(f)


## Some foe is roused.
func busy() -> bool:
	return _bars.values().any(func(b: Dictionary) -> bool:
		return is_instance_valid(b.mob) and (b.mob is Mob or b.mob.get_node("NpcCombatBrain").mode == NpcCombatBrain.Mode.FIGHT))


func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	process_priority = 90      # after the camera and everybody have moved
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func _ready() -> void:
	it = self
	_font = UiTheme.font("body_bold")
	_figure_font = UiTheme.font("heading_bold")
	if _tex == null:
		_tex = _make_tex()
		_bar_ways = _ways([0.0, -0.55, 0.55, -1.05, 1.05], [0.0, -1.0, 1.0, -2.0, 2.0, 3.0, 4.0], 1.6)
		_figure_ways = _ways([0.0, -1.1, 1.1, -2.2, 2.2, 3.3, -3.3, 4.6, -4.6, 6.0, -6.0, 7.5, -7.5], [0.0, -0.9, 0.9, 1.8, 2.7, 3.6], 1.0)


func _exit_tree() -> void:
	if it == self:
		it = null


## Places to try, nearest first, in widths and heights.
static func _ways(xs: Array, ys: Array, wide: float) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for y: float in ys:
		for x: float in xs:
			out.append(Vector2(x, y))
	out.sort_custom(func(a: Vector2, b: Vector2) -> bool:
		return absf(a.x) * wide + absf(a.y) + (0.01 if a.x > 0.0 else 0.0) < absf(b.x) * wide + absf(b.y) + (0.01 if b.x > 0.0 else 0.0))
	return out


func _measure(f: Dictionary) -> void:
	f.text = str(f.amount) + ("!" if f.crit else "")
	f.px = 33 if f.crit else 25
	var s := _figure_font.get_string_size(f.text, HORIZONTAL_ALIGNMENT_LEFT, -1, f.px)
	f.size = Vector2(s.x + 4.0, float(f.px) * 0.86)


func _top_of(n: Node3D) -> Vector3:
	return n.global_position + Vector3(0, Combat.hit_span_of(n).y + 0.12, 0)


## Nothing solid between the camera and it.
func _sees(mob: Node3D) -> bool:
	var cam := get_viewport().get_camera_3d()
	if cam == null or not mob.is_inside_tree():
		return false
	var q := PhysicsRayQueryParameters3D.create(cam.global_position, _top_of(mob))
	q.exclude = [(hud.player as CollisionObject3D).get_rid()]
	var on := cam.get_world_3d().direct_space_state.intersect_ray(q)
	return on.is_empty() or on.collider is CharacterBody3D


func _process(delta: float) -> void:
	_clock += delta
	laid.clear()
	_hud_parts = hud.taken() if hud else _hud_parts
	var locked := hud.locked() if hud else null
	_diamond = Vector2.INF      # before any way out of here: the last redraw must not show it again
	if locked == null and _bars.is_empty() and _figures.is_empty():
		if _drawn:
			_drawn = false
			queue_redraw()
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null or hud == null:
		return
	var now := _clock
	var screen := get_viewport_rect()
	_rise = RISE * clampf(screen.size.y / 648.0, 0.5, 1.0)
	var tall := cam.unproject_position(cam.global_position - cam.global_basis.z + cam.global_basis.y).distance_to(screen.get_center())   # one metre at one metre
	var blocked := _hud_parts.duplicate()
	var roof := 0.0          # how far down the middle of the screen is taken
	for r in blocked:
		if r.position.y < screen.size.y * 0.3 and r.end.y > roof:
			roof = r.end.y
	var body := Rect2()
	if locked:
		body = _body(locked, cam, tall)
		if not cam.is_position_behind(Combat.aim_point_of(locked)):
			_diamond = cam.unproject_position(Combat.aim_point_of(locked))
		if body.size.x > screen.size.x * 0.4 or body.size.y > screen.size.y * 0.62:      # it fills the picture: only its middle stays free
			var mid := cam.unproject_position(Combat.aim_point_of(locked))
			body = Rect2(mid - Vector2(48, 48), Vector2(96, 96))
		if body.has_area():
			blocked.append(body)
			laid.append(["locked", locked.get_instance_id(), body])

	_figures = _figures.filter(func(f: Dictionary) -> bool: return now - f.at < LIFE)
	for f: Dictionary in _figures:
		if is_instance_valid(f.foe) and f.foe.is_inside_tree():
			f.top = _top_of(f.foe)
		f.hide = cam.is_position_behind(f.top)
		if f.hide:
			continue
		var p := cam.unproject_position(f.top)
		var size: Vector2 = f.size
		if locked and f.id == locked.get_instance_id() and body.has_area():
			p = Vector2(clampf(p.x, body.position.x, body.end.x), minf(p.y, body.position.y))
			if p.y - size.y - _rise < roof:      # no room over its head: beside it
				var right: bool = f.side > 0.0
				if right and body.end.x + size.x * 1.5 > screen.end.x or not right and body.position.x < size.x * 1.5:
					right = not right
				p = Vector2(body.end.x + size.x * 0.5 + 6.0 if right else body.position.x - size.x * 0.5 - 6.0, maxf(body.position.y + body.size.y * 0.3, roof + size.y + _rise + 2.0))
				p.x -= f.side * size.x * 0.4
		elif _bars.has(f.id) and _bars[f.id].a > 0.0:
			p.y -= BAR.y + 5.0 + (NAME_SIZE + 3.0 if _bars[f.id].name > 0.0 else 0.0)
		p.y = clampf(p.y, size.y + _rise + 4.0, screen.size.y - 4.0)
		f.p = p + Vector2(f.side * size.x * 0.4 - size.x * 0.5, -size.y)
		var box := Rect2(f.p + Vector2(0, -_rise), size + Vector2(0, _rise))
		var fresh: bool = f.new
		if fresh:      # a new one takes a place where no bar has to make room for it, if there is one
			var bars := blocked.duplicate()
			for b: Dictionary in _bars.values():
				if b.a > 0.0 and b.has("rect"):
					bars.append(b.rect)
			fresh = not _find(f, box, _figure_ways, size + Vector2(3, 3), bars, screen, delta)
			f.new = fresh
		if fresh or f.at < now:
			_find(f, box, _figure_ways, size + Vector2(3, 3), blocked, screen, delta)
		blocked.append(Rect2(f.p + f.want + Vector2(0, -_rise), size + Vector2(0, _rise)))
		laid.append(["figure", f.id, Rect2(f.p + f.off + Vector2(0, -_rise * _risen(now - f.at)), size)])

	# Nor over your own head and shoulders.
	var you := hud.player.global_position
	var a := cam.unproject_position(you + Vector3(0, 1.85, 0))
	var b := cam.unproject_position(you + Vector3(0, 1.3, 0))
	if not cam.is_position_behind(you + Vector3(0, 1.6, 0)) and a.distance_to(b) < screen.size.y * 0.3:
		var half := a.distance_to(b) * 0.42
		blocked.append(Rect2(a.x - half, minf(a.y, b.y), half * 2.0, absf(b.y - a.y)))
	_place_bars(cam, tall, now, delta, blocked, screen, locked)
	_drawn = true
	queue_redraw()


func _place_bars(cam: Camera3D, _tall: float, now: float, delta: float, blocked: Array[Rect2], screen: Rect2, locked: Node3D) -> void:
	var top := hud.top_target()
	var boss: Node3D = CombatHud.BossBar.on_top()
	var order: Array = []
	var ids := _bars.keys()
	_look = (_look + 1) % maxi(ids.size(), 1)
	var best := 0
	var best_d := INF
	for i in ids.size():
		var b: Dictionary = _bars[ids[i]]
		var mob: Variant = b.mob
		if not is_instance_valid(mob) or not mob.is_inside_tree() or Combat.is_dead(mob):
			_bars.erase(ids[i])
			continue
		if i == _look:
			b.seen = _sees(mob)
		b.d = cam.global_position.distance_to(mob.global_position)
		var at := _top_of(mob)
		b.up = b.seen and mob.plate_due() and mob != locked and mob != top and mob != boss and not cam.is_position_behind(at) \
				and (b.d < FAR or now - b.hit < NAMED_FOR)
		if not b.up and b.a <= 0.0:
			if not mob.plate_due():
				_bars.erase(ids[i])
			continue
		b.p = cam.unproject_position(at)
		if b.up and b.d < NAME_FAR:
			var ahead: float = absf(b.p.x - screen.size.x * 0.5) / screen.size.x
			var d: float = b.d + ahead * 12.0 - (1.5 if ids[i] == _named else 0.0)
			if ahead < 0.32 and d < best_d:
				best_d = d
				best = ids[i]
		order.append(b)
	_named = best
	order.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x.d < y.d)
	for b: Dictionary in order:
		var mob: Node3D = b.mob
		var boss_like: bool = mob is Mob and (mob as Mob).is_boss
		var named: bool = b.up and (mob.get_instance_id() == _named or now - b.hit < NAMED_FOR or boss_like)
		b.name = move_toward(b.name, 1.0 if named else 0.0, delta * 7.0)
		var bar := BAR * (1.0 if boss_like else clampf(lerpf(1.0, 0.62, (b.d - 7.0) / 22.0), 0.62, 1.0)) * (Vector2(1.7, 1.1) if boss_like else Vector2.ONE)
		var size := bar
		if b.name > 0.0:
			b.text = mob.plate_text()
			size.x = maxf(size.x, _font.get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_SIZE).x + 6.0)
			size.y += NAME_SIZE + 2.0
		b.bar = bar
		b.size = size
		var rect := Rect2(b.p - Vector2(size.x * 0.5, size.y), size)
		var room := _find(b, rect, _bar_ways, Vector2(size.x, bar.y + 5.0), blocked, screen, delta)
		var show: bool = b.up and room
		if show:
			blocked.append(Rect2(rect.position + b.want, size).grow(1.5))
		var over := not _free(Rect2(rect.position + b.off, size).grow(-1.0), _hud_parts, screen.grow(200.0))
		if over:
			show = false      # on its way round something of the HUD: not over it
		b.a = 1.0 if show and now - b.hit < 0.1 else move_toward(b.a, 1.0 if show else 0.0, delta * (25.0 if over else 8.0))
		b.rect = Rect2(rect.position + b.off, size)
		var r := clampf(mob.health / maxf(mob.max_health, 1.0), 0.0, 1.0) if mob is Mob else Combat.health_of(mob).ratio()
		if b.shown < 0.0:
			b.trail = r
		b.shown = r
		b.trail = maxf(r, b.trail - (0.25 + (b.trail - r) * 2.0) * delta) if now - b.hit > 0.35 or b.hit < 0.0 else maxf(b.trail, r)
		if b.a > 0.3:
			laid.append(["bar", mob.get_instance_id(), b.rect])


## Where `m` goes this frame: its own place if that is free, else the nearest free one. It glides there, and
## stays a moment before it goes back. False: there is no room at all.
func _find(m: Dictionary, rect: Rect2, ways: Array[Vector2], step: Vector2, blocked: Array[Rect2], screen: Rect2, delta: float) -> bool:
	var found := false
	var want: Vector2 = m.want
	var home := _free(rect, blocked, screen)
	m.back = float(m.get("back", 0.0)) + delta if home else 0.0
	if home and (want == Vector2.ZERO or m.back > STAY):
		want = Vector2.ZERO
		found = true
	elif _free(Rect2(rect.position + want, rect.size), blocked, screen):
		found = true
	else:
		for w: Vector2 in ways:
			if _free(Rect2(rect.position + w * step, rect.size), blocked, screen):
				want = w * step
				found = true
				break
	m.want = want
	if m.new:
		m.new = false
		m.off = want
	else:
		var fast := 1.0 if _free(Rect2(rect.position + m.off, rect.size), blocked, screen) else 3.0      # it lies on something right now
		m.off += ((want - (m.off as Vector2)) * (1.0 - exp(-GLIDE * fast * delta))).limit_length(FASTEST * delta)
	return found


static func _free(r: Rect2, blocked: Array[Rect2], screen: Rect2) -> bool:
	if not screen.encloses(r):
		return false
	for b in blocked:
		if b.intersects(r):
			return false
	return true


## About where its body is in the picture.
func _body(n: Node3D, cam: Camera3D, tall: float) -> Rect2:
	var at := Combat.aim_point_of(n)
	if cam.is_position_behind(at):
		return Rect2()
	var span := Combat.hit_span_of(n)
	var a := cam.unproject_position(n.global_position + Vector3(0, span.y, 0))
	var b := cam.unproject_position(n.global_position + Vector3(0, span.x, 0))
	var half := Combat.hit_radius_of(n) * tall / maxf(-cam.to_local(at).z, 0.4)
	return Rect2(minf(a.x, b.x) - half, minf(a.y, b.y), absf(a.x - b.x) + half * 2.0, absf(a.y - b.y))


static func _risen(t: float) -> float:
	return sin(clampf((t - 0.2) / (LIFE - 0.2), 0.0, 1.0) * PI * 0.5)


func _draw() -> void:
	var now := _clock
	var ink: Color = ArtStyle.PALETTE.ink
	# All bars first, from one texture: one draw.
	for id: int in _bars:
		var b: Dictionary = _bars[id]
		if b.a <= 0.0 or not b.has("rect"):
			continue
		var box: Rect2 = b.rect
		var bar := Rect2(box.get_center().x - b.bar.x * 0.5, box.end.y - b.bar.y, b.bar.x, b.bar.y)
		draw_texture_rect_region(_tex, bar, Rect2(0, 0, 256, 34), Color(1, 1, 1, b.a))
		_fill(bar, b.trail, Color(0.93, 0.78, 0.62, 0.8 * b.a))
		_fill(bar, b.shown, Color(CombatHud.HP_COL.lightened(0.2), b.a))
	for outline in [true, false]:
		for id: int in _bars:
			var b: Dictionary = _bars[id]
			if b.a <= 0.0 or b.name <= 0.0 or not b.has("rect") or not b.has("text"):
				continue
			var p := Vector2(b.rect.position.x, b.rect.position.y + NAME_SIZE - 2.0)
			if outline:
				draw_string_outline(_font, p, b.text, HORIZONTAL_ALIGNMENT_CENTER, b.rect.size.x, NAME_SIZE, 5, Color(ink, b.a * b.name))
			else:
				draw_string(_font, p, b.text, HORIZONTAL_ALIGNMENT_CENTER, b.rect.size.x, NAME_SIZE, Color(b.mob.plate_colour(), b.a * b.name) if is_instance_valid(b.mob) else Color.TRANSPARENT)
	for f: Dictionary in _figures:
		if f.hide or not f.has("p"):
			continue
		var t: float = now - f.at
		var a := 1.0 - smoothstep(0.42, LIFE, t)
		var pop := clampf((now - f.pop) / 0.09, 0.0, 1.0)
		var s := lerpf(1.35 if f.crit else 1.2, 1.0, pop)
		var mid: Vector2 = f.p + f.off + f.size * 0.5 + Vector2(0, -_rise * _risen(t))
		draw_set_transform(mid, 0.0, Vector2(s, s))
		var at := Vector2(-f.size.x * 0.5 + 2.0, f.size.y * 0.42)
		draw_string_outline(_figure_font, at, f.text, HORIZONTAL_ALIGNMENT_LEFT, -1, f.px, 8, Color(ink, a * a))
		draw_string(_figure_font, at, f.text, HORIZONTAL_ALIGNMENT_LEFT, -1, f.px, Color(f.col, a))
	draw_set_transform(Vector2.ZERO)
	if _diamond.is_finite():
		var s := 9.0
		var d := PackedVector2Array([_diamond + Vector2(0, -s), _diamond + Vector2(s, 0), _diamond + Vector2(0, s), _diamond + Vector2(-s, 0)])
		draw_colored_polygon(d, Color(ArtStyle.PALETTE.crimson, 0.85))
		d.append(d[0])
		draw_polyline(d, ArtStyle.PALETTE.gold, 1.5, true)


func _fill(bar: Rect2, k: float, col: Color) -> void:
	if k > 0.0:
		draw_texture_rect_region(_tex, Rect2(bar.position, Vector2(bar.size.x * k, bar.size.y)), Rect2(0, 36, 256.0 * k, 34), col)


## The bar at the top, small: a dark blade with a gold edge, and below it the shape of what fills it.
static func _make_tex() -> Texture2D:
	var img := Image.create(256, 72, false, Image.FORMAT_RGBA8)
	var half := Vector2(127, 16)
	for y in 34:
		for x in 256:
			var p := Vector2(absf(x + 0.5 - 128.0), absf(y + 0.5 - 17.0))
			var d := maxf(p.y - half.y, (p.x - half.x + p.y) * 0.7071)      # a bar with pointed ends
			var gold := Color(0.92, 0.74, 0.40).lerp(Color(0.50, 0.34, 0.14), clampf((y - 6.0) / 22.0, 0.0, 1.0))
			var c := Color(0.045, 0.03, 0.05, 0.82) if d < -7.0 else (Color(0.05, 0.03, 0.04) if d < -5.6 or d > -1.6 else gold)
			c.a *= clampf(0.5 - d, 0.0, 1.0)
			img.set_pixel(x, y, c)
			var light := 1.0 - 0.38 * clampf(y / 34.0, 0.0, 1.0)
			img.set_pixel(x, y + 36, Color(light, light, light, clampf(0.5 - d - 7.0, 0.0, 1.0)))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)
