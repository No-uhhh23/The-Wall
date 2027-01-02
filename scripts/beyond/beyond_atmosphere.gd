class_name BeyondAtmosphere
extends Node3D
## Region mood for the land beyond: each biome has its own fog colour and
## thickness, sky horizon, sun warmth and drifting particles (pollen,
## fireflies, snow, dust, ash and embers, glass motes). The mood blends
## smoothly as the player walks from one region into the next.
##
## Added by beyond.gd once the world is ready: BeyondAtmosphere.attach(scene)
##
## Works on top of the day/night cycle (scripts/time/day_night.gd): DayNight
## sets the hour's sky, fog and sun every frame, then this node (processed
## after it) tints and scales those values by region, relative to the plain
## "beyond day" look in NEUTRAL. So the Mirefen stays murky at noon and at
## midnight, and nights stay dark. It never moves the sun. Without DayNight
## (-- --no-daynight) it scales the scene's own starting values instead.

const B := BeyondWorldGen.Biome
const Mist := preload("res://scripts/beyond/ground_mist.gd")

## Per biome: fog colour, fog density, horizon tint, sun colour, sun energy,
## ambient energy, and particle kinds with their share (0..1).
const MOODS := {
	B.VALE: {"fog": Color(0.50, 0.64, 0.86), "density": 0.00032, "horizon": Color(0.98, 0.82, 0.62),
		"sun": Color(1.0, 0.90, 0.72), "sun_energy": 1.6, "ambient": 0.64, "fx": {"pollen": 0.6}},
	B.DEEPWOOD: {"fog": Color(0.15, 0.30, 0.36), "density": 0.0016, "horizon": Color(0.66, 0.74, 0.56),
		"sun": Color(1.00, 0.92, 0.66), "sun_energy": 1.35, "ambient": 0.64, "fx": {"fireflies": 0.7, "pollen": 0.3}},
	B.FROSTPEAKS: {"fog": Color(0.52, 0.70, 0.96), "density": 0.0006, "horizon": Color(1.00, 0.86, 0.78),
		"sun": Color(0.80, 0.93, 1.16), "sun_energy": 1.7, "ambient": 0.55, "fx": {"snow": 1.0}},
	B.BADLANDS: {"fog": Color(0.66, 0.60, 0.74), "density": 0.0010, "horizon": Color(0.95, 0.84, 0.74),
		"sun": Color(1.00, 0.84, 0.62), "sun_energy": 1.75, "ambient": 0.60, "fx": {"dust": 0.8}},
	B.MIREFEN: {"fog": Color(0.17, 0.39, 0.39), "density": 0.0012, "horizon": Color(0.48, 0.72, 0.68),
		"sun": Color(0.95, 0.93, 0.80), "sun_energy": 1.15, "ambient": 0.6, "fx": {"fireflies": 1.0}},
	B.ASHEN: {"fog": Color(0.20, 0.19, 0.26), "density": 0.0021, "horizon": Color(0.50, 0.42, 0.48),
		"sun": Color(1.0, 0.72, 0.52), "sun_energy": 1.45, "ambient": 0.50, "fx": {"ash": 0.9, "embers": 0.6}},
	B.SHIMMER: {"fog": Color(0.33, 0.45, 0.70), "density": 0.0013, "horizon": Color(0.86, 0.74, 0.74),
		"sun": Color(1.0, 0.92, 0.82), "sun_energy": 1.4, "ambient": 0.24, "fx": {"motes": 1.0}, "moonlit": 0.42},
	B.HIGHLANDS: {"fog": Color(0.44, 0.49, 0.56), "density": 0.0009, "horizon": Color(0.98, 0.72, 0.46),
		"sun": Color(1.0, 0.90, 0.74), "sun_energy": 1.4, "ambient": 0.55, "fx": {"pollen": 0.25}, "moonlit": 0.45},
	# North of the Hushback Mountains.
	B.EVERFALL: {"fog": Color(0.80, 0.74, 0.74), "density": 0.0008, "horizon": Color(0.92, 0.82, 0.74),      # the air is cooler than the leaves, or it is all one orange
		"sun": Color(1.0, 0.86, 0.66), "sun_energy": 1.25, "ambient": 0.92, "fx": {"leaves": 1.0}, "moonlit": 1.35},
	B.SALTMIRROR: {"fog": Color(0.86, 0.84, 0.92), "density": 0.0003, "horizon": Color(0.96, 0.86, 0.90),
		"sun": Color(1.0, 0.95, 0.92), "sun_energy": 1.4, "ambient": 1.1, "fx": {"dust": 0.2}},
	# Day never comes here: "dark" 1 turns the sky to midnight (DayNight.gloom),
	# and the rest is measured against that.
	B.NIGHTFOLD: {"fog": Color(0.98, 1.36, 1.78), "density": 0.0013, "horizon": Color(1.0, 1.28, 1.62),      # pale mist, so hills stand one behind the other
		"sun": Color(1.0, 0.98, 0.94), "sun_energy": 3.2, "ambient": 4.4, "fx": {"spores": 1.0}, "dark": 1.0},
	B.SHORE: {"fog": Color(0.56, 0.62, 0.68), "density": 0.0004, "horizon": Color(0.68, 0.72, 0.76),
		"sun": Color(0.90, 0.92, 0.95), "sun_energy": 0.95, "ambient": 0.92, "fx": {"spray": 0.8}, "moonlit": 2.4},
}

