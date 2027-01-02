extends RefCounted
## Creature voices. Monsters speak with real recordings,
## res://audio/mobs/<kind>_<act>_<take>.ogg (built by tools/sfx/mobs/build.py,
## credits beside them); add a file and it is used. What has no recording
## (horses) is made in code: a throat (buzz, breath, roughness) sung through two
## or three resonances. Size and species shift the pitch when it is played
## (mob_voices.gd, mount_sounds.gd, wildlife.gd).
##
## Nothing here blocks the game: get_stream() gives null the first time and
## the sound is made on a worker thread, ready for the next call.

const Foley := preload("res://scripts/polish/foley.gd")
const RATE := 22050
const TAKES := 2
## f0 Hz, breath 0..1, rough [Hz, depth], resonances [Hz, width, level], len, src
const KINDS := {
	"beast": {"f0": 88.0, "breath": 0.35, "rough": [31.0, 0.6], "res": [[420.0, 0.35, 1.0], [980.0, 0.3, 0.5]], "len": 1.0},
	"bellow": {"f0": 120.0, "breath": 0.15, "rough": [17.0, 0.25], "res": [[330.0, 0.25, 1.0], [720.0, 0.3, 0.6], [1500.0, 0.4, 0.15]], "len": 1.35},
	"rumble": {"f0": 52.0, "breath": 0.4, "rough": [13.0, 0.7], "res": [[190.0, 0.3, 1.0], [520.0, 0.4, 0.35]], "len": 1.5},
	# two-legged things growl and hiss: a clear pitch here sounds like a person
	# going "aaa"
	"brute": {"f0": 54.0, "breath": 0.75, "rough": [27.0, 0.75], "res": [[270.0, 0.4, 1.0], [610.0, 0.5, 0.4], [2300.0, 0.6, 0.12]], "len": 1.1},
	"imp": {"f0": 92.0, "breath": 0.95, "rough": [33.0, 0.7], "res": [[480.0, 0.5, 0.6], [2600.0, 0.7, 0.8], [4700.0, 0.8, 0.5]], "len": 0.8},
	"stone": {"f0": 38.0, "breath": 0.95, "rough": [19.0, 0.9], "res": [[240.0, 0.5, 1.0], [760.0, 0.35, 0.7], [1900.0, 0.5, 0.25]], "len": 1.3},
	"undead": {"f0": 61.0, "breath": 0.95, "rough": [15.0, 0.5], "res": [[360.0, 0.5, 0.9], [1900.0, 0.6, 0.45], [3400.0, 0.6, 0.25]], "len": 1.3},
	"spirit": {"f0": 520.0, "breath": 0.25, "rough": [6.0, 0.3], "res": [[900.0, 0.12, 0.8], [1800.0, 0.1, 0.8]], "len": 1.5, "pure": true},
	"bird": {"f0": 1150.0, "breath": 0.25, "rough": [85.0, 0.5], "res": [[2100.0, 0.35, 1.0], [3800.0, 0.35, 0.6]], "len": 0.9},
	"bat": {"f0": 2900.0, "breath": 0.1, "rough": [55.0, 0.4], "res": [[3600.0, 0.5, 1.0]], "len": 0.45, "stutter": 14.0, "pure": true},
	"insect": {"f0": 70.0, "breath": 0.75, "rough": [46.0, 1.0], "res": [[2300.0, 0.25, 1.0], [4400.0, 0.3, 0.7]], "len": 0.8, "stutter": 23.0},
	"serpent": {"f0": 60.0, "breath": 1.0, "rough": [27.0, 0.35], "res": [[3100.0, 0.7, 0.8], [5600.0, 0.8, 0.8], [420.0, 0.4, 0.4]], "len": 1.4},
	"blob": {"f0": 105.0, "breath": 0.1, "rough": [7.0, 0.9], "res": [[300.0, 0.2, 1.0], [650.0, 0.2, 0.5]], "len": 0.9, "pure": true, "bubble": true},
	"horse": {"f0": 560.0, "breath": 0.3, "rough": [24.0, 0.65], "res": [[1100.0, 0.3, 1.0], [2300.0, 0.3, 0.6]], "len": 1.3},
	"snort": {"f0": 40.0, "breath": 1.0, "rough": [22.0, 0.7], "res": [[520.0, 0.5, 1.0], [1500.0, 0.6, 0.5]], "len": 0.7},
}
## length s, pitch at start / middle / end, swell (share of the length), level
const ACTS := {
	"call": [0.95, 0.8, 1.2, 0.72, 0.22, 0.85],
	"strike": [0.42, 1.0, 1.35, 0.85, 0.12, 0.8],
	"hurt": [0.3, 1.55, 1.3, 0.85, 0.05, 0.8],
	"death": [1.35, 1.25, 0.95, 0.42, 0.06, 0.85],
	"idle": [0.6, 0.7, 0.82, 0.62, 0.3, 0.5],
}

