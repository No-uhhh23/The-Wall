extends Node
## Names over people's heads. A name shows only when you stand near its owner,
## fades in and out, and gives way when somebody nearer would be under it, so
## a crowd never turns into a heap of overlapping words.
##
##   const NameTags := preload("res://scripts/characters/name_tags.gd")
##   NameTags.add(label)          # Adventurer does this for its own label
##   NameTags.unused(pool)        # names in use, so two people never share one

const FULL := 7.0       # metres: fully shown up to here
const GONE := 10.0      # and not at all from here
const FADE := 5.0       # how fast, per second
const EVERY := 0.12     # seconds between looks at who overlaps whom
const TEXT_SIZE := 0.0034   # metres per font pixel

static var _tags: Array[Label3D] = []
static var _keeper: Node

var _want := {}         # label -> opacity it is fading toward
var _t := 0.0


static func add(tag: Label3D) -> void:
	tag.pixel_size = TEXT_SIZE
	_show(tag, 0.0)
	_tags.append(tag)
	tag.tree_exiting.connect(func() -> void:
		_tags.erase(tag)
		if is_instance_valid(_keeper):
			_keeper._want.erase(tag))
	if not is_instance_valid(_keeper):
		_keeper = (load("res://scripts/characters/name_tags.gd") as GDScript).new()
		_keeper.name = "NameTags"
		tag.get_tree().root.add_child.call_deferred(_keeper)


## The names of everybody standing about, and of those who have your things, as {name: true}.
static func taken() -> Dictionary:
	var out := {}
	for t in _tags:
		var who := t.get_parent()
		out[String(who.display_name) if who is Adventurer else t.text] = true
	for g: Dictionary in PlayerData.grudges:
		if g.state in PlayerData.UNSETTLED:
			out[g.killer] = true
	return out


## A name from `pool` nobody here has yet, or "" when all are in use.
static func unused(pool: Array, rng: RandomNumberGenerator = null) -> String:
	var used := taken()
	var free := pool.filter(func(n: String) -> bool: return not used.has(n))
	if free.is_empty():
		return ""
	return free[(rng.randi() if rng else randi()) % free.size()]


static func _show(tag: Label3D, a: float) -> void:
	tag.modulate.a = a
	tag.outline_modulate.a = a
	tag.layers = 1 if a > 0.01 else 0   # `visible` belongs to scenes and photo mode
	# FSR 2 follows only what is solid from one frame to the next: a see-through name
	# is drawn twice, side by side, whenever the camera moves. So there it is solid,
	# and comes and goes by growing a little instead of fading.
	var solid := tag.is_inside_tree() and BigScreen.drawn(tag.get_tree().root).scaling_3d_mode == Viewport.SCALING_3D_MODE_FSR2
	tag.alpha_cut = Label3D.ALPHA_CUT_DISCARD if solid else Label3D.ALPHA_CUT_DISABLED
	tag.alpha_scissor_threshold = maxf(0.5 * a, 0.005)
	tag.pixel_size = TEXT_SIZE * (lerpf(0.55, 1.0, a) if solid else 1.0)


func _process(delta: float) -> void:
	_t -= delta
	if _t <= 0.0:
		_t = EVERY
		_look()
	for tag in _want.keys():      # untyped: somebody may be gone since
		if not is_instance_valid(tag):
			_want.erase(tag)
			continue
		var a: float = move_toward(tag.modulate.a, _want[tag], FADE * delta)
		_show(tag, a)
		if a == float(_want[tag]):
			_want.erase(tag)


func _look() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var near := []
	var away := TalkView.names_away()
	for tag in _tags:
		var d := cam.global_position.distance_to(tag.global_position)
		var who := tag.get_parent()
		if not away and d < GONE and not (who is Adventurer and who.plate) and tag.text != "" and tag.is_visible_in_tree() and not cam.is_position_behind(tag.global_position):
			near.append([d, tag])
		elif tag.modulate.a > 0.0:
			_want[tag] = 0.0
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var placed: Array[Rect2] = []
	var px := get_viewport().get_visible_rect().size.y * 0.5 / tan(deg_to_rad(cam.fov) * 0.5)
	for n: Array in near:
		var tag: Label3D = n[1]
		var size := tag.get_aabb().size * tag.global_basis.get_scale().x * px / maxf(n[0], 0.3)
		var box := Rect2(cam.unproject_position(tag.global_position) - Vector2(size.x, size.y) * 0.5, Vector2(size.x, size.y)).grow(4.0)
		var want := clampf((GONE - float(n[0])) / (GONE - FULL), 0.0, 1.0)
		if placed.any(func(r: Rect2) -> bool: return r.intersects(box)):
			want = 0.0
		else:
			placed.append(box)
		if tag.modulate.a != want:
			_want[tag] = want
