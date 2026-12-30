extends Node3D
## What the weather beyond the Wall looks like. weather.gd decides what is
## blowing and how hard; this draws it, in layers per kind:
##   sandstorm  fine grains, rolling sheets of dust, sand running on the ground
##   rain       thin drops, spray where they land
##   others     one layer of flakes or splinters
## Everything takes its colour from the light around it (`light`, worked out by
## weather.gd from the fog and the sun), and fades out close to the camera.

const STREAK := preload("res://scenes/weather/weather_streak.gdshader")
const DUST := preload("res://scenes/weather/weather_dust.gdshader")
const GROUND := preload("res://scenes/weather/weather_ground.gdshader")
const SPLASH := preload("res://scenes/weather/weather_splash.gdshader")

const CELLS := 33           # height map under the ground layers, samples a side
const SPACING := 2.0        # metres between them
const SAND_WIND := Vector2(0.958, 0.287)   # the way a sandstorm blows (x, z)
const SAND := Vector3(1.28, 0.84, 0.44)    # what sand does to the light on it

var gen: BeyondWorldGen
var _layers := {}           # kind -> Array of nodes
var _gust_travel := 0.0
var _heights := PackedFloat32Array()
var _row := -1              # row being sampled, -1 = map is up to date
var _next_middle := Vector2.INF
var _middle := Vector2.INF
var _height_tex: ImageTexture

static var _noise: NoiseTexture2D


## Every frame while something is blowing. `kinds`: each one's share (two while one passes into the other). `all` 0..1, `at` the viewer.
func drive(kinds: Dictionary, at: Vector3, all: float, light: Vector3, delta: float) -> void:
	for kind: String in kinds:
		if not _layers.has(kind):
			_layers[kind] = _build(kind)
	if kinds.has("sandstorm") or kinds.has("rain"):
		_follow_ground(at)
	var night := WorldTime.night_amount(WorldTime.hour())
	_gust_travel = fmod(_gust_travel + delta * 17.0, 11000.0)
	for k: String in _layers:
		var strength: float = all * float(kinds.get(k, 0.0))
		var on := strength > 0.03
		var tint := SAND if k == "sandstorm" else Vector3.ONE
		for n: GeometryInstance3D in _layers[k]:
			var mat := n.get_meta("mat") as ShaderMaterial
			if n is GPUParticles3D:
				n.emitting = on
			else:
				n.visible = on and _middle != Vector2.INF
			if not on:
				continue
			mat.set_shader_parameter("light", light * tint * (n.get_meta("hue", Vector3.ONE) as Vector3) * float(n.get_meta("bright", 1.0)) + (n.get_meta("glint", Vector3.ZERO) as Vector3)
					+ (n.get_meta("night_glint", Vector3.ZERO) as Vector3) * night)
			if n is GPUParticles3D:
				n.amount_ratio = clampf(strength, 0.02, 1.0)
				n.global_position = at + n.get_meta("from")
			if n.has_meta("opacity"):
				mat.set_shader_parameter("opacity", float(n.get_meta("opacity")) * strength)
			if k == "sandstorm":
				mat.set_shader_parameter("gust_travel", _gust_travel)
			if n.has_meta("runs"):
				n.set_meta("ran", fmod(float(n.get_meta("ran", 0.0)) + delta * float(n.get_meta("runs")), 10948.0))
				mat.set_shader_parameter("travel", n.get_meta("ran"))
				n.global_position = Vector3(_middle.x, 0.0, _middle.y)
			if n.has_meta("splash"):
				n.visible = _middle != Vector2.INF
				mat.set_shader_parameter("map_origin", _middle)


func stop() -> void:
	for k: String in _layers:
		for n: GeometryInstance3D in _layers[k]:
			if n is GPUParticles3D:
				n.emitting = false
			else:
				n.visible = false


