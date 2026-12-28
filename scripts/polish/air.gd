class_name BeyondAir
extends Node
## The air of the land beyond in calm weather: grass, leaves, a cold wind, dry stuff
## blown over sand, reeds. Two players, one bed fading into the next. Stronger the
## higher and the more open you stand, softer in a hollow, among trees and at night,
## dull under a roof; its gusts are the ones that go through the grass
## (plant_motion.gdshaderinc). A spell of weather has its own sound: this gives way.
## Files: audio/sfx/air (tools/sfx/air.py), all equally loud, so the mix is only the dB here.

const PlantMotion := preload("res://scripts/plants/plant_motion.gd")
const Mix := preload("res://scripts/audio/mix.gd")
const DIR := "res://audio/sfx/air/%s.ogg"
const FILES := {"grass": DIR % "grass", "leaves": DIR % "leaves", "cold": DIR % "cold", "dry": DIR % "dry", "reeds": "res://audio/sfx/towns/reeds.ogg"}
## Reeds are a louder file than the others.
const TRIM := {"reeds": -6.0}
## Per biome (BeyondWorldGen.Biome): bed, pitch, dB
const LAND := [
	["grass", 1.0, 0.0], ["leaves", 1.0, 0.0], ["cold", 1.0, 0.0], ["dry", 1.0, 0.0], ["reeds", 1.0, 0.0], ["dry", 0.8, -1.0],
	["grass", 1.15, -1.0], ["grass", 0.92, 1.0], ["leaves", 0.92, 0.0], ["dry", 1.15, -1.0], ["leaves", 0.85, -2.0], ["grass", 0.9, 1.0],
]
const LEVEL := -13.0           # dB in the open, on level ground, by day, between gusts
const MOST := -12.0            # dB, whatever the hill and the gust: a blow 15 m behind you stays well over it
const FIGHT := -4.0
const SILENT := -60.0
const FADE := 6.0              # seconds from one bed to the next
const SURE := 2.0              # seconds a new land must last before its bed comes
const GUST := Vector2(-3.0, 4.0)   # dB in a lull and in the strongest gust
const NIGHT := -3.0
const ROOF := -7.0
const HIGH := 170.0            # metres up: from here on only the cold wind
const WOOD := Vector2(4, 7)    # trunks within AMONG metres: leaves stop below the first, begin at the second
const AMONG := 34.0

var atmosphere: Node3D
var bed := ""                  # the one heard, or coming
var land: Array = LAND[0]
var _p: Array[AudioStreamPlayer] = []
var _on := 0                   # which of the two is `bed`
var _mix := 1.0                # how far it has come in
var _next := ""
var _next_t := 0.0
var _base := SILENT            # dB without the gust
var _want := SILENT
var _cover := 0.0
var _covered := false
var _look_t := 0.0
var _files := {}


static func attach(atmo: Node3D) -> BeyondAir:
	var a := BeyondAir.new()
	a.name = "Air"
	a.atmosphere = atmo
	atmo.add_child(a)
	return a


func _ready() -> void:
	for f: String in FILES.values():
		ResourceLoader.load_threaded_request(f)
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.bus = Mix.AIR if AudioServer.get_bus_index(Mix.AIR) >= 0 else &"Master"
		p.volume_db = SILENT
		add_child(p)
		_p.append(p)


func _exit_tree() -> void:
	Mix.muffle(0.0)


func _process(delta: float) -> void:
	if _files.is_empty() and not _read():
		return
	var at: Vector3 = atmosphere.call("_viewer_pos")
	_look_t -= delta
	if _look_t <= 0.0:
		_look_t = 0.5
		_look(at)
	_base = move_toward(_base, _want, delta * (12.0 if _want == SILENT or _base < -40.0 else 3.0))
	_cover = move_toward(_cover, 1.0 if _covered else 0.0, delta * 1.5)
	Mix.muffle(_cover)
	_mix = minf(_mix + delta / FADE, 1.0)
	var db := minf(_base + lerpf(GUST.x, GUST.y, gust(at)) * (1.0 - _cover * 0.7), MOST)
	for i in 2:
		var part := sin((_mix if i == _on else 1.0 - _mix) * PI * 0.5)
		var p := _p[i]
		if part < 0.002 and i != _on or _base <= SILENT + 0.5 or bed == "":
			if p.playing:
				p.stop()
			continue
		if not p.playing:
			p.play(randf() * p.stream.get_length())
		p.volume_db = db + linear_to_db(maxf(part, 0.001)) + float(p.get_meta("trim"))


func _read() -> bool:
	for f: String in FILES.values():
		if ResourceLoader.load_threaded_get_status(f) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return false
	for n: String in FILES:
		var s: AudioStreamOggVorbis = ResourceLoader.load_threaded_get(FILES[n])
		s = s.duplicate()
		s.loop = true
		_files[n] = s
	return true


