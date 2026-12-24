extends SceneTree
## A fight as a film strip: the real monster with its real blow, sparks, bombs and
## shadow, against somebody who stands still. Six moments a row.
##   VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a godot --rendering-driver vulkan --audio-driver Dummy --fixed-fps 30 --path . \
##     --resolution 320x240 --script res://tests/mob_live.gd -- --out=/tmp/live --take=id:attack:distance[:hour[:name[:from]]],...
##   attack "death" kills it. --ground=RRGGBB   --yaw=1.2 where the camera stands (from: the same for one take)
##   --zoom=1

const CELL := Vector2i(480, 330)
const N := 6
const SOMEBODY := """extends CharacterBody3D
var health := 100000.0
var hits := 0
func take_damage(_a: float, _s: Node = null, _i: Dictionary = {}) -> void:
	hits += 1
func is_dead() -> bool:
	return false
"""

var opt := {"out": "/tmp/live", "take": "", "yaw": "1.25", "ground": "6f7a52", "zoom": "1.0", "past": "0"}      # past: metres of ground to see behind the stand-in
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
	var ground := StaticBody3D.new()
	var plane := CollisionShape3D.new()
	plane.shape = WorldBoundaryShape3D.new()
	ground.add_child(plane)
	var seen := MeshInstance3D.new()
	seen.mesh = PlaneMesh.new()
	(seen.mesh as PlaneMesh).size = Vector2(400, 400)
	seen.material_override = ArtStyle.toon(Color(opt.ground))
	ground.add_child(seen)
	world.add_child(ground)
	view = SubViewport.new()
	view.size = CELL
	view.world_3d = root.world_3d
	view.msaa_3d = Viewport.MSAA_2X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	cam = Camera3D.new()
	cam.fov = 30.0
	view.add_child(cam)
	for t in String(opt.take).split(",", false):
		await _take(t.split(":"))
	OS.kill(OS.get_process_id())   # quit() waits for the loading thread


func _take(t: PackedStringArray) -> void:
	var far := float(t[2])
	var hour := float(t[3]) if t.size() > 3 and t[3] != "" else 12.0
	WorldTime.set_time(5, hour)
	var night := hour > 18.5 or hour < 5.5
	(world.get_child(0) as WorldEnvironment).environment.background_mode = Environment.BG_COLOR if night else Environment.BG_SKY
	(world.get_child(0) as WorldEnvironment).environment.background_color = Color(0.02, 0.03, 0.06)
	var who := _somebody(Vector3(0, 0, -far))
	var m := Mob.create(StringName(t[0]), 10)
	m.ai_enabled = false
	m.position = Vector3(0, 0.1, 0)
	world.add_child(m)
	m.corpse_time = 8.0
	m._plate.scale = Vector3.ONE * 0.001      # no name for the judge to read
	var tall: float = m.collision_size().y
	if m.flying:
		m.position.y = float(m.def.get("hover", 3.0))
	_aim(m, far, tall, float(t[5]) if t.size() > 5 else float(opt.yaw))
	await _wait(0.7)
	m.target = who
	var at: Array = [0.15, 0.6, 1.0, 1.4, 2.1, 3.2]
	if t[1] == "death":
		m.take_damage(m.max_health * 3.0, who, {"type": &"slash"})
	elif t[1] == "hunt":      # left to itself
		m.ai_enabled = true
		at = [0.6, 1.4, 2.2, 3.0, 3.8, 4.6]
	else:
		for i in m.def.attacks.size():
			if m.def.attacks[i].id == t[1]:
				m.preview_attack(i)
				var a: Dictionary = m.def.attacks[i]
				var blow: float = a.windup + a.strike
				at = [a.windup * 0.4, a.windup * 0.92, blow, blow + 0.3, blow + 0.8, blow + 1.8]
				if a.get("kind", "") == "projectile":
					var flight := far / float(a.speed)
					at = [0.03, a.windup * 0.92, blow + flight * 0.35, blow + flight * 0.75, blow + flight * 1.15, blow + flight * 1.15 + 1.2]
				m.target = who
	var sheet := Image.create(CELL.x * N, CELL.y, false, Image.FORMAT_RGB8)
	var now := 0.0
	for x in N:
		await _wait(at[x] - now)
		now = at[x]
		await RenderingServer.frame_post_draw
		var im := view.get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		sheet.blit_rect(im, Rect2i(Vector2i.ZERO, CELL), Vector2i(x * CELL.x, 0))
	sheet.save_jpg("%s/%s.jpg" % [opt.out, t[4] if t.size() > 4 and t[4] != "" else t[0] + "_" + t[1]], 0.9)
	print("LIVE ", t[0], " ", t[1], " blows landed ", who.get("hits"), " at ", Time.get_ticks_msec())
	for c in world.get_children():
		if c == m or c == who or c is MobProjectile:
			c.queue_free()
	await _wait(0.1)


func _wait(s: float) -> void:
	for i in maxi(roundi(s * 30.0), 0):
		await process_frame


func _somebody(at: Vector3) -> CharacterBody3D:
	var s := GDScript.new()
	s.source_code = SOMEBODY
	s.reload()
	var d := CharacterBody3D.new()
	d.set_script(s)
	var c := CollisionShape3D.new()
	c.shape = CapsuleShape3D.new()
	c.position.y = 1.0
	d.add_child(c)
	for part: Array in [[0.24, 1.35, 0.72, Color(0.20, 0.34, 0.60)], [0.14, 0.30, 1.62, Color(0.86, 0.66, 0.52)]]:
		var mi := MeshInstance3D.new()
		var cap := CapsuleMesh.new()
		cap.radius = part[0]
		cap.height = part[1]
		mi.mesh = cap
		mi.position.y = part[2]
		mi.material_override = ArtStyle.toon(part[3])
		d.add_child(mi)
	d.add_to_group("players")
	world.add_child(d)
	d.global_position = at
	d.rotation.y = PI      # looks at it
	return d


func _aim(m: Mob, far: float, tall: float, yaw: float) -> void:
	var high := m.position.y + tall * 1.1
	far += float(opt.past)
	var wide := maxf(far + 2.5 + m.collision_size().x * 3.0, high * 1.75) / float(opt.zoom)
	var d := wide * 0.5 / tan(deg_to_rad(15.0)) / (float(CELL.x) / CELL.y)
	var mid := Vector3(0, high * 0.42, -far * 0.5)
	cam.position = mid + Vector3(sin(yaw), 0.26, -cos(yaw)) * d
	cam.look_at(mid)
	cam.far = d * 40.0
