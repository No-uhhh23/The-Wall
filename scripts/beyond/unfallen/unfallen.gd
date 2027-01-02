class_name Unfallen
extends Node3D
## The Unfallen: a wave of light, taller than the Wall, that stopped one
## heartbeat before it broke over the Hushback Mountains three hundred years
## ago. Seen from the whole land beyond. A road runs through it (the Middle
## Door), in it hangs a great hall where it is still that afternoon, and from
## the stone palm at the top of the hall a current climbs to its crest.
##
##   Unfallen.attach(beyond)      # one line in beyond.gd
##
## From afar it is two meshes with one material (models/beyond/unfallen,
## sculpted by tools/unfallen/, see README there) that take the sky's colours
## every frame. The rest (UnfallenHall, UnfallenCrest) is built in slices when
## the player first comes within BUILD_RANGE, and put away beyond HIDE_RANGE.
##
## Once a day, as the sun goes, it slips: a pulse of light from foot to lip, a
## low sound, and the shadows in its walls come one step nearer.

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const Foley := preload("res://scripts/polish/foley.gd")
const Underfoot := preload("res://scripts/polish/underfoot_tag.gd")
const FOLDER := "res://models/beyond/unfallen/"
const AT := Vector3(-180, 0, -2070)
const BUILD_RANGE := 900.0
const HIDE_RANGE := 1500.0
## What its houses are drawn with (TownMats loads these on first use).
const PICTURES := ["stone/wall_relief.png", "stone/wall_paint.png", "stone/face_relief.png", "stone/face_paint.png",
	"stone/pave_relief.png", "stone/pave_paint.png", "stone/cobble_relief.png", "stone/cobble_paint.png",
	"stone/pottery_motifs.png", "doors/motifs.png", "doors/bands.png", "nature/nature_albedo_height.webp", "nature/nature_normal_rough.webp"]
const SLIP_HOUR := 19.0
const SLIP_SECONDS := 13.0
const INSIDE_LAYER := 1 << 16            # what only the lights in the hall touch
const SHELL_LAYER := 1 << 17             # the walls of the road and the hall
const STRIDE := 0.72                       # metres the shadows come nearer with each slip
## Local places (tools/unfallen/wave.py: CREST, ROAD; inside.py: HALL).
const CREST := Vector3(409.8, 1281.0, 74.1)
const HALL := Vector3(0, 100, -190)
const HALL_RADIUS := 46.0
const SOUTH := 28.0
const NORTH := -540.0
const ROAD: Array[Vector2] = [Vector2(-510, 40), Vector2(-242, 100), Vector2(-138, 100), Vector2(-90, 98), Vector2(30, 90)]

var gen: Object                            # BeyondWorldGen, or anything with height_at(x, z)
var player: Node3D
var far_material: ShaderMaterial
var spray_material: ShaderMaterial
var inside_material: ShaderMaterial
var lights: Array[ShaderMaterial] = []     # the standing daylight, wants flow_time
var hall: Node3D
var crest: Node3D
var near: Node3D
var built := false
signal slipped
signal whole

var _day_night: Node
var _air: Node
var _flow := 0.0
var _slip_t := -1.0
var _last_hour := -1.0
var _check := 0.0
var _building := false
var _indoors := 0.0                        # how far that day's air has closed round the camera
var _old_air: Environment
var _kept: Array[Resource] = []
var _seen_from := Vector3.INF


static func attach(beyond: Node3D) -> Unfallen:
	var u := Unfallen.new()
	u.name = "Unfallen"
	u.position = AT
	u.gen = beyond.get("gen")
	u.player = beyond.get("player")
	beyond.add_child(u)
	return u


func _ready() -> void:
	add_to_group("unfallen")
	process_priority = 110         # after DayNight and BeyondAtmosphere (100): between the two it saw plain and tinted air by turns, and flashed
	far_material = ShaderMaterial.new()
	far_material.shader = load("res://art/shaders/unfallen.gdshader")
	far_material.set_shader_parameter("noise_tex", BeyondTerrainTex.noise_texture())
	far_material.set_shader_parameter("held_tex", load("res://textures/unfallen/held_day.webp"))
	_far("wave", self)
	_far("crown", self)
	spray_material = ShaderMaterial.new()
	spray_material.shader = load("res://art/shaders/unfallen_spray.gdshader")
	spray_material.set_shader_parameter("noise_tex", BeyondTerrainTex.noise_texture())
	_far("spray", self).material_override = spray_material
	_last_hour = WorldTime.hour()
	_follow_sky()


