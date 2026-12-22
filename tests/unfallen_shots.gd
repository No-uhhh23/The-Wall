extends SceneTree
## Pictures of the Unfallen on its own, without the land (about half a minute):
##   LOAD_PACE=0 xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --path . --script res://tests/unfallen_shots.gd -- --views=road,hall --hour=12 --out=/tmp/unf
## The real place: tests/look.gd in the land beyond.

const VIEWS := {     # eye, target (in the wave's own frame), field of view
	"mouth": [Vector3(3, 92.2, 92), Vector3(-2, 112, 20), 75.0],
	"road": [Vector3(3.5, 92.6, 8), Vector3(-8, 97, -40), 75.0],
	"wall": [Vector3(2.0, 99.6, -92), Vector3(-9, 99.2, -100), 75.0],
	"runner": [Vector3(0, 0, 0), Vector3(0, 0, 0), 65.0],
	"courser": [Vector3(0, 0, 0), Vector3(0, 0, 0), 70.0],
	"enter": [Vector3(-1, 101.8, -141), Vector3(3, 122, -190), 85.0],
	"hall": [Vector3(-36, 103, -166), Vector3(6, 150, -196), 85.0],
	"up": [Vector3(-14, 101.7, -176), Vector3(0, 220, -192), 90.0],
	"under": [Vector3(-20, 101.7, -155), Vector3(-26, 118, -185), 80.0],
	"street": [Vector3(0, 0, 0), Vector3(0, 0, 0), 80.0],
	"tipped": [Vector3(0, 0, 0), Vector3(0, 0, 0), 80.0],
	"square": [Vector3(0, 0, 0), Vector3(0, 0, 0), 80.0],
	"over": [Vector3(-30, 232, -160), Vector3(4, 196, -194), 80.0],
	"palm": [Vector3(9, 213.5, -186), Vector3(-9, 209, -192), 75.0],
	"ride": [Vector3(39, 480, -183), Vector3(96, 625, -136), 90.0],
	"crest": [Vector3(0, 0, 0), Vector3(0, 0, 0), 75.0],
	"table": [Vector3(0, 0, 0), Vector3(0, 0, 0), 75.0],
	"drop": [Vector3(-7, 92, 96), Vector3(-9.3, 91.8, 91), 70.0],
	"sunscar": [Vector3(1528, 35, 2127), Vector3(-160, 560, 0), 62.0],     # from afar, with no land between
	"deepwood": [Vector3(-240, 22, 890), Vector3(-60, 640, 0), 80.0],
	"behind": [Vector3(40, 55, -1230), Vector3(0, 620, 0), 80.0],
	"back_near": [Vector3(-620, 60, -900), Vector3(-420, 330, -300), 75.0],
	"back_side": [Vector3(-1050, 90, -640), Vector3(-500, 330, -330), 75.0],
	"north": [Vector3(3, 48, -575), Vector3(0, 62, -500), 80.0],
}

