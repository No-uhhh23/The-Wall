extends Node3D
## A sculpted creature of the town stories (tools/sculpt/town_things.py, baked
## into models/quest/): the Hark, the tide's sharks. Its own bones, moved from
## here, without the fighting rig of a Mob.
##   var c := Creature.create("hark"); add_child(c)
##   c.bend("neck1", Vector3(0.2, 0, 0))      # on top of the rest pose

const DIR := "res://models/quest/"
const HIDE := preload("res://art/shaders/mob_hide.gdshader")

var glow := Color(0.45, 1.0, 0.8)
var length := 1.0
var rest := {}              # bone -> where it sits, in the body's space
var _skel: Skeleton3D
var _at := {}               # bone -> index
var _t := randf() * 10.0

# the tide's sharks
var middle := Vector3.ZERO
var ring := 14.0
var height := 5.0
var way := 1.0
var _angle := 0.0
var _after := 0.0           # seconds it goes on hunting
var _full := 0.0            # seconds until it is interested again


static func create(kind: String, p_glow := Color(0.45, 1.0, 0.8)) -> Node3D:
	var c: Node3D = load("res://scripts/quests/towns/town_creature.gd").new()
	c.name = kind.capitalize()
	c.glow = p_glow
	c._make(load(DIR + kind + ".res"))
	return c


func _make(mesh: ArrayMesh) -> void:
	_skel = Skeleton3D.new()
	add_child(_skel)
	var skin := Skin.new()
	for e: Array in mesh.get_meta("pivots"):
		var p := Vector3(e[2][0], e[2][1], e[2][2])
		var i := _skel.add_bone(e[0])
		_at[e[0]] = i
		rest[e[0]] = p
		var up: Vector3 = rest.get(e[1], Vector3.ZERO)
		if e[1] != "":
			_skel.set_bone_parent(i, _at[e[1]])
		_skel.set_bone_rest(i, Transform3D(Basis(), p - up))
		_skel.set_bone_pose_position(i, p - up)
		skin.add_bind(i, Transform3D(Basis(), -p))
	var mi := MeshInstance3D.new()
	mi.name = "Body"
	mi.mesh = mesh
	mi.skin = skin
	_skel.add_child(mi)
	mi.skeleton = NodePath("..")
	mi.custom_aabb = mesh.get_aabb().grow(mesh.get_aabb().size.length() * 0.15)
	length = mesh.get_aabb().size.z
	for i in mesh.get_surface_count():
		mi.set_surface_override_material(i, material(mesh.surface_get_name(i), glow))


## The paint of one part of a sculpt. `thing`: made by somebody, not grown.
static func material(part: String, light: Color, thing := false) -> Material:
	match part:
		"eye", "glow":
			return ArtStyle.glow(light, 2.4)
		"crystal":
			return ArtStyle.toon(Color.WHITE, {"use_vertex_color": true, "emission_color": light, "emission_energy": 0.35, "specular_strength": 1.2, "specular_glossiness": 80.0, "rim_strength": 0.7})
		"wing":
			return ArtStyle.cloth(Color.WHITE, Color.WHITE, {"use_vertex_color": true, "flutter": 0.0, "trim_width": 0.0})
	if thing:
		var t := ArtStyle.toon(Color.WHITE, {"use_vertex_color": true, "paint_strength": 0.3, "paint_scale": 3.5, "rim_strength": 0.25, "specular_strength": 0.35, "specular_glossiness": 36.0})
		t.next_pass = ArtStyle.outline(1.0)
		return t
	var m := ShaderMaterial.new()
	m.shader = HIDE
	m.set_shader_parameter("base_color", Color(0.9, 0.9, 0.9))
	m.set_shader_parameter("rim_strength", 0.35)
	m.set_shader_parameter("specular_strength", 0.6)
	m.set_shader_parameter("specular_glossiness", 32.0)
	m.set_shader_parameter("paint_strength", 0.12)
	m.set_shader_parameter("crack_color", light)
	if part == "hide":
		m.next_pass = ArtStyle.outline(1.2)
	return m


func bend(bone: String, rot: Vector3) -> void:
	if _at.has(bone):
		_skel.set_bone_pose_rotation(_at[bone], Quaternion.from_euler(rot))


func bone_at(bone: String) -> Vector3:
	return _skel.global_transform * _skel.get_bone_global_pose(_at[bone]).origin


# -------------------------------------------------------------------- a shark

func circle(at: Vector3, r: float, up: float, i: int) -> void:
	middle = at
	ring = r
	height = up
	way = 1.0 if i % 2 == 0 else -1.0
	_angle = i * 2.1
	_swim_to(0.0)


func _swim_to(delta: float, target := Vector3.INF, pace := 3.2) -> void:
	_t += delta
	var to := target
	if not to.is_finite():
		_angle += way * delta * pace / ring
		to = middle + Vector3(cos(_angle) * ring, height + sin(_t * 0.5) * 0.7, sin(_angle) * ring)
		if delta == 0.0:
			global_position = to
	var step := to - global_position
	if step.length() > 0.05:
		var go := step.normalized()
		var fwd := (-global_basis.z).lerp(go, minf(delta * 2.6, 1.0)).normalized() if delta > 0.0 else Vector3(-sin(_angle), 0, cos(_angle)) * way
		if absf(fwd.y) < 0.98:
			look_at(global_position + fwd, Vector3.UP)
		global_position += fwd * minf(pace * delta, step.length())
	var beat := sin(_t * (3.0 + pace * 0.8))
	bend("spine", Vector3(0, beat * 0.10, 0))
	bend("tail0", Vector3(0, sin(_t * (3.0 + pace * 0.8) - 0.8) * 0.26, 0))
	bend("tail1", Vector3(0, sin(_t * (3.0 + pace * 0.8) - 1.6) * 0.42, 0))
	bend("jaw", Vector3(0.35 if _after > 0.0 else 0.06, 0, 0))


## One step of a shark's evening. It never looks up: over its back you are
## safe. True when it has caught you.
func hunt(player: Node3D, floor_y: float, delta: float) -> bool:
	_full = maxf(_full - delta, 0.0)
	var p := player.global_position + Vector3(0, 0.9, 0)
	var to := p - global_position
	var over := to.y > 1.1
	var near := Vector2(to.x, to.z).length() < 9.0
	if _full <= 0.0 and near and not over and p.y > floor_y + 1.6:
		_after = 3.5
	elif over:
		_after = 0.0
	_after = maxf(_after - delta, 0.0)
	if _after <= 0.0:
		_swim_to(delta)
		return false
	_swim_to(delta, p, 5.6)
	if to.length() < 1.5:
		_after = 0.0
		_full = 5.0
		return true
	return false
