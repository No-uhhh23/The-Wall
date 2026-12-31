extends Node3D
## Water that reacts to whoever is in it: you, your mount, people and monsters.
##   - rings, foam collars and wakes drawn by art/shaders/include/water_touch from
##     small uniform arrays this node fills (only while somebody is wet),
##   - pooled spray and drip particles, pooled 3D sounds (water_sfx.gd),
##   - the `event` signal for anything else that cares.
## Where the water is: the land beyond's sea level (Adventurer.water_level, the
## same number swimming uses) plus every flat "water" / "spring" surface found in
## the built town and landmarks (stream, Moonwell, baths, fountain, temple mere).
## So a new pool made with those materials works without registering it.
## Cost when everybody is dry: a 2.5 Hz look for bodies nearby and a height
## compare for each; no uploads, no particles, _process switched off.

## kinds: enter, exit, step, wade, stroke, surface, drip, impact, skim
signal event(kind: StringName, body: Node3D, at: Vector3, strength: float)

const Sfx := preload("res://scripts/water/water_sfx.gd")
const LAKE := "res://art/materials/water_lake.tres"

const MAX_RINGS := 20          # these must match water_touch.gdshaderinc
const MAX_BODIES := 8
const MAX_TRAILS := 8
const MAX_PATH := 96           # points of all trails together
const TRAIL_LIFE := 2.8
const RING_LIFE := 3.0
const RANGE := 48.0            # metres from the camera within which water reacts
const MAX_TRACKED := 24
const CELL := 4.0
const POOL_AREA := 150.0       # m2; smaller water gets the calmer "pool" material
const PLAYER := 0
const PERSON := 1
const MOB := 2
const MOUNT := 3
const PLAYER_FIRST := [true, false]

## The path someone took through the water: points left where they were made.
## It outlives its maker's stay in the water and fades in place.
class Trail:
	var radius := 0.3
	var room := 11                   # points it may hold
	var pts := PackedVector4Array()  # x, z, age, strength; oldest first
	var head := Vector2.ZERO         # which way the last stretch ran
	var fresh := false               # someone is still drawing it


static var current: Node3D     # the live WaterWorld, for shot()


class Wader:
	var body: Node3D
	var kind := 0
	var adv := false           # has `swimming` (Adventurer)
	var slot := 0
	var tick := 0
	var radius := 0.3
	var height := 1.7
	var mounted := false
	var wet := false
	var swim := false
	var under := false
	var level := -INF
	var depth := -INF
	var prev := Vector3.ZERO   # last two sampled positions, drawn in between
	var cur := Vector3.ZERO
	var vy := 0.0
	var speed := 0.0
	var dir := Vector2(0, -1)
	var travel := 0.0
	var trail: Trail
	var pause := 0.0
	var foot := 1.0
	var soak := 0.0            # 0 dry .. 1 soaked to the chest
	var drip := 0.0            # seconds of dripping left
	var drip_fx := -1
	var d2 := 0.0


const Pace := preload("res://scripts/ui/loading/load_pace.gd")

var waders: Array[Wader] = []
var uploads := 0               # frames that touched the shader so far (tests)
var pools := 0                 # water surfaces found by the scan
var mount: Node3D

var _by_id := {}
var _mats: Array[ShaderMaterial] = []
var _rings := PackedVector4Array()      # x, z, age, strength
var _ring_n := 0
var _bodies := PackedVector4Array()     # x, z, radius, strength
var _speeds := PackedFloat32Array()
var _trails: Array[Trail] = []
var _trail_info := PackedVector4Array() # first point, how many, radius, -
var _trail_box := PackedVector4Array()  # bounds
var _path := PackedVector4Array()
var _tri := PackedVector2Array()        # 3 per triangle
var _tri_y := PackedFloat32Array()
var _grid := {}                         # Vector2i cell -> PackedInt32Array of triangles
var _scan_t := 0.0
var _ticks := 0
var _eye := Vector3.ZERO
var _small: Array[CPUParticles3D] = []
var _big: Array[CPUParticles3D] = []
var _drips: Array[CPUParticles3D] = []
var _voices: Array[AudioStreamPlayer3D] = []
var _small_i := 0
var _big_i := 0
var _voice_i := 0


