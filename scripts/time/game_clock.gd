extends Node
## Autoload "GameClock": makes WorldTime pass and keeps it saved.
##
##   * Time runs while the outpost (main.tscn) or the land beyond is the
##     current scene. Menus, the title screen and loading do not age the day.
##   * Puts a DayNight rig (sky, sun/moon, lamps, HUD clock) into those
##     scenes as they load, so main.gd and beyond.gd need no edits.
##   * Sleeping: whenever a night is slept (Journey.sleep_night() bumps
##     SaveGame.nights_slept), the clock jumps to WAKE_HOUR the next morning
##     once the screen has faded to black.
##   * During the intro the afternoon passes slowly and stops short of dusk;
##     the light turns gold and the sun sets when the tour reaches the inn.
##   * Saved in SaveGame.extra["clock"] = {minutes, created}.
##
## Signals for other systems (mobs, shops, NPC schedules, quests):
##   GameClock.hour_changed(hour)      every whole game hour
##   GameClock.day_changed(day)        at midnight or on waking
##   GameClock.night_fell / dawn_broke at WorldTime.NIGHT_FROM / NIGHT_UNTIL
##   GameClock.slept                   after a night in bed
##
## Debug (debug builds only): F6 = one hour on, Shift+F6 = six hours on.
## Command line: -- --no-daynight turns the rig off; -- --hour=21.5 starts
## at that hour.

signal hour_changed(hour: int)
signal day_changed(day: int)
signal night_fell
signal dawn_broke
signal slept

const MAIN_SCENE := "res://scenes/main.tscn"
const BEYOND_SCENE := "res://scenes/beyond/beyond.tscn"

## The intro's afternoon runs at this fraction of normal speed...
const INTRO_SPEED := 0.4
## ...and never gets later than this until the tour reaches the inn.
const INTRO_HOLD_HOUR := 18.0
const INTRO_EVENING_HOUR := 18.75

var enabled := true
var _created := -1
var _last_hour := -1
var _last_day := -1
var _was_night := false
var _last_slept := -1
var _sleep_wait := -1.0
var _tween_to := -1.0
var _start_hour := -1.0
var _intro_evening := false


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "--no-daynight":
			enabled = false
		elif a.begins_with("--hour="):
			_start_hour = float(a.substr(7))
	get_tree().node_added.connect(_on_node_added)


# ------------------------------------------------------------------ saving

## Makes sure WorldTime matches the save slot that is loaded now (a new
## journey, a Continue, or main.tscn run straight from the editor).
func sync_with_save() -> void:
	var data: Dictionary = SaveGame.extra.get("clock", {})
	var created := SaveGame.created_unix
	if not data.is_empty() and int(data.get("created", created)) == created:
		if _created != created:
			WorldTime.from_dict(data)
	elif _created != created or data.is_empty():
		if SaveGame.intro_done:
			# A save from before the clock existed: morning after the last night.
			WorldTime.set_time(SaveGame.nights_slept + 1, 9.0)
		else:
			WorldTime.set_time(1, WorldTime.NEW_GAME_HOUR)
	_created = created
	if _start_hour >= 0.0:
		WorldTime.set_time(WorldTime.day(), _start_hour)
		_start_hour = -1.0
	_last_slept = SaveGame.nights_slept
	_last_hour = int(WorldTime.hour())
	_last_day = WorldTime.day()
	_was_night = WorldTime.is_night()
	store()


## Another character is about to be played: set the clock to its day.
func forget() -> void:
	_created = -1
	_sleep_wait = -1.0
	_tween_to = -1.0
	_intro_evening = false
	sync_with_save()


## Puts the clock into SaveGame.extra (written to disk with the next save).
func store() -> void:
	var d := WorldTime.to_dict()
	d["created"] = SaveGame.created_unix
	SaveGame.extra["clock"] = d


func save_now() -> void:
	store()
	if SaveGame.loaded:
		SaveGame.save()


# ------------------------------------------------------------------ ticking

func _in_game() -> bool:
	var cs := get_tree().current_scene
	if cs == null:
		return false
	return cs.scene_file_path == MAIN_SCENE or cs.scene_file_path == BEYOND_SCENE \
		or cs.has_node("DayNight")


