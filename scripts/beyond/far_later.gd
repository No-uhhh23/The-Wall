extends Node
## Coarser versions (FarVersions) for the castles, ruins, gates and crags of the land beyond, which are put
## together in code: without them all of it, 3.3 million triangles round the first gate, is drawn whole from
## kilometres away. Made one surface at a time on a worker, and only once nobody waits behind a loading
## screen, so arriving takes no longer. Until its turn comes a thing is drawn whole, as before.
##
##     FarLater.add(mesh_instance, surface_arrays)      # its mesh's surfaces, in order, as handed to the mesh

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const FarVersions := preload("res://scripts/essentials/far_versions.gd")
const LEAST := 1500      # triangles: below that it isn't worth the work
## Cut out or blown about by their shaders: taken away leaf by leaf they would grow thin.
const WHOLE := ["leaf", "leaves", "ivy", "moss_hang", "grass", "vine", "flame"]

static var _queue: Array = []      # [id of the MeshInstance3D, [arrays, ...]]

var _now: Array = []               # the one at work
var _out: ArrayMesh
var _at := 0                       # its next surface
var _job := -1
var _rest := 0
var made := 0                      # for tests


static func add(mi: MeshInstance3D, surfaces: Array) -> void:
	var corners := 0
	for a: Array in surfaces:
		corners += (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() if a[Mesh.ARRAY_INDEX] == null else (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size()
	if corners >= LEAST * 3:
		_queue.append([mi.get_instance_id(), surfaces])


## The surfaces of a TownMesh in the order of `keys`, as add() wants them. Only points at them, copies nothing.
static func of_town(surfaces: Dictionary, keys: Array) -> Array:
	var out := []
	for key: String in keys:
		var s: Dictionary = surfaces[key]
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = s.v
		arr[Mesh.ARRAY_NORMAL] = s.n
		arr[Mesh.ARRAY_TEX_UV] = s.uv
		if s.has("c") and not (s.c as PackedColorArray).is_empty():
			arr[Mesh.ARRAY_COLOR] = s.c
		out.append(arr)
	return out


func left() -> int:
	return _queue.size() + int(not _now.is_empty())


func _process(_delta: float) -> void:
	if Pace.screen or Pace.closing:
		return
	if _job >= 0:
		if not Pace.task_done(_job):
			return
		Pace.task_wait(_job)
		_job = -1
		_at += 1
		_rest = 3      # its corners went to the graphics card: a few frames without
	if _rest > 0:
		_rest -= 1
		return
	if _now.is_empty():
		if _queue.is_empty():
			return
		_now = _queue.pop_front()
		_out = ArrayMesh.new()
		_at = 0
	var mi := instance_from_id(_now[0]) as MeshInstance3D if is_instance_id_valid(_now[0]) else null
	var old := mi.mesh as ArrayMesh if mi else null
	if old == null or old.get_surface_count() != (_now[1] as Array).size():
		_now = []      # gone, or no longer what it was
		return
	if _at < old.get_surface_count():
		var arrays: Array = _now[1][_at]
		var out := _out
		var key := old.surface_get_name(_at)
		var coarser := not WHOLE.any(func(w: String) -> bool: return w in key)
		_job = Pace.add_task(func() -> void: FarVersions.add_surface(out, arrays, coarser), false, "far versions")
		return
	if _out.get_surface_count() == old.get_surface_count():
		for i in old.get_surface_count():
			_out.surface_set_name(i, old.surface_get_name(i))
			_out.surface_set_material(i, old.surface_get_material(i))
		_out.custom_aabb = old.custom_aabb
		mi.mesh = _out
		made += 1
	_now = []


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_queue.clear()
