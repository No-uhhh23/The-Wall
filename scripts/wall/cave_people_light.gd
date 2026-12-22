class_name CavePeopleLight
extends Node3D
## Lights people in the caves with the light the rock round them shows.
##
## The rock carries its light baked in (CaveModel) and takes no real lights;
## people take only real ones. Between the lamps nothing reached them but the
## outpost's sky, so they stood there midnight blue before warm, bright rock.
## This reads the same baked light where the player stands (people_light.res,
## gathered from the rock by tools/cave/people_light.gd), mixes it as
## cave_light.gdshaderinc does, and gives it back with two soft lights that
## leave out rock and doorways: one from the side most of it comes from, a
## weaker one from across. The faint light of the dark itself becomes the
## ambient light (in the caves' probes, and in the camera's own environment, see
## CaveAir), in place of the outpost's sky.

const LIGHT := "res://models/cave/people_light.res"
const DARK := Vector3(0.27, 0.33, 0.46)      ## cave_light.gdshaderinc `dark`
const KEY := 0.95        ## how much of the baked light comes from its own side
const FILL := 0.55       ## and how much from across
const HOLLOW := 0.85     ## rock is darkened in its hollows: on average this much

var ambient := Vector3.ZERO      ## linear; energy included
var weight := 0.0                ## 0 outside or where no rock was baked, 1 well inside
var _glow_lamp: Image
var _day_way: Image
var _from := Vector2.ZERO
var _cell := 1.0
var _key: OmniLight3D
var _fill: OmniLight3D
var _probes: Array[ReflectionProbe] = []
var _player: Node3D
var _last := Vector3.INF
var _amb := Vector3.ZERO
var _lit := Vector3.ZERO
var _way := Vector3.UP


func _init() -> void:
	name = "PeopleLight"
	add_to_group("cave_people_light")
	var got := load(LIGHT)
	_glow_lamp = got.get_meta("glow_lamp")
	_day_way = got.get_meta("day_way")
	_from = got.get_meta("from")
	_cell = got.get_meta("cell")
	_key = _soft(0.3)
	_fill = _soft(0.0)


func _soft(shine: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.omni_range = 9.0
	l.omni_attenuation = 0.0      # even over the whole body
	l.light_specular = shine
	l.light_cull_mask = 0xFFFFF & ~(CaveModel.CAVE_LAYER | CaveModel.LIT_LAYER)
	l.visible = false
	add_child(l)
	return l


## Called by CaveModel with this moment's colours (linear, as the shaders get them).
func update(delta: float, sky: Vector3, lamp: Vector3, glow: float) -> void:
	var p := _spot()
	var got := _read(p, sky, lamp, glow)
	weight = got[3] * smoothstep(WallCavern.FACE_Z, WallCavern.FACE_Z - 18.0, p.z)
	var ease := 1.0 if p.distance_to(_last) > 12.0 else 1.0 - exp(-delta * 6.0)
	_last = p
	_amb = _amb.lerp(got[0], ease)
	_lit = _lit.lerp(got[1], ease)
	_way = _way.lerp(got[2], ease)
	ambient = _amb
	_key.visible = weight > 0.01
	_fill.visible = _key.visible
	if not _key.visible:
		return
	var top := maxf(maxf(_lit.x, _lit.y), maxf(_lit.z, 1e-4))
	_key.light_color = to_color(_lit / top)
	_fill.light_color = _key.light_color
	_key.light_energy = top * KEY * weight
	_fill.light_energy = top * FILL * weight
	var chest := p + Vector3.UP * 1.1
	_key.global_position = chest + (_way + Vector3.UP * 0.25).normalized() * 3.5
	_fill.global_position = chest + (Vector3.UP * 0.6 - _way).normalized() * 3.5
	if _probes.is_empty():
		for n: Node in get_tree().get_nodes_in_group("cave_probes"):
			_probes.append(n)
	var most := maxf(maxf(ambient.x, ambient.y), maxf(ambient.z, 1e-4))
	for b in _probes:
		b.ambient_color = to_color(ambient / most)
		b.ambient_color_energy = most


## Shader colours are linear, Godot's light and ambient colours are not.
static func to_color(v: Vector3) -> Color:
	return Color(v.x, v.y, v.z).linear_to_srgb()


## Where the player stands (or, with no player, just in front of the camera).
func _spot() -> Vector3:
	if not is_instance_valid(_player) or not _player.is_inside_tree():
		var n: Node = get_tree().get_first_node_in_group("player_camera")
		while n and not n is CharacterBody3D:
			n = n.get_parent()
		_player = n as Node3D
	if _player:
		return _player.global_position
	var cam := get_viewport().get_camera_3d()
	return cam.global_position - cam.global_basis.z * 3.0 - Vector3.UP * 1.5


## [ambient, light from one side, that side, how much baked rock is near] at p.
func _read(p: Vector3, sky: Vector3, lamp: Vector3, glow: float) -> Array:
	var at := (Vector2(p.x, p.z) - _from) / _cell - Vector2(0.5, 0.5)
	var c := at.floor()
	var f := at - c
	var light := Vector3.ZERO
	var way := Vector3.ZERO
	var open := 0.0
	var near := 0.0
	for k in 4:
		var x := int(c.x) + k % 2
		var y := int(c.y) + k / 2
		if x < 0 or y < 0 or x >= _glow_lamp.get_width() or y >= _glow_lamp.get_height():
			continue
		var w := (f.x if k % 2 else 1.0 - f.x) * (f.y if k / 2 else 1.0 - f.y)
		var a := _glow_lamp.get_pixel(x, y)
		var b := _day_way.get_pixel(x, y)
		if a.r + a.g + a.b + a.a + b.r + b.a <= 0.0:
			continue
		light += (Vector3(a.r * a.r, a.g * a.g, a.b * a.b) * glow + lamp * a.a * a.a + sky * b.r * b.r) * 8.0 * w
		way += _unfold(b.g * 2.0 - 1.0, b.b * 2.0 - 1.0) * w
		open += b.a * w
		near += w
	if near > 0.0:
		light /= near
		open /= near
	var m := maxf(light.x, maxf(light.y, light.z)) + 1e-4
	light = light / m * pow(m, 0.6) * 1.15 * HOLLOW      # lifted as on the rock
	return [DARK * lerpf(0.6, 1.0, open) * 0.75 * HOLLOW, light,
		way.normalized() if way.length() > 0.01 else Vector3.UP, near]


static func _unfold(x: float, y: float) -> Vector3:
	var d := Vector3(x, y, 1.0 - absf(x) - absf(y))
	var t := maxf(-d.z, 0.0)
	d.x += -t if d.x >= 0.0 else t
	d.y += -t if d.y >= 0.0 else t
	return d.normalized()