func _intro_running() -> bool:
	return not SaveGame.intro_done


func _process(delta: float) -> void:
	if not _in_game():
		return
	_check_sleep(delta)
	if _tween_to >= 0.0:
		# Smooth jump (the intro sunset): ~8 real seconds for the last hours.
		var target := _tween_to
		var step := maxf(delta * 60.0 * 0.5, 0.0)   # 30 game min per real second
		WorldTime.minutes = minf(WorldTime.minutes + step, target)
		if WorldTime.minutes >= target:
			_tween_to = -1.0
	elif _sleep_wait < 0.0:
		var before := WorldTime.minutes
		if _intro_running() and not _intro_evening:
			WorldTime.advance(delta * INTRO_SPEED)
			var cap := (WorldTime.day() - 1) * WorldTime.DAY_MINUTES + INTRO_HOLD_HOUR * 60.0
			if before <= cap:
				WorldTime.minutes = minf(WorldTime.minutes, cap)
		else:
			WorldTime.advance(delta)
	_emit_changes()
	store()


func _emit_changes() -> void:
	var h := int(WorldTime.hour())
	var d := WorldTime.day()
	if h != _last_hour:
		_last_hour = h
		hour_changed.emit(h)
	if d != _last_day:
		_last_day = d
		day_changed.emit(d)
	var n := WorldTime.is_night()
	if n != _was_night:
		_was_night = n
		if n:
			night_fell.emit()
		else:
			dawn_broke.emit()


## A night slept: wait for the fade to black, then morning.
func _check_sleep(delta: float) -> void:
	if _last_slept < 0:
		_last_slept = SaveGame.nights_slept
	if SaveGame.nights_slept > _last_slept and _sleep_wait < 0.0:
		_sleep_wait = 0.0
	if _sleep_wait < 0.0:
		return
	_sleep_wait += delta
	if _sleep_wait < 3.0 and not _screen_is_black():
		return
	_sleep_wait = -1.0
	_last_slept = SaveGame.nights_slept
	_tween_to = -1.0
	_intro_evening = false
	WorldTime.sleep_until_morning()
	_emit_changes()
	slept.emit()
	save_now()


func _screen_is_black() -> bool:
	var hosts := get_tree().current_scene.get_node_or_null("OutpostHosts") if get_tree().current_scene else null
	if hosts and "_fade" in hosts and hosts._fade is ColorRect:
		return (hosts._fade as ColorRect).color.a > 0.92
	return false


## The intro's tour reached the inn (DayNight sees the golden-hour light the
## intro switches to): let the sun go down over a few seconds.
func intro_evening() -> void:
	_intro_evening = true
	var target_h := INTRO_EVENING_HOUR
	if WorldTime.hour() < target_h and WorldTime.hour() > 6.0:
		_tween_to = (WorldTime.day() - 1) * WorldTime.DAY_MINUTES + target_h * 60.0


## Debug/tools: move time on by hours.
func skip_hours(h: float) -> void:
	WorldTime.minutes += h * 60.0
	_emit_changes()
	store()


func _unhandled_input(event: InputEvent) -> void:
	if not OS.is_debug_build() or not _in_game():
		return
	var k := event as InputEventKey
	if k and k.pressed and not k.echo and k.physical_keycode == KEY_F6:
		skip_hours(6.0 if k.shift_pressed else 1.0)
		get_viewport().set_input_as_handled()


# ------------------------------------------------------------ scene plug-in

func _on_node_added(node: Node) -> void:
	if not enabled or node.get_parent() != get_tree().root:
		return
	if node.scene_file_path == MAIN_SCENE or node.scene_file_path == BEYOND_SCENE:
		preload("res://scripts/ui/loading/load_pace.gd").done_signal(node).connect(_on_scene_ready.bind(node), CONNECT_ONE_SHOT)


func _on_scene_ready(scene: Node) -> void:
	sync_with_save()
	if scene.get_node_or_null("DayNight") == null:
		DayNight.attach(scene)
	scene.tree_exiting.connect(save_now, CONNECT_ONE_SHOT)
