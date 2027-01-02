class_name LoadingScreen
extends CanvasLayer
## Autoload "Loading": every big scene change goes through here, so the
## player never stares at a grey window.
##
##   LoadingScreen.go(get_tree(), "res://scenes/main.tscn", {"destination": "The Outpost"})
##   LoadingScreen.go(get_tree(), BEYOND_SCENE, {"spawn": &"frostpeak_ledge"})
##
## What happens:
##   1. A painted, interactive vignette (scripts/ui/loading/vignettes/) fades
##      in over the old scene. One of 12, picked at random, favouring ones
##      that suit where you are going.
##   2. The next scene loads on a background thread
##      (Reads.ask) while the vignette plays.
##   3. The scene is swapped in behind the curtain. The big ones (outpost,
##      land beyond) build themselves a slice per frame (load_pace.gd) and say
##      when they are whole (`is_built` / `ready_to_play`).
##   4. Once the frames run smoothly (shaders, late arrivals) the curtain fades.
## If the player has been playing with the vignette, it waits for a key /
## click / button before lifting, so the toy isn't snatched away mid-play.
## go() falls back to a plain change_scene_to_file() if the autoload is
## missing, so callers never need to check.

signal finished

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const Peek := preload("res://scripts/ui/loading/load_peek.gd")

const VIGNETTE_DIR := "res://scripts/ui/loading/vignettes/"
const VIGNETTES := [
	"lantern_night", "starfall", "deepwood_fireflies", "frostpeak_aurora",
	"mirefen_waters", "sunscar_mesas", "ashen_embers", "shimmer_prism",
	"floating_isles", "sea_of_clouds", "verdant_petals", "relic_shrine",
]
const MIN_SHOW := 0.8          # seconds the vignette is up at the least (fades included), so it never just flickers
const FADE_IN := 0.3
const FADE_OUT := 0.6
const SETTLE_FRAMES := 6       # calm frames in a row before the curtain lifts
const SMOOTH_MS := 28.0        # what counts as smooth
const SETTLE_MAX := 2.5        # seconds: after this it lifts anyway (what is left goes on in thin slices)
const MUST_MAX := 90.0         # seconds: for ground the player needs (Pace.must)
const STUCK_SEC := 90.0        # seconds without one piece built: the load is stuck (LOAD_STUCK_SEC overrides, for tests)
const PLAY_GRACE := 1.5        # a player busy with the toy gets this long after their last touch

## Beyond spawns -> region tag used to pick a fitting vignette.
const REGION_OF_SPAWN := {
	&"verdant_gate": &"verdant", &"amber_meadow": &"verdant", &"southmarch_fields": &"verdant",
	&"deepwood_hollow": &"deepwood", &"old_root_grove": &"deepwood",
	&"frostpeak_ledge": &"frostpeaks",
	&"mirefen_shallows": &"mirefen", &"sunken_fen": &"mirefen",
	&"sunscar_mesa": &"sunscar", &"redrock_canyon": &"sunscar",
	&"ashen_verge": &"ashen", &"cinder_hollow": &"ashen",
	&"shimmer_glade": &"shimmer", &"glasswind_steppe": &"shimmer",
	&"stonehorn_rise": &"stonehorn", &"highcrag_pass": &"stonehorn",
	&"everfall": &"deepwood", &"saltmirror": &"sunscar", &"nightfold": &"mirefen", &"wreckers_shore": &"frostpeaks",
}

const TITLE_SCENE := "res://scenes/ui/title_menu.tscn"
const DESTINATIONS := {
	"res://scenes/main.tscn": "The Outpost",
	"res://scenes/intro/intro.tscn": "The Cliff Road",
	"res://scenes/ui/title_menu.tscn": "The Wall",
	"res://scenes/beyond/beyond.tscn": "Beyond the Wall",
}

const TIPS := [
	"Inside the outpost no blood is spilled, except in a duel both fighters accepted.",
	"Killed and looted beyond the Wall? Challenge your killer to a duel. Win, and your things come home.",
	"The arch you arrive by always leads straight back to the outpost. Other arches stay sealed until you beat their wardens.",
	"Loot only counts once you carry it home alive.",
	"Press {quick_heal} to drink the potion in your quick slot, and {quick_next} to put the next one in. A full pack of tonics is worth more than a sharper sword.",
	"Press {mark_spot} to mark a spot on your compass, so you can find your way back to it.",
	"Leave what you can't afford to lose in the Stash House before you head through the Wall.",
	"A bed at the inn costs a little gold, and sleeping carries you through to morning.",
	"Merchants restock every morning. Come back tomorrow if the shelf is bare.",
	"{menu_keys}",
	"The town counts sixteen doors in the cave in the Wall. Look further in: there are four more. All but the first must be unlocked from the far side.",
	"Beasts see best what is in front of them. Walk softly behind one, and don't run.",
	"Night beyond the Wall is darker and more dangerous. Lanterns help; company helps more.",
	"Heavy weapons hit hard but leave you open. Know when to roll away.",
	"Relics fetch the best prices in the outpost, and draw the most attention on the way home.",
	"Castles beyond the Wall guard the richest loot, and the worst of the bosses.",
	"Hold a grudge? Those who looted you are remembered. Find them in the outpost.",
	"Everything here can be rebound in Settings, and the whole game plays on a controller.",
	"Watch the sky: the land beyond keeps its own weather and its own hours.",
]

static var _tags := {}               # vignette name -> its region tags
static var _last: Array = []           # recent vignette names, to avoid repeats

var busy := false
var _path := ""            # what is being loaded
var _arrived := false      # the new scene is in, the curtain is still coming down
var _next: Array = []      # [path, info] asked for while the curtain came down
var _curtain: Control
var _vignette: LoadingVignette
var _fade: ColorRect
var _dest_label: Label
var _title_label: Label
var _lore_label: Label
var _tip_label: Label
var _hint_label: Label
var _status_label: Label
var _prompt_label: Label
var _bar: Control
var _progress := 0.0
var _shown := 0.0
var _waiting_key := false
var _key_pressed := false
var _hold_mouse := false   # the toy needs the pointer: note what the new scene asks for, and give it at the end
var _mouse_wanted := -1
static var _kept: Array = []     # every script and shader, loaded once
static var _scripts_ready := false
var _warm: Thread
var _toys: Thread          # holds the loaded vignette scripts until the game closes
static var _pieces := {}   # path -> how many pieces its last build had, for the bar
var _t_phase := 0
var _prepared := ""        # the vignette picked ahead for the next trip; its painting is read in the background
var _prepared_tex: Texture2D
var _preparing := false
var _warm_vp: SubViewport  # the curtain drawn once off screen on the title, so its first real frame is not its first ever
var _peek: SubViewport     # keeps Godot getting new surfaces ready while nothing 3D is on the screen
const PAINT_WAIT := 1.5    # seconds the old scene keeps going while the painting is read, at the most