func _far(what: String, parent: Node3D) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.name = what.capitalize()
	m.mesh = load(FOLDER + what + ".res")
	m.material_override = far_material
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # it would put half the land in the dark
	m.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	parent.add_child(m)
	return m


static func road_y(z: float) -> float:
	if z <= ROAD[0].x:
		return ROAD[0].y
	for i in ROAD.size() - 1:
		if z <= ROAD[i + 1].x:
			return lerpf(ROAD[i].y, ROAD[i + 1].y, inverse_lerp(ROAD[i].x, ROAD[i + 1].x, z))
	return ROAD[-1].y


## Under the wave, in its road or its hall (world place): no weather comes in.
static func covers(at: Vector3) -> bool:
	var p := at - AT
	if p.z > SOUTH or p.z < NORTH or p.y > 300.0:
		return false
	return absf(p.x) < 15.0 or Vector2(p.x, p.z).distance_to(Vector2(HALL.x, HALL.z)) < HALL_RADIUS + 12.0


## On the old paving of the road (world place).
static func paved(x: float, z: float) -> bool:
	return absf(x - AT.x) < 3.1 and z < AT.z + SOUTH + 32.0 and z > AT.z + NORTH - 22.0


## Height of the land under a local spot.
func ground(x: float, z: float) -> float:
	if gen and gen.has_method("height_at"):
		return float(gen.height_at(AT.x + x, AT.z + z))
	return road_y(z)


func _process(delta: float) -> void:
	_flow += delta
	_follow_sky()
	_watch_the_hour()
	if _slip_t >= 0.0:
		_run_slip(delta)
	_keep_that_day(delta)
	_shut_out(built and _sealed())
	for m in lights:
		m.set_shader_parameter("flow_time", _flow)
	if inside_material:
		inside_material.set_shader_parameter("flow_time", _flow)
	if not is_instance_valid(player):
		return
	var p := player.global_position - global_position
	var d := Vector2(p.x, p.z).length()
	if built:
		if near.visible != (d < HIDE_RANGE):      # at once: one may arrive here in a single step
			near.visible = d < HIDE_RANGE
		return
	_check -= delta
	if _check > 0.0:
		return
	_check = 0.5
	if not _building and d < BUILD_RANGE:
		build_near()


## Everything up close. Awaitable; safe to call once.
func build_near() -> void:
	if _building or built:
		return
	_building = true
	Pace.build_in_play()
	await _build_all()
	if _building:
		_building = false
		Pace.built_in_play()
	if built:
		whole.emit()


func _exit_tree() -> void:
	if _building:                  # left half way: the rest is never built
		_building = false
		Pace.built_in_play()


func _build_all() -> void:
	near = Node3D.new()
	near.name = "Near"
	add_child(near)
	# One file after the other: all at once they keep every core busy, and the
	# frame waits. The pictures are for whoever starts beyond the Wall and has
	# not seen the outpost's stone and wood yet.
	for f: String in PICTURES:
		_kept.append(await _loaded("res://art/textures/" + f))
	for f in ["mouths.res", "lining.res", "arm.res", "shaft.res", "wave_shape.res", "lining_shape.res", "arm_shape.res"]:
		_kept.append(await _loaded(f))
	for i in UnfallenRunners.PEOPLE + 1:
		_kept.append(await _loaded(UnfallenRunners.FILE % i))
	await Pace.on_worker(Foley.stream.bind("wind"), "unfallen: wind")      # made by sum the first time, 60 ms
	await UnfallenFinds.shape_all()
	await Pace.rest("unfallen: files")
	_far("mouths", near)
	_solid("wave_shape.res", near, "stone")
	await Pace.rest("unfallen: skin")
	inside_material = ShaderMaterial.new()
	inside_material.shader = load("res://art/shaders/unfallen_inside.gdshader")
	inside_material.set_shader_parameter("noise_tex", BeyondTerrainTex.noise_texture())
	inside_material.set_shader_parameter("crowd_tex", load("res://textures/unfallen/crowd.webp"))
	inside_material.set_shader_parameter("stride", strides())
	hall = UnfallenHall.new()
	hall.name = "Hall"
	hall.wave = self
	near.add_child(hall)
	await hall.build()
	if not is_inside_tree():
		return
	crest = UnfallenCrest.new()
	crest.name = "Crest"
	crest.wave = self
	near.add_child(crest)
	await crest.build()
	if not is_inside_tree():
		return
	LootCache.populate(near)
	built = true


