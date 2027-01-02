extends RefCounted
## A living face for the VRM people: blinks, lips that follow the voice coming
## out of them, and a mood. VrmBody ticks it, and only for people near the
## camera, so a crowd costs nothing.
##
##   VrmFace.set_mood(adventurer, "joy")      # joy fun soft sorrow surprised angry, "" = at rest
##   VrmFace.shut_eyes(adventurer, true)
##
## The shapes are VRoid's own (Fcl_*). Lips: every recorded line comes with the sounds heard in it and
## when (audio/voices/<voice>.mouth, tools/voices/mouths.py). PeopleVoice lays them out as a track on the
## player it speaks from (TalkVoice, BarkVoice: meta MOUTH), and the lips go by where that player is.
## Words that only stand on the screen are mimed from their letters (mime(), meta MIME).

const NEAR := 14.0
const NEAR_TALKING := 30.0      # a moving mouth is seen from further off; barks carry 26 m
## mood -> shapes held while it lasts
const MOODS := {
	"joy": {"Fcl_ALL_Joy": 0.62},
	"fun": {"Fcl_ALL_Fun": 0.8},
	"soft": {"Fcl_ALL_Fun": 0.42, "Fcl_EYE_Close": 0.14},
	"sorrow": {"Fcl_ALL_Sorrow": 0.75},
	"surprised": {"Fcl_ALL_Surprised": 0.6},
	"angry": {"Fcl_ALL_Angry": 0.6},
}
const VOWELS: Array[String] = ["Fcl_MTH_A", "Fcl_MTH_I", "Fcl_MTH_U", "Fcl_MTH_E", "Fcl_MTH_O"]
const VOICES := ["TalkVoice", "BarkVoice"]
const MOUTH := &"mouth"      # on a voice: [PackedFloat32Array seconds, PackedByteArray shape | loudness << 5]
const MIME := &"mime"        # on a body: [msec it began, track]
## How far in A I U E O are for each group of sounds; the order of SOUNDS in tools/voices/mouths.py.
## A second row is where a gliding sound ends. Lips shut = none of them.
const SHAPES := [
	[[0.0, 0.0, 0.0, 0.0, 0.0]],       # a pause
	[[0.0, 0.0, 0.0, 0.0, 0.0]],       # m b p
	[[0.0, 0.22, 0.08, 0.0, 0.0]],     # f v
	[[0.12, 0.0, 0.0, 0.3, 0.0]],      # th
	[[0.08, 0.2, 0.0, 0.18, 0.0]],     # t d n l
	[[0.0, 0.5, 0.0, 0.06, 0.0]],      # s z
	[[0.0, 0.1, 0.55, 0.0, 0.0]],      # sh ch j
	[[0.14, 0.0, 0.0, 0.2, 0.0]],      # k g ng h y
	[[0.0, 0.0, 0.42, 0.14, 0.0]],     # r
	[[0.0, 0.0, 0.8, 0.0, 0.0]],       # w
	[[0.9, 0.0, 0.0, 0.0, 0.0]],       # father
	[[0.62, 0.0, 0.0, 0.34, 0.0]],     # cat
	[[0.42, 0.0, 0.0, 0.1, 0.0]],      # about
	[[0.2, 0.0, 0.0, 0.62, 0.0]],      # bed
	[[0.1, 0.0, 0.36, 0.2, 0.0]],      # bird
	[[0.1, 0.5, 0.0, 0.14, 0.0]],      # bit
	[[0.0, 0.9, 0.0, 0.0, 0.0]],       # see
	[[0.1, 0.0, 0.55, 0.0, 0.12]],     # book
	[[0.0, 0.0, 0.9, 0.0, 0.0]],       # too
	[[0.9, 0.0, 0.0, 0.0, 0.0], [0.1, 0.65, 0.0, 0.0, 0.0]],       # my
	[[0.9, 0.0, 0.0, 0.0, 0.0], [0.0, 0.0, 0.7, 0.0, 0.1]],        # now
	[[0.1, 0.0, 0.0, 0.75, 0.0], [0.0, 0.7, 0.0, 0.0, 0.0]],       # day
	[[0.0, 0.0, 0.0, 0.0, 0.85], [0.0, 0.0, 0.72, 0.0, 0.0]],      # go
	[[0.0, 0.0, 0.0, 0.0, 0.85], [0.0, 0.65, 0.0, 0.0, 0.0]],      # boy
]
const FIRST_VOWEL := 10
const JAW: Array[float] = [0.013, 0.002, 0.004, 0.007, 0.011]      # m a beard goes down for each: less than the lip, or bare skin shows above it
const FADE := 0.09      # s the lips take from one shape to the next
const LEAD := 0.03      # they are in place a little before the sound
## Letters to shapes, for words nobody recorded. Two letters are tried before one.
const LETTERS := {
	"th": 3, "sh": 6, "ch": 6, "wh": 9, "ph": 2, "ng": 7, "ck": 7, "ee": 16, "ea": 16, "oo": 18, "ou": 20, "ow": 20,
	"ai": 21, "ay": 21, "oa": 22, "oi": 23, "oy": 23, "er": 14, "ir": 14, "ur": 14, "ew": 18, "ie": 16, "au": 10, "aw": 10,
	"a": 11, "b": 1, "c": 7, "d": 4, "e": 13, "f": 2, "g": 7, "h": 7, "i": 15, "j": 6, "k": 7, "l": 4, "m": 1, "n": 4,
	"o": 10, "p": 1, "q": 7, "r": 8, "s": 5, "t": 4, "u": 12, "v": 2, "w": 9, "x": 5, "y": 16, "z": 5,
}
const LETTERS_A_SECOND := 14.0

