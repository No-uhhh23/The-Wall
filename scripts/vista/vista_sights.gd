extends Node3D
## Small things worth finding through a spyglass, far below the cliff: a beacon
## somebody still keeps lit, a ship on a lake no road leads to, and a wyrm
## turning over the crystals. Built at the first look (VistaFront.open), only
## there while a lens is.

const SHADER := preload("res://scenes/vista/materials/vista_thing.gdshader")

var _front: Node3D
var _spots: Array = []
var _wyrm: MeshInstance3D
var _wyrm_at := Vector3.ZERO
var _ship: MeshInstance3D
var _ship_at := Vector3.ZERO
var _fire: Vector3
var _mat: ShaderMaterial


func build(front: Node3D) -> void:
	_front = front
	_mat = front.vista._material(SHADER, {"band_softness": 0.15, "rim_strength": 0.0})
	_build_tower()
	_build_ship()
	_build_wyrm()


func spots() -> Array:
	var out := _spots.duplicate()
	if _wyrm:
		out.append({"name": "A wyrm, turning over the crystals", "at": _wyrm.global_position})
	if _ship:
		out.append({"name": "A ship, where no road goes", "at": _ship.global_position + Vector3(0, 25, 0)})
	return out


func _process(_delta: float) -> void:
	if not is_visible_in_tree():
		return
	var t := Time.get_ticks_msec() * 0.001
	if _wyrm:
		var a := t * 0.055
		var p := func(b: float) -> Vector3:
			return _wyrm_at + Vector3(cos(b) * 420.0, 60.0 * sin(b * 1.7), sin(b) * 300.0)
		var here: Vector3 = p.call(a)
		var fwd: Vector3 = (p.call(a + 0.02) - here).normalized()
		var b := Basis.looking_at(-fwd, Vector3.UP)
		_wyrm.transform = Transform3D(b * Basis(Vector3.BACK, 0.35), here)
	if _ship:
		var a := t * 0.012
		_ship.position = _ship_at + Vector3(cos(a) * 60.0, 0, sin(a) * 60.0)
		_ship.basis = Basis(Vector3.UP, -a) * Basis(Vector3.BACK, sin(t * 0.7) * 0.025)


func _put(nm: String, st: SurfaceTool, at: Vector3) -> MeshInstance3D:
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = st.commit()
	mi.material_override = _mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = at
	add_child(mi)
	return mi


func _begin() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


static func _dir(bearing_deg: float, r: float) -> Vector2:      # bearing + = the player's right
	var a := deg_to_rad(bearing_deg)
	return Vector2(-sin(a) * r, cos(a) * r)


## Rings of `sides` points along a path: [centre, half width, half height]; colour a = glow.
static func _loft(st: SurfaceTool, path: Array, sides: int, col: Color, smooth := true, rough := 0.0) -> void:
	st.set_smooth_group(0 if smooth else -1)
	st.set_color(col)
	var rings := []
	for i in path.size():
		var f: Vector3 = (path[mini(i + 1, path.size() - 1)][0] - path[maxi(i - 1, 0)][0]).normalized()
		var side := f.cross(Vector3.UP if absf(f.y) < 0.9 else Vector3.BACK).normalized()
		var up := side.cross(f)
		var ring := []
		for j in sides:
			var a := TAU * j / sides
			var k := 1.0 + rough * sin(j * 12.9898 + i * 78.233)
			ring.append(path[i][0] + (side * cos(a) * path[i][1] + up * sin(a) * path[i][2]) * k)
		rings.append(ring)
	for i in rings.size() - 1:
		for j in sides:
			var j2 := (j + 1) % sides
			for p: Vector3 in [rings[i][j], rings[i + 1][j], rings[i][j2], rings[i][j2], rings[i + 1][j], rings[i + 1][j2]]:
				st.add_vertex(p)


static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	st.set_smooth_group(-1)
	st.set_color(col)
	for p: Vector3 in [a, b, c]:
		st.add_vertex(p)


# ---------------------------------------------------------------- the beacon