## The mist on the ground of each region (ground_mist.gd), the colour of its sky and how much cloud is in it:
## "mist" how thick, "thin" how fast it thins with height, "banks" 0 an even veil .. 1 banks with clear air
## between, "shade" its colour away from the sun (against the hour's own haze), "warm" what the sun makes
## of it, "own" a light of its own after dark, "zenith" and "cloud" against the plain sky.
const AIR := {
	B.VALE: {"mist": 0.015, "thin": 0.13, "banks": 0.85, "shade": Color(0.60, 0.88, 1.12), "warm": Color(1.0, 0.86, 0.62), "own": Color(0.02, 0.03, 0.05), "zenith": Color(0.34, 0.60, 0.98), "cloud": 0.40},
	B.DEEPWOOD: {"mist": 0.0095, "thin": 0.07, "banks": 0.6, "shade": Color(0.55, 0.92, 0.82), "warm": Color(0.72, 0.92, 0.55), "own": Color(0.01, 0.05, 0.045), "zenith": Color(0.34, 0.62, 0.62), "cloud": 0.30},
	B.FROSTPEAKS: {"mist": 0.0065, "thin": 0.16, "banks": 0.9, "shade": Color(0.46, 0.80, 1.28), "warm": Color(1.0, 0.90, 0.84), "own": Color(0.03, 0.05, 0.08), "zenith": Color(0.26, 0.50, 0.92), "cloud": 0.55, "veils": 0.8},
	B.BADLANDS: {"mist": 0.0016, "thin": 0.09, "banks": 0.7, "shade": Color(1.06, 0.70, 0.52), "warm": Color(1.0, 0.76, 0.52), "own": Color(0.03, 0.02, 0.02), "zenith": Color(0.26, 0.60, 0.82), "cloud": 0.45},
	B.MIREFEN: {"mist": 0.010, "thin": 0.20, "banks": 0.75, "shade": Color(0.22, 0.62, 0.70), "warm": Color(0.74, 0.86, 0.70), "own": Color(0.02, 0.06, 0.05), "zenith": Color(0.05, 0.36, 0.50), "cloud": 0.38},
	B.ASHEN: {"mist": 0.017, "thin": 0.07, "banks": 0.7, "shade": Color(0.44, 0.46, 0.72), "warm": Color(0.92, 0.66, 0.60), "own": Color(0.03, 0.01, 0.02), "zenith": Color(0.34, 0.33, 0.44), "cloud": 0.5},
	B.SHIMMER: {"mist": 0.0042, "thin": 0.16, "banks": 0.95, "shade": Color(0.50, 0.80, 1.14), "warm": Color(0.76, 0.60, 0.48), "own": Color(0.06, 0.04, 0.12), "zenith": Color(0.50, 0.52, 0.92), "cloud": 0.55, "veils": 1.0},
	B.HIGHLANDS: {"mist": 0.011, "thin": 0.10, "banks": 0.9, "shade": Color(0.60, 0.84, 1.04), "warm": Color(0.15, 0.30, 0.66), "own": Color(0.045, 0.055, 0.080), "zenith": Color(0.26, 0.44, 0.78), "cloud": 0.35},
	B.EVERFALL: {"mist": 0.013, "thin": 0.11, "banks": 0.8, "shade": Color(0.98, 0.86, 1.0), "warm": Color(1.0, 0.70, 0.40), "own": Color(0.04, 0.02, 0.03), "zenith": Color(0.95, 0.86, 1.0), "cloud": 1.0},
	B.SALTMIRROR: {"mist": 0.007, "thin": 0.24, "banks": 0.8, "shade": Color(0.98, 0.92, 1.12), "warm": Color(1.0, 0.80, 0.80), "own": Color(0.03, 0.03, 0.05), "zenith": Color(0.90, 0.88, 1.08), "cloud": 0.9},
	B.NIGHTFOLD: {"mist": 0.012, "thin": 0.17, "banks": 0.85, "shade": Color(0.7, 1.2, 1.3), "warm": Color(0.7, 0.9, 1.0), "own": Color(0.01, 0.07, 0.09), "zenith": Color(1.0, 1.0, 1.0), "cloud": 0.8},
	B.SHORE: {"mist": 0.012, "thin": 0.10, "banks": 0.7, "shade": Color(0.80, 0.96, 1.02), "warm": Color(0.96, 0.90, 0.78), "own": Color(0.02, 0.03, 0.04), "zenith": Color(0.80, 0.88, 0.90), "cloud": 1.4},
}

## By day the sun is this much stronger and the light in the shade this much weaker than the hour's
## plain look: the two were so alike that nothing had a lit side and a dark one.
const SUN_PUNCH := 1.25
const SHADE_DEPTH := 1.0

