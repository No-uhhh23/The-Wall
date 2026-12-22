extends RefCounted
## Sounds of the shop: recordings from audio/sfx/alchemy/<name>_<n>.ogg, one of
## the takes at random. play() is at your ear, at() comes from a place.

const DIR := "res://audio/sfx/alchemy/"

static var _takes := {}      # name -> [AudioStream]
static var _last := {}


static func _pick(name: String) -> AudioStream:
	if not _takes.has(name):
		var list: Array = []
		var i := 1
		while ResourceLoader.exists("%s%s_%d.ogg" % [DIR, name, i]):
			list.append(load("%s%s_%d.ogg" % [DIR, name, i]))
			i += 1
		_takes[name] = list
	var all: Array = _takes[name]
	if all.is_empty():
		return null
	var n := randi() % all.size()
	if all.size() > 1 and n == _last.get(name, -1):
		n = (n + 1) % all.size()
	_last[name] = n
	return all[n]


static func _bus() -> StringName:
	return &"SFX" if AudioServer.get_bus_index(&"SFX") >= 0 else &"Master"


static func play(from: Node, name: String, pitch := 1.0, db := -10.0) -> void:
	var s := _pick(name)
	if s == null or from == null or not from.is_inside_tree():
		return
	var p := AudioStreamPlayer.new()
	p.stream = s
	p.pitch_scale = pitch
	p.volume_db = db
	p.bus = _bus()
	from.add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


## A sound that goes on (boil, fire, pour): starts silent, for the caller to raise.
static func bed(from: Node, name: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	var s := _pick(name)
	if s is AudioStreamOggVorbis:
		s = s.duplicate()
		s.loop = true
	p.stream = s
	p.volume_db = -60.0
	p.bus = _bus()
	from.add_child(p)
	p.play()
	return p


static func at(from: Node, name: String, where: Vector3, pitch := 1.0, db := -6.0) -> void:
	var s := _pick(name)
	if s == null or from == null or not from.is_inside_tree():
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = s
	p.pitch_scale = pitch
	p.volume_db = db
	p.unit_size = 5.0
	p.max_distance = 30.0
	p.bus = _bus()
	from.add_child(p)
	p.global_position = where
	p.finished.connect(p.queue_free)
	p.play()