## parent: the scene root. scan: subtrees holding built water surfaces.
static func attach(parent: Node, scan: Array = []) -> Node3D:
	var w: Node3D = new()
	w.name = "WaterWorld"
	parent.add_child(w)
	for root in scan:
		if root is Node:
			w.scan_pools(root)
	return w


func _ready() -> void:
	current = self
	process_physics_priority = 20     # after every body has moved
	_rings.resize(MAX_RINGS)
	_bodies.resize(MAX_BODIES)
	_speeds.resize(MAX_BODIES)
	_trail_info.resize(MAX_TRAILS)
	_trail_box.resize(MAX_TRAILS)
	_path.resize(MAX_PATH)
	_mats.append(load(LAKE))
	_upload_none()
	set_process(false)
	Sfx.warm()
	_build_fx()


func _exit_tree() -> void:
	if current == self:
		current = null
	_upload_none()                    # the lake material outlives the scene


# ------------------------------------------------------------ where is the water

## Water surface height over pos, or -INF. A surface far above pos (a bath
## upstairs) does not count.
func level_at(pos: Vector3) -> float:
	var best := Adventurer.water_level
	if _grid.is_empty():
		return best
	var hit = _grid.get(Vector2i(floori(pos.x / CELL), floori(pos.z / CELL)))
	if hit == null:
		return best
	# A hair off the spot: exactly on the seam of two triangles counts as neither.
	var p := Vector2(pos.x + 0.0037, pos.z + 0.0021)
	for t: int in hit:
		var y := _tri_y[t]
		if y > best and pos.y > y - 3.0 \
				and Geometry2D.point_is_inside_triangle(p, _tri[t * 3], _tri[t * 3 + 1], _tri[t * 3 + 2]):
			best = y
	return best


## Finds flat water in a built subtree, gives small pools their calmer material
## and the Moonwell real (glowing) water instead of a plain glow disc.
func scan_pools(root: Node) -> void:
	for n in root.find_children("*", "MeshInstance3D", true, false):
		if not is_instance_valid(n) or not is_inside_tree():
			continue
		var mi := n as MeshInstance3D
		var mesh := mi.mesh as ArrayMesh
		if mesh == null:
			continue
		for s in mesh.get_surface_count():
			var key := mesh.surface_get_name(s)
			if key == "cave_water":       # its own shader, the same touch
				_add_surface(mesh.surface_get_arrays(s), mi.global_transform)
				_mats.append(mi.material_override as ShaderMaterial)
				pools += 1
				continue
			if key != "water" and key != "spring" and key != "stream":
				continue
			await Pace.rest("water: pool")   # reading a mesh back waits for the graphics card
			if not is_instance_valid(mi) or not is_inside_tree():
				break
			var area := _add_surface(mesh.surface_get_arrays(s), mi.global_transform)
			if area <= 0.0:
				continue
			pools += 1
			if key == "spring":
				mi.set_surface_override_material(s, _variant("spring"))
			elif key == "stream":
				mi.set_surface_override_material(s, _variant("stream"))
			elif area < POOL_AREA:
				mi.set_surface_override_material(s, _variant("pool"))


func _add_surface(arr: Array, xf: Transform3D) -> float:
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var idx := PackedInt32Array()
	if arr[Mesh.ARRAY_INDEX] != null:
		idx = arr[Mesh.ARRAY_INDEX]
	var direct := idx.is_empty()
	var count := vs.size() if direct else idx.size()
	var area := 0.0
	for i in range(0, count - 2, 3):
		var ia := i if direct else idx[i]
		if (xf.basis * ns[ia]).normalized().y < 0.95:
			continue
		var a := xf * vs[ia]
		var b := xf * vs[i + 1 if direct else idx[i + 1]]
		var c := xf * vs[i + 2 if direct else idx[i + 2]]
		var pa := Vector2(a.x, a.z)
		var pb := Vector2(b.x, b.z)
		var pc := Vector2(c.x, c.z)
		var size := absf((pb - pa).cross(pc - pa)) * 0.5
		if size < 0.0001:
			continue
		area += size
		var t := _tri_y.size()
		_tri.append(pa)
		_tri.append(pb)
		_tri.append(pc)
		_tri_y.append((a.y + b.y + c.y) / 3.0)
		var lo := pa.min(pb).min(pc)
		var hi := pa.max(pb).max(pc)
		for x in range(floori(lo.x / CELL), floori(hi.x / CELL) + 1):
			for z in range(floori(lo.y / CELL), floori(hi.y / CELL) + 1):
				var cell := Vector2i(x, z)
				var list: PackedInt32Array = _grid.get(cell, PackedInt32Array())
				list.append(t)
				_grid[cell] = list
	return area


