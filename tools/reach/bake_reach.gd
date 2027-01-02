extends SceneTree
## Bakes the land to both sides of the town from ReachShape and ReachPlaces (about 1 min, both sides at once):
##   for s in west east town; do godot --headless --path . --script res://tools/reach/bake_reach.gd -- $s & done; wait
## Writes scripts/outpost/reach/land/: <side>_land.res (heights), <side>_paint.res, <side>_lane.res (the ground shader's maps, 1 m),
## <side>_<k>.res (one piece's ground, its rock face as meta "rock", the turf that rolls over it as meta "brow").

var side := -1.0
var hgt := PackedFloat32Array()
const S := preload("res://scripts/outpost/reach/reach_shape.gd")
const West := preload("res://scripts/outpost/reach/places/west.gd")
const East := preload("res://scripts/outpost/reach/places/east.gd")


func _initialize() -> void:
	var name := OS.get_cmdline_user_args()[0]
	side = -1.0 if name == "west" else 1.0
	DirAccess.make_dir_recursive_absolute(S.LAND)
	if name == "town":
		_town()
		return
	ReachShape.pads()
	ReachShape._noise()
	hgt.resize(S.NX * S.NZ)
	var bytes := PackedByteArray()
	bytes.resize(S.NX * S.NZ * 2)
	for j in S.NZ:
		var z := S.BACK + j * S.STEP
		for i in S.NX:
			var x := side * (S.FROM + i * S.STEP)
			var h := ReachShape.height(x, minf(z, ReachShape.edge(x) + 3.0))
			hgt[j * S.NX + i] = h
			bytes.encode_u16((j * S.NX + i) * 2, clampi(roundi((h + 8.0) * 1000.0), 0, 65535))
	var land := Resource.new()
	land.set_meta("heights", bytes)
	ResourceSaver.save(land, S.LAND + name + "_land.res", ResourceSaver.FLAG_COMPRESS)
	_paint(name)
	for k in S.PIECES:
		var ground := _ground(k)
		var past := 90.0 if k == S.PIECES - 1 else 0.0      # on under the Wall's corner
		ground.set_meta("rock", _rock(S.FROM + k * S.PIECE, S.PIECE + past))
		ground.set_meta("brow", _brow(S.FROM + k * S.PIECE, S.PIECE, S.PIECE + past))
		ResourceSaver.save(ground, S.LAND + "%s_%d.res" % [name, k], ResourceSaver.FLAG_COMPRESS)
	print("reach ", name, " done")
	OS.kill(OS.get_process_id())


## The cliff under the town, between the two: the same rock and turf. Its ground is the town's own (TownGround, level at the brink).
## <town>_<k>.res is the rock, its turf as meta "brow". Not seen while the climb of the first hour stands there (ClimbTrail has its own).
func _town() -> void:
	town = true
	var long := S.FROM * 2.0 / S.TOWN_PIECES
	for k in S.TOWN_PIECES:
		var a0 := -S.FROM + long * k
		var rock := _rock(a0, long)
		rock.set_meta("brow", _brow(a0, long, long))
		ResourceSaver.save(rock, S.LAND + "town_%d.res" % k, ResourceSaver.FLAG_COMPRESS)
	print("reach town done")
	OS.kill(OS.get_process_id())


var town := false
const STREAM := 140.0      ## where the town's stream leaves the land (StreamLip): the rock stays back behind the falling water


