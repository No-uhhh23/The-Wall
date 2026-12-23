extends SmallWonder
## An old lantern on a crooked post. By day it is only that. After dark its light gets
## down, and would like you to come and see something.

var _light: OmniLight3D
var _flame: MeshInstance3D
var _halo: MeshInstance3D
var _lamp := Vector3.ZERO
var _goal := Vector3.ZERO
var _way := 0.0                       # how far along
var _out := false
var _shown := false
var _hum := 0.0


func build() -> void:
	var y := g(0, 0)
	sculpt("crook", ware("bark", BARK), Transform3D(Basis(), Vector3(0, y, 0)), null, 180.0)
	_lamp = Vector3(0.70, y + 1.90, 0)
	sculpt("lantern", ware("iron", IRON), Transform3D(Basis(), _lamp), null, 120.0)
	var c := CylinderShape3D.new()
	c.radius = 0.09
	c.height = 2.2
	body_of(c, Transform3D(Basis(), Vector3(0, y + 1.1, 0)))
	await boulders([[-0.35, 0.25, 0.24], [0.3, -0.28, 0.17]])
	var best := -1.0
	for i in 16:                                              # somewhere off in the dark, never by the road
		var a := TAU * i / 16.0
		var r := 30.0 + 6.0 * (i % 3)
		var q := Vector3(cos(a) * r, 0, sin(a) * r)
		var steep := 0.0
		for k in 8:
			steep = maxf(steep, absf(g(q.x * k / 8.0, q.z * k / 8.0) - g(q.x * (k + 1) / 8.0, q.z * (k + 1) / 8.0)))
		var score := q.z / r - steep * 0.5 + rng.randf() * 0.2
		if g(q.x, q.z) + global_position.y > 1.0 and (score > best or _goal == Vector3.ZERO):
			best = score
			_goal = on(q.x, q.z)
	_flame = _candle_flame(self, _lamp + Vector3(0, 0.05, 0), 1.6)
	_halo = MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(1.1, 1.1)
	_halo.mesh = quad
	_halo.material_override = look("small_halo", "wonder_halo")
	_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_halo)
	_light = lamp(_lamp, Color(1.0, 0.74, 0.40), 0.0, 7.0)
	find(mine(["jar", "sack", "scrolls", "bowl"]), on(0.35, 0.45), 0.4, true)


func tick(delta: float, d: float) -> void:
	var dark := smoothstep(0.35, 0.7, night())
	var t := Time.get_ticks_msec() * 0.001
	var p := you()
	var home := _lamp + Vector3(0, 0.09, 0)
	var length := Vector2(_goal.x, _goal.z).length()
	var at := home
	if dark > 0.5 and d < 9.0 and not _out:
		_out = true
		_way = 0.0
	if _out:
		var here := Vector3(_goal.x, 0, _goal.z) * (_way / length)
		var gap := far_enough(p, here.x, here.z)
		if gap < 6.5 and _way < length:                    # it waits for you
			_way = minf(_way + delta * (4.2 if gap < 4.0 else 2.2), length)
		here = Vector3(_goal.x, 0, _goal.z) * (_way / length)
		at = on(here.x, here.z, 1.1 + 0.16 * sin(t * 2.1)) + Vector3(sin(t * 1.3), 0, cos(t * 1.7)) * 0.25
		at = home.lerp(at, smoothstep(0.0, 1.5, _way)) if _way < 1.5 else at
		_hum -= delta
		if _hum < 0.0 and gap > 5.0 and _way < length:
			_hum = rng.randf_range(3.0, 5.0)
			sound("chime", at, -8.0, 1.5, 40.0)
		if _way >= length and not _shown:
			_shown = true
			if not today("paid"):
				done_today("paid")
				find(mine(["strongbox", "purse", "strongbox", "stone"]), _goal, 0.5)
			sound("chime_answer", _goal, -10.0, 2.0, 40.0)
			say(mine(["It hangs there, pleased with itself.", "It stops, and bobs, like somebody pointing.", "Here. It wanted you to have this.", "It goes out. No. It is behind you."]), 4.5)
	_flame.visible = dark > 0.05
	_halo.visible = _flame.visible
	_flame.position = at - Vector3(0, 0.04, 0)
	_halo.position = at
	_light.position = at
	_light.light_energy = dark * (1.5 + 0.2 * sin(t * 7.0))


func rest() -> void:
	_out = false
	_way = 0.0
	_shown = false
