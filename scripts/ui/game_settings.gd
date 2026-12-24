class_name GameSettings
extends RefCounted
## Player options, saved to user://settings.cfg and applied at startup by the
## title screen. Static: no autoload needed.
##
##   GameSettings.load_and_apply()          # once at boot (title screen does it)
##   GameSettings.set_value("fov", 80.0)    # applies immediately
##   GameSettings.save()
##   GameSettings.get_value("mouse_sensitivity")
##
## Gameplay code reads fov / mouse_sensitivity / invert_y and listens to
## GameSettings.changed() if it wants live updates.

const PATH := "user://settings.cfg"

const WINDOW_MODES := ["Windowed", "Borderless Fullscreen", "Fullscreen"]
const FPS_LIMITS := [0, 30, 60, 120, 144, 240]
## "Render resolution cap": the 3D world is drawn at no more than this many
## lines and upscaled (FSR) to the window. A 4K screen has 4x the pixels of
## 1080p, which costs the graphics card about 4x as much. The HUD and menus
## always stay sharp at full size.
const RENDER_CAPS := [0, 1440, 1080, 720]
const RENDER_CAP_NAMES := ["Native (no cap)", "1440p", "1080p", "720p"]
## How the 3D picture is brought up to the screen's size. FSR 2 builds a full
## resolution picture out of several frames, so far edges, leaves and dithered
## fades come out smooth and sharp. FSR 1 only stretches one frame: cheaper,
## but anything far away turns into stair steps on a 4K screen.
const UPSCALER_NAMES := ["Sharp (FSR 2)", "Fast (FSR 1)"]
## Ambient occlusion (soft contact shade in corners) was the dearest screen
## effect on Noah's 3060 Ti: 1.4 ms in town, 2.6 ms beyond, at Godot's Medium.
const AO_QUALITY_NAMES := ["Very low", "Low", "Medium", "High"]

const DEFAULTS := {
	"master_volume": 0.85,
	"music_volume": 0.7,
	"sfx_volume": 0.9,
	"ambience_volume": 0.8,
	"window_mode": 0,
	"vsync": true,
	"fps_limit": 0,
	"render_scale": 1.0,
	"render_cap": 2,   # index into RENDER_CAPS: 1080p
	"upscaler": 0,   # index into UPSCALER_NAMES
	"ao_quality": 1,   # index into AO_QUALITY_NAMES = RenderingServer.EnvironmentSSAOQuality
	"fov": 70.0,
	"mouse_sensitivity": 1.0,  # multiplier on the controller's base value
	"invert_y": false,
	"camera_shake": true,
	"aim_first_person": false,  # right mouse with a bow/crossbow/staff: look down the sights
	"aim_zoom": 1.6,  # how far aiming zooms in (1 = none)
}

## Audio buses the game uses. Created at startup if the bus layout lacks them.
const BUSES := {"music_volume": "Music", "sfx_volume": "SFX", "ambience_volume": "Ambience"}

static var _values: Dictionary = DEFAULTS.duplicate()
static var _loaded := false
static var _notifier := _Notifier.new()


class _Notifier:
	extends RefCounted
	signal changed(key: String, value: Variant)


## Connect to this to react when a setting changes: (key, value).
static func changed() -> Signal:
	return _notifier.changed


static func get_value(key: String) -> Variant:
	_ensure_loaded()
	return _values.get(key, DEFAULTS.get(key))


static func set_value(key: String, value: Variant) -> void:
	_ensure_loaded()
	_values[key] = value
	_apply_one(key)
	_notifier.changed.emit(key, value)


static func load_and_apply() -> void:
	_load()
	for k in _values:
		_apply_one(k)


static func save() -> void:
	var cf := ConfigFile.new()
	for k in _values:
		cf.set_value("settings", k, _values[k])
	cf.save(PATH)


static func reset_to_defaults() -> void:
	_values = DEFAULTS.duplicate()
	for k in _values:
		_apply_one(k)
		_notifier.changed.emit(k, _values[k])


static func _ensure_loaded() -> void:
	if not _loaded:
		_load()