func _paint(name: String) -> void:
	var w := int(S.TO - S.FROM) + 1
	var d := int(S.FRONT - S.BACK) + 1
	var paint := PackedByteArray()
	paint.resize(w * d * 4)
	var off := PackedByteArray()
	off.resize(w * d * 2)
	var stamp := func(p: Vector2, half: float, how: float) -> void:
		var r := half + 1.4
		for j in range(maxi(int(p.y - r - S.BACK), 0), mini(int(p.y + r - S.BACK) + 2, d)):
			for i in range(maxi(int(absf(p.x) - r - S.FROM), 0), mini(int(absf(p.x) + r - S.FROM) + 2, w)):
				var away := Vector2(S.FROM + i, S.BACK + j).distance_to(Vector2(absf(p.x), p.y))
				var v := int(255.0 * how * (1.0 - smoothstep(half - 0.5, r, away)))
				var k := (j * w + i) * 4
				paint[k] = maxi(paint[k], v)
	for i in w:
		var x := side * (S.FROM + i)
		var worn := 0.86 + 0.14 * sin(x * 0.05)
		stamp.call(Vector2(x, ReachShape.road(x)), 1.9, worn * smoothstep(2128.0, 2112.0, absf(x)))
		if absf(x) < S.FORK_END:
			stamp.call(Vector2(x, ReachShape.wood_path(x)), 1.2, 0.85)
		var mid := ReachShape.road(x)
		var slope := ReachShape.road(x + 1.0) - ReachShape.road(x - 1.0)
		for j in range(maxi(int(mid - S.BACK) - 6, 0), mini(int(mid - S.BACK) + 7, d)):
			var away := (S.BACK + j - mid) / sqrt(1.0 + slope * slope * 0.25)
			off[(j * w + i) * 2] = clampi(roundi((0.5 + away / 8.0) * 255.0), 0, 255)
			off[(j * w + i) * 2 + 1] = 255 if absf(away) < 4.5 else 0
	for v: Array in ReachPlaces.WAYS:
		if ReachPlaces.at(v[0]).x * side < 0.0:
			continue
		var pts := ReachPlaces.way(v)
		for p in pts:
			stamp.call(p, v[2], 0.85)
		stamp.call(pts[pts.size() - 1], v[2] + 0.8, 0.8)
		if float(v[2]) > 1.5:      # carts go there
			for q in pts.size() - 1:
				var along := (pts[q + 1] - pts[q]).normalized()
				for j in range(int(pts[q].y - S.BACK) - 4, int(pts[q].y - S.BACK) + 6):
					for i in range(int(absf(pts[q].x) - S.FROM) - 4, int(absf(pts[q].x) - S.FROM) + 6):
						var rel := Vector2(side * (S.FROM + i), S.BACK + j) - pts[q]
						if absf(rel.dot(along)) < 1.0 and absf(rel.cross(along)) < 3.6 and i >= 0 and i < w and j >= 0 and j < d:
							off[(j * w + i) * 2] = clampi(roundi((0.5 + rel.cross(along) / 8.0) * 255.0), 0, 255)
							off[(j * w + i) * 2 + 1] = 255
	for n: String in ["lychgate", "last_bell", "harbour_gate", "beacon", "shipyard"]:
		var c := ReachPlaces.at(n)
		if c.x * side > 0.0:
			for q in 22 if n == "shipyard" else 5:
				stamp.call(c + Vector2.from_angle(q * (2.39996 if n == "shipyard" else 1.3)) * (5.2 * sqrt(q + 0.5) if n == "shipyard" else 2.4), 3.4 + 2.0 * (q % 3) if n == "shipyard" else 1.8, 0.62)
	for k in 5:      # the barrows have slid and been grazed bare in places
		var c := ReachPlaces.at("barrow_%d" % k)
		if c.x * side > 0.0:
			for o: Vector3 in [Vector3(9, 3, 1.6), Vector3(7.5, 5.5, 1.2), Vector3(-4, -7, 1.5), Vector3(-9.5, 2, 1.1), Vector3(-8.5, 4.0, 1.5), Vector3(2, 1.5, 1.2)]:
				stamp.call(c + Vector2(o.x, o.y).rotated(k * 1.9), o.z, 0.55)
	for n: String in ["wagon_w0", "wagon_w1", "wagon_w2"]:      # a camp has trodden the grass flat round its fire, and before the steps
		var c := ReachPlaces.at(n)
		if c.x * side > 0.0:
			for q in 20:
				stamp.call(c + West.CAMP + Vector2.from_angle(q * 2.39996) * 0.85 * sqrt(float(q)), 0.9 + 0.35 * (q % 3), 0.62)
			for q in 5:
				stamp.call(c + (West.CAMP + Vector2(1.0, 0.5)).lerp(Vector2(4.0, -3.5), q / 4.0) + Vector2(0.3 * sin(q * 2.0), 0.0), 0.6, 0.6)
			var on := Vector2(c.x + 7.0, ReachShape.road(c.x + 7.0))      # and a way to the road
			for q in 9:
				stamp.call((c + Vector2(4.0, -3.5)).lerp(on, q / 8.0) + Vector2(0.35 * sin(q * 1.7), 0.0), 0.55 + 0.15 * (q % 2), 0.62)
	for n: String in West.Farms.FARMS:      # yards, and the paths between the doors
		if ReachPlaces.at(n).x * side > 0.0:
			for e: Array in West.Farms.worn(n):
				stamp.call(Vector2(e[0], e[1]), e[2], 0.66)
	if side < 0.0:      # bare patches where the sheep lie, and round the tree at the very end
		for o: Vector2 in [Vector2(-5.5, 5.6), Vector2(-7.0, 6.3), Vector2(5.0, 9.0), Vector2(-16.0, -12.5), Vector2(-17.2, -11.4), Vector2(21.0, 9.5), Vector2(8.0, -13.0)]:
			stamp.call(ReachPlaces.at("last_bell") + o, 0.9 + 0.1 * absf(o.x - o.y) / 3.0, 0.5)
		for q in 7:
			stamp.call(ReachPlaces.at("last_bell") + ReachPlaces.LAST + Vector2.from_angle(q * 2.39996) * sqrt(float(q)) * 1.1, 0.7 + 0.4 * (q % 2), 0.6)
	for f: Array in ReachPlaces.FIELDS:      # ploughed land, and the headland where the beast is turned
		var c := ReachPlaces.at(f[0]) + (f[1] as Vector2)
		if c.x * side < 0.0:
			continue
		var half: Vector2 = f[2]
		var q := 0
		var u := -half.x
		while u <= half.x:
			var v := -half.y
			while v <= half.y:
				if East.Farms.soil(c + Vector2(u, v).rotated(-deg_to_rad(f[3]))) > 0.0:
					stamp.call(c + Vector2(u, v).rotated(-deg_to_rad(f[3])), 1.0, 1.0)
				v += 1.0
			u += 1.0
		for e: Array in [[half.x, half.y, 0], [half.y, half.x, 1]]:
			var t: float = -e[0]
			while t <= e[0]:
				for s: float in [-1.0, 1.0]:
					q += 1
					if 0.5 + 0.5 * sin(t * 0.55 + s * 2.0 + c.x) * sin(t * 0.23 + c.y + float(e[2])) < 0.36:      # here the grass has taken it back
						continue
					var out := Vector2(t, s * (float(e[1]) + 0.9 + 0.5 * sin(t * 1.3 + s)))
					if int(e[2]) == 1:
						out = Vector2(out.y - s * 0.3, t)
					stamp.call(c + out.rotated(-deg_to_rad(f[3])), (1.5 if int(e[2]) == 0 else 0.8) + 0.4 * (q % 3), 0.5 + 0.12 * (q % 2))
				t += 1.1
	for e: Array in ReachPlaces.TRODDEN:
		if ReachPlaces.at(e[0]).x * side < 0.0:
			continue
		var on: Array = e[1]
		var n := 0
		for k in on.size() - 1:
			var a: Vector2 = on[k]
			var b: Vector2 = on[k + 1]
			var steps := maxi(int(a.distance_to(b) / 0.8), 1)
			for j in steps:
				n += 1
				var p := a.lerp(b, float(j) / steps) + Vector2(0.28 * sin(n * 0.9), 0.28 * sin(n * 1.3 + 1.0))
				stamp.call(ReachPlaces.at(e[0]) + p, 0.82 + 0.20 * (n % 3), 0.74 + 0.10 * (n % 2))
		if ReachPlaces.east_farm(e[0]) and e != ReachPlaces.TRODDEN.filter(func(o: Array) -> bool: return o[0] == e[0])[1]:      # carts go to the field's gate
			for k in on.size() - 1:
				var a := ReachPlaces.at(e[0]) + (on[k] as Vector2)
				var b := ReachPlaces.at(e[0]) + (on[k + 1] as Vector2)
				var along := (b - a).normalized()
				for j in range(maxi(int(minf(a.y, b.y) - S.BACK) - 4, 0), mini(int(maxf(a.y, b.y) - S.BACK) + 5, d)):
					for i in range(maxi(int(minf(absf(a.x), absf(b.x)) - S.FROM) - 4, 0), mini(int(maxf(absf(a.x), absf(b.x)) - S.FROM) + 5, w)):
						var rel := Vector2(side * (S.FROM + i), S.BACK + j) - a
						if rel.dot(along) > -1.0 and rel.dot(along) < a.distance_to(b) + 1.0 and absf(rel.cross(along)) < 3.6:
							off[(j * w + i) * 2] = clampi(roundi((0.5 + rel.cross(along) / 8.0) * 255.0), 0, 255)
							off[(j * w + i) * 2 + 1] = 255
		for q in 6:      # before a door or a gate many feet turn
			stamp.call(ReachPlaces.at(e[0]) + (on[-1] as Vector2) + Vector2.from_angle(q * 2.4) * sqrt(float(q)) * 0.55, 0.9 + 0.2 * (q % 2), 0.8)
	for i in ReachFolk.POSTS.size():      # and wherever somebody stands all day
		var o := ReachFolk.spot(i).origin
		if o.x * side > 0.0:
			stamp.call(Vector2(o.x, o.z), 1.5 + 0.5 * (i % 3), 0.72)
			for q in 4:
				stamp.call(Vector2(o.x, o.z) + Vector2.from_angle(q * 1.9 + i) * (2.2 + 0.7 * (q % 2)), 0.7, 0.55)
	for i in ReachFolk.WALKS.size():
		if ReachFolk.WALKS[i][0] != "" and ReachPlaces.at(ReachFolk.WALKS[i][0]).x * side > 0.0:
			for p in ReachFolk.walk(i):
				stamp.call(p, 0.6, 0.7)
	# At the farms the turf comes back wherever nobody treads: the rim of a yard is eaten into, tufts stand in it, and bare spots lie outside.
	var torn := FastNoiseLite.new()
	torn.seed = 77
	torn.frequency = 0.21
	torn.fractal_octaves = 3
	torn.fractal_gain = 0.75
	for n: String in ReachPlaces.SPOTS:
		var c := ReachPlaces.at(n)
		if not ReachPlaces.east_farm(n) or c.x * side < 0.0:
			continue
		for pass_ in 2:      # first the stamps run into one another, so that no yard has the outline of one
			var was := paint.duplicate()
			for j in range(maxi(int(c.y - S.BACK) - 44, 2), mini(int(c.y - S.BACK) + 44, d - 2)):
				for i in range(maxi(int(absf(c.x) - S.FROM) - 44, 2), mini(int(absf(c.x) - S.FROM) + 44, w - 2)):
					if East.Farms.soil(Vector2(side * (S.FROM + i), S.BACK + j)) > 0.25:
						continue
					var sum := 0
					for q in 25:
						sum += was[((j + q / 5 - 2) * w + i + q % 5 - 2) * 4]
					paint[(j * w + i) * 4] = mini(int(sum / 25.0 * 1.32), 255)
		for j in range(maxi(int(c.y - S.BACK) - 46, 0), mini(int(c.y - S.BACK) + 46, d)):
			for i in range(maxi(int(absf(c.x) - S.FROM) - 46, 0), mini(int(absf(c.x) - S.FROM) + 46, w)):
				var p := Vector2(side * (S.FROM + i), S.BACK + j)
				if East.Farms.soil(p) > 0.25:
					continue
				var k := (j * w + i) * 4
				var v := paint[k] / 255.0
				var t := torn.get_noise_2d(p.x, p.y)
				if v > 0.02:
					v -= (1.0 - smoothstep(0.55, 0.95, v)) * 0.62 * smoothstep(0.02, 0.22, t) + 0.38 * smoothstep(0.26, 0.40, torn.get_noise_2d(p.x * 1.4 + 300.0, p.y * 1.4))
					v += (1.0 - v) * 0.5 * smoothstep(-0.05, -0.25, t) * smoothstep(0.10, 0.45, v)
				if ReachPlaces.in_field(p, 6.0):      # nobody hoes the strip the beast is turned on: in places the turf has taken it back
					v *= 1.0 - 0.95 * smoothstep(-0.16, 0.04, torn.get_noise_2d(p.x * 0.62 - 210.0, p.y * 0.62)) * (1.0 if ReachPlaces.in_field(p, 4.0) else 0.6)
				var d_ := 99.0      # but a way stays a way, frayed at its edges
				for e: Array in ReachPlaces.TRODDEN:
					if e[0] == n:
						for m in (e[1] as Array).size() - 1:
							var a: Vector2 = c + e[1][m]
							d_ = minf(d_, p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, c + e[1][m + 1])))
				if not ReachPlaces.in_field(p, 5.0):      # and a yard is only bare where there is something to do
					v *= 1.0 - 0.9 * smoothstep(1.9, 3.6, d_ + 1.8 * t) * smoothstep(-0.12, 0.10, torn.get_noise_2d(p.x * 0.55 + 77.0, p.y * 0.55))
				v = maxf(v, 0.90 * smoothstep(1.75, 0.55, d_ + 1.5 * t + 0.7 * torn.get_noise_2d(p.x * 2.1, p.y * 2.1 - 90.0)))
				paint[k] = clampi(roundi(v * 255.0), 0, 255)
	ResourceSaver.save(Image.create_from_data(w, d, false, Image.FORMAT_RGBA8, paint), S.LAND + name + "_paint.res", ResourceSaver.FLAG_COMPRESS)
	ResourceSaver.save(Image.create_from_data(w, d, false, Image.FORMAT_RG8, off), S.LAND + name + "_lane.res", ResourceSaver.FLAG_COMPRESS)


