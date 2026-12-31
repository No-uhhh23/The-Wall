extends MeshInstance3D
## Lily's skirt: moss cloth over a lace petticoat, under a ring of leaf-shaped petals, down to mid-calf.
## It is a net of ROUND x ROWS points that falls by its own weight, stays outside her legs and above the
## ground (or the mattress) and never lifts far, so it lies down when she lies down and folds over her
## knees when she sits. lily_skirt.gdshader draws a smooth surface through the net. VrmBody calls step().
## All in the space of her skeleton, in the model's metres.

const ROUND := 12
const ROWS := 6
const PINNED := 2            # rings that go with the hips, under the bodice's frill
## height, half width, half depth, middle (z) of each ring as she stands
const RINGS := [[0.905, 0.088, 0.070, 0.030], [0.845, 0.142, 0.116, 0.010], [0.70, 0.198, 0.174, 0.002],
	[0.55, 0.238, 0.215, -0.004], [0.40, 0.264, 0.243, -0.006], [0.255, 0.286, 0.266, -0.008]]
const GRAVITY := 7.0
const KEEP := 0.90           # of its speed, each 1/60 s
const HOLD := 0.16           # how firmly it keeps to its bell shape round her legs, each 1/60 s; up and down it hangs free
const TRAIL := 0.55          # how much it trails behind her as she moves
const TRAIL_MOST := 1.6
const FAR := 14.0            # further off than this it moves 20 times a second
const ROOM := 0.020          # between skin and cloth

static var _made: ArrayMesh
static var _mats: Array[ShaderMaterial] = []
static var _rest: PackedVector3Array
static var _out: PackedVector3Array      # which way each strip faces

var skel: Skeleton3D
var _net: PackedVector3Array
var _was: PackedVector3Array
var _hips := -1
var _legs := PackedInt32Array()     # left thigh, shin, foot, right thigh, shin, foot
var _legs_rest: Array[Transform3D] = []
var _leg_at: Array[Vector3] = []    # where each thigh hangs
var _knee := 0.4
var _left := 1.0             # which way her left is
var _own: Array[ShaderMaterial] = []
var _owed := 0.0            # time not worked out yet
var _dt := 1.0 / 60.0
var _at := Vector3.INF
var steed: MountRig          # what she sits on, or null (VrmBody says)
var _back: Dictionary        # its measured back (RideCloth)
var _to_back := Transform3D()


static func on(sk: Skeleton3D, names: Dictionary) -> MeshInstance3D:
	var s: MeshInstance3D = load("res://scripts/characters/lily_skirt.gd").new()
	s.name = "LilySkirt"
	s.skel = sk
	s._hips = sk.find_bone(String(names.hips))
	for side: String in ["left", "right"]:
		for part: String in ["UpperLeg", "LowerLeg", "Foot"]:
			s._legs.append(sk.find_bone(String(names[side + part])))
	for b: int in s._legs:
		s._legs_rest.append(sk.get_bone_global_rest(b).affine_inverse())
	for k: int in [0, 3]:
		s._leg_at.append((sk.get_bone_global_rest(s._legs[k]).origin + sk.get_bone_global_rest(s._legs[k + 1]).origin) * 0.5)
	s._knee = sk.get_bone_global_rest(s._legs[1]).origin.y
	s._left = signf(sk.get_bone_global_rest(s._legs[0]).origin.x)
	s.mesh = cloth()
	for m in _mats:
		s._own.append(m.duplicate())
	for i in s._own.size():
		s.set_surface_override_material(i, s._own[i])
	s.custom_aabb = AABB(Vector3(-1, -0.6, -1), Vector3(2, 2.2, 2))     # the shader moves the points
	sk.add_child(s)
	s.settle()
	return s


## Lets it fall into place at once: when it is put on, and after a jump from one pose to another.
func settle() -> void:
	var to := _turned()
	_net = PackedVector3Array()
	for p in _rest:
		_net.append(to * p)
	_was = _net.duplicate()
	for i in 24:
		_step(1.0 / 60.0, Vector3.ZERO)
	_was = _net.duplicate()
	_show()


