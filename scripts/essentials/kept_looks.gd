class_name KeptLooks
extends RefCounted
## Keeps one of every kind of material alive for as long as the game runs.
##
## Godot writes a shader for every kind of StandardMaterial3D and ParticleProcessMaterial
## and throws it away with the last material that uses it. A spark, a puff or a trail
## that comes and goes had its shader written and compiled again every time. In the cloud
## (tests/kept_looks_test.gd measures it with a renderer): a spark 38 ms, a puff 390 ms;
## with one of the kind still alive, 3 ms.
##
## FirstLook shows everything drawn in 3D to `see`. What stays here is small: a standard
## material without its pictures, a particle material with its ramps, a shader file.

static var _kept := {}                 # kind -> Material or Shader
static var _seen := {}                 # ids of materials already looked at -> true
static var _switches := {}             # class -> names of the properties the shader is written from
static var debug := false
static var off := false                 # for the test: to see what it costs without
static var _alive := {}                # debug: kind -> WeakRef to the last one seen


## Text in the world: [shaded, double sided, over everything, one size at any distance, turns to you].
## Its material is made with the first text of the kind, up to 86 ms on Noah's PC at the grave
## with your name on it, and then stays. Made behind the first loading screen instead.
const TEXTS := [
	[true, false, false, false, false],     # painted on a board: own_grave.gd
	[true, true, false, false, false],      # keepsakes.gd
	[false, true, true, false, true],       # damage and warnings: combat_fx.gd, mob_telegraphs.gd
	[false, true, true, true, true],        # waypoints: story_beyond.gd, quest_hud.gd
	[false, true, false, false, true],      # names over heads: mob.gd, town_beyond.gd
]
static var _texts := 0


## One kind of text a call. A hidden text is enough: nothing is drawn. False once all are made.
static func ready_text(under: Node) -> bool:
	if _texts >= TEXTS.size():
		return false
	var t: Array = TEXTS[_texts]
	_texts += 1
	var l := Label3D.new()
	l.visible = false
	l.shaded = t[0]
	l.double_sided = t[1]
	l.no_depth_test = t[2]
	l.fixed_size = t[3]
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED if t[4] else BaseMaterial3D.BILLBOARD_DISABLED
	l.text = "A"
	under.add_child(l)
	under.get_tree().create_timer(0.5).timeout.connect(l.queue_free)
	return true


static func count() -> int:
	return _kept.size()


static func see(g: GeometryInstance3D) -> void:
	if off:
		return
	_look(g.material_override)
	_look(g.material_overlay)
	if g is MeshInstance3D:
		_mesh(g.mesh)
		for i in g.get_surface_override_material_count():
			_look(g.get_surface_override_material(i))
	elif g is MultiMeshInstance3D:
		if g.multimesh:
			_mesh(g.multimesh.mesh)
	elif g is CPUParticles3D:
		_mesh(g.mesh)
	elif g is GPUParticles3D:
		_look(g.process_material)
		for i in g.draw_passes:
			_mesh(g.get_draw_pass_mesh(i))


static func _mesh(mesh: Mesh) -> void:
	if mesh == null or _seen.has(mesh.get_instance_id()):
		return
	_seen[mesh.get_instance_id()] = true
	for i in mesh.get_surface_count():
		_look(mesh.surface_get_material(i))


static func _look(m: Material) -> void:
	if _seen.size() > 20000:            # hours of sparks
		_seen.clear()
	while m:
		if not _seen.has(m.get_instance_id()):
			_seen[m.get_instance_id()] = true
			_keep(m)
		m = m.next_pass


static func _keep(m: Material) -> void:
	if m is ShaderMaterial:
		if m.shader and m.shader.resource_path != "":
			_kept[m.shader.resource_path] = m.shader
		return
	if not (m is BaseMaterial3D or m is ParticleProcessMaterial):
		return
	var kind := kind_of(m)
	if debug:
		var was: WeakRef = _alive.get(kind)
		if was == null or was.get_ref() == null:
			print("KEPT LOOKS %s: %s" % ["first of its kind" if was == null else "the last one had gone", kind])
		_alive[kind] = weakref(m)
	if _kept.has(kind):
		return
	if m is ParticleProcessMaterial:
		_kept[kind] = m                 # its shader also depends on which ramps it has
		return
	var bare: BaseMaterial3D = m.duplicate()
	bare.next_pass = null
	for i in BaseMaterial3D.TEXTURE_MAX:
		bare.set_texture(i, null)
	bare.get_rid()                      # joins the shader while the other one still holds it
	_kept[kind] = bare


## The switches Godot writes the shader from.
static func kind_of(m: Material) -> String:
	var of := "BaseMaterial3D" if m is BaseMaterial3D else m.get_class()
	if not _switches.has(of):
		var names := PackedStringArray()
		for p in ClassDB.class_get_property_list(of, true):
			if p.type == TYPE_BOOL or (p.type == TYPE_INT and p.hint in [PROPERTY_HINT_ENUM, PROPERTY_HINT_FLAGS]) \
					or (of != "BaseMaterial3D" and p.type == TYPE_OBJECT):
				names.append(p.name)
		_switches[of] = names
	var out := PackedStringArray()
	for s: String in _switches[of]:
		var v: Variant = m.get(s)
		if v is Object:
			out.append(v.get_class())
		else:
			out.append("" if v == null else str(int(v)))
	return m.get_class() + " " + ",".join(out)
