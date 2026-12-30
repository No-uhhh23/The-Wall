extends SceneTree
## Renders death filmstrips (needs a renderer, not --headless):
##   godot --audio-driver Dummy --path . --script res://tests/death_shots.gd -- --mob=boar[:style] ...
## Each --mob=id or id:style saves user://shots/death_<id>_<style>.png, a row
## of frames through the death. --front looks from ahead, --near from close by. Without args: one strip per body plan style.

const FRAMES := [0.0, 0.25, 0.5, 0.75, 1.0, 1.4, 2.2]
const BOSS_FRAMES := [0.0, 0.6, 1.3, 2.0, 2.7, 3.4, 4.4]

var frames_asked: Array = []
var stage: Node3D
var cam: Camera3D


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute("user://shots")
	stage = Node3D.new()
	root.add_child(stage)
	var env := WorldEnvironment.new()
	env.environment = ArtStyle.environment("beyond_day")
	stage.add_child(env)
	stage.add_child(load("res://art/lighting/sun_rig.tscn").instantiate())
	var floor_body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(200, 2, 200)
	col.shape = box
	col.position.y = -1.0
	floor_body.add_child(col)
	stage.add_child(floor_body)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(200, 200)
	ground.mesh = plane
	ground.material_override = load("res://art/materials/ground_grass.tres")
	stage.add_child(ground)
	RenderingServer.render_loop_enabled = false
	cam = Camera3D.new()
	cam.fov = 50
	stage.add_child(cam)
	ArtStyle.add_post(cam)

	var jobs: Array = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--mob="):
			jobs.append(a.substr(6))
	for a in OS.get_cmdline_user_args():      # --frames=0,2,5 : other moments than the usual
		if a.begins_with("--frames="):
			frames_asked = Array(a.substr(9).split_floats(","))
	for job: String in jobs:
		var parts := job.split(":")
		await _strip(StringName(parts[0]), StringName(parts[1]) if parts.size() > 1 else &"")
	print("user dir: ", OS.get_user_data_dir())
	quit(0)


func _strip(id: StringName, style: StringName) -> void:
	var m := Mob.create(id, 1)
	m.ai_enabled = false
	m.ground_height = func(_x: float, _z: float) -> float: return 0.0
	stage.add_child(m)
	var cs := m.collision_size()
	m.global_position = Vector3(0, (float(m.def.get("hover", 2.5)) * m.def.get("size", 1.0) if m.flying else 0.0), 0)
	var d := (1.4 + cs.y * 1.7 + cs.x * 2.0) * (1.6 if m.is_boss else 1.0)
	if "--near" in OS.get_cmdline_user_args():      # a close look at how it lies
		d *= 0.62
	var target := Vector3(0, cs.y * 0.45 + (m.global_position.y * 0.45 if m.flying else 0.0), 0)
	var turned := 2.5 if "--front" in OS.get_cmdline_user_args() else -0.75
	cam.global_position = target + Vector3(sin(turned), 0.45, cos(turned)).normalized() * d
	cam.look_at(target)
	await _wait(0.6)
	m.corpse_time = 30.0
	m.take_damage(m.max_health * 3.0, null, {})
	if style != &"":
		m.rig.die(style, 1.0)
	var times: Array = frames_asked if not frames_asked.is_empty() else (BOSS_FRAMES if m.is_boss else FRAMES)
	var imgs: Array = []
	var style_name := String(m.rig.death_style)
	for t: float in times:
		while m.rig._death_t < t:      # its own clock: taking a picture takes frames too
			await process_frame
		imgs.append(await _grab())
	var w: int = imgs[0].get_width() / 2
	var h: int = imgs[0].get_height() / 2
	var out := Image.create(w * imgs.size(), h, false, Image.FORMAT_RGB8)
	for i in imgs.size():
		var im: Image = imgs[i]
		im.convert(Image.FORMAT_RGB8)
		im.resize(w, h)
		out.blit_rect(im, Rect2i(0, 0, w, h), Vector2i(w * i, 0))
	var name := "death_%s_%s.png" % [id, style_name]
	out.save_png("user://shots/" + name)
	print("shot ", name)
	if is_instance_valid(m):
		m.queue_free()
	await _wait(1.5)


func _wait(t: float) -> void:
	await create_timer(t).timeout


## Draws only the frames that are kept (needs --fixed-fps; no GPU particles here).
func _grab() -> Image:
	RenderingServer.render_loop_enabled = true
	for i in (1 if frames_asked.size() > 12 else 3):      # many moments: a film
		await RenderingServer.frame_post_draw
	var im := root.get_texture().get_image()
	RenderingServer.render_loop_enabled = false
	return im
