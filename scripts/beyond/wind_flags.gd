extends RefCounted
## Every flag of a place as one mesh that moves by itself (art/shaders/
## wind_flag.gdshader): streamers on the wind and banners down a wall. Points are
## in the frame of the node it is put in; safe to fill on a worker.
##
##   flags.streamer(at, WIND, 6.0, 1.2)
##   flags.wall(top, across, out, 2.0, 5.0, blow)
##   flags.commit(root)            # main thread

const STORM := Color(0.13, 0.21, 0.34)
const SALT := Color(0.68, 0.65, 0.57)
const RUST := Color(0.40, 0.20, 0.13)

static var _mat: ShaderMaterial

var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _t := PackedFloat32Array()
var _uv := PackedVector2Array()
var _uv2 := PackedVector2Array()
var _c := PackedColorArray()
var _i := PackedInt32Array()


## A cloth flying from `a` along `dir`, `wide` from top to bottom.
func streamer(a: Vector3, dir: Vector3, long: float, wide: float, dye := STORM, plain := false) -> void:
	var d := dir.normalized()
	var n := d.cross(Vector3.UP).normalized()
	_grid(14, 4, -long if plain else long, wide, dye, a, func(u: float, v: float) -> Array:
		var at := a + d * long * u * 0.97 - Vector3(0, long * 0.07 * u * u + wide * (v - 0.5), 0)
		return [at, n, (d - Vector3(0, 0.14 * u, 0)).normalized()])


## A banner down a wall from `top`: `across` runs along the rod, `out` off the
## wall, `blow` is where the wind takes its foot.
func wall(top: Vector3, across: Vector3, out: Vector3, wide: float, long: float, blow := Vector3.ZERO, dye := STORM, plain := false) -> void:
	var power := clampf(blow.length(), 0.0, 1.0)
	var side := blow - Vector3.UP * blow.y
	var line := [top]
	var dirs := []
	for k in 11:
		var w := smoothstep(0.0, 0.8, k / 10.0) * power
		var d := (Vector3.DOWN + side * w * 0.95).normalized()
		dirs.append(d)
		line.append((line[-1] as Vector3) + d * long / 10.0)
	_grid(20, 6, -long if plain else long, -wide, dye, top, func(u: float, v: float) -> Array:
		var k := mini(floori(u * 10.0 + 0.001), 9)
		var t: Vector3 = (dirs[k] as Vector3).lerp(dirs[k + 1], u * 10.0 - k).normalized()
		return [(line[k] as Vector3).lerp(line[k + 1], u * 10.0 - k) + across * (v - 0.5) * wide * (1.0 - 0.08 * u), (out - t * out.dot(t)).normalized(), t])


func _grid(nu: int, nv: int, long: float, wide: float, dye: Color, seed_at: Vector3, f: Callable) -> void:
	var first := _v.size()
	var ph := fposmod(seed_at.x * 0.137 + seed_at.y * 0.071 + seed_at.z * 0.213, 1.0)
	for i in nu + 1:
		for j in nv + 1:
			var u := float(i) / nu
			var v := float(j) / nv
			var q: Array = f.call(u, v)
			_v.append(q[0])
			_n.append(q[1])
			var t: Vector3 = q[2]
			_t.append_array([t.x, t.y, t.z, 1.0])
			_uv.append(Vector2(u, v))
			_uv2.append(Vector2(long, wide))
			_c.append(Color(dye, ph))
	# the engine's front faces run clockwise: seen from where the normal points
	var a := _v[first]
	var turn := (_v[first + nv + 1] - a).cross(_v[first + 1] - a).dot(_n[first]) > 0.0
	for i in nu:
		for j in nv:
			var k := first + i * (nv + 1) + j
			var q := [k, k + 1, k + nv + 2, k + nv + 1]
			_i.append_array([q[0], q[1], q[2], q[0], q[2], q[3]] if turn else [q[0], q[2], q[1], q[0], q[3], q[2]])


func commit(root: Node3D, see_to := 0.0) -> MeshInstance3D:
	if _v.is_empty():
		return null
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = _v
	arr[Mesh.ARRAY_NORMAL] = _n
	arr[Mesh.ARRAY_TANGENT] = _t
	arr[Mesh.ARRAY_TEX_UV] = _uv
	arr[Mesh.ARRAY_TEX_UV2] = _uv2
	arr[Mesh.ARRAY_COLOR] = _c
	arr[Mesh.ARRAY_INDEX] = _i
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://art/shaders/wind_flag.gdshader")
	am.surface_set_material(0, _mat)
	am.surface_set_name(0, "wind_flag")
	var mi := MeshInstance3D.new()
	mi.name = "Flags"
	mi.mesh = am
	mi.extra_cull_margin = 2.0
	mi.visibility_range_end = see_to
	root.add_child(mi)
	return mi
