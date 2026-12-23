class_name FirstSight
extends Node3D
## Gets the graphics card ready for everything the game will ever draw, while the
## title is up, so nothing has to be prepared the moment it first comes into view
## (a prepared drawing is a "pipeline": one shader with one kind of mesh).
## Godot prepares a mesh in the background as soon as it is in the world, but if it
## is drawn before that is done, the whole game waits. So one speck of every kind
## lies here for good, far under the world, never drawn.
##
## The kinds are in first_sight.json. After new shaders or new kinds of meshes:
##   godot --headless --path . --script res://tests/stop_hunt.gd -- --bake
## which plays through the game and writes down what it saw. A kind that is missing
## costs nothing but its own hitch.

const LIST := "res://scripts/essentials/first_sight.json"
const DEPTH := -5000.0
const MOST := 4                 ## specks laid in one frame when all goes quickly
const TITLE := ["res://scenes/ui/title_menu.tscn", "res://scenes/ui/character_select.tscn"]

var laid := 0
var _loading: LoadingScreen
var _todo: Array = []
var _at_once := 1
var _behind := -1               # a task at the end of the workers' queue: done = they caught up


func _ready() -> void:
	name = "FirstSight"
	position.y = DEPTH
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)
	# OpenGL prepares nothing ahead (only cloud pictures use it), headless draws nothing.
	if DisplayServer.get_name() == "headless" or RenderingServer.get_current_rendering_method() == "gl_compatibility":
		return
	_loading = get_node("/root/Loading")
	_todo = kinds()
	set_process(not _todo.is_empty())


## {"play": kinds first met in the middle of play, "load": the ones a loading screen brings}
static func lists() -> Dictionary:
	var f := FileAccess.get_file_as_string(LIST)
	var got: Variant = JSON.parse_string(f) if f else null
	return got if got is Dictionary else {}


static func kinds() -> Array:
	return lists().get("play", []) + lists().get("load", [])


func _exit_tree() -> void:
	if _behind >= 0:
		WorkerThreadPool.wait_for_task_completion(_behind)
		_behind = -1


## One at a time, and only when the worker threads are through with everything
## asked of them so far: a speck whose shader is still being compiled would hold up
## the frame. And only on the title: on the very first start (or with a new graphics
## driver) one can take a good part of a second, which must not happen in play. What
## is left when the player goes on waits for the next time the title is up.
func _process(delta: float) -> void:
	if not LoadingScreen.shaders_loaded or _loading.busy or not on_title(get_tree().current_scene):
		return
	if _behind >= 0:
		if not WorkerThreadPool.is_task_completed(_behind):
			return
		WorkerThreadPool.wait_for_task_completion(_behind)
		_behind = -1
		if _todo.is_empty():
			set_process(false)
			return
		_at_once = mini(_at_once * 2, MOST) if delta < 0.03 else 1    # quick once the driver knows them
		for i in mini(_at_once, _todo.size()):
			var n := speck(_todo.pop_front())
			if n:
				add_child(n)
				laid += 1
	_behind = WorkerThreadPool.add_task(func() -> void: pass, true, "first sight: caught up")


static func on_title(scene: Node) -> bool:
	return scene != null and scene.scene_file_path in TITLE


# ------------------------------------------------------------- what a node is

## The kinds of drawing a node asks for: [{how, form, prim, fades, shader | standard}].
static func of(n: GeometryInstance3D) -> Array:
	var mesh: Mesh
	var how := "mesh"
	if n is MeshInstance3D:
		mesh = n.mesh
	elif n is MultiMeshInstance3D and n.multimesh:
		mesh = n.multimesh.mesh
		how = "multi%d%d" % [int(n.multimesh.use_colors), int(n.multimesh.use_custom_data)]
	elif n is GPUParticles3D:
		mesh = n.draw_pass_1
		how = "sparks"
	elif n is CPUParticles3D:
		mesh = n.mesh
		how = "puffs"
	if mesh == null:
		return []
	var fades := n.transparency > 0.0 or n.visibility_range_fade_mode != GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	var out := []
	for i in mesh.get_surface_count():
		var form := 0      # 0: one of Godot's own shapes
		var prim := Mesh.PRIMITIVE_TRIANGLES
		if mesh is ArrayMesh:
			form = mesh.surface_get_format(i) & 0x3FFFFFFF & ~Mesh.ARRAY_FLAG_USE_DYNAMIC_UPDATE
			prim = mesh.surface_get_primitive_type(i)
		var m: Material = n.material_override
		if m == null and n is MeshInstance3D and i < n.get_surface_override_material_count():
			m = n.get_surface_override_material(i)
		if m == null:
			m = mesh.surface_get_material(i)
		var way := how
		if how == "mesh" and form & Mesh.ARRAY_FORMAT_BONES and n.get_node_or_null(n.skeleton) is Skeleton3D:
			way = "skin"
		while m:
			var look := _look(m)
			if not look.is_empty():
				look.merge({"how": way, "form": form, "prim": prim, "fades": fades})
				out.append(look)
			m = m.next_pass
		if n.material_overlay:
			var over := _look(n.material_overlay)
			if not over.is_empty():
				over.merge({"how": way, "form": form, "prim": prim, "fades": fades})
				out.append(over)
	return out