static func _load() -> void:
	_loaded = true
	_values = DEFAULTS.duplicate()
	var cf := ConfigFile.new()
	if cf.load(PATH) != OK:
		return
	for k in DEFAULTS:
		var v: Variant = cf.get_value("settings", k, DEFAULTS[k])
		if typeof(v) == typeof(DEFAULTS[k]) or (v is float and DEFAULTS[k] is int) or (v is int and DEFAULTS[k] is float):
			_values[k] = v


static func _headless() -> bool:
	return DisplayServer.get_name() == "headless"


static func _apply_one(key: String) -> void:
	var v: Variant = _values.get(key)
	match key:
		"master_volume":
			_set_bus_volume("Master", v)
		"music_volume", "sfx_volume", "ambience_volume":
			_set_bus_volume(BUSES[key], v)
		"window_mode":
			if _headless() or OS.has_feature("editor_hint"):
				return
			match int(v):
				0:
					if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED:
						DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
				1:
					DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
				2:
					DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
		"vsync":
			if not _headless():
				# "On" means mailbox: no tearing, but the newest finished frame is
				# shown at each refresh instead of waiting in a queue, which cuts
				# a frame or two of input lag versus classic V-Sync. Drivers that
				# lack mailbox fall back to regular V-Sync on their own.
				DisplayServer.window_set_vsync_mode(
						DisplayServer.VSYNC_MAILBOX if v else DisplayServer.VSYNC_DISABLED)
		"fps_limit":
			Engine.max_fps = int(v)
		"render_scale", "render_cap", "upscaler":
			_apply_scale()
		"ao_quality":
			# half size, adaptive target, blur passes, fade from/to: Godot's defaults
			RenderingServer.environment_set_ssao_quality(
					clampi(int(v), 0, 3) as RenderingServer.EnvironmentSSAOQuality, true, 0.5, 2, 50.0, 300.0)
		"fov":
			var tree := Engine.get_main_loop() as SceneTree
			if tree and tree.root.get_camera_3d() and tree.root.get_camera_3d().is_in_group("player_camera"):
				tree.root.get_camera_3d().fov = float(v)


static var _watching_size := false


## 3D scale = the player's render scale, lowered further so the world is drawn
## at no more than the render cap's height. Follows window resizes.
static func _apply_scale() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	var root := tree.root
	if not _watching_size:
		_watching_size = true
		root.size_changed.connect(_apply_scale)
	var sc := clampf(float(_values.get("render_scale", 1.0)), 0.5, 1.0)
	var cap: int = RENDER_CAPS[clampi(int(_values.get("render_cap", 2)), 0, RENDER_CAPS.size() - 1)]
	var h := root.size.y
	if cap > 0 and h > cap:
		sc = minf(sc, float(cap) / float(h))
	sc = clampf(sc, 0.25, 1.0)
	if absf(root.scaling_3d_scale - sc) > 0.001:
		root.scaling_3d_scale = sc
	# Godot picks a model's level of detail by the window's pixels, not by those really drawn: at 4K,
	# drawn 1920 wide, everything came twice as fine as the picture can show.
	root.mesh_lod_threshold = 1.0 / sc
	var mode := Viewport.SCALING_3D_MODE_BILINEAR
	if int(_values.get("upscaler", 0)) == 0 and _can_fsr2():
		mode = Viewport.SCALING_3D_MODE_FSR2   # at full scale too: there it is the edge smoothing
	elif sc < 0.99:
		mode = Viewport.SCALING_3D_MODE_FSR
	if root.scaling_3d_mode != mode:
		root.scaling_3d_mode = mode


## FSR 2 needs the Forward+ renderer (the cloud tests often run on OpenGL).
static func _can_fsr2() -> bool:
	return not _headless() and RenderingServer.get_current_rendering_method() == "forward_plus"


static func _set_bus_volume(bus_name: String, linear: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx < 0:
		AudioServer.add_bus()
		idx = AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx, bus_name)
		AudioServer.set_bus_send(idx, "Master")
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(linear, 0.0001)))
	AudioServer.set_bus_mute(idx, linear <= 0.001)