## Out of sight under a quilt, or back again.
func tucked(on: bool) -> void:
	if visible == on:
		visible = not on
		if not on:
			settle()


func step(delta: float) -> void:
	if delta <= 0.0 or not visible:
		return
	_owed += delta
	var cam := get_viewport().get_camera_3d()
	if _owed < 0.05 and cam and cam.global_position.distance_squared_to(skel.global_position) > FAR * FAR:
		return
	delta = _owed
	_owed = 0.0
	var here := skel.global_position
	var moved := (here - _at) / delta if _at != Vector3.INF else Vector3.ZERO
	_at = here
	if moved.length() > 30.0:      # set down somewhere else
		settle()
		return
	if steed:
		_ridden(delta, moved)
		return
	moved.y *= 0.15                # a jump or a fall hardly lifts it
	_step(minf(delta, 1.0 / 25.0), skel.global_basis.orthonormalized().inverse() * (-moved * TRAIL).limit_length(TRAIL_MOST))
	_show()


## In the saddle: the mount's own back is under it, the ground isn't, and it feels the stride and the wind of the ride.
func _ridden(delta: float, moved: Vector3) -> void:
	_back = RideCloth.back_of(String(steed.look.get("id", "")))
	if not _back.is_empty():
		_to_back = Transform3D(Basis(), Vector3(0, RideCloth.DEEP, 0) - (_back.seat as Vector3)) * steed.trunk().affine_inverse() * skel.global_transform
	var t := Time.get_ticks_msec() * 0.001
	var air := -moved * 0.35 + Vector3(sin(t * 0.8) * 0.5, 0.0, cos(t * 0.6) * 0.5)
	air += Vector3(sin(t * 9.0), 0.6 * sin(t * 13.0), 0.0) * minf(moved.length(), 14.0) * 0.06
	_step(minf(delta, 1.0 / 25.0), skel.global_basis.orthonormalized().inverse() * air.limit_length(3.2))
	_show()


func _off_back(p: Vector3) -> Vector3:
	var q := _to_back * p
	var out := RideCloth.reach(_back.rad, q.x, q.y, q.z)
	var r := sqrt(q.x * q.x + q.y * q.y)
	if out <= 0.0 or r >= out + ROOM:
		return p
	var k := (out + ROOM) / maxf(r, 0.001)
	return _to_back.affine_inverse() * Vector3(q.x * k, q.y * k, q.z)


func _turned() -> Transform3D:
	return skel.get_bone_global_pose(_hips) * skel.get_bone_global_rest(_hips).affine_inverse()


func _show() -> void:
	for m in _own:
		m.set_shader_parameter("net", _net)


