extends RefCounted
## Old stones you can read and strangers you can speak to. Neither explains much.

const Ruins := preload("res://scripts/outpost/town/town_ruins.gd")

const LINES := {
	"pilgrim": [
		"I walked here for eleven years. It was closer when I started.",
		"Do not tell me your name. I would only carry it there.",
		"My feet are fine. It is the road that bleeds.",
		"There were forty of us. There are forty of us still. I have stopped counting who.",
	],
	"gravewatch": [
		"Three graves open last night. From below. All of them were polite about it.",
		"The mask is not for you. It is so they do not recognise us.",
		"Bury me facing away from it.",
		"You walk like someone we have already buried.",
	],
	"listener": [
		"Shh. It has reached the part about you.",
		"It says the same word every evening. Tonight it said it as a question.",
		"The Wall is not keeping something out. Put your ear to it. There. You hear how it leans?",
		"I wrote down everything. I do not read it.",
	],
	"crowfoot": [
		"If you must die out there, do it near the road. My knees are bad.",
		"I found a man in your boots last week. Good boots.",
		"Crows will not cross the ledge. I did, and I have wondered since.",
	],
	"toll": [
		"You have paid. Not today. But you have paid.",
		"Sixteen doors. I have kept fifteen of them shut.",
		"No change given.",
	],
}


static func register(hosts: Object, tree: SceneTree) -> void:
	for m in tree.get_nodes_in_group("town_steles"):
		_stele(hosts, m)
	for a in tree.get_nodes_in_group("strangers"):
		_stranger(hosts, a)


static func _stele(hosts: Object, m: Node3D) -> void:
	var text: Array = Ruins.STELES[int(m.get_meta("stele")) % Ruins.STELES.size()]
	var at := m.global_position
	hosts.add_interaction(func() -> Vector3: return at, 2.8,
		func() -> String: return "Read the old stone",
		func() -> void: await hosts.dialogue.say([[text[0], text[1]]]),
		func() -> bool: return not hosts.intro_active)


static func _stranger(hosts: Object, a: Node3D) -> void:
	var state := {"n": randi()}
	var ref: WeakRef = weakref(a)
	var who: String = a.display_name
	var kind := str(a.get_meta("wardrobe", ""))
	hosts.add_interaction(func() -> Vector3: return OutpostHosts.place_of(ref), 2.4,
		func() -> String: return "Speak to %s" % who,
		func() -> void:
			state.n += 1
			var lines: Array = LINES.get(kind, LINES.pilgrim)
			await hosts.dialogue.say([[who, lines[int(state.n) % lines.size()]]]),
		func() -> bool:
			var body: Variant = ref.get_ref()
			return body != null and body.visible and not hosts.intro_active and not Combat.is_dead(body))
