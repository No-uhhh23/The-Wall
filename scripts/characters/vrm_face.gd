extends RefCounted
## A living face for the VRM people: blinks, lips that follow the voice coming
## out of them, and a mood. VrmBody ticks it, and only for people near the
## camera, so a crowd costs nothing.
##
##   VrmFace.set_mood(adventurer, "joy")      # joy fun soft sorrow surprised angry, "" = at rest
##   VrmFace.shut_eyes(adventurer, true)
##
## The shapes are VRoid's own (Fcl_*). Lips: PeopleVoice plays each line from
## a player under the speaker (TalkVoice, BarkVoice); what the Voice bus is
## sounding right now opens the mouth, and how bright it is picks the vowel.

const NEAR := 14.0
## mood -> shapes held while it lasts
const MOODS := {
	"joy": {"Fcl_ALL_Joy": 0.62},
	"fun": {"Fcl_ALL_Fun": 0.8},
	"soft": {"Fcl_ALL_Fun": 0.42, "Fcl_EYE_Close": 0.14},
	"sorrow": {"Fcl_ALL_Sorrow": 0.75},
	"surprised": {"Fcl_ALL_Surprised": 0.6},
	"angry": {"Fcl_ALL_Angry": 0.6},
}
const VOWELS := ["Fcl_MTH_A", "Fcl_MTH_I", "Fcl_MTH_U", "Fcl_MTH_E", "Fcl_MTH_O"]
const VOICES := ["TalkVoice", "BarkVoice"]

static var _ears: AudioEffectSpectrumAnalyzerInstance
static var _ears_bus := -2
static var _heard := {}      # this frame's loudness and brightness, worked out once
static var _heard_at := -1
static var _peak := 0.02

var body: Node3D             # the Adventurer (or whoever holds the look)
var mesh: MeshInstance3D
var mood := ""
var shut := false            # eyes held closed
var rest := {}               # shapes that are always a little in: the heavy lids of the old (VrmBody.vary)
var _at := {}                # shape -> index in the mesh
var _now := {}               # shape -> how far in it is
var _blink_in := 2.0
var _blink := -1.0
var _again := false


## The face of a model VrmBody has just put on, or null if it has none.
static func on(model: Node3D, who: Node3D) -> RefCounted:
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh is ArrayMesh and mi.find_blend_shape_by_name("Fcl_EYE_Close") >= 0:
			var f = load("res://scripts/characters/vrm_face.gd").new()
			f.mesh = mi
			f.body = who
			f._blink_in = randf_range(0.5, 4.0)
			for i in mi.get_blend_shape_count():
				f._at[String((mi.mesh as ArrayMesh).get_blend_shape_name(i))] = i
			return f
	return null


static func of(who: Node) -> RefCounted:
	if who == null or not is_instance_valid(who) or not who.get("look"):
		return null
	var vb: Node = who.look.get_node_or_null("VrmBody")
	return vb.face if vb else null


static func set_mood(who: Node, m: String) -> void:
	var f := of(who)
	if f:
		f.mood = m


static func shut_eyes(who: Node, on_: bool) -> void:
	var f := of(who)
	if f:
		f.shut = on_


## Shapes this face never quite loses.
func settle(shapes: Dictionary) -> void:
	rest = shapes
	for k: String in rest:
		if _at.has(k) and is_instance_valid(mesh):
			_now[k] = rest[k]
			mesh.set_blend_shape_value(_at[k], rest[k])