var _wave: GDScript
var _time: GDScript = load("res://scripts/time/world_time.gd")
var o := {"views": "mouth,road,enter,hall", "hour": "12", "out": "/tmp/unf", "cost": ""}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		if kv.size() == 2:
			o[kv[0]] = kv[1]
	DirAccess.make_dir_recursive_absolute(o.out)
	root.size = Vector2i(960, 540)
	RenderingServer.render_loop_enabled = false
	var world := Node3D.new()
	root.add_child(world)
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = load("res://art/lighting/env_beyond_day.tres")
	world.add_child(we)
	var sun: DirectionalLight3D = load("res://art/lighting/sun_rig.tscn").instantiate()
	sun.directional_shadow_max_distance = 300.0
	world.add_child(sun)
	_time.set_time(2, float(String(o.hour).split(",")[0]))
	var dn: Node = load("res://scripts/time/day_night.gd").attach(world)
	_wave = load("res://scripts/beyond/unfallen/unfallen.gd")
	var u: Node3D = _wave.new()
	u.position = _wave.AT
	world.add_child(u)
	_ground(u)
	await u.build_near()
	if u.hall == null or not u.built:
		print("ERROR not built")
		OS.kill(OS.get_process_id())
	print("built ", Time.get_ticks_msec())
	var h: Node3D = u.hall
	var v := VIEWS.duplicate(true)
	var top: Vector3 = u.CREST
	v["crest"] = [top + Vector3(17, 4.3, 17.4), top + Vector3(-8, 1.9, -2.6), 75.0]
	v["table"] = [top + Vector3(4, 2.5, 1.4), top + Vector3(12, -0.6, 36.4), 75.0]
	for m: MeshInstance3D in h.runners.get_children():
		if m.position.z > -130.0 and m.position.z < 0.0:
			var side := signf(m.position.x)
			var what := "courser" if m.mesh.resource_path.ends_with("_6.res") else "runner"
			v[what] = [m.position + Vector3(-side * 3.6, 1.6, 2.6), m.position + Vector3(0, 1.0, 0), 65.0]
	v["street"] = [h.spot(4.05, 0.5, 1.7), h.spot(4.75, 1.5, 1.4), 80.0]
	v["tipped"] = [h.spot(6.75, -1.0, 1.7), h.spot(7.4, 3.0, 2.4), 80.0]
	v["square"] = [h.spot(13.6, -1.5, 1.7), h.spot(14.25, 3.5, 1.3), 80.0]
	v["inn"] = [h.spot(9.0, -2.0, 1.8), h.spot(9.6, 4.5, 2.6), 80.0]
	v["inside"] = [h.spot(2.35, 5.4, 1.75), h.spot(2.42, 9.0, 1.2), 85.0]
	v["intipped"] = [h.spot(7.35, 5.5, 1.75), h.spot(7.42, 9.0, 1.6), 85.0]
	var cam := Camera3D.new()
	cam.far = 6000.0
	world.add_child(cam)
	cam.make_current()
	ArtStyle.add_post(cam)
	cam.far = 1.0
	for i in 9:        # the light probes need a few frames
		RenderingServer.force_draw(false)
	cam.far = 6000.0
	if o.cost != "":
		await _cost(u, cam, v[o.cost])
	for hour: String in String(o.hour).split(","):
		_time.set_time(2, float(hour))
		for n: String in String(o.views).split(","):
			u.crest._passage.visible = n == "ride"
			cam.look_at_from_position(u.to_global(v[n][0]), u.to_global(v[n][1]))
			cam.fov = v[n][2]
			for i in 3:
				await process_frame
			dn.update_now()
			u._follow_sky()
			RenderingServer.force_draw(false)
			RenderingServer.force_draw(false)
			root.get_texture().get_image().save_jpg("%s/%s_%s.jpg" % [o.out, n, hour], 0.9)
			print(n, " draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " tris ",
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), " ", Time.get_ticks_msec())
	OS.kill(OS.get_process_id())


## What each part adds to one picture: draws and triangles with it hidden.
func _cost(u: Node3D, cam: Camera3D, view: Array) -> void:
	cam.look_at_from_position(u.to_global(view[0]), u.to_global(view[1]))
	cam.fov = view[2]
	root.size = Vector2i(64, 36)
	var info := func() -> Vector2i:
		RenderingServer.force_draw(false)
		RenderingServer.force_draw(false)
		return Vector2i(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	await process_frame
	var all: Vector2i = info.call()
	print("COST all ", all)
	var rows: Array = []
	for n: Node in u.get_children() + u.hall.get_children() + u.crest.get_children():
		if n is Node3D and (n as Node3D).visible and n != u.near:
			n.visible = false
			var r: Vector2i = info.call()
			n.visible = true
			if all.y - r.y > 8000 or all.x - r.x > 15:
				rows.append([all.y - r.y, all.x - r.x, n.name])
	rows.sort()
	rows.reverse()
	for r in rows:
		print("COST ", r)
	root.size = Vector2i(960, 540)


## Plain ground along the road and under the hall.
func _ground(u: Node3D) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var z := 200.0
	while z > -640.0:
		for x in range(-100, 100, 10):
			for p: Vector2 in [Vector2(0, 0), Vector2(10, -10), Vector2(10, 0), Vector2(0, 0), Vector2(0, -10), Vector2(10, -10)]:
				st.set_normal(Vector3.UP)
				st.add_vertex(Vector3(x + p.x, _wave.road_y(z + p.y) - 0.02, z + p.y))
		z -= 10.0
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	m.material_override = load("res://art/materials/ground_grass.tres")
	u.add_child(m)
	m.create_trimesh_collision()
