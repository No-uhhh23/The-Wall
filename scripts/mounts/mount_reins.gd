extends MeshInstance3D
## The reins of any mount: from the bit (or a rope round the neck) along the neck
## to the rider's fists, or to the pommel while nobody rides. Every bend of the
## neck and every move of the hands is followed; both reins are one draw.
##
## `way` comes with the sculpt (mesh meta "reins"), for the right side:
##   pts    four of [bone, x, y, z] at rest, bit first
##   end    [x, y, z] on the pommel, at rest, moving with "body"
##   free: only the first point is given and the rein hangs straight to the hand
##   color, width, thick; beads (how many), bead_a, bead_b

const RINGS := 28
const SIDES := 6
static var _straps: ArrayMesh

var hands: Array = []        # [left, right] of the rider's look
var holder: Node3D           # that look
var _way: Dictionary
var _mat: ShaderMaterial
var _from: Array = []        # [pivot, offset right, offset left] per point
var _pommel: Array = []
var _held := 0.0


## `pivot_of` name -> Node3D, `rest_of` name -> where it is at rest, in the sculpt's space.
func setup(way: Dictionary, pivot_of: Dictionary, rest_of: Callable, size: float) -> void:
	name = "Reins"
	_way = way
	if _straps == null:
		_straps = _make()
	mesh = _straps
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://art/shaders/rein.gdshader")
	var c: Array = way.color
	_mat.set_shader_parameter("leather", Color(c[0], c[1], c[2]))
	_mat.set_shader_parameter("half_width", float(way.width) / size)
	_mat.set_shader_parameter("half_thick", float(way.get("thick", float(way.width) * 0.42)) / size)
	if way.has("beads"):
		_mat.set_shader_parameter("beads", float(way.beads))
		for k: String in ["bead_a", "bead_b"]:
			_mat.set_shader_parameter(k, Color(way[k][0], way[k][1], way[k][2]))
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visibility_range_end = 45.0
	custom_aabb = AABB(Vector3(-1.5, -0.5, -3.0), Vector3(3, 4, 5))
	for p: Array in way.pts:
		var home: Vector3 = rest_of.call(p[0])
		_from.append([pivot_of[p[0]], Vector3(p[1], p[2], p[3]) - home, Vector3(-p[1], p[2], p[3]) - home])
	var at: Vector3 = rest_of.call("body")
	var e: Array = way.end
	_pommel = [pivot_of["body"], Vector3(e[0], e[1], e[2]) - at, Vector3(-e[0], e[1], e[2]) - at]


func held_by(look: Node3D) -> void:
	if holder and is_instance_valid(holder):
		holder.holds_reins = ""
	holder = look
	hands = [look.get_slot("hand_l"), look.get_slot("hand_r")] if look else []
	if look:
		look.holds_reins = "lr"


## After the animal's bones have moved.
func follow(delta: float) -> void:
	var inv := global_transform.affine_inverse()
	var riding := hands.size() == 2 and is_instance_valid(hands[0]) and is_instance_valid(hands[1])
	_held = move_toward(_held, 1.0 if riding else 0.0, delta * 4.0)
	# A hand with a weapon in it lets its rein go to the other.
	var with := [0, 1]
	if riding:
		var free: Array = holder.free_hands() if holder.has_method("free_hands") else [true, true]
		holder.holds_reins = ("l" if free[0] else "") + ("r" if free[1] else "")
		if not free[1]:
			with[1] = 0
		elif not free[0]:
			with[0] = 1
	var out := PackedVector3Array()
	out.resize(10)
	for s in 2:                      # left, right
		for i in _from.size():
			var f: Array = _from[i]
			out[s * 5 + i] = inv * ((f[0] as Node3D).global_transform * (f[2 - s] as Vector3))
		var home: Vector3 = inv * ((_pommel[0] as Node3D).global_transform * (_pommel[2 - s] as Vector3))
		var end := home
		if riding:
			var h: int = with[s]
			var fist: Vector3 = holder.fist(["l", "r"][h]) if holder.has_method("fist") else Vector3(0, -0.07, 0)
			end = home.lerp(inv * ((hands[h] as Node3D).global_transform * fist), smoothstep(0.0, 1.0, _held))
		out[s * 5 + 4] = end
		# The last stretch hangs between the neck and the hands.
		var k := smoothstep(0.0, 1.0, _held)
		if _way.get("free", false):
			for i in range(1, 4):
				out[s * 5 + i] = out[s * 5].lerp(end, i * 0.25) - Vector3(0, 0.05 * sin(PI * i * 0.25), 0)
		else:
			var near: Vector3 = out[s * 5 + 2]
			out[s * 5 + 3] = (out[s * 5 + 3] as Vector3).lerp(near.lerp(end, 0.55) - Vector3(0, 0.035, 0), k)
	_mat.set_shader_parameter("pts", out)


static func _make() -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var c := PackedColorArray()
	var idx := PackedInt32Array()
	for s in 2:
		var first := v.size()
		for r in RINGS:
			for k in SIDES + 1:
				var a := TAU * k / SIDES
				v.append(Vector3(cos(a), sin(a), 0))
				n.append(Vector3(cos(a), sin(a), 0))
				uv.append(Vector2(r / (RINGS - 1.0), 0))
				c.append(Color(s, 0, 0))
		for r in RINGS - 1:
			for k in SIDES:
				var a := first + r * (SIDES + 1) + k
				var b := a + SIDES + 1
				idx.append_array([a, b, a + 1, a + 1, b, b + 1])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m