## Change scene through the loading screen (or directly if it isn't there).
## info: destination (String), spawn (StringName beyond spawn), region (tag),
## vignette (force one by file name, for previews and tests).
static func go(tree: SceneTree, path: String, info: Dictionary = {}) -> void:
	var l := tree.root.get_node_or_null(^"Loading")
	if l != null and l.has_method("change_scene"):
		l.call("change_scene", path, info)
	else:
		tree.change_scene_to_file(path)


func _ready() -> void:
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS
	if TownAhead.is_copy():
		TownAhead.be_builder(self)
		return
	MainWatch.start(get_tree())
	PipelineStore.guard()
	get_tree().auto_accept_quit = false   # closing the window goes through quit_safely()
	# The toys compile while the title is up, so the first one opens at once.
	_toys = Thread.new()
	_toys.start(func() -> Array:
		LoadingVignette.read_bits()
		return VIGNETTES.map(func(n: String) -> Resource: return load(VIGNETTE_DIR + n + ".gd")))
	# Everything scenes compile and dress themselves with later is read now,
	# while the title is up, so the first trip doesn't wait for it.
	_start_warm()
	_prepare_next()
	_warm_curtain()
	_peek = Peek.make()
	if _peek:
		add_child(_peek)
		Peek.warm_up(self)
	_warm_shaders()


func _start_warm() -> void:
	if _warm != null or _scripts_ready:
		return
	_warm = Thread.new()
	_warm.start(func() -> Array:
		var out := _compile_scripts()
		if not Pace.closing:
			(load("res://scripts/vista/cliff_vista.gd") as GDScript).call("warm")
			TownAhead.look()
		_scripts_ready = true
		# bodies, clothes, armour, and baked weapon shapes (loot beyond)
		for dir: String in ["res://models/people/", "res://art/items/weapons/"]:
			for f in ResourceLoader.list_directory(dir):
				if f.ends_with(".res") and not Pace.closing:
					out.append(load(dir + f))
		return out, Thread.PRIORITY_LOW)


func _exit_tree() -> void:
	print("[closing] still out at exit: %s, reading %s, engine reads %s, town ahead %s" % [
			Pace.out_now(), _reading(), Reads.under_way(), TownAhead.running()])
	MainWatch.stop()
	if _toys:
		_toys.wait_to_finish()
	if _warm:
		_warm.wait_to_finish()


func _reading() -> bool:
	return (_toys and _toys.is_alive()) or (_warm and _warm.is_alive())


static func _shader_paths(dir := "res://") -> Array:
	var out: Array = []
	for f in ResourceLoader.list_directory(dir):
		if f.ends_with("/"):
			if not (f.begins_with(".") or (dir == "res://" and f in ["addons/", "tests/", "tools/"])):
				out.append_array(_shader_paths(dir + f))
		elif f.ends_with(".gdshader"):
			out.append(dir + f)
	return out


## Every shader in the game, a few a frame on the title (and after): loading
## one sets the GPU compiling it in the background, so a place that uses it
## later doesn't stop to compile (on a fresh shader cache that was most of a
## first trip's stutter). Loading is quick; the compiling happens elsewhere.
## On the main thread on purpose: a thread doing this held up quitting.
##
## Shaders that are new or changed since the last start (none are in the shader cache yet) go one
## at a time, each compiled before the next is loaded: many compiling at once while builders ask
## for them locks the engine up for good (Jan 2 on the PC, 1 start in 4 to 7 with an empty user
## folder: ShaderRD::_compile_version_end waits for its compile group while holding the version's
## lock). A loading screen asked for meanwhile waits for them behind its picture (_careful_left).
const SHADER_STAMPS := "user://shader_stamps.cfg"
static var _careful_left := 0


