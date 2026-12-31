extends Node
## Hoofbeats and paws in time with the mount's legs, on whatever ground is
## under them; wingbeats in the air; a greeting, a snort, a call at the gallop.

signal heard(what: AudioStream, db: float, pitch: float)     # every sound a foot makes (tests)

const Voices := preload("res://scripts/polish/voices.gd")
const Foley := preload("res://scripts/polish/foley.gd")
const Gait := preload("res://scripts/mounts/mount_gait.gd")
const Sprawl := preload("res://scripts/mounts/mount_sprawl.gd")
const LEGS := ["fl", "fr", "hl", "hr"]
const VOICE := {"kirin": "horse", "ram": "bellow", "wolf": "beast", "lizard": "rumble", "griffin": "bird", "drake": "beast"}
const HARD := ["stone", "cobble", "rock", "wood", "bridge", "metal", "ice"]
## Hard ground with a voice of its own under the foot. Stone has none: a shoe on
## stone laid under a hoof is a knock too many.
const HOLLOW := ["wood", "bridge", "metal", "ice"]
## Under everything else you do, like Footsteps.LEVEL.
const LEVEL := -11.0
## How deep a foot sounds next to the recordings.
const DEEP := {"drake": 0.72, "lizard": 0.76, "griffin": 0.9}

var player: Node3D
var beats := 0                 # footfalls so far (tests)
var _mount: Mount
var _was := [0.0, 0.0, 0.0, 0.0]     # each leg's place in its stride
var _rest := [0.0, 0.0, 0.0, 0.0]
var _thump := 0.0              # a lizard's two feet landing this close are one thump
var _ground := "dirt"
var _flap := 0.0
var _ridden := false
var _fast := false
var _idle := 6.0
var _find := 0.0
var _feet: Array[AudioStreamPlayer3D] = []
var _next := 0
var _own: Array[AudioStreamPlayer] = []      # the feet of the one you ride
var _own_next := 0
var _lead := 0.03
var _lead_in := 0.0
var _phase := 0.0
var _rate := 0.0               # strides a second
var _mouth: AudioStreamPlayer3D


func _ready() -> void:
	for i in 7:
		var p := AudioStreamPlayer3D.new()
		p.bus = Foley.bus()
		p.unit_size = 7.0
		p.max_distance = 45.0
		p.attenuation_filter_db = -8.0
		add_child(p)
		_feet.append(p)
	for i in 6:
		_own.append(Foley.close_player(self))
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
					_mount.sensed.connect(_low_call)
					_mount.stroked.connect(_low_call)
					_mount.arrived.connect(_low_call)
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
			_say(_voice() if not rig.hooved else "snort", "call" if not rig.hooved else "idle", -6.0)
	var fast := rig._gallop > 0.6 and rig._speed > 5.0
	if fast and not _fast and randf() < 0.5:
		_say(_voice(), "call", -5.0)
	_fast = fast
	_idle -= delta
	if _idle <= 0.0:
		_idle = randf_range(12.0, 34.0)
		if rig.fly < 0.5:
			_say("snort" if rig.hooved else _voice(), "idle", -10.0)
	if rig.fly > 0.5:
		_wings(rig)
	elif rig._speed > 0.6 and not rig.airborne:
		_steps(rig, delta)


## Not the call of the gallop: quiet, for you alone.
func _low_call() -> void:
	_say("snort" if _mount.rig.hooved else _voice(), "idle", -5.0)
	_idle = randf_range(12.0, 34.0)


func _voice() -> String:
	return _mount.rig.look.get("voice", VOICE.get(_mount.rig.kind, "beast"))


## Every leg, as its foot comes down: the foot itself, and the ground answering
## under the forefeet (a second one under the hinds is only clutter).
func _steps(rig: MountRig, delta: float) -> void:
	_lead_in -= delta
	if _lead_in <= 0.0:
		_lead_in = 1.0
		_lead = Foley.lead()
	var rate := (rig._phase - _phase) / maxf(delta, 0.001)
	_phase = rig._phase
	if rate >= 0.0 and rate < 8.0:      # not the wrap, not a mount just mounted
		_rate = lerpf(_rate, rate, 0.4)
	var ahead := rig._phase + _rate * _lead      # where the legs are when a sound started now is heard
	_thump -= delta
	for leg in 4:
		var at: float
		if rig._gait:
			at = ahead + Gait.offset(LEGS[leg], rig.hooved, rig._trot, rig._gallop)
		else:
			at = ahead + Sprawl.offset(LEGS[leg], rig._gallop)
		var down: bool = floori(at) > floori(_was[leg]) and at - _was[leg] < 0.5
		if at > _was[leg] or _was[leg] - at > 0.5:      # slowing down pulls it back: no new step
			_was[leg] = at
		_rest[leg] -= delta
		if not down or _rest[leg] > 0.0:
			continue
		_rest[leg] = 0.12
		beats += 1
		if rig._gait == null:                # its feet land in pairs: one heavy thump each
			if _thump > 0.0:
				continue
			_thump = 0.08
		if leg < 2 or rig._gait == null:
			var feet: Node = get_parent().get_node_or_null("Footsteps")
			_ground = feet.surface_under(_mount.rider if _ridden else _mount) if feet else "dirt"
		if _ground == "water":      # WaterWorld splashes for it
			continue
		_land(rig, _ground, lerpf(-9.0, -6.5, rig._gallop) + randf_range(-1.5, 0.5), leg < 2 or rig._gait == null)


func _land(rig: MountRig, ground: String, db: float, fore: bool) -> void:
	var hard := ground in HARD
	var own := db + float(Foley.GROUND.get(ground, 0.0))
	var pitch: float = randf_range(0.94, 1.06) * float(DEEP.get(rig.look.get("id", ""), DEEP.get(rig.kind, 1.0))) / maxf(sqrt(rig.size), 0.7)
	if not fore:
		db -= 1.5
	if rig.hooved:
		_foot(Foley.step("hoof_hard" if hard else "hoof"), db - (2.0 if hard else 0.0), pitch)
	else:
		_foot(Foley.step("paw"), db - 1.0, pitch)
		if hard and fore:
			_foot(Foley.step("claw"), db - 10.0, pitch)
	if fore and (not hard or ground in HOLLOW):
		_foot(Foley.step(ground), own - 5.0, randf_range(0.82, 0.92))


func _wings(rig: MountRig) -> void:
	var beat := floorf(rig._flap / TAU)
	if beat != _flap:
		_flap = beat
		if rig._flap_amp > 0.25 and DisplayServer.get_name() != "headless":
			_foot(Foley.stream("wing"), -5.0 - LEVEL + 4.0 * rig._flap_amp, randf_range(0.85, 1.0))


func _foot(s: AudioStream, db: float, pitch: float) -> void:
	heard.emit(s, db, pitch)
	if DisplayServer.get_name() == "headless":
		return
	db += LEVEL
	if _ridden:
		var o := _own[_own_next]
		_own_next = (_own_next + 1) % _own.size()
		o.stream = s
		o.volume_db = db
		o.pitch_scale = pitch
		o.play()
		return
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
	_mouth.volume_db = db - 4.0          # heard often: under a monster's call
	_mouth.pitch_scale = randf_range(0.94, 1.06) / maxf(sqrt(_mount.rig.size), 0.7) * (0.62 if _mount.rig.look.get("id", "") == "drake" else 1.0)
	_mouth.global_position = _mount.rig.global_position + Vector3(0, 1.6, 0)
	_mouth.play()
