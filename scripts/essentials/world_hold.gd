class_name WorldHold
extends RefCounted
## Holds the world still: the settings page, photo mode, the end of a loading screen. Everything that pauses the
## game goes through here, so two holders never let go of each other's hold, and the game clock (Combat.now_msec)
## stands still too: no cooldown, burn or fight runs out behind a pause.
##
## Timers in play code must be create_timer(seconds, false): without the false they run on through a pause.

static var _by := {}            # instance ids of those who hold it
static var _since := 0          # the tick it was held at
static var _lost := 0           # ticks that passed while held


## Is nobody else in this world? Once the game goes online, the answer here decides whether it may stand still.
static func alone() -> bool:
	return true


static func hold(who: Object, on: bool) -> void:
	var was := held()
	if on and alone():
		_by[who.get_instance_id()] = true
	elif not on:
		_by.erase(who.get_instance_id())
	_settle(was)


## Nobody holds it any more (the title screen).
static func let_go() -> void:
	var was := held()
	_by.clear()
	_settle(was)


static func held() -> bool:
	return not _by.is_empty()


## Physics ticks the world has lived through.
static func ticks() -> int:
	return (Engine.get_physics_frames() if _by.is_empty() else _since) - _lost      # (asked a hundred times a frame)


static func _settle(was: bool) -> void:
	for id: int in _by.keys():
		if not is_instance_id_valid(id):
			_by.erase(id)
	if held() and not was:
		_since = Engine.get_physics_frames()
	elif was and not held():
		_lost += Engine.get_physics_frames() - _since
	(Engine.get_main_loop() as SceneTree).paused = held()
