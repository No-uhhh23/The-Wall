extends Node3D
## Weather beyond the Wall. Every few minutes something rolls in, and what it
## is depends on the land: rain over the green regions, blizzards in the
## Frostpeaks, sandstorms in the Badlands, ashfall, and falling glass in the
## Shimmerglass Wilds. It changes the light, the fog, the wind in the trees,
## the sound, and how far monsters see (Mob.sight_scale).
## BeyondAtmosphere owns the numbers on screen: this writes atmosphere.weather.

const Foley := preload("res://scripts/polish/foley.gd")
const PlantMotion := preload("res://scripts/plants/plant_motion.gd")
const BY_BIOME := ["rain", "rain", "blizzard", "sandstorm", "rain", "ashfall", "glassfall", "rain"]
## fog density added, fog tint, sun and ambient multipliers, cloud cover, wind, monster sight, sound beds
const KINDS := {
	"rain": {"fog": 0.0032, "tint": Color(0.80, 0.84, 0.86), "sun": 0.38, "ambient": 0.82, "cloud": 0.95, "wind": 1.7, "sight": 0.8, "rain": 1.0, "gale": 0.35,
		"say": "Rain comes in. It hides your steps, and theirs."},
	"blizzard": {"fog": 0.026, "tint": Color(1.12, 1.10, 1.04), "sun": 0.45, "ambient": 0.95, "cloud": 1.0, "wind": 2.6, "sight": 0.55, "rain": 0.0, "gale": 1.0,
		"say": "A blizzard closes over the peaks. Nothing sees far in this."},
	"sandstorm": {"fog": 0.02, "tint": Color(1.25, 0.92, 0.62), "sun": 0.6, "ambient": 0.9, "cloud": 0.6, "wind": 2.6, "sight": 0.55, "rain": 0.0, "gale": 1.0,
		"say": "The wind picks up the desert. Keep the sun on one side."},
	"ashfall": {"fog": 0.009, "tint": Color(0.62, 0.50, 0.46), "sun": 0.42, "ambient": 0.8, "cloud": 0.95, "wind": 1.2, "sight": 0.75, "rain": 0.0, "gale": 0.45,
		"say": "Ash begins to fall, soft as snow and still warm."},
	"glassfall": {"fog": 0.0016, "tint": Color(1.0, 0.95, 1.08), "sun": 0.85, "ambient": 1.1, "cloud": 0.7, "wind": 1.2, "sight": 0.9, "rain": 0.25, "gale": 0.2,
		"say": "The sky sheds splinters of light. They melt before they land."},
}
const CALM := Vector2(240.0, 520.0)     # seconds between spells
const SPELL := Vector2(110.0, 230.0)    # how long one lasts

var atmosphere: Node3D
var kind := ""            # "" = clear
var amount := 0.0         # 0..1, how far it has come in
var sheltered := false
var _goal := 0.0
var _left := 0.0
var _rng := RandomNumberGenerator.new()
var _fx: Dictionary = {}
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
	_rng.randomize()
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


func _process(delta: float) -> void:
	var at: Vector3 = atmosphere.call("_viewer_pos")
	_left -= delta
	if _left <= 0.0:
		if _goal > 0.0:
			bring("")
		else:
			bring(_kind_at(at), _rng.randf_range(SPELL.x, SPELL.y))
	amount = move_toward(amount, _goal, delta / 18.0)
	if amount <= 0.0 or kind == "":
		if kind != "":
			kind = ""
			atmosphere.set("weather", {})
			for f: GPUParticles3D in _fx.values():
				f.emitting = false
			_rain.stop()
			_gale.stop()
			_set_world(1.0, 1.0)
		return
	_look_t -= delta
	if _look_t <= 0.0:
		_look_t = 0.6
		_look_around(at)
	_cover = move_toward(_cover, 1.0 if sheltered else 0.0, delta * 1.5)
	var k: Dictionary = KINDS[kind]
	var a := smoothstep(0.0, 1.0, amount)
	_lightning(delta, at, a)
	atmosphere.set("weather", {"fog": float(k.fog) * a * a, "tint": k.tint, "sun": lerpf(1.0, k.sun, a) + _flash * 2.5, "ambient": lerpf(1.0, k.ambient, a) + _flash,
			"cloud": k.cloud, "amount": a})
	var f := _particles(kind)
	f.amount_ratio = clampf(a * (1.0 - _cover * 0.92), 0.02, 1.0)
	f.emitting = a > 0.05
	f.global_position = at + f.get_meta("from")
	_sound(_rain, float(k.rain) * a, -9.0)
	_sound(_gale, float(k.gale) * a, -8.0)
	_set_world(lerpf(1.0, k.wind, a), lerpf(1.0, k.sight, a))


