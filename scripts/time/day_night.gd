class_name DayNight
extends Node
## Turns WorldTime into light: sky, sun and moon, fog, ambient light,
## street lamps and lit windows. GameClock adds one to main.tscn and the
## land beyond; anything else can call DayNight.attach(scene).
##
## It works on a copy of whatever Environment the scene has, so the art
## pass's look (SSAO, glow, contrast, fog density) stays; only colours,
## brightness and the sky change with the hour. If someone swaps the
## environment (duel lighting, the intro's golden hour), the new one gets
## the same treatment, and the intro's golden hour is read as "the tour
## reached the inn": the sun goes down for real.
##
## There is one DirectionalLight3D: it is the sun by day and the moon by
## night (dim, cold), so the Wall, the vista and anything else that reads
## "the first directional light" keeps working.

const TownHours := preload("res://scripts/outpost/town/town_hours.gd")
const SKY_SHADER := preload("res://scenes/time/day_night_sky.gdshader")
const MOON_LIGHT := Color(0.58, 0.68, 1.0)
const MOON_ENERGY := 0.72
const MOON_SHADOW := 0.70      # how dark the moon's shadows are: under trees you still see where you tread
const GOLDEN_ENV := "env_golden_hour"

## Lamps and lit windows: multiplier on their built energy by day / by night.
const LAMP_DAY := 0.45
const LAMP_NIGHT := 1.35
const WINDOW_DAY := 0.7
## High enough to read as lamplight, low enough that only the brightest panes
## pass the bloom threshold (1.1) and the lead lattice shows.
const WINDOW_NIGHT := 2.3
## Lamps left on in a house where everybody has gone to bed.
const EVENING := 1.8      # a room where people are still up is lit by its fire and candles alone
const ASLEEP := 0.25
const LANTERN_DAY := 0.8
const LANTERN_NIGHT := 1.5

