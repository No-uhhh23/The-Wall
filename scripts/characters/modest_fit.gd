extends RefCounted
## Noah's rule: no woman in the game shows cleavage or chest shape; the chest is
## always well covered. The women's chest garb and armour were sculpted for the
## old, slimmer procedural body, so on the shared VRoid base body (deeper chest,
## see VrmBody) they sank into it and the close-fitting class suit showed instead.
##
## chest(mesh) returns a refitted copy (cached per mesh) for base-body women:
##  1. the valley between the breasts is filled (no cleavage), the bust keeps
##     its own soft, modest shape;
##  2. under the bust the cloth drapes down part of the way, like fabric hanging
##     off the chest, then comes back in to the waist (Noah: a figure is fine,
##     a skin-tight suit or a flat, boxy front is not);
##  3. the whole front of the torso is brought forward so the piece sits over
##     the base body instead of inside it.
## Every vertex in a small column moves by the same amount, so layered details
## (straps, trims, plates) keep their order. Space = the look's skeleton space
## (people face -Z, y up, metres).
##   const ModestFit := preload("res://scripts/characters/modest_fit.gd")

const PUSH := 0.045        # how far the torso front comes forward (m)
const BUST_Y := Vector2(1.18, 1.32)   # the bust rows
const DRAPE := 0.5         # share of the gap under the bust the cloth hangs across
const WAIST_Y := Vector2(1.05, 1.18)  # drape fades from nothing (waist) to DRAPE (under the bust)
const FILL_Y := Vector2(1.00, 1.36)   # rows that are filled / pushed (ramped at the ends)
const HALF_W := 0.2        # |x| beyond this (arms) is left alone
const CELL := 0.01

static var _cache := {}


static func chest(mesh: Mesh) -> Mesh:
	var am := mesh as ArrayMesh
	if am == null:
		return mesh
	if _cache.has(am):
		return _cache[am]
	var out := ArrayMesh.new()
	for s in am.get_surface_count():
		var arr := am.surface_get_arrays(s)
		var got := _refit(arr[Mesh.ARRAY_VERTEX], arr[Mesh.ARRAY_NORMAL])
		arr[Mesh.ARRAY_VERTEX] = got[0]
		arr[Mesh.ARRAY_NORMAL] = got[1]
		out.add_surface_from_arrays(am.surface_get_primitive_type(s), arr, [], {},
			am.surface_get_format(s) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
		out.surface_set_material(s, am.surface_get_material(s))
		out.surface_set_name(s, am.surface_get_name(s))
	out.resource_name = am.resource_name
	_cache[am] = out
	return out


static func _ramp(y: float) -> float:
	return smoothstep(FILL_Y.x, FILL_Y.x + 0.08, y) * (1.0 - smoothstep(FILL_Y.y - 0.06, FILL_Y.y, y))


## How much of the front this vertex belongs to (1 = front skin of the torso).
static func _front(z: float) -> float:
	return 1.0 - smoothstep(-0.05, 0.01, z)


## Returns [vertices, normals]. Where the front was filled out, normals lean
## toward straight ahead so the shading follows the new drape.
static func _refit(v: PackedVector3Array, nrm: PackedVector3Array) -> Array:
	var cols := int(ceil(HALF_W * 2.0 / CELL)) + 1
	var rows := int(ceil((FILL_Y.y - FILL_Y.x) / CELL)) + 1
	# front-most z per cell, and per column over the bust rows
	var front := PackedFloat32Array()
	front.resize(cols * rows)
	front.fill(9.0)
	var bust := PackedFloat32Array()
	bust.resize(cols)
	bust.fill(9.0)
	for p in v:
		if absf(p.x) > HALF_W or p.y < FILL_Y.x or p.y > FILL_Y.y or p.z > 0.0:
			continue
		var c := int((p.x + HALF_W) / CELL)
		var r := int((p.y - FILL_Y.x) / CELL)
		front[r * cols + c] = minf(front[r * cols + c], p.z)
		if p.y >= BUST_Y.x and p.y <= BUST_Y.y:
			bust[c] = minf(bust[c], p.z)
	# the fill line: the bust front, carried 4 cm sideways so the valley between
	# the breasts fills but the outer curves stay
	var line := PackedFloat32Array()
	line.resize(cols)
	for c in cols:
		var m := 9.0
		for k in range(maxi(c - 4, 0), mini(c + 5, cols)):
			m = minf(m, bust[k])
		line[c] = m
	# how far each cell moves forward: fill + push, smoothed over neighbours
	var shift := PackedFloat32Array()
	shift.resize(cols * rows)
	var filled := PackedFloat32Array()
	filled.resize(cols * rows)
	for r in rows:
		var y := FILL_Y.x + (r + 0.5) * CELL
		var w := _ramp(y)
		for c in cols:
			var f := front[r * cols + c]
			var fill := 0.0
			if f < 8.0 and line[c] < 8.0:
				var share := 1.0 if y >= BUST_Y.x else DRAPE * smoothstep(WAIST_Y.x, WAIST_Y.y, y)
				fill = maxf(f - line[c], 0.0) * share
			shift[r * cols + c] = (fill + PUSH) * w
			filled[r * cols + c] = fill * w
	var smooth := _blur(shift, cols, rows)
	var flat := _blur(filled, cols, rows)
	var res := v.duplicate()
	var nres := nrm.duplicate()
	for i in res.size():
		var p := res[i]
		if p.y < FILL_Y.x or p.y > FILL_Y.y:
			continue
		var edge := 1.0 - smoothstep(HALF_W - 0.04, HALF_W, absf(p.x))
		if edge <= 0.0:
			continue
		var c := clampi(int((p.x + HALF_W) / CELL), 0, cols - 1)
		var r := clampi(int((p.y - FILL_Y.x) / CELL), 0, rows - 1)
		var fr := _front(p.z)
		p.z -= smooth[r * cols + c] * edge * fr
		res[i] = p
		if i < nres.size() and nres[i].z < 0.0:
			var t := clampf(flat[r * cols + c] / 0.03, 0.0, 0.6) * edge * fr
			nres[i] = nres[i].lerp(Vector3(nres[i].x * 0.3, nres[i].y * 0.3, -1.0).normalized(), t).normalized()
	return [res, nres]


static func _blur(g: PackedFloat32Array, cols: int, rows: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(cols * rows)
	for r in rows:
		for c in cols:
			var sum := 0.0
			var n := 0
			for dr in range(-2, 3):
				for dc in range(-2, 3):
					var rr := r + dr
					var cc := c + dc
					if rr >= 0 and rr < rows and cc >= 0 and cc < cols:
						sum += g[rr * cols + cc]
						n += 1
			out[r * cols + c] = sum / n
	return out
