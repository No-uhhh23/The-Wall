extends Node
## Whoever climbs the cliff cannot see the town above it. What the edge of the plateau hides
## from the camera is not drawn, nor cast into the shadows, until the climber is high enough:
## on most of the climb that is two thirds of everything there is to draw.
## (ClimbTrail does the opposite for whoever stands in the town: _rest_from_town.)
##
## Seen from below, a thing shows over the edge once the line from the camera across the
## edge is less steep than the line from the edge to the thing's top. So each thing has one
## number, its steepness; they are sorted by it, and the climb only moves a mark along the row.
##
## The nodes' own `visible` stays as it is: others use it (gates, people going indoors).

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const EDGE_Y := -3.0          # a little under the real edge, which has notches
const WALKER := 1.0           # people move about: shown again well before they could be seen
const A_FRAME := 250          # how many come back in one frame
const AGAIN := 60             # how many are looked after in one frame

var edge_z := 40.0
var _things: Array[GeometryInstance3D] = []
var _steep := PackedFloat32Array()      # rising
var _mark := 0                          # the first so many are not drawn
var _round := 0
var _eye := Vector3.INF


## Everything under `main` but the parts in `keep` (the climb, the vista, the climber).
func scan(main: Node, keep: Array) -> void:
	var rows := []
	for part: Variant in main.get_children():
		if not is_instance_valid(part) or part in keep:      # something short-lived may go while this waits
			continue
		for n: GeometryInstance3D in part.find_children("*", "GeometryInstance3D", true, false):
			if n.get_viewport() == get_viewport():
				rows.append([_steepness(n), n])
		await Pace.next("climb: what the edge hides")
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for r: Array in rows:
		if is_instance_valid(r[1]):
			_things.append(r[1])
			_steep.append(r[0])


func _steepness(n: GeometryInstance3D) -> float:
	var box := n.global_transform * n.get_aabb()
	var back := edge_z - box.end.z
	if back < 0.5:
		return INF
	var s := maxf(box.end.y - EDGE_Y, 0.0) / back
	var up: Node = n
	while up:
		if up is CharacterBody3D:
			return maxf(s, WALKER)
		up = up.get_parent()
	return s


## How steep the line of sight, or the sunlight if that is flatter, crosses the edge. 0: nothing is hidden.
func _slope(eye: Vector3) -> float:
	if eye.y > EDGE_Y - 0.5:
		return 0.0
	var s := (EDGE_Y - eye.y) / maxf(eye.z - edge_z, 0.1)
	var sun := get_parent().get_parent().get_node_or_null("Sun") as DirectionalLight3D
	if sun:
		var ray := -sun.global_basis.z
		if ray.z > 0.01:
			s = minf(s, -ray.y / ray.z)      # their shadows would fall over the edge
	return s


func _process(_delta: float) -> void:
	# Behind the loading screen everything is drawn once as ever: what a first look costs belongs there.
	if Pace.screen or _things.is_empty():
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var eye := cam.global_position
	var cut := eye.distance_squared_to(_eye) > 400.0      # put somewhere else: all of it at once
	_eye = eye
	var s := _slope(eye)
	var hide := _steep.bsearch(s * 0.7)
	var show := _steep.bsearch(s * 0.85)
	if _mark > show:
		_move(show if cut else maxi(show, _mark - A_FRAME))
	elif _mark < hide:
		_move(hide if cut else mini(hide, _mark + A_FRAME))
	# Others show things again (FirstLook after its three seconds, a gate that changes shape): go round.
	for k in mini(AGAIN, _mark):
		_round = (_round + 1) % _mark
		_draw_it(_round, false)


func _move(to: int) -> void:
	for i in range(mini(_mark, to), maxi(_mark, to)):
		_draw_it(i, to < _mark)
	_mark = to


func _draw_it(i: int, on: bool) -> void:
	if not is_instance_valid(_things[i]):      # asked first: a variable may not even hold what is gone
		return
	var n := _things[i]
	if n.is_inside_tree():
		RenderingServer.instance_set_visible(n.get_instance(), on and n.is_visible_in_tree())


func _exit_tree() -> void:
	_move(0)