func _build_tower() -> void:
	# the best hilltop in reach, in Greenvale
	var best := Vector3(0, -INF, 0)
	for i in 60:
		for k in 12:
			var q := _dir(-40.0 + i * 0.6, 3900.0 + k * 110.0)
			var y: float = _front.ground(q.x, q.y)
			var rise := y - maxf(maxf(_front.ground(q.x + 220.0, q.y), _front.ground(q.x - 220.0, q.y)), maxf(_front.ground(q.x, q.y + 220.0), _front.ground(q.x, q.y - 220.0)))
			var score := minf(rise, 90.0) - absf(y + 1750.0) * 0.05
			if score > best.y:
				best = Vector3(q.x, score, q.y)
	var at := Vector3(best.x, _front.ground(best.x, best.z) - 6.0, best.z)
	var st := _begin()
	var stone := Color(0.56, 0.52, 0.46, 0.0)
	var dark := Color(0.36, 0.33, 0.31, 0.0)
	_loft(st, [[Vector3(0, 0, 0), 19.0, 19.0], [Vector3(0, 14, 0), 15.5, 15.5], [Vector3(0, 52, 0), 12.5, 12.5], [Vector3(0, 78, 0), 12.0, 12.0], [Vector3(0, 82, 0), 15.0, 15.0], [Vector3(0, 90, 0), 15.4, 15.4], [Vector3(0, 90, 0), 12.5, 12.5], [Vector3(0, 85, 0), 0.1, 0.1]], 14, stone, false, 0.025)
	for j in 14:      # merlons, a few gone
		if j in [3, 4, 9]:
			continue
		var a := TAU * j / 14.0
		var c := Vector3(cos(a), 0, sin(a)) * 13.8
		_loft(st, [[c + Vector3(0, 89, 0), 2.0, 2.0], [c + Vector3(0, 95.0 + (j % 3), 0), 1.8, 1.8], [c + Vector3(0, 95.4 + (j % 3), 0), 0.1, 0.1]], 4, stone, false)
	# the curtain wall that fell away down the hill
	for j in 9:
		var a := 0.6 + j * 0.42
		var c := Vector3(cos(a) * 52.0, 0, sin(a) * 44.0)
		c.y = float(_front.ground(at.x + c.x, at.z + c.z)) - at.y - 4.0
		var hgt := 21.0 * (1.0 - 0.09 * j) * (0.55 if j % 3 == 1 else 1.0)
		_loft(st, [[c, 13.0, 4.0], [c + Vector3(0.5, hgt, 0), 11.0, 3.2], [c + Vector3(0.5, hgt + 0.5, 0), 0.1, 0.1]], 7, dark, false, 0.12)
	# lit windows, and the fire in its iron basket
	for k in 3:
		var a := PI * 1.5 + 0.25 * (k - 1)
		var o := Vector3(cos(a), 0, sin(a)) * 13.1 + Vector3(0, 34.0 + k * 15.0, 0)
		_loft(st, [[o + Vector3(0, -3, 0), 0.1, 0.1], [o + Vector3(0, -2.6, 0), 1.1, 1.1], [o + Vector3(0, 2, 0), 1.1, 1.1], [o + Vector3(0, 3.4, 0), 0.1, 0.1]], 6, Color(1.0, 0.62, 0.22, 0.6), false)
	_loft(st, [[Vector3(0, 88, 0), 2.0, 2.0], [Vector3(0, 94, 0), 6.0, 6.0], [Vector3(0, 96, 0), 6.4, 6.4]], 8, Color(0.12, 0.11, 0.11, 0), false)
	for k in 5:
		var a := TAU * k / 5.0
		var o := Vector3(cos(a) * 2.2, 94, sin(a) * 2.2) * Vector3(1, 1, 1) if k else Vector3(0, 94, 0)
		var h := 9.0 + (k * 5) % 4 * 1.6 + (6.0 if k == 0 else 0.0)
		_loft(st, [[o, 2.3, 2.3], [o + Vector3(0.3, h * 0.35, 0), 2.6, 2.6], [o + Vector3(-0.3, h * 0.7, 0), 1.3, 1.3], [o + Vector3(0, h, 0), 0.05, 0.05]], 7, Color(1.0, 0.45, 0.10, 1.0))
	_put("Beacon", st, at)
	_fire = at + Vector3(0, 98, 0)
	_spots.append({"name": "A beacon. Somebody still keeps it lit", "at": _front.to_global(_fire)})


