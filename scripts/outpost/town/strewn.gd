extends RefCounted
## Sets the pieces of a MultiMesh that is kept in the town's cache.
##
## Without a screen Godot forgets where they stand (its stand-in renderer keeps no such list), and the copy
## of the game that builds the town ahead (scripts/ui/loading/town_ahead.gd) has none. So there the list is
## written beside the MultiMesh too, is saved with it, and given back when the town is read (settle()).
## Every MultiMesh in the town goes through here; the cache is not finished when one did not (whole()).

const KEPT := &"strewn"
static var _blind := DisplayServer.get_name() == "headless"


static func at(mm: MultiMesh, i: int, t: Transform3D) -> void:
	mm.set_instance_transform(i, t)
	if _blind:
		var b := t.basis
		_write(mm, i, 0, [b.x.x, b.y.x, b.z.x, t.origin.x, b.x.y, b.y.y, b.z.y, t.origin.y, b.x.z, b.y.z, b.z.z, t.origin.z])


static func tint(mm: MultiMesh, i: int, c: Color) -> void:
	mm.set_instance_color(i, c)
	if _blind:
		_write(mm, i, 12, [c.r, c.g, c.b, c.a])


static func data(mm: MultiMesh, i: int, c: Color) -> void:
	mm.set_instance_custom_data(i, c)
	if _blind:
		_write(mm, i, 16 if mm.use_colors else 12, [c.r, c.g, c.b, c.a])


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


static func _write(mm: MultiMesh, i: int, from: int, what: Array) -> void:
	var wide := _wide(mm)
	if not mm.has_meta(KEPT):
		var fresh := PackedFloat32Array()
		fresh.resize(wide * mm.instance_count)
		mm.set_meta(KEPT, [fresh])
	var held: Array = mm.get_meta(KEPT)
	for k in what.size():
		held[0][i * wide + from + k] = what[k]