## The plain look the moods are measured against (env_beyond_day.tres and
## the sun rig): a mood equal to this changes nothing.
const NEUTRAL := {"fog": Color(0.66, 0.76, 0.92), "density": 0.00045, "horizon": Color(0.72, 0.84, 0.95),
	"sun": Color(1.0, 0.95, 0.86), "sun_energy": 1.25, "ambient": 1.0}

var _clock: Node            # DayNight, if the scene has one
var scene: Node3D
var gen: BeyondWorldGen
var env: Environment
var sun: DirectionalLight3D
var _fx := {}              # kind -> GPUParticles3D
var _cur := {}             # blended mood
var _target := {}
var _sample_timer := 0.0
## Set by scripts/polish/weather.gd while something is blowing: "fog" density to
## add and its "tint", "sun" and "ambient" multipliers, "cloud" cover, "amount" 0..1,
## "veil" and "night_air": how much of the night it fills with air of its own colour.
var weather: Dictionary = {}
var mist: MeshInstance3D      # scripts/beyond/ground_mist.gd
var _lid := -1.0          # the lid of cloud as last set in the sky


static func attach(beyond: Node3D) -> BeyondAtmosphere:
	var a := BeyondAtmosphere.new()
	a.name = "Atmosphere"
	a.scene = beyond
	a.gen = beyond.gen
	beyond.add_child(a)
	return a


func _ready() -> void:
	process_priority = 100   # after DayNight, which resets the values each frame
	for c in scene.get_children():
		if c is DirectionalLight3D and not c.is_queued_for_deletion():
			sun = c
	_read_env()
	if sun:
		# 300 m, not 450: the ring from 300 to 450 m held ~300 shadow draws and ~1.4M
		# triangles (Dec 22 count) for shadows smaller than a pixel through the haze.
		# Splits end at 21, 60, 150 and 300 m, so near shadows stay as sharp as before.
		sun.directional_shadow_max_distance = 300.0
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
		sun.directional_shadow_split_1 = 0.07
		sun.directional_shadow_split_2 = 0.2
		sun.directional_shadow_split_3 = 0.5
		sun.directional_shadow_blend_splits = true
	for kind in ["pollen", "fireflies", "snow", "dust", "ash", "embers", "motes", "leaves", "spores", "spray"]:
		var p := _make_fx(kind)
		p.amount_ratio = 0.0
		p.emitting = false
		add_child(p)
		_fx[kind] = p
	mist = Mist.over(gen)
	add_child(mist)
	_target = _mood_at(_viewer_pos())
	_cur = _target.duplicate(true)
	_apply()


var _stamp := -1         # DayNight.stamp when we last laid our tint over its sky


func _process(delta: float) -> void:
	var pos := _viewer_pos()
	_sample_timer -= delta
	if _sample_timer <= 0.0:
		_sample_timer = 0.5
		_target = _mood_at(pos)
	var k := 1.0 - exp(-delta * 0.6)   # a few seconds to settle
	for key in _cur:
		if key == "fx":
			continue
		_cur[key] = lerp(_cur[key], _target[key], k)
	for kind in _fx:
		var want: float = _target.fx.get(kind, 0.0)
		_cur.fx[kind] = lerpf(_cur.fx.get(kind, 0.0), want, k)
	if _clock == null or not is_instance_valid(_clock) or _clock.get("stamp") != _stamp or not weather.is_empty():
		_apply()
	# Particles ride along with the player.
	for kind in _fx:
		var p: GPUParticles3D = _fx[kind]
		p.global_position = pos + Vector3(0, 10.0 if kind in ["snow", "ash", "leaves"] else 2.0, 0)


func _viewer_pos() -> Vector3:
	var p = scene.get("player")
	if p is Node3D and is_instance_valid(p):
		return p.global_position
	return Vector3.ZERO


## The land each kind of gate leads to.
const GATE_LAND := {"verdant": B.VALE, "deepwood": B.DEEPWOOD, "frost": B.FROSTPEAKS, "mire": B.MIREFEN, "sunscar": B.BADLANDS, "ashen": B.ASHEN, "shimmer": B.SHIMMER, "stonehorn": B.HIGHLANDS,
	"everfall": B.EVERFALL, "saltmirror": B.SALTMIRROR, "nightfold": B.NIGHTFOLD, "shore": B.SHORE}


