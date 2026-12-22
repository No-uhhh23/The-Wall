extends RefCounted
## Closes a person's fingers. The base bodies carry a full set of finger bones;
## VrmBody makes one of these for them, PoseDriver says what each hand holds.
##
##   grip.hold("r", 0.016)    round something 16 mm thick from its middle out
##   grip.hold("r", 0.0)      a fist
##   grip.hold("r", -1.0)     empty: the fingers hang a little bent
##
## The bend of every joint comes from the thickness: each finger bone lies
## against the haft, so a dagger is held tighter than a maul. Bones are only
## touched while a hand opens or closes.
##
## Hand frame (the T-pose, right hand): fingers -X, back of the hand +Y, thumb
## side +Z. The left hand is its mirror image.

const FINGERS := ["Index", "Middle", "Ring", "Little"]
const JOINTS := ["Proximal", "Intermediate", "Distal"]
const LOOSE := [[0.16, 0.24, 0.16], [0.24, 0.32, 0.2], [0.32, 0.38, 0.24], [0.4, 0.42, 0.28]]
const CLOSE_TIME := 0.09
## Shares of the wrist-to-knuckle length: flesh round a finger bone, where across
## the palm a haft lies, how deep the palm is there.
const FLESH := 0.13
const LIES := 0.86
const PALM := 0.07

var knuckle := 0.08                  # wrist to middle knuckle, metres as drawn (before CharacterLook.tall)
var _skel: Skeleton3D
var _size := 1.0
var _hands := {}                     # "l"/"r" -> {want, r, k, bones}


func _init(skel: Skeleton3D, names: Dictionary, size: float) -> void:
	_skel = skel
	_size = size
	for s: String in ["r", "l"]:
		var side := "right" if s == "r" else "left"
		var hand := skel.find_bone(String(names.get(side + "Hand", "")))
		var mid := skel.find_bone(String(names.get(side + "MiddleProximal", "")))
		if hand < 0 or mid < 0:
			continue
		var h := {"want": 0.0, "k": 0.0, "r": 0.016, "len": skel.get_bone_rest(mid).origin.length(), "fingers": [], "thumb": [],
			"to_hand": skel.get_bone_global_rest(hand).basis.orthonormalized().inverse()}
		for f: String in FINGERS:
			var chain := []
			for j: String in JOINTS:
				chain.append(skel.find_bone(String(names.get(side + f + j, ""))))
			h.fingers.append(chain)
		for j: String in ["Metacarpal", "Proximal", "Distal"]:
			h.thumb.append(skel.find_bone(String(names.get(side + "Thumb" + j, ""))))
		_hands[s] = h
		knuckle = float(h.len) * size * skel.get_bone_pose_scale(hand).x
		_pose(s)


func hold(s: String, radius: float) -> void:
	var h: Dictionary = _hands.get(s, {})
	if h.is_empty():
		return
	h.want = 1.0 if radius >= 0.0 else 0.0
	if radius >= 0.0 and not is_equal_approx(float(h.r), radius):
		h.r = radius
		if float(h.k) > 0.0:
			_pose(s)


func tick(delta: float) -> void:
	for s: String in _hands:
		var h: Dictionary = _hands[s]
		if h.k != h.want:
			h.k = move_toward(h.k, h.want, delta / CLOSE_TIME)
			_pose(s)


## Where the middle of a haft of this thickness lies, seen from the hand pivot
## (fingers -Y, thumb -Z, and the palm of the right hand faces -X).
static func seat(s: String, radius: float, knuckle_len: float) -> Vector3:
	return Vector3((-1.0 if s == "r" else 1.0) * (radius + knuckle_len * PALM), -knuckle_len * LIES, 0.0)


func _pose(s: String) -> void:
	var h: Dictionary = _hands[s]
	var K: float = h.len
	var k := smoothstep(0.0, 1.0, float(h.k))
	var R: float = float(h.r) / maxf(_size, 0.01) + K * FLESH
	var m := 1.0 if s == "r" else -1.0
	var inv: Basis = h.to_hand
	for f in FINGERS.size():
		var chain: Array = h.fingers[f]
		if -1 in chain:
			continue
		var l1 := _skel.get_bone_rest(chain[1]).origin.length()
		var l2 := _skel.get_bone_rest(chain[2]).origin.length()
		var out := absf(_skel.get_bone_rest(chain[0]).origin.x) - K * LIES     # knuckle past the middle of the haft
		var bend := [atan(maxf(out, 0.0) / R) + atan(l1 * 0.5 / R), atan(l1 * 0.5 / R) + atan(l2 * 0.5 / R), atan(l2 * 0.5 / R) + atan(l2 * 0.42 / R)]
		for j in 3:
			var rest := _skel.get_bone_global_rest(chain[j]).basis.orthonormalized()
			var axis := (rest.inverse() * inv.inverse() * Vector3(0, 0, m)).normalized()
			var a := lerpf(LOOSE[f][j], bend[j], k)
			_skel.set_bone_pose_rotation(chain[j], _skel.get_bone_rest(chain[j]).basis.get_rotation_quaternion() * Quaternion(axis, a))
	if -1 in h.thumb:
		return
	# The thumb comes round the other side of the haft, close against it beside the first finger.
	var haft := Vector3(-K * LIES, -float(h.r) / maxf(_size, 0.01) - K * PALM, 0.0)
	var round_it := float(h.r) / maxf(_size, 0.01) + K * 0.12
	var from := _skel.get_bone_rest(h.thumb[0]).origin
	from.x = -absf(from.x)
	var ways := []
	for t: Array in [[Vector3(0.9, -0.45, 0), 1], [Vector3(-0.4, -0.92, 0), 2], [Vector3(-1.05, 0.1, 0), 2]]:
		var to := haft + (t[0] as Vector3) * round_it
		var long := _skel.get_bone_rest(h.thumb[t[1]]).origin.length()
		var way := Vector3(to.x - from.x, to.y - from.y, 0.0)
		# what is left of the bone's length goes up along the haft, on the first joint only
		if ways.is_empty():
			way.z = sqrt(maxf(long * long - way.length_squared(), long * long * 0.12))
		else:
			way.z = -long * 0.12
		way = way.normalized()
		ways.append(way)
		from += way * long
	var loose := [Vector3(-0.62, -0.42, 0.66), Vector3(-0.8, -0.42, 0.42), Vector3(-0.88, -0.42, 0.24)]
	var up := Basis.IDENTITY       # the parent's turn, in the hand's frame
	for j in 3:
		var rest := _skel.get_bone_rest(h.thumb[j]).basis.orthonormalized()
		var along := _skel.get_bone_rest(h.thumb[mini(j + 1, 2)]).origin.normalized()
		var here := up * rest
		var way := (loose[j] as Vector3).lerp(ways[j], k).normalized()
		way.x *= m
		var got := Basis(Quaternion((here * along).normalized(), (inv * way).normalized())) * here
		_skel.set_bone_pose_rotation(h.thumb[j], (up.inverse() * got).get_rotation_quaternion())
		up = got