func _variant(kind: String) -> ShaderMaterial:
	for m in _mats:
		if m.resource_name == kind:
			return m
	var m: ShaderMaterial = _mats[0].duplicate()
	m.resource_name = kind
	m.set_shader_parameter("wave_strength", 0.45)
	m.set_shader_parameter("foam_width", 0.14)
	if kind == "pool":      # knee deep at most: its colour has to show sooner
		m.set_shader_parameter("depth_range", 1.6)
	if kind == "stream":
		m.set_shader_parameter("wave_scale", 2.6)
		m.set_shader_parameter("wave_strength", 0.8)
		TownMats.brook(m)
	if kind == "spring":
		m.set_shader_parameter("shallow_color", Color(0.3, 0.85, 0.78))
		m.set_shader_parameter("deep_color", Color(0.05, 0.4, 0.42))
		m.set_shader_parameter("glow_color", Color(0.12, 0.62, 0.62))
		m.set_shader_parameter("glow_energy", 0.55)
	_mats.append(m)
	return m


# ---------------------------------------------------------------- who is nearby

func _refresh() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam:
		_eye = cam.global_position
	if mount == null or not is_instance_valid(mount):
		mount = get_parent().get_node_or_null("Mount") as Node3D
	var keep: Array[Wader] = []
	for n in get_tree().get_nodes_in_group("players"):
		_consider(n, PERSON, keep)
	for n in get_tree().get_nodes_in_group("mobs"):
		_consider(n, MOB, keep)
	if mount and mount.get("rider") == null:
		_consider(mount, MOUNT, keep)
	if keep.size() > MAX_TRACKED:
		keep.sort_custom(func(a: Wader, b: Wader) -> bool: return a.d2 < b.d2)
		keep.resize(MAX_TRACKED)
	for w in waders:
		if w.drip_fx >= 0 and not keep.has(w):
			_stop_drip(w)
	waders = keep
	_by_id.clear()
	for i in waders.size():
		waders[i].slot = i
		_by_id[waders[i].body.get_instance_id()] = waders[i]


func _consider(n: Node, kind: int, keep: Array[Wader]) -> void:
	var b := n as Node3D
	if b == null or not b.is_inside_tree() or b.is_queued_for_deletion():
		return
	var d2 := _eye.distance_squared_to(b.global_position)
	var w: Wader = _by_id.get(b.get_instance_id())
	var local := w.kind == PLAYER if w else (kind == PERSON and b.has_node("PlayerController"))
	if d2 > RANGE * RANGE and not local:
		return
	if w == null:
		w = Wader.new()
		w.body = b
		w.kind = PLAYER if local else kind
		w.adv = b is Adventurer
		w.cur = b.global_position
		w.prev = w.cur
		w.tick = _ticks
		if kind == MOB and b.has_method("collision_size"):
			var cs: Vector2 = b.collision_size()
			w.radius = clampf(cs.x, 0.2, 2.5)
			w.height = clampf(cs.y, 0.4, 8.0)
		elif kind == MOUNT:
			w.radius = 0.6
			w.height = 1.6
	w.d2 = 0.0 if local else d2
	keep.append(w)


# -------------------------------------------------------------------- each tick

func _physics_process(delta: float) -> void:
	_ticks += 1
	_scan_t -= delta
	if _scan_t <= 0.0:
		_scan_t = 0.4
		_refresh()
	for w in waders:
		if not w.wet and w.kind != PLAYER and (_ticks + w.slot) % 3 != 0:
			continue
		if not is_instance_valid(w.body) or not w.body.is_inside_tree():
			w.wet = false
			_stop_drip(w)
			continue
		_step(w, maxf(float(_ticks - w.tick), 1.0) * delta)


