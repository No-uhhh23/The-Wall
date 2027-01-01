class_name RideCloth
extends RefCounted
## What hangs on somebody in the saddle: the skirt of a coat or gown, and the cape.
##
## Each is a coarse net of points with the weight, the wind and the length of the real cloth. It hangs from the hips
## (the cape from the shoulders), which the mount's stride throws about (RiderMotion), and lies on what is really
## under it: the mount's own back, measured with its saddle on (tools/bake_riding.gd), the legs, the tail. No thread
## of it gets longer than it was cut; where the net is pushed together the shader lays the spare cloth in folds.
##
## The nets are worked out sixty times a second in a frame that travels with the mount, so speed can't pull them
## apart: it only comes in as wind and as push. ClothDriver runs this; cloth_flow.gdshaderinc (cloth_ride) draws every
## garment through its net, which it reads from one small picture that all riders share (the global `ride_net`).

const BACKS := "res://models/mounts/backs.res"
const CUTS := "res://models/people/cuts.res"

# The measured backs: rings round the trunk, from AHEAD metres before the saddle's middle, LONG metres to the tail.
const ANGLES := 48
const SLICES := 48
const AHEAD := 0.7
const LONG := 2.3
const DEEP := 0.30             # the rings' middle lies this far under the saddle's top

# The nets.
const ROUND := 16              # skirt: columns all round, from the back over the right side
const ROWS := 6
const CAPE_WIDE := 9
const CAPE_LONG := 8
const PINNED := 2              # the cape's rows that stay on the shoulders

# The shared picture: a block of rows for each rider.
const SLOTS := 8
const BLOCK := ROWS + CAPE_LONG + 1

const STEP := 1.0 / 60.0
const FOLLOW := [1.0, 0.9, 0.65, 0.4, 0.2, 0.1]
const TURNS := 4               # how often the threads are put right each step
const GRAVITY := 9.8
const KEEP := 0.95            # of its speed, each step
const CATCH := 1.0             # wind: metres a second a second for each metre a second of air, square on
const SHELTER := 20.0          # the faster the air, the more of it goes round them: here half of it does
const SLIP := 0.16             # and along the cloth
const SKIRT_KEEP := 0.968        # skirts and coats are heavier stuff than cloaks: they swing longer, and the wind lifts them less
const SKIRT_CATCH := 0.5
const SKIRT_WEIGHT := 1.45
const HEFT := 1.5             # how much of the mount's own push it feels
const SKIRT_GAP := 0.012
const OVER := 0.060            # the cape's net over the skirt's
const CAPE_GAP := 0.058        # over the skirt

static var _backs: Dictionary
static var _cuts: Dictionary
static var _texels: PackedFloat32Array
static var _picture: ImageTexture
static var _taken: Array = []          # slot -> WeakRef of the RideCloth in it

static var at_once := false    # tests: no worker, every step in its own frame

var slot := -1
var weight := 0.0              # how far the clothes have gone over from hanging to lying on the mount
var sheet := false             # the cape is a class cloak (its net is kept in the chest's space)
var skirt := PackedVector3Array()      # where the points are, in the frame that travels with the mount
var cape := PackedVector3Array()
var cost := 0                  # tests: microseconds the last frame took
var strain := 0.0              # tests: the longest any thread was at the last step, against how it was cut

var _look: CharacterLook
var _rig: MountRig
var _back: Dictionary
var _rad: PackedFloat32Array
var _wide: PackedFloat32Array          # skirt: rest radius of every point
var _long := 0.0
var _lee := 1.0
var _stop := INF               # rocks so high that cloth comes up against them: this far behind the saddle's middle
var _cut: PackedVector3Array           # cape: at rest, in the chest's space
var _shape := Vector4.ZERO             # cape: from, to, top, length (garments)
var _skirt_was := PackedVector3Array()
var _cape_was := PackedVector3Array()
var _skirt_old := PackedVector3Array() # the step before, to draw between two steps
var _cape_old := PackedVector3Array()
var _down := PackedFloat32Array()      # rest lengths: to the point above, to the next one round
var _along := PackedFloat32Array()
var _cape_down := PackedFloat32Array()
var _cape_along := PackedFloat32Array()
var _skirt_out := PackedVector3Array() # which way the skirt faces at each point
var _over := PackedInt32Array()        # cape: the point of the skirt that hangs under this one, or -1
var _worn := -1                        # what the nets were cut from
var _owed := 0.0
var _t := randf() * 40.0
var _at := Vector3.INF
var _vel := Vector3.ZERO
var _push := Vector3.ZERO
var _cape_pull := Vector3.ZERO
var _heave := 0.0                      # the stride, for the skirt's hem (RiderMotion.heave)
var _bars: Array = []                  # legs and tail this step: [from, along, 1 / length squared, radius, radius]
var _task := -1
var _shown_skirt: Array = [PackedVector3Array(), PackedVector3Array()]      # the last two steps that are finished
var _shown_cape: Array = [PackedVector3Array(), PackedVector3Array()]
var _shown_lap := Vector3.ZERO
var _shown_owed := 0.0
var _body_now := Transform3D()
var _lift := 0.0                     # -1..1: they come down and the air gets under the cloth, or they go up and it hangs behind
var _lap := Vector3.ZERO               # between the hip joints, and which way right is
var _right := Vector3.RIGHT
var _open := ROWS                      # from this row down a coat is cut open in front: column 8 is only air there
var _fore := Vector3.FORWARD
var _body := Transform3D()             # the mount's trunk in the travelling frame
var _body_in := Transform3D()