## Mood at a position: biome moods weighted over a small neighbourhood, so
## borders blend instead of snapping.
func _mood_at(pos: Vector3) -> Dictionary:
	var counts := {}
	var n := 0
	for dx in [-60.0, 0.0, 60.0]:
		for dz in [-60.0, 0.0, 60.0]:
			var b := gen.biome_at(pos.x + dx, pos.z + dz)
			counts[b] = counts.get(b, 0) + 1
			n += 1
	# Before a gate the air is wholly the land's the gate is named for, though its ground may still be the next one's.
	for s: StringName in gen.arrivals:
		var near := 1.0 - smoothstep(110.0, 230.0, pos.distance_to(gen.arrivals[s][0]))
		if near > 0.0:
			for b in counts:
				counts[b] *= 1.0 - near
			var own: int = GATE_LAND[ShaftGate.region_for_spawn(s)]
			counts[own] = counts.get(own, 0.0) + n * near
			break
	var out := {"fog": Color(0, 0, 0), "density": 0.0, "horizon": Color(0, 0, 0), "sun": Color(0, 0, 0),
		"sun_energy": 0.0, "ambient": 0.0, "dark": 0.0, "moonlit": 0.0, "fx": {},
		"mist": 0.0, "thin": 0.0, "banks": 0.0, "cloud": 0.0, "shade": Color(0, 0, 0), "warm": Color(0, 0, 0), "own": Color(0, 0, 0), "zenith": Color(0, 0, 0), "veils": 0.0,
		"dusk": 0.0, "dusk_top": Color(0, 0, 0), "dusk_low": Color(0, 0, 0), "dusk_haze": Color(0, 0, 0)}
	for b in counts:
		var w := float(counts[b]) / n
		var m: Dictionary = MOODS[b]
		out.fog += m.fog * w
		out.density += m.density * w
		out.horizon += m.horizon * w
		out.sun += m.sun * w
		out.sun_energy += m.sun_energy * w
		out.ambient += m.ambient * w
		out.dark += float(m.get("dark", 0.0)) * w
		out.moonlit += float(m.get("moonlit", 1.0)) * w
		var a: Dictionary = AIR[b]
		for key: String in a:
			out[key] += a[key] * w
		if DUSK.has(b):
			out.dusk += w
			out.dusk_top += DUSK[b][0] * w
			out.dusk_low += DUSK[b][1] * w
			out.dusk_haze += DUSK[b][2] * w
		for kind in m.fx:
			out.fx[kind] = out.fx.get(kind, 0.0) + m.fx[kind] * w
	# High ground: thinner air, a little snow on any summit.
	var lift := smoothstep(160.0, 320.0, pos.y)
	out.density *= 1.0 - lift * 0.5
	out.fx["snow"] = maxf(out.fx.get("snow", 0.0), lift * 0.6)
	# At the rim of the world the wind keeps the air clear, whatever the region behind it.
	var brink := smoothstep(420.0, 60.0, gen.rim.inside_by(pos.x, pos.z))
	out.density *= 1.0 - brink * 0.65
	# Up there round the squares nothing softens the sun: bright faces, dark cool shade.
	var past := Vector2(maxf(absf(pos.x) - BeyondWorldGen.HALF, 0.0), maxf(maxf(-BeyondWorldGen.NORTH - pos.z, pos.z - BeyondWorldGen.HALF), 0.0)).length()
	var bare := smoothstep(0.0, 260.0, past) * (1.0 - float(out.get("dark", 0.0)))
	out.density *= 1.0 - bare * 0.6
	out.sun_energy *= 1.0 + bare * 0.35
	# and nothing dyes it: in the evening rock, grass and water keep their own colours
	# (by day the sun is white anyway: the same help would paint the whole morning blue)
	var hour := WorldTime.hour()
	var low := maxf(smoothstep(15.5, 17.3, hour), smoothstep(8.6, 6.8, hour))
	out.sun = (out.sun as Color).lerp((NEUTRAL.sun as Color) * Color(0.99, 1.0, 1.02).lerp(Color(0.79, 1.04, 1.44), low), bare * 0.9)
	for key: String in ["dusk_top", "dusk_low", "dusk_haze"]:
		out[key] = (out[key] as Color) * (1.0 / maxf(out.dusk, 0.001))
	out.dusk *= low * (1.0 - bare)
	for key: String in ["fog", "horizon"]:
		out[key] = (out[key] as Color).lerp(NEUTRAL[key], bare * 0.75)
	out.ambient *= 1.0 - bare * 0.38
	out.mist *= (1.0 - lift * 0.5) * (1.0 - bare)
	# Down in a river or lake: a touch more mist.
	if pos.y < 6.0:
		out.density *= 1.25
	return out


func _read_env() -> void:
	var we := scene.get_node_or_null("WorldEnvironment") as WorldEnvironment
	env = we.environment if we else null


func _sky_mat() -> ShaderMaterial:
	if env and env.sky and env.sky.sky_material is ShaderMaterial:
		return env.sky.sky_material
	return null


## Component-wise ratio of the mood to the neutral look, kept sane.
## With the sun low every land has an evening of its own: [overhead, at the horizon, the haze before it].
const DUSK := {
	B.VALE: [Color(0.055, 0.115, 0.25), Color(0.74, 0.58, 0.44), Color(0.70, 0.60, 0.50)],
	B.DEEPWOOD: [Color(0.030, 0.130, 0.155), Color(0.50, 0.62, 0.44), Color(0.44, 0.60, 0.50)],
	B.FROSTPEAKS: [Color(0.030, 0.085, 0.22), Color(0.36, 0.62, 0.86), Color(0.42, 0.60, 0.82)],
	B.BADLANDS: [Color(0.055, 0.105, 0.20), Color(0.98, 0.58, 0.26), Color(0.90, 0.56, 0.32)],
	B.MIREFEN: [Color(0.03, 0.13, 0.15), Color(0.52, 0.66, 0.48), Color(0.50, 0.64, 0.50)],
	B.ASHEN: [Color(0.040, 0.060, 0.105), Color(0.50, 0.11, 0.05), Color(0.46, 0.13, 0.07)],
	B.HIGHLANDS: [Color(0.040, 0.065, 0.135), Color(0.26, 0.37, 0.54), Color(0.28, 0.37, 0.52)],
}
const DUSK_IS := 0.85


