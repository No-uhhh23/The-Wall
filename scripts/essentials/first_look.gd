class_name FirstLook
extends Node
## The first thing of a new kind stays unseen until the graphics card is ready for it.
##
## A mesh with a new shader (or a new form of mesh under a known one) needs drawing
## programs (pipelines) of its own. Shown at once, the frame waits for them: up to 1.5 s
## on Noah's PC (tests/first_draw.gd, Dec 23), as at the wonders near Thornwatch. In the
## tree but hidden they are made beside the game: with Vulkan the longest frame was 7 ms
## meanwhile and 6 ms on showing it after 3 s.
##
## So everything drawn in 3D is looked at once, just before its first frame. If its
## kind is new, and it is far off or out of the picture, the renderer keeps it back
## for HOLD seconds, and until the programs asked for by then are made: on the first start
## after an update hundreds may be waiting their turn. The node itself is not touched: `visible` stays as its owner set
## it, and an owner who shows or hides it meanwhile simply has his way.
## Never held back: anything behind a loading screen (it only gets noted), near and in
## the picture, alive, in the air or part of a fight, very large, or in a menu's own view.
## Tests: -- --no-first-look switches it off, -- --first-look-debug prints what it keeps back.

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const HOLD := 3.0            # Vulkan on the PC: after 1.5 s still up to 0.67 s to wait, after 3 s nothing
const APART := 0.5           # several new kinds at once are made one after the other
const LONGEST := 8.0
const FAST := 80.0           # m/s: nothing the player rides or falls comes nearer faster
const ASK_AT_MOST := 0.5     # seconds between two looks at a held thing, at the most
const SHOW_PER_FRAME := 300  # held things out of sight shown at most this many a frame, once ready
const SETTLE := 1.0          # the last programs asked for have been begun: this long to be finished
const MOST := 30.0           # whatever the queue says
const NEAR := 25.0           # nearer than this it must not come late if you are looking
const BESIDE := 8.0          # and this near never, wherever you look
const LARGE := 200.0         # one mesh, not a field of many
const MANY := 2000           # a field of more than that is not looked through, near is near

var debug := false
var _new: Array[GeometryInstance3D] = []
var _noted: Array[GeometryInstance3D] = []      # came behind a loading screen
var _to_keep: Array[GeometryInstance3D] = []    # their materials are still to be shown to KeptLooks
var _known := {}             # every kind seen so far
var _pairs := {}             # Vector4i of ids -> kinds, so the same mesh is not looked at twice
var _held: Array = []        # [node, its kinds, second it was last looked at]
var _making := {}            # kind -> [second from which it may be seen, second it came], until its programs are made
var _probe := -1             # a task that starts when all programs asked for before it have been begun
var _probe_from := 0.0
var _probe_done := 0.0       # when it had started
var _made_to := -1.0         # programs asked for before this second are made
var _eye_was := Vector3.ZERO  # the camera last frame, to see a jump
var _showed := ""            # what was shown for the first time in the last frame
var _frame_from := 0
var _last := 0.0
var _screen := false
var longest := 0             # usec
static var _switches: PackedStringArray = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var args := OS.get_cmdline_user_args()
	debug = "--first-look-debug" in args
	KeptLooks.debug = "--kept-looks-debug" in args
	if DisplayServer.get_name() != "headless" or KeptLooks.debug:
		get_tree().node_added.connect(func(n: Node) -> void:
			if n is GeometryInstance3D:
				_to_keep.append(n))
		get_tree().process_frame.connect(_keep_looks)
	if "--no-first-look" in args or (DisplayServer.get_name() == "headless" and not debug):
		return
	get_tree().node_added.connect(func(n: Node) -> void:
		if n is GeometryInstance3D:
			(_noted if Pace.screen else _new).append(n))
	if DisplayServer.get_name() == "headless":
		get_tree().process_frame.connect(_before_draw)      # nothing is drawn there, the list still tells
	else:
		RenderingServer.frame_pre_draw.connect(_before_draw)


## One of every kind of material stays alive (KeptLooks). Newest first, because a spark is soon gone.
func _keep_looks() -> void:
	var from := Time.get_ticks_usec()
	while not _to_keep.is_empty() and Time.get_ticks_usec() - from < 500:
		var g: Variant = _to_keep.pop_back()
		if is_instance_valid(g):
			KeptLooks.see(g)
	if Pace.screen and Engine.get_process_frames() % 12 == 0:
		KeptLooks.ready_text(self)


## How many things are being kept back now.
func holding() -> int:
	return _held.size()


func _before_draw() -> void:
	var from := Time.get_ticks_usec()
	_look()
	longest = maxi(longest, Time.get_ticks_usec() - from)
	if debug and Engine.get_process_frames() % 1200 == 0:
		print("FIRST LOOK longest look %.2f ms, %d kinds, %d meshes" % [longest / 1000.0, _known.size(), _pairs.size()])
		longest = 0