func _kind_at(at: Vector3) -> String:
	var gen: BeyondWorldGen = atmosphere.get("gen")
	return BY_BIOME[clampi(gen.biome_at(at.x, at.z), 0, 7)]


## Walking into another land: the storm there is that land's own.
func _look_around(at: Vector3) -> void:
	var here := _kind_at(at)
	if here != kind and _goal > 0.0:
		(_particles(kind) as GPUParticles3D).emitting = false
		kind = here
	var q := PhysicsRayQueryParameters3D.create(at + Vector3(0, 2.2, 0), at + Vector3(0, 26.0, 0))
	sheltered = not get_world_3d().direct_space_state.intersect_ray(q).is_empty()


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
	if kind != "rain" or a < 0.9:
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


func _particles(k: String) -> GPUParticles3D:
	if _fx.has(k):
		return _fx[k]
	var p := GPUParticles3D.new()
	p.local_coords = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-50, -40, -50), Vector3(100, 80, 100))
	p.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.gravity = Vector3.ZERO
	var quad := QuadMesh.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = BeyondAtmosphere._dot_texture()
	mat.disable_receive_shadows = true
	quad.material = mat
	match k:
		"rain":
			p.amount = 3200
			p.lifetime = 0.75
			pm.emission_box_extents = Vector3(14, 4, 14)
			pm.direction = Vector3(0.14, -1, 0.06)
			pm.spread = 1.5
			pm.initial_velocity_min = 19.0
			pm.initial_velocity_max = 25.0
			pm.color = Color(0.78, 0.86, 0.97, 0.6)
			quad.size = Vector2(0.035, 1.0)
		"blizzard":
			p.amount = 4500
			p.lifetime = 1.8
			pm.emission_box_extents = Vector3(18, 8, 18)
			pm.direction = Vector3(1, -0.42, 0.35)
			pm.spread = 9.0
			pm.initial_velocity_min = 9.0
			pm.initial_velocity_max = 15.0
			pm.color = Color(1, 1, 1, 0.85)
			quad.size = Vector2(0.11, 0.24)
		"sandstorm":
			p.amount = 3000
			p.lifetime = 1.6
			pm.emission_box_extents = Vector3(18, 6, 18)
			pm.direction = Vector3(1, 0.02, 0.3)
			pm.spread = 6.0
			pm.initial_velocity_min = 11.0
			pm.initial_velocity_max = 19.0
			pm.color = Color(0.93, 0.75, 0.52, 0.5)
			pm.scale_max = 2.4
			quad.size = Vector2(0.06, 0.8)
		"ashfall":
			p.amount = 2600
			p.lifetime = 7.0
			pm.emission_box_extents = Vector3(20, 5, 20)
			pm.direction = Vector3(0.35, -1, 0.1)
			pm.spread = 18.0
			pm.initial_velocity_min = 1.0
			pm.initial_velocity_max = 2.2
			pm.color = Color(0.72, 0.68, 0.66, 0.95)
			quad.size = Vector2(0.13, 0.17)
		_:
			p.amount = 900
			p.lifetime = 3.2
			pm.emission_box_extents = Vector3(18, 5, 18)
			pm.direction = Vector3(0.1, -1, 0.0)
			pm.spread = 6.0
			pm.initial_velocity_min = 3.0
			pm.initial_velocity_max = 5.5
			pm.color = Color(0.8, 0.85, 1.0, 0.95)
			pm.hue_variation_min = -0.25
			pm.hue_variation_max = 0.25
			quad.size = Vector2(0.05, 0.42)
			mat.emission_enabled = true
			mat.emission = Color(0.7, 0.75, 1.0)
			mat.emission_energy_multiplier = 1.5
	p.process_material = pm
	p.draw_pass_1 = quad
	# Start upwind, so the middle of the flight is around the viewer.
	var mean := (pm.initial_velocity_min + pm.initial_velocity_max) * 0.5 * p.lifetime
	var from := -pm.direction.normalized() * mean * 0.5
	p.set_meta("from", from + Vector3(0, 2.0, 0))
	p.emitting = false
	add_child(p)
	_fx[k] = p
	return p