## What to multiply a colour of the sky by, so that it comes `much` of the way to `to`.
static func _toward(base: Color, factor: Color, to: Color, much: float) -> Color:
	return Color(lerpf(factor.r, to.r / maxf(base.r, 0.02), much), lerpf(factor.g, to.g / maxf(base.g, 0.02), much), lerpf(factor.b, to.b / maxf(base.b, 0.02), much))


static func _tint(c: Color, neutral: Color) -> Color:
	return Color(clampf(c.r / neutral.r, 0.3, 2.0), clampf(c.g / neutral.g, 0.3, 2.0), clampf(c.b / neutral.b, 0.3, 2.0))


static func _mul(a: Color, b: Color) -> Color:
	return Color(a.r * b.r, a.g * b.g, a.b * b.b, a.a)


## Behind a hill the moon does not reach, and the ground there was plain black.
## Skylight makes up for it after dark, most where a region is dim by day too.
## The Nightfold ("dark") has its own.
func _moonlit() -> float:
	if _clock == null:
		return 1.0
	var lift := lerpf(1.7, 2.3, clampf((1.0 - _cur.ambient) * 5.0, 0.0, 1.0))
	return lerpf(1.0, lift, WorldTime.night_amount(WorldTime.hour()) * (1.0 - clampf(_cur.dark, 0.0, 1.0)))


## With the sun low nearly everything near you lies in shade, and under rain the ground there was almost black
## before a pale distance: then the eye opens up. 1 by day and by night.
const LOW_SUN_LIFT := 1.5
func _evening() -> float:
	if _clock == null:
		return 1.0
	var hour := WorldTime.hour()
	var low := maxf(smoothstep(16.6, 18.4, hour), smoothstep(7.8, 6.4, hour)) * (1.0 - WorldTime.night_amount(hour)) * (1.0 - clampf(_cur.dark, 0.0, 1.0))
	return 1.0 + low * LOW_SUN_LIFT * (1.0 + 1.3 * float(weather.get("depth", 0.0)))


