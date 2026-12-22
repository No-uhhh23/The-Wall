extends Wonder
## The Procession: some nights a line of lanterns goes along a far trail, at the
## height of a hand, swaying as if carried. Nobody carries them, but the grass
## bends. Stand by the way and they pass you. Step in among them and they go
## out, one after another. The last one is set down for you.

const COUNT := 11
const GAP := 3.1
const PACE := 1.15

var _lan: Array = []                  # {node, flame, on, swing}
var _lights: Array = []
var _route := PackedVector2Array()
var _along := 0.0
var _out := false
var _rest_t := 25.0
var _t := 0.0
var _snuff := -1.0
var _chant := 2.0
var _left: SecretSpot
var _from_back := false           # which end you came upon


func build() -> void:
	var iron := look("ship_iron", "wonder_ware", {"base": Color(0.13, 0.12, 0.115), "deep": Color(0.04, 0.03, 0.03), "high": Color(0.30, 0.27, 0.23), "spot": Color(0.22, 0.11, 0.06), "spots": 0.6, "grain": Vector3.ONE * 40.0, "gloss": 0.35, "metal": 0.3})
	for i in COUNT:
		var n := Node3D.new()
		add_child(n)
		var body := Node3D.new()
		n.add_child(body)
		sculpt("lantern", iron, Transform3D(Basis(), Vector3(0, -0.36, 0)), body, 120.0)
		var f := _candle_flame(body, Vector3(0, -0.325, 0), 1.0)
		var glow := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(0.9, 0.9)
		glow.mesh = q
		glow.material_override = look("lantern_glow", "wonder_glow")
		glow.position = Vector3(0, -0.27, 0)
		glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.add_child(glow)
		_lan.append({"node": n, "body": body, "flame": f, "glow": glow, "on": 0.0, "phase": rng.randf() * TAU, "side": rng.randf_range(-0.28, 0.28)})
		var feet := Node3D.new()
		feet.position.y = -1.2
		feet.add_to_group(&"unseen_feet")               # the grass gives way to somebody
		n.add_child(feet)
		if i % 2 == 0:
			var l := lamp(Vector3(0, -0.2, 0), Color(1.0, 0.60, 0.27), 0.0, 6.5, body)
			l.distance_fade_begin = 70.0
			_lights.append([l, i])
		if i % 4 == 0:
			await breathe()
	visible = false


## A stretch of trail far enough off to wonder about, near enough to see.
func appear(near := 40.0, far := 170.0) -> bool:
	var p := Vector2(player.global_position.x, player.global_position.z)
	var best := PackedVector2Array()
	var pick := INF
	if beyond.get("trails") != null:
		for e: Dictionary in beyond.trails.edges:
			var pts: PackedVector2Array = e.pts
			if pts.size() < 8:
				continue
			for i in range(3, pts.size() - 3, 4):
				var d := pts[i].distance_to(p)
				if d > near and d < far and absf(d - 70.0) + rng.randf() * 30.0 < pick:
					var y: float = gen.height_at(pts[i].x, pts[i].y)
					var eye := player.global_position.y + 1.7
					var clear := true
					for k in range(1, 30):
						var o := p.lerp(pts[i], k / 30.0)
						if gen.height_at(o.x, o.y) + 0.45 > lerpf(eye, y + 1.2, k / 30.0):
							clear = false
							break
					if clear:
						pick = absf(d - 70.0)
						var from := maxi(i - 9, 0)
						best = pts.slice(from, mini(from + 40, pts.size()))
	else:
		best = PackedVector2Array([p + Vector2(-40, -26), p + Vector2(0, -20), p + Vector2(60, -30)])
	if best.size() < 2:
		return false
	if rng.randf() < 0.5:
		best.reverse()
	_route = best
	_along = COUNT * GAP * 0.4
	_t = 0.0
	_snuff = -1.0
	_out = true
	visible = true
	return true


func _on_route(s: float) -> Array:
	for i in _route.size() - 1:
		var l := _route[i].distance_to(_route[i + 1])
		if s <= l or i == _route.size() - 2:
			return [_route[i].lerp(_route[i + 1], clampf(s / maxf(l, 0.01), 0.0, 1.0)), (_route[i + 1] - _route[i]).normalized(), s > l]
		s -= l
	return [_route[0], Vector2.RIGHT, true]


