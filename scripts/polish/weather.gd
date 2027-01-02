extends Node3D
## Weather beyond the Wall. Every few minutes something rolls in, and what it
## is depends on the land: rain over the green regions, blizzards in the
## Frostpeaks, sandstorms in the Badlands, ashfall, and falling glass in the
## Shimmerglass Wilds. It changes the light, the fog, the wind in the trees,
## the sound, and how far monsters see (Mob.sight_scale).
## weather_fx.gd draws it. BeyondAtmosphere owns the numbers on screen: this writes atmosphere.weather.

const Foley := preload("res://scripts/polish/foley.gd")
const Fx := preload("res://scripts/polish/weather_fx.gd")
const PlantMotion := preload("res://scripts/plants/plant_motion.gd")
const BY_BIOME := ["rain", "rain", "blizzard", "sandstorm", "rain", "ashfall", "glassfall", "rain", "rain", "glassfall", "ashfall", "rain"]
## fog density added, fog tint, sun and ambient multipliers, cloud cover, wind, monster sight, sound beds,
## the lid of cloud over the whole sky ("gloom") and its colour ("lid", of the clouds' own shade).
## "veil": a storm so thick that after dark it hides the land as it does by day, in air of its own colour, "night_air"
## (linear, times the veil), and "glow" is what that air adds to the light on the ground: snow under a moon, ash over
## embers. The others melt into the night sky behind them.
## "depth": grey rain air, darker than the sky's bright edge and not set alight by a low sun, so that ridges stand one behind
## the other instead of in one flat wash, and the ground near you stays readable (BeyondAtmosphere).
const KINDS := {
	"rain": {"gloom": 1.0, "lid": Vector3(0.54, 0.58, 0.52), "fog": 0.0014, "tint": Color(0.44, 0.56, 0.72), "sun": 0.46, "ambient": 1.18, "depth": 1.0, "cloud": 0.95, "wind": 1.7, "sight": 0.8, "rain": 1.0, "gale": 0.35,
		"say": "Rain comes in. It hides your steps, and theirs."},
	"blizzard": {"gloom": 0.35, "lid": Vector3(1.0, 1.0, 0.95), "fog": 0.026, "tint": Color(1.12, 1.10, 1.04), "sun": 0.45, "ambient": 0.95, "cloud": 1.0, "wind": 2.6, "sight": 0.55, "rain": 0.0, "gale": 1.0,
		"veil": 1.0, "night_air": Vector3(0.042, 0.070, 0.165),
		"say": "A blizzard closes over the peaks. Nothing sees far in this."},
	"sandstorm": {"gloom": 0.0, "lid": Vector3.ONE, "fog": 0.02, "tint": Color(1.25, 0.92, 0.62), "sun": 0.6, "ambient": 0.9, "cloud": 0.6, "wind": 2.6, "sight": 0.55, "rain": 0.0, "gale": 1.0,
		"say": "The wind picks up the desert. Keep the sun on one side."},
	"ashfall": {"gloom": 1.0, "lid": Vector3(0.62, 0.47, 0.34), "fog": 0.009, "tint": Color(0.62, 0.50, 0.46), "sun": 0.42, "ambient": 0.8, "cloud": 0.95, "wind": 1.2, "sight": 0.75, "rain": 0.0, "gale": 0.45,
		"veil": 0.8, "night_air": Vector3(0.062, 0.034, 0.026), "glow": 0.7,
		"say": "Ash begins to fall, soft as snow and still warm."},
	"glassfall": {"gloom": 0.0, "lid": Vector3.ONE, "fog": 0.0016, "tint": Color(1.0, 0.95, 1.08), "sun": 0.85, "ambient": 1.1, "cloud": 0.7, "wind": 1.2, "sight": 0.9, "rain": 0.25, "gale": 0.2,
		"say": "The sky sheds splinters of light. They melt before they land."},
}
const CALM := Vector2(240.0, 520.0)     # seconds between spells
const SPELL := Vector2(110.0, 230.0)    # how long one lasts
const NEW_LAND := 3.0      # s in another land before its weather takes over
const PASSES := 8.0        # s for the one to pass into the other
const SOAKS := 40.0        # s of rain until everything is wet
const DRIES := 120.0       # and until it is dry again (sooner in a land without rain)

var atmosphere: Node3D
var kind := ""            # "" = clear
var amount := 0.0         # 0..1, how far it has come in
var sheltered := false
var wet := Vector2.ZERO   # how wet the ground is, how full its puddles: the shaders' rain_wet
var _mix := {}            # kind -> its share: two while one passes into the other
var _here := 0.0          # s spent in another land than `kind`'s
var _set_wet := Vector2.ZERO
var _goal := 0.0
var _left := 0.0
var _rng := RandomNumberGenerator.new()
var _fx: Fx
var _rain: AudioStreamPlayer
var _gale: AudioStreamPlayer
var _look_t := 0.0
var _cover := 0.0         # 0 outside .. 1 under a roof
var _bolt_t := 20.0
var _flash := 0.0