func _warm_shaders() -> void:
	var tree := get_tree()
	var todo := _shader_paths()
	var careful := _changed_shaders(todo) if DisplayServer.get_name() != "headless" else []
	_careful_left = careful.size()
	if not careful.is_empty():
		print("[shaders] %d new or changed: compiled one at a time" % careful.size())
		var t0 := Time.get_ticks_msec()
		for path: String in careful:
			todo.erase(path)
			await tree.process_frame
			var sh: Resource = load(path)
			if sh:
				_kept.append(sh)
			await Pace.shaders_compiled(20.0)
			_careful_left -= 1
		_careful_left = 0
		_stamp_shaders(careful)
		print("[shaders] compiled in %.1f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
	while not todo.is_empty():
		await tree.process_frame
		var t := Time.get_ticks_usec()
		while not todo.is_empty() and Time.get_ticks_usec() - t < 2000:
			var sh: Resource = load(todo.pop_back())
			if sh:
				_kept.append(sh)


## The shaders whose code (with every include) differs from what the last start stamped.
static func _changed_shaders(paths: Array) -> Array:
	var cfg := ConfigFile.new()
	var cache := OS.get_user_data_dir().path_join("shader_cache")
	if DirAccess.dir_exists_absolute(cache) and not DirAccess.get_directories_at(cache).is_empty():
		cfg.load(SHADER_STAMPS)        # no cache at all (deleted, a first start): every one is new
	var inc := _includes_hash()
	var out: Array = []
	for p: String in paths:
		if cfg.get_value("shaders", p, "") != _shader_stamp(p, inc):
			out.append(p)
	return out


static func _stamp_shaders(paths: Array) -> void:
	var cfg := ConfigFile.new()
	cfg.load(SHADER_STAMPS)
	var inc := _includes_hash()
	for p: String in paths:
		cfg.set_value("shaders", p, _shader_stamp(p, inc))
	cfg.save(SHADER_STAMPS)


static func _shader_stamp(path: String, inc: String) -> String:
	return (FileAccess.get_file_as_string(path) + inc + Engine.get_version_info().string
			+ RenderingServer.get_video_adapter_name() + RenderingServer.get_current_rendering_driver_name()).md5_text()


static var _inc_hash := ""


static func _includes_hash(dir := "res://") -> String:
	if dir == "res://" and _inc_hash != "":
		return _inc_hash
	var all := ""
	for f in ResourceLoader.list_directory(dir):
		if f.ends_with("/"):
			if not (f.begins_with(".") or (dir == "res://" and f in ["addons/", "tests/", "tools/"])):
				all += _includes_hash(dir + f)
		elif f.ends_with(".gdshaderinc"):
			all += FileAccess.get_file_as_string(dir + f)
	if dir == "res://":
		_inc_hash = all.md5_text()
		return _inc_hash
	return all


## Picks the next trip's vignette now and reads its painting in the background,
## so the curtain can open at once, whole, the next time it is asked for.
func _prepare_next() -> void:
	if _preparing or Pace.closing:
		return
	var pool := VIGNETTES.filter(func(n: String) -> bool: return not _last.has(n) and n != _prepared)
	if pool.is_empty():
		return
	_prepared = pool[randi() % pool.size()]
	_prepared_tex = null
	var art := "res://art/loading/%s.jpg" % _prepared
	if not ResourceLoader.exists(art):
		return
	# Asked of the engine, not loaded in a job of our own: closing the game while
	# such a job ran crashed it (the engine clears up its own loads).
	if Reads.ask(art) != OK:
		return
	_preparing = true
	while ResourceLoader.load_threaded_get_status(art) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await get_tree().process_frame
	_prepared_tex = ResourceLoader.load_threaded_get(art) as Texture2D   # always taken, or it stays queued
	_preparing = false


## Draws a whole curtain once, off screen, a moment after the game starts: the
## GPU sets up everything it draws with (shaders, blend modes, text) then, on
## the title, instead of in the first frames of the first real loading screen.
func _warm_curtain() -> void:
	var tree := get_tree()
	for i in 20:   # let the title get up first
		await tree.process_frame
	if busy:
		return
	_warm_vp = SubViewport.new()
	_warm_vp.size = Vector2i(get_viewport().get_visible_rect().size)
	_warm_vp.transparent_bg = true
	_warm_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_warm_vp)
	# one whole curtain with birds and one without; then the drawing code of every painting, small
	for n in ["floating_isles", "starfall"]:
		if busy or _warm_vp == null:
			break
		LoadingVignette.warming = true
		_build(TITLE_SCENE, {"vignette": n})
		LoadingVignette.warming = false
		_last.pop_back()   # a warm-up is not a showing
		_curtain.modulate.a = 1.0
		_curtain.reparent(_warm_vp, false)
		_progress = 0.5
		for i in 4:
			await tree.process_frame
			if _curtain == null:
				break
		_drop_warm_curtain()
	await _warm_paintings()
	if _warm_vp:
		_warm_vp.queue_free()
		_warm_vp = null


## Every painting moves by drawing code of its own: each draws one tiny square
## off screen on the title, the next trip's first, so none is new to the GPU later.
func _warm_paintings() -> void:
	var tree := get_tree()
	while _toys and _toys.is_alive():
		await tree.process_frame
	var order := [_prepared] + VIGNETTES.filter(func(n: String) -> bool: return n != _prepared)
	for n: String in order:
		if busy or Pace.closing or _warm_vp == null:
			return
		if n == "":
			continue
		var v: LoadingVignette = load(VIGNETTE_DIR + n + ".gd").new()
		var code := v.art_code()
		v.free()
		if code == "":
			continue
		var r := ColorRect.new()
		r.size = Vector2(4, 4)
		var m := ShaderMaterial.new()
		m.shader = LoadingVignette.shader_for(code)
		r.material = m
		_warm_vp.add_child(r)
		for i in 4:
			await tree.process_frame
		r.queue_free()


func _drop_warm_curtain() -> void:
	if _curtain and _warm_vp and _curtain.get_parent() == _warm_vp:
		_curtain.queue_free()
		_curtain = null
		_vignette = null


static func _compile_scripts(dir := "res://scripts/") -> Array:
	var out: Array = []
	for f in ResourceLoader.list_directory(dir):
		if f.ends_with("/"):
			out.append_array(_compile_scripts(dir + f))
		elif f.ends_with(".gd") and not Pace.closing:
			out.append(load(dir + f))
	return out


