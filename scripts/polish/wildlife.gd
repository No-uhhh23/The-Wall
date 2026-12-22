extends Node3D
## Small life around you: flocks on the ground that burst up when anybody
## comes close, big birds circling far overhead, butterflies over the grass,
## and the songs of each region by day and by night. No collision, no AI
## beyond this file; everything is three or four MultiMeshes.

const Foley := preload("res://scripts/polish/foley.gd")
const FLOCKS := 2
const FLUTTER := 14
const SCARE := 8.5             # metres
## Per biome (BeyondWorldGen.Biome): flock chance, butterflies, day songs, night songs
const LIFE := [
	[1.0, 1.0, ["lark", "finch", "thrush"], ["owl", "cricket", "cricket"]],
	[0.6, 0.6, ["thrush", "finch", "knock"], ["owl", "owl", "cricket"]],
	[0.4, 0.0, ["raven"], ["owl"]],
	[0.4, 0.0, ["hawk"], ["cricket"]],
	[0.7, 0.3, ["frog", "curlew", "frog"], ["frog", "frog", "cricket"]],
	[0.2, 0.0, ["raven"], []],
	[0.4, 1.0, ["chime", "finch"], ["chime"]],
	[0.9, 0.7, ["lark", "curlew", "hawk"], ["cricket", "owl"]],
	[0.8, 0.3, ["raven", "thrush", "knock"], ["owl", "cricket"]],
	[0.2, 0.0, ["hawk"], ["chime"]],
	[0.0, 0.8, ["owl", "chime", "cricket"], ["owl", "chime", "cricket"]],
	[0.9, 0.0, ["curlew", "raven", "curlew"], ["curlew"]],
]
const TOWN := [1.0, 0.8, ["finch", "thrush", "finch", "lark"], ["owl", "cricket", "cricket"]]
## Back, wing and breast colours by biome, then the town's doves.
const PLUMAGE := [Color(0.36, 0.27, 0.19), Color(0.2, 0.24, 0.3), Color(0.86, 0.87, 0.9), Color(0.55, 0.4, 0.27),
	Color(0.3, 0.33, 0.27), Color(0.12, 0.11, 0.12), Color(0.5, 0.45, 0.72), Color(0.4, 0.34, 0.26),
	Color(0.42, 0.2, 0.1), Color(0.9, 0.88, 0.88), Color(0.14, 0.13, 0.22), Color(0.6, 0.63, 0.66), Color(0.66, 0.66, 0.7)]
const WINGS := [Color(1.0, 0.62, 0.16), Color(0.95, 0.93, 0.85), Color(0.35, 0.55, 0.95), Color(0.98, 0.85, 0.25), Color(0.8, 0.4, 0.75)]

var player: Node3D
var bursts := 0                # flocks startled so far (tests)
var _rng := RandomNumberGenerator.new()
var _flocks: Array[Dictionary] = []
var _soar: MultiMesh
var _soar_c := Vector3.ZERO
var _soar_on := 0.0
var _fly: MultiMesh
var _flies: Array[Dictionary] = []
var _t := 0.0
var _think := 0.0
var _song := 3.0
var _throats: Array[AudioStreamPlayer3D] = []
var _songs := {}               # name -> Array of streams, made on a worker
var _mutex := Mutex.new()
var _task := -1


func _ready() -> void:
	top_level = true
	_rng.randomize()
	var bird := _bird_mesh()
	for i in FLOCKS:
		_flocks.append({"mm": _multi(bird, 9), "birds": [], "state": "none", "wait": _rng.randf_range(0.5, 4.0)})
	_soar = _multi(bird, 4)
	_fly = _multi(_butterfly_mesh(), FLUTTER)
	for i in FLUTTER:
		_flies.append({"home": Vector3(0, -999, 0), "seed": _rng.randf() * 100.0, "size": _rng.randf_range(1.2, 1.8)})
		_fly.set_instance_color(i, (WINGS[i % WINGS.size()] as Color).srgb_to_linear())
	for i in 3:
		var p := AudioStreamPlayer3D.new()
		p.bus = Foley.bus()
		p.unit_size = 12.0
		p.max_distance = 80.0
		add_child(p)
		_throats.append(p)
	if DisplayServer.get_name() != "headless":
		_task = WorkerThreadPool.add_task(_make_songs)


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


