extends SceneTree
## A creature's moves as a film strip, six moments a row, in the light and the renderer players see:
## walk, run, every attack (wind-up to recovery) and its death.
##   VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a godot --rendering-driver vulkan --audio-driver Dummy --path . \
##     --resolution 320x240 --script res://tests/mob_film.gd -- --out=/tmp/film --who=id,id
##   --rows=walk,run,0,1,death   only these (numbers are attacks)     --yaw=0.95  where the camera stands
##   --ground=RRGGBB  --hour=12  --zoom=1.35 --black=1 (outline only, one row: standing)

const CELL := Vector2i(400, 330)
const N := 6

var opt := {"out": "/tmp/film", "who": "", "rows": "", "yaw": "0.95", "ground": "6f7a52", "hour": "12", "zoom": "1.35"}
var world: Node3D
var view: SubViewport
var cam: Camera3D


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		opt[kv[0]] = kv[1] if kv.size() > 1 else "1"
	DirAccess.make_dir_recursive_absolute(opt.out)
	root.disable_3d = true
	world = Node3D.new()
	root.add_child(world)
	current_scene = world
	var we := WorldEnvironment.new()
	we.environment = ArtStyle.environment("beyond_day")
	we.environment.ssao_enabled = false
	world.add_child(we)
	world.add_child(load("res://art/lighting/sun_rig.tscn").instantiate())
	DayNight.attach(world)
	WorldTime.set_time(5, float(opt.hour))
	var ground := MeshInstance3D.new()
	ground.mesh = PlaneMesh.new()
	(ground.mesh as PlaneMesh).size = Vector2(400, 400)
	ground.material_override = ArtStyle.toon(Color(opt.ground))
	world.add_child(ground)
	view = SubViewport.new()
	view.size = CELL
	view.world_3d = root.world_3d
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	cam = Camera3D.new()
	cam.fov = 24.0
	view.add_child(cam)
	(load("res://scripts/bosses/boss_look.gd") as GDScript).set("build_now", true)
	if opt.has("black"):
		we.environment = Environment.new()
		we.environment.background_mode = Environment.BG_COLOR
		we.environment.background_color = Color(0.93, 0.92, 0.88)
		ground.hide()
	for id in String(opt.who).split(",", false):
		await _film(MobCatalog.get_def(StringName(id)))
	OS.kill(OS.get_process_id())   # quit() waits for the loading thread


func _film(def: Dictionary) -> void:
	var rows := String(opt.rows).split(",", false)
	if opt.has("black"):
		rows = PackedStringArray(["walk"])
	if rows.is_empty():
		rows = PackedStringArray(["walk", "run"])
		for i in def.attacks.size():
			if not def.attacks[i].get("kind", "") in ["summon", "blink", "burrow"]:
				rows.append(str(i))
		rows.append("death")
	var sheet := Image.create(CELL.x * N, CELL.y * rows.size(), false, Image.FORMAT_RGB8)
	for y in rows.size():
		var r := MobRig.new()
		var air := Node3D.new()      # a flyer's height is the monster's, not the rig's
		world.add_child(air)
		air.add_child(r)
		r.setup(def)
		MobDetail.dress(r)
		r.set_process(false)
		if def.plan == "flyer":
			air.position.y = float(def.get("hover", 1.0)) if rows[y] != "death" else 0.5
		_aim(r, def)
		if def.plan == "flyer" and rows[y] == "death":
			air.position.y = 1.6
		if opt.has("black"):
			var ink := StandardMaterial3D.new()
			ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			ink.albedo_color = Color.BLACK
			ink.cull_mode = BaseMaterial3D.CULL_DISABLED
			for m: MeshInstance3D in r.find_children("*", "MeshInstance3D", true, false):
				m.material_override = ink
		var times: Array = []
		if rows[y] == "sit":
			r.perched = 1.0
			_go(r, 0.6)
			times = [0.0, 0.5, 0.5, 0.5, 0.5, 0.5]
		elif rows[y] == "float":             # an otter on its back
			r.afloat = 1.0
			_go(r, 0.6)
			times = [0.0, 0.7, 0.7, 0.7, 0.7, 0.7]
		elif rows[y] in ["walk", "run"]:
			r.move_speed = def.get(rows[y], 3.0)
			_go(r, 1.4)
			times = [0.0, 0.14, 0.14, 0.14, 0.14, 0.14]
		elif rows[y] == "death":
			_go(r, 0.6)
			r.die()
			times = [0.12, 0.3, 0.3, 0.35, 0.5, 1.2]
		else:
			_go(r, 0.7)
			if int(rows[y]) >= def.attacks.size():
				air.queue_free()
				continue
			var a: Dictionary = def.attacks[int(rows[y])]
			r.play(StringName(a.anim), a.windup, a.strike, a.hold, a.recover, a)
			times = [a.windup * 0.45, a.windup * 0.53, a.strike * 0.5, a.strike * 0.5, a.hold * 0.8, a.hold * 0.2 + a.recover * 0.5]
		for x in N if not opt.has("black") else 1:
			if rows[y] == "death" and def.plan == "flyer":      # it falls, then lies
				air.position.y = maxf(air.position.y - [0.1, 0.5, 0.8, 99.0, 0.0, 0.0][x], 0.0)
				if x == 3:
					r.landed()
			_go(r, times[x])
			if r.sculpt:
				r.sculpt.follow(true)
			for i in 3 if x else 5:
				await process_frame
			await RenderingServer.frame_post_draw
			var im := view.get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(im, Rect2i(Vector2i.ZERO, CELL), Vector2i(x * CELL.x, y * CELL.y))
		air.queue_free()
		await process_frame
	sheet.save_jpg("%s/%s.jpg" % [opt.out, def.id], 0.9)
	print("FILM ", def.id, " ", Time.get_ticks_msec())


func _go(r: MobRig, t: float) -> void:
	while t > 0.0:
		r._process(minf(t, 0.016))
		t -= 0.016


func _aim(r: MobRig, def: Dictionary) -> void:
	var c: Vector2 = r.collision_size()
	var box := AABB(Vector3(-c.x, r.global_position.y, -c.x), Vector3(c.x * 2, c.y, c.x * 2))
	for m: MeshInstance3D in r.find_children("*", "MeshInstance3D", true, false):
		if m.is_visible_in_tree() and m.mesh:
			box = box.merge(m.global_transform * (m.mesh.get_aabb() if m.skeleton.is_empty() or not m.custom_aabb.has_volume() else m.custom_aabb))
	var tall := maxf(c.y * 1.5, minf(box.size.length() * 0.62, c.y * 3.2)) / float(opt.zoom)
	if def.plan == "flyer":
		tall = box.size.length() * 0.8 / float(opt.zoom)
	var mid := Vector3(0, r.global_position.y + c.y * 0.5, 0)
	var d := tall * 0.5 / tan(deg_to_rad(12.0))
	var yaw := float(opt.yaw)
	cam.position = mid + Vector3(sin(yaw), 0.24, -cos(yaw)) * d
	cam.look_at(mid)
	cam.far = d * 40.0