static func numbers() -> void:
	if _backs.is_empty():
		var res: Resource = load(BACKS)
		_backs = res.get_meta("backs")
		_cuts = (load(CUTS) as Resource).get_meta("cuts")
		RenderingServer.global_shader_parameter_set(&"ride_backs", ImageTexture.create_from_image(res.get_meta("strip")))
		_texels.resize(ROUND * BLOCK * SLOTS * 4)
		_picture = ImageTexture.create_from_image(_image())
		RenderingServer.global_shader_parameter_set(&"ride_net", _picture)
		for i in SLOTS:
			_taken.append(null)


static func back_of(id: String) -> Dictionary:
	numbers()
	return _backs.get(id, {})


static func _image() -> Image:
	return Image.create_from_data(ROUND, BLOCK * SLOTS, false, Image.FORMAT_RGBAF, _texels.to_byte_array())


func _init(look: CharacterLook, rig: MountRig) -> void:
	numbers()
	_look = look
	_rig = rig
	_back = _backs.get(String(rig.look.get("id", "")), {})
	if _back.is_empty():
		return
	_rad = _back.drape
	# Rocks or folded wings standing up behind the saddle: the air banks up before them and lies still.
	var wall := 0.0
	for r in range(int((AHEAD + 0.4) / LONG * SLICES), int((AHEAD + 1.0) / LONG * SLICES)):
		for k in range(-6, 7):
			var high := _rad[r * ANGLES + posmod(k, ANGLES)] - DEEP
			wall = maxf(wall, high)
			if high > 0.16 and k == 0:
				_stop = minf(_stop, r * LONG / (SLICES - 1) - AHEAD)
	if wall < 0.30:
		_stop = INF
	_lee = lerpf(1.0, 0.08, smoothstep(0.12, 0.38, wall))
	for i in SLOTS:
		if _taken[i] == null or (_taken[i] as WeakRef).get_ref() == null:
			slot = i
			_taken[i] = weakref(self)
			break


func leave() -> void:
	settle()
	if slot >= 0:
		_taken[slot] = null
	slot = -1


## Waits for the worker, if it is at it.
func settle() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)


func _steps(n: int, hang: Transform3D, C: Transform3D, pull: Vector3, air: Vector3, tall: float, trunk: Array) -> void:
	for i in n:
		_t += STEP
		strain = 0.0
		if not skirt.is_empty():
			_skirt_old = skirt.duplicate()
			_step_skirt(hang, pull, air, tall)
		if not cape.is_empty():
			_cape_old = cape.duplicate()
			_step_cape(C, _cape_pull, air, tall, trunk)


func fits(rig: MountRig) -> bool:
	return rig == _rig


## The number garments are told: which block is theirs. 0 = none.
func number() -> float:
	return slot + 1.0


# ------------------------------------------------------------------ what is worn

func _dress() -> void:
	var worn := 0
	var best: Dictionary = {}
	var hood: Dictionary = {}
	for g in _look._hanging:
		if not is_instance_valid(g) or not g is MeshInstance3D or not g.visible or not (g.get_parent() as Node3D).visible:
			continue
		var c: Dictionary = _cuts.get((g as MeshInstance3D).mesh.resource_path, {})
		if c.has("skirt") and float(c.long) > float(best.get("long", 0.0)):
			best = c
			worn = hash([worn, g.mesh.resource_path])
		if c.has("cape"):
			hood = c
			worn = hash([worn, g.mesh.resource_path, 2])
	sheet = false
	var cloak := _look._cloak
	if cloak and is_instance_valid(cloak) and cloak.visible:
		var id: String = _look.cloak_cut if _look.cloak_cut != "" else _look.class_id
		hood = _cuts.get("sheet/%s/%s" % [id, _look.sex], {})
		sheet = true
		worn = hash([worn, id])
	if worn == _worn:
		return
	_worn = worn
	skirt = PackedVector3Array()
	cape = PackedVector3Array()
	_wide = PackedFloat32Array()
	_cut = PackedVector3Array()
	_long = 0.0
	_open = ROWS
	_shape = Vector4.ZERO
	if not best.is_empty():
		_wide = best.skirt
		_long = best.long
		_open = best.get("open", ROWS)
		_down.resize(_wide.size())
		_along.resize(_wide.size())
		for i in _wide.size():
			_along[i] = _rest(i).distance_to(_rest(i + 1 if i % ROUND < ROUND - 1 else i + 1 - ROUND))
			_down[i] = _rest(i).distance_to(_rest(i - ROUND)) if i >= ROUND else 0.0
	if not hood.is_empty():
		_cut = (hood.cape as PackedVector3Array).duplicate()
		if not sheet:
			_shape = Vector4(hood.cape_from, hood.cape_to, hood.cape_top, hood.cape_long)
			var d: Dictionary = CharacterLook.DIMS[_look.sex]
			for i in _cut.size():      # cut in the space of the whole body, it hangs on the chest
				_cut[i] -= Vector3(0, float(d.hip_y) + float(d.spine_y) + float(d.chest_y), 0)
		_cape_down.resize(_cut.size())
		_cape_along.resize(_cut.size())
		for i in _cut.size():
			_cape_along[i] = _cut[i].distance_to(_cut[i + 1]) if i % CAPE_WIDE < CAPE_WIDE - 1 else 0.0
			_cape_down[i] = _cut[i].distance_to(_cut[i - CAPE_WIDE]) if i >= CAPE_WIDE else 0.0


	_skirt_out.resize(_wide.size())
	_over.resize(_cut.size())
	for i in _cut.size():
		_over[i] = -1
		var from_hip := _cut[i] + Vector3(0, float(CharacterLook.DIMS[_look.sex].spine_y) + float(CharacterLook.DIMS[_look.sex].chest_y) + 0.04, 0)
		if _long > 0.0 and i >= CAPE_WIDE * PINNED and from_hip.y < -0.03:
			var row := roundi(-from_hip.y / _long * (ROWS - 1.0))
			if row >= 1:
				_over[i] = mini(row, ROWS - 1) * ROUND + posmod(roundi(atan2(from_hip.x, from_hip.z) / TAU * ROUND), ROUND)