## Reads a file on another thread, a frame at a time.
func _loaded(file: String) -> Resource:
	if not file.begins_with("res://"):
		file = FOLDER + file
	if ResourceLoader.has_cached(file):
		return load(file)
	Reads.ask(file)
	while ResourceLoader.load_threaded_get_status(file) == ResourceLoader.THREAD_LOAD_IN_PROGRESS and is_inside_tree():
		await get_tree().process_frame
	return ResourceLoader.load_threaded_get(file)


func _solid(file: String, parent: Node3D, underfoot: String) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = file.get_basename().to_pascal_case()
	var cs := CollisionShape3D.new()
	cs.shape = load(FOLDER + file)
	Underfoot.tag(cs, underfoot)
	body.add_child(cs)
	parent.add_child(body)
	return body


# --- sky and weather ------------------------------------------------------------

func _follow_sky() -> void:
	if not is_instance_valid(_day_night):
		_day_night = get_parent().get_node_or_null("DayNight")
	if not is_instance_valid(_air):
		_air = get_parent().get_node_or_null("Atmosphere")
	_afar("flow_time", _flow)
	# Over the Nightfold it is midnight at any hour ("gloom"): the wave seen from there too.
	_afar("night", maxf(WorldTime.night_amount(), _day_night.gloom if _day_night else 0.0))
	var sky: ShaderMaterial = _day_night.sky_mat if _day_night else null
	if sky:
		var horizon: Color = (sky.get_shader_parameter("horizon_color") as Color).srgb_to_linear()
		var zenith: Color = (sky.get_shader_parameter("zenith_color") as Color).srgb_to_linear()
		for stop: Array in [["behind_low", 0.0], ["behind_mid", 0.12], ["behind_high", 0.45]]:
			var c := _fogged(_sky_at(sky, stop[1], horizon, zenith))
			_afar(stop[0], Vector3(c.r, c.g, c.b))
		# Under a lid of cloud no blue sky lights it.
		var lid := _of(sky, "overcast", 0.0)
		horizon = horizon.lerp(_sky_at(sky, 0.05, horizon, zenith), lid)
		zenith = zenith.lerp(_sky_at(sky, 0.6, horizon, zenith), lid)
		_afar("haze_color", Vector3(horizon.r, horizon.g, horizon.b))
		_afar("sky_top", Vector3(zenith.r, zenith.g, zenith.b))
	var s := sun()
	if is_instance_valid(s):
		var c := s.light_color.srgb_to_linear() * s.light_energy
		_afar("sun_dir", s.global_basis.z)
		_afar("sun_light", Vector3(c.r, c.g, c.b))
	var w: Dictionary = _air.weather if _air else {}
	var amount := float(w.get("amount", 0.0))
	_afar("wet", amount)
	_afar("haze_max", 0.62 + 0.2 * amount)
	_afar("storm", clampf(float(w.get("fog", 0.0)) / 0.0032, 0.0, 1.0))


static func _of(sky: ShaderMaterial, what: String, or_else: float) -> float:
	var v: Variant = sky.get_shader_parameter(what)
	return float(v) if v != null else or_else


## The colour day_night_sky.gdshader paints at a height (0 horizon .. 1 overhead),
## without sun, moon and stars and with its clouds evened out. Linear.
func _sky_at(sky: ShaderMaterial, h: float, horizon: Color, zenith: Color) -> Color:
	var haze := (sky.get_shader_parameter("haze_color") as Color).srgb_to_linear()
	var shade := (sky.get_shader_parameter("cloud_shade") as Color).srgb_to_linear()
	var bright := (sky.get_shader_parameter("cloud_color") as Color).srgb_to_linear()
	var out := horizon.lerp(zenith, pow(h, 0.55))
	out = out.lerp(haze, (1.0 - smoothstep(0.0, 0.08, h)) * _of(sky, "haze_strength", 0.5))
	var cover := smoothstep(0.25, 0.75, _of(sky, "cloud_coverage", 0.45)) * smoothstep(0.0, 0.15, h)
	out = out.lerp(shade.lerp(bright, 0.5), cover)
	var lid := _of(sky, "overcast", 0.0)
	if lid > 0.0:
		var t: Variant = sky.get_shader_parameter("overcast_tint")
		var tint: Vector3 = t if t is Vector3 else Vector3.ONE * 0.7
		var under := Color(shade.r * tint.x, shade.g * tint.y, shade.b * tint.z) * 0.87
		out = out.lerp(haze.lerp(under, smoothstep(0.0, 0.22, h)), lid)
	return out