## Sky and light through the day. Hour -> look. Entries with "day": true
## take their colours from the scene's own (daytime) environment.
const KEYS := [
	[0.0, "night"], [4.7, "night"], [5.6, "dawn"], [6.4, "sunrise"], [8.4, "day"],
	[16.3, "day"], [17.9, "golden"], [18.8, "sunset"], [19.6, "dusk"], [20.6, "night"], [24.0, "night"],
]
const LOOKS := {
	"night": {
		"zenith": Color(0.018, 0.028, 0.075), "horizon": Color(0.07, 0.09, 0.17), "haze": Color(0.09, 0.11, 0.2),
		"sky_sun": Color(0.5, 0.55, 0.8), "cloud": Color(0.17, 0.19, 0.28), "cloud_shade": Color(0.05, 0.06, 0.1),
		"ambient": Color(0.34, 0.42, 0.64), "ambient_energy": 0.60, "sky_contrib": 0.2,
		"fog": Color(0.07, 0.09, 0.16), "fog_mult": 1.0, "light": MOON_LIGHT, "light_mult": 1.0,
		"stars": 1.0, "haze_strength": 0.35, "saturation": 0.92,
	},
	"dawn": {
		"zenith": Color(0.13, 0.17, 0.36), "horizon": Color(0.6, 0.46, 0.54), "haze": Color(0.82, 0.56, 0.52),
		"sky_sun": Color(1.0, 0.62, 0.5), "cloud": Color(0.86, 0.6, 0.64), "cloud_shade": Color(0.3, 0.27, 0.44),
		"ambient": Color(0.46, 0.46, 0.62), "ambient_energy": 1.10, "sky_contrib": 0.55,
		"fog": Color(0.48, 0.42, 0.52), "fog_mult": 1.35, "light": Color(1.0, 0.6, 0.45), "light_mult": 0.8,
		"stars": 0.25, "haze_strength": 0.5, "saturation": 1.05,
	},
	"sunrise": {
		"zenith": Color(0.24, 0.34, 0.62), "horizon": Color(0.98, 0.74, 0.54), "haze": Color(1.0, 0.82, 0.62),
		"sky_sun": Color(1.0, 0.72, 0.46), "cloud": Color(1.0, 0.84, 0.7), "cloud_shade": Color(0.55, 0.46, 0.62),
		"ambient": Color(0.52, 0.48, 0.68), "ambient_energy": 0.88, "sky_contrib": 0.7,
		"fog": Color(0.9, 0.72, 0.6), "fog_mult": 1.25, "light": Color(1.0, 0.72, 0.48), "light_mult": 0.95,
		"stars": 0.0, "haze_strength": 0.55, "saturation": 1.15,
	},
	"day": {"day": true, "stars": 0.0, "light_mult": 1.0, "fog_mult": 1.0},
	"golden": {
		"zenith": Color(0.24, 0.3, 0.58), "horizon": Color(0.98, 0.72, 0.48), "haze": Color(1.0, 0.82, 0.6),
		"sky_sun": Color(1.0, 0.7, 0.42), "cloud": Color(1.0, 0.82, 0.66), "cloud_shade": Color(0.52, 0.42, 0.62),
		"ambient": Color(0.5, 0.45, 0.7), "ambient_energy": 1.0, "sky_contrib": 0.75,
		"fog": Color(0.95, 0.7, 0.55), "fog_mult": 0.9, "light": Color(1.0, 0.74, 0.5), "light_mult": 0.95,
		"stars": 0.0, "haze_strength": 0.55, "saturation": 1.2,
	},
	"sunset": {
		"zenith": Color(0.17, 0.19, 0.44), "horizon": Color(0.98, 0.5, 0.34), "haze": Color(1.0, 0.56, 0.38),
		"sky_sun": Color(1.0, 0.5, 0.3), "cloud": Color(0.96, 0.56, 0.46), "cloud_shade": Color(0.4, 0.3, 0.5),
		"ambient": Color(0.44, 0.4, 0.62), "ambient_energy": 0.8, "sky_contrib": 0.5,
		"fog": Color(0.7, 0.5, 0.52), "fog_mult": 1.0, "light": Color(1.0, 0.6, 0.4), "light_mult": 0.9,
		"stars": 0.0, "haze_strength": 0.6, "saturation": 1.08,
	},
	"dusk": {
		"zenith": Color(0.07, 0.08, 0.22), "horizon": Color(0.36, 0.27, 0.44), "haze": Color(0.44, 0.3, 0.42),
		"sky_sun": Color(0.9, 0.45, 0.4), "cloud": Color(0.34, 0.27, 0.4), "cloud_shade": Color(0.12, 0.11, 0.2),
		"ambient": Color(0.38, 0.38, 0.64), "ambient_energy": 0.64, "sky_contrib": 0.35,
		"fog": Color(0.24, 0.21, 0.34), "fog_mult": 1.1, "light": MOON_LIGHT, "light_mult": 1.0,
		"stars": 0.45, "haze_strength": 0.45, "saturation": 1.0,
	},
}
const BETWEEN_LIGHTS := 1.1    # more ambient light while sun and moon are both low
## The bright sky where the sun has just gone down (or will come up) still lights one side of
## everything: without it the hour between sun and moon was one flat dark colour.
const AFTERGLOW := 0.62
const AFTERGLOW_COLOR := Color(1.0, 0.73, 0.64)
const AFTERGLOW_ENDS := -0.20     # height of the sun where it is gone and the moon's light begins
const LOWEST := 0.11              # no light comes flatter than this: shadows nine times as long as what throws them
const DAY_DEFAULTS := {
	"zenith": Color(0.22, 0.42, 0.78), "horizon": Color(0.7, 0.82, 0.92), "haze": Color(0.95, 0.92, 0.86),
	"sky_sun": Color(1.0, 0.94, 0.8), "cloud": Color(1.0, 0.98, 0.95), "cloud_shade": Color(0.62, 0.66, 0.8),
	"haze_strength": 0.5,
}
const SKY_PARAMS := {"zenith": "zenith_color", "horizon": "horizon_color", "haze": "haze_color",
	"sky_sun": "sun_color", "cloud": "cloud_color", "cloud_shade": "cloud_shade", "haze_strength": "haze_strength"}

var scene: Node
var world_env: WorldEnvironment
var light: DirectionalLight3D
var sky_mat: ShaderMaterial
var hud: ClockHud

## source Environment -> [our copy, its day look, base numbers]
var _envs := {}
var _driving: Environment
var _day_look := {}
var _base := {}
## 0..1: how far a place holds the sky at midnight whatever the hour (the
## Nightfold; BeyondAtmosphere sets it).
var gloom := 0.0
var moon_energy := MOON_ENERGY      # BeyondAtmosphere has its own
var _light_energy := 1.25
var _light_day_color := Color(1, 0.95, 0.86)
var _lamps: Array = []     # [Light3D, base energy]
var _stained: Array[ShaderMaterial] = []
var _rooms: Array = []     # [light inside a town house, base energy, its bedtime]
var _glows: Array = []     # [ShaderMaterial, base energy, day mult, night mult, is window glass]
var _seen := {}
var _scan_t := 0.0
var _scan_n := 0
var _lamp_t := 0.0


