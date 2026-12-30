extends "res://scripts/outpost/stores/store_station.gd"
## Cutting three runes into a slate at Vell's table. A light runs along each chalk line;
## keep the point of the cutter on it, and the stone opens behind it. Mouse, stick or keys
## move the point, nothing needs to be held down, and the light waits at every new line.
## What it's good for: rune_charm.gd.

const Hud := preload("res://scripts/outpost/stores/rune_hud.gd")
const Charm := preload("res://scripts/outpost/stores/rune_charm.gd")
## Runes as lines of points, x across and y up, each about 1 x 2.
const RUNES := [
	[[Vector2(0, 1), Vector2(0, -1)], [Vector2(0, 1), Vector2(0.62, 0.45), Vector2(0, 0)]],
	[[Vector2(0, 1), Vector2(0, -1)], [Vector2(-0.6, 0.45), Vector2(0, 1), Vector2(0.6, 0.45)]],
	[[Vector2(0.42, 1), Vector2(-0.42, 0), Vector2(0.42, -1)]],
	[[Vector2(0, 1), Vector2(0, -1)], [Vector2(-0.55, -0.1), Vector2(0.55, 0.5)]],
	[[Vector2(-0.45, 1), Vector2(-0.45, -1)], [Vector2(0.45, 1), Vector2(0.45, -1)], [Vector2(-0.45, 0.35), Vector2(0.45, -0.35)]],
	[[Vector2(-0.4, 1), Vector2(-0.4, -1)], [Vector2(-0.4, 1), Vector2(0.45, 0.4), Vector2(-0.4, 0), Vector2(0.5, -1)]],
	[[Vector2(-0.5, -1), Vector2(0, 1), Vector2(0.5, -1)], [Vector2(-0.3, -0.2), Vector2(0.5, 0.25)]],
	[[Vector2(0, 1), Vector2(0, -1)], [Vector2(-0.55, 0.8), Vector2(0.55, -0.8)], [Vector2(0.55, 0.8), Vector2(-0.55, -0.8)]],
]
const TALL := 0.088             # from a rune's middle to its top, metres
const APART := 0.168
const TILT := -53.0             # how the slate leans (room.py, table)
const PACE := [0.082, 0.098, 0.115]      # metres a second, first rune to last
const ON := 0.0085              # this near the light is true
const OFF := 0.024              # this far, the cut is nobody's idea of a line
const REACH := Vector2(0.27, 0.175)
const BY_KEY := 0.16            # metres a second with stick or keys
const BY_MOUSE := 0.00042       # metres a pixel

signal finished(score: float)

var lines: Array = []           # [{rune, pts: PackedVector2Array, long}]
var line := 0                   # the one being cut
var along := 0.0                # how far the light has come
var cutting := false            # the point is in the stone
var tip := Vector2.ZERO         # the cutter's point on the slate
var guide := Vector2.ZERO       # the light
var marks: Array[float] = []    # each line's score
var told := ""
var _true := 0.0
var _went := 0.0
var _cut := PackedVector2Array()
var _slate: Node3D              # on the face of the slate, x across, y up it, z out
var _groove: MeshInstance3D
var _glow: MeshInstance3D
var _spark: MeshInstance3D
var _dust: CPUParticles3D
var _hand_rest := Transform3D()
var _lift := 1.0
var _grind := 0.0
var _rng := RandomNumberGenerator.new()


func setup(p_rooms: Node3D, p_player: Node) -> void:
	name = "RuneStation"
	_hud = Hud.new()
	super(p_rooms, p_player)
	_rng.randomize()


## Where one stands to begin.
func spot() -> Vector3:
	var s: Vector3 = rooms.spots.slab[0]
	return rooms.to_global(Vector3(s.x, 0.1, s.z + 0.95))


func cut() -> float:
	if is_open:
		return 0.0
	told = ""
	done_t = 0.0
	marks.clear()
	_choose()
	_enter(50.0)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED      # its movement is what counts, and it must not run out of screen
	_lay_out()
	var s: Vector3 = rooms.spots.slab[0]
	_look(s + Vector3(0.0, 0.46, 0.44), s + Vector3(0.0, 0.004, 0.006))
	step = "cut"
	_begin(0)
	tip = guide + Vector2(0.09, -0.07)
	return await finished


## Three different runes side by side, the shortest first.
func _choose() -> void:
	var order := range(RUNES.size())
	for i in range(order.size() - 1, 0, -1):
		var j := _rng.randi() % (i + 1)
		var was: int = order[i]
		order[i] = order[j]
		order[j] = was
	var three := order.slice(0, 3)
	three.sort_custom(func(a: int, b: int) -> bool: return RUNES[a].size() < RUNES[b].size())
	lines.clear()
	for i in 3:
		for l: Array in RUNES[three[i]]:
			var pts := PackedVector2Array()
			var long := 0.0
			for p: Vector2 in l:
				pts.append(Vector2((i - 1) * APART, 0.004) + p * TALL)
				if pts.size() > 1:
					long += pts[-1].distance_to(pts[-2])
			lines.append({"rune": i, "pts": pts, "long": long})


