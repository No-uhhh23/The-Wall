class_name CombatSounds
extends RefCounted
## Every combat sound goes through CombatSounds.play(event, position, ctx).
##
## Sound hooks: drop real recordings into res://audio/combat/ named
## <event>.ogg / .wav, or several takes as <event>_1.ogg, <event>_2.ogg ...
## and they are used instead of the built-in ones. Until then each event is
## synthesised once (short procedural takes, cached), so combat is never silent.
##
## Events:
##   swing_light, swing_heavy      blade/haft through the air (pitch follows weight)
##   hit_slash, hit_pierce, hit_blunt, hit_magic, hit_crit
##   block_metal, block_wood, parry, guard_break
##   bow_draw, bow_release, crossbow_fire, crossbow_reload
##   cast, cast_heavy, spell_hit, nova
##   arrow_stick                    arrow or bolt into ground/wood
##   draw, sheathe                  weapon in/out of the sheath
##   perilous, exposed, riposte     unblockable warning, stance broken, riposte hit
##   perfect_dodge, feint
##   arrow_whiz                     an arrow or bolt flying close past your head
##   met_stone, met_ice, met_wood, met_bone, met_plate   laid over a hit: what the blow met
##   clash                          two blades meet (over block and parry)
##   swing_great, swing_thrust      the deep air of a great weapon; the short hiss of a thrust
##   stomp                          a foot stamping down in a blow
##   effort_m/f, hurt_m/f           a fighter's breath (breath())
##   winded                         (2D) no breath left for the blow or roll you asked for
##   kill_confirm                   (2D) a heavy final thud under the hit when your blow kills
## Hits that involve the local player go through play_2d() so they land in your
## ears at any range (an arrow hit at 40 m still sounds like a hit).
##
## The shipped takes in audio/combat/ were cut and layered from CC0 and OGA-BY
## recordings: see audio/combat/CREDITS.md (and tools/sfx/ to rebuild them).
## ctx keys (all optional): weight (kg), weapon_type, volume_db, pitch.

const Mix := preload("res://scripts/audio/mix.gd")
const DIR := "res://audio/combat/"
const RATE := 22050
const MAX_VOICES := 24      # positional players
const MAX_VOICES_2D := 10   # the local player's own hits, kills, whizzes

static var _cache: Dictionary = {}       # event -> Array[AudioStream]
static var _paths: Dictionary = {}       # event -> Array[String], filled by warm()
static var _pending: Dictionary = {}     # path -> true while a threaded load runs
static var _made: Dictionary = {}        # event -> takes a worker has synthesised (_synth_ahead)
static var _lock := Mutex.new()          # for _made
static var _holder: Node
static var _pool3d: Array = []
static var _pool2d: Array = []

## Latency: every take is requested on loader threads at boot (warm(), called
## by the Essentials autoload), and players come from a fixed pool that lives
## for the whole run. So a sound never waits on disk, on a new node entering
## the tree, or on a free slot: when the pool is full the oldest sound is cut
## and the new one (usually the one you just caused) plays at once.


## What _synth can make.
const SYNTHESISED: Array[String] = [
	"swing_light", "swing_heavy", "hit_slash", "hit_pierce", "hit_blunt", "hit_crit", "hit_magic", "spell_hit",
	"block_metal", "block_wood", "parry", "guard_break", "bow_draw", "bow_release", "crossbow_fire",
	"crossbow_reload", "cast", "cast_heavy", "nova", "arrow_stick", "draw", "sheathe", "perilous", "exposed",
	"riposte", "perfect_dodge", "feint",
]


## Those without a recording are made on a worker at boot. Made on the spot, the warning before an
## unblockable blow stopped the first one of every session for 20 to 31 ms.
static func _synth_ahead(events: Array) -> void:
	for event: String in events:
		var takes := _synth_takes(event)
		_lock.lock()
		_made[event] = takes
		_lock.unlock()


static func _synth_takes(event: String) -> Array:
	var out: Array = []
	for i in 3:
		var s := _synth(event, i)
		if s:
			out.append(s)
	return out


## Starts loading every take in res://audio/combat/ on loader threads.
static func warm() -> void:
	if not _paths.is_empty():
		return
	for f: String in ResourceLoader.list_directory(DIR):
		var ext := f.get_extension().to_lower()
		if ext not in ["ogg", "wav", "mp3"]:
			continue
		var base := f.get_basename()
		var event := base
		var cut := base.rfind("_")
		if cut > 0 and base.substr(cut + 1).is_valid_int():
			event = base.substr(0, cut)
		var path := DIR + f
		if not _paths.has(event):
			_paths[event] = []
		_paths[event].append(path)
		if Reads.ask(path, "AudioStream") == OK:
			_pending[path] = true
	var bare := SYNTHESISED.filter(func(e: String) -> bool: return not _paths.has(e))
	WorkerThreadPool.add_task(_synth_ahead.bind(bare), false, "combat sounds: synthesise")


