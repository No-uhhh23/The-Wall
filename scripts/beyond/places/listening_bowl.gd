extends BeyondPlace
## The Listening Bowl: nine stone ears, each taller than a house, stand round
## the floor of a natural theatre. They turn toward you, but never while you
## look. Whisper into the stone in the middle and they tell you of something
## they have heard: where a wonder lies that you have not found.

const EARS := 9
const RING := 31.0
const SAYS := [
	"Every step you took to get here. We counted.",
	"The one behind you has stopped walking.",
	"You talk in your sleep. We do not mind.",
	"Say it again. Nobody has said that name in so long.",
	"We heard the wave coming. We told them. They were singing.",
	"There is a door in the salt. It opens when it hears nothing.",
]

var _ears: Array = []                 # {node, yaw, size}
var _asked := -1.0
var _rest_for := 0.0
var _near := 4.0


func build() -> void:
	wake = 140.0
	var rock := stone("ears", Color(0.52, 0.48, 0.42), Color(0.42, 0.36, 0.30), Color(0.44, 0.33, 0.12), 0.45, 1.6)
	rock.set_shader_parameter("lichen", 0.7)
	rock.set_shader_parameter("cracked", 0.4)
	for i in EARS:
		var a := 0.40 + (TAU - 0.80) * i / (EARS - 1.0)          # the gap is the way in
		var r := RING + rng.randf_range(-3.0, 4.5)
		var p := Vector3(sin(a) * r, 0, -cos(a) * r)
		p.y = g(p.x, p.z)
		var size := rng.randf_range(3.3, 4.6) if i % 3 else rng.randf_range(5.0, 6.2)
		var n := Node3D.new()
		add_child(n)
		n.position = p + Vector3(0, size * 0.95, 0)
		n.rotation = Vector3(rng.randf_range(-0.10, 0.04), atan2(p.x, p.z) + rng.randf_range(-0.7, 0.7), rng.randf_range(-0.10, 0.10))
		var side := 1.0 if i % 2 else -1.0
		figure("ear%d" % (i / 2 % 2), rock, Transform3D(Basis.from_scale(Vector3(side * size, size, size)), Vector3.ZERO), true, n)
		_ears.append({"node": n, "size": size})
		await breathe()
	_stone()
	put("Stone", 220.0)
	await breathe()
	await boulders([[-20, 11, 0.8], [-18, 13, 0.4], [16, 19, 1.0], [24, -8, 0.6], [8, 34, 1.3], [-37, -9, 1.1], [-34, -12, 0.5]])
	var c := Vector3(3.0, 0, 38.0)
	c.y = g(c.x, c.z)
	chest(c, 4, PI)
	use_spot(Vector3(0, 1.3 + g(0, 0), 0), 2.8, func() -> String:
		return "Whisper into the stone" if _asked < 0.0 and _rest_for <= 0.0 else "", _whisper)


## Worn hollow by all the mouths and hands before yours.
func _stone() -> void:
	var y := g(0, 0)
	tm.lathe(Vector3(0, y - 0.3, 0), [Vector2(2.7, 0.0), Vector2(2.62, 0.38), Vector2(2.45, 0.47), Vector2(1.5, 0.50), Vector2(0.0, 0.50)], 30, "light_step", Vector3.ZERO, true)
	tm.lathe(Vector3(0, y + 0.15, 0), [Vector2(0.80, 0.0), Vector2(0.74, 0.10), Vector2(0.50, 0.24), Vector2(0.42, 0.52), Vector2(0.47, 0.74), Vector2(0.70, 0.93), Vector2(0.79, 1.02), Vector2(0.78, 1.10), Vector2(0.70, 1.12), Vector2(0.60, 1.06), Vector2(0.42, 0.90), Vector2(0.22, 0.78), Vector2(0.12, 0.60), Vector2(0.0, 0.52)], 26, "light_step", Vector3(0.06, 0, -0.04), true)
	for i in 14:                               # and a path of flat stones leading in
		var z := -5.0 - i * 2.15
		var x := sin(z * 0.17) * 1.0 + rng.randf_range(-0.3, 0.3)
		tm.push(Transform3D(Basis(Vector3.UP, rng.randf() * TAU), Vector3(x, g(x, z) - 0.10, z)))
		tm.lathe(Vector3.ZERO, [Vector2(0.80, 0.0), Vector2(0.76, 0.14), Vector2(0.66, 0.18), Vector2(0.0, 0.19)], 9, "light_step", Vector3.ZERO, false)
		tm.pop()