static func attach(p_scene: Node) -> DayNight:
	var dn := DayNight.new()
	dn.name = "DayNight"
	p_scene.add_child(dn)
	return dn


func _ready() -> void:
	scene = get_parent()
	sky_mat = ShaderMaterial.new()
	sky_mat.shader = SKY_SHADER
	world_env = scene.find_child("WorldEnvironment", true, false) as WorldEnvironment
	hud = ClockHud.new()
	hud.name = "ClockHud"
	add_child(hud)
	_find_light.call_deferred()
	update_now()


func _find_light() -> void:
	for l in scene.find_children("*", "DirectionalLight3D", true, false):
		var d := l as DirectionalLight3D
		if d.is_queued_for_deletion() or not d.visible or not d.is_inside_tree():
			continue
		light = d
		_light_energy = d.light_energy
		_light_day_color = d.light_color
		break
	update_now()


## Counts the times the sky was set; whoever tints it does so again then (BeyondAtmosphere).
var stamp := 0
var _set_hour := -1.0
var _set_gloom := -1.0
var _set_wait := 0


func _process(delta: float) -> void:
	# In step with the clock the sun moves a hundredth of a degree in four frames. When the clock
	# runs or jumps (sleep, a story) or a place darkens, every frame counts.
	_set_wait -= 1
	var on := absf(WorldTime.hour() - _set_hour)
	if _set_wait <= 0 or on > 0.02 or absf(gloom - _set_gloom) > 0.004 or world_env == null or world_env.environment != _driving:
		update_now()
	_scan_t -= delta
	if _scan_t <= 0.0:
		_scan_lamps()
		_scan_n += 1
		_scan_t = [0.6, 2.5, 6.0, 12.0][mini(_scan_n, 3)] if _scan_n < 4 else 20.0
	_lamp_t -= delta
	if _lamp_t <= 0.0:
		_lamp_t = 0.25
		_update_lamps()


# --------------------------------------------------------------- environment

func _claim_env() -> void:
	if world_env == null or not is_instance_valid(world_env):
		return
	var cur := world_env.environment
	if cur == null:
		return
	if cur == _driving:
		return
	for src in _envs:
		if _envs[src][0] == cur:
			_use(src)
			return
	var path := cur.resource_path
	if path.contains(GOLDEN_ENV):
		# The intro's "light goes golden at the inn": make it so in the sky.
		var gc := get_node_or_null("/root/GameClock")
		if gc:
			gc.intro_evening()
		if _driving:
			world_env.environment = _driving
			return
	elif path.contains("outpost_day") or path.contains("beyond_day"):
		# Someone asked for "the normal day look": that is ours.
		if _driving:
			world_env.environment = _driving
			return
	if not _envs.has(cur):
		_envs[cur] = _make_copy(cur)
	_use(cur)


func _use(src: Environment) -> void:
	var e: Array = _envs[src]
	_driving = e[0]
	_day_look = e[1]
	_base = e[2]
	world_env.environment = _driving


func _make_copy(src: Environment) -> Array:
	var env: Environment = src.duplicate()
	var sky := Sky.new()
	sky.radiance_size = src.sky.radiance_size if src.sky else Sky.RADIANCE_SIZE_64
	sky.sky_material = sky_mat
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	# The day look: the scene's own sky colours where it set them.
	var look := DAY_DEFAULTS.duplicate()
	var sm: Material = src.sky.sky_material if src.sky else null
	if sm is ShaderMaterial:
		for k in SKY_PARAMS:
			var v = (sm as ShaderMaterial).get_shader_parameter(SKY_PARAMS[k])
			if v != null:
				look[k] = v
	look["ambient"] = src.ambient_light_color
	look["ambient_energy"] = src.ambient_light_energy
	look["sky_contrib"] = src.ambient_light_sky_contribution
	look["fog"] = src.fog_light_color
	look["light"] = _light_day_color
	look["saturation"] = src.adjustment_saturation if src.adjustment_enabled else 1.0
	var base := {
		"fog_density": src.fog_density,
		"ambient_energy": src.ambient_light_energy,
		"cloud_coverage": 0.45,
		"contrast": src.adjustment_contrast,
	}
	if sm is ShaderMaterial and (sm as ShaderMaterial).get_shader_parameter("cloud_coverage") != null:
		base["cloud_coverage"] = (sm as ShaderMaterial).get_shader_parameter("cloud_coverage")
	return [env, look, base]