## Twice a second: which land this is, and how much wind reaches you here.
func _look(at: Vector3) -> void:
	var gen: BeyondWorldGen = atmosphere.get("gen")
	if gen == null or unheard(get_tree()):
		_want = SILENT
		return
	var trees := trunks(at)
	land = _land_at(gen, at)
	var here: String = land[0]
	if at.y > HIGH:
		here = "cold"
	elif here == "grass" and (trees >= int(WOOD.y) or bed == "leaves" and trees >= int(WOOD.x)):
		here = "leaves"
	_choose(here)
	var q := PhysicsRayQueryParameters3D.create(at + Vector3(0, 2.2, 0), at + Vector3(0, 26.0, 0))
	_covered = Unfallen.covers(at) or not atmosphere.get_world_3d().direct_space_state.intersect_ray(q).is_empty()
	var db := LEVEL + float(land[2]) + 3.0 * openness(gen, at) + 2.0 * smoothstep(60.0, 260.0, at.y)
	if here != "leaves":
		db -= 3.0 * clampf(trees / 14.0, 0.0, 1.0)
	db += NIGHT * WorldTime.night_amount(WorldTime.hour()) + (ROOF if _covered else 0.0)
	var town := BeyondTowns.town_at(at, 80.0)      # it has beds of its own (TownSound)
	if town == "stillreed":
		db = SILENT
	elif town != "":
		db -= 6.0
	var me := Combat.combatant_of(atmosphere.get("scene").get("player"))
	if me and me.in_combat():
		db += FIGHT
	var spell := atmosphere.get_node_or_null("Weather")
	if spell and spell.kind != "":
		var k: Dictionary = spell.KINDS[spell.kind]
		db += linear_to_db(1.0 - 0.95 * smoothstep(0.0, 1.0, spell.amount) * maxf(k.gale, 0.8 * float(k.rain)))
	_want = maxf(db, SILENT)


## The bed changes once the new land has lasted, and never while one is still fading.
func _choose(here: String) -> void:
	if here == bed:
		_next = ""
		return
	if here != _next:
		_next = here
		_next_t = 0.0
	else:
		_next_t += 0.5
	if bed != "" and (_next_t < SURE or _mix < 1.0):
		return
	_mix = 1.0 if bed == "" else 0.0
	bed = here
	_next = ""
	_on = 1 - _on
	var p := _p[_on]
	p.stream = _files[here]
	p.pitch_scale = float(land[1]) if here == land[0] else 1.0
	p.set_meta("trim", TRIM.get(here, 0.0))


## Most of what lies round here, so that a tongue of another land changes nothing.
func _land_at(gen: BeyondWorldGen, at: Vector3) -> Array:
	var n := {}
	for d: Vector2 in [Vector2.ZERO, Vector2(30, 0), Vector2(-30, 0), Vector2(0, 30), Vector2(0, -30)]:
		var b := gen.biome_at(at.x + d.x, at.z + d.y)
		n[b] = n.get(b, 0) + (2 if d == Vector2.ZERO else 1)
	var most := 0
	for b: int in n:
		if n[b] > n.get(most, 0):
			most = b
	return LAND[clampi(most, 0, LAND.size() - 1)]


## -1 in a hollow, 0 on level ground, 1 on a top.
static func openness(gen: BeyondWorldGen, at: Vector3) -> float:
	var round_it := 0.0
	for i in 8:
		var d := Vector2.from_angle(TAU * i / 8.0) * 90.0
		round_it += gen.height_at(at.x + d.x, at.z + d.y) / 8.0
	return clampf((at.y - round_it) / 35.0, -1.0, 1.0)


static func trunks(at: Vector3) -> int:
	var n := 0
	for f in PlantMotion.fields:
		n += f.trunks_near(at, AMONG).size()
	return n


## plant_gust in plant_motion.gdshaderinc: the same wave, where you stand. 0 to 1.
static func gust(at: Vector3) -> float:
	var m: Node = PlantMotion._me
	if not is_instance_valid(m):
		return 0.3
	var dir := Vector2.from_angle(m.wind_angle)
	var along := Vector2(at.x, at.z).dot(dir)
	var across := Vector2(at.x, at.z).dot(Vector2(-dir.y, dir.x))
	var t: float = m._time
	var g := 0.5 + 0.5 * sin(along * 0.05 - t * 0.6 + 1.6 * sin(across * 0.023 + t * 0.11))
	g *= 0.65 + 0.35 * sin(along * 0.017 - t * 0.21 + across * 0.011)
	return g * g


## Behind a curtain or in a picture show there is no air.
static func unheard(tree: SceneTree) -> bool:
	var loading := tree.root.get_node_or_null(^"Loading")
	return loading != null and loading.busy or tree.get_first_node_in_group("shadow_play") != null