func _at(ax: float, z: float) -> float:
	if town:
		return -1.5 * (1.0 - smoothstep(4.2, 6.5, absf(ax - STREAM)))
	var fx := clampf((ax - S.FROM) / S.STEP, 0.0, S.NX - 1.001)
	var fz := clampf((z - S.BACK) / S.STEP, 0.0, S.NZ - 1.001)
	var i := int(fx)
	var k := int(fz) * S.NX + i
	return lerpf(lerpf(hgt[k], hgt[k + 1], fx - i), lerpf(hgt[k + S.NX], hgt[k + S.NX + 1], fx - i), fz - int(fz))


## The turf of piece k: rows run from under the Wall to the brink. _brow carries it on, over the rock.
func _ground(k: int) -> ArrayMesh:
	var nx := 62
	var a0 := S.FROM + k * S.PIECE
	var nz := clampi(int((ReachShape.edge(side * (a0 + S.PIECE * 0.5)) - S.BACK) / 2.2), 12, 160)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	# Neighbours have rows and coarser versions of their own: at both ends the ground turns down, or the sky showed
	# through as a fine straight line right across the land.
	for j in nz + 1:
		for i_ in nx + 3:
			var i := clampi(i_ - 1, 0, nx)
			var ax := a0 + S.PIECE * i / nx
			var e := ReachShape.edge(side * ax)
			var z := lerpf(S.BACK, e, minf(float(j) / nz, 1.0))
			var h := _at(ax, z)
			v.append(Vector3(side * ax, h - (0.5 if i_ != i + 1 else 0.0), z))
			n.append(Vector3(side * (_at(ax - 2.0, z) - _at(ax + 2.0, z)), 4.0, _at(ax, z - 2.0) - _at(ax, z + 2.0)).normalized())
			uv.append(Vector2(ax, z))
	return _mesh(v, n, uv, nx + 2, nz, 40.0)


