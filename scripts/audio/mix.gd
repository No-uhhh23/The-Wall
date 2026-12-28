extends RefCounted
## What sits on the sound channels: a hard ceiling on the way out, so nothing
## ever crackles, a squeeze on the effects, so a fight with thirty sounds at once
## isn't twice as loud as one with three, and the dip that lets speech through.
## Every effect carries a name and is put on once, however often this is asked.
##
## Channel volumes belong to the player's sliders and are never touched here.

## Never louder than this, with every slider all the way up.
const CEILING_DB := -1.0
## Only what is louder than this is squeezed: steps, doors and quiet rooms stay as they are.
const SQUEEZE_FROM_DB := -10.0
const SQUEEZE := 2.5
## How far each channel dips while somebody speaks to you.
const DIPS := {&"Music": -5.0, &"SFX": -5.0, &"Ambience": -3.0}
## The warning of a blow you can't block. It has the effects' slider but never dips.
const WARNING := &"Warning"
## The air beyond (BeyondAir): it goes through Ambience, dull under a roof.
const AIR := &"Air"
const ROOFED_HZ := 700.0
## How far the music steps back while a great moment rings (Moments).
const HUSH_DB := -3.0


## Called whenever a channel gets its volume.
static func dress(bus: StringName) -> void:
	var i := AudioServer.get_bus_index(bus)
	if i < 0:
		return
	match bus:
		&"Master":
			if _find(i, "Ceiling") == null:
				var top := AudioEffectHardLimiter.new()
				top.ceiling_db = CEILING_DB
				_put(i, top, "Ceiling")
		&"SFX":
			if _find(i, "Squeeze") == null:
				var squeeze := AudioEffectCompressor.new()
				squeeze.threshold = SQUEEZE_FROM_DB
				squeeze.ratio = SQUEEZE
				squeeze.attack_us = 8000.0      # the crack of a blow gets through
				squeeze.release_ms = 180.0
				_put(i, squeeze, "Squeeze")
			var w := AudioServer.get_bus_index(WARNING)
			if w < 0:
				AudioServer.add_bus()
				w = AudioServer.bus_count - 1
				AudioServer.set_bus_name(w, WARNING)
				AudioServer.set_bus_send(w, &"Master")
			AudioServer.set_bus_volume_db(w, AudioServer.get_bus_volume_db(i))
			AudioServer.set_bus_mute(w, AudioServer.is_bus_mute(i))
		&"Ambience":
			if AudioServer.get_bus_index(AIR) < 0:
				AudioServer.add_bus()
				var a := AudioServer.bus_count - 1
				AudioServer.set_bus_name(a, AIR)
				AudioServer.set_bus_send(a, bus)
				var dull := AudioEffectLowPassFilter.new()
				dull.cutoff_hz = 20500.0
				_put(a, dull, "Roof")
		&"Music":
			if _find(i, "MomentHush") == null:
				_put(i, AudioEffectAmplify.new(), "MomentHush")
	# Behind the squeeze, which would undo it. From the start: putting an effect on a
	# channel restarts the others there.
	if DIPS.has(bus) and _find(i, "VoiceDuck") == null:
		_put(i, AudioEffectAmplify.new(), "VoiceDuck")


## How far speech pushes everything else down, 0 (nobody speaks) to 1.
static func dip(much: float) -> void:
	for bus: StringName in DIPS:
		var i := AudioServer.get_bus_index(bus)
		var d := _find(i, "VoiceDuck") as AudioEffectAmplify if i >= 0 else null
		if d:
			d.volume_db = DIPS[bus] * much


## The music steps back for a great moment, 0 to 1.
static func hush(much: float) -> void:
	var i := AudioServer.get_bus_index(&"Music")
	var d := _find(i, "MomentHush") as AudioEffectAmplify if i >= 0 else null
	if d:
		d.volume_db = HUSH_DB * much


static func hushed() -> float:
	var i := AudioServer.get_bus_index(&"Music")
	var d := _find(i, "MomentHush") as AudioEffectAmplify if i >= 0 else null
	return d.volume_db / HUSH_DB if d else 0.0


## How much roof is over the listener, 0 to 1.
static func muffle(much: float) -> void:
	var i := AudioServer.get_bus_index(AIR)
	var d := _find(i, "Roof") as AudioEffectLowPassFilter if i >= 0 else null
	if d:
		d.cutoff_hz = 20500.0 * pow(ROOFED_HZ / 20500.0, much)


static func _find(bus: int, effect: String) -> AudioEffect:
	for k in AudioServer.get_bus_effect_count(bus):
		var e := AudioServer.get_bus_effect(bus, k)
		if e.resource_name == effect:
			return e
	return null


static func _put(bus: int, e: AudioEffect, effect: String) -> void:
	e.resource_name = effect
	AudioServer.add_bus_effect(bus, e)