# ---------------------------------------------------------------- the ship

func _build_ship() -> void:
	var wl: float = _front.vista.water_level
	var best := Vector3.ZERO
	var best_room := 0.0
	for i in 110:
		for k in 24:
			var q := _dir(-52.0 + i * 0.8, 3600.0 + k * 140.0)
			var room := 0.0
			for r: float in [0.0, 90.0, 160.0, 240.0]:
				var wet := true
				for d: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1), Vector2(0.7, 0.7), Vector2(-0.7, 0.7)]:
					if _front.ground(q.x + d.x * r, q.y + d.y * r) > wl - 3.0:
						wet = false
						break
				if not wet:
					break
				room = r + 1.0 + (3000.0 / (3600.0 + k * 140.0)) * 60.0
			if room > best_room:
				best_room = room
				best = Vector3(q.x, wl, q.y)
	if best_room < 91.0:
		return
	_ship_at = best
	var st := _begin()
	var hull := Color(0.30, 0.18, 0.10, 0)
	var sail := Color(0.93, 0.88, 0.76, 0)
	var path := []
	for k in 9:
		var t := k / 8.0
		var w := 7.4 * pow(sin(PI * clampf(t * 0.86 + 0.12, 0.0, 1.0)), 0.6)
		path.append([Vector3(0, 3.6 + 5.5 * pow(absf(t - 0.45) * 2.0, 2.2), -34.0 + t * 68.0), w, 5.2])
	_loft(st, path, 10, hull)
	for m: Array in [[-17.0, 38.0], [5.0, 48.0], [23.0, 34.0]]:
		var z: float = m[0]
		var h: float = m[1]
		_loft(st, [[Vector3(0, 4, z), 0.7, 0.7], [Vector3(0, h, z), 0.35, 0.35]], 6, hull)
		for s in 2:
			var y0 := 12.0 + s * h * 0.42
			var hh := h * 0.36
			var ww := h * (0.34 - s * 0.08)
			for u in 6:      # a belly of wind in it
				for v in 4:
					var p := func(uu: int, vv: int) -> Vector3:
						var a := uu / 6.0
						var b := vv / 4.0
						return Vector3((a - 0.5) * 2.0 * ww * (1.0 - b * 0.12), y0 + b * hh, z + 0.8 + 6.5 * sin(PI * a) * sin(PI * (0.12 + b * 0.8)))
					_tri(st, p.call(u, v), p.call(u + 1, v), p.call(u, v + 1), sail)
					_tri(st, p.call(u + 1, v), p.call(u + 1, v + 1), p.call(u, v + 1), sail)
	_tri(st, Vector3(0, 11, 48), Vector3(0, 32, 24), Vector3(1.5, 10, 28), sail)
	_loft(st, [[Vector3(0, 9, 30), 0.6, 0.6], [Vector3(0, 13, 50), 0.2, 0.2]], 5, hull)
	_tri(st, Vector3(0, 48, 5), Vector3(0, 53, 5), Vector3(0, 50.5, -5), Color(0.75, 0.14, 0.12, 0))
	_loft(st, [[Vector3(0, 11, -33), 0.1, 0.1], [Vector3(0, 12, -33), 1.0, 1.0], [Vector3(0, 14.5, -33), 0.1, 0.1]], 6, Color(1.0, 0.7, 0.3, 0.9))
	_ship = _put("Ship", st, best)


# ---------------------------------------------------------------- the wyrm

