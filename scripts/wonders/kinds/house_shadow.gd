extends Wonder
## The Shadow of the House: it lies on the ground as a shadow should, roof,
## chimney, smoke and all. There is no house. Somebody is home.

const WIDE := 26.0
const LONG := 30.0

var _mat: ShaderMaterial
var _door := 0.0
var _open := -1.0
var _light: OmniLight3D
var _sounds := 4.0


func build() -> void:
	# A sheet laid over the land. -Z of the house's own drawing is up its walls,
	# so the door is at the near edge and the smoke blows off at the far one.
	const NX := 26
	const NZ := 30
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in NZ + 1:
		for i in NX + 1:
			var x := (float(i) / NX - 0.5) * WIDE
			var z := -6.0 + float(j) / NZ * LONG
			st.set_uv(Vector2(x, z + 6.0))
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(x, g(x, z) + 0.05, z))
		if j % 8 == 0:
			await breathe()
	for j in NZ:
		for i in NX:
			var k := j * (NX + 1) + i
			for q: int in [k, k + 1, k + NX + 2, k, k + NX + 2, k + NX + 1]:
				st.add_index(q)
	_mat = look("house_shadow", "wonder_shadow")
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 420.0
	add_child(mi)
	_light = lamp(Vector3(0, g(0, -4.6) + 0.5, -4.6), Color(1.0, 0.66, 0.34), 0.0, 6.0)
	use_spot(Vector3(0, g(0, -5.0) + 0.3, -5.0), 2.0, func() -> String: return "Knock on the shadow of the door" if _open < 0.0 else "", func() -> void:
		_open = 0.0
		sound("door_knock", Vector3(0, 0, -5.0), 0.0, 1.0, 30.0))
	await boulders([[-WIDE * 0.42, -4.0, 0.5], [WIDE * 0.40, 9.0, 0.7]])
	chest(Vector3(6.4, g(6.4, 13.0), 13.0), 2, -0.6)        # in the shadow of the garden


func tick(delta: float, d: float) -> void:
	if _open >= 0.0:
		var was := _open
		_open += delta
		if was < 2.4 and _open >= 2.4:
			sound("ship_creak", Vector3(0, 0, -4.6), -5.0, 1.5, 30.0)
		if was < 4.4 and _open >= 4.4 and not keepsake(&"wonder_key"):
			say("\"Not today,\" somebody says, quite kindly.", 5.0)
		if was < 9.0 and _open >= 9.0:
			sound("door_knock", Vector3(0, 0, -4.6), -4.0, 0.6, 30.0)       # and shut
		if _open > 26.0:
			_open = -1.0
	var goal := 1.0 if _open > 2.4 and _open < 9.0 else 0.0
	_door = move_toward(_door, goal, delta * (0.7 if goal > 0.0 else 4.0))
	_mat.set_shader_parameter("door", _door)
	_mat.set_shader_parameter("night", night())
	_light.light_energy = _door * 1.6
	_sounds -= delta
	if _sounds < 0.0 and d < 16.0:
		_sounds = rng.randf_range(7.0, 13.0)
		sound("table_murmur", Vector3(2.5, 0.2, 2.0), -20.0, 1.05, 22.0)


func rest() -> void:
	_open = -1.0
	_door = 0.0
