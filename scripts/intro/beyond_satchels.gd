class_name BeyondSatchels
extends Node3D
## Loot for the first quest ("A Bed for the Night"): a few lost satchels near
## wherever the player comes out of the shaft, each with a beam of light so
## they are easy to spot. Walk into one to take what is inside (real
## PlayerData items, sold later at the Loot Exchange).
##
## Only spawns while the quest still needs loot, so it is a gentle first
## crossing; mob drops and chests take over after that.

## [item id, count]. Ids from PlayerData / ItemCatalog, all kind "loot" or "map".
const FINDS := [
	[&"cinder_ore", 2], [&"frostpeak_pelt", 1], [&"map_fragment_deepwood", 1], [&"cinder_ore", 3],
]

var _satchels: Array = []
var _player: Node3D
var _msg: Label


func _ready() -> void:
	var step := Journey.current_step(Journey.QUEST)
	if step.is_empty() or not (step["id"] in ["cross", "loot"]):
		return
	_wait_for_player()


func _wait_for_player() -> void:
	var beyond := get_parent()
	while not ("ready_to_play" in beyond and beyond.ready_to_play and is_instance_valid(beyond.player)):
		await get_tree().create_timer(0.25).timeout
		if not is_inside_tree():
			return
	_player = beyond.player
	await get_tree().create_timer(1.0).timeout   # let terrain collision settle
	_spawn()


func _spawn() -> void:
	var finds := FINDS.duplicate()
	finds.shuffle()
	var origin := _player.global_position
	var space := get_world_3d().direct_space_state
	var base_yaw := randf() * TAU
	for k in 3:
		var a := base_yaw + k * TAU / 3.0 + randf_range(-0.4, 0.4)
		var r := randf_range(16.0, 34.0)
		var p := origin + Vector3(sin(a) * r, 0, cos(a) * r)
		var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 300, 0), p + Vector3(0, -300, 0))
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			continue
		_make_satchel(hit["position"], finds[k])
	_msg = Label.new()
	_msg.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_msg.offset_left = -400
	_msg.offset_right = 400
	_msg.offset_top = 130
	_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_msg.add_theme_font_size_override("font_size", 22)
	_msg.add_theme_color_override("font_color", Color(1, 0.86, 0.5))
	_msg.add_theme_constant_override("outline_size", 8)
	_msg.add_theme_color_override("font_outline_color", Color(0.1, 0.06, 0.03, 0.85))
	var layer := CanvasLayer.new()
	layer.layer = 15
	add_child(layer)
	layer.add_child(_msg)
	_flash("Lost satchels glint nearby. Someone didn't make it home.")


func _make_satchel(at: Vector3, find: Array) -> void:
	var s := Node3D.new()
	add_child(s)
	s.global_position = at
	var bag := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.35
	sm.height = 0.5
	bag.mesh = sm
	bag.position.y = 0.22
	bag.scale = Vector3(1.2, 1, 0.9)
	bag.material_override = ArtStyle.toon(Color(0.45, 0.3, 0.18))
	s.add_child(bag)
	var beam := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.06
	cm.bottom_radius = 0.18
	cm.height = 9.0
	beam.mesh = cm
	beam.position.y = 4.5
	beam.material_override = ArtStyle.glow(Color(1.0, 0.78, 0.35), 2.5)
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.add_child(beam)
	var light := OmniLight3D.new()
	light.light_color = Color(1, 0.75, 0.4)
	light.light_energy = 1.5
	light.omni_range = 5.0
	light.position.y = 1.0
	s.add_child(light)
	_satchels.append({"node": s, "id": find[0], "count": find[1]})


func _process(_delta: float) -> void:
	if not is_instance_valid(_player):
		return
	for i in range(_satchels.size() - 1, -1, -1):
		var it: Dictionary = _satchels[i]
		var n: Node3D = it["node"]
		n.rotation.y += _delta * 0.8
		if n.global_position.distance_to(_player.global_position) < 2.0:
			Journey.add_loot(it["id"], it["count"])
			var info := PlayerData.item(it["id"])
			_flash("Found: %s%s  (worth about %d gold)" % [info.name, "" if it["count"] == 1 else " x%d" % it["count"], info.value * it["count"]])
			n.queue_free()
			_satchels.remove_at(i)
			if _satchels.is_empty():
				await get_tree().create_timer(3.2).timeout
				_flash("That should cover a night. Go back through the arch and get home alive.")


func _flash(text: String) -> void:
	if _msg == null:
		return
	_msg.text = text
	await get_tree().create_timer(3.0).timeout
	if is_instance_valid(_msg) and _msg.text == text:
		_msg.text = ""