func _apply() -> void:
	if _clock == null:
		_clock = scene.get_node_or_null("DayNight")
	if _clock:
		_clock.set("gloom", _cur.dark)
		_clock.set("moon_energy", 0.46)      # (the town's is stronger: the Wall hides half its sky)
		_stamp = int(_clock.get("stamp"))
	# Black sand and red leaves throw little moonlight back: more of it there, at night only.
	var moonlit := lerpf(1.0, _cur.moonlit, WorldTime.night_amount(WorldTime.hour()))
	var punch := 1.0 - (maxf(WorldTime.night_amount(WorldTime.hour()), _cur.dark) if _clock else 0.0)
	_read_env()   # DayNight may have swapped in its own copy
	var fog_tint := _tint(_cur.fog, NEUTRAL.fog)
	if not weather.is_empty():
		fog_tint = fog_tint.lerp(weather.tint, float(weather.amount) * 0.7)
	if env:
		# After dark the far land melts into the sky behind it, and the moon does not light up the fog.
		var night := maxf(WorldTime.night_amount(WorldTime.hour()), _cur.dark) if _clock else 0.0
		var veil := float(weather.get("veil", 0.0)) * night
		var grey := float(weather.get("depth", 0.0)) * (1.0 - night)
		var fog_color: Color = _base("fog", env.fog_light_color)
		var fog_light := fog_tint
		var thick: float = (_cur.density + float(weather.get("fog", 0.0))) / NEUTRAL.density
		var density: float = _base("density", env.fog_density)
		if veil > 0.0:      # a snowstorm is as thick by night as by day, and lit by its own snow
			var air: Vector3 = weather.night_air / maxf(float(weather.veil), 0.001) / maxf(env.fog_light_energy, 0.01)
			var own := Color(air.x, air.y, air.z).linear_to_srgb()
			fog_light = fog_light.lerp(Color(own.r / maxf(fog_color.r, 0.01), own.g / maxf(fog_color.g, 0.01), own.b / maxf(fog_color.b, 0.01)), veil)
			thick = lerpf(thick, maxf(thick, (_cur.density + float(weather.fog)) / maxf(density, 0.00001)), veil)
		env.fog_light_color = _put("fog", fog_color, fog_light)
		env.fog_density = _put("density", density, thick)
		if not weather.is_empty() or _wrote.has("sky_fog"):   # a thick storm hides the sky too
			var sf: float = maxf(float(_base("sky_fog", env.fog_sky_affect)), 0.01)
			env.fog_sky_affect = _put("sky_fog", sf, lerpf(sf, 1.0, clampf(float(weather.get("fog", 0.0)) * 220.0, 0.0, 1.0)) / sf)
		env.fog_aerial_perspective = lerpf(lerpf(lerpf(0.65, 0.95, night), 0.42, grey), 0.1, veil)
		env.fog_sun_scatter = 0.20 * (1.0 - smoothstep(0.0, 0.45, night)) * (1.0 - 0.8 * grey) * clampf((_cur.warm as Color).r * 1.4, 0.0, 1.0)      # under a closed lid the sun does not set the air on fire
		env.ambient_light_energy = _put("ambient", _base("ambient", env.ambient_light_energy), _cur.ambient / NEUTRAL.ambient * lerpf(1.0, SHADE_DEPTH, punch) * maxf(moonlit, _moonlit()) * float(weather.get("ambient", 1.0)) * (1.0 + float(weather.get("glow", 0.0)) * night) * _evening())
		# Shade by day is cool, not navy: less of the blue sky in it, more of the land's own light.
		var by_day := 1.0 - night
		env.ambient_light_sky_contribution = _put("ambient_sky", _base("ambient_sky", env.ambient_light_sky_contribution), lerpf(1.0, 0.55, by_day))
		env.ambient_light_color = _put("ambient_tint", _base("ambient_tint", env.ambient_light_color), Color.WHITE.lerp(Color(1.14, 1.05, 0.95), by_day))
		var sky := _sky_mat()
		var low_sun := DUSK_IS * float(_cur.dusk) * by_day
		if sky:
			var hz = sky.get_shader_parameter("horizon_color")
			if hz is Color:
				var was: Color = _base("horizon", hz)
				sky.set_shader_parameter("horizon_color", _put("horizon", was, _toward(was, _tint(_cur.horizon, NEUTRAL.horizon), _cur.dusk_low, low_sun)))
			var hz2 = sky.get_shader_parameter("haze_color")
			if hz2 is Color:
				var was: Color = _base("haze", hz2)
				sky.set_shader_parameter("haze_color", _put("haze", was, _toward(was, fog_tint, _cur.dusk_haze, low_sun)))
			var top: Variant = sky.get_shader_parameter("zenith_color")
			if top is Color:
				var was: Color = _base("zenith", top)
				sky.set_shader_parameter("zenith_color", _put("zenith", was, _toward(was, (_cur.zenith as Color) * Color.WHITE.lerp(Color(1.5, 1.9, 2.3), night * (1.0 - float(_cur.dark))), _cur.dusk_top, low_sun)))
			var lid := float(weather.get("gloom", 0.0))
			if lid > 0.0 or lid != _lid:
				_lid = lid
				sky.set_shader_parameter("overcast", lid)
				sky.set_shader_parameter("overcast_tint", (weather.get("lid", Vector3.ONE) as Vector3) * lerpf(1.0, 4.0, night))      # by night never a black hole
			sky.set_shader_parameter("veils", _cur.veils)
			var cc: Variant = sky.get_shader_parameter("cloud_coverage")
			if cc is float:
				var clear: float = maxf(float(_base("cloud", cc)), 0.05)
				var usual := minf(clear * float(_cur.cloud), 0.8)
				sky.set_shader_parameter("cloud_coverage", _put("cloud", clear,
						lerpf(usual, float(weather.get("cloud", usual)), float(weather.get("amount", 0.0))) / clear))
	if sun:
		sun.light_color = _put("sun", _base("sun", sun.light_color), _tint(_cur.sun, NEUTRAL.sun))
		sun.light_energy = _put("sun_energy", _base("sun_energy", sun.light_energy), _cur.sun_energy / NEUTRAL.sun_energy * lerpf(1.0, SUN_PUNCH, punch) * moonlit * float(weather.get("sun", 1.0)))
	_lay_mist()
	for kind in _fx:
		var p: GPUParticles3D = _fx[kind]
		var r: float = clampf(_cur.fx.get(kind, 0.0), 0.0, 1.0)
		p.amount_ratio = r
		p.emitting = r > 0.02


## The mist takes the haze's colour of the hour and the sun's or moon's as they are now.
func _lay_mist() -> void:
	if mist == null or env == null or sun == null:
		return
	var hour := WorldTime.hour()
	var night := maxf(WorldTime.night_amount(hour), _cur.dark) if _clock else 0.0
	var haze := env.fog_light_color.srgb_to_linear() * env.fog_light_energy
	var shade := Vector3(haze.r * _cur.shade.r, haze.g * _cur.shade.g, haze.b * _cur.shade.b) * lerpf(0.62, 0.9, night)
	shade += Vector3(_cur.own.r, _cur.own.g, _cur.own.b) * night
	var light := sun.light_color.srgb_to_linear() * sun.light_energy
	var warm: Color = (_cur.warm as Color).srgb_to_linear()
	# Thickest at dawn, thin at noon, back in the evening and through the night.
	var low := maxf(smoothstep(9.5, 6.0, hour), smoothstep(15.0, 18.5, hour))
	var thick: float = _cur.mist * lerpf(0.75, 1.35, maxf(low, night)) * (1.0 - 0.6 * clampf(float(weather.get("amount", 0.0)), 0.0, 1.0))
	mist.paint(thick, _cur.thin, _cur.banks, shade, Vector3(light.r * warm.r, light.g * warm.g, light.b * warm.b) * 0.55, sun.global_basis.z)