func _step(w: Wader, dt: float) -> void:
	w.tick = _ticks
	if w.adv:
		w.mounted = mount != null and is_instance_valid(mount) and mount.get("rider") == w.body
		w.radius = 0.6 if w.mounted else 0.3
	var pos := w.body.global_position
	var vel := (pos - w.cur) / dt
	if vel.length_squared() > 3600.0:    # a teleport, not a dive
		vel = Vector3.ZERO
		w.cur = pos
	w.prev = w.cur
	w.cur = pos
	var level := level_at(pos)
	var depth := level - pos.y
	if w.kind == MOB and w.body.get("_burrowed"):
		depth = -INF
	var flat := Vector2(vel.x, vel.z)
	var hs := flat.length()
	w.speed = lerpf(w.speed, hs, 1.0 - exp(-7.0 * dt))
	if hs > 0.3:
		# Bends behind the heading instead of swinging round with it.
		var turned := w.dir.lerp(flat / hs, 1.0 - exp(-6.0 * dt))
		w.dir = turned.normalized() if turned.length_squared() > 0.001 else flat / hs
	var last_vy := w.vy
	w.vy = vel.y
	if not w.wet:
		if depth > 0.03:
			w.level = level
			w.depth = depth
			_enter(w, maxf(-vel.y, -last_vy))
		elif w.drip > 0.0:
			_dripping(w, dt)
		elif w.mounted and depth > -3.5 and mount.get("flying"):
			_skim(w, depth, dt)
		return
	if depth < -0.04:
		_leave(w, maxf(vel.y, last_vy))
		return
	w.level = level
	w.depth = depth
	w.soak = clampf(maxf(depth / 1.3, w.soak - dt * 0.12), 0.0, 1.0)
	w.swim = bool(w.body.get("swimming")) if w.adv else depth > w.height * 0.75
	# Coming up for air.
	if depth > w.height + 0.1:
		w.under = true
	elif w.under and depth < w.height - 0.02:
		w.under = false
		_ring(pos, 0.5)
		_spray(pos, level, w.radius, 0.45)
		_say("surface", w, -3.0)
		event.emit(&"surface", w.body, _on(pos, level), 0.5)
	if w.under:
		return
	if hs < 0.35:
		w.pause += dt
		if w.pause > (1.5 if w.swim else 2.6):
			w.pause = 0.0
			_ring(pos, 0.16 if w.swim else 0.08)
		return
	w.pause = 0.0
	w.travel += hs * dt
	var big := w.radius > 0.55
	var power := clampf(hs / (14.0 if big else 9.0), 0.0, 1.0)
	var ahead := Vector3(w.dir.x, 0, w.dir.y)
	var side := Vector3(-w.dir.y, 0, w.dir.x) * w.foot
	if w.swim:
		if w.travel > (1.9 if big else 1.5):
			w.travel = 0.0
			w.foot = -w.foot
			var hand := pos + ahead * 0.45 + side * 0.35
			_ring(hand, 0.24 + power * 0.25)
			_spray(hand, level, 0.15, 0.14 + power * 0.3)
			_say("stroke", w, -10.0 + power * 5.5)
			event.emit(&"stroke", w.body, _on(hand, level), power)
		return
	var stride := (1.2 + hs * 0.14) if big else (0.75 + hs * 0.1)
	if w.travel < stride:
		return
	w.travel = 0.0
	w.foot = -w.foot
	var at := pos + side * w.radius * 0.5
	if depth < minf(w.height * 0.22, 0.6):
		_ring(at, 0.12 + power * 0.3 + (0.08 if big else 0.0))
		_spray(at, level, 0.1 + w.radius * 0.3, 0.12 + power * 0.5)
		_say("step", w, -15.5 + power * 9.0 + (3.0 if big else 0.0))
		event.emit(&"step", w.body, _on(at, level), power)
	else:
		_ring(at, 0.2 + power * 0.35)
		if hs > 2.5:
			_spray(pos + ahead * w.radius, level, w.radius, 0.15 + power * 0.5)
		_say("wade", w, -13.5 + power * 9.0 + (2.0 if big else 0.0))
		event.emit(&"wade", w.body, _on(at, level), power)


