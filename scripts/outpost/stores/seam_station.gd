extends "res://scripts/outpost/stores/slab_station.gd"
## Sewing a strap in the clamp at Needle & Hem. The awl opens the next hole by itself; hold the
## button and the thread is drawn through, let go when the stitch lies snug: too soon and it
## stays a loop, too late and the leather puckers. Each thread runs at its own pace.
## What it's good for: strap_gift.gd.

const Hud := preload("res://scripts/outpost/stores/seam_hud.gd")
const Gift := preload("res://scripts/outpost/stores/strap_gift.gd")
const STITCHES := 9
const FROM := -0.212            # the first hole, metres from the strap's middle
const TO := 0.200
const SNUG := 0.10              # slack this small is as it should be
const LOOSE := 0.42             # this much left: no stitch at all
const TIGHT := -0.32            # here the leather gives
const PACE := [0.62, 0.70, 0.66, 0.92, 0.74, 1.05, 0.80, 1.15, 0.95]      # slack drawn in a second
const LOOP := 0.052             # how high a whole loose thread stands
const THREAD := Color(0.86, 0.76, 0.54)

signal finished(score: float)

var stitch := 0
var slack := 1.0                # 1: the thread lies loose, 0: snug, below: too tight
var pulling := false
var left: Array[float] = []     # the slack each stitch was left with
var told := ""
var _step_t := 0.0
var _holes: MeshInstance3D
var _shadow: MeshInstance3D
var _seam: MeshInstance3D
var _hand_rest := Transform3D()
var _rng := RandomNumberGenerator.new()


func setup(p_rooms: Node3D, p_player: Node) -> void:
	name = "SeamStation"
	_hud = Hud.new()
	super(p_rooms, p_player)
	_rng.randomize()


## Where one stands to begin.
func spot() -> Vector3:
	var s: Vector3 = rooms.spots.slab[0]
	return rooms.to_global(Vector3(s.x, 0.1, s.z + 0.95))


## The holes run along the strap in a slow wave.
func hole(i: int) -> Vector2:
	var t := float(i) / STITCHES
	return Vector2(lerpf(FROM, TO, t), 0.020 * sin(t * TAU))


func sew() -> float:
	if is_open:
		return 0.0
	told = ""
	done_t = 0.0
	left.clear()
	_enter(50.0)
	_lay_out()
	var s: Vector3 = rooms.spots.slab[0]
	_look(s + Vector3(0.0, 0.44, 0.42), s + Vector3(0.0, 0.004, 0.0))
	_begin(0)
	return await finished


func _lay_out() -> void:
	_hand_rest = rooms.parts.Hand.transform
	rooms.parts.Hand.visible = true
	_lay_slab()
	_holes = _sheet(Color.WHITE, false, 0.0012)
	_shadow = _sheet(Color.WHITE, false, 0.0016)
	_seam = _sheet(Color.WHITE, false, 0.0026)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in STITCHES + 1:
		var h := hole(i)
		for ring: Array in [[0.0050, Color(0.12, 0.07, 0.04, 0.55)], [0.0026, Color(0.03, 0.02, 0.015, 1.0)]]:
			for j in 12:
				for c: Array in [[0.0, 0.0], [j / 12.0 * TAU, 1.0], [(j + 1) / 12.0 * TAU, 1.0]]:
					st.set_color(ring[1])
					st.add_vertex(Vector3(h.x + cos(c[0]) * ring[0] * c[1], h.y + sin(c[0]) * ring[0] * c[1], 0))
	_holes.mesh = st.commit()
	_draw_seam()


func _put_down() -> void:
	rooms.parts.Hand.visible = false
	rooms.parts.Hand.transform = _hand_rest
	if is_instance_valid(_slate):
		_slate.queue_free()


func _left() -> void:
	finished.emit(total() if scores.size() >= STITCHES else 0.0)


# ------------------------------------------------------------------------- the work

func _begin(i: int) -> void:
	stitch = i
	slack = 1.0
	pulling = false
	step = "prick"
	_step_t = 0.0


func _press(ev: InputEvent) -> bool:
	var mine: bool = (ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT) \
		or (ev is InputEventKey and ev.physical_keycode in [KEY_SPACE, KEY_E, KEY_ENTER] and not ev.echo) \
		or (ev is InputEventJoypadButton and ev.button_index == JOY_BUTTON_A)
	if mine and ev.is_pressed():
		if step == "done" and done_t > 0.9:
			_leave()
		else:
			take()
	elif mine:
		let_go()
	return mine


## Takes hold of the thread.
func take() -> void:
	if step == "draw" and not pulling:
		pulling = true
		Sfx.play(self, "grind", _rng.randf_range(1.9, 2.1), -26.0)


func let_go() -> void:
	if step != "draw" or not pulling:
		return
	pulling = false
	var s := clampf(1.0 - (absf(slack) - SNUG) / ((LOOSE if slack > 0.0 else -TIGHT) - SNUG), 0.0, 1.0)
	scores.append(s)
	left.append(clampf(slack, TIGHT, 1.0))
	judge = "Clean" if s >= 0.85 else ("Good" if s >= 0.6 else ("Too loose" if slack > 0.0 else "Too tight"))
	judge_t = 0.0
	CombatSounds.play("block_metal", _slate.global_position, {"volume_db": -30.0, "pitch": 0.6 if slack < -SNUG else 1.3})
	if stitch == STITCHES - 1:
		step = "done"
		done_t = 0.0
		told = Gift.settle(total())
		Sfx.play(self, "chime", 1.0, -13.0)
		var c: Vector3 = rooms.spots.slab[0]
		_look(c + Vector3(-0.10, 0.36, 0.44), c + Vector3(0.0, 0.01, 0.0))
	else:
		_begin(stitch + 1)
	_draw_seam()