func _process(delta: float) -> void:
	if not is_instance_valid(player) or not player.is_inside_tree():
		return
	_t += delta
	var at := player.global_position
	var life: Array = _life(at)
	var light := 1.0 - WorldTime.night_amount()
	var calm := 1.0 - _storm()
	_think -= delta
	if _think <= 0.0:
		_think = 0.25
		for f in _flocks:
			_tend(f, at, float(life[0]) if light > 0.4 and calm > 0.6 else 0.0)
		_tend_flies(at, float(life[1]) if light > 0.5 and calm > 0.7 else 0.0)
	for f in _flocks:
		if f.state != "none":
			_move_flock(f, delta, at)
	_move_flies()
	_move_soar(delta, at, light * calm)
	_sing(delta, at, life, light < 0.45, calm)


func _biome(at: Vector3) -> int:
	var gen: Variant = get_parent().get("gen")
	if gen is BeyondWorldGen and not (gen as BeyondWorldGen).biome.is_empty():
		return clampi((gen as BeyondWorldGen).biome_at(at.x, at.z), 0, LIFE.size() - 1)
	return -1


func _life(at: Vector3) -> Array:
	var b := _biome(at)
	return TOWN if b < 0 else LIFE[b]


func _storm() -> float:
	var w := get_parent().get_node_or_null("Atmosphere/Weather")
	return float(w.get("amount")) if w else 0.0


## Open, fairly flat ground at this place, or INF.
func _ground(x: float, z: float, near_y: float) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, near_y + 35.0, z), Vector3(x, near_y - 35.0, z), 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or (hit.normal as Vector3).y < 0.85 or not hit.collider is Node:
		return Vector3.INF
	var path := String((hit.collider as Node).get_path()).to_lower()
	if not (path.contains("terrain") or path.contains("ground")) or (hit.position as Vector3).y < Adventurer.water_level + 0.3:
		return Vector3.INF
	return hit.position


# --- flocks ------------------------------------------------------------------------

func _tend(f: Dictionary, at: Vector3, chance: float) -> void:
	match String(f.state):
		"none":
			f.wait = float(f.wait) - 0.25
			if float(f.wait) <= 0.0:
				f.wait = 3.0
				if _rng.randf() < chance:
					_settle(f, at)
		"down":
			var c: Vector3 = f.centre
			if c.distance_to(at) > 95.0 or chance <= 0.0 and _rng.randf() < 0.1:
				_startle(f, at) if chance <= 0.0 else _clear(f)
				return
			if c.distance_to(at) < SCARE + 2.0:
				_startle(f, at)
				return
			for g in ["mobs", "npcs"]:
				for n: Node3D in get_tree().get_nodes_in_group(g):
					if n.global_position.distance_squared_to(c) < 25.0:
						_startle(f, n.global_position)
						return


func _settle(f: Dictionary, at: Vector3) -> void:
	var a := _rng.randf() * TAU
	var d := _rng.randf_range(24.0, 52.0)
	var c := _ground(at.x + cos(a) * d, at.z + sin(a) * d, at.y)
	if c == Vector3.INF:
		f.wait = 0.5
		return
	var birds: Array = []
	var mm: MultiMesh = f.mm
	var coat: Color = PLUMAGE[_biome(c)]   # -1 = the last one, the town's
	for i in _rng.randi_range(5, mm.instance_count):
		var p := _ground(c.x + _rng.randfn(0.0, 1.7), c.z + _rng.randfn(0.0, 1.7), c.y)
		if p == Vector3.INF:
			continue
		mm.set_instance_color(birds.size(), coat.lightened(_rng.randf_range(0.0, 0.16)).srgb_to_linear())
		birds.append({"p": p, "v": Vector3.ZERO, "yaw": _rng.randf() * TAU, "go": -1.0, "hop": _rng.randf_range(0.3, 3.0),
			"nod": 0.0, "size": _rng.randf_range(0.85, 1.1), "beat": _rng.randf_range(6.5, 8.5), "seed": _rng.randf(), "from": p, "ht": 1.0})
	if birds.size() < 3:
		f.wait = 0.5
		return
	f.merge({"birds": birds, "centre": c, "state": "down", "age": 0.0}, true)
	mm.visible_instance_count = birds.size()


