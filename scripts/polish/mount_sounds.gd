extends Node
## Hoofbeats and paws in time with the mount's legs, on whatever ground is
## under them; wingbeats in the air; a greeting, a snort, a call at the gallop.

const Voices := preload("res://scripts/polish/voices.gd")
const Foley := preload("res://scripts/polish/foley.gd")
const WALK := [0.0, 0.5, 0.75, 0.25]       # MountRig's leg offsets: fl fr hl hr
const GALLOP := [0.62, 0.72, 0.0, 0.1]
const VOICE := {"kirin": "horse", "ram": "bellow", "wolf": "beast", "lizard": "rumble", "griffin": "bird", "drake": "beast"}
const HOOVED := ["kirin", "ram"]
const HARD := ["stone", "cobble", "rock", "wood", "bridge", "metal", "ice"]

var player: Node3D
var beats := 0                 # footfalls so far (tests)
var _mount: Mount
var _last := 0.0
var _flap := 0.0
var _ridden := false
var _fast := false
var _idle := 6.0
var _find := 0.0
var _feet: Array[AudioStreamPlayer3D] = []
var _next := 0
var _mouth: AudioStreamPlayer3D


func _ready() -> void:
	for i in 7:
		var p := AudioStreamPlayer3D.new()
		p.bus = Foley.bus()
		p.unit_size = 7.0
		p.max_distance = 45.0
		add_child(p)
		_feet.append(p)
	_mouth = _feet.pop_back()
	_mouth.unit_size = 9.0


func _process(delta: float) -> void:
	if not is_instance_valid(_mount):
		_find -= delta
		if _find <= 0.0:
			_find = 1.5
			for c in get_parent().get_children():
				if c is Mount:
					_mount = c
					if DisplayServer.get_name() != "headless":
						Voices.warm(_voice())
						Voices.warm("snort")
		return
	var rig: MountRig = _mount.rig
	if rig == null:
		return
	var up: bool = _mount.is_ridden()
	if up != _ridden:
		_ridden = up
		if up:
			_say(_voice() if not rig.kind in HOOVED else "snort", "call" if not rig.kind in HOOVED else "idle", -6.0)
	var fast := rig._gallop > 0.6 and rig._speed > 5.0
	if fast and not _fast and randf() < 0.5:
		_say(_voice(), "call", -5.0)
	_fast = fast
	_idle -= delta
	if _idle <= 0.0:
		_idle = randf_range(12.0, 34.0)
		if rig.fly < 0.5:
			_say("snort", "idle", -10.0)
	if rig.fly > 0.5:
		_wings(rig)
	elif rig._speed > 0.6 and not rig.airborne:
		_steps(rig)
	_last = rig._phase


func _voice() -> String:
	return VOICE.get(_mount.rig.kind, "beast")


## A leg lands when its swing passes a quarter turn.
func _steps(rig: MountRig) -> void:
	if rig._phase <= _last or rig._phase - _last > 0.5:
		return
	for leg in 4:
		var off := lerpf(WALK[leg], GALLOP[leg], rig._gallop) - 0.25
		if floori(rig._phase + off) == floori(_last + off):
			continue
		beats += 1
		if DisplayServer.get_name() == "headless":
			continue
		var feet: Node = get_parent().get_node_or_null("Footsteps")
		var ground: String = feet.surface_under(_mount.rider if _ridden else _mount) if feet else "dirt"
		var db := lerpf(-11.0, -2.0, rig._gallop) + (0.0 if leg < 2 else -1.5)
		if ground == "water":      # WaterWorld splashes for it
			continue
		_foot(Foley.step(ground), db + float(Foley.GROUND.get(ground, 0.0)), randf_range(0.66, 0.76))
		if rig.kind in HOOVED:
			_foot(Foley.stream("hoof"), db + (-1.0 if ground in HARD else -10.0), randf_range(0.9, 1.1) / maxf(rig.size, 0.5))


func _wings(rig: MountRig) -> void:
	var beat := floorf(rig._flap / TAU)
	if beat != _flap:
		_flap = beat
		if rig._flap_amp > 0.25 and DisplayServer.get_name() != "headless":
			_foot(Foley.stream("wing"), -5.0 + 4.0 * rig._flap_amp, randf_range(0.85, 1.0))


func _foot(s: AudioStream, db: float, pitch: float) -> void:
	var p := _feet[_next]
	_next = (_next + 1) % _feet.size()
	p.stream = s
	p.volume_db = db
	p.pitch_scale = pitch
	p.global_position = _mount.rig.global_position
	p.play()


func _say(kind: String, act: String, db: float) -> void:
	if DisplayServer.get_name() == "headless" or _mouth.playing:
		return
	var s := Voices.get_stream(kind, act)
	if s == null:
		return
	_mouth.stream = s
	_mouth.volume_db = db
	_mouth.pitch_scale = randf_range(0.94, 1.06) / maxf(sqrt(_mount.rig.size), 0.7) * (0.62 if _mount.rig.kind == "drake" else 1.0)
	_mouth.global_position = _mount.rig.global_position + Vector3(0, 1.6, 0)
	_mouth.play()
