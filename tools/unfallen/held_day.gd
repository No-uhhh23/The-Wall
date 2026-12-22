extends SceneTree
## Paints what the Unfallen carries: a town torn up by the road, farms, trees,
## a bridge, all hung in the daylight of the day it happened. The picture sits
## deep behind the wave's face (art/shaders/unfallen.gdshader, held_tex).
##   LOAD_PACE=0 xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --path . --script res://tools/unfallen/held_day.gd
## Writes textures/unfallen/held_day.webp

const SIZE := Vector2i(2048, 1792)
const SPAN := 770.0      # metres from bottom to top
const OUT := "res://textures/unfallen/held_day.webp"

var rng := RandomNumberGenerator.new()
var kinds: Array = []    # Array of [Mesh, Transform3D] lists
var world: Node3D


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	RenderingServer.render_loop_enabled = false
	rng.seed = 712
	world = Node3D.new()
	await _models()
	var vp := SubViewport.new()
	vp.size = SIZE
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	vp.add_child(world)
	_light()
	_street()
	_strays()
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = SPAN
	cam.near = 1.0
	cam.far = 1600.0
	cam.position = Vector3(0, 0, 500)
	world.add_child(cam)
	cam.make_current()
	for i in 4:
		await process_frame
	for i in 3:
		RenderingServer.force_draw(false)
	var img := vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	DirAccess.make_dir_recursive_absolute(OUT.get_base_dir())
	img.save_webp(OUT, true, 0.86)
	img.save_jpg("/tmp/held_day.jpg", 0.9)
	print("HELD DAY painted ", img.get_size(), " ", Time.get_ticks_msec())
	OS.kill(OS.get_process_id())


## A dozen houses from the town's own builder, some trees, a bridge and a tower.
func _models() -> void:
	var store := Node3D.new()
	root.add_child(store)
	var walls := ["plaster", "plaster_ochre", "plaster_sage", "plaster_rose", "stone_warm"]
	var roofs := ["thatch", "shingle_moss", "thatch", "shingle_moss"]
	for i in 9:
		var r := await TownBuilding.build(store, {"name": "H%d" % i, "pos": Vector3.ZERO, "yaw": 0.0, "w": 7.0 + i % 3 * 1.6, "d": 6.0 + i % 2,
			"floors": 1 + i % 3, "kind": "home", "wall": walls[i % 5], "upper": "plaster", "roof": roofs[i % 4], "chimney": true,
			"turret": [0, 1, 0, -1][i % 4], "stairs": false, "gable_front": i % 3 == 1, "seed": 900 + i, "title": ""})
		kinds.append(_parts(r.node))
		await process_frame
	for i in 5:
		var tm := TownMesh.new()
		TownProps.tree(tm, Vector3.ZERO, rng, ["oak", "poplar", "autumn", "oak", "blossom"][i], 1.5)
		tm.blob(Vector3(0, -0.6, 0), Vector3(2.4, 1.6, 2.2), "bark")       # its clod of earth
		var n := Node3D.new()
		store.add_child(n)
		tm.commit(n, "Tree")
		kinds.append(_parts(n))
	var b := TownMesh.new()
	TownProps.bridge(b, Vector3(-22, 0, 0), Vector3(22, 0, 0), 5.0, true)
	var bn := Node3D.new()
	store.add_child(bn)
	b.commit(bn, "Bridge")
	kinds.append(_parts(bn))
	root.remove_child(store)


func _parts(n: Node) -> Array:
	var out: Array = []
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		if m.name.contains("Inside") or m.name.contains("Trade") or m.mesh == null:
			continue
		var t := Transform3D.IDENTITY
		var p: Node = m
		while p != n:
			if p is Node3D:
				t = (p as Node3D).transform * t
			p = p.get_parent()
		out.append([m.mesh, t, m.material_override])
	return out


func _put(kind: int, t: Transform3D) -> void:
	for p: Array in kinds[kind]:
		var m := MeshInstance3D.new()
		m.mesh = p[0]
		m.material_override = p[2]
		m.transform = t * p[1]
		world.add_child(m)