## The skirt's top ring: in the saddle the cloth leaves the body a little above the hip joints, or it would have to climb
## back up over the thighs and show its lining.
func _pin(c: int) -> Vector3:
	return _rest(c) + Vector3(0, 0.050 + 0.008 * smoothstep(-0.2, 0.7, cos(TAU * c / ROUND)), 0)


## A point of the skirt as it hangs on somebody standing: right, up, back from between the hip joints.
func _rest(i: int) -> Vector3:
	var a := TAU * (i % ROUND) / ROUND
	return Vector3(sin(a) * _wide[i], -_long * (i / ROUND) / (ROWS - 1.0), cos(a) * _wide[i])


# ------------------------------------------------------------------ a frame

## `on`: they sit in the saddle (else on the way out of it). `wind`: the world's, metres a second.
func frame(delta: float, on: bool, wind: Vector3) -> void:
	if slot < 0 or not is_instance_valid(_rig):
		return
	var from := Time.get_ticks_usec()
	if _task < 0 or WorkerThreadPool.is_task_completed(_task):
		settle()
		_dress()
	weight = move_toward(weight, 1.0 if on else 0.0, delta * 4.0)
	var mount := _rig.get_parent() as Node3D
	var F := Transform3D(Basis(Vector3.UP, mount.global_rotation.y), mount.global_position)
	var inv := F.affine_inverse()
	var bones := _look._bones
	var hips: Node3D = bones["hips"]
	var S := inv * _look.global_transform * (hips.get_parent() as Node3D).transform      # skeleton to travelling frame
	var H := S * hips.transform
	var C := H * (bones["spine"] as Node3D).transform * (bones["chest"] as Node3D).transform
	var body := inv * _rig.trunk()
	var fresh := _at == Vector3.INF or _at.distance_to(F.origin) > 6.0
	if fresh:
		_at = F.origin
		_vel = Vector3.ZERO
		_push = Vector3.ZERO
	var L := H * (bones["thigh_l"] as Node3D).transform
	var R := H * (bones["thigh_r"] as Node3D).transform
	var KL := L * (bones["knee_l"] as Node3D).transform
	var KR := R * (bones["knee_r"] as Node3D).transform
	var al := KL * (bones["ankle_l"] as Node3D).position
	var ar := KR * (bones["ankle_r"] as Node3D).position
	var tall := H.basis.y.length()
	var hang := Transform3D(H.basis, (L.origin + R.origin) * 0.5)
	var net_new := (skirt.is_empty() and not _wide.is_empty() and _long > 0.0) or (cape.is_empty() and not _cut.is_empty())
	if fresh or net_new:
		settle()
		_body = body
		_body_in = body.affine_inverse()
		_lap = hang.origin
		_right = hang.basis.x.normalized()
		_fore = Vector3.UP.cross(_right).normalized()
		_lay(hang, C)
		_owed = STEP
	_owed = minf(_owed + delta, STEP * 3.0)
	if delta > 0.0 and not fresh:
		var v := (F.origin - _at) / delta
		var f := 1.0 - exp(-10.0 * delta)
		var was := _vel
		_vel = _vel.lerp(v, f)
		var shove := (_vel - was) / delta
		shove = Vector3(shove.x, 0, shove.z).limit_length(8.0) + Vector3(0, clampf(shove.y, -20.0, 20.0), 0)      # a tight turn at speed is several times their weight: more than cloth shows
		_push = _push.lerp(shove, 1.0 - exp(-16.0 * delta))
	_at = F.origin
	# The steps themselves are done by a worker while the picture is drawn; what it finished last is shown now.
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
	if _task < 0:
		_shown_skirt = [_skirt_old, skirt]
		_shown_cape = [_cape_old, cape]
		_shown_lap = _lap
		_shown_owed = _owed
		if _owed >= STEP:
			var turn := F.basis.transposed()
			# (the air near a hill follows the hill: riding down it does not blow up from below)
			var air := turn * (wind - _vel * Vector3(1.0, 0.25, 1.0))
			air *= _lee / (1.0 + air.length() / SHELTER)
			var pull := turn * (Vector3.DOWN * GRAVITY - _push * HEFT)
			_heave = _look.rides.heave if _look.rides else 0.0
			_cape_pull = turn * (Vector3.DOWN * GRAVITY - _push * lerpf(0.6, HEFT, smoothstep(7.5, 10.5, _vel.length())))      # at a trot a cloak would jump at every bump
			var steps := int(_owed / STEP)
			_owed -= steps * STEP
			_bars.clear()
			var sink := clampf((_lap.y - hang.origin.y) / (steps * STEP) / 0.55, -1.0, 1.0)
			_lift = lerpf(_lift, sink, 1.0 - exp(-14.0 * steps * STEP))
			_lap = hang.origin
			_right = hang.basis.x.normalized()
			_fore = Vector3.UP.cross(_right).normalized()
			_bar(L.origin, KL.origin, 0.100 * tall, 0.076 * tall)
			_bar(R.origin, KR.origin, 0.100 * tall, 0.076 * tall)
			_bar(KL.origin, al, 0.076 * tall, 0.064 * tall)
			_bar(KR.origin, ar, 0.076 * tall, 0.064 * tall)
			_bar(L.origin, R.origin, 0.1 * tall, 0.1 * tall)      # so the tail's are number 5 and 6
			for t: Array in _rig.tail_bars():
				_bar(inv * (t[0] as Vector3), inv * (t[1] as Vector3), t[2], t[3])
			_body = body
			_body_in = body.affine_inverse()
			var trunk := [hang.origin, C * Vector3(0, 0.22, 0.01), 0.142 * tall]
			if at_once:
				_steps(steps, hang, C, pull, air, tall, trunk)
				_shown_skirt = [_skirt_old, skirt]
				_shown_cape = [_cape_old, cape]
				_shown_lap = _lap
			else:
				_task = WorkerThreadPool.add_task(_steps.bind(steps, hang, C, pull, air, tall, trunk), true, "riding clothes")
	_body_now = body
	_draw(S, C, hang, clampf(_shown_owed / STEP, 0.0, 1.0))
	cost = Time.get_ticks_usec() - from


