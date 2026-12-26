extends Wonder
## The Held Breath: lightning that struck an old oak and has not finished. It
## stands there, day and night, a crack of light from the ground to the clouds,
## with no sound at all. Touch it and the storm catches up.

const TALL := 210.0

var _mat: ShaderMaterial
var _halo: ShaderMaterial
var _bolt := Node3D.new()
var _light: OmniLight3D
var _rims: Array[OmniLight3D] = []
var _struck := -1.0
var _hum := 0.0


func build() -> void:
	_mat = look("bolt", "wonder_bolt")
	_halo = look("bolt_halo", "wonder_bolt_halo")
	add_child(_bolt)
	var core := SurfaceTool.new()
	var glow := SurfaceTool.new()
	core.begin(Mesh.PRIMITIVE_TRIANGLES)
	glow.begin(Mesh.PRIMITIVE_TRIANGLES)
	var main := _crooked(Vector3(0, 0.15, 0), Vector3(14, TALL, -9), 46, 4.4)
	main[1] = Vector3(0.12, 4.4, -0.08)              # up through the split before it wanders
	var fine := _fray(main)
	await breathe()
	_tube(core, fine, 0.060, 0.085, 6, 0.55)
	await breathe()
	_tube(glow, fine, 0.42, 0.75, 10)
	await breathe()
	for i in 13:                                     # hair-thin forks, thickest low down
		var from := fine[rng.randi_range(3, 60)]
		var a := rng.randf() * TAU
		var l := rng.randf_range(0.7, 3.4) * (0.5 + from.y * 0.05)
		var fork := _crooked(from, from + Vector3(cos(a), rng.randf_range(-0.9, 0.5), sin(a)) * l, 5 + int(l * 2.0), 0.24)
		_tube(core, fork, 0.024, 0.003, 4, 0.4)
		_tube(glow, fork, 0.16, 0.03, 6)
		await breathe()
	for i in 11:
		var at := rng.randi_range(9, 42)
		var p: Vector3 = main[at]
		var a := rng.randf() * TAU
		var l := rng.randf_range(12.0, 42.0) * (0.45 + p.y / TALL)
		var side := _crooked(p, p + Vector3(cos(a) * l, -l * rng.randf_range(0.35, 0.95), sin(a) * l), int(6 + l * 0.35), 1.9)
		_tube(core, side, 0.055, 0.012, 5)
		_tube(glow, side, 0.55, 0.10, 6)
		await breathe()
		if l > 20.0:
			var q: Vector3 = side[side.size() / 2]
			var twig := _crooked(q, q + Vector3(cos(a + 1.0), -0.6, sin(a + 1.0)) * l * 0.4, 7, 1.1)
			_tube(core, twig, 0.045, 0.008, 4)
			_tube(glow, twig, 0.30, 0.06, 5)
		await breathe()
	# And over the ground, a few steps each way.
	for i in 6:
		var a := TAU * i / 6.0 + rng.randf_range(-0.4, 0.4)
		var l := rng.randf_range(1.6, 3.6)
		var pts := _crooked(Vector3(0, 0.3, 0), Vector3(cos(a) * l, 0, sin(a) * l), 9, 0.35)
		for k in range(2, pts.size()):
			pts[k].y = g(pts[k].x, pts[k].z) + 0.04
		_tube(core, pts, 0.030, 0.006, 5)
		_tube(glow, pts, 0.16, 0.04, 6)
	for pair: Array in [[core, _mat, "Core"], [glow, _halo, "Halo"]]:
		var mi := MeshInstance3D.new()
		mi.name = pair[2]
		mi.mesh = (pair[0] as SurfaceTool).commit()
		mi.material_override = pair[1]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_bolt.add_child(mi)
		await breathe()
	_light = lamp(Vector3(0, 2.6, 0), Color(0.62, 0.74, 1.0), 1.0, 17.0)
	_light.distance_fade_begin = 300.0
	for s: float in [-1.0, 1.0]:                     # and on the outside of the wood
		_rims.append(lamp(Vector3(s * 0.7, 1.9, s * 2.3), Color(0.50, 0.66, 1.0), 0.0, 8.0))
	await breathe()
	_oak()
	use_spot(Vector3(0, 1.1, 0), 2.9, func() -> String: return "Touch it" if _struck < 0.0 else "", _strike)
	chest(Vector3(4.3, g(4.3, 3.4), 3.4), 2, 0.9)


func _crooked(a: Vector3, b: Vector3, n: int, amount: float) -> PackedVector3Array:
	var out := PackedVector3Array([a])
	var off := Vector3.ZERO
	for i in range(1, n + 1):
		var t := float(i) / n
		off = off * 0.62 + Vector3(rng.randfn(), rng.randfn() * 0.35, rng.randfn()) * amount * 0.55
		out.append(a.lerp(b, t) + off * (1.0 if i < n else 0.0) * minf(t * 6.0, 1.0))
	return out