## The land's fog lies over the sky too, thick in a storm.
func _fogged(c: Color) -> Color:
	var env := get_world_3d().environment
	if env == null or not env.fog_enabled:
		return c
	var fog := env.fog_light_color.srgb_to_linear() * env.fog_light_energy
	return c.lerp(fog, (1.0 - env.fog_aerial_perspective) * env.fog_sky_affect)


## Wave, crown and spray stand in the same air.
func _afar(what: String, value: Variant) -> void:
	far_material.set_shader_parameter(what, value)
	spray_material.set_shader_parameter(what, value)


## Inside it is still that afternoon, whatever the hour or the weather out in the
## land: the camera breathes the wave's own air, faded in over the first steps.
func _keep_that_day(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	var out := get_world_3d().environment
	if cam == null or out == null or not built:
		return
	var want := 0.0
	if (crest as UnfallenCrest).riding:
		want = 1.0
	elif covers(cam.global_position):
		var p := cam.global_position - global_position
		var deep := minf(SOUTH - p.z, p.z - NORTH)
		want = smoothstep(-2.0, 46.0, deep)
	var jumped := cam.global_position.distance_to(_seen_from) > 20.0      # carried here, not walked
	_seen_from = cam.global_position
	_indoors = want if jumped else move_toward(_indoors, want, delta * 1.2)
	if _indoors <= 0.0:
		if _old_air and cam.environment == _old_air:
			cam.environment = null
		_old_air = null
		return
	if _old_air == null:
		_old_air = out.duplicate()        # shares the sky; everything else on screen stays as set
	if cam.environment != _old_air:
		cam.environment = _old_air
	var k := _indoors
	_old_air.fog_light_color = out.fog_light_color.lerp(Color(0.93, 0.70, 0.42), k)
	_old_air.fog_light_energy = lerpf(out.fog_light_energy, 0.75, k)
	_old_air.fog_density = lerpf(out.fog_density, 0.0011, k)
	_old_air.fog_aerial_perspective = lerpf(out.fog_aerial_perspective, 0.0, k)
	_old_air.fog_sun_scatter = lerpf(out.fog_sun_scatter, 0.0, k)
	_old_air.ambient_light_color = out.ambient_light_color.lerp(Color(0.80, 0.70, 0.60), k)
	_old_air.ambient_light_energy = lerpf(out.ambient_light_energy, 0.46, k)
	_old_air.ambient_light_sky_contribution = lerpf(out.ambient_light_sky_contribution, 0.0, k)


# --- what cannot be seen is not drawn -----------------------------------------------

## The road runs dead straight between its mouths and the hall, 30 m wide. Anyone
## within these lines can look along it, anyone outside them cannot:
## [z of the mouth, z where the hall begins].
const LOOKS := [Vector2(SOUTH, HALL.z + HALL_RADIUS), Vector2(NORTH, HALL.z - HALL_RADIUS)]
const TALL := 40.0           # no part of the road is higher than this
const LAND := ["Scatter", "Rim", "Trails", "Water", "Secrets", "Landmarks", "Structures", "Wonders", "Places", "WallBack"]

## Can someone at `p` (local) look along the road, through the opening nearer
## to them and out at the other one?
static func sees_through(p: Vector3, near_z: float, far_z: float) -> bool:
	var past := (p.z - near_z) * signf(near_z - far_z)
	return absf(p.x) < 18.0 + maxf(past, 0.0) * 30.0 / absf(near_z - far_z)


## Deep in the hall, where neither mouth of the road can be seen.
func _sealed() -> bool:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return false
	var p := cam.global_position - global_position
	if p.y < 100.0 or p.y > 300.0 or Vector2(p.x - HALL.x, p.z - HALL.z).length() > HALL_RADIUS + 4.0:
		return false
	for look: Vector2 in LOOKS:
		if not sees_through(p, look.y, look.x):
			continue
		# The road climbs to the hall: from its floor the north mouth lies under
		# the edge, and from high on the street both lie above the opening.
		var f := (look.y - look.x) / (p.z - look.x)
		if lerpf(road_y(look.x) + TALL, p.y, f) > road_y(look.y) and lerpf(road_y(look.x), p.y, f) < road_y(look.y) + TALL:
			return false
	return true


var _shut := false
var _hidden: Array[Node3D] = []
var _casters := 0

## The land and the outside of the wave: more than half of what a frame in the
## hall used to draw. The sun's shadow then needs only the walls of the hall,
## which keep it off the grass in here.
func _shut_out(on: bool) -> void:
	if on == _shut:
		return
	_shut = on
	if on:
		for n: Node in LAND.map(func(what: String) -> Node: return get_parent().get_node_or_null(what)) \
				+ [get_node("Wave"), get_node("Crown"), get_node("Spray")]:
			if n is Node3D and (n as Node3D).visible:
				(n as Node3D).visible = false
				_hidden.append(n)
	else:
		for n in _hidden:
			if is_instance_valid(n):
				n.visible = true
		_hidden.clear()
	var s := sun()
	if s and "shadow_caster_mask" in s:
		if on:
			_casters = s.get("shadow_caster_mask")
		s.set("shadow_caster_mask", SHELL_LAYER if on else _casters)


# --- the daily slip ---------------------------------------------------------------

func sun() -> DirectionalLight3D:
	return _day_night.light if is_instance_valid(_day_night) else null


## Metres they have come since the first day.
func strides() -> float:
	return (WorldTime.day() + (1 if WorldTime.hour() >= SLIP_HOUR else 0)) * STRIDE


func _step(to: float) -> void:
	inside_material.set_shader_parameter("stride", to)
	if hall and hall.runners:
		hall.runners.stand(to)


func _watch_the_hour() -> void:
	var h := WorldTime.hour()
	var step := h - _last_hour
	if _last_hour < SLIP_HOUR and h >= SLIP_HOUR and step < 0.5 and _slip_t < 0.0:
		slip()
	elif absf(step) > 0.5 and inside_material:   # slept, or another day loaded
		_step(strides())
	_last_hour = h


## It comes a hand's breadth nearer to breaking, and holds.
func slip() -> void:
	_slip_t = 0.0
	slipped.emit()
	if DisplayServer.get_name() == "headless" or not is_instance_valid(player):
		return
	var far := clampf(1.0 - player.global_position.distance_to(global_position + Vector3(0, 300, 0)) / 5000.0, 0.0, 1.0)
	for s: Array in [["thunder_0", 0.36, -9.0], ["bell", 0.25, -20.0]]:
		var a := AudioStreamPlayer.new()
		a.bus = Foley.bus()
		a.stream = Foley.stream(s[0])
		a.pitch_scale = s[1]
		a.volume_db = float(s[2]) + linear_to_db(0.12 + 0.88 * far * far)
		add_child(a)
		a.play()
		a.finished.connect(a.queue_free)


func _run_slip(delta: float) -> void:
	_slip_t += delta
	var k := _slip_t / SLIP_SECONDS
	var glow := smoothstep(0.0, 0.12, k) * (1.0 - smoothstep(0.7, 1.0, k))
	for m: ShaderMaterial in [far_material, inside_material]:
		if m:
			m.set_shader_parameter("slip", k)
			m.set_shader_parameter("slip_glow", glow)
	if inside_material and k < 0.6:
		_step(strides() - STRIDE * (1.0 - smoothstep(0.1, 0.5, k)))
	var cam := get_viewport().get_camera_3d()
	if cam and bool(GameSettings.get_value("camera_shake")):
		var close := clampf(1.0 - cam.global_position.distance_to(global_position + Vector3(0, 100, 0)) / 1400.0, 0.0, 1.0) * glow
		cam.h_offset = sin(_slip_t * 43.0) * 0.016 * close
		cam.v_offset = sin(_slip_t * 37.0 + 1.0) * 0.022 * close
	if k >= 1.0:
		_slip_t = -1.0
		for m: ShaderMaterial in [far_material, inside_material]:
			if m:
				m.set_shader_parameter("slip_glow", 0.0)
		if cam:
			cam.h_offset = 0.0
			cam.v_offset = 0.0


# --- nothing falls here -------------------------------------------------------------

## Close to the wave a fall is slow, and slower near the ground, so its crest
## can be left by stepping off.
func _physics_process(_delta: float) -> void:
	if not built or not (player is CharacterBody3D) or not player.is_physics_processing():
		return
	var b := player as CharacterBody3D
	if b.velocity.y > -5.0 or b.is_on_floor():
		return
	var p := b.global_position - global_position
	if absf(p.x) > 900.0 or p.z < -760.0 or p.z > 620.0:
		return
	var over := p.y - ground(p.x, p.z)
	var in_hall := Vector2(p.x - HALL.x, p.z - HALL.z).length() < HALL_RADIUS + 4.0 and p.y < HALL.y + 180.0
	b.velocity.y = maxf(b.velocity.y, -9.0 if in_hall else -lerpf(6.0, 34.0, clampf((over - 6.0) / 160.0, 0.0, 1.0)))