func _bar(a: Vector3, b: Vector3, ra: float, rb: float) -> void:
	var d := b - a
	_bars.append([a, d, 1.0 / maxf(d.length_squared(), 1e-4), ra, rb])


## Spread out round them, away from the legs and over the mount's back; from there it falls into place.
func _spread(p: Vector3, seat: Vector3) -> Vector3:
	var low := seat.y - p.y
	if low <= 0.0:
		return p
	var out := (p - seat) * Vector3(1, 0, 1)
	return p + Vector3.UP * low * 0.75 + out.normalized() * low * 0.65


func _lay(hang: Transform3D, C: Transform3D) -> void:
	skirt = PackedVector3Array()
	cape = PackedVector3Array()
	if _long > 0.0 and not _wide.is_empty():
		for i in _wide.size():
			skirt.append(_clear(_spread(hang * _rest(i), hang.origin), SKIRT_GAP) if i >= ROUND else hang * _pin(i))
	for i in _cut.size():
		cape.append(_clear(_spread(C * _cut[i], hang.origin + Vector3.UP * 0.1), CAPE_GAP) if i >= CAPE_WIDE * PINNED else C * _cut[i])
	_skirt_was = skirt.duplicate()
	_cape_was = cape.duplicate()
	_skirt_old = skirt.duplicate()
	_cape_old = cape.duplicate()


# ------------------------------------------------------------------ what it lies on

## How far out the back is, this way from its middle. 0 = there is none.
static func reach(rad: PackedFloat32Array, x: float, y: float, z: float) -> float:
	var s := (z + AHEAD) / LONG * (SLICES - 1)
	if s < 0.0 or s >= SLICES - 1:
		return 0.0
	var r := int(s)
	var a := fposmod(atan2(x, y) / TAU, 1.0) * ANGLES
	var k := int(a) % ANGLES
	var j := (k + 1) % ANGLES
	a -= floorf(a)
	s -= r
	r *= ANGLES
	return lerpf(lerpf(rad[r + k], rad[r + j], a), lerpf(rad[r + ANGLES + k], rad[r + ANGLES + j], a), s)


## A point of the travelling frame, put outside the mount.
func _clear(p: Vector3, gap: float) -> Vector3:
	var q := _body_in * p - (_back.seat as Vector3)
	q.y += DEEP
	if q.z > _stop - gap:
		p -= _body.basis.z * (q.z - _stop + gap)
		q.z = _stop - gap
	var out := reach(_rad, q.x, q.y, q.z)
	if out <= 0.0:
		return p
	var r := sqrt(q.x * q.x + q.y * q.y)
	if r >= out + gap:
		return p
	return p + _body.basis * (Vector3(q.x, q.y, 0.0) * ((out + gap - r) / maxf(r, 0.001)))


# ------------------------------------------------------------------ a step

