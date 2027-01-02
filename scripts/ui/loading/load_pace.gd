extends RefCounted
## Cuts long builds into frames while a loading screen is up, so its toy keeps
## moving. A builder writes, after each piece of work:
##
##     _build_ground()
##     await Pace.rest("town: ground")   # name of the work just done
##
## With no loading screen (tests, the editor, a scene run on its own) rest()
## never waits, so the whole build still happens in the one call, as before.
## While a screen is up it waits for the next frame once this frame's share is
## used. Every caller up the chain must `await` the builder, or it carries on
## with a half-built world.
##
## tests/load_stall_test.gd switches `record` on and names the piece behind each
## stall, so give every piece a name.

## Main-thread time per frame that all builders together may use while the
## screen is up, and once it has lifted (work still left over then goes on in
## small slices beside the game instead of all in one frame).
const BUDGET_USEC := 15000
const PLAY_BUDGET_USEC := 4000
## Once the screen has lifted, a job on a worker is waited for inside a frame for
## no longer than this: holding the game for a whole share gets nothing built.
const PLAY_WAIT_USEC := 500

static var active := false
static var screen := false      # a loading screen is up
static var budget := BUDGET_USEC
static var record := false
static var log: Array = []     # [usec, name] at the end of each piece, while recording
static var _probe := ArrayMesh.new()
static var _frame := -1
static var _t0 := 0
static var _used := 0           # what this frame's builders have taken so far
static var _debt := 0           # what they took over their share, still to be paid back
static var pieces := 0          # pieces done, for the loading bar
static var waiting := 0         # builders that still have work for later frames
static var jobs := 0            # on_worker() jobs running
static var must := 0            # what the player is about to stand on and is not there yet: the curtain waits for it
static var in_play := 0         # places going up while the game is played
## Which load this is. A builder left behind in the old land counts itself off after
## the counts above began anew, and must not take from the new land's.
static var _loads := 0
static var _out := 0            # jobs of any land truly on a worker now, for quitting
static var played := false     # a loading screen has lifted: someone is playing
static var _held := {}          # instance id -> jobs of that object now on a worker


static func begin() -> void:
	active = OS.get_environment("LOAD_PACE") != "0"   # 0: build in one go (to compare)
	screen = true
	budget = BUDGET_USEC
	_frame = -1
	waiting = 0
	must = 0
	jobs = 0
	in_play = 0
	_loads += 1


## The screen is lifting: leftover work keeps being sliced, more thinly.
static func end() -> void:
	screen = false
	budget = PLAY_BUDGET_USEC
	played = OS.get_environment("LOAD_PACE") != "0"


## Nobody is building any more: rest() stops waiting altogether.
static func finish() -> void:
	screen = false
	active = in_play > 0


## Building while the game is being played (a place that goes up when the player
## comes near): between build_in_play() and built_in_play() rest() slices the
## work as it does behind a loading screen, only thinner. Call the second one
## in every case, also when the builder leaves the tree half way.
static func build_in_play() -> void:
	in_play += 1
	if not active and OS.get_environment("LOAD_PACE") != "0":
		active = true
		budget = PLAY_BUDGET_USEC
		_frame = -1


static func built_in_play() -> void:
	in_play = maxi(in_play - 1, 0)
	if in_play == 0 and not screen and waiting == 0:
		active = false


## The signal to hang scene plug-ins on: a scene that builds over several
## frames says `built` when it is whole, any other scene is whole when ready.
static func done_signal(scene: Node) -> Signal:
	return Signal(scene, &"built") if scene.has_signal(&"built") else scene.ready


static var last := ""           # the last piece named, for FrameLog's stall lines


static func mark(name: String) -> void:
	pieces += 1
	if name != "":
		last = name
	if record:
		log.append([Time.get_ticks_usec(), name])


## Tests only: LOAD_HANG_AT=<piece name> makes that piece never end (once, or
## every time with LOAD_HANG_ALWAYS=1), to prove the loading screen gets out of it.
static var _hang := OS.get_environment("LOAD_HANG_AT")


static func _hang_here() -> void:
	print("LOAD HANG: '%s' hangs on purpose" % _hang)
	if OS.get_environment("LOAD_HANG_ALWAYS") == "":
		_hang = ""
	while true:
		await (Engine.get_main_loop() as SceneTree).process_frame


