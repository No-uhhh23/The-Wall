extends SubViewport
## A 64 pixel wide 3D picture nobody sees, drawn while the loading screen is up.
##
## Godot 4.8 only gets new surfaces ready for the graphics card (their pipelines)
## while something 3D is being drawn (RenderForwardClustered::_fill_render_list).
## Behind the loading screen nothing is, so all of a new place waited for its
## first frame, which stood still for 2 to 3 s on every start, 14 s and more on
## the first one. With this picture going, each piece is made ready in the
## background as soon as it is put up.
##
## It also uses what the game uses (ambient occlusion, a lamp with a shadow, the
## upscaler, a reflection probe): the first use of each makes Godot get EVERY
## surface ready again, so that has to happen before a place is there, not after.
## warm_up() does that on the title with a picture of its own: Godot sets aside
## 480 MB of video memory in any world that has a probe, until that world is gone.

const Peek := preload("res://scripts/ui/loading/load_peek.gd")
const WARM_FRAMES := 12   # a reflection probe draws one side a frame


static func make(with_probe := false) -> SubViewport:
	if DisplayServer.get_name() == "headless" or RenderingServer.get_current_rendering_method() != "forward_plus":
		return null   # nothing to get ready there
	return Peek.new(with_probe)


## A few frames on the title, so that a feature's first frame is not in a load.
static func warm_up(under: Node) -> void:
	var p := make(true)
	if p == null:
		return
	p.name = "PeekWarm"
	under.add_child(p)
	p.start()
	for i in WARM_FRAMES:
		await under.get_tree().process_frame
		if not is_instance_valid(p):   # the game is closing
			return
	p.queue_free()


func _init(with_probe := false) -> void:
	name = "Peek"
	size = Vector2i(64, 64)
	own_world_3d = true
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.ssao_enabled = true
	add_child(env)
	var cam := Camera3D.new()
	cam.position.z = 3.0
	add_child(cam)
	var box := MeshInstance3D.new()
	box.mesh = BoxMesh.new()
	box.material_override = StandardMaterial3D.new()
	add_child(box)
	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = true
	add_child(sun)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(1, 1, 2)
	lamp.shadow_enabled = true
	add_child(lamp)
	if not with_probe:
		return
	var probe := ReflectionProbe.new()
	probe.size = Vector3.ONE * 4.0
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	add_child(probe)


## Draws every frame, the way the player's screen is set up right now.
func start() -> void:
	var root := get_tree().root
	scaling_3d_mode = root.scaling_3d_mode
	scaling_3d_scale = root.scaling_3d_scale
	use_taa = root.use_taa
	render_target_update_mode = SubViewport.UPDATE_ALWAYS


func stop() -> void:
	render_target_update_mode = SubViewport.UPDATE_DISABLED
