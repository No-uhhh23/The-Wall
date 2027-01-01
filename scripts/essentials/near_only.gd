extends Node
## Takes fields of small things (grass, cobbles, shore stones) out of the engine's list while they are too far
## off to be drawn. Their own `visibility_range_end` hides them just as well, but the engine then still looks at
## every one of them for the picture and again for each distance of the sun's shadow, in every frame: nine
## thousand in town, ten thousand along the shores beyond.
##
##     NearOnly.watch(root)      # what stands under `root`, now or later; what moves about is left alone
##
## The nodes are not touched (`visible` stays as its owner set it), and a field whose owner shows it again while
## it sleeps is merely looked at again.

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const SIDE := 40.0          # metres: a square of fields sleeps and wakes as one
const UP_TO := 1000.0       # fields drawn from further off than this are left alone
const LEAD := 12.0          # so many metres before a field is due it is back
const ROUND := 10           # frames in which every square is looked at once
const JUMP := 5.0           # metres in one frame: look at all of them now

var groups: Array = []      # [middle, metres, [fields], awake]
var asleep := 0             # fields, for tests
var _new: Array = []
var _by := {}
var _next := 0
var _eye := Vector3.INF


static func watch(root: Node) -> void:
	var old := root.get_node_or_null("NearOnly")
	if old:
		old.queue_free()
		old.name = "NearOnlyOld"
	var n := (load("res://scripts/essentials/near_only.gd") as GDScript).new() as Node
	n.name = "NearOnly"
	root.add_child(n)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 95      # after the camera has moved
	_new = get_parent().find_children("*", "MultiMeshInstance3D", true, false)
	get_tree().node_added.connect(func(n: Node) -> void:      # and what goes up later, as the player comes near
		if n is MultiMeshInstance3D and get_parent().is_ancestor_of(n):
			_new.append(n))


func _sort(m: MultiMeshInstance3D) -> void:
	var end := m.visibility_range_end
	if m.multimesh == null or end <= 0.0 or end > UP_TO or not m.is_inside_tree():
		return
	var up: Node = m
	while up != get_parent():
		if up == null or up.is_processing() or up.is_physics_processing() or up is CollisionObject3D and not up is StaticBody3D or up is Skeleton3D:
			return      # it may go somewhere
		up = up.get_parent()
	var box := m.global_transform * m.get_aabb()
	var at := box.get_center()
	var far := end + m.visibility_range_end_margin
	var key := Vector3i(floori(at.x / SIDE), floori(at.z / SIDE), ceili(far / 25.0))
	if not _by.has(key):
		_by[key] = [at, far, [], true, AABB(at, Vector3.ZERO)]
		groups.append(_by[key])
	var g: Array = _by[key]
	g[4] = (g[4] as AABB).expand(at)
	g[0] = (g[4] as AABB).get_center()
	g[1] = maxf(g[1], far)
	(g[2] as Array).append(m)
	if not g[3]:
		RenderingServer.instance_set_visible(m.get_instance(), false)
		asleep += 1


func _process(_delta: float) -> void:
	if Pace.screen or Pace.closing or not is_inside_tree():
		return
	for i in mini(40, _new.size()):
		var m: Variant = _new.pop_back()
		if is_instance_valid(m):
			_sort(m)
	var cam := get_viewport().get_camera_3d()
	if cam == null or groups.is_empty():
		return
	var eye := cam.global_position
	var all := eye.distance_squared_to(_eye) > JUMP * JUMP
	_eye = eye
	for i in groups.size() if all else ceili(float(groups.size()) / ROUND):
		_next = (_next + 1) % groups.size()
		var g: Array = groups[_next]
		var d := eye.distance_to(g[0]) - (g[4] as AABB).size.length() * 0.5 - float(g[1])
		if d < LEAD and not g[3]:
			_show(g, true)
		elif d > LEAD * 1.7 and g[3]:
			_show(g, false)


func _show(g: Array, on: bool) -> void:
	g[3] = on
	for m: Variant in g[2]:
		if is_instance_valid(m):
			RenderingServer.instance_set_visible((m as Node3D).get_instance(), on and (m as Node3D).is_visible_in_tree())
			asleep += -1 if on else 1


func _exit_tree() -> void:
	for g: Array in groups:
		if not g[3]:
			_show(g, true)