func _startle(f: Dictionary, from: Vector3) -> void:
	f.state = "up"
	f.age = 0.0
	bursts += 1
	var away: Vector3 = f.centre - from
	away.y = 0.0
	away = away.normalized() if away.length() > 0.1 else Vector3.RIGHT.rotated(Vector3.UP, _rng.randf() * TAU)
	f.away = away
	for b: Dictionary in f.birds:
		# The nearest goes first and the alarm runs through the rest.
		b.go = clampf(((b.p as Vector3).distance_to(from) - 5.0) * 0.06, 0.0, 0.6) + _rng.randf() * 0.18
	if DisplayServer.get_name() != "headless":
		for k in 3:
			_voice(Foley.stream("wing"), f.centre, -7.0 - k * 2.0, _rng.randf_range(2.2, 3.0), k)


func _clear(f: Dictionary) -> void:
	f.state = "none"
	f.birds = []
	f.wait = _rng.randf_range(6.0, 20.0)
	(f.mm as MultiMesh).visible_instance_count = 0


func _move_flock(f: Dictionary, delta: float, _at: Vector3) -> void:
	var mm: MultiMesh = f.mm
	f.age = float(f.age) + delta
	var up: bool = f.state == "up"
	var i := 0
	for b: Dictionary in f.birds:
		var p: Vector3 = b.p
		var flying := false
		if up:
			b.go = float(b.go) - delta
			flying = float(b.go) <= 0.0
		if flying:
			var v: Vector3 = b.v
			if v == Vector3.ZERO:
				v = (f.away as Vector3) * 3.0 + Vector3(_rng.randf_range(-2, 2), 4.5, _rng.randf_range(-2, 2))
			# Up and away, the flock wheeling together.
			var wheel := sin(float(f.age) * 0.9 + float(b.seed)) * 5.0
			var want: Vector3 = (f.away as Vector3) * 11.0 + (f.away as Vector3).cross(Vector3.UP) * wheel
			want.y = lerpf(5.5, 1.2, smoothstep(1.0, 5.0, float(f.age)))
			v = v.lerp(want, 1.0 - exp(-delta * 1.8))
			p += v * delta
			b.v = v
			b.yaw = lerp_angle(float(b.yaw), atan2(-v.x, -v.z), 1.0 - exp(-delta * 7.0))
		else:
			b.hop = float(b.hop) - delta
			b.nod = move_toward(float(b.nod), 1.0 if fmod(_t * 1.7 + float(b.seed) * 9.0, 2.6) < 0.35 else 0.0, delta * 9.0)
			if float(b.hop) < 0.0:      # a hop to the next seed
				if float(b.ht) >= 1.0:
					b.yaw = float(b.yaw) + _rng.randf_range(-1.3, 1.3)
					b.ht = 0.0
					b.from = p
				b.ht = minf(float(b.ht) + delta * 5.5, 1.0)
				var step := Vector3(-sin(float(b.yaw)), 0, -cos(float(b.yaw))) * 0.28
				p = (b.from as Vector3) + step * float(b.ht)
				p.y += sin(float(b.ht) * PI) * 0.09
				if float(b.ht) >= 1.0:
					b.hop = _rng.randf_range(0.5, 4.0)
					if p.distance_to(f.centre) > 4.0:
						b.yaw = float(b.yaw) + PI
		b.p = p
		var s := float(b.size) * (1.0 - smoothstep(8.0, 10.5, float(f.age)) if up else 1.0)
		var basis := Basis(Vector3.UP, float(b.yaw))
		if flying:
			basis = basis * Basis(Vector3.RIGHT, clampf((b.v as Vector3).y * 0.09, -0.4, 0.6))
		mm.set_instance_transform(i, Transform3D(basis.scaled(Vector3.ONE * maxf(s, 0.001)), p + Vector3(0, 0.1, 0)))
		mm.set_instance_custom_data(i, Color(float(b.beat) if flying else 0.0, float(b.seed), 1.0 if flying else 0.0, 0.0 if flying else float(b.nod)))
		i += 1
	if up and float(f.age) > 10.5:
		_clear(f)


# --- far overhead ------------------------------------------------------------------

