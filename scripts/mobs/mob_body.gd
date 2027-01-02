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
const HAIR := preload("res://art/shaders/steed_hair.gdshader")

## The toon light lifts colours; the paint comes down to meet it.
const BRIGHT := Color(0.86, 0.85, 0.84)

static var enabled := true    # off: the old bodies built from parts (tests/mob_pack_perf.gd)
static var _shades := {}     # id -> the body without its small parts, for shadows
static var _sheet: ShaderMaterial
static var _skins := {}      # id -> Skin, shared by every monster of a kind

var rig: MobRig
var info: Dictionary         # what the sculptor wrote down: legs, mouth, ...
var rest := {}               # pivot -> rest position in the rig's space
var toe := {}                # foot pivot -> where that foot stands
var _nodes: Array[Node3D] = []
var _view: VisibleOnScreenNotifier3D
var _skip := 0


static func path_of(def: Dictionary) -> String:
	return DIR + String(def.get("model", def.get("id", ""))) + ".res"


## Hangs the sculpted body on the rig. False: this monster has none.
static func build(to: MobRig) -> bool:
	var path := path_of(to.def)
	if not enabled or not ResourceLoader.exists(path):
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
	var yaws: Dictionary = info.get("yaw", {})
	# Bosses are sculpted upright with their arms spread ("spread": which way a
	# joint pointed then); "bend" is how they really stand.
	var bends: Dictionary = info.get("bend", {})
	var spread: Dictionary = info.get("spread", {})
	var frames := {}
	for e: Array in mesh.get_meta("pivots"):
		var key: String = e[0]
		var p := Vector3(e[2][0], e[2][1], e[2][2])
		var up: Transform3D = frames.get(e[1], Transform3D())
		var turn := Vector3(0.0, float(yaws.get(key, 0.0)), 0.0)   # a spider's hip points along its leg
		var frame := Transform3D(Basis.from_euler(turn) if turn.y != 0.0 else up.basis, p)
		if spread.has(key):
			frame.basis = Basis.from_euler(_bend(spread, key))
		if key == "root":
			continue
		frames[key] = frame
		rest[key] = p
		_nodes.append(rig._piv(rig.pivots[e[1]] if e[1] != "" else root, key, up.affine_inverse() * p, turn + _bend(bends, key)))
		add_bone(key)
		if fresh:
			skin.add_bind(_nodes.size() - 1, frame.affine_inverse())
		if key.begins_with("tail"):
			rig._tail.append(key)
		elif rig.plan == "serpent":
			if "_leg" in key:         # legs step in a wave from the head back
				var on := key.get_slice("_", 0)
				var place := 0 if on == "mid" else (-int(on.substr(1)) if on[0] == "f" else int(on.substr(1)) + 1)
				rig._seg_legs.append([key, place, 1.0 if key.ends_with("r") else -1.0])
			elif key[0] == "f" and key.length() == 2:
				rig._front.append(key)
			elif key[0] == "b":
				rig._segments.append(key)
	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	mi.mesh = mesh
	mi.skin = skin
	add_child(mi)
	mi.skeleton = NodePath("..")
	mi.lod_bias = 0.6            # small on screen, a rough shape will do
	mi.custom_aabb = mesh.get_aabb().grow(0.7)
	# The shadow is drawn for every distance band of the sun, so it comes from a
	# rougher copy without hair and eyes: a third of the cost, the same shape.
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var shade: ArrayMesh = _shades.get(id)
	if shade == null:
		shade = mesh.duplicate()
		for i in range(mesh.get_surface_count() - 1, -1, -1):
			if mesh.surface_get_name(i) in ["hair", "eye", "glow"]:
				shade.surface_remove(i)
		_shades[id] = shade
	var sh := MeshInstance3D.new()
	sh.name = "Shade"
	sh.mesh = shade
	sh.skin = skin
	sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	sh.lod_bias = 0.2
	sh.custom_aabb = mi.custom_aabb
	for i in shade.get_surface_count():
		if shade.surface_get_name(i) == "wing":     # a sheet of skin has two sides to the sun
			if _sheet == null:
				_sheet = ShaderMaterial.new()
				_sheet.shader = preload("res://scenes/characters/materials/wing_shade.gdshader")
			sh.set_surface_override_material(i, _sheet)
	add_child(sh)
	sh.skeleton = NodePath("..")
	rig._flash_mats = []
	rig._eye_energy *= 0.42      # the pupils and the colour must still read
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
	if info.has("halo"):
		var lit: Array = info.halo
		rig.halo = MobHalo.on(rig, Vector3(lit[1], lit[2], lit[3]) - (rest[lit[0]] as Vector3), rig.pivots[lit[0]])
	for i in (info.get("legs", []) as Array).size():
		var l: Array = info.legs[i]
		var key: String = String(l[0]).get_slice("_", 0)
		if rig.plan == "arachnid":
			rig._legs.append([key, PI * ((i / 2 + i % 2) % 2), float(l[4]), float(l[3])])
		elif rig.plan == "quadruped":
			rig._legs.append([key, PI * float(i == 1 or i == 2), bool(l[3])])
		elif rig.plan == "biped":
			rig._legs.append("lr"[i])
		if rig.plan != "arachnid":
			toe[String(l[2])] = Vector3(l[5][0], l[5][1], l[5][2])
	rig._maybe_breath()
	follow()


