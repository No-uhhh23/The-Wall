class_name PictureSize
extends Node
## Keeps the game smooth when the graphics card gets slow (Display > Render resolution cap > Automatic).
## The land is drawn at 1080, 900 or 720 lines, whichever the card has time for; menus stay sharp. Never fewer
## than 720: a 900-line window has two sizes, one of 720 lines or less is always drawn whole. And never stretched
## more than STRETCH times: past that FSR 2 leaves combs on every edge (720 lines in a window of 2813, Dec 31).
##   Smaller: the middle graphics time of ten seconds is over the frame's budget.
##   Larger again: thirty seconds with clear room. A size that proved too much waits 2 minutes, then 4, 8 ...
## A new size rebuilds the engine's pictures, so it comes behind a curtain or a menu, or in play at most once a
## minute and never in a fight. Every step is written to the log ([picture]).
## A frame costs one reading and one count.

const MOST := 1080
const FEWEST := 720
const STRETCH := 2.7        # window lines for each line drawn, at most
const LOOK := 10.0          # seconds in one look
const LEAST := 120          # frames a look needs
const CALM := 3             # good looks in a row before the picture grows
const APART := 60.0         # seconds between two changes in open play
const SETTLE := 2.0         # seconds after a change or a curtain that do not count
const STILL := 0.35         # share of the graphics time that does not shrink with the picture
const FIRST_WAIT := 120.0
const LONGEST_WAIT := 1920.0
const BIN := 0.25           # ms

var lines: Array[int] = sizes(MOST)      # the sizes this window can have, largest first
var step := 0               # what is drawn now
var wanted := 0
var budget := 15.0          # ms a frame may take of the graphics card
var _bins := PackedInt32Array()
var _n := 0
var _t := 0.0
var _now := 0.0
var _good := 0
var _settle := SETTLE
var _changed_at := -APART
var _wait: Array[float] = [FIRST_WAIT, FIRST_WAIT, FIRST_WAIT]      # for each size: how long it rests after it proved too much
var _again: Array[float] = [0.0, 0.0, 0.0]                          # when it may be tried again
var _why := ""
var _curtain: Node          # the Loading autoload


func _init() -> void:
	_bins.resize(256)


func _ready() -> void:
	name = "PictureSize"
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Test scripts measure at a fixed size.
	if DisplayServer.get_name() == "headless" or "--script" in OS.get_cmdline_args() or "-s" in OS.get_cmdline_args():
		set_process(false)
		return
	_curtain = get_node_or_null("/root/Loading")
	GameSettings.changed().connect(func(key: String, _v: Variant) -> void:
		if key in ["render_cap", "render_scale", "upscaler", "fps_limit", "window_mode"]:
			_fresh())
	get_window().size_changed.connect(_fresh)
	_fresh()


func _process(delta: float) -> void:
	if not GameSettings.automatic_size():
		return
	var loading := _curtain != null and bool(_curtain.get("busy"))
	var menu := get_tree().paused
	var hidden := loading or menu
	if hidden or not get_window().has_focus():
		_settle = SETTLE       # not the game's own picture
	else:
		look(RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()), delta)
	if wanted != step and may_change(hidden, not hidden and _fighting()):
		var from := step
		take()
		GameSettings.set_auto_share(share(step))
		var window := get_window().size
		print("[picture] %d -> %d lines: %s%s | %d draws, video memory %d MB, window %dx%d, cap Automatic" % [lines[from], lines[step], _why,
			" (behind a curtain or menu)" if hidden else "", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576, window.x, window.y])


## One frame's graphics time. Decides `wanted` at the end of each look.
func look(gpu_ms: float, delta: float) -> void:
	_now += delta
	if _settle > 0.0:
		_settle -= delta
		return
	if gpu_ms <= 0.0:
		return
	_bins[mini(int(gpu_ms / BIN), 255)] += 1
	_n += 1
	_t += delta
	if _t < LOOK or _n < LEAST:
		return
	var mid := _middle()
	_clear()
	if mid > budget:
		_good = 0
		if step == lines.size() - 1:
			wanted = step
			return
		# the largest smaller picture that should fit
		var to := step + 1
		while to < lines.size() - 1 and mid * _cost(to, STILL) > budget:
			to += 1
		wanted = to
		_why = "the card needs %.1f ms of %.1f" % [mid, budget]
	elif step > 0 and _now >= _again[step - 1] and mid * _cost(step - 1, 0.0) < budget * 0.8:
		_good += 1
		if _good >= CALM:
			wanted = step - 1
			_why = "room again, the card needs %.1f ms of %.1f" % [mid, budget]
	else:
		_good = 0
		wanted = step          # it passed before a good moment came


## hidden: a curtain or a menu is up.
func may_change(hidden: bool, fighting: bool) -> bool:
	return hidden or (not fighting and _now - _changed_at >= APART)


func take() -> void:
	if wanted > step:
		for i in range(step, wanted):
			_again[i] = _now + _wait[i]
			_wait[i] = minf(_wait[i] * 2.0, LONGEST_WAIT)
	step = wanted
	_changed_at = _now
	_good = 0
	_settle = SETTLE
	_clear()


## What size `to` costs against the size now, if `still` of the time never shrinks.
func _cost(to: int, still: float) -> float:
	var r := share(to) / share(step)
	return still + (1.0 - still) * r * r


func _middle() -> float:
	var seen := 0
	for i in _bins.size():
		seen += _bins[i]
		if seen * 2 >= _n:
			return (i + 0.5) * BIN
	return 0.0


func _clear() -> void:
	_bins.fill(0)
	_n = 0
	_t = 0.0


## The window or a setting changed: what was learnt no longer holds.
func _fresh() -> void:
	lines = sizes(GameSettings.whole_lines(), _window_lines())
	step = 0
	wanted = 0
	_good = 0
	_settle = SETTLE
	_wait.fill(FIRST_WAIT)
	_again.fill(0.0)
	_clear()
	budget = budget_for(int(GameSettings.get_value("fps_limit")), DisplayServer.screen_get_refresh_rate())
	GameSettings.set_auto_share(1.0)


## The sizes for a picture that is `whole` lines when nothing is saved: five sixths of it, then the fewest that
## a window of `window` lines may have.
static func sizes(whole: int, window := 0) -> Array[int]:
	var fewest := maxi(FEWEST, ceili(window / STRETCH))
	var out: Array[int] = [whole]
	var middle := roundi(whole * 5.0 / 6.0)
	if middle >= fewest * 1.1:
		out.append(middle)
	if whole >= fewest * 1.1:      # a smaller step saves nothing worth the change
		out.append(fewest)
	return out


static func _window_lines() -> int:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.root.size.y if tree else 0


func share(at: int) -> float:
	return float(lines[at]) / float(lines[0])


## 15 ms for 60 pictures a second; more time where the player or the screen asks for fewer.
static func budget_for(limit: int, hertz: float) -> float:
	var fps := 60.0
	if limit > 0:
		fps = minf(fps, limit)
	if hertz > 1.0:
		fps = minf(fps, hertz)
	return 900.0 / fps


func _fighting() -> bool:
	var scene := get_tree().current_scene
	var player := scene.get("player") as Node3D if scene else null
	var c := Combat.combatant_of(player) if player else null
	return c != null and c.in_combat()