static func play(event: String, at: Vector3, ctx: Dictionary = {}) -> void:
	var takes := streams(event)
	if takes.is_empty():
		return
	var p := _player3d()
	if p == null:
		return
	p.stream = takes[randi() % takes.size()]
	if event == "perilous" and AudioServer.get_bus_index(Mix.WARNING) >= 0:
		p.bus = Mix.WARNING      # heard over any talk
	p.volume_db = float(ctx.get("volume_db", _default_db(event)))
	var pitch := float(ctx.get("pitch", 1.0))
	if ctx.has("weight") and event.begins_with("swing"):
		# Heavier weapons whoosh lower: 1 kg -> 1.25, 9 kg -> 0.72.
		pitch *= clampf(1.32 - 0.07 * float(ctx.weight), 0.68, 1.3)
	p.pitch_scale = maxf(pitch * randf_range(0.93, 1.07), 0.2)
	p.global_position = at
	p.play()
	p.set_meta(&"t", Time.get_ticks_usec())


## The same event, not positioned: for the local player's own hits and kills.
static func play_2d(event: String, ctx: Dictionary = {}) -> void:
	var takes := streams(event)
	if takes.is_empty():
		return
	var p := _player2d()
	if p == null:
		return
	p.stream = takes[randi() % takes.size()]
	if event == "perilous" and AudioServer.get_bus_index(Mix.WARNING) >= 0:
		p.bus = Mix.WARNING      # heard over any talk
	p.volume_db = float(ctx.get("volume_db", _default_db(event) - 3.0))
	p.pitch_scale = maxf(float(ctx.get("pitch", 1.0)) * randf_range(0.95, 1.05), 0.2)
	p.play()
	p.set_meta(&"t", Time.get_ticks_usec())


## Stops the pool and drops cached takes (on quit, so nothing is reported as leaked).
static func clear() -> void:
	for p: Node in _pool3d + _pool2d:
		if is_instance_valid(p):
			p.stop()
			p.set("stream", null)
	_pool3d.clear()
	_pool2d.clear()
	_cache.clear()
	_holder = null


## The pool's parent: a child of the root, so it lives across scene changes.
static func _pool_holder() -> Node:
	if _holder and is_instance_valid(_holder) and _holder.is_inside_tree():
		return _holder
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return null
	_holder = Node.new()
	_holder.name = "CombatSfx"
	_holder.process_mode = Node.PROCESS_MODE_ALWAYS
	if tree.root.is_node_ready():
		tree.root.add_child(_holder)
	else:
		tree.root.add_child.call_deferred(_holder)   # boot: the root is still adding its children
	_pool3d.clear()
	_pool2d.clear()
	return _holder


static func _bus() -> StringName:
	return &"SFX" if AudioServer.get_bus_index(&"SFX") >= 0 else &"Master"


static func _player3d() -> AudioStreamPlayer3D:
	var h := _pool_holder()
	if h == null or not h.is_inside_tree():
		return null
	var p := _free_or_oldest(_pool3d, MAX_VOICES) as AudioStreamPlayer3D
	if p == null:
		p = AudioStreamPlayer3D.new()
		p.unit_size = 7.0
		p.max_distance = 80.0
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		h.add_child(p)
		_pool3d.append(p)
	p.bus = _bus()
	p.stop()
	return p


static func _player2d() -> AudioStreamPlayer:
	var h := _pool_holder()
	if h == null or not h.is_inside_tree():
		return null
	var p := _free_or_oldest(_pool2d, MAX_VOICES_2D) as AudioStreamPlayer
	if p == null:
		p = AudioStreamPlayer.new()
		h.add_child(p)
		_pool2d.append(p)
	p.bus = _bus()
	p.stop()
	return p


## An idle player from the pool; when every one is busy and the pool is at its
## size, the one that started longest ago. null means "make a new one".
static func _free_or_oldest(pool: Array, cap: int) -> Node:
	var oldest: Node = null
	var oldest_t := 0
	for p: Node in pool:
		if not p.playing:
			return p
		var t: int = p.get_meta(&"t", 0)
		if oldest == null or t < oldest_t:
			oldest = p
			oldest_t = t
	return oldest if pool.size() >= cap else null