## True once the programs of this kind are ready.
func _made(kind: String, now: float) -> bool:
	if not _making.has(kind):
		return true
	var m: Array = _making[kind]
	if now < float(m[0]) or (float(m[1]) >= _made_to and now < float(m[1]) + MOST):
		return false
	_making.erase(kind)
	return true


## Pipelines are made on the worker threads, ahead of every low-priority task: such a
## task starting says that all those asked for before it have been begun (Pace.shaders_compiled).
func _ask_queue(now: float) -> void:
	if _probe >= 0:
		if not WorkerThreadPool.is_task_completed(_probe):
			_probe_done = now
		elif now >= _probe_done + SETTLE:
			WorkerThreadPool.wait_for_task_completion(_probe)
			_probe = -1
			_made_to = _probe_from
			for kind: String in _making.keys():      # also those nobody waits for any more
				_made(kind, now)
	if _probe < 0 and not _making.is_empty():
		_probe_from = now
		_probe_done = now
		_probe = WorkerThreadPool.add_task(func() -> void: pass, false, "first look: queue probe")


## Says in the log which new things a long frame was waiting for.
func _tell_long_frame() -> void:
	var t := Time.get_ticks_msec()
	if _showed != "" and t - _frame_from > 400 and not Pace.screen:
		print("[first look] %d ms, the first frame with: %s" % [t - _frame_from, _showed if OS.is_stdout_verbose() else _showed.left(500)])
	_frame_from = t
	_showed = ""


func _look() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	_tell_long_frame()
	_ask_queue(now)
	if Pace.screen != _screen:
		_screen = Pace.screen
		if _screen:
			_pairs.clear()       # some 4,000 meshes a trip; their kinds stay known
	var cam := get_viewport().get_camera_3d()
	if not _held.is_empty():
		var still := []
		var shown := 0
		var jumped := cam != null and cam.global_position.distance_to(_eye_was) > 20.0   # a teleport: ask everything again
		if cam != null:
			_eye_was = cam.global_position
		for h: Array in _held:
			if now < float(h[3]) and not jumped and cam != null:
				still.append(h)
				continue
			if not is_instance_valid(h[0]) or not h[0].is_inside_tree():
				continue
			var waits := false
			for kind: String in h[1]:
				waits = not _made(kind, now) or waits
			# Far things can't come near in a moment: asked again only once they might have
			# (10,968 asked every frame cost 26-35 ms a frame, Jan 1).
			var must_ask := waits or shown >= SHOW_PER_FRAME
			if must_ask and cam != null and not jumped and now < float(h[3]):
				still.append(h)
			elif must_ask and (cam == null or not _in_sight(h[0], cam)):
				if waits:
					h[2] = now
				if cam != null:
					h[3] = _next_ask(h[0], cam, now)
				still.append(h)      # ready ones past the count: not all at once, 10,968 in one frame took 1.9 s on the PC
			else:
				shown += 1
				if shown <= 12:
					_showed += "%s (%s), " % [h[0].name, h[1][0].get_file()]
				RenderingServer.instance_set_visible(h[0].get_instance(), h[0].is_visible_in_tree())
		_held = still
	# Behind a loading screen thousands come at once: only note their kinds, a little each frame.
	var from := Time.get_ticks_usec()
	while not _noted.is_empty() and Time.get_ticks_usec() - from < 700:
		var g: Variant = _noted.pop_back()
		if is_instance_valid(g):
			for kind: String in _kinds_of(g):
				_known[kind] = true
	if _new.is_empty():
		return
	for n: Variant in _new:
		if not is_instance_valid(n) or not n.is_inside_tree():
			continue
		var g: GeometryInstance3D = n
		var waits: Array[String] = []
		for kind: String in _kinds_of(g):
			if not _known.has(kind):
				_known[kind] = true
				if cam != null:
					_last = clampf(_last + APART, now + HOLD, now + LONGEST)
					_making[kind] = [_last, now]
			if not _made(kind, now):
				waits.append(kind)
		if waits.is_empty():
			continue
		if _may_wait(g, cam):
			RenderingServer.instance_set_visible(g.get_instance(), false)
			_held.append([g, waits, now, _next_ask(g, cam, now)])
			if debug:
				print("FIRST LOOK keeps back %s for %.1f s or more: %s" % [g.get_path(), float(_making[waits[0]][0]) - now, waits])
		else:
			_showed += "%s (%s, at once), " % [g.name, waits[0].get_file()]
	_new.clear()


func _may_wait(g: GeometryInstance3D, cam: Camera3D) -> bool:
	if cam == null or g.get_viewport() != cam.get_viewport():
		return false
	if _in_sight(g, cam):
		return false
	if not g is MultiMeshInstance3D and (g.global_transform * g.get_aabb()).size.length() > LARGE:
		return false
	if g.material_override is ShaderMaterial and g.material_override.shader and "/fx_" in g.material_override.shader.resource_path:
		return false                 # a spell or a warning on the ground must never come late
	var up := g.get_parent()
	while up:
		if up is CharacterBody3D or up is Area3D or up is RigidBody3D or up is Projectile or up is MobProjectile or up is MobSpawner:
			return false
		up = up.get_parent()
	return true