func _step_skirt(hang: Transform3D, pull: Vector3, air: Vector3, tall: float) -> void:
	var n := skirt.size()
	for c in ROUND:
		skirt[c] = hang * _pin(c)
	var fall := pull * STEP * STEP * SKIRT_WEIGHT
	var blow := air.length()
	var full := smoothstep(0.25, 0.29, _wide[n - ROUND / 2])      # a gown is wide in front too and covers the thighs, a coat's front is narrow
	var calm := 1.0 - smoothstep(5.0, 10.0, blow)
	var fast := smoothstep(5.5, 9.0, blow)
	var gust := 0.7 + 0.5 * sin(_t * 2.3) * sin(_t * 0.9 + 2.0)
	var reach_on := maxf(full, 0.5 * calm if _open < ROWS - 1 else 0.0)      # at speed a coat streams back off the thighs
	var room := maxf(_stop - 0.10 - (_body_in * _lap - (_back.seat as Vector3)).z, 0.05) if _stop < INF else INF
	for i in range(ROUND, n):
		var c := i % ROUND
		var p := skirt[i]
		var right := skirt[i + 1 if c < ROUND - 1 else i + 1 - ROUND] - skirt[i - 1 if c > 0 else i - 1 + ROUND]
		var down := (skirt[i + ROUND] if i + ROUND < n else p) - skirt[i - ROUND]
		var out := down.cross(right).normalized()
		_skirt_out[i] = out
		var v := p - _skirt_was[i]
		# the mount's neck and the rider's own lap keep the wind off the front
		var fore := cos(TAU * (c - ROUND / 2) / ROUND)
		var lee := 1.0 - 0.94 * smoothstep(-0.55, 0.75, fore)
		var row := i / ROUND
		if row >= _open:                # a coat's open front lets the wind in
			lee = maxf(lee, 0.55 * fast)
		var u := air * lee - v / STEP
		# little gusts that run down and round the cloth
		var flap := sin(_t * 9.0 - row * 0.9 + c * 1.5) + 0.7 * sin(_t * 17.3 - row * 1.7 - c * 2.7)
		var acc := out * (u.dot(out) * SKIRT_CATCH + flap * blow * lee * (0.17 + 0.28 * maxf(row - 1, 0) * fast)) + u * SLIP * (1.0 + 1.2 * fast)
		_skirt_was[i] = p
		acc += (hang.basis.x.normalized() * sin(TAU * c / ROUND) * 0.8 + Vector3.UP * 0.7) * _lift * 5.0 * row * lee
		acc += air / maxf(blow, 0.1) * fast * lee * 5.0 * row      # it streams out behind them
		# and the tails fly: up off the rump and down again, in waves that grow towards the hem
		var tail := fast * smoothstep(0.75, -0.15, fore) * (row - 1) / (ROWS - 2.0)
		if tail > 0.0:
			acc += (Vector3.UP * (lerpf(18.0, 10.0, full) * gust + lerpf(24.0, 0.0, full) * sin(_t * 7.3 - row * 0.8 + (0.5 if c > ROUND / 2 else 0.0))) + air / maxf(blow, 0.1) * 5.0 + out * sin(_t * 9.5 - row * 1.1 + c * 0.7) * lerpf(56.0, 30.0, full)) * tail
		# every bound throws the hem up and lets it drop again
		acc += (Vector3.UP * lerpf(34.0, 22.0, full) + out * 18.0) * _heave * (1.0 - smoothstep(0.1, 0.9, fore)) * row / (ROWS - 1.0)
		p += v * SKIRT_KEEP + fall * (1.0 - 0.35 * fast) + acc * STEP * STEP
		# each half keeps to its own side of the mount: over the lap it hangs down past both knees
		var a := TAU * c / ROUND
		var aside := sin(a) * _wide[i] * tall * (0.75 if cos(a) < 0.0 else 0.55)
		if row >= _open and fore > 0.0 and c != ROUND / 2:
			aside = signf(aside) * maxf(absf(aside), 0.17 * tall * calm)      # an open coat falls to both sides of the pommel
		# at speed the wind has the tails: slow swells run down them, and nothing but the cloth itself holds their shape
		var swell := sin(_t * 8.0 - row * 0.95 + c * 0.75 + (1.6 if a > PI else 0.0)) * fast * lee * row / (ROWS - 1.0)
		aside *= 1.0 + 0.35 * swell - 0.32 * fast * lee * row / (ROWS - 1.0)
		var off := aside - (p - _lap).dot(_right)
		if off * signf(aside) > 0.0 or c % (ROUND / 2) == 0:
			p += _right * off * ((0.16 - 0.09 * fast) if cos(a) < 0.0 else 0.06)
		if fore > -0.1:                 # and those knees hold it down: it doesn't fly up in their face
			p.y = minf(p.y, _lap.y + 0.10 * tall)
		# the front lies ahead over the thighs, their belly is behind it, and the back lies behind the seat
		var ahead := (p - _lap).dot(_fore) * signf(fore)
		# it never stands out like a hoop: each ring lies lower than the one above it, as far as what is under it lets it
		var high := _lap.y + (0.12 - (0.05 + 0.05 * (1.0 - absf(fore)) + (0.022 * calm if fore < 0.0 else 0.0)) * row + (0.03 * row * (1.0 - calm) if fore < 0.0 else 0.0) + 0.030 * row * _lift + 0.22 * swell + 0.05 * fast * row * lee + 0.24 * tail * gust + 0.16 * maxf(_heave, 0.0) * row / (ROWS - 1.0)) * tall
		if p.y > high:
			p.y += (high - p.y) * (0.45 if fore < 0.0 else 0.25)
		# what has got past the back of the saddle falls down behind it, onto the rump
		if fore < -0.3 and row > 2:
			p += fall * 0.8
		var least := (1.0 - 0.12 * fast) * (0.10 + (lerpf(0.05, 0.034, full) if fore > 0.0 else lerpf(0.085, 0.070 if full > 0.5 else 0.055, calm)) * row) * (reach_on if fore > 0.0 else 1.0) * tall * smoothstep(0.3, 0.75, absf(fore))
		if fore < 0.0 and _stop < INF:  # rocks close behind: what doesn't fit before them slides down the gap, it doesn't turn up against them
			least = minf(least, room)
			if row > 2:
				p.y = minf(p.y, maxf(skirt[i - ROUND].y - 0.02, p.y - 0.03))
		if ahead < least and (fore < 0.0 or reach_on > 0.0):
			p += _fore * signf(fore) * (least - ahead) * 0.3
		skirt[i] = p
	var touched := PackedByteArray()
	touched.resize(n)
	for turn in TURNS:
		for i in range(ROUND, n):
			var p := skirt[i]
			var up := skirt[i - ROUND]
			var d := p - up
			var l := d.length()
			var want := _down[i] * tall
			# in front it gathers in the lap and falls away on both sides, or it would stand out over the neck like a board
			var facing := cos(TAU * (i % ROUND - ROUND / 2) / ROUND)
			var least := 0.8 - (0.30 + 0.12 * full) * smoothstep(0.2, 0.8, facing) - 0.30 * smoothstep(0.2, 0.8, -facing)
			if l > want or l < want * least:
				var fix := d * ((clampf(l, want * least, want) - l) / maxf(l, 1e-4))
				if i < ROUND * 2:
					p += fix
				else:
					p += fix * 0.62
					skirt[i - ROUND] = up - fix * 0.38
			var j := i + 1 if i % ROUND < ROUND - 1 else i + 1 - ROUND
			d = skirt[j] - p
			l = d.length()
			want = _along[i] * tall
			if i / ROUND >= _open and (i % ROUND == ROUND / 2 or i % ROUND == ROUND / 2 - 1):
				pass                        # the two edges of an open coat go their own ways
			elif l > want or l < want * 0.50:
				var fix := d * ((l - clampf(l, want * 0.50, want)) / maxf(l, 1e-4) * 0.5)
				p += fix
				skirt[j] -= fix
			if i >= ROUND * 2:              # it bends, it doesn't fold flat on itself
				var above := skirt[i - ROUND * 2]
				d = p - above
				l = d.length()
				want = (_down[i] + _down[i - ROUND]) * tall * 0.9 * least
				if l < want:
					p += d * ((want - l) / maxf(l, 1e-4) * 0.5)
			skirt[i] = p
		if turn == TURNS - 1 or turn == 1:
			for i in range(ROUND, n):
				var p := _off_legs(_off_bars(skirt[i], SKIRT_GAP, 5, 6), SKIRT_GAP + 0.020, cos(TAU * (i % ROUND - ROUND / 2) / ROUND))
				var q := _clear(p, SKIRT_GAP)
				if q != skirt[i]:
					touched[i] = 1
				skirt[i] = q
	# Nothing is longer than it was cut, whatever pushed it.
	for i in range(ROUND, n):
		var up := skirt[i - ROUND]
		var d := skirt[i] - up
		var want := _down[i] * tall
		if d.length_squared() > want * want:
			var at := up + d.normalized() * want
			var out := _clear(at, SKIRT_GAP * 0.5)
			skirt[i] = at + (out - at).limit_length(want * 0.12)
		strain = maxf(strain, skirt[i].distance_to(up) / want)
		if touched[i]:                   # it clings a little to what it lies on
			_skirt_was[i] = _skirt_was[i].lerp(skirt[i], 0.45)