func tick(delta: float, _d: float) -> void:
	if not _out:
		_rest_t -= delta
		if _rest_t < 0.0 and night() > 0.55:
			_rest_t = 20.0 if not appear() else rng.randf_range(260.0, 520.0)
		return
	_t += delta
	var p := player.global_position
	global_position = Vector3.ZERO
	var nearest := 1e9
	var walking := _snuff < 0.0
	if walking:
		_along += PACE * delta
	var lit := 0
	var ended := false
	for i in COUNT:
		var l: Dictionary = _lan[i]
		var s := _along - i * GAP
		var r := _on_route(maxf(s, 0.0))
		ended = ended or (i == 0 and r[2])
		var at: Vector2 = r[0] + (r[1] as Vector2).orthogonal() * float(l.side)
		var y: float = gen.height_at(at.x, at.y) + 1.22 + absf(sin(_t * 3.3 + l.phase)) * 0.045
		var n: Node3D = l.node
		if l.get("down", false):
			y = gen.height_at(at.x, at.y) + 0.37
		n.position = Vector3(at.x, y, at.y)
		n.rotation.y = atan2(-(r[1] as Vector2).x, -(r[1] as Vector2).y)
		(l.body as Node3D).rotation = Vector3(sin(_t * 3.3 + l.phase) * 0.13, 0, cos(_t * 1.65 + l.phase) * 0.10) if walking else (l.body as Node3D).rotation.lerp(Vector3.ZERO, clampf(delta * 2.0, 0.0, 1.0))
		var want := 1.0 if s > 0.0 and night() > 0.35 and not ended else 0.0
		if _snuff >= 0.0 and _snuff > (COUNT - 1 - i if _from_back else i) * 0.42 + 0.3 and not l.get("down", false):
			want = 0.0
			if l.on > 0.9:
				sound("snuff", n.position, -8.0, rng.randf_range(0.9, 1.15), 40.0)
				l.on = 0.89
		l.on = move_toward(l.on, want, delta * (5.0 if _snuff >= 0.0 else 0.5))
		lit += int(l.on > 0.02)
		(l.flame as Node3D).visible = l.on > 0.3
		(l.glow as Node3D).visible = l.on > 0.02
		(l.glow as Node3D).scale = Vector3.ONE * maxf(l.on, 0.01) * (0.95 + 0.06 * sin(_t * 9.0 + l.phase))
		n.visible = l.on > 0.02
		nearest = minf(nearest, n.position.distance_to(p))
	for q: Array in _lights:
		(q[0] as OmniLight3D).light_energy = float(_lan[q[1]].on) * 3.2
	_chant -= delta
	if _chant < 0.0 and walking and nearest < 170.0:
		_chant = rng.randf_range(7.0, 11.0)
		sound("procession", (_lan[COUNT / 2].node as Node3D).position, -5.0, rng.randf_range(0.94, 1.04), 190.0)
	if nearest < 210.0 and in_view((_lan[COUNT / 2].node as Node3D).position, 12.0) and _t > 5.0:
		(get_parent() as Wonders).found(self)
	if walking and nearest < 5.5:
		_snuff = 0.0
		var tail := clampi(int(_along / GAP), 0, COUNT - 1)      # the hindmost that has set out yet
		_from_back = (_lan[0].node as Node3D).position.distance_to(p) > (_lan[tail].node as Node3D).position.distance_to(p)
		var last: Dictionary = _lan[0 if _from_back else tail]
		last["down"] = true
		var at: Vector3 = (last.node as Node3D).position
		_left = use_spot(at + Vector3(0, 0.1, 0), 2.6, func() -> String: return "Take the lantern" if _snuff > 4.0 and _left != null else "", _take)
		_left.position = Vector3(at.x, gen.height_at(at.x, at.z) + 0.3, at.z)
	if _snuff >= 0.0:
		_snuff += delta
	if (_t > 14.0 and lit == 0) or _snuff > 150.0:
		_end()


func _take() -> void:
	keepsake(&"wonder_lantern")
	sound("snuff", _left.position, -4.0, 0.8, 30.0)
	_end()


func _end() -> void:
	_out = false
	visible = false
	if _left:
		_left.queue_free()
		_left = null
	for l: Dictionary in _lan:
		l.erase("down")
		l.on = 0.0


func rest() -> void:
	_end()