const DIR := "res://audio/mobs/"
## Monsters whose voice is not simply that of their body plan.
const BY_ID := {
	&"thornback_boar": "boar", &"bramble_bear": "bear", &"shardhorn_stag": "stag", &"glassback_tortoise": "glassback",
	&"sandscale_raider": "raider", &"barkhide_treant": "treant", &"thornkin": "sprite", &"sporecap": "sprite",
	&"mossling": "blob", &"fen_witch": "witch", &"cinder_wraith": "wraith", &"crag_gryphon": "gryphon",
	&"shardling": "glassbug", &"glassmoth": "glassbug", &"glassblade_mantis": "mantis", &"lantern_toad": "toad",
	&"sand_basilisk": "serpent", &"ember_salamander": "serpent", &"dunecarver": "insect",
	&"rootwarden": "wood_king", &"leafmother": "wood_king", &"ashmaw": "dragon", &"hrimgar": "giant", &"hollow_king": "king", &"varkhul": "demon",
	&"glasswarden": "glass_king", &"old_gnasher": "boar_king", &"sandmaw": "wyrm", &"rimecoil": "wyrm",
	&"bog_mother": "bog_queen", &"kharzul": "stone_king", &"sun_scorned": "king",
	&"hoarback_mammoth": "mammoth", &"hush_elk": "elk", &"veilneck": "elk", &"whiteout_owl": "owl", &"storm_skua": "skua",
	&"moon_otter": "otter", &"cloud_ray": "ray", &"thunderquill": "boar", &"obsidian_rhino": "bellow", &"lakemaw": "serpent",
	&"veil_cobra": "serpent", &"drift_lynx": "beast", &"wreckback": "insect", &"sunjar_scarab": "insect", &"vent_crawler": "stone",
	&"false_lamp": "undead", &"gale_guard": "undead", &"gale_bowman": "undead", &"ysolde_gale": "king",
}

static var _files: Dictionary = {}    # "kind_act" -> [path of each recorded take]
static var _listed := false
static var _mutex := Mutex.new()
static var _ready: Dictionary = {}    # name -> AudioStream, "" while it is being made
static var _jobs: PackedInt64Array = []
static var _quit := false


## The sound, or null if it is not made yet (it will be, shortly).
static func get_stream(kind: String, act: String, take := -1) -> AudioStream:
	var n := takes(kind, act)
	if n == 0:
		return null
	var name := "%s_%s_%d" % [kind, act, randi() % n if take < 0 else take % n]
	_mutex.lock()
	var s: Variant = _ready.get(name)
	if s == null:
		_ready[name] = ""
	_mutex.unlock()
	if s is AudioStream:
		return s
	if s == null:
		_quit = false
		_jobs.append(WorkerThreadPool.add_task(_job.bind(name, kind, act)))
	return null


## How many versions of a sound there are (recorded, else made in code; 0 = none).
static func takes(kind: String, act: String) -> int:
	_list()
	var rec: Array = _files.get(kind + "_" + act, [])
	if not rec.is_empty():
		return rec.size()
	return TAKES if KINDS.has(kind) and ACTS.has(act) else 0


static func recorded(kind: String, act: String) -> bool:
	_list()
	return _files.has(kind + "_" + act)


static func _list() -> void:
	if not _listed:
		_scan()


## Lists the recordings (~1,000 files, ~15 ms) on a worker thread, so the first
## monster you meet doesn't stall the frame. Call while the scene loads.
static func list_soon() -> void:
	if not _listed:
		_jobs.append(WorkerThreadPool.add_task(_scan))


static func listed() -> bool:
	return _listed


static func _scan() -> void:
	var files := {}
	for f: String in ResourceLoader.list_directory(DIR):
		if f.get_extension() != "ogg":
			continue
		var base := f.get_basename()
		var key := base.substr(0, base.rfind("_"))
		if not files.has(key):
			files[key] = []
		files[key].append(DIR + f)
	_mutex.lock()
	if not _listed:
		_files = files
		_listed = true
	_mutex.unlock()


## Starts loading (or making) everything this kind can say.
static func warm(kind: String) -> void:
	for act: String in ACTS:
		for k in takes(kind, act):
			get_stream(kind, act, k)


## Waits for the workers; call before the game closes or the scene changes.
static func finish() -> void:
	_quit = true
	for j in _jobs:
		WorkerThreadPool.wait_for_task_completion(j)
	_jobs.clear()
	_mutex.lock()
	for k: String in _ready.keys():
		if not _ready[k] is AudioStream:
			_ready.erase(k)
	_mutex.unlock()


static func _job(name: String, kind: String, act: String) -> void:
	if _quit:
		return
	var s: AudioStream
	if _files.has(kind + "_" + act):
		s = load(DIR + name + ".ogg")
	else:
		s = make(kind, act, name.hash())
	_mutex.lock()
	_ready[name] = s
	_mutex.unlock()


