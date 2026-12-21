class_name MobBody
extends Skeleton3D
## A monster's sculpted body: one skin with hair, horn, shell and claws, made by
## tools/sculpt (beasts_*.py, baked into res://models/mobs/<id>.res) and bent
## by the same pivots MobRig poses.
##
## The mesh carries its own pivots (rest positions in the rig's space) and its
## paint; here it only gets its materials and this monster's own tint.

const DIR := "res://models/mobs/"
const HIDE := preload("res://art/shaders/mob_hide.gdshader")

## The toon light lifts colours; the paint comes down to meet it.
const BRIGHT := Color(0.86, 0.85, 0.84)

static var _skins := {}      # id -> Skin, shared by every monster of a kind

var rig: MobRig
var info: Dictionary         # what the sculptor wrote down: legs, mouth, ...
var rest := {}               # pivot -> rest position in the rig's space
var _nodes: Array[Node3D] = []
var _view: VisibleOnScreenNotifier3D
var _skip := 0


static func path_of(def: Dictionary) -> String:
	return DIR + String(def.get("model", def.get("id", ""))) + ".res"


## Hangs the sculpted body on the rig. False: this monster has none.
static func build(to: MobRig) -> bool:
	var path := path_of(to.def)
	if not ResourceLoader.exists(path):
		return false
	var b := MobBody.new()
	b.name = "Skin"
	b._make(to, load(path), path)
	to.sculpt = b
	return true


func _make(to: MobRig, mesh: ArrayMesh, id: String) -> void:
	rig = to
	info = mesh.get_meta("shape")
	var root := rig._piv(rig, "root", Vector3.ZERO)
	root.add_child(self)
	var skin: Skin = _skins.get(id)
	var fresh := skin == null
	if fresh:
		skin = Skin.new()
		_skins[id] = skin
	for e: Array in mesh.get_meta("pivots"):
		var key: String = e[0]
		var p := Vector3(e[2][0], e[2][1], e[2][2])
		var up: Vector3 = rest.get(e[1], Vector3.ZERO)
		rest[key] = p
		_nodes.append(rig._piv(rig.pivots[e[1]] if e[1] != "" else root, key, p - up))
		add_bone(key)
		if fresh:
			skin.add_bind(_nodes.size() - 1, Transform3D(Basis(), -p))
		if key.begins_with("tail"):
			rig._tail.append(key)
	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	mi.mesh = mesh
	mi.skin = skin
	add_child(mi)
	mi.skeleton = NodePath("..")
	mi.custom_aabb = mesh.get_aabb().grow(0.7)
	rig._flash_mats = []
	rig._eye_energy *= 0.55      # the pupils and the colour must still read
	for i in mesh.get_surface_count():
		mi.set_surface_override_material(i, _material(mesh.surface_get_name(i)))
	_view = VisibleOnScreenNotifier3D.new()
	_view.aabb = mi.custom_aabb
	root.add_child(_view)
	var at: Array = info.get("mouth", [0, 0.5, -0.5])
	var by: String = info.get("mouth_on", "head")
	rig.mouth = Marker3D.new()
	rig.mouth.name = "Mouth"
	rig.pivots[by].add_child(rig.mouth)
	rig.mouth.position = Vector3(at[0], at[1], at[2]) - (rest[by] as Vector3)
	rig._maybe_breath()
	follow()


func _material(part: String) -> Material:
	var c: Dictionary = rig.def.get("colors", {})
	var glow: Color = c.get("glow", c.get("eye", Color(1, 0.7, 0.3)))
	match part:
		"eye":
			return rig.mat_eye
		"glow":
			return rig.mat_glow
		"crystal":
			var g := ArtStyle.toon(Color.WHITE, {"use_vertex_color": true, "emission_color": c.get("detail", glow), "emission_energy": 0.32,
				"specular_strength": 1.3, "specular_glossiness": 90.0, "rim_color": c.get("detail", glow), "rim_strength": 0.8, "rim_sun_bias": 0.2, "paint_strength": 0.05})
			rig._flash_mats.append(g)
			g.set_meta("rim", 0.8)
			return g
		"wing":
			var w := ArtStyle.cloth(Color.WHITE, Color.WHITE, {"use_vertex_color": true, "flutter_strength": 0.0})
			rig._flash_mats.append(w)
			w.set_meta("rim", 0.35)
			return w
	var m := ShaderMaterial.new()
	m.shader = HIDE
	m.set_shader_parameter("base_color", _tint(c))
	m.set_shader_parameter("rim_strength", 0.3)
	m.set_shader_parameter("specular_strength", 0.5)
	m.set_shader_parameter("specular_glossiness", 28.0)
	m.set_shader_parameter("paint_strength", 0.12)
	m.set_shader_parameter("crack_color", glow)
	m.set_meta("rim", 0.3)
	rig._flash_mats.append(m)
	if part == "hide":
		m.next_pass = ArtStyle.outline(1.3)
		rig.mat_skin = m
	return m


## The paint is in the mesh. A monster whose colours were changed (each one
## drifts a little from its kind) carries the difference on top.
func _tint(c: Dictionary) -> Color:
	var kind: Dictionary = MobCatalog.MOBS.get(String(rig.def.get("id", "")), {}).get("colors", {})
	if not kind.has("skin") or not c.has("skin"):
		return BRIGHT
	var a: Color = kind.skin
	var b: Color = c.skin
	return BRIGHT * Color(clampf(b.r / maxf(a.r, 0.05), 0.6, 1.5), clampf(b.g / maxf(a.g, 0.05), 0.6, 1.5), clampf(b.b / maxf(a.b, 0.05), 0.6, 1.5))


## Copies the pivots into the skin. Nobody looking: a few times a second.
func follow() -> void:
	if _view.is_inside_tree() and not _view.is_on_screen():
		_skip = (_skip + 1) % 12
		if _skip != 0:
			return
	# Down the chain by hand: parents come first in the list, and asking each
	# node for its global transform would walk the tree every time.
	var poses := {}
	for i in _nodes.size():
		var n := _nodes[i]
		var t := n.transform
		var up: Variant = poses.get(n.get_parent())
		if up != null:
			t = (up as Transform3D) * t
		poses[n] = t
		set_bone_pose(i, t)
