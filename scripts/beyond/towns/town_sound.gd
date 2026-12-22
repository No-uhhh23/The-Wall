extends Node3D
## What a town sounds like: a few beds that never stop, where they come from,
## and single sounds now and then. Files: audio/sfx/towns (tools/sfx/towns.py),
## all equally loud, so the mix is only the dB here.

const DIR := "res://audio/sfx/towns/%s.ogg"
## file, where (a spot, or metres in town space), how far it carries, dB by day, dB by night
const BEDS := {
	"candlewake": [
		["burning", Vector3(0, 9, 0), 60.0, -9.0, -5.0],
		["burning", "lumen", 16.0, -10.0, -10.0], ["burning", "petra", 14.0, -6.0, -6.0], ["burning", "gate", 22.0, -14.0, -9.0],
		["bees", "mirren", 17.0, -6.0, -22.0],
	],
	"stillreed": [
		["lapping", "bell_pool", 34.0, -11.0, -8.0], ["lapping", "ferry", 30.0, -9.0, -7.0], ["lapping", "tilly", 26.0, -11.0, -8.0],
		["reeds", Vector3(-34, 0, -24), 60.0, -10.0, -13.0], ["reeds", Vector3(34, 0, 26), 60.0, -10.0, -13.0],
	],
	"nevertide": [
		["rigging", Vector3(0, 9, 27), 60.0, -10.0, -8.0], ["rigging", Vector3(24, 7, -14), 46.0, -12.0, -10.0],
		["ghost_surf", Vector3(-24, 1, -30), 90.0, -60.0, -5.0], ["ghost_surf", Vector3(30, 1, 34), 90.0, -60.0, -5.0],
	],
}
## files (one is picked), where, reach, dB, seconds between by day, by night ([] = never)
const NOW_AND_THEN := {
	"candlewake": [[["watch_drum_0", "watch_drum_1"], "hall", 75.0, -9.0, [24.0, 32.0], [8.0, 8.0]]],
	"stillreed": [[["hark"], Vector3(0, -4, 0), 95.0, -7.0, [], [38.0, 80.0]]],
	"nevertide": [
		[["canvas_0", "canvas_1", "canvas_2"], Vector3(0, 11, 27), 42.0, -12.0, [4.0, 13.0], [2.5, 8.0]],
		[["creak"], "zuri", 26.0, -14.0, [14.0, 34.0], [7.0, 18.0]], [["creak"], "tobias", 26.0, -14.0, [16.0, 40.0], [8.0, 20.0]],
		[["ship_bell"], "hall", 90.0, -14.0, [70.0, 110.0], [60.0, 90.0]],
	],
}

var town: BeyondTownBody
var _beds: Array = []           # [player, day dB, night dB]
var _next: Array = []           # seconds left, for each of NOW_AND_THEN
var _t := 0.0


## Everything a town plays, to be read beforehand and beside the game.
static func files(id: String) -> Array:
	var out := []
	if DisplayServer.get_name() == "headless":
		return out
	for b: Array in BEDS[id]:
		if not out.has(DIR % b[0]):
			out.append(DIR % b[0])
	for n: Array in NOW_AND_THEN[id]:
		for f: String in n[0]:
			out.append(DIR % f)
	return out


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		set_process(false)
		return
	for b: Array in BEDS[town.id]:
		var s: AudioStreamOggVorbis = load(DIR % b[0]).duplicate()
		s.loop = true
		var p := _player(s, b[1], b[2], &"Ambience")
		p.volume_db = -60.0
		p.play(randf() * s.get_length())
		_beds.append([p, b[3], b[4]])
	for n: Array in NOW_AND_THEN[town.id]:
		_next.append(randf_range(3.0, 9.0))


func _player(s: AudioStream, where: Variant, reach: float, bus: StringName) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = s
	p.unit_size = reach * 0.18
	p.max_distance = reach
	p.bus = bus if AudioServer.get_bus_index(bus) >= 0 else &"Master"
	add_child(p)
	if where is Vector3:
		p.position = where
	else:
		var a: Array = TownSpots.SPOTS[town.id][where]
		p.position = Vector3(a[0], a[1] + 1.4, a[2])
	return p


func _process(delta: float) -> void:
	for i in _next.size():
		_next[i] -= delta
		if _next[i] <= 0.0:
			_play(i)
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.25
	var night := town.night
	var calm := BeyondTowns.state(town.id)
	for b: Array in _beds:
		var p: AudioStreamPlayer3D = b[0]
		var want := lerpf(b[1], b[2], night)
		if town.id == "nevertide" and calm == "sea" and b[2] > b[1] + 20.0:
			want = b[2]                              # the sea has stayed
		p.volume_db = move_toward(p.volume_db, want, 5.0)


func _play(i: int) -> void:
	var n: Array = NOW_AND_THEN[town.id][i]
	var gap: Array = n[5] if town.night > 0.45 else n[4]
	if n[0][0] == "hark" and BeyondTowns.state("stillreed") == "gone":
		gap = []
	if gap.is_empty():
		_next[i] = 5.0
		return
	_next[i] = randf_range(gap[0], gap[1])
	var cam := get_viewport().get_camera_3d()
	if cam == null or cam.global_position.distance_to(global_position) > 160.0:
		return
	var p := _player(load(DIR % (n[0] as Array).pick_random()), n[1], n[2], &"Ambience")
	p.volume_db = n[3]
	p.pitch_scale = randf_range(0.95, 1.05)
	p.finished.connect(p.queue_free)
	p.play()