func _move_soar(delta: float, at: Vector3, want: float) -> void:
	_soar_on = move_toward(_soar_on, 1.0 if want > 0.6 else 0.0, delta * 0.25)
	if _soar_c == Vector3.ZERO or Vector2(_soar_c.x - at.x, _soar_c.z - at.z).length() > 260.0:
		_soar_c = at + Vector3(_rng.randf_range(-70, 70), 0, _rng.randf_range(-70, 70))
		_soar_on = 0.0
	_soar.visible_instance_count = 4 if _soar_on > 0.0 else 0
	if _soar_on <= 0.0:
		return
	_soar_c.y = lerpf(_soar_c.y, at.y, delta * 0.1)
	for i in 4:
		var r := 26.0 + i * 9.0
		var a := _t * (0.13 + i * 0.011) + i * 1.9
		var p := _soar_c + Vector3(cos(a) * r, 52.0 + i * 7.0 + sin(_t * 0.21 + i) * 5.0, sin(a) * r)
		var fwd := Vector3(-sin(a), 0, cos(a))
		var b := Basis.looking_at(fwd) * Basis(Vector3.BACK, 0.35)
		_soar.set_instance_transform(i, Transform3D(b.scaled(Vector3.ONE * 4.2 * _soar_on), p))
		# Mostly gliding; a few beats now and then.
		_soar.set_instance_custom_data(i, Color(1.6 if sin(_t * 0.37 + i * 2.1) > 0.82 else 0.0, i * 0.3, 1.0, 0.0))
		_soar.set_instance_color(i, Color(0.05, 0.045, 0.045))


# --- butterflies -------------------------------------------------------------------

func _tend_flies(at: Vector3, share: float) -> void:
	for i in FLUTTER:
		var f := _flies[i]
		var gone := (f.home as Vector3).distance_to(at) > 26.0
		if i >= roundi(FLUTTER * share):
			if gone:
				f.home = Vector3(0, -999, 0)
		elif gone:
			var a := _rng.randf() * TAU
			var d := _rng.randf_range(9.0, 23.0)
			var g := _ground(at.x + cos(a) * d, at.z + sin(a) * d, at.y)
			if g != Vector3.INF:
				f.home = g
			return   # one new one at a time


func _move_flies() -> void:
	for i in FLUTTER:
		var f := _flies[i]
		var home: Vector3 = f.home
		if home.y < -900.0:
			_fly.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * 0.001), home))
			continue
		var s: float = f.seed
		var p := home + Vector3(sin(_t * 0.43 + s) * 2.2 + sin(_t * 1.7 + s * 3.0) * 0.5,
			0.75 + sin(_t * 0.9 + s * 2.0) * 0.4 + sin(_t * 5.1 + s) * 0.08, cos(_t * 0.37 + s * 1.3) * 2.2 + cos(_t * 1.9 + s) * 0.5)
		var yaw := _t * 0.5 + s + sin(_t * 1.3 + s) * 1.2
		_fly.set_instance_transform(i, Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * float(f.size)), p))
		_fly.set_instance_custom_data(i, Color(9.0, fmod(s, 1.0), 1.0, 0.0))


# --- songs --------------------------------------------------------------------------

func _sing(delta: float, at: Vector3, life: Array, night: bool, calm: float) -> void:
	_song -= delta
	if _song > 0.0:
		return
	_song = _rng.randf_range(2.5, 8.0) * (1.6 if night else 1.0)
	var list: Array = life[3 if night else 2]
	if list.is_empty() or calm < 0.6 or DisplayServer.get_name() == "headless":
		return
	_mutex.lock()
	var takes: Array = _songs.get(list[_rng.randi() % list.size()], [])
	_mutex.unlock()
	if takes.is_empty():
		return
	var a := _rng.randf() * TAU
	var where := at + Vector3(cos(a), 0, sin(a)) * _rng.randf_range(14.0, 38.0) + Vector3(0, _rng.randf_range(1.0, 8.0), 0)
	_voice(takes[_rng.randi() % takes.size()], where, _rng.randf_range(-17.0, -11.0), _rng.randf_range(0.93, 1.07), _rng.randi() % 3)


func _voice(s: AudioStream, where: Vector3, db: float, pitch: float, slot: int) -> void:
	var p := _throats[slot]
	p.stream = s
	p.volume_db = db
	p.pitch_scale = pitch
	p.global_position = where
	p.play()


func _make_songs() -> void:
	for n: String in ["lark", "finch", "thrush", "knock", "raven", "hawk", "frog", "curlew", "chime", "owl", "cricket"]:
		var takes := []
		for k in 3:
			takes.append(song(n, k))
		_mutex.lock()
		_songs[n] = takes
		_mutex.unlock()