func _step_cape(C: Transform3D, pull: Vector3, air: Vector3, tall: float, trunk: Array) -> void:
	var W := CAPE_WIDE
	var n := cape.size()
	var first := W * PINNED
	for i in first:
		cape[i] = C * _cut[i]
	var fall := pull * STEP * STEP
	var blow := air.length()
	# at a gallop the air carries it: it streams out behind, and swells run down to the hem, wider the further they get
	var fast := smoothstep(6.0, 9.5, blow)
	var gust := 0.75 + 0.45 * sin(_t * 1.9) * sin(_t * 0.7 + 1.0)
	var stream := (air / maxf(blow, 0.1) * 3.0 + Vector3.UP * 4.6 * gust) * fast
	for i in range(first, n):
		var c := i % W
		var p := cape[i]
		var right := cape[i + 1 if c < W - 1 else i] - cape[i - 1 if c > 0 else i]
		var down := (cape[i + W] if i + W < n else p) - cape[i - W]
		var out := down.cross(right).normalized()
		var v := p - _cape_was[i]
		var u := air - v / STEP
		var row := i / W
		var flap := sin(_t * 9.0 - row * 1.15 + c * 0.9) + 0.6 * sin(_t * 15.1 - row * 1.8 - c * 1.7)
		var acc := out * (u.dot(out) * CATCH * 0.9 + flap * minf(blow, 8.0) * 0.09) + u * SLIP
		if fast > 0.0:
			var far := (row - 1) / float(CAPE_LONG - 2)
			acc += stream * (0.4 + far) + out * sin(_t * 10.5 - row * 1.05 + c * 0.55) * 17.0 * far * fast
		_cape_was[i] = p
		p += v * KEEP + fall + acc * STEP * STEP
		# the end of it trails, it doesn't curl up on what it lies on
		var high := cape[i - W].y + 0.012 * tall
		if row > 2 and p.y > high:
			p.y += (high - p.y) * 0.3 * (1.0 - smoothstep(7.0, 11.0, blow))
		cape[i] = p
	var t0: Vector3 = trunk[0]
	var td: Vector3 = trunk[1] - t0
	var t2 := 1.0 / td.length_squared()
	var tr: float = trunk[2] + 0.02
	var back := C.basis.z.normalized()
	var touched := PackedByteArray()
	touched.resize(n)
	var over := OVER + 0.02 * fast
	var least := lerpf(0.74, 0.70, fast)      # the air keeps it spread
	for turn in TURNS:
		for i in range(first, n):
			var p := cape[i]
			var up := cape[i - W]
			var d := p - up
			var l := d.length()
			var want := _cape_down[i] * tall
			if l > want or l < want * 0.8:
				var fix := d * ((clampf(l, want * 0.8, want) - l) / maxf(l, 1e-4))
				if i < first + W:
					p += fix
				else:
					p += fix * 0.62
					cape[i - W] = up - fix * 0.38
			if i % W < W - 1:
				d = cape[i + 1] - p
				l = d.length()
				want = _cape_along[i] * tall
				if l > want or l < want * least:
					var fix := d * ((l - clampf(l, want * least, want)) / maxf(l, 1e-4) * 0.5)
					p += fix
					cape[i + 1] -= fix
			if i % W < W - 2:               # and it is too stiff to fold up like a fan
				d = cape[i + 2] - p
				l = d.length()
				want = (_cape_along[i] + _cape_along[i + 1]) * tall * lerpf(0.86, 0.84, fast)
				if l < want:
					var fix := d * ((want - l) / maxf(l, 1e-4) * 0.3)
					p -= fix
					cape[i + 2] += fix
			if i % W == 0 or i % W == W - 1:   # nor does its edge fold over and show the lining
				var way := 1 if i % W == 0 else -1
				var flat := cape[i + way] * 2.0 - cape[i + way * 2]
				p += (flat - p) * 0.25
			var above := cape[i - W * 2]
			d = p - above
			l = d.length()
			want = (_cape_down[i] + _cape_down[i - W]) * tall * lerpf(0.80, 0.945, fast)
			if l < want:
				p += d * ((want - l) / maxf(l, 1e-4) * 0.5)
			cape[i] = p
		if turn == TURNS - 1 or turn == 1:
			for i in range(first, n):
				var p := cape[i]
				# behind the back, not through it: out of the trunk, away from the chest
				var k := clampf((p - t0).dot(td) * t2, 0.0, 1.0)
				var d := p - (t0 + td * k)
				var front := d.dot(back)
				if front < 0.0 and (i >= W * 4 or absf(d.dot(_right)) < tr * 1.35):      # never round to the front, or its edges catch between arm and lap
					d -= back * front
					p -= back * front
				var l := d.length()
				if l < tr:
					p = t0 + td * k + d * (tr / maxf(l, 0.001))
				var under := _over[i]
				if under >= 0:              # over the skirt
					var from := p - skirt[under]
					var off := from.dot(_skirt_out[under])
					if off < over and from.length_squared() < 0.03:
						p += _skirt_out[under] * minf(over - off, 0.03)
				p = _clear(_off_bars(p, CAPE_GAP, 0, 6), CAPE_GAP)
				if p != cape[i]:
					touched[i] = 1
				cape[i] = p
	for i in range(first, n):
		var up := cape[i - W]
		var d := cape[i] - up
		var want := _cape_down[i] * tall
		if d.length_squared() > want * want:
			var at := up + d.normalized() * want
			var out := _clear(at, CAPE_GAP * 0.7)
			cape[i] = at + (out - at).limit_length(want * 0.12)
		strain = maxf(strain, cape[i].distance_to(up) / want)
		if touched[i]:
			_cape_was[i] = _cape_was[i].lerp(cape[i], 0.35)