## Halves every stretch again and again, kinking it each time, down to half a
## metre near the ground and coarser with height.
func _fray(pts: PackedVector3Array) -> PackedVector3Array:
	var out := pts
	for pass_ in 4:
		var next := PackedVector3Array([out[0]])
		for i in range(1, out.size()):
			var a := out[i - 1]
			var b := out[i]
			var l := a.distance_to(b)
			if l > 0.5 + maxf(a.y - 5.0, 0.0) * 0.045:
				next.append((a + b) * 0.5 + Vector3(rng.randfn(), rng.randfn() * 0.4, rng.randfn()) * l * 0.115)
			next.append(b)
		out = next
	return out


func _tube(st: SurfaceTool, pts: PackedVector3Array, r0: float, r1: float, sides: int, uneven := 0.0) -> void:
	var rings: Array = []
	for i in pts.size():
		var d := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var x := d.cross(Vector3(0.3, 0.1, 1.0)).normalized()
		var y := d.cross(x)
		var r := lerpf(r0, r1, float(i) / (pts.size() - 1)) * (1.0 + uneven * rng.randf_range(-1.0, 1.0))
		var ring: Array = []
		for k in sides:
			var a := TAU * k / sides
			ring.append([pts[i] + (x * cos(a) + y * sin(a)) * r, x * cos(a) + y * sin(a)])
		rings.append(ring)
	for i in pts.size() - 1:
		for k in sides:
			var q := [rings[i][k], rings[i + 1][k], rings[i + 1][(k + 1) % sides], rings[i][(k + 1) % sides]]
			for j: int in [0, 1, 2, 0, 2, 3]:
				st.set_normal(q[j][1])
				st.add_vertex(q[j][0])


## The oak it struck: two halves of a trunk, thrown open and burnt black.
func _oak() -> void:
	var char_ := look("char", "wonder_ware", {"base": Color(0.060, 0.055, 0.052), "deep": Color(0.008, 0.007, 0.007), "high": Color(0.27, 0.255, 0.24), "spot": Color(0.13, 0.085, 0.055), "spots": 0.5, "grain": Vector3(15.0, 2.2, 15.0), "grain_amount": 0.7, "gloss": 0.34})
	var at := Transform3D(Basis(), Vector3(0, g(0, 0) - 0.05, 0))
	sculpt("split_oak", char_, at, null, 500.0)
	solid("split_oak", at)
	for i in 4:                              # limbs flung wide
		var a := rng.randf() * TAU
		var p := Vector3(cos(a), 0, sin(a)) * rng.randf_range(3.6, 7.5)
		var q := p + Vector3(cos(a + 1.3), 0, sin(a + 1.3)) * rng.randf_range(1.2, 2.6)
		p.y = g(p.x, p.z) + 0.10
		q.y = g(q.x, q.z) + 0.12
		tm.tube([p, p.lerp(q, 0.5) + Vector3(0, 0.10, 0), q], [0.13, 0.10, 0.03], "log", 7)
	commit("Limbs", null, 160.0).material_override = look("char_limb", "wonder_ware", {"base": Color(0.055, 0.050, 0.048), "deep": Color(0.012, 0.011, 0.011), "high": Color(0.24, 0.23, 0.22), "spot": Color(0.15, 0.10, 0.065), "spots": 0.45, "grain": Vector3(15.0, 15.0, 15.0), "grain_amount": 0.8, "gloss": 0.30, "baked": 0.0})


func _strike() -> void:
	_struck = 0.0
	sound("thunder", Vector3(0, 6, 0), 5.0, 1.0, 900.0)
	shake(0.9, 60.0)


func tick(delta: float, d: float) -> void:
	var t := Time.get_ticks_msec() * 0.001
	var power := 0.92 + 0.08 * sin(t * 1.7) * sin(t * 0.61)
	if _struck >= 0.0:
		var was := _struck
		_struck += delta
		power = 9.0 * exp(-_struck * 7.0) + (3.0 if _struck > 0.16 and _struck < 0.24 else 0.0)
		_bolt.visible = _struck < 0.55
		if was < 3.0 and _struck >= 3.0 and not keepsake(&"wonder_fulgurite"):
			say("The sky is quiet again.", 4.0)
	_mat.set_shader_parameter("power", power)
	_halo.set_shader_parameter("power", power * lerpf(0.35, 1.0, night()))
	_light.light_energy = power * lerpf(1.0, 5.0, night()) * (0.93 + 0.07 * sin(t * 23.0) * sin(t * 9.1))
	for l in _rims:
		l.light_energy = _light.light_energy * 0.45
	_light.omni_range = 15.0 if _struck < 0.0 else 90.0
	_hum -= delta
	if _hum < 0.0 and _struck < 0.0 and d < 40.0:
		_hum = 5.2
		sound("bolt_hum", Vector3(0, 2.5, 0), -11.0, 1.0, 34.0)


## It is back when you come again. It has still not finished.
func rest() -> void:
	_struck = -1.0
	_bolt.visible = true