func change_scene(path: String, info: Dictionary = {}) -> void:
	if busy:
		# Someone who turns around (or dies) the moment they arrive still goes.
		# Anything the old scene asks for is dropped, and so is asking twice.
		if _arrived and path != _path:
			_next = [path, info]
		return
	var tree := get_tree()
	if not ResourceLoader.exists(path):
		push_warning("Loading: no scene at %s, loading directly" % path)
		tree.change_scene_to_file(path)
		return
	_drop_warm_curtain()
	busy = true
	_path = path
	_arrived = false
	_next = []
	_progress = 0.0
	_shown = 0.0
	_key_pressed = false
	_waiting_key = false
	var mouse_before := Input.mouse_mode
	_build(path, info)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_mouse_wanted = -1
	_hold_mouse = true
	# 1. the curtain is made whole before it shows: the old scene goes on while
	# its painting is read (at once when it was picked ahead), then it fades in
	var asked := Time.get_ticks_msec()
	while not _vignette.painting_ready() and Time.get_ticks_msec() - asked < PAINT_WAIT * 1000.0:
		await tree.process_frame
	var started := Time.get_ticks_msec()
	_t_phase = asked
	_phase("painting ready")
	var tw := create_tween()
	tw.tween_property(_curtain, "modulate:a", 1.0, FADE_IN).set_trans(Tween.TRANS_SINE)
	await tw.finished
	var old_scene := tree.current_scene
	if old_scene:
		old_scene.process_mode = Node.PROCESS_MODE_DISABLED   # freeze the world behind the curtain

	# Nobody sees the world behind the curtain: not drawing it while it is built
	# leaves the frame to the toy and to the builders.
	var unseen := OS.get_environment("LOAD_DRAW") == ""
	BigScreen.show_land(tree.root, not unseen)
	if _peek and unseen:
		_peek.start()

	_phase("curtain up")
	if _careful_left > 0:       # new shaders still compiling one by one (_warm_shaders): not beside builders
		_status_label.text = "Preparing the world's colours"
		while _careful_left > 0 and not Pace.closing:
			await tree.process_frame
	# 2. load on a thread, now that the toy is up and moving
	var packed: PackedScene = null
	if Reads.ask(path, "", true) != OK:
		push_warning("Loading: threaded load refused for %s, loading directly" % path)
	var read_quiet := 0.0      # ms of frames without progress, at most 1 s a frame (a sleeping PC is not stuck)
	var read_at := -1.0
	var read_t := Time.get_ticks_msec()
	while true:
		var prog := []
		var st := ResourceLoader.load_threaded_get_status(path, prog)
		if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			_progress = 0.8 * float(prog[0]) if prog.size() > 0 else _progress
			var now_ms := Time.get_ticks_msec()
			read_quiet += minf(now_ms - read_t, 1000.0)
			read_t = now_ms
			if _progress != read_at:
				read_at = _progress
				read_quiet = 0.0
			elif read_quiet > _stuck_ms():
				_stuck(path, "reading the scene file", null)
				_back_why = true
				path = TITLE_SCENE        # that file never comes: back to the title, the save untouched
				packed = load(TITLE_SCENE) as PackedScene
				break
		elif st == ResourceLoader.THREAD_LOAD_LOADED:
			packed = ResourceLoader.load_threaded_get(path) as PackedScene
			_progress = 0.8
			break
		else:
			push_error("Loading: could not load %s" % path)
			break
		await tree.process_frame
	if Pace.closing:   # quitting: the new place isn't put up any more
		return

	# Scripts that scenes only ask for once they are running: compiled here, on a
	# thread, and kept, so nothing has to compile in the middle of a frame.
	if not _scripts_ready:
		_start_warm()
		var warm_since := Time.get_ticks_msec()
		while _warm and _warm.is_alive() and not _scripts_ready and Time.get_ticks_msec() - warm_since < 30000:
			await tree.process_frame

	_phase("scene file read, scripts warm")
	# 3. swap the scenes and build the new one, a slice per frame
	_status = "Entering %s" % _dest_label.text if _dest_label.text != "" else "Entering"
	Pace.begin()
	if packed == null or not Pace.active:
		await tree.process_frame
		await tree.process_frame
		if packed:
			tree.change_scene_to_packed(packed)
		else:
			tree.change_scene_to_file(path)   # surfaces the real error
		await tree.process_frame
		await tree.process_frame
	else:
		await _take_down(old_scene)
		# A place that stops building (a builder waiting for something that never
		# comes) must never keep the player here: after STUCK_SEC without a single
		# piece it says in the log what it was at, is taken away and built once more,
		# and if it sticks again the player goes back to the title, the save as it was.
		var going := _going()
		for attempt in 3:
			_going(going)      # the first try took the spawn (BeyondTravel.take_spawn): the next one goes to the same gate
			var scene := packed.instantiate()
			await Pace.next("scene: instantiate")
			tree.root.add_child(scene)
			if not "is_built" in scene and scene.get_parent() == tree.root:
				tree.current_scene = scene   # the outpost says itself when it is fit to be seen
			await Pace.rest("scene: add")
			var expected := float(_pieces.get(path, 400))
			Pace.pieces = 0
			var seen := -1
			var quiet := 0.0     # ms of frames without a piece, at most 1 s a frame (a sleeping PC is not stuck)
			var t_ms := Time.get_ticks_msec()
			var stuck := false
			var warned := false
			while is_instance_valid(scene) and scene.is_inside_tree() and not _whole(scene):
				_progress = 0.12 + 0.83 * minf(Pace.pieces / expected, 1.0)
				await tree.process_frame
				var now_ms := Time.get_ticks_msec()
				quiet += minf(now_ms - t_ms, 1000.0)
				t_ms = now_ms
				if Pace.pieces != seen:
					seen = Pace.pieces
					quiet = 0.0
					warned = false
				elif not warned and quiet > _stuck_ms() / 3.0:
					warned = true      # only a line: a cold first build can be quiet this long
					push_warning("Loading: %.0f s without progress building %s. Last piece: '%s', worker jobs %d" % [
							_stuck_ms() / 3000.0, path, Pace.last, Pace.jobs])
				elif quiet > _stuck_ms():
					stuck = true
					break
			if not stuck:
				_pieces[path] = maxi(Pace.pieces, 1)
				break
			_stuck(path, "building it (attempt %d of 2)" % (attempt + 1) if attempt < 2 else "building the title", scene)
			if tree.current_scene == scene:
				tree.current_scene = null
			await _take_down(scene, true)
			Pace.begin()
			if attempt == 0:
				continue
			_back_why = true
			path = TITLE_SCENE
			packed = load(TITLE_SCENE) as PackedScene
	_arrived = true
	_progress = 0.95
	Pace.mark("curtain: whole")
	_phase("built")
	if _peek:
		await _peek.last_look()
	await Pace.shaders_compiled()   # the first 3D frame would wait for them, frozen
	BigScreen.show_land(tree.root, true)
	if _peek:
		_peek.stop()

	# 4. wait for calm: late arrivals, shaders and uploads are behind the curtain too
	# A frame is calm when it was quick and no builder put a piece up in it.
	# (Pace.waiting is not asked: a builder freed while it waited never says
	# it stopped.) After SETTLE_MAX what is left goes on in thin slices. Worker jobs still out don't hold it (they don't hold the frame either).
	# Waiting for them always ran into SETTLE_MAX: 2.5 s more on every trip.
	# A screen at 30 Hz (or a frame limit) shows a frame every 33 ms or more:
	# calm there is a little over one refresh, or no frame would ever count.
	var hz := DisplayServer.screen_get_refresh_rate()
	if Engine.max_fps > 0:
		hz = minf(hz, Engine.max_fps) if hz > 0.0 else float(Engine.max_fps)
	var smooth_ms := maxf(SMOOTH_MS, 1300.0 / hz) if hz > 0.0 else SMOOTH_MS
	# Builders still putting things up on the main thread (people, the shelves of
	# a hidden room) do hold it, at the full budget: they would land in the
	# player's first seconds otherwise.
	var smooth := 0
	var waited := Time.get_ticks_msec()
	var held := waited
	while Pace.must > 0 and Time.get_ticks_msec() - held < MUST_MAX * 1000.0 or smooth < SETTLE_FRAMES and Time.get_ticks_msec() - waited < SETTLE_MAX * 1000.0:
		if Pace.must > 0:      # the cliff of the first climb: lifting before it stands shows a black screen
			waited = Time.get_ticks_msec()
		var t := Time.get_ticks_usec()
		var p0 := Pace.pieces
		await tree.process_frame
		var calm := Time.get_ticks_usec() - t < smooth_ms * 1000.0 and Pace.pieces == p0
		smooth = smooth + 1 if calm else 0
	# What came up while settling (people far off as one mesh, FarFolk: 2 s on the
	# PC right after the lift, Dec 25) has its drawing programs queued by now: let
	# them get under way behind the curtain too. At once on a warm start.
	await Pace.shaders_compiled(8.0)
	Pace.budget = Pace.PLAY_BUDGET_USEC
	_phase("settled")
	while Time.get_ticks_msec() - started < (MIN_SHOW - FADE_OUT) * 1000.0:
		await tree.process_frame
	_progress = 1.0

	# 5. someone still playing with the toy gets to finish the move: the curtain
	# waits until they let it be for a moment (or press a key); the new place
	# holds still meanwhile. Someone who played earlier and stopped isn't kept.
	if _vignette.busy_for() < PLAY_GRACE:
		WorldHold.hold(self, true)
		_waiting_key = true
		_prompt_label.visible = true
		while not _key_pressed and _vignette.busy_for() < PLAY_GRACE:
			await tree.process_frame
		_waiting_key = false
		_prompt_label.visible = false
		WorldHold.hold(self, false)
	Pace.end()
	if Pace.physics_rested > 0:
		print("[loading] no physics step in %d frames while the workers were full" % Pace.physics_rested)
		Pace.physics_rested = 0
	_hold_mouse = false
	# the new scene may have set the mouse mode itself; otherwise restore it
	if _mouse_wanted >= 0:
		Input.mouse_mode = _mouse_wanted as Input.MouseMode
	elif path != TITLE_SCENE:
		Input.mouse_mode = mouse_before

	# 6. curtain down
	tw = create_tween()
	tw.tween_property(_curtain, "modulate:a", 0.0, FADE_OUT).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tw.finished
	_phase("curtain down")
	_curtain.queue_free()
	_curtain = null
	_vignette = null
	busy = false
	_prepare_next()
	finished.emit()
	if _back_why:
		_back_why = false
		Notices.tell("That place would not finish loading, so you are back here. Your save is as it was.", 8.0)
	if not _next.is_empty() and not busy:
		var n := _next
		_next = []
		change_scene(n[0], n[1])
		return
	# Builders still at work carry on in thin slices beside the game; once all
	# is quiet for a moment, work is no longer sliced at all.
	var quiet := 0
	var since := Time.get_ticks_msec()
	while not busy and quiet < 30 and Time.get_ticks_msec() - since < 60000:
		var p0 := Pace.pieces
		await tree.process_frame
		quiet = quiet + 1 if Pace.pieces == p0 and Pace.jobs == 0 else 0
	if not busy:
		Pace.finish()


