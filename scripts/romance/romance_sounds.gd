extends RefCounted
## The few sounds of the romance scenes (audio/romance/, made by
## tools/music/romance_sounds.py): a knock, a note under the door, glass, a
## keepsake, and Thessaly's tune. While she plays, the town's music makes way.

const DB := {"knock": -9.0, "paper": -14.0, "glass": -10.0, "gift": -14.0, "heart": -13.0, "tune": -8.0, "song": -7.0}
const TUNES := ["tune", "song"]


static func play(at: Node, sound: String) -> AudioStreamPlayer:
	if at == null or not at.is_inside_tree():
		return null
	var p := AudioStreamPlayer.new()
	p.stream = load("res://audio/romance/%s.ogg" % sound)
	p.volume_db = DB.get(sound, -12.0)
	p.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
	at.add_child(p)
	p.finished.connect(p.queue_free)
	p.play()
	if sound in TUNES:
		_hush(at, p.stream.get_length())
	return p


static func play_at(at: Node3D, sound: String) -> void:
	var p := AudioStreamPlayer3D.new()
	p.stream = load("res://audio/romance/%s.ogg" % sound)
	p.volume_db = float(DB.get(sound, -12.0)) + 4.0
	p.unit_size = 6.0
	p.max_distance = 40.0
	p.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
	at.add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


## Turns the music down (an amplifier on its bus, so nobody's volume setting
## is touched) until the tune is over.
static func _hush(at: Node, secs: float) -> void:
	var bus := AudioServer.get_bus_index(&"Music")
	if bus < 0:
		return
	var amp := AudioEffectAmplify.new()
	amp.resource_name = "RomanceHush"
	AudioServer.add_bus_effect(bus, amp)
	var tw := at.create_tween()
	tw.tween_property(amp, "volume_db", -50.0, 0.8)
	tw.tween_interval(secs)
	tw.tween_property(amp, "volume_db", 0.0, 3.0)
	at.tree_exiting.connect(func() -> void: _let_go(amp), CONNECT_ONE_SHOT)
	tw.finished.connect(func() -> void: _let_go(amp))


static func _let_go(amp: AudioEffectAmplify) -> void:
	var bus := AudioServer.get_bus_index(&"Music")
	for i in range(AudioServer.get_bus_effect_count(bus) - 1, -1, -1):
		if AudioServer.get_bus_effect(bus, i) == amp:
			AudioServer.remove_bus_effect(bus, i)
