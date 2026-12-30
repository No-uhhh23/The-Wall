extends SceneTree
## The Unfallen from afar, in the real sky with a few plain hills, by any hour and in rain. 20 s for a dozen pictures.
## Use Vulkan: opengl3 crushes its dark colours to black, so by night the pictures lie.
##   VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json LOAD_PACE=0 xvfb-run -a godot --rendering-driver vulkan --audio-driver Dummy --path . \
##     --script res://tests/unfallen_far_shots.gd -- --views=noah,mid,behind,foot,side --hours=5.2,12,18.6,20.2,23 --storm=0,1 --out=/tmp/far
const V := {"noah": [Vector3(354, 65, 2408), Vector3(-60, 640, 0), 50.0], "mid": [Vector3(-240, 48, 970), Vector3(-60, 520, 0), 85.0], "behind": [Vector3(40, 55, -1230), Vector3(0, 620, 0), 85.0], "foot": [Vector3(60, 95, 330), Vector3(-30, 330, 0), 85.0], "side": [Vector3(-2600, 60, 300), Vector3(0, 560, 0), 50.0]}
class Air extends Node3D:
	var weather := {}
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	var o := {"views": "noah", "hours": "23", "storm": "0", "out": "/tmp/far"}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		o[kv[0]] = kv[1]
	DirAccess.make_dir_recursive_absolute(o.out)
	root.size = Vector2i(800, 450)
	RenderingServer.render_loop_enabled = false
	var WT = load("res://scripts/time/world_time.gd")
	var world := Node3D.new(); root.add_child(world)
	var we := WorldEnvironment.new(); we.name = "WorldEnvironment"; we.environment = load("res://art/lighting/env_beyond_day.tres"); world.add_child(we)
	var sun: DirectionalLight3D = load("res://art/lighting/sun_rig.tscn").instantiate(); sun.shadow_enabled = false; world.add_child(sun)
	WT.set_time(2, 12.0)
	var dn: Node = load("res://scripts/time/day_night.gd").attach(world)
	var air := Air.new(); air.name = "Atmosphere"; world.add_child(air)
	var W = load("res://scripts/beyond/unfallen/unfallen.gd")
	var u: Node3D = W.new(); u.position = W.AT; world.add_child(u)
	var m := StandardMaterial3D.new(); m.albedo_color = Color(0.25, 0.27, 0.2)
	var g := MeshInstance3D.new(); var pl := PlaneMesh.new(); pl.size = Vector2(9000, 9000); g.mesh = pl; g.material_override = m; g.position.y = 20; u.add_child(g)
	for h: Array in [[-420, 700, 330, 400], [250, 760, 230, 380], [700, 500, 260, 450], [-900, 300, 260, 500]]:
		var c := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 8; cm.bottom_radius = h[3]; cm.height = h[2]; cm.radial_segments = 9; c.mesh = cm; c.material_override = m
		c.position = Vector3(h[0], h[2] * 0.5, h[1]); u.add_child(c)
	var cam := Camera3D.new(); cam.far = 6000; world.add_child(cam); cam.make_current(); ArtStyle.add_post(cam)
	for i in 3: await process_frame
	for st: String in String(o.storm).split(","):
		for hr: String in String(o.hours).split(","):
			for n: String in String(o.views).split(","):
				cam.look_at_from_position(u.to_global(V[n][0]), u.to_global(V[n][1])); cam.fov = V[n][2]
				WT.set_time(2, float(hr))
				await process_frame
				WT.set_time(2, float(hr))
				dn.update_now()
				var env: Environment = we.environment
				var a := float(st)
				var ni: float = WT.night_amount()
				env.fog_aerial_perspective = lerpf(0.65, 0.95, ni)
				env.fog_sky_affect = 0.0 if a == 0.0 else lerpf(0.0, 0.7, a)
				dn.sky_mat.set_shader_parameter("overcast", a)
				dn.sky_mat.set_shader_parameter("overcast_tint", Vector3(0.54, 0.58, 0.52) * lerpf(1.0, 4.0, ni))
				if a > 0.0:
					env.fog_density += 0.0032 * a
					sun.light_energy *= 0.38
				air.weather = {"amount": a, "fog": 0.0032 * a} if a > 0.0 else {}
				u._follow_sky()
				for i in 3: RenderingServer.force_draw(false)
				root.get_texture().get_image().save_jpg("%s/%s_%s_%s.jpg" % [o.out, n, hr, st], 0.93)
				print("shot ", n, " ", hr, " ", st, " ", Time.get_ticks_msec(), " env ", env.background_energy_multiplier, " aff ", env.fog_sky_affect)
	OS.kill(OS.get_process_id())
