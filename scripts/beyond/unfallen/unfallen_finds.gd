class_name UnfallenFinds
extends RefCounted
## The things the Unfallen kept: single finds lying where somebody left them
## (rows "unfallen_..." in LootCatalog), taken once each. What was taken or told
## is kept in SaveGame.extra["unfallen"].

const KEY := "unfallen"


## Everything laid out in the Unfallen, shaped ahead (each took a frame of its own, up to 40 ms).
const LAID := [&"unfallen_light_thread", &"unfallen_last_round", &"unfallen_old_coast", &"unfallen_kite", &"unfallen_ring_chip", &"unfallen_noon", &"unfallen_warm_loaf"]


static func shape_all() -> void:
	for id: StringName in LAID:
		if not told(String(id)):
			await LootModels.ready_made(id)


static func told(what: String) -> bool:
	return bool(_book().get(what, false))


static func tell(what: String) -> void:
	_book()[what] = true


static func _book() -> Dictionary:
	if not SaveGame.extra.get(KEY) is Dictionary:
		SaveGame.extra[KEY] = {}
	return SaveGame.extra[KEY]


## Lays `id` at `at` (parent's space), `size` metres tall, to be taken with E.
static func place(parent: Node3D, id: StringName, at: Vector3, size: float, prompt: String) -> SecretSpot:
	if told(String(id)):
		return null
	var s := SecretSpot.new()
	s.name = String(id).to_pascal_case()
	s.position = at
	s.radius = 2.6
	parent.add_child(s)
	var m := LootModels.build(id)
	var box := LootModels.bounds(m)
	var k := size / maxf(maxf(box.size.x, box.size.y), maxf(box.size.z, 0.01))
	m.scale = Vector3.ONE * k
	m.position = Vector3(0, -box.position.y * k, 0)
	s.add_child(m)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.82, 0.5)
	light.light_energy = 0.7
	light.omni_range = 2.2
	light.position = Vector3(0, size + 0.3, 0)
	light.distance_fade_enabled = true
	light.distance_fade_begin = 40.0
	s.add_child(light)
	s.text = func() -> String: return "" if told(String(id)) else prompt
	s.action = func() -> void:
		if told(String(id)):
			return
		tell(String(id))
		PlayerData.add_item(id)
		var it := PlayerData.item(id)
		Secrets.notice(it.name, 3.5)
		var tw := s.create_tween()
		tw.tween_property(m, "scale", Vector3.ONE * 0.01, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		tw.tween_callback(s.queue_free)
	return s