func _step(dt: float, wind: Vector3) -> void:
	var hips := _turned()
	var up := (skel.global_basis.orthonormalized().inverse() * Vector3.UP).normalized() if is_inside_tree() else Vector3.UP
	var ticks := dt * 60.0
	var hold := 1.0 - pow(1.0 - HOLD, ticks)
	var keep := pow(KEEP, ticks) * dt / _dt
	_dt = dt
	var fall := (up * -GRAVITY + wind * 3.0) * dt * dt
	# her legs and seat, as rounded bars: from, along, 1 / length squared, thickness at both ends
	var bars := []
	var j: Array[Vector3] = []
	var turned: Array[Transform3D] = []      # how each thigh and shin has turned from where she stands
	for k in 6:
		var pose := skel.get_bone_global_pose(_legs[k])
		j.append(pose.origin)
		turned.append(pose * _legs_rest[k])
	for s in [0, 3]:
		for k: Array in [[s, s + 1, 0.082, 0.060], [s + 1, s + 2, 0.060, 0.050]]:
			var d: Vector3 = j[k[1]] - j[k[0]]
			bars.append([j[k[0]], d, 1.0 / maxf(d.length_squared(), 0.0001), k[2] + ROOM, k[3] + ROOM])
	# the cloth spans the gap between her legs, it does not drop into it
	for k: Array in [[0, 1, 0.075, 0.055], [1, 2, 0.050, 0.035]]:
		var from := (j[k[0]] + j[k[0] + 3]) * 0.5
		var d := (j[k[1]] + j[k[1] + 3]) * 0.5 - from
		bars.append([from, d, 1.0 / maxf(d.length_squared(), 0.0001), k[2] + ROOM, k[3] + ROOM])
	var across := j[3] - j[0]
	bars.append([j[0], across, 1.0 / maxf(across.length_squared(), 0.0001), 0.085 + ROOM, 0.085 + ROOM])
	var raised: Array[float] = []            # 1 = this thigh is up, as on a chair
	for s in [0, 3]:
		raised.append(smoothstep(0.75, 0.35, -(j[s + 1] - j[s]).normalized().dot(hips.basis.y)))
	for i in ROUND * PINNED:
		_net[i] = hips * _rest[i]
	var riding := steed != null and not _back.is_empty()
	var ground := PackedFloat32Array()
	var under: Array[bool] = []              # she lies on this side of it
	for i in range(ROUND * PINNED, ROUND * ROWS):
		var q := _rest[i]
		var stood := hips * q
		var side: Vector3 = _out[i % ROUND]
		var out := hips.basis * side
		# where each leg would carry this point of the cloth: along with it outward, less so inward
		var low := smoothstep(_knee + 0.07, _knee - 0.07, q.y) * (0.8 if side.z > 0.0 else 1.0)
		var by: Array[Vector3] = []
		for s in 2:
			var near := q
			if raised[s] > 0.0:            # over a lifted leg the cloth lies close
				var hip: Vector3 = _leg_at[s]
				var r := Vector3(q.x - hip.x, 0, q.z - hip.z)
				near = q.lerp(Vector3(hip.x, q.y, hip.z) + r.limit_length(lerpf(0.128, 0.19, low)), raised[s])
			var d := (turned[s * 3] * near).lerp(turned[s * 3 + 1] * near, low) - stood
			var inward := minf(d.dot(out), 0.0)
			by.append(d - out * inward * 0.65 * (1.0 - raised[s]))
		var left := smoothstep(-0.10, 0.10, q.x * _left)
		# in the middle it goes with the leg that pushes it further out
		var push := (by[0] - by[1]).dot(out) * 9.0
		left = lerpf(left, smoothstep(-1.0, 1.0, push), 1.0 - absf(left * 2.0 - 1.0))
		var want := stood + by[1].lerp(by[0], left)
		var high := lerpf(raised[1], raised[0], left)
		var p := _net[i]
		var speed := (p - _was[i]) * keep
		_was[i] = p
		p += speed.limit_length(0.08) + fall
		var off := want - p
		var rise := up * off.dot(up)
		p += (off - rise) * hold * (0.45 if riding else 1.0)
		p += rise * minf(hold * 2.5, 1.0) * high * (1.0 - low * 0.8)      # laid over her lap, and what she sits on
		_net[i] = p
		# on the ground the upper side lies on the under side
		ground.append(0.010 + 0.03 * clampf(out.dot(up) + 0.4, 0.0, 1.0))
		under.append(out.dot(up) < -0.35)
	for turn in (1 if ticks < 0.95 and not riding else 2):      # often enough, once is as good
		for i in range(ROUND * PINNED, ROUND * ROWS):
			var p := _net[i]
			# as long as it was cut, no longer; and never bunched up to much less
			var above := _net[i - ROUND]
			var d := p - above
			var want := _rest[i].distance_to(_rest[i - ROUND])
			var l := d.length()
			if l > want or l < want * 0.86:
				p = above + d * (clampf(l, want * 0.86, want) / maxf(l, 0.0001))
			# the ring hardly stretches
			for side in 2:
				var n := i + 1 if side == 0 else i - 1
				if side == 0 and n % ROUND == 0:
					n -= ROUND
				elif side == 1 and i % ROUND == 0:
					n += ROUND
				var gap := p - _net[n]
				var wide := _rest[i].distance_to(_rest[n]) * 1.15
				var g := gap.length()
				if g > wide:
					var give := gap * ((g - wide) / g * 0.5)
					p -= give
					if n >= ROUND * PINNED:
						_net[n] += give
			var low := p.dot(up) - ground[i - ROUND * PINNED]          # the ground, or what she lies on
			if under[i - ROUND * PINNED] and not riding:
				_net[i] = p - up * low
				continue
			for bar: Array in bars:
				var t := clampf((p - bar[0]).dot(bar[1]) * bar[2], 0.0, 1.0)
				var r := lerpf(bar[3], bar[4], t)
				var away: Vector3 = p - (bar[0] + bar[1] * t)
				var far := away.length_squared()
				if far < r * r:
					p += away * (r / maxf(sqrt(far), 0.0001) - 1.0)
			if riding:
				_net[i] = _off_back(p)
				continue
			low = p.dot(up) - ground[i - ROUND * PINNED]
			if low < 0.0:
				p -= up * low
			_net[i] = p


