extends MeshInstance3D
const PaceJobs := preload("res://scripts/ui/loading/load_pace.gd")   # jobs that say themselves when done
## Mist lying in the hollows of the land beyond (art/shaders/ground_mist.gdshader): one full-screen
## pass after the finishing pass. BeyondAtmosphere owns it and calls paint() whenever the light changes.
## The lakes are drawn after that pass, so their own material takes the same numbers.

const SHADER := preload("res://art/shaders/ground_mist.gdshader")
const LAKE := "res://art/materials/water_lake.tres"
const CELL := 32.0      # metres to a height in the small map the shader reads

var _mats: Array[ShaderMaterial] = []


static func over(gen: BeyondWorldGen) -> MeshInstance3D:
	var g: MeshInstance3D = new()
	g.name = "GroundMist"
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	quad.flip_faces = true
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.render_priority = -127      # right after the finishing pass, before everything else one can see through
	quad.material = m
	g.mesh = quad
	g.extra_cull_margin = 16384.0
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	g._mats.assign([m, load(LAKE)])
	g._read_land(gen)
	return g


## The land's heights, boiled down on a worker; until it is there, there is no mist.
func _read_land(gen: BeyondWorldGen) -> void:
	visible = false
	var got := []
	var work := func() -> void:
		var img := Image.create_from_data(BeyondWorldGen.SIZE, BeyondWorldGen.ROWS, false, Image.FORMAT_RF, gen.heights.to_byte_array())
		var wide := int((BeyondWorldGen.SIZE - 1) * BeyondWorldGen.SPACING / CELL)
		var long := int((BeyondWorldGen.ROWS - 1) * BeyondWorldGen.SPACING / CELL)
		img.resize(wide, long, Image.INTERPOLATE_TRILINEAR)
		got.append(img)
	var task := PaceJobs.add_task(work, false, "mist: the lie of the land")
	while not PaceJobs.task_done(task):
		await Engine.get_main_loop().process_frame
	PaceJobs.task_wait(task)
	if not is_instance_valid(self):
		return
	var land := ImageTexture.create_from_image(got[0])
	var noise := BeyondTerrainTex.noise_texture()
	for m in _mats:
		m.set_shader_parameter("mist_land", land)
		m.set_shader_parameter("mist_noise", noise)
		m.set_shader_parameter("mist_square", Vector4(-BeyondWorldGen.HALF, -BeyondWorldGen.NORTH, BeyondWorldGen.HALF * 2.0, BeyondWorldGen.HALF + BeyondWorldGen.NORTH))
	visible = true


func paint(amount: float, thin: float, banks: float, shade: Vector3, sun: Vector3, sun_dir: Vector3) -> void:
	for m in _mats:
		m.set_shader_parameter("mist_amount", amount if visible else 0.0)
		m.set_shader_parameter("mist_thin", thin)
		m.set_shader_parameter("mist_banks", banks)
		m.set_shader_parameter("mist_shade", shade)
		m.set_shader_parameter("mist_sun", sun)
		m.set_shader_parameter("mist_sun_dir", sun_dir)


func _exit_tree() -> void:
	_mats[1].set_shader_parameter("mist_amount", 0.0)      # the town's pools share that material