func _material(part: String) -> Material:
	var c: Dictionary = rig.def.get("colors", {})
	var glow: Color = c.get("glow", c.get("eye", Color(1, 0.7, 0.3)))
	match part:
		"eye":
			return rig.mat_eye
		"glow" when rig.def.get("moonlit", false):     # its light and its seas are painted on
			return MobHalo.painted()
		"glow" when not rig.def.get("doused", false):
			return rig.mat_glow
		"crystal":
			var g := ArtStyle.creature(Color.WHITE, {"use_vertex_color": true, "emission_color": c.get("detail", glow), "emission_energy": 0.13,
				"specular_strength": 1.3, "specular_glossiness": 90.0, "rim_color": c.get("detail", glow), "rim_strength": 0.45, "rim_sun_bias": 0.5, "paint_strength": 0.22})
			rig._flash_mats.append(g)
			g.set_meta("rim", 0.45)
			return g
		"wing":
			var w := ArtStyle.creature_cloth(Color.WHITE, Color.WHITE, {"use_vertex_color": true, "flutter": 0.0, "trim_width": 0.0, "inner_color": Color(0.9, 0.9, 0.94),
				"darkest": 0.07,      # dark cloth stays dark: the usual floor turned it pink and blue
				"translucency": 0.12 if rig.plan == "biped" or rig.def.get("rags", false) else 0.7, "translucency_color": Color(1.0, 0.72, 0.5)})
			if info.get("veins", false):
				w.set_shader_parameter("veins", 1.0)
			rig._flash_mats.append(w)
			w.set_meta("rim", 0.35)
			return w
	var m := ShaderMaterial.new()
	m.shader = HAIR if part == "hair" and info.has("strands") else HIDE      # "strands": its locks are cut into single hairs
	m.set_shader_parameter("base_color", _tint(c) * (rig.def.get("tint", Color.WHITE) as Color))   # "tint": another kind in this one's skin
	if part == "glow":            # "doused": its flames are out, charred ends
		m.set_shader_parameter("base_color", Color(0.055, 0.045, 0.04))
	m.set_shader_parameter("shadow_fill", 0.55)   # they often come at you with the sun behind them
	m.set_shader_parameter("specular_strength", 0.5)
	m.set_shader_parameter("specular_glossiness", 28.0)
	m.set_shader_parameter("paint_strength", 0.12)
	m.set_shader_parameter("crack_color", glow)
	if c.has("sheen"):
		m.set_shader_parameter("sheen", c.sheen)
	if rig.def.get("boss", false):
		m.set_shader_parameter("fineness", 1.8)      # a boss is drawn three times the size
		m.set_shader_parameter("detail_end", 18.0 * rig.size)
	var rim: float = rig.def.get("rim", 0.3)      # a big smooth black body needs less, or its belly shines
	m.set_shader_parameter("rim_strength", rim)
	if part == "hide":
		m.set_shader_parameter("sleek", float(rig.def.get("sleek", 0.0)))      # a short satin coat
	m.set_meta("rim", rim)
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


static func _bend(bends: Dictionary, key: String) -> Vector3:
	var b: Array = bends.get(key, [0, 0, 0])
	return Vector3(b[0], b[1], b[2])


func in_view() -> bool:
	return not _view.is_inside_tree() or _view.is_on_screen()


## Copies the pivots into the skin. Nobody looking: a few times a second.
func follow(always := false) -> void:
	if not always and not in_view():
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