static func _look(m: Material) -> Dictionary:
	if m is ShaderMaterial:
		return {"shader": m.shader.resource_path} if m.shader and m.shader.resource_path.ends_with(".gdshader") else {}
	if m is StandardMaterial3D:   # Godot writes one shader for each set of switches
		var set := {}
		for p in m.get_property_list():
			if not p.usage & PROPERTY_USAGE_STORAGE or p.name in ["next_pass", "render_priority"] or p.name.begins_with("resource_"):
				continue
			var v: Variant = m.get(p.name)
			if p.type == TYPE_BOOL and v != ClassDB.class_get_property_default_value(&"StandardMaterial3D", p.name):
				set[p.name] = v
			elif p.type == TYPE_INT and p.hint == PROPERTY_HINT_ENUM and v != ClassDB.class_get_property_default_value(&"StandardMaterial3D", p.name):
				set[p.name] = v
			elif p.name in ["emission_enabled", "grow"] and v:
				set[p.name] = v
		return {"standard": set}
	return {}


# ------------------------------------------------------------- a speck of it

static func speck(k: Dictionary) -> Node3D:
	var m: Material
	if k.has("shader"):
		if not ResourceLoader.exists(k.shader):
			return null
		m = ShaderMaterial.new()
		m.shader = load(k.shader)
	else:
		m = StandardMaterial3D.new()
		for p: String in k.standard:
			m.set(p, k.standard[p])
	var mesh := _shape(int(k.form), int(k.prim))
	var n: GeometryInstance3D
	var how: String = k.how
	if how.begins_with("multi"):
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = how[5] == "1"
		mm.use_custom_data = how[6] == "1"
		mm.mesh = mesh
		mm.instance_count = 1
		mm.set_instance_transform(0, Transform3D())
		n = MultiMeshInstance3D.new()
		n.multimesh = mm
	elif how == "sparks":
		n = GPUParticles3D.new()
		n.amount = 1
		n.draw_pass_1 = mesh
		n.process_material = ParticleProcessMaterial.new()
		n.emitting = false
	elif how == "puffs":
		n = CPUParticles3D.new()
		n.amount = 1
		n.mesh = mesh
		n.emitting = false
	else:
		n = MeshInstance3D.new()
		n.mesh = mesh
	n.material_override = m
	if k.fades:
		n.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		n.visibility_range_end_margin = 0.5
	n.visibility_range_end = 1.0      # never near enough to draw
	if how != "skin":
		return n
	var bones := Skeleton3D.new()
	bones.add_bone("b")
	bones.add_child(n)
	n.skeleton = NodePath("..")
	n.skin = bones.create_skin_from_rest_transforms()
	return bones


static func _shape(form: int, prim: int) -> Mesh:
	if form == 0:
		var q := QuadMesh.new()
		q.size = Vector2(0.01, 0.01)
		return q
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.ZERO, Vector3(0.01, 0, 0), Vector3(0, 0.01, 0)])
	if form & Mesh.ARRAY_FORMAT_NORMAL:
		a[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK])
	if form & Mesh.ARRAY_FORMAT_TANGENT:
		a[Mesh.ARRAY_TANGENT] = PackedFloat32Array([1, 0, 0, 1, 1, 0, 0, 1, 1, 0, 0, 1])
	if form & Mesh.ARRAY_FORMAT_COLOR:
		a[Mesh.ARRAY_COLOR] = PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE])
	if form & Mesh.ARRAY_FORMAT_TEX_UV:
		a[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN])
	if form & Mesh.ARRAY_FORMAT_TEX_UV2:
		a[Mesh.ARRAY_TEX_UV2] = PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN])
	for c in 4:
		if form & (Mesh.ARRAY_FORMAT_CUSTOM0 << c):
			var kind := (form >> (Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT + c * Mesh.ARRAY_FORMAT_CUSTOM_BITS)) & Mesh.ARRAY_FORMAT_CUSTOM_MASK
			if kind <= Mesh.ARRAY_CUSTOM_RGBA_HALF:
				var bytes := PackedByteArray()
				bytes.resize(3 * [4, 4, 4, 8][kind])
				a[Mesh.ARRAY_CUSTOM0 + c] = bytes
			else:
				var floats := PackedFloat32Array()
				floats.resize(3 * (kind - Mesh.ARRAY_CUSTOM_R_FLOAT + 1))
				a[Mesh.ARRAY_CUSTOM0 + c] = floats
	if form & Mesh.ARRAY_FORMAT_BONES:
		var per := 8 if form & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS else 4
		var b := PackedInt32Array()
		b.resize(3 * per)
		var w := PackedFloat32Array()
		w.resize(3 * per)
		for v in 3:
			w[v * per] = 1.0
		a[Mesh.ARRAY_BONES] = b
		a[Mesh.ARRAY_WEIGHTS] = w
	if form & Mesh.ARRAY_FORMAT_INDEX:
		a[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2]) if prim == Mesh.PRIMITIVE_TRIANGLES else PackedInt32Array([0, 1])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(prim, a, [], {}, form & ~((1 << Mesh.ARRAY_MAX) - 1))
	return mesh
