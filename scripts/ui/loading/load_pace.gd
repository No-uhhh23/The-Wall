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

## Main-thread time per frame that all builders together may use.
const BUDGET_USEC := 15000

static var active := false
static var record := false
static var log: Array = []     # [usec, name] at the end of each piece, while recording
static var _probe := ArrayMesh.new()
static var _frame := -1
static var _t0 := 0
static var pieces := 0          # pieces done, for the loading bar
static var waiting := 0         # builders that still have work for later frames


static func begin() -> void:
	active = OS.get_environment("LOAD_PACE") != "0"   # 0: build in one go (to compare)
	_frame = -1
	waiting = 0


static func end() -> void:
	active = false


## The signal to hang scene plug-ins on: a scene that builds over several
## frames says `built` when it is whole, any other scene is whole when ready.
static func done_signal(scene: Node) -> Signal:
	return Signal(scene, &"built") if scene.has_signal(&"built") else scene.ready


static func mark(name: String) -> void:
	pieces += 1
	if record:
		log.append([Time.get_ticks_usec(), name])


## True once this frame's share is used up.
static func over() -> bool:
	var f := Engine.get_process_frames()
	var now := Time.get_ticks_usec()
	if f != _frame:
		_frame = f
		_t0 = now
	return now - _t0 > BUDGET_USEC


static func rest(name: String = "") -> void:
	mark(name)
	if not active:
		return
	waiting += 1
	while active and over():
		await (Engine.get_main_loop() as SceneTree).process_frame
	waiting -= 1


## Like rest(), but always lets a frame go by while a screen is up: for work
## that leaves more for the end of the frame (a character dresses itself then).
static func next(name: String = "") -> void:
	mark(name)
	if not active:
		return
	waiting += 1
	await (Engine.get_main_loop() as SceneTree).process_frame
	while active and over():
		await (Engine.get_main_loop() as SceneTree).process_frame
	waiting -= 1


## Returns when the screen starts to lift (at once if there is none): for
## openings the player should see from the first second.
static func lifted() -> void:
	while active:
		await (Engine.get_main_loop() as SceneTree).process_frame


## Runs pure data work on a worker and waits for it without holding the frame.
## `job` must not touch nodes, the scene tree, or data the main thread uses.
## pump: the job reads meshes back (saving them, say). Each read waits until the
## main thread next talks to the renderer, so talk to it while there is time left.
static func on_worker(job: Callable, name: String = "", pump := false) -> void:
	if not active:
		job.call()
		mark(name)
		return
	var id := WorkerThreadPool.add_task(job, true, name)
	var tree := Engine.get_main_loop() as SceneTree
	waiting += 1
	while not WorkerThreadPool.is_task_completed(id):
		while pump and not over() and not WorkerThreadPool.is_task_completed(id):
			RenderingServer.mesh_get_surface_count(_probe.get_rid())   # any question will do
		await tree.process_frame
	WorkerThreadPool.wait_for_task_completion(id)
	waiting -= 1
	mark(name)