## Keeps the small height map under the viewer: a few rows a frame, swapped in whole.
func _follow_ground(at: Vector3) -> void:
	var here := Vector2(snappedf(at.x, SPACING), snappedf(at.z, SPACING))
	if _row < 0:
		if _middle != Vector2.INF and here.distance_to(_middle) < 5.0:
			return
		_next_middle = here
		_heights.resize(CELLS * CELLS)
		_row = 0
	var rows := CELLS if _middle == Vector2.INF or here.distance_to(_middle) > 25.0 else 4
	var corner := _next_middle - Vector2.ONE * (CELLS - 1) * 0.5 * SPACING
	for r in rows:
		for c in CELLS:
			_heights[_row * CELLS + c] = maxf(gen.height_at(corner.x + c * SPACING, corner.y + _row * SPACING), BeyondWorldGen.SEA_LEVEL)
		_row += 1
		if _row == CELLS:
			break
	if _row < CELLS:
		return
	_row = -1
	_middle = _next_middle
	var img := Image.create_from_data(CELLS, CELLS, false, Image.FORMAT_RF, _heights.to_byte_array())
	if _height_tex == null:
		_height_tex = ImageTexture.create_from_image(img)
	else:
		_height_tex.update(img)
	for layers: Array in _layers.values():
		for n: GeometryInstance3D in layers:
			if n.has_meta("runs") or n.has_meta("splash"):
				(n.get_meta("mat") as ShaderMaterial).set_shader_parameter("height_tex", _height_tex)


func _build(kind: String) -> Array:
	match kind:
		"rain":
			var drops := _specks(3400, 0.75, Vector3(15, 4, 15), Vector3(0.14, -1, 0.06), 1.5, Vector2(19, 25), Vector2(0.010, 0.60),
					Color(0.92, 0.97, 1.0), {"opacity": 0.75, "near_from": 1.2, "near_to": 4.0})
			drops.set_meta("bright", 1.6)
			drops.set_meta("glint", Vector3(0.07, 0.085, 0.11))   # a drop still catches a little light at night
			return [drops, _splashes()]
		"blizzard":
			var snow := _specks(5500, 1.8, Vector3(18, 8, 18), Vector3(1, -0.42, 0.35), 9.0, Vector2(9, 15), Vector2(0.075, 0.13),
					Color.WHITE, {"opacity": 0.85, "near_from": 1.2, "near_to": 4.0, "flake": 0.6})
			snow.set_meta("bright", 1.9)
			snow.set_meta("night_glint", Vector3(0.10, 0.105, 0.10))   # whiter than the snow behind it, by the moon too
			return [snow]
		"sandstorm":
			var way := Vector3(SAND_WIND.x, 0.02, SAND_WIND.y)
			var grains := _specks(4200, 1.6, Vector3(18, 6, 18), way, 6.0, Vector2(11, 19), Vector2(0.014, 0.17),
					Color(1.0, 0.95, 0.88), {"opacity": 0.9, "near_from": 1.5, "near_to": 5.0, "gust_amount": 0.7, "wind": SAND_WIND})
			grains.set_meta("bright", 2.6)
			var out: Array = [grains, _dust(way)]
			for i in 2:
				out.append(_ribbons(i))
			for n: Node in out:
				n.set_meta("glint", Vector3(0.040, 0.034, 0.026))   # moonlight in the dust
			return out
		"ashfall":
			var ash := _specks(2600, 7.0, Vector3(20, 5, 20), Vector3(0.35, -1, 0.1), 18.0, Vector2(1.0, 2.2), Vector2(0.10, 0.12),
					Color(0.85, 0.80, 0.78), {"opacity": 0.9, "near_from": 1.0, "near_to": 3.5, "flake": 1.0})
			ash.set_meta("bright", 0.6)   # darker than the air it falls through
			return [ash]
	var glass := _specks(900, 3.2, Vector3(18, 5, 18), Vector3(0.1, -1, 0.0), 6.0, Vector2(3.0, 5.5), Vector2(0.022, 0.30),
			Color(0.8, 0.85, 1.0), {"opacity": 0.95, "near_from": 1.2, "near_to": 4.0})
	var pm := glass.process_material as ParticleProcessMaterial
	pm.hue_variation_min = -0.25
	pm.hue_variation_max = 0.25
	glass.set_meta("bright", 1.8)
	return [glass]