## When a held thing could first be near enough to matter, at FAST m/s (a mount at full tilt is ~54).
static func _next_ask(g: GeometryInstance3D, cam: Camera3D, now: float) -> float:
	var box := g.global_transform * g.get_aabb()
	var eye := cam.global_position
	var away := eye.distance_to(eye.clamp(box.position, box.end))
	return now + clampf((away - NEAR) / FAST, 0.0, ASK_AT_MOST) * randf_range(0.5, 1.0)


## So near that it must be there, whether its programs are ready or not. Asked again every
## frame while it waits: a fast mount or a jump must not meet a hole.
static func _in_sight(g: GeometryInstance3D, cam: Camera3D) -> bool:
	if g is MultiMeshInstance3D and (g.multimesh == null or g.multimesh.mesh == null):
		return true                  # its owner emptied it while it waited: nothing left to wait for
	var box := g.global_transform * g.get_aabb()
	if g is MultiMeshInstance3D:
		return _one_in_sight(g, box, cam)
	var mid := box.get_center()
	var away := mid.distance_to(cam.global_position) - box.size.length() * 0.5
	return away < BESIDE or (away < NEAR and cam.is_position_in_frustum(mid))


## A field of stones may be 500 m wide with nothing near you, so each of them is asked, but only
## once the field's own box is near.
static func _one_in_sight(g: MultiMeshInstance3D, box: AABB, cam: Camera3D) -> bool:
	var eye := cam.global_position
	if eye.distance_to(eye.clamp(box.position, box.end)) > NEAR:
		return false
	var mm := g.multimesh
	var many := mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
	if many > MANY:
		return true
	var one := mm.mesh.get_aabb()
	for i in many:
		var at := g.global_transform * mm.get_instance_transform(i)
		var mid := at * one.get_center()
		var away := mid.distance_to(eye) - (at.basis.get_scale() * one.size).length() * 0.5
		if away < BESIDE or (away < NEAR and cam.is_position_in_frustum(mid)):
			return true
	return false


## What decides which drawing programs a thing needs, for each of its surfaces:
## the shader, the form of the mesh, and whether it is one of many.
func _kinds_of(g: GeometryInstance3D) -> PackedStringArray:
	var mesh: Mesh = null
	var how := "mesh"
	if g is MeshInstance3D:
		mesh = g.mesh
	elif g is MultiMeshInstance3D:
		if g.multimesh == null:
			return []
		mesh = g.multimesh.mesh
		how = "multi%d%d" % [int(g.multimesh.use_colors), int(g.multimesh.use_custom_data)]
	elif g is Label3D:
		return ["label %d%d%d%d%d" % [int(g.shaded), int(g.double_sided), int(g.no_depth_test), g.alpha_cut, g.billboard]]
	if mesh == null:
		return []
	var ids := Vector4i(_id(mesh), _id(g.material_override), _id(g.material_overlay), hash(how) & 0x7fffffff)
	var own: bool = g is MeshInstance3D and g.material_override == null and g.get_surface_override_material_count() > 0
	if own:                          # only if one of them is really set
		own = range(g.get_surface_override_material_count()).any(func(i: int) -> bool: return g.get_surface_override_material(i) != null)
	if not own and _pairs.has(ids):
		return _pairs[ids]
	var out := PackedStringArray()
	for i in mesh.get_surface_count():
		var m: Material = g.material_override
		if m == null and own:
			m = g.get_surface_override_material(i)
		if m == null:
			m = mesh.surface_get_material(i)
		var form: int = mesh.surface_get_format(i) if mesh is ArrayMesh else 0      # Godot's own shapes are all alike
		for p: String in [_program(m), _program(g.material_overlay) if g.material_overlay else ""]:
			var kind := "%s %d %s" % [how, form, p]
			if p != "" and not out.has(kind):
				out.append(kind)
	if not own:
		_pairs[ids] = out
	return out


static func _id(r: Resource) -> int:
	return r.get_instance_id() & 0x7fffffff if r else 0


## The shader of a material; for a standard material, the switches Godot writes its shader from.
static func _program(m: Material) -> String:
	if m == null:
		return "plain"
	var out := ""
	if m is ShaderMaterial:
		out = m.shader.resource_path if m.shader and m.shader.resource_path != "" else str(_id(m.shader))
	elif m is BaseMaterial3D:
		if _switches.is_empty():
			for p in ClassDB.class_get_property_list("BaseMaterial3D", true):
				if p.type == TYPE_BOOL or (p.type == TYPE_INT and p.hint == PROPERTY_HINT_ENUM):
					_switches.append(p.name)
		var bits := PackedInt32Array()
		for s in _switches:
			bits.append(int(m.get(s)))
		out = "std%d" % hash(bits)
	else:
		out = m.get_class()
	return out + (">" + _program(m.next_pass) if m.next_pass else "")