func _enter(w: Wader, fall: float) -> void:
	w.wet = true
	w.trail = null
	w.soak = 0.0
	w.travel = 0.0
	w.pause = 0.0
	_stop_drip(w)
	var s := 0.0
	if fall < 2.2:
		_ring(w.cur, 0.2)
		_say("step", w, -12.0)
	else:
		s = clampf((fall - 1.2) / 10.0, 0.0, 1.0)
		_ring(w.cur, (0.35 + s * 0.65) * clampf(w.radius / 0.3, 0.8, 1.4))
		_spray(w.cur, w.level, w.radius * (1.0 + s), 0.35 + s * 0.65, s > 0.25)
		_say("plunge" if s > 0.3 else "splash", w, -4.5 + s * 6.5)
	event.emit(&"enter", w.body, _on(w.cur, w.level), s)


func _leave(w: Wader, rise: float) -> void:
	w.wet = false
	w.under = false
	w.swim = false
	if w.soak > 0.2:
		var s := clampf(rise / 9.0, 0.0, 1.0)
		_ring(w.cur, 0.2 + s * 0.4)
		if rise > 1.5:
			_spray(w.cur, w.level, w.radius, 0.2 + s * 0.4)
		_say("surface", w, -8.0 + s * 3.0)
		w.pause = 0.0
		_start_drip(w)
	event.emit(&"exit", w.body, _on(w.cur, w.level), w.soak)


## A flying mount low over the water beats rings into it.
func _skim(w: Wader, depth: float, dt: float) -> void:
	w.pause += dt
	if w.pause < 0.3:
		return
	w.pause = 0.0
	var s := clampf(1.0 + depth / 3.5, 0.0, 1.0)
	var level := w.cur.y + depth
	_ring(w.cur, 0.15 + s * 0.4)
	if s > 0.5:
		_spray(w.cur, level, 1.2, s * 0.4)
	event.emit(&"skim", w.body, _on(w.cur, level), s)


## Arrows, bolts and spells: Projectile calls this with each step of a flight.
static func shot(from: Vector3, to: Vector3, kind := "arrow") -> void:
	if current != null:
		current._shot(from, to, kind)


func _shot(from: Vector3, to: Vector3, kind: String) -> void:
	if from.y <= to.y:
		return
	var level := level_at(to)
	if to.y > level or from.y <= level:
		return
	var at := from.lerp(to, (from.y - level) / (from.y - to.y))
	if at.distance_squared_to(_eye) > RANGE * RANGE:
		return
	var magic := kind == "orb" or kind == "lance"
	var s := 0.75 if magic else 0.32
	_ring(at, s)
	_spray(at, level, 0.12, s, magic)
	_voice("splash" if magic else "plop", at, 3.0 if magic else -4.5)
	event.emit(&"impact", null, at, s)


static func _on(p: Vector3, level: float) -> Vector3:
	return Vector3(p.x, level, p.z)


## Something bursts up out of the water at `at` (the Moonwell waking the fallen):
## rings, a crown of spray and a splash.
func surge(at: Vector3, strength: float) -> void:
	var level := level_at(at + Vector3(0, 0.5, 0))
	if level == -INF:
		return
	_ring(at, strength)
	_spray(at, level, 0.5, strength, true)
	_voice("splash", _on(at, level), -7.5)


## Somebody is struck down in the water: a few rings and a small splash.
static func stir(who: Node3D, strength: float) -> void:
	if is_instance_valid(current) and who.is_inside_tree():
		current.surge(who.global_position, strength)


# ----------------------------------------------------------------- the surface

func _ring(at: Vector3, strength: float) -> void:
	var i := _ring_n
	if _ring_n < MAX_RINGS:
		_ring_n += 1
	else:
		# Full: replace the ring that shows least.
		var least := INF
		for k in MAX_RINGS:
			var v := _rings[k].w * (RING_LIFE - _rings[k].z)
			if v < least:
				least = v
				i = k
	_rings[i] = Vector4(at.x, at.z, 0.0, strength)
	set_process(true)