static var _back_why := false        # the title says why the player is back there
static var _abandoned: Array = []    # stuck places a job may still be inside: never freed


## Where the player was going (BeyondTravel, Homestead, GateLocks), kept for a second try.
func _going(back: Dictionary = {}) -> Dictionary:
	if back.is_empty():
		return {"pending": BeyondTravel.pending_spawn, "last": BeyondTravel.last_spawn,
				"home": Homestead.going_home, "opened": GateLocks.just_opened}
	BeyondTravel.pending_spawn = back.pending
	BeyondTravel.last_spawn = back.last
	Homestead.going_home = back.home
	GateLocks.just_opened = back.opened
	return back


func _stuck_ms() -> float:
	var e := OS.get_environment("LOAD_STUCK_SEC")
	return (e.to_float() if e != "" else STUCK_SEC) * 1000.0


## Says in the log (godot.log) what a load that stopped moving was at.
func _stuck(path: String, at: String, scene: Node) -> void:
	var flags := ""
	if scene and is_instance_valid(scene):
		for f in [&"is_built", &"ready_to_play"]:
			if f in scene:
				flags += " %s=%s" % [f, scene.get(f)]
	push_error("Loading: STUCK %.0f s without progress while %s %s. Last piece: '%s', worker jobs %d, must %d, waiting %d%s" % [
			_stuck_ms() / 1000.0, at, path, Pace.last, Pace.jobs, Pace.must, Pace.waiting, flags])


## With Pace.record on (tests), prints how long each step of a hop took.
func _phase(what: String) -> void:
	if Pace.record:
		print("  LOAD PHASE %-32s %6d ms" % [what, Time.get_ticks_msec() - _t_phase])
	_t_phase = Time.get_ticks_msec()


## True once a scene that builds over several frames has finished.
static func _whole(scene: Node) -> bool:
	for flag in [&"is_built", &"ready_to_play"]:
		if flag in scene:
			return scene.get(flag)
	return true


## Takes the old scene away a slice at a time: thousands of nodes freed at once
## are a stall of their own.
func _take_down(old: Node, stuck := false) -> void:
	if old == null or not is_instance_valid(old):
		return
	if stuck and Pace.any_out():
		# A job that may never end could still be inside it: taken out, never freed
		# (freeing would wait for that job, and the whole game with it).
		Pace.rescuing = true
		old.get_parent().remove_child(old)
		Pace.rescuing = false
		_abandoned.append(old)
		return
	old.get_parent().remove_child(old)   # leaves the tree whole, so everyone can still say goodbye
	await Pace.next("old scene: leave")
	var todo: Array = [old]
	while not todo.is_empty():
		var n: Variant = todo.pop_back()   # may be gone already
		if not is_instance_valid(n):
			continue
		# Parents go before their children: code still waiting in a parent
		# must never wake up to children that are gone.
		if not _small(n):
			for i in range(n.get_child_count() - 1, -1, -1):
				var k: Node = n.get_child(i)
				n.remove_child(k)
				todo.append(k)
		var held_since := Time.get_ticks_msec()
		while is_instance_valid(n) and Pace.held(n):      # left while it was still building
			if stuck and Time.get_ticks_msec() - held_since > 10000:
				break      # a job that never ends: the node is left as it is, never freed under it
			await get_tree().process_frame
		if is_instance_valid(n) and not Pace.held(n):
			n.free()
		await Pace.rest("old scene: free")


static func _small(n: Node) -> bool:
	if n.get_child_count() > 12:
		return false
	for k in n.get_children():
		if k.get_child_count() > 12:
			return false
	return true


func _process(delta: float) -> void:
	if _warm and not _warm.is_alive():
		_kept.append_array(_warm.wait_to_finish())
		_warm = null
	if Pace.screen and not Pace.closing:
		Pace.guard_physics()
	else:
		Pace.physics_back()
	if _curtain == null:
		return
	if _hold_mouse and Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
		_mouse_wanted = Input.mouse_mode
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_shown = lerpf(_shown, _progress, 1.0 - exp(-delta * 3.0))
	_bar.queue_redraw()
	_live(delta)
	var said := "%s   %d%%" % [_status, roundi(clampf(_shown, 0.0, 1.0) * 100.0)]
	if _status_label.text != said:
		_status_label.text = said
	if _prompt_label.visible:
		_prompt_label.modulate.a = 0.55 + 0.45 * sin(Time.get_ticks_msec() / 1000.0 * 2.4)