## True once this frame's share is used up. While the game is played a piece that
## took longer than the share is paid back: the next frames build nothing until
## the builders are down to their share again (a 20 ms piece used to be followed
## by a full share in every frame after it, 7.7 ms a frame on the PC, not 4).
static func over() -> bool:
	var f := Engine.get_process_frames()
	var now := Time.get_ticks_usec()
	if f != _frame:
		_debt = 0 if screen or _frame < 0 else clampi(_debt + _used - budget * (f - _frame), 0, budget * 10)
		_used = 0
		_frame = f
		_t0 = now
	if _debt > 0:
		return true
	_used = now - _t0
	return _used > budget


## True once a worker's job has been waited for long enough in this frame.
static func _waited_enough(since: int, pump: bool) -> bool:
	return over() or (not screen and not pump and Time.get_ticks_usec() - since > PLAY_WAIT_USEC)


static func rest(name: String = "") -> void:
	if OS.get_thread_caller_id() != OS.get_main_thread_id():
		return   # work already on a worker (a castle being drawn) has no frames to give
	mark(name)
	if _hang != "" and name == _hang:
		await _hang_here()
	if closing:   # quitting: nothing more is built
		await _park()
	if not active:
		return
	waiting += 1
	var load_now := _loads
	while active and over():
		await (Engine.get_main_loop() as SceneTree).process_frame
	if load_now == _loads:
		waiting -= 1


## Like rest(), but always lets a frame go by while a screen is up: for work
## that leaves more for the end of the frame (a character dresses itself then).
static func next(name: String = "") -> void:
	if OS.get_thread_caller_id() != OS.get_main_thread_id():
		return
	mark(name)
	if closing:   # quitting: nothing more is built
		await _park()
	if not active:
		return
	waiting += 1
	var load_now := _loads
	await (Engine.get_main_loop() as SceneTree).process_frame
	while active and over():
		await (Engine.get_main_loop() as SceneTree).process_frame
	if load_now == _loads:
		waiting -= 1


## Returns when the screen starts to lift (at once if there is none): for
## openings the player should see from the first second.
static func lifted() -> void:
	while screen:
		await (Engine.get_main_loop() as SceneTree).process_frame


## Returns once the shaders that are compiling now are under way. Loading a
## shader only queues its compiling on the worker threads (high priority); the
## first frame that draws with it then waits for it on the main thread. On the
## first start after an update that is hundreds of shaders: a 34 s freeze on the
## PC when the town was first drawn under the loading screen. A low-priority
## task only starts once every high-priority task queued before it has, so
## waiting for one, a frame at a time, keeps the screen moving meanwhile.
static func shaders_compiled(most_sec := 60.0) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var id := WorkerThreadPool.add_task(func() -> void: pass, false, "shader queue probe")
	var since := Time.get_ticks_msec()
	while not WorkerThreadPool.is_task_completed(id) and Time.get_ticks_msec() - since < most_sec * 1000.0:
		await tree.process_frame
	# Out of time: not waited for here (that would hold the main thread, and the
	# loading screen with it, until the whole queue is through); collected later.
	_late.append(id)
	for i in range(_late.size() - 1, -1, -1):
		if WorkerThreadPool.is_task_completed(_late[i]):
			WorkerThreadPool.wait_for_task_completion(_late[i])
			_late.remove_at(i)
	if record and Time.get_ticks_msec() - since > 50:
		print("    waited %d ms for shaders to compile" % (Time.get_ticks_msec() - since))


## Behind a loading screen no physics step is taken while the workers are full. Jolt
## puts its jobs on the same workers; when all of them compile drawing programs (the
## first trip after an update), main waited in Jolt's CreateJob until one was free:
## the loading screen stood still for 3.5 to 5 s at a time (PC, Jan 2). A small job sent
## each frame tells: not through by the next frame, the workers are full.
static var _physics_probe := -1
static var physics_rested := 0     # frames without a physics step, since the start
static func guard_physics() -> void:
	if _physics_probe != -1 and not task_done(_physics_probe):
		if not _physics_off:
			_physics_off = true
			PhysicsServer3D.set_active(false)
		physics_rested += 1
		return
	if _physics_probe != -1:
		task_wait(_physics_probe)
	_physics_probe = add_task(func() -> void: pass, true, "physics guard probe")
	physics_back()


static var _physics_off := false
## Physics as always: called whenever no loading screen is up.
static func physics_back() -> void:
	if _physics_off:
		_physics_off = false
		PhysicsServer3D.set_active(true)