var _big := FastNoiseLite.new()
var _cell := FastNoiseLite.new()
var _small := FastNoiseLite.new()
const DEEP := 345.0
const HIGH := [0.0, 0.12, 0.35, 0.7, 1.15, 1.7, 2.4, 3.3, 4.4]      ## metres down, the first rows of the rock: close, so that it is round


## Metres down of the rock's row j.
static func _down(j: int) -> float:
	return HIGH[j] if j < HIGH.size() else DEEP * pow(float(j - HIGH.size() + 4) / 90.0, 1.35) + 0.6


const ROWS := 95


## The rock's face: `down` metres under the brink at x.
func _face(ax: float, down: float) -> Vector3:
	var x := side * ax
	var e := ReachShape.rim(x) - 2.0
	var s := (ReachShape.rim(x + 2.0) - ReachShape.rim(x - 2.0)) / 4.0
	var out := Vector2(-s, 1.0).normalized()
	var y := -down
	var o := ReachShape.brow_out(x, down) - 0.15 + maxf(down - 2.0, 0.0) * 0.16 + _big.get_noise_3d(x, y * 0.6, 0.0) * 34.0 * smoothstep(3.0, 70.0, down)
	o += (_cell.get_noise_3d(x + y * 0.15, y * 0.42, 5.0) * 6.0 * smoothstep(2.0, 24.0, down) + _small.get_noise_3d(x, y * 0.6, 5.0) * 1.9) * smoothstep(0.8, 6.0, down)
	# beds, tilted: ledges that come and go
	var bed := (y + x * 0.11 + _big.get_noise_2d(x, 40.0) * 20.0) / 11.0
	o += (1.0 - smoothstep(0.0, 0.55, bed - floorf(bed))) * 2.2 * smoothstep(3.0, 14.0, down)
	if town:
		# (just in front of the vista's own cliff, CliffVista massif)
		var back := 0.35 + 0.7 * smoothstep(3.0, 12.0, down) + 120.0 * pow(down / 340.0, 1.82)
		o = lerpf(minf(o, back), o, smoothstep(4.5, 15.0, absf(x - STREAM)))
	return Vector3(x + out.x * o, _at(minf(ax, S.TO), e) - 0.16 - down, e + out.y * o)