static var _late := -1.0      # s between mixing a sound and hearing it

var body: Node3D             # the Adventurer (or whoever holds the look)
var mesh: MeshInstance3D
var mood := ""
var shut := false            # eyes held closed
var beard: ShaderMaterial    # goes down with the lower lip, or it would hide the open mouth
var _jaw := 0.0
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
	var lips := _mouth()
	if not lips.is_empty():
		# a smile gives way to the words, or the lips would never meet
		for k: String in want:
			if k.begins_with("Fcl_ALL"):
				want[k] = float(want[k]) * 0.6
		for i in 5:
			want[VOWELS[i]] = lips[i]
	for k: String in _at:
		var goal := float(want.get(k, 0.0))
		var cur := float(_now.get(k, 0.0))
		if goal == cur:
			continue
		if k.begins_with("Fcl_MTH") and not lips.is_empty():
			cur = goal      # the track is smooth already
		else:
			var rate := 20.0 if k.begins_with("Fcl_MTH") else (60.0 if k == "Fcl_EYE_Close" else 5.0)
			cur = lerpf(cur, goal, 1.0 - exp(-rate * delta))
			if absf(cur - goal) < 0.004:
				cur = goal
		_now[k] = cur
		mesh.set_blend_shape_value(_at[k], cur)
	_chin()


## The beard follows the mouth.
func _chin() -> void:
	if beard == null:
		return
	var down := 0.0
	for i in 5:
		down += JAW[i] * float(_now.get(VOWELS[i], 0.0))
	if absf(down - _jaw) > 0.0002 or (down == 0.0 and _jaw != 0.0):
		_jaw = down
		beard.set_shader_parameter("jaw_drop", down)


## Out of sight or too far off: nobody is left standing with an open mouth.
func hush() -> void:
	for k in VOWELS:
		if float(_now.get(k, 0.0)) != 0.0 and is_instance_valid(mesh):
			_now[k] = 0.0
			mesh.set_blend_shape_value(_at[k], 0.0)
	_chin()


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


## The voice that is speaking out of them now, or null.
func _voice() -> AudioStreamPlayer3D:
	for n: String in VOICES:
		var p := body.get_node_or_null(n) as AudioStreamPlayer3D
		if p and p.playing and p.has_meta(MOUTH):
			return p
	return null