## Runs only while somebody is wet or a ring is still spreading.
func _process(delta: float) -> void:
	var k := 0
	while k < _ring_n:
		var r := _rings[k]
		r.z += delta
		if r.z >= RING_LIFE:
			_ring_n -= 1
			_rings[k] = _rings[_ring_n]
			continue
		_rings[k] = r
		k += 1
	for t in _trails:
		t.fresh = false
	var n := 0
	var f := clampf(Engine.get_physics_interpolation_fraction(), 0.0, 1.0)
	for you in PLAYER_FIRST:    # you always get a place
		for w in waders:
			if n >= MAX_BODIES:
				break
			if not w.wet or (w.kind == PLAYER) != you:
				continue
			# Deep under, or only ankle deep, the surface hardly shows you.
			var show := clampf(w.depth / 0.45, 0.2, 1.0) * clampf(1.5 - (w.depth - w.height), 0.0, 1.0)
			if show <= 0.0:
				continue
			var p := w.prev.lerp(w.cur, f)
			_draw_trail(w, Vector2(p.x, p.z), show, delta)
			_bodies[n] = Vector4(p.x, p.z, w.radius, show)
			_speeds[n] = w.speed
			n += 1
	_age_trails(delta)
	if n == 0 and _ring_n == 0 and _trails.is_empty():
		_upload_none()
		set_process(false)
		return
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for i in _ring_n:
		var c := Vector2(_rings[i].x, _rings[i].y)
		var reach := Vector2.ONE * (1.2 + _rings[i].z * 2.8)
		lo = lo.min(c - reach)
		hi = hi.max(c + reach)
	for i in n:
		var c := Vector2(_bodies[i].x, _bodies[i].y)
		var reach := Vector2.ONE * 5.0
		lo = lo.min(c - reach)
		hi = hi.max(c + reach)
	var tn := mini(_trails.size(), MAX_TRAILS)
	var used := 0
	for i in tn:
		var t := _trails[i]
		var a := Vector2(INF, INF)
		var b := Vector2(-INF, -INF)
		_trail_info[i] = Vector4(used, t.pts.size(), t.radius, 0.0)
		for q in t.pts:
			a = a.min(Vector2(q.x, q.y))
			b = b.max(Vector2(q.x, q.y))
			_path[used] = q
			used += 1
		var reach := Vector2.ONE * (t.radius + 3.6)
		_trail_box[i] = Vector4(a.x - reach.x, a.y - reach.y, b.x + reach.x, b.y + reach.y)
		lo = lo.min(a - reach)
		hi = hi.max(b + reach)
	uploads += 1
	for m in _mats:
		m.set_shader_parameter("touch_bounds", Vector4(lo.x, lo.y, hi.x, hi.y))
		m.set_shader_parameter("touch_ring_count", _ring_n)
		m.set_shader_parameter("touch_body_count", n)
		m.set_shader_parameter("touch_rings", _rings)
		m.set_shader_parameter("touch_bodies", _bodies)
		m.set_shader_parameter("touch_speeds", _speeds)
		m.set_shader_parameter("touch_trail_count", tn)
		m.set_shader_parameter("touch_trails", _trail_info)
		m.set_shader_parameter("touch_boxes", _trail_box)
		m.set_shader_parameter("touch_path", _path)


## Lays the newest stretch of w's path. The last point rides with the body; it
## is left behind after a stride, or sooner in a turn, so the wake bends smoothly.
func _draw_trail(w: Wader, at: Vector2, show: float, delta: float) -> void:
	var power := smoothstep(0.4, 5.5, w.speed) * show
	var t := w.trail
	if t == null:
		if power < 0.03:
			return
		if _trails.size() >= MAX_TRAILS:
			if w.kind != PLAYER:
				return
			_trails.pop_back()       # (you always get a place, and the first one)
		t = Trail.new()
		t.radius = w.radius
		t.room = 19 if w.kind == PLAYER else 11
		t.pts.append(Vector4(at.x, at.y, 0.0, 0.0))
		t.pts.append(Vector4(at.x, at.y, 0.0, power))
		w.trail = t
		if w.kind == PLAYER:
			_trails.push_front(t)
		else:
			_trails.append(t)
	var k := t.pts.size() - 1
	var tail := Vector2(t.pts[k - 1].x, t.pts[k - 1].y)
	if tail.distance_squared_to(at) > 36.0:    # moved by magic: no wake across the jump
		w.trail = null
		return
	t.fresh = true
	t.radius = w.radius
	t.pts[k] = Vector4(at.x, at.y, 0.0, power)
	var gone := at - tail
	var far := gone.length()
	var stride := maxf(0.30, w.speed * TRAIL_LIFE / (t.room - 3))
	var turned := far > 0.14 and t.head != Vector2.ZERO and gone.dot(t.head) < far * 0.97
	if far < 0.05 and power < 0.03 and t.pts[k - 1].w < 0.03:
		return      # standing still: nothing new to leave
	if far > stride or turned:
		t.head = gone / far
		t.pts.append(t.pts[k])
		while t.pts.size() > t.room:
			t.pts.remove_at(_least(t))