static func _default_db(event: String) -> float:
	match event:
		"kill_confirm":
			return 0.0
		"arrow_whiz", "feint":
			return -6.0
		"hit_crit", "guard_break", "nova", "parry", "riposte", "perilous":
			return 2.0
		"draw", "sheathe", "bow_draw", "crossbow_reload":
			return -8.0
		"swing_light":
			return -5.0
		"met_stone", "met_wood", "met_plate":
			return -3.0
		"met_ice", "met_bone", "clash":
			return -5.0
		"swing_great":
			return -4.0
		"swing_thrust":
			return -11.0
		"effort_m", "effort_f":
			return -11.0
		"hurt_m", "hurt_f":
			return -8.0
	return -2.0


## The takes for an event: files from res://audio/combat/ if any, else synthesised.
static func streams(event: String) -> Array:
	if _cache.has(event):
		return _cache[event]
	if _paths.is_empty():
		warm()
	var out: Array = []
	for path: String in _paths.get(event, []):
		var s: Resource
		if _pending.has(path):
			_pending.erase(path)
			s = ResourceLoader.load_threaded_get(path)   # waits only if still loading
		if s == null:
			s = load(path)
		if s is AudioStream:
			out.append(s)
	if out.is_empty():
		_lock.lock()
		out = _made.get(event, [])
		_lock.unlock()
		if out.is_empty():      # asked for in the first moments, before the worker got to it
			out = _synth_takes(event)
	_cache[event] = out
	return out


## What is heard over the hit itself: the thing it met, or steel on steel.
static func met_event(info: Dictionary, dealt: float) -> String:
	if not info.has("met"):
		return ""
	if info.get("parried", false) or info.get("blocked", false):
		return "clash"
	if dealt <= 0.0:
		return ""
	match str(info.met):
		"stone", "wood", "bone", "plate":
			return "met_" + str(info.met)
		"ice", "crystal":
			return "met_ice"
	return ""


## A fighter's breath: "effort" behind a heavy blow, "hurt" when one lands.
## Everyone has their own pitch, and nobody grunts twice in a second and a half.
static func breath(body: Node3D, what: String) -> void:
	var look = body.get("look")
	if look == null or not is_instance_valid(look) or not "sex" in look:
		return
	var now := Combat.now_msec()
	if now < int(body.get_meta(&"breath_at", 0)):
		return
	body.set_meta(&"breath_at", now + (1500 if what == "effort" else 700))
	play(what + ("_f" if str(look.sex) == "female" else "_m"), body.global_position + Vector3(0, 1.6, 0),
			{"pitch": 0.94 + 0.12 * (absi(hash(str(body.name))) % 100) / 100.0})


## The hit sound for a landed blow.
static func hit_event(info: Dictionary, dealt: float) -> String:
	if info.get("parried", false):
		return "parry"
	if info.get("guard_broken", false):
		return "guard_break"
	if info.get("blocked", false) or (dealt <= 0.0 and not info.get("dodged", false) and not info.get("refused", false)):
		return "block_metal"
	if dealt <= 0.0:
		return ""
	if info.get("riposte", false):
		return "riposte"
	if info.get("crit", false):
		return "hit_crit"
	match String(info.get("type", "")):
		"blunt":
			return "hit_blunt"
		"pierce":
			return "hit_pierce"
		"magic", "fire", "frost", "shadow", "nature":
			return "hit_magic" if info.get("projectile", false) else "hit_slash"
	return "hit_slash"


# --- synthesis ------------------------------------------------------------------