## A phrase as a list of notes: [start s, length s, from Hz, to Hz, level, buzz 0..1].
static func song(name: String, take: int) -> AudioStreamWAV:
	var r := RandomNumberGenerator.new()
	r.seed = (name + str(take)).hash()
	var notes: Array = []
	var t := 0.02
	match name:
		"lark":
			for i in r.randi_range(14, 24):
				var f := r.randf_range(2600.0, 4700.0)
				notes.append([t, 0.055, f, f * r.randf_range(0.75, 1.3), r.randf_range(0.5, 1.0), 0.0])
				t += r.randf_range(0.06, 0.1)
		"finch":
			var f := r.randf_range(3300.0, 4200.0)
			for i in r.randi_range(3, 7):
				notes.append([t, 0.07, f, f * 0.72, 0.9, 0.0])
				t += 0.13 - i * 0.006
			notes.append([t, 0.22, f * 0.65, f * 1.05, 1.0, 0.15])
		"thrush":
			var scale := [1760.0, 1975.0, 2217.0, 2637.0, 2960.0]
			for i in r.randi_range(3, 5):
				var f: float = scale[r.randi() % 5]
				notes.append([t, r.randf_range(0.14, 0.3), f, f * r.randf_range(0.96, 1.04), 0.9, 0.0])
				t += r.randf_range(0.2, 0.34)
		"knock":
			for i in r.randi_range(9, 15):
				notes.append([t, 0.02, 900.0, 500.0, 1.0 - i * 0.04, 0.9])
				t += 0.052
		"raven":
			for i in r.randi_range(2, 3):
				notes.append([t, 0.26, 620.0, 470.0, 1.0, 1.0])
				t += r.randf_range(0.38, 0.5)
		"hawk":
			notes.append([t, 0.95, 2900.0, 2050.0, 1.0, 0.35])
		"frog":
			for i in r.randi_range(3, 7):
				notes.append([t, 0.09, 420.0, 560.0, 1.0, 0.8])
				t += r.randf_range(0.16, 0.24)
		"curlew":
			notes.append([t, 0.4, 1250.0, 1500.0, 0.8, 0.0])
			t += 0.5
			for i in r.randi_range(2, 5):
				notes.append([t, 0.2, 1500.0, 2250.0, 0.9, 0.0])
				t += 0.24
		"chime":
			for i in r.randi_range(2, 5):
				var f: float = [1568.0, 1865.0, 2093.0, 2349.0, 3136.0][r.randi() % 5]
				notes.append([t, 1.1, f, f, 0.6, 0.0])
				t += r.randf_range(0.14, 0.4)
		"owl":
			for at: float in [0.0, 0.55, 0.78, 1.15]:
				notes.append([t + at, 0.2 if at in [0.55, 0.78] else 0.38, 400.0, 372.0, 1.0, 0.0])
		"cricket":
			for c in r.randi_range(3, 6):
				for i in 3:
					notes.append([t, 0.028, 4350.0, 4300.0, 0.7, 0.2])
					t += 0.045
				t += 0.32
	var end := 0.0
	for n: Array in notes:
		end = maxf(end, float(n[0]) + float(n[1]))
	var out := PackedFloat32Array()
	out.resize(int((end + 0.05) * Foley.RATE))
	for n: Array in notes:
		var first := int(float(n[0]) * Foley.RATE)
		var count := int(float(n[1]) * Foley.RATE)
		var ph := 0.0
		var rough := 0.0
		var ring: bool = name == "chime"
		for i in count:
			var x := float(i) / count
			ph += TAU * lerpf(float(n[2]), float(n[3]), x) / Foley.RATE
			rough += (r.randf_range(-1.0, 1.0) - rough) * 0.3
			var env := exp(-x * 5.0) * minf(i / 60.0, 1.0) if ring else sin(PI * pow(x, 0.7))
			var v := sin(ph) + 0.18 * sin(ph * 2.0)
			var buzz: float = n[5]
			if buzz > 0.0:
				v = lerpf(v, signf(sin(ph * 0.25)) * 0.5 * (0.5 + 0.5 * sin(ph)) + rough * 1.4, buzz)
			out[first + i] += v * env * float(n[4])
	return Foley._wav(out, 0.6, false)