func tick(delta: float) -> void:
	if not is_instance_valid(mesh):
		return
	var want: Dictionary = (MOODS.get(mood, {}) as Dictionary).duplicate()
	var lids := _lids(delta)
	for k: String in rest:
		want[k] = maxf(float(want.get(k, 0.0)), rest[k])
	want["Fcl_EYE_Close"] = maxf(float(want.get("Fcl_EYE_Close", 0.0)), lids * (0.55 if mood == "joy" else 1.0))
	var talk := _mouth()
	if not talk.is_empty():
		# a smile gives way to the words, or the lips would open twice
		for k: String in want:
			if k.begins_with("Fcl_ALL"):
				want[k] = float(want[k]) * (1.0 - 0.35 * float(talk.open))
		for k: String in VOWELS:
			want[k] = talk.get(k, 0.0)
	for k: String in _at:
		var goal := float(want.get(k, 0.0))
		var cur := float(_now.get(k, 0.0))
		if goal == cur:
			continue
		var rate := 26.0 if k.begins_with("Fcl_MTH") else (60.0 if k == "Fcl_EYE_Close" else 5.0)
		cur = lerpf(cur, goal, 1.0 - exp(-rate * delta))
		if absf(cur - goal) < 0.004:
			cur = goal
		_now[k] = cur
		mesh.set_blend_shape_value(_at[k], cur)


## 0 open .. 1 shut. Every few seconds, now and then twice.
func _lids(delta: float) -> float:
	if shut:
		return 1.0
	if _blink < 0.0:
		_blink_in -= delta
		if _blink_in <= 0.0:
			_blink = 0.0
		return 0.0
	_blink += delta
	if _blink > 0.17:
		_blink = -1.0
		_again = not _again and randf() < 0.18
		_blink_in = 0.12 if _again else randf_range(2.2, 6.0)
		return 0.0
	return clampf(minf(_blink / 0.05, (0.17 - _blink) / 0.08), 0.0, 1.0)


func _mouth() -> Dictionary:
	if not is_instance_valid(body):
		return {}
	var speaking := false
	for n: String in VOICES:
		var p := body.get_node_or_null(n) as AudioStreamPlayer3D
		if p and p.playing:
			speaking = true
			break
	if not speaking:
		return {}
	var h := _listen()
	var o: float = h.open
	var b: float = h.bright
	# dark and round to bright and wide: U O A E I
	var out := {"open": o}
	var wide := b * 4.0
	var shapes := ["Fcl_MTH_U", "Fcl_MTH_O", "Fcl_MTH_A", "Fcl_MTH_E", "Fcl_MTH_I"]
	var i := clampi(int(wide), 0, 3)
	var t := clampf(wide - i, 0.0, 1.0)
	out[shapes[i]] = o * (1.0 - t)
	out[shapes[i + 1]] = o * t
	return out


## What the Voice bus is sounding: how open (0..1) and how bright (0..1).
static func _listen() -> Dictionary:
	var frame := Engine.get_process_frames()
	if frame == _heard_at:
		return _heard
	_heard_at = frame
	_heard = {"open": 0.0, "bright": 0.5}
	var bus := AudioServer.get_bus_index(&"Voice")
	if bus < 0:
		return _heard
	if _ears == null or bus != _ears_bus:
		_ears_bus = bus
		_ears = null
		for i in AudioServer.get_bus_effect_count(bus):
			if AudioServer.get_bus_effect(bus, i) is AudioEffectSpectrumAnalyzer:
				_ears = AudioServer.get_bus_effect_instance(bus, i)
		if _ears == null:
			var fx := AudioEffectSpectrumAnalyzer.new()
			fx.buffer_length = 0.2
			fx.fft_size = AudioEffectSpectrumAnalyzer.FFT_SIZE_1024
			AudioServer.add_bus_effect(bus, fx)
			_ears = AudioServer.get_bus_effect_instance(bus, AudioServer.get_bus_effect_count(bus) - 1)
	if _ears == null:
		return _heard
	var low := _ears.get_magnitude_for_frequency_range(250.0, 900.0).length()
	var high := _ears.get_magnitude_for_frequency_range(1400.0, 3600.0).length()
	var loud := low + high
	# the loudest lately is a wide-open mouth, however far off the speaker stands
	_peak = maxf(_peak * 0.998, maxf(loud, 0.0004))
	_heard.open = clampf((loud / _peak - 0.06) * 1.5, 0.0, 1.0) * 0.85
	_heard.bright = clampf(high / maxf(loud, 0.000001) * 2.2, 0.0, 1.0)
	return _heard