# --------------------------------------------------------------- coming and going

func _lay_out() -> void:
	_hand_rest = rooms.parts.Hand.transform
	rooms.parts.Hand.visible = true
	_slate = Node3D.new()
	_slate.transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(TILT)), rooms.spots.slab[0])
	rooms.add_child(_slate)
	var chalk := _sheet(Color(0.80, 0.84, 0.90, 0.30), false, 0.0012)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for l: Dictionary in lines:
		_ribbon(st, l.pts, 0.0017, Color.WHITE)
	chalk.mesh = st.commit()
	_groove = _sheet(Color.WHITE, false, 0.0016)
	_glow = _sheet(Color(1, 1, 1), true, 0.0022)
	_spark = _sheet(Color(1, 1, 1), true, 0.004)
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring: Array in [[0.0042, 1.0], [0.013, 0.30], [0.026, 0.10]]:      # a small light with a soft edge
		for i in 20:
			for c: Array in [[0.0, 1.0], [i / 20.0 * TAU, 0.0], [(i + 1) / 20.0 * TAU, 0.0]]:
				st.set_color(Color(0.75, 0.88, 1.0) * ring[1] * c[1])
				st.add_vertex(Vector3(cos(c[0]), sin(c[0]), 0) * ring[0] * (1.0 - c[1]))
	_spark.mesh = st.commit()
	_dust = rooms.sparks(34, 0.55, 0.0042, Color(0.42, 0.45, 0.52))
	_dust.direction = Vector3(0.2, 0.8, 0.6)
	_dust.spread = 42.0
	_dust.initial_velocity_min = 0.10
	_dust.initial_velocity_max = 0.42
	_dust.gravity = Vector3(0, -2.2, 0)
	rooms.add_child(_dust)


func _sheet(c: Color, light: bool, off: float) -> MeshInstance3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.albedo_color = c
	m.disable_fog = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.render_priority = int(off * 1000.0)
	if light:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var mi := MeshInstance3D.new()
	mi.material_override = m
	mi.position.z = off
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_slate.add_child(mi)
	return mi


## A flat band along pts, `side` shifts it across itself.
func _ribbon(st: SurfaceTool, pts: PackedVector2Array, half: float, c: Color, side := 0.0, tail := Color(0, 0, 0, 0)) -> void:
	for i in pts.size() - 1:
		var a := pts[i]
		var b := pts[i + 1]
		if a.distance_squared_to(b) < 1e-10:
			continue
		var d := (b - a).normalized()
		var n := Vector2(-d.y, d.x)
		var ca := c if tail.a == 0.0 else tail.lerp(c, float(i) / pts.size())
		for q: Array in [[a, -1], [a, 1], [b, 1], [a, -1], [b, 1], [b, -1]]:
			st.set_color(ca)
			var p: Vector2 = q[0] + n * (half * q[1] + side)
			st.add_vertex(Vector3(p.x, p.y, 0))


func _put_down() -> void:
	rooms.wake = 0.0
	rooms.parts.Hand.visible = false
	rooms.parts.Hand.transform = _hand_rest
	for n: Node in [_slate, _dust]:
		if is_instance_valid(n):
			n.queue_free()


func _left() -> void:
	finished.emit(total() if marks.size() >= lines.size() else 0.0)


func _press(ev: InputEvent) -> bool:
	if ev is InputEventMouseMotion:
		if step == "cut":
			move(Vector2(ev.relative.x, -ev.relative.y) * BY_MOUSE)
		return true
	var press: bool = (ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT) \
		or (ev is InputEventKey and ev.physical_keycode in [KEY_SPACE, KEY_E, KEY_ENTER] and not ev.echo) \
		or (ev is InputEventJoypadButton and ev.button_index == JOY_BUTTON_A)
	if press and ev.is_pressed() and step == "done" and done_t > 0.9:
		_leave()
	return press


## Moves the point over the slate.
func move(by: Vector2) -> void:
	tip = (tip + by).clamp(-REACH, REACH)


# ------------------------------------------------------------------------- the work

func _begin(i: int) -> void:
	line = i
	along = 0.0
	cutting = false
	_true = 0.0
	_went = 0.0
	_cut = PackedVector2Array()
	guide = lines[i].pts[0]


## The place that far along a line.
static func at(pts: PackedVector2Array, far: float) -> Vector2:
	far = maxf(far, 0.0)
	for i in pts.size() - 1:
		var l := pts[i].distance_to(pts[i + 1])
		if far <= l:
			return pts[i].lerp(pts[i + 1], far / l)
		far -= l
	return pts[-1]


