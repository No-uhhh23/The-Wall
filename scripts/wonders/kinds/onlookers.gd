extends Wonder
## The Onlookers: seven hooded travellers of stone round a trampled clearing.
## They stand still while you look. They come when you don't. They have never
## hurt anyone. If you let them gather round you, they go back to their places,
## turn away, and leave something where they stood.

const COUNT := 7
const PACE := 2.7
const CLOSEST := 2.1

var _all: Array = []         # {node, home: Vector3, yaw, moved: bool}
var _grind := 0.0
var _met := false            # they have all been close at once
var _gift_out := false
var _calm := 2.0


func build() -> void:
	var rock: Color = BeyondWorldGen.ROCK_COLORS[mini(biome, 7)]
	var mat := stone("onlooker%d" % biome, rock.lerp(Color(0.5, 0.49, 0.46), 0.7), rock.darkened(0.3), BeyondWorldGen.GROUND_COLORS[mini(biome, 7)].darkened(0.3), 0.34, 0.3)
	mat.set_shader_parameter("lichen", 0.9)
	var pose := [0, 1, 2, 0, 3, 2, 0]
	for i in COUNT:
		var a := TAU * (i + rng.randf_range(-0.28, 0.28)) / COUNT
		var r := rng.randf_range(9.0, 15.5)
		var b := AnimatableBody3D.new()
		b.sync_to_physics = false
		var mi := sculpt("onlooker%d" % pose[i], mat, Transform3D(Basis.from_scale(Vector3(1.0, rng.randf_range(0.95, 1.12), 1.0) * 1.08), Vector3(0, -0.02, 0)), b, 240.0)
		mi.rotation.z = rng.randf_range(-0.05, 0.05)
		mi.rotation.x = rng.randf_range(-0.04, 0.04)
		var dark := MeshInstance3D.new()                       # nothing in the hood
		dark.mesh = _dark_mesh()
		dark.position = [Vector3(0, 1.625, -0.095), Vector3(0, 1.625, -0.137), Vector3(0, 1.575, -0.193), Vector3(0, 1.625, -0.249)][pose[i]]
		dark.visibility_range_end = 60.0
		mi.add_child(dark)
		var c := CollisionShape3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = 0.36
		cap.height = 1.9
		c.shape = cap
		c.position.y = 0.95
		b.add_child(c)
		add_child(b)
		var home := Vector3(cos(a) * r, 0, sin(a) * r)
		home.y = g(home.x, home.z)
		b.position = home
		b.rotation.y = atan2(-home.x, -home.z) + PI + rng.randf_range(-0.7, 0.7)     # to begin with, looking outward
		_all.append({"node": b, "home": home, "yaw": b.rotation.y})
		await breathe()
	boulders([[18.0, 9.5, 0.8], [19.4, 8.6, 0.4], [-18.0, -7.0, 0.9], [-3.0, 18.2, 0.6]])


static var _void: SphereMesh

static func _dark_mesh() -> SphereMesh:
	if _void == null:
		_void = SphereMesh.new()
		_void.radius = 0.097
		_void.height = 0.29
		_void.radial_segments = 16
		_void.rings = 8
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(0.006, 0.006, 0.009)
		_void.material = m
	return _void


func tick(delta: float, d: float) -> void:
	var p := you()
	var moved := false
	var close := 0
	var hidden := 0
	_calm -= delta
	for s: Dictionary in _all:
		var b: Node3D = s.node
		var seen := in_view(b.global_position + Vector3(0, 1.0, 0), 1.25)
		var to := p - b.position
		to.y = 0.0
		var far := to.length()
		if far < 5.5:
			close += 1
		if seen:
			continue
		hidden += 1
		if _met:
			b.position = s.home                                  # back, with their backs turned
			b.rotation.y = atan2(s.home.x, s.home.z) + PI
			continue
		if d > 34.0 or _calm > 0.0 or far > 40.0:
			continue
		b.rotation.y = lerp_angle(b.rotation.y, atan2(-to.x, -to.z), clampf(delta * 5.0, 0.0, 1.0))
		if far < CLOSEST:
			continue
		var next := b.position + to / far * minf(PACE * delta, far - CLOSEST)
		var free := true
		for o: Dictionary in _all:
			if o != s and (o.node as Node3D).position.distance_to(next) < 0.95:
				free = false
		if free:
			next.y = g(next.x, next.z)
			b.position = next
			moved = true
	_grind -= delta
	if moved and _grind < 0.0:
		_grind = rng.randf_range(0.9, 1.7)
		var who: Node3D = _all[rng.randi() % COUNT].node
		sound("stone_drag", who.position, -9.0, rng.randf_range(0.85, 1.15), 26.0)
	if not _met and close >= COUNT - 1:
		_met = true
	if _met and hidden == COUNT - 0 or (_met and _home()):
		_leave_gift()


func _home() -> bool:
	return _all.all(func(s: Dictionary) -> bool: return (s.node as Node3D).position.is_equal_approx(s.home))


func _leave_gift() -> void:
	if _gift_out:
		return
	_gift_out = true
	var p := you()
	var at := p.limit_length(9.0)
	var c := camera()
	if c:
		var back := global_basis.inverse() * c.global_basis.z      # behind you, of course
		at = p + Vector3(back.x, 0, back.z).normalized() * 3.0
	at.y = g(at.x, at.z)
	sound("stone_drag", at, -4.0, 0.7, 30.0)
	chest(at, 3)


## Out of sight they drift home, and look outward again.
func rest() -> void:
	_calm = 2.0
	_met = false
	for s: Dictionary in _all:
		(s.node as Node3D).position = s.home
		(s.node as Node3D).rotation.y = s.yaw