## The three layers, each a strip round her. Their points are placed by the shader.
static func cloth() -> ArrayMesh:
	if _made:
		return _made
	_rest = PackedVector3Array()
	_out = PackedVector3Array()
	for c in ROUND:
		_out.append(Vector3(sin(TAU * c / ROUND), 0, cos(TAU * c / ROUND)))
	for r: Array in RINGS:
		for c in ROUND:
			var a := TAU * c / ROUND
			_rest.append(Vector3(sin(a) * r[1], r[0], cos(a) * r[2] + r[3]))
	var out := ArrayMesh.new()
	# picture, times round, from and to on the net, how far out, folds, glint
	for l: Array in [["lace", 8, 0.45, 1.0, -0.004, 0.012, 0.0], ["skirt", 4, 0.0, 0.955, 0.004, 0.011, 0.35], ["petals", 4, 0.0, 0.60, 0.013, 0.005, 0.35]]:
		var across := 144
		var down := 22 if l[0] == "skirt" else 14
		var v := PackedVector3Array()
		var n := PackedVector3Array()
		var uv := PackedVector2Array()
		var uv2 := PackedVector2Array()
		var idx := PackedInt32Array()
		for y in down + 1:
			for x in across + 1:
				var u := float(x) / across
				var t := float(y) / down
				uv.append(Vector2(u * l[1], t * 0.998 + 0.001))
				uv2.append(Vector2(u, lerpf(l[2], l[3], t)))
				v.append(Vector3(sin(u * TAU) * 0.25, 0.9 - t * 0.6, cos(u * TAU) * 0.25))
				n.append(Vector3(sin(u * TAU), 0, cos(u * TAU)))
				if x < across and y < down:
					var k := y * (across + 1) + x
					idx.append_array([k, k + 1, k + across + 1, k + 1, k + across + 2, k + across + 1])
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_TEX_UV] = uv
		arr[Mesh.ARRAY_TEX_UV2] = uv2
		arr[Mesh.ARRAY_INDEX] = idx
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var m := ShaderMaterial.new()
		m.shader = preload("res://scenes/characters/materials/lily_skirt.gdshader")
		m.set_shader_parameter("tex", load("res://art/lily/dress/%s.png" % l[0]))
		m.set_shader_parameter("lift", l[4])
		m.set_shader_parameter("deep", l[5])
		m.set_shader_parameter("glint", l[6])
		m.set_shader_parameter("cast_shadow_softness", 0.4)
		m.set_shader_parameter("rim_strength", 0.15)
		m.set_shader_parameter("shadow_fill", 0.42)
		m.set_shader_parameter("shadow_tint", Color(0.46, 0.48, 0.52))     # moss stays moss in the shade
		_mats.append(m)
	_made = out
	return _made
