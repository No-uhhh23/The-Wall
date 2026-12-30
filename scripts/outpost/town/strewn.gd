extends RefCounted
## Sets the pieces of a MultiMesh that is kept in the town's cache.
##
## Without a screen Godot forgets where they stand (its stand-in renderer keeps no such list), and the copy
## of the game that builds the town ahead (scripts/ui/loading/town_ahead.gd) has none. So there the list is
## written beside the MultiMesh too, is saved with it, and given back when the town is read (settle()).
## Every MultiMesh in the town goes through here; the cache is not finished when one did not (whole()).

const KEPT := &"strewn"
static var _blind := TownAhead.is_copy()      # writes the list down


static func at(mm: MultiMesh, i: int, t: Transform3D) -> void:
	mm.set_instance_transform(i, t)
	if _blind:
		var r := _rows(mm)
		var k := i * _wide(mm)
		for row in 3:      # as the renderer keeps them: three rows of the matrix, each with its part of the place
			r[k] = t.basis.x[row]
			r[k + 1] = t.basis.y[row]
			r[k + 2] = t.basis.z[row]
			r[k + 3] = t.origin[row]
			k += 4


static func tint(mm: MultiMesh, i: int, c: Color) -> void:
	mm.set_instance_color(i, c)
	if _blind:
		_put(_rows(mm), i * _wide(mm) + 12, c)


static func data(mm: MultiMesh, i: int, c: Color) -> void:
	mm.set_instance_custom_data(i, c)
	if _blind:
		_put(_rows(mm), i * _wide(mm) + (16 if mm.use_colors else 12), c)


## The space all pieces take up: MultiMesh.get_aabb(), which is empty without a screen.
static func box(mm: MultiMesh) -> AABB:
	if not _blind:
		return mm.get_aabb()
	var one := mm.mesh.get_aabb()
	var all := AABB()
	var rows: PackedFloat32Array = mm.get_meta(KEPT)[0]
	var wide := _wide(mm)
	for i in mm.instance_count:
		var r := rows.slice(i * wide, i * wide + 12)
		var t := Transform3D(Vector3(r[0], r[4], r[8]), Vector3(r[1], r[5], r[9]), Vector3(r[2], r[6], r[10]), Vector3(r[3], r[7], r[11]))
		all = t * one if i == 0 else all.merge(t * one)
	return all


## Read from the cache: the pieces go back to where they stood.
static func settle(mm: MultiMesh) -> void:
	if mm != null and mm.has_meta(KEPT):
		mm.buffer = mm.get_meta(KEPT)[0]
		mm.remove_meta(KEPT)


## False when this MultiMesh would come back from the cache without its pieces.
static func whole(mm: MultiMesh) -> bool:
	return not _blind or mm == null or mm.instance_count == 0 or mm.has_meta(KEPT)


static func _wide(mm: MultiMesh) -> int:
	return 12 + (4 if mm.use_colors else 0) + (4 if mm.use_custom_data else 0)


## The list itself, not a copy of it: a packed array inside an Array is handed on by reference.
static func _rows(mm: MultiMesh) -> PackedFloat32Array:
	if not mm.has_meta(KEPT):
		var fresh := PackedFloat32Array()
		fresh.resize(_wide(mm) * mm.instance_count)
		mm.set_meta(KEPT, [fresh])
	return mm.get_meta(KEPT)[0]


static func _put(r: PackedFloat32Array, k: int, c: Color) -> void:
	r[k] = c.r
	r[k + 1] = c.g
	r[k + 2] = c.b
	r[k + 3] = c.a
