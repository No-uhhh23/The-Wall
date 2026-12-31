class_name GateWardens
extends Node
## Keeps the sealed gates in the land beyond (GateLocks).
##
## Each sealed gate's arch gets a GateSeal across its mouth (beyond.gd). When
## the player comes near, the gate is "found" (it appears on the map, sealed)
## and a band of wardens gathers in its forecourt: the region's toughest
## beast, always an elite, with a pack of the region's monsters, a little
## above the land's level. Kill them all and the seal dissolves ("broken");
## walk in to come home by that gate's shaft, which opens it for good.
## Leaving before the band is beaten lets it gather again later, whole.
##
## Hook (beyond.gd, after MobSpawner.attach):  GateWardens.attach(self)
## With -- --no-mobs there are no wardens: seals break when you walk up.

const GATHER_RADIUS := 190.0
const DISPERSE_RADIUS := 380.0
const NO_MOBS_BREAK_RADIUS := 25.0

const Bands := preload("res://scripts/net/bands.gd")

var beyond: Node3D
var spawner: MobSpawner
## spawn -> Array[Mob]
var _bands := {}
var _tick := 0.0


static func attach(b: Node3D) -> GateWardens:
	var w := GateWardens.new()
	w.name = "GateWardens"
	w.beyond = b
	w.spawner = b.get_node_or_null("Mobs") as MobSpawner
	b.add_child(w)
	return w


func _process(delta: float) -> void:
	_tick -= delta
	if _tick > 0.0 or not beyond.ready_to_play:
		return
	_tick = 0.5
	var p: Vector3 = beyond.player.global_position
	for m: Node3D in beyond.spawns_root.get_children():
		var spawn := StringName(m.name)
		var st := GateLocks.state(spawn)
		if st == "broken" or st == "open":
			continue
		var d := Vector2(m.global_position.x - p.x, m.global_position.z - p.z).length()
		if d < GateLocks.FIND_RADIUS and GateLocks.mark(spawn, "found"):
			beyond._flash("A sealed gate: %s. Its wardens are near." % GateLocks.title(spawn))
		if spawner == null:
			if d < NO_MOBS_BREAK_RADIUS:
				_break(m)
			continue
		var band: Array = _bands.get(spawn, [])
		if band.is_empty():
			if d < GATHER_RADIUS and not Bands.taken("w:" + String(spawn)):
				_bands[spawn] = _gather(m)
			continue
		if d > DISPERSE_RADIUS:
			for mob in band:
				if is_instance_valid(mob):
					Bands.let_go(mob)
			_bands.erase(spawn)
			continue
		var alive := 0
		for mob in band:
			if is_instance_valid(mob) and not mob.is_dead():
				alive += 1
		if alive == 0:
			_bands.erase(spawn)
			_break(m)


func _break(m: Node3D) -> void:
	var spawn := StringName(m.name)
	GateLocks.mark(spawn, "broken")
	if m.has_meta("seal"):
		var seal := m.get_meta("seal") as GateSeal
		if is_instance_valid(seal):
			seal.break_seal()
		m.remove_meta("seal")
	Notices.tell("The seal on %s breaks. Walk through to open it from home." % GateLocks.title(spawn), 0.0, "", &"seal")


## The gates whose wardens stand here (scripts/net/shared_mobs.gd).
func held() -> Array:
	return _bands.keys().map(func(s: StringName) -> String: return "w:" + String(s))


## The other player's game has the band of this gate now, or has seen it beaten: that breaks the seal for both who are there.
func lose(key: String, beaten: bool) -> void:
	if not key.begins_with("w:"):
		return
	var spawn := StringName(key.substr(2))
	_bands.erase(spawn)
	var m := beyond.spawns_root.get_node_or_null(String(spawn)) as Node3D
	if beaten and m and not GateLocks.state(spawn) in ["broken", "open"] and beyond.player.global_position.distance_to(m.global_position) < GATHER_RADIUS:
		GateLocks.mark(spawn, "found")
		_break(m)


## The band for one gate, standing in its forecourt.
func _gather(m: Node3D) -> Array:
	var gen: BeyondWorldGen = beyond.gen
	var c := m.global_position
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(m.name)
	var biome := gen.biome_at(c.x, c.z)
	var here := Vector2(c.x, c.z)
	var ids: Array = spawner.poi_keepers("shrine", biome, rng, here) + spawner.poi_keepers("camp", biome, rng, here)
	var level := spawner.level_at(here) + EconomyBalance.guard_levels(here, 2)
	var fwd := -m.global_transform.basis.z   # out of the gate, into the land
	var band: Array = []
	for i in ids.size():
		var id: StringName = ids[i]
		var ang := (float(i) / ids.size() - 0.5) * 2.2 + rng.randf_range(-0.2, 0.2)
		var dir := fwd.rotated(Vector3.UP, ang)
		var dist := 6.0 if i == 0 else rng.randf_range(9.0, 15.0)
		var xz := Vector2(c.x + dir.x * dist, c.z + dir.z * dist)
		var mob := Mob.create(id, level)
		mob.ground_height = gen.height_at
		var y := gen.height_at(xz.x, xz.y) + 0.4
		if MobCatalog.MOBS[id].get("flying", false):
			y += float(MobCatalog.MOBS[id].get("hover", 3.0))
		mob.position = Vector3(xz.x, y, xz.y)
		mob.rotation.y = atan2(-dir.x, -dir.z)   # mobs face -z: look out over the land
		mob.home = mob.position
		mob.stay_put = true
		mob.set_meta(Bands.BAND, "w:" + String(m.name))
		if i == 0:
			var keys := Mob.ELITES.keys()
			mob.elite = String(keys[rng.randi() % keys.size()])
		spawner.let_in(mob, Callable(), self)
		band.append(mob)
	return band