## The look at hour h, blended between the two nearest keys.
func sample(h: float) -> Dictionary:
	for i in range(KEYS.size() - 1):
		var a: Array = KEYS[i]
		var b: Array = KEYS[i + 1]
		if h >= a[0] and h <= b[0]:
			var t: float = 0.0 if b[0] == a[0] else (h - a[0]) / (b[0] - a[0])
			t = t * t * (3.0 - 2.0 * t)
			return _blend(_look(a[1]), _look(b[1]), t)
	return _look("night")


func _look(name: String) -> Dictionary:
	var l: Dictionary = LOOKS[name]
	if l.get("day", false):
		var d := _day_look.duplicate() if not _day_look.is_empty() else DAY_DEFAULTS.duplicate()
		for k in ["ambient", "ambient_energy", "sky_contrib", "fog", "light", "saturation"]:
			if not d.has(k):
				d[k] = {"ambient": Color(0.55, 0.6, 0.78), "ambient_energy": 1.0, "sky_contrib": 0.75,
					"fog": Color(0.74, 0.76, 0.8), "light": _light_day_color, "saturation": 1.12}[k]
		d.merge(l)
		return d
	return l


func _blend(a: Dictionary, b: Dictionary, t: float) -> Dictionary:
	var out := {}
	for k in a:
		if not b.has(k):
			out[k] = a[k]
			continue
		var va = a[k]
		var vb = b[k]
		if va is Color:
			out[k] = (va as Color).lerp(vb, t)
		elif va is float or va is int:
			out[k] = lerpf(float(va), float(vb), t)
		else:
			out[k] = vb if t > 0.5 else va
	return out


## Applies the current hour to the sky, environment and light right away.
func update_now() -> void:
	stamp += 1
	_set_wait = 4
	_set_hour = WorldTime.hour()
	_set_gloom = gloom
	_claim_env()
	WorldTime.open_side = -1.0 if scene is Node3D and scene.get("gen") is BeyondWorldGen else 1.0
	var h := WorldTime.hour()
	var k := sample(h)
	var sun := WorldTime.sun_direction(h)
	var moon := WorldTime.moon_direction(h)
	var sun_up := sun.y > AFTERGLOW_ENDS
	var light_dir := Vector3(sun.x, maxf(sun.y, LOWEST), sun.z).normalized() if sun_up else moon
	var after := smoothstep(AFTERGLOW_ENDS, -0.07, sun.y)
	var moonrise := smoothstep(AFTERGLOW_ENDS, AFTERGLOW_ENDS - 0.13, sun.y) * smoothstep(-0.04, 0.2, moon.y)
	if gloom > 0.0:
		k = _blend(k, LOOKS["night"], gloom)
		if gloom > 0.5:
			moon = WorldTime.moon_direction(23.0)
			sun = -moon
			light_dir = moon
	# Sky
	for key in SKY_PARAMS:
		if k.has(key):
			sky_mat.set_shader_parameter(SKY_PARAMS[key], k[key])
	sky_mat.set_shader_parameter("sun_dir", sun)
	sky_mat.set_shader_parameter("moon_dir", moon)
	sky_mat.set_shader_parameter("light_dir", light_dir)
	sky_mat.set_shader_parameter("star_amount", float(k.get("stars", 0.0)))
	sky_mat.set_shader_parameter("star_rotation", h / 24.0 * TAU)
	var night := maxf(WorldTime.night_amount(h), gloom)
	RenderingServer.global_shader_parameter_set(&"night_amount", night)   # the Wall and the climb's falls sink into the dark with it
	sky_mat.set_shader_parameter("moon_amount", maxf(smoothstep(0.15, 0.7, night), smoothstep(0.5, 0.9, gloom)) * smoothstep(-0.08, 0.05, moon.y))
	sky_mat.set_shader_parameter("cloud_coverage", float(_base.get("cloud_coverage", 0.45)))
	sky_mat.set_shader_parameter("ground_color", (k["horizon"] as Color).lerp(Color(0.42, 0.5, 0.6), 0.5) * lerpf(1.0, 0.35, night))
	# Environment
	if _driving:
		var env := _driving
		env.ambient_light_color = k["ambient"]
		env.ambient_light_energy = float(k["ambient_energy"]) * float(_base.get("ambient_energy", 1.0)) / maxf(float(_day_look.get("ambient_energy", 1.0)), 0.01)
		# Between sunset and moonrise (and again before dawn) neither one lights the
		# ground; without this it was darker at 19:00 than at midnight.
		var lit := maxf(smoothstep(-0.06, 0.2, sun.y), after * 0.6) if sun_up else moonrise
		env.ambient_light_energy *= 1.0 + BETWEEN_LIGHTS * (1.0 - lit) * (1.0 - gloom)
		env.ambient_light_sky_contribution = float(k["sky_contrib"])
		env.fog_light_color = k["fog"]
		env.fog_density = float(_base.get("fog_density", 0.001)) * float(k.get("fog_mult", 1.0))
		if env.adjustment_enabled:
			env.adjustment_saturation = float(k.get("saturation", 1.1))
			env.adjustment_contrast = lerpf(float(_base.get("contrast", 1.0)), 1.0, WorldTime.night_amount(h))
	# Sun / moon
	if light and is_instance_valid(light):
		var energy: float
		if sun_up:
			energy = maxf(_light_energy * smoothstep(-0.06, 0.2, sun.y) * float(k.get("light_mult", 1.0)), AFTERGLOW * after)
			light.light_color = (k["light"] as Color).lerp(AFTERGLOW_COLOR, smoothstep(0.05, -0.05, sun.y))
		else:
			energy = moon_energy * moonrise
			light.light_color = MOON_LIGHT
		if gloom > 0.5:      # the sun has gone, a moon stands in for it
			energy = moon_energy * (gloom * 2.0 - 1.0) if sun_up else moon_energy
			light.light_color = MOON_LIGHT
		elif gloom > 0.0 and sun_up:
			energy *= 1.0 - gloom * 2.0
		light.light_energy = energy
		light.shadow_enabled = energy > 0.02
		light.shadow_opacity = lerpf(1.0, MOON_SHADOW, WorldTime.night_amount(h))
		var up := Vector3.UP if absf(light_dir.y) < 0.98 else Vector3.FORWARD
		light.global_transform.basis = Basis.looking_at(-light_dir, up)
		RenderingServer.global_shader_parameter_set(&"sun_toward", light_dir)
		WorldTime.shade = Vector3(-light_dir.x, 0.0, -light_dir.z) / maxf(light_dir.y, 0.04) if light.shadow_enabled else Vector3.ZERO