## The point a full trail can best do without: old, and nearly on the line
## between its neighbours.
func _least(t: Trail) -> int:
	var best := 0
	var cost := t.pts[0].w * maxf(TRAIL_LIFE - t.pts[0].z, 0.0)
	for i in range(1, t.pts.size() - 2):
		var a := Vector2(t.pts[i - 1].x, t.pts[i - 1].y)
		var b := Vector2(t.pts[i].x, t.pts[i].y)
		var c := Vector2(t.pts[i + 1].x, t.pts[i + 1].y)
		var off := b.distance_to(Geometry2D.get_closest_point_to_segment(b, a, c))
		var v := (off * 6.0 + a.distance_to(c) * 0.12) * t.pts[i].w * maxf(TRAIL_LIFE - t.pts[i].z, 0.0)
		if v < cost:
			cost = v
			best = i
	return best


func _age_trails(delta: float) -> void:
	for i in range(_trails.size() - 1, -1, -1):
		var t := _trails[i]
		var last := t.pts.size() - (1 if t.fresh else 0)
		for k in last:
			t.pts[k].z += delta
		while t.pts.size() > 2 and t.pts[1].z > TRAIL_LIFE:
			t.pts.remove_at(0)
		if not t.fresh and t.pts[t.pts.size() - 1].z > TRAIL_LIFE:
			_trails.remove_at(i)
			for w in waders:
				if w.trail == t:
					w.trail = null


func _upload_none() -> void:
	for m in _mats:
		m.set_shader_parameter("touch_ring_count", 0)
		m.set_shader_parameter("touch_body_count", 0)
		m.set_shader_parameter("touch_trail_count", 0)


## Rings alive right now.
func ring_count() -> int:
	return _ring_n


# ----------------------------------------------------------- spray, drips, sound

func _build_fx() -> void:
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	grad.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.75), Color(1, 1, 1, 0)])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 32
	tex.height = 32
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX   # dark at night
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.billboard_keep_scale = true
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = tex
	mat.albedo_color = Color(0.88, 0.95, 1.0, 0.8)
	var quad := QuadMesh.new()
	quad.size = Vector2(0.07, 0.07)
	quad.material = mat
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.7, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.85), Color(1, 1, 1, 0)])
	for i in 8:
		_small.append(_emitter(quad, fade, 12, true))
	for i in 4:
		_big.append(_emitter(quad, fade, 44, true))
	for i in 4:
		var d := _emitter(quad, fade, 14, false)
		d.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		d.lifetime = 0.5
		d.spread = 20.0
		d.initial_velocity_min = 0.0
		d.initial_velocity_max = 0.3
		d.scale_amount_min = 0.3
		d.scale_amount_max = 0.6
		_drips.append(d)
	for i in 8:
		var p := AudioStreamPlayer3D.new()
		p.unit_size = 6.0
		p.max_distance = 45.0
		p.attenuation_filter_db = -8.0
		p.bus = &"SFX" if AudioServer.get_bus_index("SFX") >= 0 else &"Master"
		add_child(p)
		_voices.append(p)


func _emitter(mesh: Mesh, fade: Gradient, amount: int, burst: bool) -> CPUParticles3D:
	var c := CPUParticles3D.new()
	c.emitting = false
	c.one_shot = burst
	c.explosiveness = 0.92 if burst else 0.0
	c.amount = amount
	c.mesh = mesh
	c.color_ramp = fade
	c.local_coords = false
	c.direction = Vector3.UP
	c.gravity = Vector3(0, -9.8, 0)
	c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	c.visibility_range_end = 60.0
	if burst:
		c.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
		c.emission_ring_axis = Vector3.UP
		c.emission_ring_height = 0.02
	add_child(c)
	return c