static func make(kind: String, act: String, seed_: int) -> AudioStreamWAV:
	var v: Dictionary = KINDS[kind]
	var a: Array = ACTS[act]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var dur: float = float(a[0]) * float(v.len) * rng.randf_range(0.88, 1.15)
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var f0: float = float(v.f0) * rng.randf_range(0.93, 1.07)
	var p0: float = a[1]
	var p1: float = float(a[2]) * rng.randf_range(0.94, 1.08)
	var p2: float = a[3]
	var swell: float = a[4]
	var breath: float = v.breath
	var rough_hz: float = v.rough[0]
	var rough: float = v.rough[1]
	var pure: bool = v.get("pure", false)
	var bubble: bool = v.get("bubble", false)
	var stutter: float = v.get("stutter", 0.0)
	var res: Array = v.res
	var m := res.size()
	var lo := PackedFloat32Array(); lo.resize(m)
	var bd := PackedFloat32Array(); bd.resize(m)
	var ph := rng.randf()
	var rp := rng.randf()
	var wob := rng.randf_range(3.5, 6.5)
	var drift := 0.0
	var noise := 0.0
	var last := 0.0
	for i in n:
		if _quit and i % 2048 == 0:
			break
		var x := float(i) / n
		var t := float(i) / RATE
		var pitch := lerpf(p0, p1, smoothstep(0.0, 0.4, x)) if x < 0.4 else lerpf(p1, p2, smoothstep(0.4, 1.0, x))
		drift += (rng.randf_range(-1.0, 1.0) - drift) * 0.004
		pitch *= 1.0 + drift * 0.9 + sin(TAU * wob * t) * 0.025
		if bubble:   # each gloop slides up, like a bubble closing
			pitch *= 0.7 + 1.1 * fposmod(t * 8.5 + sin(t * 13.0) * 0.3, 1.0)
		ph = fposmod(ph + f0 * pitch / RATE, 1.0)
		rp = fposmod(rp + rough_hz * (1.0 + drift * 4.0) / RATE, 1.0)
		var buzz := sin(TAU * ph) if pure else (1.0 - 2.0 * ph) + (0.6 if ph < 0.12 else 0.0)
		var w := rng.randf_range(-1.0, 1.0)
		noise += (w - noise) * 0.7
		var src := buzz * (1.0 - breath) + noise * breath * (1.0 if pure else 0.55 + 0.9 * (1.0 - ph))
		src *= 1.0 - rough * (0.5 - 0.5 * cos(TAU * rp))
		# The mouth opens on the swell and closes at the end.
		var open := smoothstep(0.0, swell, x) * (1.0 - smoothstep(0.55, 1.0, x))
		var y := 0.0
		for k in m:
			var r: Array = res[k]
			# Two small steps a sample: one is unstable above about 3.5 kHz.
			var f := 2.0 * sin(PI * minf(float(r[0]) * (0.82 + 0.3 * open), 6000.0) / (RATE * 2.0))
			for twice in 2:
				lo[k] += f * bd[k]
				bd[k] += f * (src - lo[k] - float(r[1]) * bd[k])
			y += bd[k] * float(r[2])
		y += (src - last) * 0.12   # a little edge, and no constant push
		last = src
		var env := minf(x / maxf(swell, 0.01), 1.0) * pow(1.0 - x, 0.8)
		if stutter > 0.0:
			env *= pow(0.5 + 0.5 * cos(TAU * stutter * t * (1.0 - 0.3 * x)), 2.0)
		out[i] = tanh(y * env * 1.5)
	return Foley._wav(out, float(a[5]), false)


## Which voice a monster has: its own, or the one its body suggests (MobCatalog entry).
static func kind_of(def: Dictionary, id: StringName = &"") -> String:
	if BY_ID.has(id):
		return BY_ID[id]
	var f: Array = def.get("features", [])
	var size := float(def.get("size", 1.0))
	if "rocks" in f or "bark" in f or def.get("death_fx", "") == "shatter" and def.plan == "biped":
		return "stone"
	match String(def.plan):
		"quadruped":
			if "shell" in f:
				return "rumble"
			if "wings" in f or "mane" in f or "tusks" in f or "seams" in f and not "horns_straight" in f:
				return "beast" if not ("horns_straight" in f and "mane" in f) else "bellow"
			return "bellow" if "wool" in f or "antlers" in f or "horns_curl" in f else "beast"
		"biped":
			if "armor" in f:
				return "undead"
			return "imp" if size < 1.2 else "brute"
		"flyer":
			return {"bird": "bird", "bat": "bat"}.get(String(def.get("shape", {}).get("style", def.get("style", ""))), "spirit")
		"serpent":
			return "insect" if "legs" in f else "serpent"
		"arachnid":
			return "insect"
	return "blob"


## Bigger bodies are deeper; every species keeps a pitch of its own. The
## recordings already have their body's depth, so they are only nudged: sliding a
## real growl far from its own pitch is what makes it sound fake.
static func pitch_of(def: Dictionary, kind := "") -> float:
	var own := 0.92 + 0.16 * float(absi(String(def.get("name", "")).hash()) % 100) / 100.0
	if kind != "" and recorded(kind, "call"):
		if def.get("boss", false):
			return 1.0
		return clampf(pow(maxf(float(def.get("size", 1.0)), 0.3), -0.2) * own, 0.78, 1.2)
	return clampf(pow(maxf(float(def.get("size", 1.0)), 0.3), -0.45) * own, 0.42, 1.6)