func _input(e: InputEvent) -> void:
	if _curtain == null:
		return
	if Controls.heard(e):          # nobody else hears what is pressed behind the curtain
		Controls.refresh(get_tree())
	if _waiting_key:
		var pressed: bool = (e is InputEventKey and e.pressed and not e.echo) \
				or (e is InputEventJoypadButton and e.pressed) \
				or (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_RIGHT)
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and e.double_click:
			pressed = true
		if _vignette and _vignette.steered and (_plays(e) or (e is InputEventKey and e.keycode in [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN])):
			pressed = false      # played with a controller or the keyboard: these move the toy, anything else moves on
		if pressed:
			_key_pressed = true
			get_viewport().set_input_as_handled()
			return
	# a gamepad and the keyboard can play too
	if _vignette and _plays(e):
		_vignette.steer_press(e.pressed)
	elif e is InputEventJoypadButton and e.pressed and e.button_index in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]:
		_turn_tip(-1 if e.button_index == JOY_BUTTON_LEFT_SHOULDER else 1)
	elif e is InputEventKey and e.pressed and not e.echo and e.physical_keycode in [KEY_Q, KEY_E]:
		_turn_tip(-1 if e.physical_keycode == KEY_Q else 1)
	# nothing behind the curtain should react while it's up
	if not (e is InputEventMouse):
		get_viewport().set_input_as_handled()


const TIP_SECONDS := 9.0
var _tips: Array = []
var _tip_at := 0
var _tip_age := 0.0
var _tip_tween: Tween
var _hint_tween: Tween
var _pointer: Control
var _status := ""          # what is being done; the percentage is put behind it


## The toy's button without a mouse: A on a controller, Space or Enter on a keyboard.
static func _plays(e: InputEvent) -> bool:
	return (e is InputEventJoypadButton and e.button_index == JOY_BUTTON_A) \
			or (e is InputEventKey and not e.echo and e.keycode in [KEY_SPACE, KEY_ENTER])


## The stick or the arrow keys move the pointer, tips turn by themselves, and the
## hint follows what the toy says next.
func _live(delta: float) -> void:
	if _vignette == null:
		return
	delta = minf(delta, 0.1)
	var dir := Vector2(Input.get_axis(&"ui_left", &"ui_right"), Input.get_axis(&"ui_up", &"ui_down"))
	for pad in Input.get_connected_joypads():
		var s := Vector2(Input.get_joy_axis(pad, JOY_AXIS_LEFT_X), Input.get_joy_axis(pad, JOY_AXIS_LEFT_Y))
		if s.length() > maxf(dir.length(), 0.2):
			dir = s
	_vignette.steer(dir.limit_length(), delta)
	_pointer.visible = _vignette.steered
	if _pointer.visible:
		_pointer.position = _vignette._stage.get_transform() * _vignette.mouse
	_tip_age += delta
	if _tip_age > TIP_SECONDS:
		_turn_tip(1)
	if _hint_label.text != _vignette.hint and (_hint_tween == null or not _hint_tween.is_running()):
		_hint_tween = _hint_label.create_tween()
		_hint_tween.tween_property(_hint_label, "modulate:a", 0.0, 0.35)
		_hint_tween.tween_callback(func() -> void: _hint_label.text = _vignette.hint)
		_hint_tween.tween_property(_hint_label, "modulate:a", 0.95, 0.6)


## The last three words stay together, so no line is ever one word long.
static func _tied(text: String) -> String:
	var words := text.split(" ")
	if words.size() < 6:
		return text
	return " ".join(words.slice(0, -3)) + " " + "\u00a0".join(words.slice(-3))


## Tied once the keys are filled in, as the keys' own sentence may end the tip.
func _say_tip(text: String) -> void:
	Controls.say(_tip_label, text)
	_tip_label.text = _tied(_tip_label.text)


func _turn_tip(by: int) -> void:
	_tip_age = 0.0
	if _tips.size() < 2 or (_tip_tween and _tip_tween.is_running()):
		return
	_tip_at = posmod(_tip_at + by, _tips.size())
	_tip_tween = _tip_label.create_tween()
	_tip_tween.tween_property(_tip_label, "modulate:a", 0.0, 0.25)
	_tip_tween.tween_callback(func() -> void: _say_tip(_tips[_tip_at]))
	_tip_tween.tween_property(_tip_label, "modulate:a", 1.0, 0.35)


# --- building the curtain ------------------------------------------------------

func _pick(info: Dictionary) -> LoadingVignette:
	var region: StringName = info.get("region", &"")
	if region == &"" and info.has("spawn"):
		region = REGION_OF_SPAWN.get(StringName(info.spawn), &"")
	var all: Array = []
	for n in VIGNETTES:
		var path: String = VIGNETTE_DIR + n + ".gd"
		if ResourceLoader.exists(path):
			all.append(n)
	if all.is_empty():
		return null
	var pool := all.filter(func(n): return not _last.has(n))
	if pool.is_empty():
		pool = all
	var chosen: String = pool[randi() % pool.size()]
	if pool.has(_prepared):
		chosen = _prepared   # its painting is (being) read already
	if info.has("vignette") and all.has(String(info.vignette)):   # tests / previews
		_last.append(String(info.vignette))
		return load(VIGNETTE_DIR + String(info.vignette) + ".gd").new()
	if region != &"" and randf() < 0.65:
		var fitting: Array = []
		for n in pool:
			if not _tags.has(n):
				var v: LoadingVignette = load(VIGNETTE_DIR + n + ".gd").new()
				_tags[n] = v.tags
				v.free()
			if _tags[n].has(region):
				fitting.append(n)
		if not fitting.is_empty() and not fitting.has(chosen):
			chosen = fitting[randi() % fitting.size()]
	_last.append(chosen)
	while _last.size() > 4:
		_last.pop_front()
	return load(VIGNETTE_DIR + chosen + ".gd").new()