## WorkerThreadPool.add_task with a "done" of its own: the pool's is_task_completed()
## can say "no" for ever (see on_worker), and a loading screen waiting on that never
## lifts (Noah, Dec 30: 20 minutes on the way beyond). Use with task_done/task_wait.
static var _flags := {}
## Each job's own Callable, until after it was waited for. The pool destroys its copy
## with its lock held. When that was the last one, a mesh bound to it (far_folk.gd) died
## there and asked for the renderer's lock, which a worker compiling a pipeline held
## while it asked for the pool's: the town's loading screen stood still for good, one
## first start in ten (Jan 2, tests/pool_lock_test.gd). Nothing may die in there.
static var _kept := {}


static func add_task(action: Callable, high := false, description := "") -> int:
	var done := [false]
	var id := WorkerThreadPool.add_task(func() -> void:
		action.call()
		done[0] = true, high, description)
	_flags[id] = done
	_kept[id] = action
	return id


static func task_done(id: int) -> bool:
	if _flags.has(id):
		return _flags[id][0]
	return WorkerThreadPool.is_task_completed(id)


## Waits (holding the thread) until the job is through, like wait_for_task_completion.
## What is still out, for the last lines of the log (a crash while closing: Jan 2).
static func out_now() -> String:
	var tasks := 0
	for d: Array in _flags.values():
		if not d[0]:
			tasks += 1
	return "jobs %d, held %d, tasks %d, late probes %d" % [jobs, _held.size(), tasks, _late.size()]


## True while any job of ours is still out (on_worker or add_task).
static func any_out() -> bool:
	if jobs > 0 or not _held.is_empty():
		return true
	for d: Array in _flags.values():
		if not d[0]:
			return true
	return false


static var rescuing := false     # LoadingScreen takes a stuck place away: nobody waits on a job now


static func task_wait(id: int) -> void:
	var done: Array = _flags.get(id, [])
	if rescuing and not done.is_empty() and not done[0]:
		return      # it may never end; the place it works in is never freed
	while not done.is_empty() and not done[0]:
		OS.delay_usec(100)
	WorkerThreadPool.wait_for_task_completion(id)   # at most a moment; one "Invalid Task ID" line if the id is gone
	_flags.erase(id)
	_kept.erase(id)      # only now: see _kept


## Runs pure data work on a worker and waits for it without holding the frame.
## `job` must not touch nodes, the scene tree, or data the main thread uses.
## pump: the job reads meshes back (saving them, say). Each read waits until the
## main thread next talks to the renderer, so talk to it while there is time left.
## Not for several jobs side by side that load files which share other files: they
## can wait for each other for good (tests/lost_job_test.gd). Use a Thread.
## With nobody building the job runs at once, right here, but never in front of a
## player: a late one (the plan of the rim's trees) held the picture for 10 seconds.
## owner_id: the object the job works inside, when that is not the job's own
## (a job wrapped in another one); it is held() until the job is done.
static func on_worker(job: Callable, name: String = "", pump := false, owner_id := 0) -> void:
	if closing:   # quitting: start nothing new, the caller stays parked (LoadingScreen.quit_safely)
		await _park()
		return
	if not active and played:
		build_in_play()
		await on_worker(job, name, pump, owner_id if owner_id != 0 else job.get_object_id())
		built_in_play()
		return
	if not active:
		job.call()
		mark(name)
		return
	# The job says itself when it is done. The pool's own answer can't be trusted for
	# a job that loads a file with other files in it: Godot 4.8 may note this job as
	# the one that loaded those, and another thread letting go of one of them then
	# forgets the job's id. is_task_completed() says "no" for ever after, and whoever
	# waits never goes on (tests/lost_job_test.gd).
	var done := [false]
	var id := WorkerThreadPool.add_task(func() -> void:
		job.call()
		done[0] = true, true, name)
	var started := Time.get_ticks_msec()
	var tree := Engine.get_main_loop() as SceneTree
	var whose := owner_id if owner_id != 0 else job.get_object_id()
	_held[whose] = int(_held.get(whose, 0)) + 1
	waiting += 1
	var load_now := _loads
	jobs += 1
	_out += 1
	while not done[0]:
		# Most jobs take a few ms: while this frame's share lasts, wait for it
		# here instead of a whole frame (hundreds of small jobs on the way
		# beyond each cost a frame, seconds in all).
		var here := Time.get_ticks_usec()
		while not done[0] and not _waited_enough(here, pump):
			if pump:
				RenderingServer.mesh_get_surface_count(_probe.get_rid())   # any question will do
			else:
				OS.delay_usec(100)
		if done[0]:
			break
		await tree.process_frame
	WorkerThreadPool.wait_for_task_completion(id)   # at most a moment; one "Invalid Task ID" line if the id is gone
	_held[whose] -= 1
	if _held[whose] <= 0:
		_held.erase(whose)
	_out -= 1
	if load_now == _loads:
		waiting -= 1
		jobs -= 1
	if record:
		print("    worker job %-36s %6d ms" % [name, Time.get_ticks_msec() - started])
	mark(name)



