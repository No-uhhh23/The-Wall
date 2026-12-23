extends Node
## What you hear from the monsters near you: a call when they notice you, effort
## when they strike, pain, death, a mutter now and then, and the attack itself
## (teeth, claws, slams, breath, what they throw, heavy feet, wings). It only
## watches: state, health and the attack timeline (`_attack`, `_attack_struck`,
## `_attack_landed`), plus MobRig's `sound_beat(name, strength)` signal for the
## moments only the animation knows (footfall, jaw_close, swing, ground_hit, wing).
##
## Every sound comes from the monster's body and follows it, fades and dulls
## with distance, and is louder only for bosses. The files are all equally loud
## (see tools/sfx/mobs/build.py), so the numbers here are the whole mix.

const Voices := preload("res://scripts/polish/voices.gd")
const Foley := preload("res://scripts/polish/foley.gd")
const NEAR := 46.0
const NEAR_BOSS := 90.0
const TICK := 0.05
const LEVEL := {"call": -5.0, "strike": -8.0, "hurt": -8.0, "death": -5.0, "idle": -15.0, "fx": -7.0, "step": -13.0, "wing": -14.0}
const REST := {"call": 4.0, "strike": 0.9, "hurt": 0.45, "death": 0.0, "idle": 0.0}   # s before the same mob says that again
## s before ANY monster of this voice says it again, so a pack does not shout in unison
const CHORUS := {"call": 0.7, "strike": 0.12, "hurt": 0.15, "death": 0.05, "idle": 5.0}
const VOICES := 10             # players for throats
const FX := 10                 # players for blows, breath and feet
const REACH := {"small": [6.0, 60.0], "boss": [11.0, 120.0]}   # unit size, silent beyond (m)
## Made of glass or ice though they carry no crystals
const GLASSY: Array[StringName] = [&"prism_wisp", &"frostwisp", &"glacier_wyrm", &"rimecoil"]
const HEAVY := 1.6             # monsters this big hit and step like it

var player: Node3D
var said := {}                 # act -> times (tests)
var played := {}               # fx name -> times (tests)
var _near: Array = []          # WeakRef
var _seen := {}                # mob id -> what it was doing last time, its voice, when it may speak again
var _pool: Array[AudioStreamPlayer3D] = []
var _fx_pool: Array[AudioStreamPlayer3D] = []
var _follow := {}              # player -> [WeakRef mob, height]
var _chorus := {}              # "kind_act" -> time it may be said again
var _t := 0.0
var _scan := 0.0
var _clock := 0.0


func _ready() -> void:
	for i in VOICES + FX:
		var p := AudioStreamPlayer3D.new()
		p.bus = Foley.bus()
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p.attenuation_filter_cutoff_hz = 7000.0
		p.attenuation_filter_db = -14.0   # the glass things live up there: dull them, do not erase them
		p.panning_strength = 1.4
		p.max_db = 0.0         # nose to nose is as loud as it gets
		add_child(p)
		(_pool if i < VOICES else _fx_pool).append(p)


func _exit_tree() -> void:
	Voices.finish()


func _process(delta: float) -> void:
	_clock += delta
	_t -= delta
	_scan -= delta
	if not is_instance_valid(player) or not player.is_inside_tree():
		return
	for p: AudioStreamPlayer3D in _follow.keys():
		var f: Array = _follow[p]
		var body := (f[0] as WeakRef).get_ref() as Node3D
		if not p.playing or body == null or not body.is_inside_tree():
			_follow.erase(p)
		else:
			p.global_position = body.global_position + Vector3(0, f[1], 0)
	if _t > 0.0:
		return
	_t = TICK
	if _scan <= 0.0:
		_scan = 0.6
		_look()
	for ref: WeakRef in _near:
		var m := ref.get_ref() as Mob
		if m and m.is_inside_tree():
			_listen(m)


func _look() -> void:
	if not Voices.listed():   # still listing the recordings on a worker: look again next scan
		return
	_near.clear()
	var keep := {}
	for n in get_tree().get_nodes_in_group("mobs"):
		var m := n as Mob
		if m == null:
			continue
		var r: float = NEAR_BOSS if m.is_boss else NEAR
		if m.global_position.distance_squared_to(player.global_position) > r * r:
			continue
		var id := m.get_instance_id()
		var ref: WeakRef = weakref(m)
		_near.append(ref)
		if not _seen.has(id):
			var kind := Voices.kind_of(m.def, m.mob_id)
			_seen[id] = {"state": m.state, "health": m.health, "next": {}, "kind": kind, "pitch": Voices.pitch_of(m.def, kind),
				"idle": _clock + randf_range(4.0, 25.0), "struck": false, "landed": false, "attack": "", "angry": m.enraged,
				"body": _body(m)}
			if DisplayServer.get_name() != "headless":
				Voices.warm(kind)
				_warm_fx(m, _seen[id].body)
			if m.rig and m.rig.has_signal(&"sound_beat") and not m.rig.has_meta(&"heard"):
				m.rig.set_meta(&"heard", true)
				m.rig.connect(&"sound_beat", _on_beat.bind(ref))
		keep[id] = _seen[id]
	_seen = keep