func _work(delta: float) -> void:
	if step == "done":
		done_t += delta
	elif step == "cut":
		var stick := Vector2(Input.get_joy_axis(0, JOY_AXIS_LEFT_X), -Input.get_joy_axis(0, JOY_AXIS_LEFT_Y))
		stick = Vector2.ZERO if stick.length() < 0.16 else stick
		for k: Array in [[KEY_A, Vector2.LEFT], [KEY_LEFT, Vector2.LEFT], [KEY_D, Vector2.RIGHT], [KEY_RIGHT, Vector2.RIGHT], [KEY_W, Vector2.DOWN], [KEY_UP, Vector2.DOWN], [KEY_S, Vector2.UP], [KEY_DOWN, Vector2.UP]]:
			if Input.is_physical_key_pressed(k[0]):
				stick += k[1]
		move(stick.limit_length(1.0) * BY_KEY * delta)
		var l: Dictionary = lines[line]
		if not cutting:
			if _view_t > 0.9 and tip.distance_to(guide) < ON * 1.3:
				cutting = true
				CombatSounds.play("block_metal", _here(), {"volume_db": -26.0, "pitch": 1.7})
		else:
			along += float(PACE[l.rune]) * delta
			guide = at(l.pts, along)
			# across the line counts in full, a little ahead or behind counts half
			var away := tip - guide
			var d := (at(l.pts, along + 0.004) - at(l.pts, along - 0.004)).normalized()
			var off := Vector2(away.dot(d) * 0.5, away.dot(Vector2(-d.y, d.x))).length() if d != Vector2.ZERO else away.length()
			_went += delta
			_true += delta * clampf(1.0 - (off - ON) / (OFF - ON), 0.0, 1.0)
			# the cut goes where the point is, as far as Vell lets it stray
			_cut.append(guide + (tip - guide).limit_length(OFF * 0.6))
			_grind -= delta
			if _grind <= 0.0:
				_grind = 0.16
				Sfx.play(self, "grind", _rng.randf_range(1.25, 1.5) if off < OFF else 0.9, -15.0)
			if along >= float(l.long):
				_done_line()
		_draw_cut()
	_pose(delta)


func _here() -> Vector3:
	return _slate.to_global(Vector3(tip.x, tip.y, 0))


func _done_line() -> void:
	var s := _true / maxf(_went, 0.01)
	marks.append(s)
	scores.append(s)
	lines[line].cut = _cut.duplicate()
	judge = "Clean" if s >= 0.85 else ("Good" if s >= 0.6 else ("Crooked" if s >= 0.3 else "Astray"))
	judge_t = 0.0
	var last := line == lines.size() - 1
	if last or lines[line + 1].rune != lines[line].rune:      # a whole rune: it wakes
		Sfx.play(self, "chime", [0.84, 1.0, 1.26][lines[line].rune], -13.0)
		rooms.wake = (int(lines[line].rune) + 1) / 3.0
	if last:
		step = "done"
		done_t = 0.0
		cutting = false
		told = Charm.settle(total())
		var c: Vector3 = rooms.spots.slab[0]
		_look(c + Vector3(-0.16, 0.42, 0.62), c + Vector3(0.0, 0.03, -0.05))
	else:
		_begin(line + 1)


func _draw_cut() -> void:
	var groove := SurfaceTool.new()
	groove.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lit := SurfaceTool.new()
	lit.begin(Mesh.PRIMITIVE_TRIANGLES)
	var any := false
	for i in line + 1:
		var pts: PackedVector2Array = lines[i].get("cut", PackedVector2Array())
		if pts.is_empty() and i == line:
			pts = _cut
		if pts.size() < 2:
			continue
		any = true
		_ribbon(groove, pts, 0.0068, Color(0.045, 0.055, 0.08, 0.95))      # the far wall in shadow, the near one catching the lamps
		_ribbon(groove, pts, 0.0016, Color(0.52, 0.55, 0.60, 0.75), 0.0062)
		var whole: bool = step == "done" or lines[i].rune != lines[line].rune
		var c := Color(0.22, 0.46, 1.0) * (0.95 if whole else 0.42)
		_ribbon(lit, pts, 0.0024, c, 0.0, Color(0, 0, 0, 0) if whole or i < line else c * 0.8)
		_ribbon(lit, pts, 0.0095, c * (0.24 if whole else 0.10))
	if any:
		_groove.mesh = groove.commit()
		_glow.mesh = lit.commit()


## The hand, the light and the chips, as they are now.
func _pose(delta: float) -> void:
	if not is_instance_valid(_slate):
		return
	_lift = move_toward(_lift, 0.0 if cutting else 1.0, delta * 7.0)
	var b := _slate.transform.basis
	var shake := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), 0) * (0.0005 if cutting else 0.0)
	var over := b * (Vector3(tip.x, tip.y, 0.018 * _lift) + shake)
	if step == "done":
		over += b * Vector3(0.30, -0.18, 0.12) * smoothstep(0.0, 0.8, done_t)
		_draw_cut() if done_t <= delta * 1.5 else null
	_place("Hand", Transform3D(_hand_rest.basis, _hand_rest.origin + over))
	_spark.position = Vector3(guide.x, guide.y, 0.004)
	_spark.visible = step == "cut"
	_spark.scale = Vector3.ONE * (1.0 + 0.16 * sin(judge_t * 9.0) + (0.0 if cutting else 0.35))
	_dust.emitting = cutting
	_dust.position = (rooms.spots.slab[0] as Vector3) + b * Vector3(tip.x, tip.y, 0.003)