## Like on_worker(), for `count` jobs side by side on crew() workers: job(i) for
## each i. For a run of independent jobs that were waited for one after another
## (on a cold town build the loading screen waited about 50 s for them that way).
static func on_workers(job: Callable, count: int, name: String = "", pump := false, owner_id := 0) -> void:
	if closing:   # quitting: start nothing new, the caller stays parked (LoadingScreen.quit_safely)
		await _park()
		return
	if count <= 0:
		return
	if not active and played:
		build_in_play()
		await on_workers(job, count, name, pump, owner_id if owner_id != 0 else job.get_object_id())
		built_in_play()
		return
	if not active:
		for i in count:
			job.call(i)
		mark(name)
		return
	var left := [count]   # each job counts itself off (see on_worker on the pool's own answer)
	var lock := Mutex.new()
	var work := primed(job, count, name)
	var id := WorkerThreadPool.add_group_task(func(i: int) -> void:
		work.call(i)
		lock.lock()
		left[0] -= 1
		lock.unlock(), count, crew(), true, name)
	var started := Time.get_ticks_msec()
	var tree := Engine.get_main_loop() as SceneTree
	var whose := owner_id if owner_id != 0 else job.get_object_id()
	_held[whose] = int(_held.get(whose, 0)) + 1
	waiting += 1
	var load_now := _loads
	jobs += 1
	_out += 1
	while left[0] > 0:
		var here := Time.get_ticks_usec()
		while left[0] > 0 and not _waited_enough(here, pump):
			if pump:
				RenderingServer.mesh_get_surface_count(_probe.get_rid())
			else:
				OS.delay_usec(100)
		if left[0] <= 0:
			break
		await tree.process_frame
	WorkerThreadPool.wait_for_group_task_completion(id)
	_held[whose] -= 1
	if _held[whose] <= 0:
		_held.erase(whose)
	_out -= 1
	if load_now == _loads:
		waiting -= 1
		jobs -= 1
	if record:
		print("    worker job %-36s %6d ms (%d side by side)" % [name, Time.get_ticks_msec() - started, count])
	mark(name)


## Where cached() keeps the answer for this fingerprint, and keeping one there
## by hand (for a job started early on a worker of its own, cobbles.gd).
static func cache_path(what: String, fingerprint: Variant) -> String:
	return "%s/%s_%08x.bin" % [CACHE_DIR, what, hash(var_to_bytes(fingerprint)) & 0xffffffff]


static func cache_store(what: String, fingerprint: Variant, value: Variant) -> void:
	if OS.get_environment("LOAD_CACHE") == "0":
		return
	var path := cache_path(what, fingerprint)
	DirAccess.make_dir_recursive_absolute(CACHE_DIR)
	for f in DirAccess.get_files_at(CACHE_DIR):
		if f.begins_with(what + "_") and CACHE_DIR + "/" + f != path:
			DirAccess.remove_absolute(CACHE_DIR + "/" + f)
	var fa := FileAccess.open(path + ".part", FileAccess.WRITE)
	if fa:
		fa.store_buffer(var_to_bytes(value))
		fa.close()
		DirAccess.rename_absolute(path + ".part", path)      # whole, or not there


## A job of its own on a worker that no one awaits (started early, read later),
## counted so that quitting can wait for it (busy()).
static func background(job: Callable, name: String = "") -> void:
	if closing:   # quitting: start nothing new
		return
	_bg_lock.lock()
	_bg += 1
	_bg_lock.unlock()
	WorkerThreadPool.add_task(func() -> void:
		job.call()
		_bg_lock.lock()
		_bg -= 1
		_bg_lock.unlock(), true, name)   # high: a low one would hold up shaders_compiled()


## The same for `count` jobs side by side on crew() workers: job(i) for each i.
static func background_group(job: Callable, count: int, name: String = "") -> void:
	if closing:   # quitting: start nothing new
		return
	if count <= 0:
		return
	var left := [count]
	_bg_lock.lock()
	_bg += 1
	_bg_lock.unlock()
	var work := primed(job, count, name)
	WorkerThreadPool.add_group_task(func(i: int) -> void:
		work.call(i)
		_bg_lock.lock()
		left[0] -= 1
		if left[0] == 0:
			_bg -= 1
		_bg_lock.unlock(), count, crew(), true, name)