func _build_wyrm() -> void:
	var q := _dir(17.0, 3500.0)
	_wyrm_at = Vector3(q.x, float(_front.ground(q.x, q.y)) + 620.0, q.y)
	var st := _begin()
	var hide := Color(0.17, 0.13, 0.24, 0)
	var web := Color(0.42, 0.20, 0.42, 0)
	# forward is -Z in the mesh, +Z after looking_at(-fwd)
	var path := []
	for k in 23:
		var t := k / 22.0
		var z := lerpf(62.0, -88.0, t)          # nose to tail
		var r := 1.6 + 7.6 * exp(-pow((t - 0.38) / 0.15, 2.0)) + 2.6 * exp(-pow((t - 0.2) / 0.12, 2.0)) + 1.4 * (1.0 - t) * 1.2
		if t > 0.55:
			r *= lerpf(1.0, 0.22, (t - 0.55) / 0.45)
		path.append([Vector3(sin(t * 9.0) * 4.5 * t, 5.0 * exp(-pow((t - 0.1) / 0.14, 2.0)) - 2.0 * t, z), r, r * 1.05])
	_loft(st, path, 10, hide)
	# head: a wedge with horns and a jaw
	_loft(st, [[Vector3(0, 5.6, 60), 3.4, 3.2], [Vector3(0, 6.2, 66), 4.4, 3.6], [Vector3(0, 5.4, 74), 2.6, 2.0], [Vector3(0, 4.9, 81), 1.4, 1.0], [Vector3(0, 4.7, 82), 0.1, 0.1]], 8, hide)
	for s: float in [-1.0, 1.0]:
		_loft(st, [[Vector3(s * 2.4, 8, 65), 1.1, 1.1], [Vector3(s * 4.2, 11.5, 57), 0.7, 0.7], [Vector3(s * 4.6, 12.5, 49), 0.05, 0.05]], 5, Color(0.7, 0.64, 0.55, 0))
		_loft(st, [[Vector3(s * 3.3, 7.2, 69), 0.05, 0.05], [Vector3(s * 3.5, 7.4, 69.8), 0.6, 0.6], [Vector3(s * 3.3, 7.2, 70.8), 0.05, 0.05]], 5, Color(0.4, 1.0, 0.85, 1.0))
		# wing: arm, wrist, four fingers, scalloped skin
		var root := Vector3(s * 5.0, 5.0, 14.0)
		var elbow := Vector3(s * 30.0, 9.0, 23.0)
		var wrist := Vector3(s * 50.0, 8.0, 30.0)
		_loft(st, [[root, 3.2, 3.2], [elbow, 1.9, 1.9], [wrist, 1.4, 1.4]], 6, hide)
		var tips := [Vector3(s * 92.0, 4.0, 14.0), Vector3(s * 84.0, 2.0, -10.0), Vector3(s * 64.0, 1.0, -26.0), Vector3(s * 38.0, 1.0, -28.0), Vector3(s * 6.0, 3.0, -16.0)]
		for f in 4:
			_loft(st, [[wrist, 1.0, 1.0], [wrist.lerp(tips[f], 0.5) + Vector3(0, 2.0, 0), 0.7, 0.7], [tips[f], 0.1, 0.1]], 5, hide)
		var hubs := [wrist, wrist, wrist, elbow, root]
		for f in 4:
			var a: Vector3 = tips[f]
			var b: Vector3 = tips[f + 1]
			var hub: Vector3 = hubs[f]
			var hub2: Vector3 = hubs[f + 1]
			var last := a
			for k in range(1, 6):
				var e := a.lerp(b, k / 5.0).lerp(hub, 0.24 * sin(PI * k / 5.0))
				_tri(st, hub, last, e, web)
				last = e
			if hub2 != hub:
				_tri(st, hub, b, hub2, web)
		_tri(st, wrist, tips[3], elbow, web)
		_tri(st, elbow, tips[4], root, web)
	for k in 14:      # spines down the back
		var i := 4 + k
		var c: Vector3 = path[i][0] + Vector3(0, path[i][2], 0)
		_tri(st, c + Vector3(0, -0.6, 2.2), c + Vector3(0, 3.4, -2.4), c + Vector3(0, -0.6, -2.0), Color(0.35, 0.8, 0.75, 0.15))
	_wyrm = _put("Wyrm", st, _wyrm_at)
	_wyrm.set_instance_shader_parameter("flap", 0.42)
	_wyrm.custom_aabb = AABB(Vector3(-100, -60, -100), Vector3(200, 120, 200))
