class_name FirstPass
extends CompositorEffect
## Tells the shaders which of Godot's two runs over the opaque things this is (art/shaders/include/first_pass.gdshaderinc).
## One pixel holds the size of the main picture while its first run is on (or still to come), and nothing while
## colours are drawn. Every camera carries the two effects that write it. Without Vulkan (or Direct3D) the pixel stays
## black and every shader does all its work both times, as before.

static var _pixel: RID
static var _shown: Texture2DRD
static var _effects: Compositor
static var _main := Vector2i.ZERO      # the size of the main picture: the largest one drawn lately
static var _others := 0                # pictures of other sizes since it was last seen

var _after := false


static func start(tree: SceneTree) -> void:
	var rd := RenderingServer.get_rendering_device()
	if rd == null or _effects != null:
		return
	var f := RDTextureFormat.new()
	f.format = RenderingDevice.DATA_FORMAT_R32G32_SFLOAT
	f.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT \
			| RenderingDevice.TEXTURE_USAGE_COLOR_ATTACHMENT_BIT
	_pixel = rd.texture_create(f, RDTextureView.new())
	if not _pixel.is_valid():
		return
	rd.texture_clear(_pixel, Color(0, 0, 0, 0), 0, 1, 0, 1)
	_shown = Texture2DRD.new()
	_shown.texture_rd_rid = _pixel
	RenderingServer.global_shader_parameter_set("first_pass", _shown)
	var before := FirstPass.new()
	before.effect_callback_type = EFFECT_CALLBACK_TYPE_PRE_OPAQUE
	var after := FirstPass.new()
	after.effect_callback_type = EFFECT_CALLBACK_TYPE_POST_TRANSPARENT
	after._after = true
	_effects = Compositor.new()
	_effects.compositor_effects = [before, after]
	tree.node_added.connect(_see)
	for c in tree.root.find_children("*", "Camera3D", true, false):
		_see(c)


## Every camera, or a picture without the effects would be drawn with the first run's shortcut.
static func _see(n: Node) -> void:
	if n is Camera3D and n.compositor == null:
		n.compositor = _effects


func _render_callback(_type: int, data: RenderData) -> void:
	var size := (data.get_render_scene_buffers() as RenderSceneBuffersRD).get_internal_size()
	if _after:
		if size == _main:
			_others = 0
		elif size.x * size.y > _main.x * _main.y or _others > 60:
			_main = size
			_others = 0
		else:
			_others += 1
	RenderingServer.get_rendering_device().texture_clear(_pixel, Color(_main.x, _main.y, 0, 0) if _after else Color(0, 0, 0, 0), 0, 1, 0, 1)