static func attach(atmo: Node3D) -> Node3D:
	var w: Node3D = load("res://scripts/polish/weather.gd").new()
	w.name = "Weather"
	w.atmosphere = atmo
	atmo.add_child(w)
	return w


func _ready() -> void:
	process_priority = 105      # after BeyondAtmosphere (100): _air_light() between it and DayNight made the flakes flash
	_rng.randomize()
	_fx = Fx.new()
	_fx.gen = atmosphere.get("gen")
	add_child(_fx)
	_left = _rng.randf_range(90.0, 260.0)
	_rain = _bed("rain")
	_gale = _bed("wind")


func _bed(name: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = &"Ambience" if AudioServer.get_bus_index("Ambience") >= 0 else &"Master"
	p.volume_db = -60.0
	p.set_meta("name", name)
	add_child(p)
	return p


func _exit_tree() -> void:
	Mob.sight_scale = 1.0
	RenderingServer.global_shader_parameter_set(&"rain_wet", Vector2.ZERO)
	_set_wet = Vector2.ZERO      # the land may be kept, and come back
	var m: Node = PlantMotion._me
	if is_instance_valid(m):
		m.set("wind", 1.0)


## Start something now ("" = clear up).
func bring(what: String, seconds := 150.0) -> void:
	if what == "":
		_goal = 0.0
		_left = _rng.randf_range(CALM.x, CALM.y)
		return
	kind = what
	_goal = 1.0
	_left = seconds
	Combat.events.notice.emit(KINDS[what].say)


## Is a spell on, or coming in?
func raging() -> bool:
	return _goal > 0.0


var _led := false      # a guest in somebody's world: theirs says when it comes and goes


## `storm`: [is a spell on, seconds left of it or until the next]; []: nobody leads, it goes by itself again.
func follow(storm: Array) -> void:
	_led = not storm.is_empty()
	if not _led:
		return
	if storm[0] != raging():
		bring(_kind_at(atmosphere.call("_viewer_pos")) if storm[0] else "")
	_left = maxf(storm[1], 1.0)


func _process(delta: float) -> void:
	var at: Vector3 = atmosphere.call("_viewer_pos")
	_left -= delta
	if _left <= 0.0 and not _led:
		if _goal > 0.0:
			bring("")
		else:
			bring(_kind_at(at), _rng.randf_range(SPELL.x, SPELL.y))
	amount = move_toward(amount, _goal, delta / 18.0)
	_soak(at, delta)
	if amount <= 0.0 or kind == "":
		if kind != "":
			kind = ""
			_mix.clear()
			atmosphere.set("weather", {})
			_fx.stop()
			_rain.stop()
			_gale.stop()
			_set_world(1.0, 1.0)
		return
	_look_t -= delta
	if _look_t <= 0.0:
		_look_t = 0.6
		_look_around(at)
	_pass_over(delta)
	_cover = move_toward(_cover, 1.0 if sheltered else 0.0, delta * 1.5)
	var k := _blend()
	var a := smoothstep(0.0, 1.0, amount)
	_lightning(delta, at, a)
	atmosphere.set("weather", {"fog": float(k.fog) * a * a, "tint": k.tint, "sun": lerpf(1.0, k.sun, a) + _flash * 2.5, "ambient": lerpf(1.0, k.ambient, a) + _flash,
			"cloud": k.cloud, "depth": float(k.get("depth", 0.0)) * a, "gloom": float(k.gloom) * a, "lid": k.lid * (1.0 + _flash * 2.0), "amount": a,
			"veil": float(k.get("veil", 0.0)) * a, "night_air": k.get("night_air", Vector3.ZERO) * a, "glow": float(k.get("glow", 0.0)) * a})
	_fx.drive(_mix, at, a * (1.0 - _cover * 0.92), _air_light(), delta)
	_sound(_rain, float(k.rain) * a, -9.0)
	_sound(_gale, float(k.gale) * a, -8.0)
	_set_world(lerpf(1.0, k.wind, a), lerpf(1.0, k.sight, a))


## One weather passes into the next, never in a blink.
func _pass_over(delta: float) -> void:
	if _mix.is_empty():
		_mix[kind] = 1.0
	if _mix.get(kind, 0.0) >= 1.0:
		return
	_mix[kind] = minf(float(_mix.get(kind, 0.0)) + delta / PASSES, 1.0)
	var others := 0.0
	for o: String in _mix:
		if o != kind:
			others += float(_mix[o])
	for o: String in _mix.keys():
		if o != kind:
			_mix[o] = float(_mix[o]) * (1.0 - float(_mix[kind])) / maxf(others, 0.0001)
			if _mix[o] <= 0.0:
				_mix.erase(o)


## The numbers of KINDS, by share.
func _blend() -> Dictionary:
	if _mix.size() == 1:
		return KINDS[kind]
	var out := {}
	for o: String in _mix:
		for n: String in KINDS[o]:
			if n != "say":
				out[n] = KINDS[o][n] * float(_mix[o]) + out[n] if out.has(n) else KINDS[o][n] * float(_mix[o])
	return out


## Rain darkens ground and rocks; puddles fill last and go first.
func _soak(at: Vector3, delta: float) -> void:
	var rain: float = float(_mix.get("rain", 0.0)) * amount
	if rain > 0.3:
		wet.x = move_toward(wet.x, 1.0, delta * rain / SOAKS)
		wet.y = move_toward(wet.y, 1.0 if wet.x > 0.5 else 0.0, delta * rain / SOAKS)
	elif wet != Vector2.ZERO:
		var dries := delta / DRIES * (1.0 if _kind_at(at) == "rain" else 6.0)
		wet.y = move_toward(wet.y, 0.0, dries * 1.5)
		wet.x = move_toward(wet.x, 0.0, dries)
	# By night a third as dark: it is dark enough.
	var shown := Vector2(smoothstep(0.0, 1.0, wet.x) * (1.0 - 0.7 * WorldTime.night_amount(WorldTime.hour())), wet.y)
	if shown != _set_wet and (shown.distance_to(_set_wet) > 0.002 or shown == Vector2.ZERO):
		_set_wet = shown
		RenderingServer.global_shader_parameter_set(&"rain_wet", shown)


func _kind_at(at: Vector3) -> String:
	var gen: BeyondWorldGen = atmosphere.get("gen")
	return BY_BIOME[clampi(gen.biome_at(at.x, at.z), 0, BY_BIOME.size() - 1)]


## Walking into another land: the storm there is that land's own.
func _look_around(at: Vector3) -> void:
	var here := _kind_at(at)
	_here = _here + 0.6 if here != kind and _goal > 0.0 else 0.0
	if _here >= NEW_LAND:
		_here = 0.0
		kind = here
	var q := PhysicsRayQueryParameters3D.create(at + Vector3(0, 2.2, 0), at + Vector3(0, 26.0, 0))
	sheltered = Unfallen.covers(at) or not get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _set_world(wind: float, sight: float) -> void:
	Mob.sight_scale = sight
	var m: Node = PlantMotion._me
	if is_instance_valid(m):
		m.set("wind", wind)


func _sound(p: AudioStreamPlayer, level: float, top_db: float) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if level <= 0.01:
		if p.playing:
			p.stop()
		return
	if not p.playing:
		p.stream = Foley.stream(p.get_meta("name"))
		p.play()
	p.volume_db = linear_to_db(level * (1.0 - _cover * 0.55)) + top_db


func _lightning(delta: float, at: Vector3, a: float) -> void:
	_flash = move_toward(_flash, 0.0, delta * 3.5)
	if kind != "rain" or a * float(_mix.get("rain", 0.0)) < 0.9:
		return
	_bolt_t -= delta
	if _bolt_t > 0.0:
		return
	_bolt_t = _rng.randf_range(22.0, 60.0)
	_flash = 0.32   # a glow behind the clouds, never a strobe
	var far := _rng.randf_range(0.6, 3.0)
	await get_tree().create_timer(far, false).timeout
	if is_inside_tree() and DisplayServer.get_name() != "headless":
		var p := AudioStreamPlayer.new()
		p.bus = _rain.bus
		p.stream = Foley.stream("thunder_%d" % _rng.randi_range(0, 1))
		p.volume_db = -5.0 - far * 4.0
		add_child(p)
		p.play()
		p.finished.connect(p.queue_free)


## The colour of the air itself: what the fog is lit with now, warmed by the
## sun. Dust and rain painted with it belong to the hour, night included.
func _air_light() -> Vector3:
	var env: Environment = atmosphere.get("env")
	var sun: DirectionalLight3D = atmosphere.get("sun")
	var out := Vector3.ONE * 0.5
	if env:
		var c := env.fog_light_color.srgb_to_linear() * env.fog_light_energy
		out = Vector3(c.r, c.g, c.b)
	if sun and sun.visible:
		var c := sun.light_color.srgb_to_linear() * sun.light_energy * 0.06
		out += Vector3(c.r, c.g, c.b)
	return out * (1.0 + _flash)
