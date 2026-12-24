class_name BuildWhenNear
extends Node
## Puts up the parts of the land beyond as the player comes near them, one at a
## time, the nearest first. Building all of it after every arrival (trees and
## hidden places kilometres off) took a minute, and every frame of that minute
## was about three times as long as one with nobody building.
##
##     near.add(Vector2(x, z), 700.0, func() -> void: await _build_it())
##
## Pick a reach past the farthest anything of the part is drawn (BeyondReach),
## with some seconds of riding on top, so that nothing is ever seen to appear.
## Without a loading screen (tests, the editor) add() puts nothing off: whoever
## awaits whole() gets everything at once, as before.

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const LOOK := 0.25             # seconds between two looks round

## Parts wait for the player. Off: everything goes up wherever the player is.
var by_distance := true
var viewer: Node3D
var _parts: Array = []         # [Vector2, reach, Callable] still to be built
var _now: Array = [Vector2.INF, 0.0]      # the one being built
var _busy := false
var _t := 0.0


func add(at: Vector2, reach: float, build: Callable) -> void:
	_parts.append([at, reach, build])


## How many parts still stand open.
func left() -> int:
	return _parts.size() + int(_busy)


## True once every part standing within so many metres of a place is up.
func stands(at: Vector2, within: float) -> bool:
	for part: Array in _parts + ([_now] if _busy else []):
		var away := at.distance_to(part[0])
		if away < within and away < float(part[1]):
			return false
	return true


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0 or _busy or viewer == null or _parts.is_empty():
		return
	_t = LOOK
	Pace.build_in_play()
	await whole(Vector2(viewer.global_position.x, viewer.global_position.z))
	Pace.built_in_play()


## Builds what is within reach of a place (everything, if not by distance) and
## returns when it stands. Goes by where the viewer is by then, if there is one.
func whole(from: Vector2) -> void:
	while _busy:
		await get_tree().process_frame
		if not is_inside_tree():
			return
	_busy = true
	while is_inside_tree():
		if viewer:
			from = Vector2(viewer.global_position.x, viewer.global_position.z)
		var next := _nearest(from)
		if next < 0:
			break
		var part: Array = _parts[next]
		_parts.remove_at(next)
		_now = part
		await (part[2] as Callable).call()
	_busy = false


func _nearest(from: Vector2) -> int:
	var best := -1
	var best_d := INF
	for i in _parts.size():
		var d := from.distance_to(_parts[i][0])
		if d < best_d and (d < float(_parts[i][1]) or not by_distance):
			best_d = d
			best = i
	return best
