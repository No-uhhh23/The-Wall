extends RefCounted
## What people leave behind them in soft plants: flowers and herbs lean away from
## whoever walks through, stay down while touched, then spring back and sway until
## they settle (art/shaders/include/plant_wake.gdshaderinc does the moving).
## PlantMotion keeps the one wake there is and tells it who walks where.
##
##   PlantWake.join(material)      # its shader includes plant_wake.gdshaderinc
##
## A 64 x 64 texture, a cell every 25 cm, that repeats every 16 m: old traces have
## long settled before anyone gets far enough to walk over them. It is only sent to
## the graphics card in frames in which something moved.

const N := 64
const CELL := 0.25
const HELD := 1.0e6               # "still touched"
const REST := 1.75                # as in the shader: how fast the swaying dies down

static var _tex: ImageTexture
static var _img: Image

var _held := {}                   # mover id -> {cell: true}
var _at := {}                     # mover id -> where it was last looked at
var _dirty := false
var _last := 0.0


static func texture() -> ImageTexture:
	if _tex == null:
		_img = Image.create(N, N, false, Image.FORMAT_RGBAF)
		_img.fill(Color(0, 0, 0, 0))
		_tex = ImageTexture.create_from_image(_img)
	return _tex


static func join(m: ShaderMaterial) -> void:
	m.set_shader_parameter("wake_tex", texture())


## movers: people near the camera; now: PlantMotion's clock (plant_wind.w).
func step(movers: Array[Node3D], now: float) -> void:
	texture()
	if now < _last:                # the clock began again
		_img.fill(Color(0, 0, 0, 0))
		_held.clear()
		_dirty = true
	_last = now
	var here := {}
	for m in movers:
		if not is_instance_valid(m) or not m.is_inside_tree():
			continue
		var id := m.get_instance_id()
		here[id] = true
		var p := m.global_position
		var was: Vector3 = _at.get(id, p + Vector3(9, 0, 0))
		if p.distance_squared_to(was) < 0.0004:
			continue
		var go := Vector2(p.x - was.x, p.z - was.z)
		_at[id] = p
		_press(id, p, go.normalized() if go.length() < 2.0 else Vector2.ZERO, float(m.get_meta(&"plant_radius", 0.9)) * 0.88, now)
	for id: int in _held.keys():
		if not here.has(id):
			for c: Vector2i in _held[id]:
				_let_go(c, now)
			_held.erase(id)
			_at.erase(id)
	if _dirty:
		_dirty = false
		_tex.update(_img)


func _press(id: int, at: Vector3, go: Vector2, r: float, now: float) -> void:
	var p := Vector2(at.x, at.z)
	var old: Dictionary = _held.get(id, {})
	var hold := {}
	var k := int(ceil(r / CELL))
	var mid := Vector2i((p / CELL).floor())
	for iz in range(-k, k + 1):
		for ix in range(-k, k + 1):
			var cell := mid + Vector2i(ix, iz)
			var d := (Vector2(cell) + Vector2(0.5, 0.5)) * CELL - p
			var q := d.length() / r
			if q >= 1.0:
				continue
			var amount := 1.25 * (1.0 - q * q)
			var c := Vector2i(posmod(cell.x, N), posmod(cell.y, N))
			var w := _img.get_pixelv(c)
			var left := Vector2(w.r, w.g).length() * exp(-maxf(now - w.b, 0.0) * REST)
			if amount < left * 0.8:              # it stands freer than it was pushed: it springs back from where it was
				continue
			var way := (d / maxf(d.length(), 0.05) + go * 0.8).normalized()
			# (turn towards the new way instead of jumping to it)
			var was := Vector2(w.r, w.g)
			if w.b >= HELD and was.length() > 0.05:
				way = was.normalized().lerp(way, 0.35).normalized()
			way *= maxf(amount, left * 0.8)
			_img.set_pixelv(c, Color(way.x, way.y, HELD, at.y))
			hold[c] = true
	for c: Vector2i in old:
		if not hold.has(c):
			_let_go(c, now)
	_held[id] = hold
	_dirty = true


func _let_go(c: Vector2i, now: float) -> void:
	var w := _img.get_pixelv(c)
	if w.b >= HELD:
		_img.set_pixelv(c, Color(w.r, w.g, now, w.a))
		_dirty = true


## How far plants at a spot lean this moment (tests, sounds).
static func lean_at(p: Vector3, now: float) -> float:
	if _img == null:
		return 0.0
	var w := _img.get_pixel(posmod(floori(p.x / CELL), N), posmod(floori(p.z / CELL), N))
	return Vector2(w.r, w.g).length() * exp(-maxf(now - w.b, 0.0) * REST)