## What it is made of and how heavy it is: which slam, step and bite it has.
func _body(m: Mob) -> Dictionary:
	var f: Array = m.def.get("features", [])
	var big: bool = m.is_boss or float(m.def.get("size", 1.0)) >= HEAVY
	var stuff := "flesh"
	if "crystals" in f or m.mob_id in GLASSY:
		stuff = "ice" if 2 in m.def.get("biomes", []) else "glass"
	elif "rocks" in f:
		stuff = "stone"
	elif String(m.def.plan) == "blob":
		stuff = "wet"
	return {"big": big, "stuff": stuff, "features": f, "plan": String(m.def.plan)}


func _listen(m: Mob) -> void:
	var s: Dictionary = _seen.get(m.get_instance_id(), {})
	if s.is_empty():
		return
	var was: int = s.state
	var hp: float = s.health
	s.state = m.state
	s.health = m.health
	if m.state == Mob.State.DEAD:
		if was != Mob.State.DEAD:
			_say(m, s, "idle" if m.def.get("yields", false) else "death")   # a hidden mount gives in, it does not die
		return
	_watch_attack(m, s)
	if m.enraged and not s.angry:
		s.angry = true
		s.next.erase("call")
		_say(m, s, "call")
	elif m.is_boss and m.state == Mob.State.ALERT and was == Mob.State.ATTACK:   # a new stage of the fight
		_say(m, s, "call")
	elif m.health < hp - 0.5:
		_say(m, s, "hurt")
	elif m.state != was and (m.state == Mob.State.ALERT or m.state == Mob.State.CHASE) and was in [Mob.State.IDLE, Mob.State.WANDER]:
		_say(m, s, "call")
	elif _clock > float(s.idle):
		s.idle = _clock + randf_range(14.0, 40.0)
		if m.state in [Mob.State.IDLE, Mob.State.WANDER]:
			_say(m, s, "idle")


## The attack timeline. The throat strains just before the blow (that is your
## cue to dodge), the blow sounds on the strike, the landing when it lands.
func _watch_attack(m: Mob, s: Dictionary) -> void:
	if m.state != Mob.State.ATTACK or m._attack.is_empty():
		s.attack = ""
		return
	var a: Dictionary = m._attack
	var kind := String(a.kind)
	if s.attack != a.id or m._attack_t < float(s.get("at", 0.0)):   # a new one, or the same one again
		s.attack = a.id
		s.struck = false
		s.landed = false
		s.effort = false
	s.at = m._attack_t
	if not s.effort and m._attack_t >= float(a.windup) - 0.22:
		s.effort = true
		_say(m, s, "call" if kind == "summon" else "strike")
	if m._attack_struck and not s.struck:
		s.struck = true
		_blow(m, s, a)
	if m._attack_landed and not s.landed:
		s.landed = true
		_fx(m, s, _slam_of(s.body))


func _blow(m: Mob, s: Dictionary, a: Dictionary) -> void:
	for name in blow_sounds(s.body, a):
		_fx(m, s, name)


## Which sounds an attack makes the moment it strikes.
static func blow_sounds(body: Dictionary, a: Dictionary) -> Array[String]:
	var big: bool = body.big
	var f: Array = body.features
	match String(a.kind):
		"slam":
			if body.plan == "flyer":     # a burst in the air, nothing lands
				return ["shot_fire" if String(a.get("type", "")) == "fire" else "slam_glass"]
			return [_slam_of(body)]
		"line", "burrow":
			return ["ground"]
		"leap":
			return ["claw_big" if big else "claw"]
		"blink":
			return ["blink"]
		"summon":
			return []
		"breath", "projectile":
			var breath: bool = a.kind == "breath"
			var cold: bool = body.stuff == "ice" or String(a.get("type", "")) == "frost"
			if String(a.id) in ["web", "spit", "bile", "spawn"] and String(a.get("type", "")) != "fire":
				return ["spit"]
			match String(a.get("type", "")):
				"fire":
					return ["breath_fire" if breath else "shot_fire"]
				"shadow", "magic":
					if breath:
						return ["breath_cold"]
					return ["shot_glass" if body.stuff == "glass" else "shot_ice" if cold else "shot_dark"]
			if breath:
				return ["breath_cold" if cold else "breath_dust"]
			if cold:
				return ["shot_ice"]
			if body.stuff == "glass":
				return ["shot_glass"]
			return ["throw" if String(a.anim) == "throw" else "spit"]
	# melee, by what does the hitting
	if "scythes" in f:
		return ["scythe"]
	if "claws" in f and String(a.anim) == "pinch":
		return ["pincer"]
	if "blade" in f or "hammer" in f:
		return ["claw_big"]
	if String(a.anim) == "gore" and ("tusks" in f or "antlers" in f or "horns_curl" in f or "horns_straight" in f):
		return ["ram_big" if big else "ram"]
	match String(a.id):
		"claw", "swipe", "scratch", "rake", "lash", "sweep":
			return ["claw_big" if big else "claw"]
	match String(a.anim):
		"bite", "strike":
			return ["bite_big" if big else "bite"]
		"pounce", "sting":
			return ["pincer"]
	return ["claw_big" if big else "claw"]