## The untinted value of `key`: what is set now, unless that is still the
## value this node wrote last frame (nothing reset it), then the base it
## was made from. So tints never pile up, with or without DayNight.
var _wrote := {}
var _from := {}

func _base(key: String, current: Variant) -> Variant:
	if _wrote.has(key):
		var w: Variant = _wrote[key]
		# Approximate: the engine stores 32-bit floats, so a read-back differs slightly.
		var same: bool = (w as Color).is_equal_approx(current) if w is Color else is_equal_approx(float(w), float(current))
		if same:
			return _from[key]
	return current


func _put(key: String, base: Variant, factor: Variant) -> Variant:
	var out: Variant
	if base is Color:
		out = _mul(base, factor)
	else:
		out = float(base) * float(factor)
	_from[key] = base
	_wrote[key] = out
	return out


# --- Particles ---------------------------------------------------------------

func _make_fx(kind: String) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.name = "FX_" + kind
	p.local_coords = false
	p.visibility_aabb = AABB(Vector3(-80, -40, -80), Vector3(160, 80, 160))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.gravity = Vector3.ZERO
	pm.turbulence_enabled = true
	pm.turbulence_noise_scale = 4.0
	pm.turbulence_noise_speed = Vector3(0.2, 0.1, 0.2)
	var quad := QuadMesh.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA      # right before the eye a spark was a great blurred disc
	mat.distance_fade_min_distance = 1.5
	mat.distance_fade_max_distance = 4.5
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = _dot_texture()
	quad.material = mat
	var fade := Gradient.new()
	fade.set_offset(0, 0.0)
	fade.set_color(0, Color(1, 1, 1, 0))
	fade.add_point(0.2, Color(1, 1, 1, 1))
	fade.add_point(0.8, Color(1, 1, 1, 1))
	fade.set_offset(fade.get_point_count() - 1, 1.0)
	fade.set_color(fade.get_point_count() - 1, Color(1, 1, 1, 0))
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	pm.color_ramp = ramp
	match kind:
		"pollen":   # soft golden specks drifting in the sun
			p.amount = 220; p.lifetime = 9.0
			pm.emission_box_extents = Vector3(28, 5, 28)
			pm.color = Color(1.0, 0.95, 0.7, 0.7)
			pm.initial_velocity_min = 0.1; pm.initial_velocity_max = 0.4
			pm.direction = Vector3(1, 0.3, 0.2); pm.spread = 180.0
			pm.turbulence_influence_min = 0.05; pm.turbulence_influence_max = 0.12
			quad.size = Vector2(0.06, 0.06)
		"fireflies":   # glowing green-gold sparks under the trees
			p.amount = 160; p.lifetime = 7.0
			pm.emission_box_extents = Vector3(26, 2.5, 26)
			pm.color = Color(0.85, 1.0, 0.45, 1.0)
			pm.initial_velocity_min = 0.2; pm.initial_velocity_max = 0.6
			pm.spread = 180.0
			pm.turbulence_influence_min = 0.1; pm.turbulence_influence_max = 0.25
			quad.size = Vector2(0.12, 0.12)
			mat.emission_enabled = true
			mat.emission = Color(0.7, 1.0, 0.35)
			mat.emission_energy_multiplier = 4.0
		"snow":
			p.amount = 900; p.lifetime = 8.0
			pm.emission_box_extents = Vector3(35, 4, 35)
			pm.color = Color(1, 1, 1, 0.9)
			pm.direction = Vector3(0.25, -1, 0.1); pm.spread = 12.0
			pm.initial_velocity_min = 1.6; pm.initial_velocity_max = 2.6
			pm.turbulence_influence_min = 0.05; pm.turbulence_influence_max = 0.15
			quad.size = Vector2(0.09, 0.09)
		"dust":   # wind-blown grit low over the badlands
			p.amount = 260; p.lifetime = 6.0
			pm.emission_box_extents = Vector3(30, 2, 30)
			pm.color = Color(0.95, 0.78, 0.58, 0.45)
			pm.direction = Vector3(1, 0.05, 0.3); pm.spread = 15.0
			pm.initial_velocity_min = 2.5; pm.initial_velocity_max = 5.0
			pm.turbulence_influence_min = 0.1; pm.turbulence_influence_max = 0.2
			pm.scale_min = 1.0; pm.scale_max = 3.0
			quad.size = Vector2(0.08, 0.08)
		"ash":   # grey flakes settling slowly
			p.amount = 500; p.lifetime = 10.0
			pm.emission_box_extents = Vector3(32, 4, 32)
			pm.color = Color(0.35, 0.33, 0.33, 0.85)
			pm.direction = Vector3(0.2, -1, 0.0); pm.spread = 25.0
			pm.initial_velocity_min = 0.5; pm.initial_velocity_max = 1.1
			pm.turbulence_influence_min = 0.1; pm.turbulence_influence_max = 0.2
			quad.size = Vector2(0.1, 0.1)
		"embers":   # orange sparks rising from the ground
			p.amount = 120; p.lifetime = 5.0
			pm.emission_box_extents = Vector3(24, 1, 24)
			pm.color = Color(1.0, 0.55, 0.2, 1.0)
			pm.direction = Vector3(0, 1, 0); pm.spread = 25.0
			pm.initial_velocity_min = 0.8; pm.initial_velocity_max = 2.0
			pm.turbulence_influence_min = 0.15; pm.turbulence_influence_max = 0.3
			quad.size = Vector2(0.08, 0.08)
			mat.emission_enabled = true
			mat.emission = Color(1.0, 0.45, 0.12)
			mat.emission_energy_multiplier = 5.0
		"leaves":   # the Everfall's leaves, which never stop coming down
			p.amount = 420; p.lifetime = 9.0
			pm.emission_box_extents = Vector3(32, 5, 32)
			var turned := Gradient.new()
			turned.set_color(0, Color(0.92, 0.66, 0.16))
			turned.set_color(1, Color(0.56, 0.10, 0.06))
			turned.add_point(0.5, Color(0.86, 0.36, 0.08))
			var pick := GradientTexture1D.new()
			pick.gradient = turned
			pm.color_initial_ramp = pick
			pm.direction = Vector3(0.5, -1, 0.2); pm.spread = 30.0
			pm.initial_velocity_min = 0.9; pm.initial_velocity_max = 1.9
			pm.turbulence_influence_min = 0.1; pm.turbulence_influence_max = 0.3
			pm.angle_min = -180.0; pm.angle_max = 180.0
			pm.angular_velocity_min = -160.0; pm.angular_velocity_max = 160.0
			pm.scale_min = 0.7; pm.scale_max = 1.5
			quad.size = Vector2(0.17, 0.1)
			mat.albedo_texture = _leaf_texture()
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
		"spores":   # cold sparks rising off the Nightfold's floor
			p.amount = 300; p.lifetime = 11.0
			pm.emission_box_extents = Vector3(30, 4, 30)
			pm.color = Color(0.45, 0.85, 1.0, 0.9)
			pm.direction = Vector3(0, 1, 0); pm.spread = 40.0
			pm.initial_velocity_min = 0.15; pm.initial_velocity_max = 0.5
			pm.turbulence_influence_min = 0.05; pm.turbulence_influence_max = 0.2
			pm.scale_min = 0.5; pm.scale_max = 1.6
			quad.size = Vector2(0.09, 0.09)
		"spray":   # salt mist blown in off the breakers
			p.amount = 90; p.lifetime = 7.0
			pm.emission_box_extents = Vector3(34, 2, 34)
			pm.color = Color(0.86, 0.9, 0.93, 0.05)
			pm.direction = Vector3(0.3, 0.05, 1); pm.spread = 20.0
			pm.initial_velocity_min = 1.5; pm.initial_velocity_max = 3.5
			pm.turbulence_influence_min = 0.05; pm.turbulence_influence_max = 0.15
			pm.scale_min = 0.7; pm.scale_max = 1.6
			quad.size = Vector2(5.0, 2.4)
		"motes":   # slow, glinting crystal motes in the Shimmerglass Wilds
			p.amount = 200; p.lifetime = 8.0
			pm.emission_box_extents = Vector3(26, 5, 26)
			pm.color = Color(0.75, 0.85, 1.0, 0.9)
			pm.direction = Vector3(0, 1, 0); pm.spread = 60.0
			pm.initial_velocity_min = 0.1; pm.initial_velocity_max = 0.35
			pm.turbulence_influence_min = 0.05; pm.turbulence_influence_max = 0.15
			quad.size = Vector2(0.1, 0.1)
			mat.emission_enabled = true
			mat.emission = Color(0.6, 0.7, 1.0)
			mat.emission_energy_multiplier = 3.0
	p.process_material = pm
	p.draw_pass_1 = quad
	return p


static var _leaf: Texture2D

## A pointed oval, made once.
static func _leaf_texture() -> Texture2D:
	if _leaf == null:
		var img := Image.create(32, 16, false, Image.FORMAT_RGBA8)
		for y in 16:
			for x in 32:
				var u := (x + 0.5) / 16.0 - 1.0
				var v := absf((y + 0.5) / 8.0 - 1.0)
				var edge := 0.85 * (1.0 - u * u) * (1.0 - 0.25 * u)
				var vein := 0.75 if v < 0.12 else 1.0
				img.set_pixel(x, y, Color(vein, vein, vein, clampf((edge - v) * 6.0, 0.0, 1.0)))
		_leaf = ImageTexture.create_from_image(img)
	return _leaf


static var _dot: Texture2D

## A small soft round dot, made once.
static func _dot_texture() -> Texture2D:
	if _dot:
		return _dot
	var s := 32
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	for y in s:
		for x in s:
			var d := Vector2(x + 0.5 - s * 0.5, y + 0.5 - s * 0.5).length() / (s * 0.5)
			var a := clampf(1.0 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a * a))
	_dot = ImageTexture.create_from_image(img)
	return _dot