func _whisper() -> void:
	_asked = 0.0
	_rest_for = 25.0
	sound("table_hush", Vector3(0, 1.4, 0), -2.0, 0.8, 60.0)


func tick(delta: float, d: float) -> void:
	_rest_for = maxf(0.0, _rest_for - delta)
	var at := you()
	var moved := false
	for i in _ears.size():
		var it: Dictionary = _ears[i]
		var n: Node3D = it.node
		var want := atan2(n.position.x - at.x, n.position.z - at.z)
		var off := wrapf(want - n.rotation.y, -PI, PI)
		var seen := in_view(n.global_position, float(it.size) * 1.25)
		if _asked >= 0.0:                      # now they do not care who sees it
			n.rotation.y += clampf(off, -delta * 0.55, delta * 0.55)
			moved = moved or absf(off) > 0.05
		elif not seen and d < 75.0 and absf(off) > 0.12:
			n.rotation.y += clampf(off, -delta * 0.8, delta * 0.8)
			moved = true
	_near -= delta
	if moved and _near < 0.0:
		_near = rng.randf_range(2.5, 6.0) if _asked < 0.0 else 1.4
		sound("stone_drag", (_ears[rng.randi() % _ears.size()].node as Node3D).position, -9.0, rng.randf_range(0.5, 0.75), 70.0)
	if _asked >= 0.0:
		var was := _asked
		_asked += delta
		if was < 3.4 and _asked >= 3.4:
			sound("table_murmur", Vector3(0, 4, 0), 2.0, 0.55, 90.0)
			shake(0.05)
		if was < 4.6 and _asked >= 4.6:
			_answer()
		if _asked > 11.0:
			_asked = -1.0
			keepsake(&"place_stone_whisper")


## A wonder not yet found, and the way to it; when all are found, only gossip.
func _answer() -> void:
	var here := Vector2(global_position.x, global_position.z)
	var best := &""
	var near := INF
	for k: StringName in BeyondPlaces.PLACES:
		if BeyondPlaces.PLACES[k].kind == "wonder" and k != key and not BeyondPlaceKeeper.is_found(k):
			var far := here.distance_to(BeyondPlaces.PLACES[k].xz)
			if far < near:
				near = far
				best = k
	if best == &"":
		say(SAYS[rng.randi() % SAYS.size()], 6.0)
		return
	var to: Vector2 = BeyondPlaces.PLACES[best].xz - here
	var names := ["north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west"]
	say("%s %s" % [HEARD.get(best, "Something is there that does not want to be heard."), "Go %s." % names[wrapi(roundi(atan2(to.x, -to.y) / (TAU / 8.0)), 0, 8)]], 8.0)


const HEARD := {
	&"the_long_walk": "Many feet, very slowly, uphill. One pair is missing.",
	&"leafmother": "A breath, once a year. She is holding the rest of it.",
	&"masks_mill": "A mill that grinds, and laughter from faces with nobody behind them.",
	&"mirror_door": "Your own footsteps, on the far side of a door.",
	&"moonfall": "A heart, inside something that fell. It was never a stone.",
	&"leviathan": "Salt settling between ribs.",
	&"the_throat": "Swallowing.",
	&"the_sleeper": "One very slow snore. Do not be there for the end of it.",
	&"black_orchard": "Fruit, falling. Something picks it up.",
	&"singing_stacks": "Five notes, always in the same order. Nobody has answered them yet.",
	&"wreck_field": "A bell with no ship. The ships are listening for it.",
	&"widows_light": "A woman on a stair, counting the waves.",
}