static func _synth(event: String, take: int) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(event) + take * 7919
	var v := 1.0 + (take - 1) * 0.06   # small per-take variation
	match event:
		"swing_light":
			return _whoosh(rng, 0.2 * v, 1400.0 * v, 0.55)
		"swing_heavy":
			return _whoosh(rng, 0.36 * v, 700.0 * v, 0.8)
		"hit_slash":
			return _mix([_noise_burst(rng, 0.14, 3200.0 * v, 0.7), _thump(0.16, 120.0 * v, 0.6)])
		"hit_pierce":
			return _mix([_noise_burst(rng, 0.08, 4200.0 * v, 0.6), _thump(0.12, 160.0 * v, 0.55)])
		"hit_blunt":
			return _mix([_thump(0.26, 68.0 * v, 1.0), _noise_burst(rng, 0.09, 900.0 * v, 0.5)])
		"hit_crit":
			return _mix([_thump(0.3, 60.0 * v, 1.0), _noise_burst(rng, 0.18, 2600.0, 0.7), _ring([880.0 * v, 1320.0 * v], 0.4, 0.25)])
		"hit_magic", "spell_hit":
			return _mix([_noise_burst(rng, 0.22, 1800.0 * v, 0.5), _ring([440.0 * v, 660.0 * v, 990.0 * v], 0.35, 0.35)])
		"block_metal":
			return _mix([_ring([620.0 * v, 1530.0 * v, 2390.0 * v, 3110.0 * v], 0.35, 0.55), _noise_burst(rng, 0.05, 5000.0, 0.5)])
		"block_wood":
			return _mix([_thump(0.14, 180.0 * v, 0.8), _noise_burst(rng, 0.06, 1400.0, 0.5)])
		"parry":
			return _mix([_ring([1240.0 * v, 2480.0 * v, 3720.0 * v, 1860.0 * v], 0.9, 0.7), _noise_burst(rng, 0.04, 6000.0, 0.5)])
		"guard_break":
			return _mix([_thump(0.3, 55.0, 1.0), _ring([480.0 * v, 1170.0 * v, 1910.0 * v], 0.5, 0.5), _noise_burst(rng, 0.2, 1200.0, 0.6)])
		"bow_draw":
			return _creak(rng, 0.5 * v)
		"bow_release":
			return _mix([_twang(110.0 * v, 0.3, 0.8), _whoosh(rng, 0.16, 2200.0, 0.35)])
		"crossbow_fire":
			return _mix([_thump(0.1, 220.0 * v, 0.9), _twang(82.0 * v, 0.22, 0.8), _noise_burst(rng, 0.05, 3000.0, 0.6)])
		"crossbow_reload":
			return _mix([_creak(rng, 0.35), _click(0.35)])
		"cast":
			return _sweep_tone(320.0 * v, 900.0 * v, 0.3, 0.45)
		"cast_heavy":
			return _mix([_sweep_tone(160.0 * v, 640.0 * v, 0.45, 0.5), _noise_burst(rng, 0.3, 900.0, 0.3)])
		"nova":
			return _mix([_thump(0.5, 48.0, 1.0), _noise_burst(rng, 0.45, 700.0, 0.6), _ring([330.0, 495.0], 0.6, 0.3)])
		"arrow_stick":
			return _mix([_thump(0.08, 240.0 * v, 0.8), _twang(160.0 * v, 0.12, 0.3)])
		"draw":
			return _scrape(rng, 0.32 * v, 5200.0)
		"sheathe":
			return _mix([_scrape(rng, 0.26 * v, 4200.0), _click(0.25)])
		"perilous":   # an unblockable attack is coming: a bright rising warning
			return _mix([_sweep_tone(700.0 * v, 1500.0 * v, 0.28, 0.5), _ring([1480.0 * v, 2220.0 * v], 0.35, 0.35)])
		"exposed":    # a foe's stance shatters
			return _mix([_ring([523.0 * v, 784.0 * v, 1046.0 * v], 0.55, 0.45), _noise_burst(rng, 0.1, 2400.0, 0.4)])
		"riposte":
			return _mix([_thump(0.36, 50.0 * v, 1.0), _noise_burst(rng, 0.22, 2200.0, 0.8), _ring([660.0 * v, 990.0 * v, 1320.0 * v], 0.6, 0.4)])
		"perfect_dodge":
			return _mix([_whoosh(rng, 0.3, 2600.0 * v, 0.5), _ring([1760.0 * v, 2640.0 * v], 0.5, 0.25)])
		"feint":
			return _whoosh(rng, 0.14 * v, 1800.0 * v, 0.35)
	return null


