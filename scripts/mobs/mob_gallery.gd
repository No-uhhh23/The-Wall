extends Node3D
## Monster gallery: every mob in MobCatalog standing in a field, so you can
## look at them and play their animations. Open res://scenes/mobs/mob_gallery.tscn, F6.
##
## Keys
##   Left / Right   focus the previous / next monster (camera follows)
##   A              toggle "all": keys below act on every monster at once
##   1 2 3          play attack 1, 2, 3
##   R              roar (alert pose)
##   H              hit it
##   K              kill it      N   bring everyone back
##   W              walk in place, again to run, again to stop
##   C              combat lighting on/off
##   Right mouse drag orbits, wheel zooms.

var mobs: Array[Mob] = []
var focus := 0
var all := false
var walk_mode := 0
var _cam: Camera3D
var _env: WorldEnvironment
var _label: Label
var _yaw := PI - 0.6
var _pitch := -0.22
var _dist := 9.0
var _cam_target := Vector3.ZERO
var _combat_light := false


func _ready() -> void:
	_env = WorldEnvironment.new()
	_env.environment = ArtStyle.environment("beyond_day")
	add_child(_env)
	add_child(load("res://art/lighting/sun_rig.tscn").instantiate())

	var floor_body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(400, 2, 400)
	col.shape = box
	col.position.y = -1.0
	floor_body.add_child(col)
	add_child(floor_body)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(400, 400)
	ground.mesh = plane
	ground.material_override = load("res://art/materials/ground_grass.tres") if ResourceLoader.exists("res://art/materials/ground_grass.tres") else ArtStyle.toon(ArtStyle.PALETTE.grass)
	add_child(ground)

	_build()

	_cam = Camera3D.new()
	_cam.fov = 60
	_cam.far = 1500
	add_child(_cam)
	ArtStyle.add_post(_cam)

	var hud := CanvasLayer.new()
	add_child(hud)
	_label = Label.new()
	_label.position = Vector2(20, 16)
	_label.add_theme_font_size_override("font_size", 20)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 6)
	hud.add_child(_label)
	_cam_target = _focus_point()


## Lays the monsters out in rows, roughly by size.
func _build() -> void:
	for m in mobs:
		if is_instance_valid(m):
			m.queue_free()
	mobs.clear()
	var ids := MobCatalog.ids()
	var x := 0.0
	var row_z := 0.0
	var row_w := 0.0
	var row := 0
	for id: StringName in ids:
		var d: Dictionary = MobCatalog.MOBS[id]
		var s: float = d.get("size", 1.0)
		var w := 3.0 + s * 2.6
		if d.get("boss", false):
			w = 18.0
		if x + w > 40.0 and row_w > 0.0:
			row += 1
			row_z -= 9.0 + row_w * 0.3
			x = 0.0
			row_w = 0.0
		var m := Mob.create(id, 1)
		m.ai_enabled = false
		m.position = Vector3(x + w * 0.5 - 20.0, (float(d.get("hover", 0.0)) * 0.6 if d.get("flying", false) else 0.2), row_z)
		if d.get("boss", false):
			m.position.z -= 6.0
		m.home = m.position
		m.ground_height = func(_x: float, _z: float) -> float: return 0.0
		add_child(m)
		mobs.append(m)
		x += w
		row_w = maxf(row_w, w)


func _focus_point() -> Vector3:
	var m := mobs[focus]
	if not is_instance_valid(m):
		return Vector3.ZERO
	return m.global_position + Vector3(0, m.collision_size().y * (0.0 if m.flying else 0.5), 0)


func _targets() -> Array:
	if all:
		return mobs.filter(func(m: Mob) -> bool: return is_instance_valid(m))
	return [mobs[focus]] if is_instance_valid(mobs[focus]) else []


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_RIGHT):
		_yaw -= event.relative.x * 0.006
		_pitch = clampf(_pitch - event.relative.y * 0.004, -1.2, 0.3)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_dist = maxf(2.0, _dist * 0.9)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_dist = minf(200.0, _dist * 1.1)
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_RIGHT:
				focus = (focus + 1) % mobs.size()
				_dist = 5.0 + mobs[focus].collision_size().y * 3.0
			KEY_LEFT:
				focus = (focus - 1 + mobs.size()) % mobs.size()
				_dist = 5.0 + mobs[focus].collision_size().y * 3.0
			KEY_A:
				all = not all
			KEY_1, KEY_2, KEY_3:
				for m: Mob in _targets():
					m.preview_attack(event.keycode - KEY_1)
			KEY_R:
				for m: Mob in _targets():
					m.preview_alert()
			KEY_H:
				for m: Mob in _targets():
					m.take_damage(m.max_health * 0.08, null, {"knockback": Vector3.ZERO})
			KEY_K:
				for m: Mob in _targets():
					m.corpse_time = 1000.0
					m.take_damage(m.health + 1.0, null, {})
			KEY_N:
				_build()
			KEY_W:
				walk_mode = (walk_mode + 1) % 3
			KEY_C:
				_combat_light = not _combat_light
				_env.environment = ArtStyle.environment("combat" if _combat_light else "beyond_day")


func _process(delta: float) -> void:
	for m in mobs:
		if is_instance_valid(m) and not m.is_dead() and m.rig:
			if walk_mode > 0:
				m.rig.move_speed = float(m.def.get("walk" if walk_mode == 1 else "run", 2.0))
	_cam_target = _cam_target.lerp(_focus_point(), clampf(delta * 4.0, 0.0, 1.0))
	var dir := Vector3(sin(_yaw) * cos(_pitch), -sin(_pitch), cos(_yaw) * cos(_pitch))
	_cam.global_position = _cam_target + dir * _dist
	_cam.look_at(_cam_target, Vector3.UP)
	var m := mobs[focus]
	if is_instance_valid(m):
		var attacks := ", ".join(m.def.attacks.map(func(a: Dictionary) -> String: return String(a.id)))
		_label.text = "%s   (%s, %s)   HP %d/%d   attacks: %s\n←/→ monster   1-3 attacks   R roar   H hit   K kill   N reset   W walk/run   A all [%s]   C combat light" % [
			m.display_name, m.def.plan, m.def.get("temperament", ""), int(m.health), int(m.max_health), attacks, "on" if all else "off"]