func _off_bars(p: Vector3, gap: float, first: int, last: int) -> Vector3:
	for b in range(first, mini(_bars.size(), last + 1)):
		var bar: Array = _bars[b]
		var from: Vector3 = bar[0]
		var along: Vector3 = bar[1]
		var k := clampf((p - from).dot(along) * float(bar[2]), 0.0, 1.0)
		var d := p - (from + along * k)
		var r := lerpf(bar[3], bar[4], k) + gap
		var l2 := d.length_squared()
		if l2 < r * r:
			p += d * (r / maxf(sqrt(l2), 0.001) - 1.0)
	return p


## Cloth lies over the legs, never under a thigh or between a shin and the mount: what is below or inside
## of them goes out past them. In front it spans the lap. `fore`: 1 the middle of the front .. -1 of the back; each part
## knows whether it goes over a leg or down beside it, so it can't jump between the two.
func _off_legs(p: Vector3, gap: float, fore: float) -> Vector3:
	if fore < -0.5:
		return _off_bars(p, gap, 0, 3)
	var lap := fore > 0.6
	var hand := 1.0 if (p - _lap).dot(_right) > 0.0 else -1.0
	var out := _right * hand
	for b: int in ([1, 3] if hand > 0.0 else [0, 2]):
		var bar: Array = _bars[b]
		var from: Vector3 = bar[0]
		var along: Vector3 = bar[1]
		var k := (p - from).dot(along) * float(bar[2])
		if k > 1.25 or k < -0.4:
			continue
		var past := k > 1.0                          # over the knee: there it falls in front of it
		k = clampf(k, 0.0, 1.0)
		var d := p - (from + along * k)
		var r := lerpf(bar[3], bar[4], k) + gap
		var aside := d.dot(out)
		if aside > r:
			continue
		if b < 2 and past or b >= 2 and d.dot(_right.cross(Vector3.UP)) < -r * 0.3:
			var l := d.length()
			if l < r:
				p += d * (r / maxf(l, 0.001) - 1.0)
		elif b < 2 and lap and d.y > 0.0:              # on top of the thigh, or on the lap inside it
			if aside < 0.0:
				d -= out * aside
			var l := d.length()
			if l < r:
				p += Vector3.UP * (sqrt(maxf(r * r - maxf(aside, 0.0) * maxf(aside, 0.0), 0.0)) - d.y) if aside < r * 0.7 else d * (r / maxf(l, 0.001) - 1.0)
		elif b < 2 and not lap:
			var round_it := r * sqrt(maxf(1.0 - pow(maxf(d.y, 0.0) / (r * 1.6), 2.0), 0.0))
			if d.y > -r * 2.5 and aside < round_it:
				p += out * minf(round_it - aside, 0.05)
		elif b < 2:
			if d.y > -0.40:
				if aside < -0.03 and d.y > -r * 1.5:      # just under the lap: up onto it
					p += Vector3.UP * (r - d.y) * 0.5
				elif aside >= -0.03:
					p += out * (r - aside)
		else:                                        # the shin: round its front and back it falls away
			var fro := d - out * aside
			var f2 := fro.length_squared()
			if f2 < r * r * 1.7:
				p += out * maxf(r * sqrt(1.0 - f2 / (r * r * 1.7)) - aside, 0.0)
	return p


