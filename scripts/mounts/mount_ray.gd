extends "res://scripts/quests/towns/town_creature.gd"
## The body of a tide ray (MountRig, kind "ray"): no legs and no gait. It hangs
## in the air at the height of a saddle and swims: a wave runs out along each
## wing, the tail follows a moment later. Sculpt: tools/sculpt/town_things.py.

const HOVER := 0.92         # its belly line above the ground, at rest

const LINKS := 7            # pieces in each rein
const HORN := Vector3(0.30, 0.0, -1.24)     # where a rein is made fast, at rest

var hands: Array = []       # the rider's two, left and right; empty when nobody is up
var _reins := {}            # side -> MeshInstance3Ds, horn to hand
var _hold := {}             # side -> where that rein ends now, in our space
var _beat := 0.0
var _amp := 0.1
var _roll := 0.0
var _nose := 0.0


func setup() -> void:
	name = "Ray"
	glow = Color(0.45, 0.85, 1.0)
	_make(load(DIR + "tideray.res"))
	position.y = HOVER
	var rope := CylinderMesh.new()
	rope.top_radius = 0.0125
	rope.bottom_radius = 0.0125
	rope.height = 1.0
	rope.radial_segments = 6
	rope.rings = 1
	for s: String in ["l", "r"]:
		_reins[s] = []
		for i in LINKS:
			var m := MeshInstance3D.new()
			m.mesh = rope
			m.material_override = ArtStyle.toon(Color(0.40, 0.29, 0.16))
			add_child(m)
			_reins[s].append(m)
	# Motes come off the wing tips when it is up and moving.
	for s: String in ["l", "r"]:
		var hold := BoneAttachment3D.new()
		hold.name = "wing_" + s
		_skel.add_child(hold)
		hold.bone_name = "w%s2" % s
		var p := CPUParticles3D.new()
		p.name = "Motes"
		p.position = Vector3(0.75 if s == "r" else -0.75, 0.1, 0.65)
		p.amount = 22
		p.lifetime = 1.6
		p.local_coords = false
		p.emitting = false
		p.gravity = Vector3(0, -0.15, 0)
		p.initial_velocity_max = 0.3
		p.spread = 180.0
		var dot := SphereMesh.new()
		dot.radius = 0.022
		dot.height = 0.044
		dot.radial_segments = 6
		dot.rings = 3
		p.mesh = dot
		p.material_override = ArtStyle.glow(glow, 2.4)
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var fade := Curve.new()
		fade.add_point(Vector2(0, 1))
		fade.add_point(Vector2(1, 0))
		p.scale_amount_curve = fade
		hold.add_child(p)


## `speed` along the ground, `rise` up, `turn` radians a second, `up` 0..1 flying.
func swim(speed: float, rise: float, turn: float, up: float, delta: float) -> void:
	_t += delta
	var going := clampf(speed / 9.0, 0.0, 1.0)
	var glide := clampf((speed - 14.0) / 10.0, 0.0, 1.0) * clampf(1.0 - rise * 0.4, 0.0, 1.0)
	_beat = fmod(_beat + delta * TAU * lerpf(0.32, 0.95, going) * (1.0 + clampf(rise, 0.0, 6.0) * 0.08) * (1.0 - glide * 0.55), TAU * 100.0)
	_amp = lerpf(_amp, lerpf(0.13, 0.40, maxf(going, clampf(rise * 0.2, 0.0, 1.0))) * (1.0 - glide * 0.6), 1.0 - exp(-3.0 * delta))
	_roll = lerpf(_roll, clampf(-turn * 0.16, -0.5, 0.5) * maxf(going, up), 1.0 - exp(-3.5 * delta))
	_nose = lerpf(_nose, clampf(rise * 0.05, -0.5, 0.45), 1.0 - exp(-3.0 * delta))
	position.y = HOVER + sin(_t * 1.1) * 0.05 * (1.0 - going) - cos(_beat) * _amp * 0.14
	rotation = Vector3(_nose + sin(_beat - 0.5) * _amp * 0.07, 0, _roll)
	# Low over the ground the wings are carried higher, so the tips clear it.
	var lift := lerpf(0.10, 0.02, up)
	for s: String in ["l", "r"]:
		var m := 1.0 if s == "r" else -1.0
		var lean := _roll * 0.35 * m
		bend("w%s0" % s, Vector3(sin(_beat - 0.9) * _amp * 0.25, 0, (lift + sin(_beat) * _amp * 0.8 - lean) * m))
		bend("w%s1" % s, Vector3(sin(_beat - 1.7) * _amp * 0.35, 0, (lift * 0.6 + sin(_beat - 0.75) * _amp * 0.95) * m))
		bend("w%s2" % s, Vector3(sin(_beat - 2.4) * _amp * 0.45, 0, (0.06 + sin(_beat - 1.55) * _amp * 1.2) * m))
		var motes := _skel.get_node("wing_%s/Motes" % s) as CPUParticles3D
		motes.emitting = up > 0.5 and speed > 6.0
	var follow := clampf(turn * 0.12, -0.35, 0.35)
	for i in 4:
		bend("tail%d" % i, Vector3(sin(_beat - 1.4 - i * 0.6) * _amp * 0.22 - _nose * 0.15,
			sin(_t * 0.9 - i * 0.7) * lerpf(0.13, 0.05, going) + follow, 0))
	bend("head", Vector3(sin(_t * 0.7) * 0.03 - _nose * 0.2, clampf(turn * 0.08, -0.2, 0.2) + sin(_t * 0.37) * 0.07 * (1.0 - going), 0))
	_rein()


## The reins hang from its horns to the rider's hands, or lie on the saddle.
func _rein() -> void:
	var at := _skel.get_bone_global_pose(_at["head"])
	for s: String in _reins:
		var m := 1.0 if s == "r" else -1.0
		var a := at * (Vector3(HORN.x * m, HORN.y, HORN.z) - Vector3(rest["head"]))
		var b := Vector3(0.10 * m, 0.42, -0.24)
		var held := hands.size() == 2 and is_instance_valid(hands[0]) and is_instance_valid(hands[1])
		if held:
			b = to_local((hands[1 if s == "r" else 0] as Node3D).global_transform * Vector3(0, -0.07, 0))
		b = b if not _hold.has(s) else (_hold[s] as Vector3).lerp(b, 0.5)
		_hold[s] = b
		var low := (a + b) * 0.5 - Vector3(0, 0.05 if held else -0.02, 0)
		var from := a
		for i in LINKS:
			var t := (i + 1.0) / LINKS
			var to := a.lerp(low, t).lerp(low.lerp(b, t), t)
			var along := to - from
			var side := along.cross(Vector3.UP).normalized()
			(_reins[s][i] as MeshInstance3D).transform = Transform3D(Basis(side, along * 1.04, side.cross(along).normalized()), (from + to) * 0.5)
			from = to