func _build(path: String, info: Dictionary) -> void:
	_curtain = Control.new()
	_curtain.set_anchors_preset(Control.PRESET_FULL_RECT)
	_curtain.modulate.a = 0.0
	_curtain.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_curtain)

	_vignette = _pick(info)
	if _vignette == null:
		_vignette = LoadingVignette.new()
	_curtain.add_child(_vignette)

	var h := _curtain.get_viewport_rect().size.y
	var s := clampf(h / 1080.0, 0.6, 2.0)

	# a band of shade along the bottom for the text
	var band := TextureRect.new()
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(0.03, 0.025, 0.05, 0.0), Color(0.03, 0.025, 0.05, 0.90)])
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	gt.width = 4
	gt.height = 64
	band.texture = gt
	band.stretch_mode = TextureRect.STRETCH_SCALE
	band.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	band.anchor_left = 0
	band.anchor_right = 1
	band.anchor_top = 1
	band.anchor_bottom = 1
	band.offset_top = -380 * s
	_curtain.add_child(band)
	# and a lighter one along the top for the hint
	var brow := band.duplicate() as TextureRect
	brow.flip_v = true
	brow.modulate.a = 0.42
	brow.anchor_top = 0
	brow.anchor_bottom = 0
	brow.offset_top = 0
	brow.offset_bottom = 260 * s
	_curtain.add_child(brow)

	var dest: String = info.get("destination", "")
	if dest == "" and info.has("spawn"):
		dest = String(BeyondTravel.SPAWNS.get(StringName(info.spawn), {}).get("title", ""))
	if dest == "":
		dest = DESTINATIONS.get(path, "")

	var left := VBoxContainer.new()
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.anchor_top = 1
	left.anchor_bottom = 1
	left.offset_left = 72 * s
	left.offset_top = -250 * s
	left.offset_bottom = -56 * s
	left.offset_right = 1100 * s
	left.alignment = BoxContainer.ALIGNMENT_END
	left.add_theme_constant_override("separation", int(4 * s))
	_curtain.add_child(left)

	var over := _label("heading", 20 * s, TitleTheme.GOLD, "TRAVELLING TO" if path != TITLE_SCENE else "RETURNING TO")
	over.add_theme_constant_override("outline_size", 0)
	left.add_child(over)
	_dest_label = _label("heading_bold", 50 * s, TitleTheme.IVORY, dest)
	left.add_child(_dest_label)
	var rule := ColorRect.new()
	rule.color = Color(TitleTheme.GOLD, 0.6)
	rule.custom_minimum_size = Vector2(220 * s, maxf(1.0, 1.5 * s))
	rule.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.add_child(rule)
	_title_label = _label("heading", 27 * s, TitleTheme.GOLD_BRIGHT, _vignette.title)
	left.add_child(_title_label)
	_lore_label = _label("italic", 26 * s, TitleTheme.IVORY, _vignette.lore)
	_lore_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lore_label.custom_minimum_size.x = 900 * s
	left.add_child(_lore_label)

	_tip_label = _label("body", 24 * s, TitleTheme.IVORY, "")
	_tips = TIPS.filter(func(t: String) -> bool: return Controls.can_say(t))
	_tips.shuffle()
	_tip_at = 0
	_tip_age = 0.0
	_tip_tween = null      # the last showing's, cut off with its label, would count as running for ever
	_say_tip(_tips[0])
	_tip_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_tip_label.anchor_left = 1
	_tip_label.anchor_right = 1
	_tip_label.anchor_top = 1
	_tip_label.anchor_bottom = 1
	_tip_label.offset_left = -720 * s
	_tip_label.offset_right = -72 * s
	_tip_label.offset_top = -230 * s
	_tip_label.offset_bottom = -116 * s
	_tip_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_curtain.add_child(_tip_label)

	_bar = Control.new()
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.anchor_left = 1
	_bar.anchor_right = 1
	_bar.anchor_top = 1
	_bar.anchor_bottom = 1
	_bar.offset_left = -720 * s
	_bar.offset_right = -72 * s
	_bar.offset_top = -108 * s
	_bar.offset_bottom = -68 * s
	_bar.draw.connect(_draw_bar.bind(s))
	_curtain.add_child(_bar)

	_status_label = _label("heading", 20 * s, TitleTheme.IVORY_DIM, "Gathering the road ahead")
	_status = "Gathering the road ahead"
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_status_label.anchor_left = 1
	_status_label.anchor_right = 1
	_status_label.anchor_top = 1
	_status_label.anchor_bottom = 1
	_status_label.offset_left = -470 * s
	_status_label.offset_right = -72 * s
	_status_label.offset_top = -66 * s
	_status_label.offset_bottom = -30 * s
	_curtain.add_child(_status_label)

	_hint_label = _label("body", 28 * s, TitleTheme.IVORY, _vignette.hint)
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hint_label.anchor_left = 1
	_hint_label.anchor_right = 1
	_hint_label.offset_left = -900 * s
	_hint_label.offset_right = -56 * s
	_hint_label.offset_top = 40 * s
	_hint_label.offset_bottom = 80 * s
	_hint_label.add_theme_constant_override("shadow_outline_size", 0)
	_hint_label.add_theme_color_override("font_outline_color", Color(0.03, 0.03, 0.06, 0.45))
	_hint_label.add_theme_constant_override("outline_size", int(5 * s))
	_hint_label.modulate.a = 0.0
	_curtain.add_child(_hint_label)
	var ht := _hint_label.create_tween()
	ht.tween_interval(1.0)
	ht.tween_property(_hint_label, "modulate:a", 0.95, 1.2)
	_hint_tween = ht

	var turn := _label("body", 20 * s, TitleTheme.IVORY_DIM, "LB and RB: more tips" if Controls.on_pad else "Q and E: more tips")
	turn.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	turn.anchor_left = 1
	turn.anchor_right = 1
	turn.anchor_top = 1
	turn.anchor_bottom = 1
	turn.offset_left = -720 * s
	turn.offset_right = -480 * s
	turn.offset_top = -66 * s
	turn.offset_bottom = -30 * s
	_curtain.add_child(turn)

	_pointer = Control.new()
	_pointer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pointer.visible = false
	var pr := _pointer
	pr.draw.connect(func() -> void:
		pr.draw_arc(Vector2.ZERO, 17.0 * s, 0.0, TAU, 40, Color(0, 0, 0, 0.45), 5.0 * s, true)
		pr.draw_arc(Vector2.ZERO, 17.0 * s, 0.0, TAU, 40, Color(1, 0.95, 0.82, 0.95), 2.2 * s, true)
		pr.draw_circle(Vector2.ZERO, 2.6 * s, Color(1, 0.95, 0.82, 0.95)))
	_curtain.add_child(pr)

	_prompt_label = _label("heading", 20 * s, TitleTheme.GOLD_BRIGHT, "READY WHEN YOU ARE.  PLAY ON, OR PRESS B" if Controls.on_pad else "READY WHEN YOU ARE.  PLAY ON, OR PRESS ANY KEY")
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_label.anchor_left = 0
	_prompt_label.anchor_right = 1
	_prompt_label.anchor_top = 1
	_prompt_label.anchor_bottom = 1
	_prompt_label.offset_top = -40 * s
	_prompt_label.offset_bottom = -12 * s
	_prompt_label.visible = false
	_curtain.add_child(_prompt_label)