func _particles(amount: int, life: float, box: Vector3, way: Vector3, spread: float, speed: Vector2, shader: Shader, values: Dictionary) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.local_coords = false
	p.emitting = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-60, -40, -60), Vector3(120, 80, 120))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = box
	pm.gravity = Vector3.ZERO
	pm.direction = way
	pm.spread = spread
	pm.initial_velocity_min = speed.x
	pm.initial_velocity_max = speed.y
	pm.anim_offset_max = 1.0   # INSTANCE_CUSTOM.z: each one's own number
	p.process_material = pm
	var mat := ShaderMaterial.new()
	mat.shader = shader
	for v: String in values:
		mat.set_shader_parameter(v, values[v])
	var quad := QuadMesh.new()
	quad.material = mat
	p.draw_pass_1 = quad
	p.set_meta("mat", mat)
	# Start upwind, so the middle of the flight is around the viewer.
	p.set_meta("from", -way.normalized() * (speed.x + speed.y) * 0.25 * life + Vector3(0, 2.0, 0))
	add_child(p)
	return p


func _specks(amount: int, life: float, box: Vector3, way: Vector3, spread: float, speed: Vector2, size: Vector2, color: Color, values: Dictionary) -> GPUParticles3D:
	values["size"] = size
	values["noise_tex"] = noise()
	var p := _particles(amount, life, box, way, spread, speed, STREAK, values)
	p.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Y_TO_VELOCITY
	var pm := p.process_material as ParticleProcessMaterial
	pm.color = color
	pm.scale_min = 0.6
	pm.scale_max = 1.4
	return p


## Rolling sheets of fine dust, never closer than a few steps.
func _dust(way: Vector3) -> GPUParticles3D:
	var p := _particles(90, 4.5, Vector3(26, 2.5, 30), way, 5.0, Vector2(9, 14), DUST,
			{"size": Vector2(6.5, 4.0), "near_from": 4.0, "near_to": 10.0, "gust_amount": 0.7, "wind": SAND_WIND, "noise_tex": noise()})
	var pm := p.process_material as ParticleProcessMaterial
	pm.scale_min = 0.7
	pm.scale_max = 1.6
	p.set_meta("opacity", 0.62)
	p.set_meta("bright", 1.4)
	return p


## One skin of sand running over the ground; two of them give it some depth.
func _ribbons(i: int) -> MeshInstance3D:
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * (CELLS - 1) * SPACING
	plane.subdivide_width = CELLS - 2
	plane.subdivide_depth = CELLS - 2
	var mat := ShaderMaterial.new()
	mat.shader = GROUND
	mat.set_shader_parameter("noise_tex", noise())
	mat.set_shader_parameter("height_tex", _height_tex)
	mat.set_shader_parameter("cells", float(CELLS))
	mat.set_shader_parameter("wind", SAND_WIND)
	mat.set_shader_parameter("lift", 0.10 + 0.22 * i)
	mat.set_shader_parameter("seed", 0.37 * i)
	mat.set_shader_parameter("reach", (CELLS - 1) * SPACING * 0.5)
	plane.material = mat
	var m := MeshInstance3D.new()
	m.mesh = plane
	m.custom_aabb = AABB(Vector3(-40, -400, -40), Vector3(80, 1200, 80))
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.set_meta("mat", mat)
	m.set_meta("runs", 9.0 + 3.0 * i)
	m.set_meta("opacity", 0.5 - 0.2 * i)
	m.set_meta("bright", 1.1)
	m.set_meta("hue", Vector3(1.0, 0.80, 0.62))   # heavier sand, nearer the ground's own red
	add_child(m)
	return m


func _splashes() -> GPUParticles3D:
	var p := _particles(1400, 0.32, Vector3(13, 0, 13), Vector3.UP, 0.0, Vector2.ZERO, SPLASH,
			{"height_tex": _height_tex, "cells": float(CELLS), "spacing": SPACING, "size": Vector2(0.10, 0.07)})
	var pm := p.process_material as ParticleProcessMaterial
	pm.scale_min = 0.6
	pm.scale_max = 1.3
	p.set_meta("splash", true)
	p.set_meta("opacity", 0.5)
	p.set_meta("bright", 1.6)
	p.set_meta("glint", Vector3(0.05, 0.06, 0.08))
	return p


## Soft tiling noise shared by every layer, made once.
static func noise() -> NoiseTexture2D:
	if _noise == null:
		var n := FastNoiseLite.new()
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		n.frequency = 0.018
		n.fractal_octaves = 4
		_noise = NoiseTexture2D.new()
		_noise.width = 256
		_noise.height = 256
		_noise.seamless = true
		_noise.generate_mipmaps = true
		_noise.noise = n
	return _noise