func _work(delta: float) -> void:
	_step_t += delta
	if step == "done":
		done_t += delta
	elif step == "prick" and _step_t > 0.42 and _view_t > 0.9:
		step = "draw"
		_step_t = 0.0
		CombatSounds.play("block_metal", _slate.global_position, {"volume_db": -32.0, "pitch": 1.8})
	elif step == "draw" and pulling:
		slack -= float(PACE[stitch]) * delta
		if slack <= TIGHT:
			let_go()
	if step == "draw":
		_draw_seam()
	_pose(delta)


## One stitch from hole to hole: a loop as long as it is loose, a dent when it is too tight.
func _thread(lit: SurfaceTool, dark: SurfaceTool, i: int, loose: float) -> void:
	var a := hole(i)
	var b := hole(i + 1)
	var pts := PackedVector2Array()
	var up := (b - a).orthogonal().normalized() * -1.0
	var along := (b - a) * 0.10      # each stitch stands by itself, aslant over the edge it holds
	a += along - up * 0.0026
	b += up * 0.0026 - along
	for e: Vector2 in [a, b]:        # where it sinks into the hide
		_ribbon(dark, PackedVector2Array([e - along * 0.8, e + along * 0.8]), 0.0044, Color(0.05, 0.03, 0.02, 0.55))
	for q in 15:
		var t := q / 14.0
		var bow := maxf(loose, 0.0) * LOOP * 4.0 * t * (1.0 - t)
		pts.append(a.lerp(b, t) + up * bow + (b - a).normalized() * maxf(loose, 0.0) * 0.010 * sin(t * TAU))
	var low := PackedVector2Array()
	for p in pts:
		low.append(p + Vector2(0.0014, -0.0022 - maxf(loose, 0.0) * 0.004))
	if loose < -SNUG:      # the hide drawn up on both sides
		var deep := clampf((loose + SNUG) / (TIGHT + SNUG), 0.0, 1.0)
		_ribbon(dark, PackedVector2Array([a, b]), 0.012, Color(0.07, 0.035, 0.02, 0.45 * deep))
		for s: float in [-1.0, 1.0]:
			for e: float in [0.25, 0.5, 0.75]:
				var m := a.lerp(b, e)
				_ribbon(dark, PackedVector2Array([m + up * s * 0.004, m + up * s * (0.020 + 0.006 * sin(e * 9.0)) + (b - a) * 0.08]), 0.0012, Color(0.05, 0.025, 0.015, 0.7 * deep))
	_ribbon(dark, low, 0.0032, Color(0.05, 0.03, 0.02, 0.6))
	_ribbon(lit, pts, 0.0031, THREAD * Color(0.62, 0.58, 0.52))
	_ribbon(lit, pts, 0.0014, THREAD, 0.0008)
	for q in range(1, 14):      # the twist in it
		var d := (pts[q + 1] - pts[q - 1]).normalized()
		_ribbon(lit, PackedVector2Array([pts[q] - d * 0.0012 - d.orthogonal() * 0.0024, pts[q] + d * 0.0012 + d.orthogonal() * 0.0024]), 0.0004, THREAD * Color(0.42, 0.38, 0.32))


func _draw_seam() -> void:
	var lit := SurfaceTool.new()
	lit.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dark := SurfaceTool.new()
	dark.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in left.size():
		_thread(lit, dark, i, left[i] * (0.8 if left[i] > SNUG else 1.0) if absf(left[i]) > SNUG else 0.0)
	if step == "draw":
		_thread(lit, dark, stitch, slack)
		var h := hole(stitch + 1)      # the end of it, in the hand
		var tip := _tip()
		_ribbon(lit, PackedVector2Array([h, h.lerp(tip, 0.5) + Vector2(0, -0.012 * maxf(slack, 0.0)), tip]), 0.0016, THREAD * Color(0.9, 0.88, 0.85))
	if left.size() > 0 or step == "draw":
		_seam.mesh = lit.commit()
		_shadow.mesh = dark.commit()


## Where the hand has drawn the thread to, on the strap's plane.
func _tip() -> Vector2:
	return hole(stitch + 1) + Vector2(0.115, -0.030) * (1.0 - slack)


func _pose(_delta: float) -> void:
	if not is_instance_valid(_slate):
		return
	var b := _slate.transform.basis
	var at := Vector3.ZERO
	if step == "prick":
		var from := hole(stitch) + (Vector2(0.115, -0.030) if stitch > 0 else Vector2(0.14, -0.05))
		var t := clampf(_step_t / 0.42, 0.0, 1.0)
		var p := from.lerp(hole(stitch + 1), smoothstep(0.0, 0.75, t))
		at = Vector3(p.x, p.y, 0.030 * sin(minf(t / 0.75, 1.0) * PI) + (0.012 * (1.0 - smoothstep(0.75, 1.0, t))))
	elif step == "draw":
		var p := _tip()
		at = Vector3(p.x, p.y, 0.004 + 0.030 * (1.0 - slack))
	else:
		var p := hole(STITCHES)
		at = Vector3(p.x + 0.115, p.y - 0.03, 0.03) + Vector3(0.26, -0.18, 0.12) * smoothstep(0.0, 0.8, done_t)
	_place("Hand", Transform3D(_hand_rest.basis, _hand_rest.origin + b * at))