func _face_noise() -> void:
	_big.seed = 5
	_big.frequency = 1.0 / 90.0
	_big.fractal_octaves = 4
	_cell.seed = 9
	_cell.noise_type = FastNoiseLite.TYPE_CELLULAR
	_cell.cellular_return_type = FastNoiseLite.RETURN_CELL_VALUE
	_cell.frequency = 1.0 / 26.0
	_small = _cell.duplicate() as FastNoiseLite
	_small.frequency = 1.0 / 8.5


## The rock under the brink, down to where the vista's mountain takes over.
func _rock(a0: float, long: float) -> ArrayMesh:
	_face_noise()
	var nx := int(long / 2.6)
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var col := PackedColorArray()
	for j in ROWS + 1:
		var down := _down(j)
		for i in nx + 1:
			v.append(_face(a0 + long * i / nx, down))
			uv.append(Vector2(v[-1].x, v[-1].y))
			# earth washed down from the turf: brown and dark at the top, in tongues, gone some metres lower
			var x := v[-1].x
			var reach := 7.0 + 9.0 * _big.get_noise_2d(x * 5.0, 700.0) + 4.0 * _big.get_noise_2d(x * 17.0, 900.0)
			var soil := 1.0 - smoothstep(0.25, 1.0, down / maxf(reach, 2.5))
			col.append(Color.WHITE.lerp(Color(0.74, 0.56, 0.38), soil * 0.85))
	var n := PackedVector3Array()
	n.resize(v.size())
	for j in ROWS + 1:
		var down := _down(j)
		var dd := maxf(0.05, down * 0.02)
		for i in nx + 1:      # (over the piece's own edge too, so that no seam shows)
			var ax := a0 + long * i / nx
			var u: Vector3 = _face(ax + 1.3, down) - _face(ax - 1.3, down)
			var w: Vector3 = _face(ax, down + dd) - _face(ax, maxf(down - dd, 0.0))
			n[j * (nx + 1) + i] = (w.cross(u) * side).normalized()
	return _mesh(v, n, uv, nx, ROWS, 60.0, col)