static func _slam_of(body: Dictionary) -> String:
	if body.stuff == "wet" and not body.big:
		return "slam_wet"
	if body.big or body.stuff == "stone":
		return "slam_glass" if body.stuff in ["glass", "ice"] else "slam_big"
	return "slam"


## MobRig's exact moments. Ones that repeat a blow already heard are dropped by
## _fx's own rest time.
func _on_beat(beat: StringName, strength: float, ref: WeakRef) -> void:
	var m := ref.get_ref() as Mob
	if m == null or not m.is_inside_tree() or m.state == Mob.State.DEAD:
		return
	var s: Dictionary = _seen.get(m.get_instance_id(), {})
	if s.is_empty():
		return
	var db := linear_to_db(clampf(strength, 0.1, 1.0)) * 0.5
	match beat:
		&"footfall":
			if s.body.big and s.body.stuff != "wet":
				var step: String = {"stone": "step_stone", "glass": "step_glass", "ice": "step_glass"}.get(s.body.stuff, "step_big")
				_fx(m, s, step, "step", db, 0.02)
		&"wing":
			_fx(m, s, "wing_big" if s.body.big else "wing", "wing", db, 0.04)
		&"ground_hit":
			_fx(m, s, _slam_of(s.body), "fx", db)


## Loads the blows this one can make before it needs them.
func _warm_fx(m: Mob, body: Dictionary) -> void:
	var names := {_slam_of(body): true}
	if body.big:
		names[{"stone": "step_stone", "glass": "step_glass", "ice": "step_glass"}.get(body.stuff, "step_big")] = true
	if body.plan == "flyer" or "wings" in body.features:
		names["wing_big" if body.big else "wing"] = true
	for a: Dictionary in m.def.attacks:
		for name in blow_sounds(body, a):
			names[name] = true
	for name: String in names:
		for k in Voices.takes("fx", name):
			Voices.get_stream("fx", name, k)


func _fx(m: Mob, s: Dictionary, name: String, level := "fx", db := 0.0, height := 0.5) -> void:
	var key := "step" if level == "step" else "fx_" + name
	if _clock < float(s.next.get(key, 0.0)):
		return
	s.next[key] = _clock + (0.12 if level == "step" else 0.3)
	played[name] = int(played.get(name, 0)) + 1
	if DisplayServer.get_name() == "headless":
		return
	_play(_fx_pool, Voices.get_stream("fx", name), m, float(LEVEL[level]) + db, randf_range(0.92, 1.08), height)


func _say(m: Mob, s: Dictionary, act: String) -> void:
	var group: String = s.kind + "_" + act
	if _clock < float(s.next.get(act, 0.0)) or _clock < float(_chorus.get(group, 0.0)):
		return
	s.next[act] = _clock + float(REST[act])
	_chorus[group] = _clock + float(CHORUS[act])
	said[act] = int(said.get(act, 0)) + 1
	if DisplayServer.get_name() == "headless":
		return
	_play(_pool, Voices.get_stream(s.kind, act), m, float(LEVEL[act]), float(s.pitch) * randf_range(0.95, 1.05), 0.8)


func _play(pool: Array[AudioStreamPlayer3D], stream: AudioStream, m: Mob, db: float, pitch: float, height: float) -> void:
	if stream == null:
		return
	var p := _free(pool)
	var reach: Array = REACH["boss" if m.is_boss else "small"]
	p.stream = stream
	p.pitch_scale = pitch
	p.volume_db = db + (3.0 if m.is_boss else 0.0)
	p.unit_size = reach[0]
	p.max_distance = reach[1]
	var h := m.collision_size().y * height
	_follow[p] = [weakref(m), h]
	p.global_position = m.global_position + Vector3(0, h, 0)
	p.play()


## An idle player, else the farthest one: what is close to you is never cut off.
func _free(pool: Array[AudioStreamPlayer3D]) -> AudioStreamPlayer3D:
	var far := pool[0]
	var d := -1.0
	for p in pool:
		if not p.playing:
			return p
		var q := p.global_position.distance_squared_to(player.global_position)
		if q > d:
			d = q
			far = p
	return far
