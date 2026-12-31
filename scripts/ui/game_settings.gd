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
## Automatic: 1080, and fewer while the graphics card is too slow for that (PictureSize).
const RENDER_CAPS := [0, 1440, 1080, 720, 1080]
const RENDER_CAP_NAMES := ["Native (no cap)", "1440p", "1080p", "720p", "Automatic"]
const AUTOMATIC := 4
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
	"speaker_delay": 0.0,   # s a wireless speaker is late: steps and hooves start that much sooner (Foley.lead)
	"window_mode": 1,   # a player from before this keeps what they had: _load
	"vsync": true,
	"fps_limit": 0,
	"render_scale": 1.0,
	"render_cap": AUTOMATIC,   # index into RENDER_CAPS
	"upscaler": 0,   # index into UPSCALER_NAMES
	"ao_quality": 1,   # index into AO_QUALITY_NAMES = RenderingServer.EnvironmentSSAOQuality
	"brightness": 1.0,   # Brightness: a curve over the 3D picture, 1 = none
	"fov": 70.0,
	"mouse_sensitivity": 1.0,  # multiplier on the controller's base value
	"invert_y": false,
	"camera_shake": true,
	"bare_heads": true,   # nobody shows a helm in the outpost, duels aside (Equipment.bareheaded)
	"talk_camera": true,  # the camera shows the face of whoever talks to you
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
	if not FileAccess.file_exists(PATH) and _first_start():
		save()      # full screen from here on, also once there is a saved game
	for k in _values:
		_apply_one(k)


static func save() -> void:
	var cf := ConfigFile.new()
	for k in _values:
		cf.set_value("settings", k, _values[k])
	cf.set_value("settings", "knows_automatic", true)
	cf.save(PATH)


static var _saving := false


## A choice is kept half a second after it was made. The game's menu closes without a word to the settings page,
## so a picture size chosen there used to be gone the next time.
static func save_soon() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if _saving or tree == null:
		return
	_saving = true
	tree.create_timer(0.5, true, false, true).timeout.connect(func() -> void:
		_saving = false
		save())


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
		if not _first_start():
			_values["window_mode"] = 0
		return
	for k in DEFAULTS:
		var v: Variant = cf.get_value("settings", k, DEFAULTS[k])
		if typeof(v) == typeof(DEFAULTS[k]) or (v is float and DEFAULTS[k] is int) or (v is int and DEFAULTS[k] is float):
			_values[k] = v
	# 1080p used to be what everybody had without choosing it.
	if not cf.has_section_key("settings", "knows_automatic") and int(_values["render_cap"]) == 2:
		_values["render_cap"] = AUTOMATIC
	if not cf.has_section_key("settings", "window_mode"):
		_values["window_mode"] = 0


static func _headless() -> bool:
	return DisplayServer.get_name() == "headless"


## Nobody has played or chosen anything here yet. Test scripts don't count as players.
static func _first_start() -> bool:
	if FileAccess.file_exists(PATH) or not _window_is_ours() \
			or "--script" in OS.get_cmdline_args() or "-s" in OS.get_cmdline_args():
		return false
	for i in SaveGame.MAX_SLOTS:
		if SaveGame.exists(i):
			return false
	return true


## False without a screen, and inside the editor's own game view, which has no window to change.
static func _window_is_ours() -> bool:
	return not _headless() and not Engine.is_embedded_in_editor()


static func is_full_screen() -> bool:
	return DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]


static var _full_kind := 1                    # the full screen to go back to: borderless unless the player chose the other
static var _window_rect := Rect2i()           # the window before it filled the screen
static var _was_maximized := false


## F11 and Alt+Enter: full screen, or back to the window as it was. Remembered.
static func toggle_full_screen() -> void:
	if not _window_is_ours():
		return
	_ensure_loaded()
	set_value("window_mode", 0 if is_full_screen() else _full_kind)
	save()