# ---------------------------------------------------------- lamps and windows

## Finds street lamps, trail lanterns and lit windows. Only fixed lights
## outdoors (under the outpost, the beyond's spawns, landmarks and small places), never the
## Wall's lightning, combat flashes or rooms inside buildings.
func _scan_lamps() -> void:
	# A walk over the whole town (thousands of nodes) took 40-100 ms in one
	# frame, every 20 s in play too: now it goes a couple of ms a frame.
	if _scanning:
		return
	_scanning = true
	var stack: Array = []
	for n in ["Outpost", "Spawns", "Landmarks", "Structures", "Town"]:
		var r := scene.get_node_or_null(n)
		if r:
			stack.append_array(r.get_children())
	var until := Time.get_ticks_usec() + SCAN_SLICE_USEC
	while not stack.is_empty():
		var next: Variant = stack.pop_back()      # not typed: it may be gone since it was put here
		if not is_instance_valid(next):
			continue
		var n := next as Node
		stack.append_array(n.get_children())
		if n is OmniLight3D or n is SpotLight3D:
			_scan_light(n as Light3D)
		elif n is GeometryInstance3D and not _seen.has(n) and not _is_excluded(n, false):
			_seen[n] = true
			# Inside a building only the window glass counts (its glow shows outside).
			_collect_glows(n as GeometryInstance3D, _is_excluded(n))
		if Time.get_ticks_usec() > until:
			await get_tree().process_frame
			if not is_inside_tree():
				_scanning = false
				return
			until = Time.get_ticks_usec() + SCAN_SLICE_USEC
	_scanning = false


const SCAN_SLICE_USEC := 2000
var _scanning := false


func _scan_light(l: Light3D) -> void:
	if _seen.has(l):
		return
	if _is_excluded(l):
		_add_room(l)
		return
	_seen[l] = true
	# Firelight only; magic lights (shaft beacons, runes) glow the same day and night.
	var lc := l.light_color
	if lc.r < 0.8 or lc.b > lc.g:
		return
	_lamps.append([l, l.light_energy])