# ------------------------------------------------------------------ for the shader

func _draw(S: Transform3D, C: Transform3D, hang: Transform3D, f: float) -> void:
	var to := S.affine_inverse()
	var o := slot * BLOCK * ROUND * 4
	# since that step the body has gone on a little: what hangs near it goes along
	var on := hang.origin - _shown_lap
	var a: PackedVector3Array = _shown_skirt[0]
	var b: PackedVector3Array = _shown_skirt[1]
	var n := b.size() if _wide.size() == b.size() else 0
	for i in n:
		var q: Vector3 = hang * (_pin(i) if i < ROUND else _rest(i))
		if i >= ROUND:              # a net is coarse, cloth isn't: every point gives a little towards those beside it
			var c := i % ROUND
			var here := a[i].lerp(b[i], f)
			if i < n - ROUND:       # and bends round a knee, not over an edge
				here = here * 0.6 + ((b[i - ROUND] if i >= ROUND * 2 else hang * _pin(c) - on) + b[i + ROUND]) * 0.2
			if i / ROUND >= _open and absi(c - ROUND / 2) < 2:
				q = here + on * FOLLOW[i / ROUND]
			else:
				q = here * 0.6 + (b[i + 1 if c < ROUND - 1 else i + 1 - ROUND] + b[i - 1 if c > 0 else i - 1 + ROUND]) * 0.2 + on * FOLLOW[i / ROUND]
		q = to * q
		_texels[o] = q.x
		_texels[o + 1] = q.y
		_texels[o + 2] = q.z
		_texels[o + 3] = _wide[i]
		o += 4
	if sheet:
		to = C.affine_inverse()
	a = _shown_cape[0]
	b = _shown_cape[1]
	n = b.size() if _cut.size() == b.size() else 0
	for i in n:
		o = ((slot * BLOCK + ROWS + i / CAPE_WIDE) * ROUND + i % CAPE_WIDE) * 4
		var q: Vector3 = C * _cut[i]
		if i >= CAPE_WIDE * PINNED:
			var c := i % CAPE_WIDE
			q = a[i].lerp(b[i], f)
			if c > 0 and c < CAPE_WIDE - 1:
				q = q * 0.6 + (b[i - 1] + b[i + 1]) * 0.2
			q += on * FOLLOW[maxi(i / CAPE_WIDE - 2, 0)]
		q = to * q
		_texels[o] = q.x
		_texels[o + 1] = q.y
		_texels[o + 2] = q.z
		_texels[o + 3] = _cape_along[i] if i % CAPE_WIDE < CAPE_WIDE - 1 else _cape_along[i - 1]
	o = (slot * BLOCK + ROWS + CAPE_LONG) * ROUND * 4
	var w := smoothstep(0.0, 1.0, weight)
	_put(o, Vector4(_long, _back.layer, w if not skirt.is_empty() else 0.0, w if not cape.is_empty() else 0.0))
	# from the garment's space to the rings round the mount's back
	var ring := Transform3D(Basis(), Vector3(0, DEEP, 0) - (_back.seat as Vector3)) * _body_now.affine_inverse()
	_rows(o + 4, ring * S)
	_rows(o + 16, ring * C)
	_put(o + 44, Vector4(_open, 0, 0, 0))
	_put(o + 28, _shape)
	var d: Dictionary = CharacterLook.DIMS[_look.sex]
	_rows(o + 32, Transform3D(Basis(), Vector3(0, float(d.hip_y) + float(d.spine_y) + float(d.chest_y), 0)) * C.affine_inverse() * S)
	_picture.update(_image())


func _put(o: int, v: Vector4) -> void:
	for i in 4:
		_texels[o + i] = v[i]


func _rows(o: int, t: Transform3D) -> void:
	for r in 3:
		_put(o + r * 4, Vector4(t.basis.x[r], t.basis.y[r], t.basis.z[r], t.origin[r]))