## 0 window, 1 borderless, 2 exclusive (WINDOW_MODES).
static func _apply_window(want: int) -> void:
	if want > 0:
		_full_kind = want
		if not is_full_screen():
			_was_maximized = DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_MAXIMIZED
			# before the first picture the window is only the size the engine opens it at, not one anybody chose
			_window_rect = Rect2i(DisplayServer.window_get_position(), DisplayServer.window_get_size()) \
					if Engine.get_frames_drawn() > 10 and not _was_maximized else Rect2i()
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if want == 1 else DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
	elif is_full_screen():
		var on := DisplayServer.window_get_current_screen()
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		if _was_maximized:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MAXIMIZED)
			return
		var rect := _window_rect
		if not rect.has_area():
			rect = _fair_window(on)
		DisplayServer.window_set_size(rect.size)
		DisplayServer.window_set_position(rect.position)
	elif Engine.get_frames_drawn() <= 10 and not "--script" in OS.get_cmdline_args() \
			and DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_WINDOWED:
		# the engine opens every window at the same few pixels: on a big screen that is a stamp in the middle
		var engines := Vector2i(ProjectSettings.get_setting("display/window/size/viewport_width"), ProjectSettings.get_setting("display/window/size/viewport_height"))
		var fair := _fair_window(DisplayServer.window_get_current_screen())
		if DisplayServer.window_get_size() == engines and fair.size.y > engines.y * 3 / 2:
			DisplayServer.window_set_size(fair.size)
			DisplayServer.window_set_position(fair.position)


## Three quarters of the screen, in the middle of it.
static func _fair_window(screen: int) -> Rect2i:
	var room := DisplayServer.screen_get_usable_rect(screen)
	var size := room.size * 3 / 4
	return Rect2i(room.position + (room.size - size) / 2, size)


static func _apply_one(key: String) -> void:
	var v: Variant = _values.get(key)
	match key:
		"master_volume":
			_set_bus_volume("Master", v)
		"music_volume", "sfx_volume", "ambience_volume":
			_set_bus_volume(BUSES[key], v)
		"window_mode":
			if _window_is_ours():
				_apply_window(int(v))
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
		"brightness":
			Brightness.put(float(v))
		"fov":
			var tree := Engine.get_main_loop() as SceneTree
			if tree and tree.root.get_camera_3d() and tree.root.get_camera_3d().is_in_group("player_camera"):
				tree.root.get_camera_3d().fov = float(v)


static var _watching_size := false
static var _auto_share := 1.0      # Automatic: how much of its height the picture keeps now


static func automatic_size() -> bool:
	return int(get_value("render_cap")) == AUTOMATIC


## Lines the 3D picture has while PictureSize saves nothing.
static func whole_lines() -> int:
	var tree := Engine.get_main_loop() as SceneTree
	return roundi(BigScreen.lines(tree.root) * _whole_scale(BigScreen.lines(tree.root))) if tree else 1080


static func _whole_scale(h: int) -> float:
	var sc := clampf(float(_values.get("render_scale", 1.0)), 0.5, 1.0)
	var cap: int = RENDER_CAPS[clampi(int(_values.get("render_cap", AUTOMATIC)), 0, RENDER_CAPS.size() - 1)]
	return minf(sc, float(cap) / float(h)) if cap > 0 and h > cap else sc


## PictureSize only.
static func set_auto_share(share: float) -> void:
	if is_equal_approx(share, _auto_share):
		return
	_auto_share = share
	_apply_scale()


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
	BigScreen.fit(root)
	var view := BigScreen.drawn(root)
	var sc := _whole_scale(BigScreen.lines(root))
	if automatic_size():
		sc *= _auto_share
	sc = clampf(sc, 0.25, 1.0)
	if absf(view.scaling_3d_scale - sc) > 0.001:
		view.scaling_3d_scale = sc
	# Godot picks a model's level of detail by the window's pixels, not by those really drawn: at 4K,
	# drawn 1920 wide, everything came twice as fine as the picture can show.
	view.mesh_lod_threshold = 1.0 / sc
	var mode := Viewport.SCALING_3D_MODE_BILINEAR
	if int(_values.get("upscaler", 0)) == 0 and _can_fsr2():
		mode = Viewport.SCALING_3D_MODE_FSR2   # at full scale too: there it is the edge smoothing
	elif sc < 0.99:
		mode = Viewport.SCALING_3D_MODE_FSR
	if view.scaling_3d_mode != mode:
		view.scaling_3d_mode = mode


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
	preload("res://scripts/audio/mix.gd").dress(bus_name)