func _light() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.0, 0.0, 0.0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.30, 0.42, 0.50)
	env.ambient_light_energy = 0.12
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color(0.60, 0.30, 0.11)
	env.fog_depth_begin = 420.0
	env.fog_depth_end = 1150.0
	env.fog_depth_curve = 1.0
	env.fog_density = 0.85
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)
	var sun := DirectionalLight3D.new()     # low, from behind and to the left
	sun.light_color = Color(1.0, 0.78, 0.46)
	sun.light_energy = 0.75
	sun.rotation = Vector3(deg_to_rad(-24), deg_to_rad(-138), 0)
	world.add_child(sun)
	# The glow itself: a few soft suns of old daylight, far back.
	var q := QuadMesh.new()
	q.size = Vector2(SPAN * SIZE.x / SIZE.y, SPAN)
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.position = Vector3(0, 0, -900)
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, fog_disabled;
float h(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float n(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
float fbm(vec2 p) { float v = 0.0, a = 0.5; for (int i = 0; i < 5; i++) { v += a * n(p); p = p * 2.03 + 7.1; a *= 0.5; } return v; }
void fragment() {
	vec2 p = UV * vec2(1.143, 1.0);
	float d = length((p - vec2(0.60, 0.42)) * vec2(1.0, 1.12));
	float g = exp(-d * d * 7.5) * 1.0 + 0.45 * exp(-pow(length(p - vec2(0.27, 0.70)), 2.0) * 12.0);
	vec2 w = p * 3.2 + vec2(fbm(p * 2.1), fbm(p * 2.1 + 5.0)) * 2.2;
	g *= 0.35 + 1.05 * smoothstep(0.25, 0.75, fbm(w));
	ALBEDO = mix(vec3(0.50, 0.13, 0.03), vec3(1.0, 0.62, 0.24), smoothstep(0.1, 1.1, g)) * g * 0.9;
}"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mi.material_override = mat
	world.add_child(mi)


## The street, lifted whole and rolled over as the wave took it.
func _path(t: float) -> Vector3:
	var a := lerpf(-2.3, 1.75, t)
	var r := lerpf(330.0, 95.0, pow(t, 0.8))
	return Vector3(55.0 + cos(a) * r * 1.15 - 40.0 * t, -10.0 + sin(a) * r, lerpf(180.0, -560.0, t) + sin(t * 9.0) * 40.0)


func _frame(t: float) -> Transform3D:
	var p := _path(t)
	var ahead := (_path(minf(t + 0.01, 1.0)) - _path(maxf(t - 0.01, 0.0))).normalized()
	var in_ := (Vector3(20, 0, p.z) - p).normalized()
	var up := (in_ + Vector3(0, 0, 0.55 + 0.5 * sin(t * 11.0)) + Vector3(0, 0.25 * (1.0 - t), 0)).normalized()
	var x := ahead.cross(up).normalized()
	up = x.cross(ahead).normalized()
	return Transform3D(Basis(x, up, -ahead), p)


func _street() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var last: Array = []
	for i in 260:
		var t := i / 259.0
		var f := _frame(t)
		var broken := fposmod(i * 0.618, 1.0)
		var wl := 13.0 + 14.0 * broken
		var wr := 13.0 + 14.0 * fposmod(broken * 7.3, 1.0)
		var row := [f * Vector3(-wl, 0, 0), f * Vector3(wr, 0, 0), f * Vector3(wr * 0.4, -9.0 - 9.0 * broken, 0)]
		if not last.is_empty() and i % 23 != 0:       # torn through here and there
			for k in 3:
				var a: Vector3 = last[k]
				var b: Vector3 = last[(k + 1) % 3]
				var c: Vector3 = row[k]
				var d: Vector3 = row[(k + 1) % 3]
				for v: Vector3 in [a, c, b, b, c, d]:
					st.add_vertex(v)
		last = row
	st.generate_normals()
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.32, 0.25, 0.18)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 1.0
	m.material_override = mat
	world.add_child(m)
	var t := 0.0
	var side := 1.0
	while t < 1.0:
		var f := _frame(t)
		var kind := rng.randi_range(0, 8)
		var s := rng.randf_range(2.3, 3.1)
		var off := Vector3(side * rng.randf_range(18.0, 23.0), rng.randf_range(-0.5, 0.6), 0)
		var b := Basis.from_euler(Vector3(rng.randfn(0, 0.10), -side * PI / 2 + rng.randfn(0, 0.16), rng.randfn(0, 0.12)))
		if rng.randf() < 0.22:             # come loose, drifting off
			off += Vector3(side * rng.randf_range(6, 34), rng.randf_range(12, 50), 0)
			b = Basis.from_euler(Vector3(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU))
		_put(kind, f * Transform3D(b.scaled(Vector3.ONE * s), off))
		if rng.randf() < 0.5:
			_put(rng.randi_range(9, 13), f * Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), Vector3(-side * rng.randf_range(24, 40), 0, 8)))
		side = -side
		t += 0.015 + 0.006 * rng.randf()


func _strays() -> void:
	_put(14, Transform3D(Basis.from_euler(Vector3(0.35, 0.5, 0.42)).scaled(Vector3.ONE * 3.6), Vector3(-250, 95, 60)))
	_put(14, Transform3D(Basis.from_euler(Vector3(-0.5, 2.2, -0.9)).scaled(Vector3.ONE * 1.8), Vector3(285, -190, -160)))
	for c in 15:      # farms, copses, single things, each group turning together
		var a := rng.randf() * TAU
		var r := 380.0 * sqrt(rng.randf())
		var at := Vector3(cos(a) * r * 1.05, sin(a) * r * 0.9, rng.randf_range(-650, 250))
		var turn := Basis.from_euler(Vector3(rng.randfn(0, 0.8), rng.randf() * TAU, rng.randfn(0, 0.8)))
		var trees := rng.randf() < 0.35
		for k in rng.randi_range(2, 7):
			var o := Vector3(rng.randfn(0, 34), rng.randfn(0, 9), rng.randfn(0, 34))
			var kind := rng.randi_range(9, 13) if trees or k % 3 == 2 else rng.randi_range(0, 8)
			_put(kind, Transform3D(turn * Basis.from_euler(Vector3(rng.randfn(0, 0.5), rng.randf() * TAU, rng.randfn(0, 0.5))).scaled(Vector3.ONE * rng.randf_range(1.8, 2.8)), at + turn * o))