## A lamp or hearth inside a town house that goes to bed (TownBuilding "town_bed").
func _add_room(l: Light3D) -> void:
	var p := l.get_parent()
	while p and p != scene and not p.has_meta("town_door"):
		p = p.get_parent()
	if p == null or p == scene or not p.has_meta("town_bed"):
		return
	_seen[l] = true
	if l.light_color.r >= 0.8 and l.light_color.b <= l.light_color.g:
		_rooms.append([l, l.light_energy, p.get_meta("town_bed")])


func _is_excluded(n: Node, buildings := true) -> bool:
	var p := n
	while p and p != scene:
		if p is TheWall or p is CharacterBody3D:
			return true
		if buildings and (p.name.begins_with("Interior") or p.has_meta("indoor") or p.has_meta("town_door")):
			return true
		p = p.get_parent()
	return false


func _collect_glows(g: GeometryInstance3D, windows_only := false) -> void:
	var mats: Array = []
	if g.material_override:
		mats.append(g.material_override)
	var mesh: Mesh = null
	if g is MeshInstance3D:
		mesh = (g as MeshInstance3D).mesh
		for i in (g as MeshInstance3D).get_surface_override_material_count():
			var m := (g as MeshInstance3D).get_surface_override_material(i)
			if m:
				mats.append(m)
	elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh:
		mesh = (g as MultiMeshInstance3D).multimesh.mesh
	if mesh:
		for i in mesh.get_surface_count():
			var m := mesh.surface_get_material(i)
			if m:
				mats.append(m)
	for m in mats:
		if _seen.has(m) or not (m is ShaderMaterial):
			continue
		_seen[m] = true
		var sm := m as ShaderMaterial
		if sm.shader and sm.shader.resource_path.get_file().begins_with("stained_"):
			_stained.append(sm)      # the chapel's windows: bright by day only
			continue
		var e = sm.get_shader_parameter("emission_energy")
		var c = sm.get_shader_parameter("emission_color")
		if not (e is float) or e <= 0.0 or not (c is Color):
			continue
		var col := c as Color
		# Warm lamplight only (windows, lanterns, candles); magic glows keep
		# their own light day and night.
		var warm := col.r > 0.85 and col.g > 0.55 and col.g < 0.8 and col.b < 0.6
		var lantern_tint := col.is_equal_approx(Color(0.5, 0.7, 1.0)) or col.is_equal_approx(Color(1.0, 0.55, 0.65))
		if not warm and not lantern_tint:
			continue
		var window: bool = sm.shader and sm.shader.resource_path.ends_with("town_surface.gdshader")
		if windows_only and not window:
			_seen.erase(m)   # may still turn up outdoors (a door lantern)
			continue
		_glows.append([sm, e, WINDOW_DAY if window else LANTERN_DAY, WINDOW_NIGHT if window else LANTERN_NIGHT, window])


func _update_lamps() -> void:
	var night := WorldTime.night_amount()
	var lamp := lerpf(LAMP_DAY, LAMP_NIGHT, night)
	for n: Node3D in scene.get_tree().get_nodes_in_group("night_only"):   # fireflies
		n.visible = night > 0.3
	for i in range(_lamps.size() - 1, -1, -1):
		var e: Array = _lamps[i]
		if not is_instance_valid(e[0]):
			_lamps.remove_at(i)
			continue
		(e[0] as Light3D).light_energy = float(e[1]) * lamp
	var t := TownHours.scale_of(WorldTime.hour())
	for i in range(_rooms.size() - 1, -1, -1):
		var e: Array = _rooms[i]
		if not is_instance_valid(e[0]):
			_rooms.remove_at(i)
			continue
		var asleep := t > TownHours.scale_of(e[2][0]) and t < TownHours.scale_of(e[2][1])
		(e[0] as Light3D).light_energy = float(e[1]) * (ASLEEP if asleep else lerpf(1.0, EVENING, night))
	for sm: ShaderMaterial in _stained:
		sm.set_shader_parameter("daylight", 1.0 - night)
	for g in _glows:
		if g[4]:
			(g[0] as ShaderMaterial).set_shader_parameter("glass_time", t)
		(g[0] as ShaderMaterial).set_shader_parameter("emission_energy", float(g[1]) * lerpf(g[2], g[3], night))


## For tests: how many lamps and glowing materials follow the clock.
func lamp_counts() -> Vector2i:
	return Vector2i(_lamps.size(), _glows.size())