static func _wav(data: PackedFloat32Array) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(data.size() * 2)
	var peak := 0.0001
	for x in data:
		peak = maxf(peak, absf(x))
	var g := 0.85 / peak if peak > 0.85 else 1.0
	for i in data.size():
		bytes.encode_s16(i * 2, int(clampf(data[i] * g, -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = bytes
	return w


static func _buf(sec: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(sec * RATE))
	return b


static func _mix(parts: Array) -> AudioStreamWAV:
	var n := 0
	var arrays: Array = []
	for p in parts:
		var a: PackedFloat32Array = _pcm(p)
		arrays.append(a)
		n = maxi(n, a.size())
	var out := PackedFloat32Array()
	out.resize(n)
	for a: PackedFloat32Array in arrays:
		for i in a.size():
			out[i] += a[i]
	return _wav(out)


static func _pcm(s: AudioStreamWAV) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var d := s.data
	out.resize(d.size() / 2)
	for i in out.size():
		out[i] = d.decode_s16(i * 2) / 32000.0
	return out


## Band-limited noise rising and falling: air pushed by a blade.
static func _whoosh(rng: RandomNumberGenerator, sec: float, center: float, amp: float) -> AudioStreamWAV:
	var b := _buf(sec)
	var lp := 0.0
	var lp2 := 0.0
	for i in b.size():
		var t := float(i) / b.size()
		var env := pow(sin(PI * pow(t, 0.7)), 2.0)
		var f := center * (0.6 + 0.8 * sin(PI * t))
		var k := clampf(TAU * f / RATE, 0.0, 1.0)
		lp += (rng.randf_range(-1, 1) - lp) * k
		lp2 += (lp - lp2) * k
		b[i] = (lp - lp2) * env * amp * 3.0
	return _wav(b)


static func _noise_burst(rng: RandomNumberGenerator, sec: float, cutoff: float, amp: float) -> AudioStreamWAV:
	var b := _buf(sec)
	var lp := 0.0
	var k := clampf(TAU * cutoff / RATE, 0.0, 1.0)
	for i in b.size():
		var t := float(i) / b.size()
		lp += (rng.randf_range(-1, 1) - lp) * k
		b[i] = lp * exp(-t * 7.0) * amp * 1.6
	return _wav(b)


## A pitched body hit: a sine dropping in pitch with a fast decay.
static func _thump(sec: float, freq: float, amp: float) -> AudioStreamWAV:
	var b := _buf(sec)
	var ph := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var f := freq * (1.0 + 1.5 * exp(-t * 40.0))
		ph += TAU * f / RATE
		b[i] = sin(ph) * exp(-t / (sec * 0.35)) * amp
	return _wav(b)


## Inharmonic partials: metal on metal.
static func _ring(freqs: Array, sec: float, amp: float) -> AudioStreamWAV:
	var b := _buf(sec)
	for i in b.size():
		var t := float(i) / RATE
		var s := 0.0
		for j in freqs.size():
			s += sin(TAU * float(freqs[j]) * t) * exp(-t * (4.0 + j * 3.0) / sec) / (1.0 + j * 0.6)
		b[i] = s * amp * 0.5
	return _wav(b)


static func _twang(freq: float, sec: float, amp: float) -> AudioStreamWAV:
	var b := _buf(sec)
	for i in b.size():
		var t := float(i) / RATE
		var s := sin(TAU * freq * t) + 0.5 * sin(TAU * freq * 2.01 * t) + 0.25 * sin(TAU * freq * 3.02 * t)
		b[i] = s * exp(-t * 14.0) * amp * 0.6
	return _wav(b)


static func _sweep_tone(f0: float, f1: float, sec: float, amp: float) -> AudioStreamWAV:
	var b := _buf(sec)
	var ph := 0.0
	var ph2 := 0.0
	for i in b.size():
		var t := float(i) / b.size()
		var f := lerpf(f0, f1, t * t)
		ph += TAU * f / RATE
		ph2 += TAU * f * 1.5 / RATE
		b[i] = (sin(ph) + 0.4 * sin(ph2)) * sin(PI * t) * amp
	return _wav(b)


static func _creak(rng: RandomNumberGenerator, sec: float) -> AudioStreamWAV:
	var b := _buf(sec)
	var ph := 0.0
	for i in b.size():
		var t := float(i) / b.size()
		ph += TAU * (60.0 + 40.0 * t + rng.randf_range(-8, 8)) / RATE
		b[i] = (fmod(ph, TAU) / TAU - 0.5) * 0.35 * sin(PI * t)
	return _wav(b)


static func _scrape(rng: RandomNumberGenerator, sec: float, cutoff: float) -> AudioStreamWAV:
	var b := _buf(sec)
	var lp := 0.0
	var hp := 0.0
	var k := clampf(TAU * cutoff / RATE, 0.0, 1.0)
	for i in b.size():
		var t := float(i) / b.size()
		lp += (rng.randf_range(-1, 1) - lp) * k
		hp += (lp - hp) * 0.05
		b[i] = (lp - hp) * sin(PI * t) * (0.6 + 0.4 * sin(t * 90.0)) * 0.7
	return _wav(b)


static func _click(amp: float) -> AudioStreamWAV:
	var b := _buf(0.04)
	for i in b.size():
		var t := float(i) / RATE
		b[i] = sin(TAU * 2400.0 * t) * exp(-t * 180.0) * amp * 2.0
	return _wav(b)