func talking() -> bool:
	return is_instance_valid(body) and (body.has_meta(MIME) or _voice() != null)


## How far in A I U E O are now; empty when they say nothing.
func _mouth() -> PackedFloat32Array:
	if not is_instance_valid(body):
		return PackedFloat32Array()
	var p := _voice()
	if p:
		if _late < 0.0:
			_late = clampf(AudioServer.get_output_latency(), 0.0, 0.2)      # slow to ask, so once
		return at(p.get_meta(MOUTH), p.get_playback_position() + AudioServer.get_time_since_last_mix() - _late + LEAD)
	if body.has_meta(MIME):
		var m: Array = body.get_meta(MIME)
		var t := (Time.get_ticks_msec() - int(m[0])) / 1000.0
		if t <= (m[1][0] as PackedFloat32Array)[-1]:
			return at(m[1], t)
		body.remove_meta(MIME)
	return PackedFloat32Array()


## A I U E O at `t` seconds into a track.
static func at(track: Array, t: float) -> PackedFloat32Array:
	var times: PackedFloat32Array = track[0]
	var keys: PackedByteArray = track[1]
	var next := times.bsearch(t, false)      # the first key after t
	var begun := times[next - 1] if next > 0 else t - 1.0
	var ends := times[next] if next < times.size() else t + 1.0
	var out := _shape(keys[next - 1], (t - begun) / maxf(ends - begun, 0.02)) if next > 0 else _shape(0, 0.0)
	if next < times.size():
		var k := smoothstep(ends - minf(FADE, (ends - begun) * 0.7), ends, t)
		if k > 0.0:
			var to := _shape(keys[next], 0.0)
			for i in 5:
				out[i] = lerpf(out[i], to[i], k)
	return out


static func _shape(key: int, along: float) -> PackedFloat32Array:
	var n := key & 31
	var rows: Array = SHAPES[n] if n < SHAPES.size() else SHAPES[0]
	var loud := lerpf(0.6, 1.0, (key >> 5) / 7.0) if n >= FIRST_VOWEL else 1.0
	var glide := smoothstep(0.25, 0.85, along) if rows.size() > 1 else 0.0
	var out := PackedFloat32Array()
	for i in 5:
		out.append(lerpf(rows[0][i], rows[-1][i], glide) * loud)
	return out


## They say words nobody recorded: the lips go by the letters.
static func mime(who: Node, text: String) -> void:
	var f := of(who)
	if f and f.body == who:
		var track := track_of(text)
		if (track[0] as PackedFloat32Array).size() > 1:
			who.set_meta(MIME, [Time.get_ticks_msec(), track])


static func unmime(who: Node) -> void:
	if who and who.has_meta(MIME):
		who.remove_meta(MIME)


## A track made from the letters alone; `length` in seconds, or as long as the words take.
static func track_of(text: String, length := 0.0) -> Array:
	var times := PackedFloat32Array()
	var keys := PackedByteArray()
	var low := text.to_lower()
	var t := 0.1
	var i := 0
	while i < low.length():
		var two: int = LETTERS.get(low.substr(i, 2), 0)
		var n: int = two if two else LETTERS.get(low[i], 0)
		var silent := n == 13 and i > 1 and not LETTERS.has(low.substr(i + 1, 1)) and LETTERS.has(low[i - 2])      # the e of "stone"
		if n and not silent and (keys.is_empty() or keys[-1] & 31 != n):
			times.append(t)
			keys.append(n | 6 << 5)
			t += (2.0 if two else 1.0) / LETTERS_A_SECOND
		elif low[i] in ".,;:!?":
			times.append(t)
			keys.append(0)
			t += 0.25
		i += 2 if two else 1
	times.append(t)
	keys.append(0)
	if length > 0.0:
		for j in times.size():
			times[j] *= length / t
	return [times, keys]