# --- bodies --------------------------------------------------------------------------

func _multi(mesh: Mesh, count: int) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = count
	mm.visible_instance_count = count if mesh != null and count == FLUTTER else 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-5000, -500, -5000), Vector3(10000, 3000, 10000))
	add_child(mi)
	return mm


static func _mat() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://art/shaders/small_wings.gdshader")
	return m


## A plump little bird, about 26 cm long, facing -Z. Vertex colour shades the coat.
static func _bird_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Body: rings along Z, [z, centre height, radius, shade].
	var rings := [[-0.17, 0.085, 0.004, 0.35], [-0.135, 0.09, 0.016, 0.35], [-0.125, 0.092, 0.03, 0.9], [-0.09, 0.095, 0.038, 1.0],
		[-0.05, 0.06, 0.045, 1.1], [0.0, 0.035, 0.062, 1.15], [0.06, 0.035, 0.045, 1.0], [0.1, 0.045, 0.02, 0.85]]
	const SIDES := 8
	for r in rings.size() - 1:
		for s in SIDES:
			var quad := []
			for c: Array in [[r, s], [r + 1, s], [r + 1, s + 1], [r, s + 1]]:
				var ring: Array = rings[c[0]]
				var a := TAU * int(c[1]) / SIDES
				var n := Vector3(cos(a), sin(a), 0)
				quad.append([Vector3(n.x * ring[2], float(ring[1]) + n.y * float(ring[2]) * 1.05, ring[0]), n, float(ring[3]) * (1.0 if n.y > -0.2 else 1.7)])
			for k: int in [0, 1, 2, 0, 2, 3]:
				_v(st, quad[k][0], quad[k][1], 0.0, quad[k][2])
	# Tail fan.
	for t: Array in [[Vector3(0, 0.048, 0.08), Vector3(-0.035, 0.045, 0.2), Vector3(0.035, 0.045, 0.2)]]:
		for p: Vector3 in t:
			_v(st, p, Vector3.UP, 0.0, 0.7)
	# Wings: root chord, a bent hand, pointed tip.
	for side: float in [-1.0, 1.0]:
		var pts := [[Vector3(0.03, 0.07, -0.05), 0.02], [Vector3(0.03, 0.07, 0.06), 0.02], [Vector3(0.13, 0.07, -0.065), 0.55],
			[Vector3(0.13, 0.07, 0.065), 0.55], [Vector3(0.27, 0.07, 0.03), 1.0]]
		for k: int in [0, 1, 2, 2, 1, 3, 2, 3, 4]:
			var p: Vector3 = pts[k][0]
			_v(st, Vector3(p.x * side, p.y, p.z), Vector3.UP, pts[k][1], 0.8 - 0.35 * float(pts[k][1]))
	var m := st.commit()
	m.surface_set_material(0, _mat())
	return m


static func _butterfly_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [-1.0, 1.0]:
		var fore := [Vector2(0.004, -0.01), Vector2(0.05, -0.05), Vector2(0.075, -0.03), Vector2(0.06, 0.0), Vector2(0.004, 0.008)]
		var hind := [Vector2(0.004, 0.004), Vector2(0.05, 0.006), Vector2(0.055, 0.03), Vector2(0.03, 0.05), Vector2(0.004, 0.02)]
		for w: Array in [fore, hind]:
			for k in range(1, 4):
				for q: int in [0, k, k + 1]:
					var p: Vector2 = w[q]
					# Dark at the rim.
					_v(st, Vector3(p.x * side, 0, p.y), Vector3.UP, clampf(p.x / 0.075, 0.02, 1.0), 1.0 if p.x < 0.045 else 0.35)
	for p: Vector3 in [Vector3(-0.004, 0, -0.03), Vector3(0.004, 0, -0.03), Vector3(0, 0, 0.035)]:
		_v(st, p, Vector3.UP, 0.0, 0.12)
	var m := st.commit()
	var mat := _mat()
	mat.set_shader_parameter("reach", 1.25)
	m.surface_set_material(0, mat)
	return m


static func _v(st: SurfaceTool, p: Vector3, n: Vector3, wing: float, shade: float) -> void:
	st.set_color(Color(shade, shade, shade))
	st.set_normal(n)
	st.set_uv(Vector2(wing, 0))
	st.add_vertex(p)