static var _bg := 0
static var _late: Array[int] = []   # queue probes shaders_compiled() ran out of time for
## Set by LoadingScreen.quit_safely(): no worker job starts any more.
static var closing := false


static func _park() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	while true:
		await tree.process_frame
static var _bg_lock := Mutex.new()


## True while a worker is inside a job of a builder's. Quitting then can hang the
## game for good (the job may be waiting for the main thread, which is shutting
## down): LoadingScreen.quit_safely() waits for a moment when this is false.
static func busy() -> bool:
	return jobs > 0 or _out > 0 or _bg > 0


## For add_group_task(): `job` as it is, but the first time in a start that this kind
## of job runs, one piece (from the middle) runs alone and the others wait for it.
## Godot 4.8 notes in a script's own code which function an operator between values
## without a type needs (==, <, +), the first time it is run, and says "noted" before
## the address is written (gdscript_vm.cpp, OPCODE_OPERATOR). Workers that ran such a
## line for the first time at the same moment called half an address: the crash on the
## way beyond, Jan 2. Typed values don't have this; give them a type where you can.
static func primed(job: Callable, count: int, name: String) -> Callable:
	var kind := "%s/%s" % [name, job.get_method()]
	_gates_lock.lock()
	var gate: Array = _gates.get_or_add(kind, [Mutex.new(), false])
	_gates_lock.unlock()
	var lock: Mutex = gate[0]
	lock.lock()
	var open: bool = gate[1]
	lock.unlock()
	if open or count < 2:
		return job
	return func(i: int) -> void:
		var at: int = (i + count / 2) % count
		lock.lock()
		var first: bool = not gate[1]
		if first:
			job.call(at)
			gate[1] = true
		lock.unlock()
		if not first:
			job.call(at)


static var _gates := {}      # kind of job -> [its lock, has one piece run]
static var _gates_lock := Mutex.new()


## How many workers a group job may take, for add_group_task()'s third argument.
## Never all of them (-1): Godot also sorts out what is in view on the workers, so
## the picture stands still until the job is done (tests/crew_test.gd). In play a
## third of them, the rest is needed for the game.
static var crew_most := 0      # town_ahead.gd: fewer while somebody looks at the title

static func crew() -> int:
	var all := OS.get_processor_count()
	var most := maxi(all - 2 if screen else all / 3, 1)
	return mini(most, crew_most) if crew_most > 0 else most


## True while a worker is inside one of this object's methods: freeing it now
## would pull the ground from under that thread.
static func held(who: Object) -> bool:
	return _held.has(who.get_instance_id())


## Like on_worker(), for a pure job whose answer depends only on what is in
## `fingerprint`: the answer is kept in user://cache/built/<what>_<hash>.bin
## and later loads read it back instead of working it out again (the old file
## of the same `what` goes). Put everything that shapes the answer into the
## fingerprint (input data, sample values, a version number), or a stale answer
## comes back. The answer must be plain data (arrays, packed arrays, dictionaries).
## LOAD_CACHE=0 in the environment skips the cache (to time a cold build).
static func cached(what: String, fingerprint: Variant, job: Callable, name: String = "") -> Variant:
	var file := "%s_%08x.bin" % [what, hash(var_to_bytes(fingerprint)) & 0xffffffff]
	var path := CACHE_DIR + "/" + file
	var use := OS.get_environment("LOAD_CACHE") != "0"
	var out: Array = [null]
	if use and FileAccess.file_exists(path):
		await on_worker(func() -> void:
			var bytes := FileAccess.get_file_as_bytes(path)
			if bytes.size() > 0:
				out[0] = bytes_to_var(bytes), name + " (cached)")
		if out[0] != null:
			return out[0]
	await on_worker(func() -> void:
		out[0] = job.call()
		if not use:
			return
		DirAccess.make_dir_recursive_absolute(CACHE_DIR)
		for f in DirAccess.get_files_at(CACHE_DIR):
			if f.begins_with(what + "_") and f != file:
				DirAccess.remove_absolute(CACHE_DIR + "/" + f)
		var fa := FileAccess.open(path + ".part", FileAccess.WRITE)
		if fa:
			fa.store_buffer(var_to_bytes(out[0]))
			fa.close()
			DirAccess.rename_absolute(path + ".part", path), name, false, job.get_object_id())   # whole, or not there
	return out[0]


const CACHE_DIR := "user://cache/built"