## Droplets thrown up from the surface. strength 0..1; crown adds the tall jet
## and the wide collar of a real plunge.
func _spray(at: Vector3, level: float, radius: float, strength: float, crown := false) -> void:
	if at.distance_squared_to(_eye) > 40.0 * 40.0:
		return
	var p := Vector3(at.x, level + 0.03, at.z)
	if crown:
		_burst(_next_big(), p, radius * 1.2, 2.0 + strength * 3.2, 42.0, 0.9 + strength)
		_burst(_next_big(), p, radius * 0.4, 3.0 + strength * 4.0, 12.0, 1.0 + strength * 1.3)
	else:
		_small_i = (_small_i + 1) % _small.size()
		_burst(_small[_small_i], p, radius, 1.1 + strength * 3.4, 38.0, 0.6 + strength * 0.9)


func _next_big() -> CPUParticles3D:
	_big_i = (_big_i + 1) % _big.size()
	return _big[_big_i]


func _burst(c: CPUParticles3D, at: Vector3, radius: float, up: float, spread: float, size: float) -> void:
	c.global_position = at
	c.emission_ring_radius = radius
	c.emission_ring_inner_radius = radius * 0.6
	c.initial_velocity_min = up * 0.45
	c.initial_velocity_max = up
	c.spread = spread
	c.scale_amount_min = size * 0.4
	c.scale_amount_max = size
	c.lifetime = clampf(up * 2.0 / 9.8, 0.25, 1.6)   # gone as it falls back in
	c.restart()


func _start_drip(w: Wader) -> void:
	w.drip = 1.5 + w.soak * 5.0
	for i in _drips.size():
		if not _drips[i].has_meta("busy"):
			_drips[i].set_meta("busy", true)
			w.drip_fx = i
			break
	event.emit(&"drip", w.body, w.cur, w.soak)


func _dripping(w: Wader, dt: float) -> void:
	w.drip -= dt
	if w.drip <= 0.0:
		_stop_drip(w)
		return
	w.pause -= dt
	var beat := w.pause <= 0.0
	if beat:
		w.pause = randf_range(0.18, 0.5)
		if w.kind == PLAYER or randf() < 0.3:
			_voice("drip", w.cur, -14.0)
	if w.drip_fx >= 0:
		var c := _drips[w.drip_fx]
		var h := w.height * (0.35 + 0.3 * w.soak)
		c.global_position = w.cur + Vector3(0, h, 0)
		c.emission_box_extents = Vector3(w.radius * 0.8, h * 0.6, w.radius * 0.8)
		if beat:
			c.emitting = randf() < w.drip / 3.0   # thins out as you dry


func _stop_drip(w: Wader) -> void:
	w.drip = 0.0
	if w.drip_fx >= 0:
		_drips[w.drip_fx].emitting = false
		_drips[w.drip_fx].remove_meta("busy")
		w.drip_fx = -1


## db: as for a footstep (Sfx.EVEN). A jog on grass is about -10 in these terms, a
## sword hit about +13: a splash belongs between them, nearer the feet.
func _say(sound: String, w: Wader, db: float) -> void:
	if w.kind != PLAYER:
		if w.cur.distance_squared_to(_eye) > 30.0 * 30.0:
			return
		db -= 5.0
	if sound in ["step", "wade"]:
		db -= 8.0      # with the dry steps (Footsteps.LEVEL)
	_voice(sound, _on(w.cur, w.level), db, 0.8 if w.radius > 0.55 else 1.0)


func _voice(sound: String, at: Vector3, db: float, pitch := 1.0) -> void:
	var s := Sfx.take(sound)
	if s == null:
		return
	_voice_i = (_voice_i + 1) % _voices.size()
	var p := _voices[_voice_i]
	for v in _voices:      # a free one first, otherwise cut the oldest
		if not v.playing:
			p = v
			break
	p.stream = s
	p.global_position = at
	p.volume_db = db + float(Sfx.EVEN.get(sound, 0.0))
	p.pitch_scale = pitch * randf_range(0.92, 1.08)
	p.play()
