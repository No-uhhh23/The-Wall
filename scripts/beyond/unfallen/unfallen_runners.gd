class_name UnfallenRunners
extends Node3D
## The nearest of those who ran, as real bodies: they stand half out of the wall
## of the road, still running south (casts by tools/unfallen/runners.gd). With
## every daily slip they come one step further, like the shadows behind them.

const FILE := "res://models/beyond/unfallen/runner_%d.res"
const PEOPLE := 6
const COURSER := 6
const SEEN := 80.0
## Stretches of the road they run along (z, from north to south), and how far apart they run.
const STRETCHES := [Vector2(-532.0, -244.0), Vector2(-136.0, 22.0)]
const APART := Vector2(7.0, 15.0)

var wave: Unfallen
var _all: Array[Dictionary] = []


func build() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1207
	var mat := ShaderMaterial.new()
	mat.shader = load("res://art/shaders/unfallen_runner.gdshader")
	mat.set_shader_parameter("noise_tex", BeyondTerrainTex.noise_texture())
	var casts: Array[Mesh] = []
	for i in PEOPLE + 1:
		casts.append(await wave._loaded(FILE % i))
		await UnfallenHall.Pace.rest("unfallen: runner")
	var last := -1
	for on: Vector2 in STRETCHES:
		for side: float in [-1.0, 1.0]:
			var z := on.x + rng.randf_range(1.0, 9.0)
			while z < on.y:
				var who := rng.randi() % PEOPLE
				if who == last:
					who = (who + 1) % PEOPLE
				if rng.randf() < 0.14 and last != COURSER:
					who = COURSER
				last = who
				var child := who != COURSER and rng.randf() < 0.2
				var m := MeshInstance3D.new()
				m.mesh = casts[who]
				m.material_override = mat
				m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				m.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
				m.visibility_range_end = SEEN
				m.scale = Vector3.ONE * (rng.randf_range(0.62, 0.72) if child else rng.randf_range(0.95, 1.05))
				m.rotation.y = side * rng.randf_range(-0.10, 0.22)     # a little toward the road, or away
				add_child(m)
				_all.append({"m": m, "side": side, "z": z - on.x, "on": on, "out": rng.randf_range(-0.18, 0.22) + (0.1 if who == COURSER else 0.0)})
				z += rng.randf_range(APART.x, APART.y)
	for i in 2:
		if not is_inside_tree():      # the land was left while this went up
			return
		await get_tree().physics_frame
	if is_inside_tree():
		stand(wave.strides())


## Puts everyone where they are after so many metres of steps.
func stand(stride: float) -> void:
	var space := get_world_3d().direct_space_state
	for r in _all:
		var on: Vector2 = r.on
		var z := on.x + fposmod(float(r.z) + stride, on.y - on.x)
		var y := wave.ground(0.0, z) + 1.1
		var from := to_global(Vector3(0, y, z))
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3(float(r.side) * 30.0, 0, 0), 1))
		var m: MeshInstance3D = r.m
		m.visible = not hit.is_empty()
		if hit.is_empty():
			continue
		var x := to_local(hit.position).x - float(r.side) * float(r.out)
		m.position = Vector3(x, wave.ground(x, z) - 0.03, z)