## The turf carried on over the brink and down the rock, on which it lies. brink_brow.gdshader tears its lower edge.
## UV: the land unrolled (x, z as if it went on level), so that the painting neither stops nor stretches. UV2: metres down, 0.
const SPLIT := 3
const TURF_ROWS := 11      ## how many rows of the rock it covers
## rock_long: how long the rock under it is, for its rows.
func _brow(a0: float, long: float, rock_long: float) -> ArrayMesh:
	var rx := int(rock_long / 2.6)
	var cell := rock_long / rx
	var nx := int(ceilf(long / cell)) * SPLIT
	var nz := (TURF_ROWS - 1) * 2
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	for i in nx + 1:      # one column after the other, then turned
		var ax := a0 + cell * i / SPLIT
		var c := floorf(float(i) / SPLIT)
		var f := float(i) / SPLIT - c
		var arc := 0.0
		var last := Vector3.ZERO
		for j in nz + 1:
			var r := j / 2
			var d0 := _down(r)
			var d1 := _down(r + 1) if j % 2 else d0
			var p := Vector3.ZERO
			for q: Array in [[c, d0, (1.0 - f) * 0.5], [c + 1.0, d0, f * 0.5], [c, d1, (1.0 - f) * 0.5], [c + 1.0, d1, f * 0.5]]:
				if float(q[2]) > 0.0:
					p += _face(a0 + cell * float(q[0]), q[1]) * float(q[2])      # on the rock's own triangles, not beside them
			var down := (d0 + d1) * 0.5
			var x := side * ax
			var u := _face(ax + 0.6, down) - _face(ax - 0.6, down)
			var w := _face(ax, down + 0.1) - _face(ax, maxf(down - 0.1, 0.0))
			var nn := (w.cross(u) * side).normalized()
			var z0 := ReachShape.edge(x)
			var flat_n := Vector3(side * (_at(ax - 2.0, z0) - _at(ax + 2.0, z0)), 4.0, _at(ax, z0 - 2.0) - _at(ax, z0 + 2.0)).normalized()
			# the sod is a hand thick, more in some places
			p += nn * (0.12 + 0.16 * (0.5 + 0.5 * _small.get_noise_3d(p.x * 5.0, p.y * 6.0, p.z * 5.0))) * smoothstep(0.0, 0.5, down)
			if j == 0:
				p = Vector3(x, _at(ax, z0) + (0.012 if town else -0.03), z0 + (0.02 if town else 0.0))      # (the town's ground has a skirt there)
			arc += p.distance_to(last) if j else 0.0
			last = p
			v.append(p)
			n.append(flat_n.lerp(nn, smoothstep(0.0, 0.9, down)).normalized())
			uv.append(Vector2(x, z0 + arc))
			uv2.append(Vector2(down, 0.0))
	var turn := func(from: Variant) -> Variant:
		var to: Variant = from.duplicate()
		for i in nx + 1:
			for j in nz + 1:
				to[j * (nx + 1) + i] = from[i * (nz + 1) + j]
		return to
	v = turn.call(v)
	n = turn.call(n)
	uv = turn.call(uv)
	uv2 = turn.call(uv2)
	# a first row a little inside the brink and under the turf: no crack where the two meet
	var v0 := PackedVector3Array()
	var uv0 := PackedVector2Array()
	for i in nx + 1:
		var z := uv[i].y - 0.8
		v0.append(Vector3(v[i].x, _at(v[i].x * side, z) - 0.08, z))
		uv0.append(Vector2(uv[i].x, z))
	v0.append_array(v)
	uv0.append_array(uv)
	var n0 := n.slice(0, nx + 1)
	n0.append_array(n)
	var u0 := uv2.slice(0, nx + 1)
	u0.append_array(uv2)
	return _mesh(v0, n0, uv0, nx, nz + 1, 40.0, PackedColorArray(), u0)


func _mesh(v: PackedVector3Array, n: PackedVector3Array, uv: PackedVector2Array, nx: int, nz: int, angle: float, col := PackedColorArray(), uv2 := PackedVector2Array()) -> ArrayMesh:
	var idx := PackedInt32Array()
	for j in nz:
		for i in nx:
			var a := j * (nx + 1) + i
			var q := [a, a + 1, a + nx + 2, a, a + nx + 2, a + nx + 1]
			if side < 0.0:
				q.reverse()
			idx.append_array(q)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = idx
	if col.is_empty():
		col.resize(v.size())
		col.fill(Color.WHITE)
	if not uv2.is_empty():
		arr[Mesh.ARRAY_TEX_UV2] = uv2
	arr[Mesh.ARRAY_COLOR] = col
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr)
	im.generate_lods(angle, 25.0, [])
	var lods := {}
	for i in im.get_surface_lod_count(0):
		lods[im.get_surface_lod_size(0, i)] = im.get_surface_lod_indices(0, i)
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], lods)
	return m