func _label(kind: String, px: float, col: Color, text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", TitleTheme.font(kind))
	l.add_theme_font_size_override("font_size", int(px))
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.add_theme_constant_override("shadow_outline_size", clampi(int(px * 0.16), 2, 6))
	return l


## A thin gold thread with diamond ends, a glowing bead riding it, and a
## slowly turning compass star at the right.
func _draw_bar(s: float) -> void:
	var w := _bar.size.x - 40.0 * s
	var y := _bar.size.y * 0.5
	var gold := TitleTheme.GOLD
	var x0 := 0.0
	var x1 := w
	_bar.draw_line(Vector2(x0, y), Vector2(x1, y), Color(gold, 0.35), maxf(1.5, 2.4 * s), true)
	var xp := lerpf(x0, x1, clampf(_shown, 0.0, 1.0))
	_bar.draw_line(Vector2(x0, y), Vector2(xp, y), Color(TitleTheme.GOLD_BRIGHT, 1.0), maxf(2.0, 4.0 * s), true)
	for x in [x0, x1]:
		var d := 5.0 * s
		_bar.draw_colored_polygon(PackedVector2Array([Vector2(x, y - d), Vector2(x + d, y), Vector2(x, y + d), Vector2(x - d, y)]), Color(gold, 0.8))
	var tex := LoadingVignette.glow_texture()
	var r := 16.0 * s
	_bar.draw_texture_rect(tex, Rect2(Vector2(xp, y) - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(1.0, 0.85, 0.5, 0.9))
	# compass star
	var c := Vector2(_bar.size.x - 12.0 * s, y)
	var a := Time.get_ticks_msec() / 1000.0 * 0.8
	var pts := PackedVector2Array()
	for i in 8:
		var rad := (13.0 if i % 2 == 0 else 4.5) * s
		pts.append(c + Vector2.from_angle(a + i * PI / 4.0) * rad)
	_bar.draw_colored_polygon(pts, Color(TitleTheme.GOLD_BRIGHT, 0.9))
	_bar.draw_circle(c, 2.5 * s, TitleTheme.INK)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		LoadingScreen.quit_safely(get_tree())


static var _quitting := false
# The most the hidden game waits for builders' jobs, in milliseconds. Short, as the process ends
# itself after: every file a job writes is whole or not there (.part, then a rename; the town's
# cache counts only with its "done" mark), so a job cut off costs its work, never a broken file.
const WAIT_JOBS := 2500
const WAIT_SHADERS := 5.0    # and for the engine's slow lane, in seconds


## Closes the game. The window goes at once and the mouse is free, whatever is still to be
## done; that happens out of sight (Noah, Jan 1: the picture stood still for half a minute).
## Quits once no worker is inside a builder's job (Pace.busy()). Quitting in the
## middle of one, during a long first load, could hang the game for good. The
## frames go on meanwhile, so the jobs that wait for the main thread get their
## answers.
static func quit_safely(tree: SceneTree) -> void:
	if _quitting:
		return
	_quitting = true
	_out_of_sight(tree)
	TownAhead.stop()
	Pace.closing = true   # between two jobs, a builder would otherwise start its next one as the game shuts down
	# The two readers of the start count too: what they load can wait for a frame, and
	# _exit_tree would wait for them without giving one (closing the game in its first seconds hung).
	# So does whatever the engine still reads for us (Reads).
	var ls: LoadingScreen = tree.root.get_node_or_null("Loading")
	var at_work := func() -> bool: return Pace.busy() or (ls != null and ls._reading()) or Reads.under_way()
	var t0 := Time.get_ticks_msec()
	while at_work.call() and Time.get_ticks_msec() - t0 < WAIT_JOBS:
		await tree.process_frame
	var t1 := Time.get_ticks_msec()
	# Nothing may be left in the engine's slow lane either (shaders it still compiles): a worker that
	# finds a task there which it may not take yet is never counted as done, and the engine waits
	# for it for good (WorkerThreadPool::_handle_runlevel, 4.8). So draw no more, which would ask
	# for new ones, and leave once a task put in last has had its turn. Not for long: what is
	# left then ends with the process.
	RenderingServer.render_loop_enabled = false
	await Pace.shaders_compiled(WAIT_SHADERS)
	var t2 := Time.get_ticks_msec()
	print("[closing] waited %d ms for jobs, %d ms for shaders" % [t1 - t0, t2 - t1])
	# What the game keeps goes to disk here, and then the process ends itself: the engine's own
	# taking down of a whole town took over 10 s on the PC, and every close from the town crashed
	# (Jan 2: a timer thread of ours woke after the scripts were gone). TownAhead ends the same way.
	# The old way ran what hangs on the scene leaving; only the clock stored anything there
	# (GameClock puts the time of day into the save on tree_exiting).
	if not tree.root.find_children("*", "GameMenu", true, false).is_empty():
		var clock := tree.root.get_node_or_null(^"GameClock")
		if clock and clock.has_method("store"):
			clock.store()
		PlayerData.save()
	SaveGame.finish()
	var together := tree.root.get_node_or_null(^"Together")
	if together and together.has_method("close"):
		together.close()
	# The store of drawing programs must be whole: never ended in the middle of writing it, and
	# cut to size if the engine saved it too long (two looks, the second cuts). MainWatch cuts it
	# on its thread in play; that thread stops first, so the two never cut at once.
	MainWatch.stop()
	for i in 100:
		if not PipelineStore.being_written():
			break
		OS.delay_msec(200)
	PipelineStore.trim()
	OS.delay_msec(150)
	PipelineStore.trim()
	print("[closing] saved; the game ends here, %d ms after closing began" % (Time.get_ticks_msec() - t0))
	OS.kill(OS.get_process_id())


## The window goes, the sound stops, the mouse is let go, and nothing in the world can hurt you any more.
static func _out_of_sight(tree: SceneTree) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MINIMIZED)
	AudioServer.set_bus_mute(0, true)
	if Pace.played and not Pace.screen:
		tree.paused = true
