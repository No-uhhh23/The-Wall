class_name LootBag
extends Node3D
## Something you can loot. Anyone who walks up and presses E (or an NPC brain
## calling take()) gets everything in it.
##
## Two looks, no bags:
##  * "light" (every kill, chests, caches, dropped items): a soft column of
##    light rises out of the body over about a second and a half, with a bright
##    heart, drifting motes and a pool of light on the ground. Its colour says
##    the best thing inside: gold, blue (rare), violet (epic), amber (legendary).
##  * "fallen" (the local player's own pack, where they died): a wrapped pack
##    with a pale soul-blue rim glow, turning rune shards and a tall beacon you
##    can see from far away. It is remembered (FallenPack) and marked on the
##    map until you take it back.
## If the pack was the local player's, whoever else takes it earns a grudge:
## beat them in a duel back at the outpost to win it back.

const PICKUP_RANGE := 2.6

const OWN_LAYER := 1 << 18   ## its lights and the pack; the ground halo skips this layer
const BEAM_SHADER := preload("res://art/shaders/loot_beam.gdshader")
const SPARK_SHADER := preload("res://art/shaders/loot_spark.gdshader")

const GOLD := Color(1.0, 0.74, 0.34)
const RARITY_TINT := {
	"uncommon": Color(0.5, 0.95, 0.45),      # only for something to wear that beats yours
	"rare": Color(0.42, 0.66, 1.0),
	"epic": Color(0.78, 0.46, 1.0),
	"legendary": Color(1.0, 0.56, 0.16),
}
const TALLER := [1.0, 1.15, 1.3, 1.55, 1.85]      # the light by rank; it holds as many diamonds as the thing has in the bag
const FIND_TALL := 2.6      # times the height of an ordinary light
## Beyond this the light's meshes fade out (the fallen pack's beacon never does).
const VIEW_RANGE := 90.0

var items: Array = []
var gold: int = 0
var owner_name := ""
var killer_name := ""
var dropped_by_local_player := false
## What it is called in notices. No words float over it.
var title := ""
## "light" or "fallen". Empty: fallen for the local player's own death pack.
var style := ""
## Height of the light's heart above the ground (roughly the body's middle).
var core_height := 0.85
## Set for a FallenPack (the local player's remembered death pack).
var fallen_id := ""
## The light waits a moment (the body is still falling), then grows in.
var appear_delay := 0.35
var appear_time := 1.6
## Things somebody took from you are in it: whose grudges (Combat.HOLDS).
var holds_yours: Array = []
## The hero's first find (GearFinds): a tall light, and a card when it is taken.
var find := &""

var tint := GOLD
## Where somebody can get at what lies at a spot: the spot itself, or the nearest ground if that is over the brink
## of the world or in the fire. The land beyond sets it.
static var ashore := Callable()
const AFLOAT := Adventurer.SWIM_DEPTH - 0.25      # water this deep over it: it floats

var _came_ashore := false
var _water := -INF       # how high the water stands that it floats on
var _carrier: Node3D     # the body it rises out of, until that lies still
var _pack: Node3D
var _lamp := Vector3.ZERO
var _t := 0.0
var _fade := 0.0
var _geoms: Array[GeometryInstance3D] = []
var _core: MeshInstance3D
var _motes: GPUParticles3D
var _light: OmniLight3D
var _light_energy := 1.3
var _spin: Node3D
var _core_size := 1.0
var _leaving := false
var _halo: Decal
var _halo_size := 2.4
var _rank := 0             # 0 common .. 4 legendary, as UiTheme.RANK
var _better := false       # something in it beats what you wear

# Shared, built once: every light uses the same meshes and materials, with
# fade and tint set per instance.
static var _res := {}


func _ready() -> void:
	add_to_group("loot_bags")
	if style == "":
		style = "fallen" if dropped_by_local_player else "light"
	if title == "":
		title = "%s's pack" % owner_name if owner_name != "" else "A pack"
	if style == "fallen":
		add_to_group("fallen_packs")
		tint = FallenPack.SOUL
		_build_fallen()
	else:
		tint = _tint_for_contents()
		_build_light()
	for g in _geoms:
		g.set_instance_shader_parameter("tint", tint)
	_apply_fade(0.0)


func _process(delta: float) -> void:
	_t += delta
	if _leaving:
		return
	if _carrier != null:
		_keep_up()
	if _fade < 1.0:
		var k := clampf((_t - appear_delay) / maxf(appear_time, 0.01), 0.0, 1.0)
		# Ease out, with the heart swelling a touch past full before settling.
		_fade = 1.0 - pow(1.0 - k, 3.0)
		_apply_fade(_fade)
		if _core:
			var swell := 1.0 + 0.35 * sin(k * PI) * (1.0 - k * 0.3)
			_core.scale = Vector3.ONE * lerpf(0.15, 1.0, _fade) * swell * _core_size
			_core.position.y = lerpf(core_height - 0.3, core_height, _fade)
		if _motes and not _motes.emitting and _fade > 0.25:
			_motes.emitting = true
		if _fade >= 1.0 and _spin == null and _carrier == null and _water == -INF:
			set_process(false)   # the shaders animate on their own from here
	if _water > -INF:
		_rock()
	if _spin:
		_spin.rotation.y += delta * 0.6
		# Brighter the nearer you are, so it calls to you as you approach.
		var cam := get_viewport().get_camera_3d()
		if cam and _light:
			var d := cam.global_position.distance_to(global_position)
			var near := clampf(1.0 - (d - 6.0) / 40.0, 0.0, 1.0)
			_light.light_energy = _light_energy * _fade * (0.8 + 0.5 * near + 0.15 * sin(_t * 2.2))


## Lies at `p`, or where one can get at it: on deep water it floats.
func lay(p: Vector3) -> void:
	global_position = _within_reach(p)


func _within_reach(p: Vector3) -> Vector3:
	if ashore.is_valid():
		var to: Vector3 = ashore.call(p)
		_came_ashore = to != p
		p = to
	_water = Adventurer.water_at(p.x, p.z)
	if _water - p.y < AFLOAT:
		_water = -INF
		return p
	p.y = _water - (0.12 if style == "fallen" else 0.0)
	return p


## Up and down with the water. It is a hand's breadth, so what is saved and what is in reach stay as they are.
func _rock() -> void:
	global_position.y = _water - (0.12 if _pack else 0.0) + sin(_t * 1.7) * 0.05
	if _pack:
		lean(Vector3(sin(_t * 1.1) * 0.07, 1.0, cos(_t * 0.9) * 0.07))


## Stays with a body that is still falling or sliding, then lies where it lies.
func follow(corpse: Node3D) -> void:
	if _came_ashore:      # the body falls on without it
		return
	_carrier = corpse
	set_process(true)


func _keep_up() -> void:
	var rest: GroundRest = null
	if is_instance_valid(_carrier):
		var who: Node = _carrier.get_node("Combatant") if _carrier.has_node("Combatant") else _carrier
		rest = who.get("rest")
	if rest == null:
		if not is_instance_valid(_carrier) or _t > 1.0:      # gone, or on its feet again
			_carrier = null
			if fallen_id != "":
				FallenPack.moved(self)
		return
	if rest.lying > 0.0:
		# The light rises out of the middle of the body; your pack stands at its feet.
		var at := rest.middle if style != "fallen" else rest.body.global_position
		var to := _within_reach(at + Vector3(0, 0.05, 0))
		global_position = global_position.lerp(to, 1.0 if _came_ashore else rest.lying)
		lean(Vector3.UP if _water > -INF else Vector3.UP.slerp(rest.normal, rest.lying))
	if rest.still or _came_ashore:
		_carrier = null
		if fallen_id != "":
			FallenPack.moved(self)


## Lays the ring (and your pack) on ground that slopes; the light stays upright.
func lean(normal: Vector3) -> void:
	var up := Quaternion(Vector3.UP, normal.normalized())
	if _halo:
		_halo.basis = Basis(up)
	if _pack:
		_pack.quaternion = up * Quaternion(Vector3.UP, _pack.get_meta(&"yaw"))
		if _core:
			_core.position = _pack.transform * _lamp
			core_height = _core.position.y


func _exit_tree() -> void:
	# A companion carried it home (emptied it and freed it): no longer lying here.
	if fallen_id != "" and items.is_empty() and gold <= 0:
		FallenPack.forget(fallen_id)


func summary() -> String:
	var parts: Array = []
	if not items.is_empty():
		parts.append("%d item%s" % [items.size(), "" if items.size() == 1 else "s"])
	if gold > 0:
		parts.append("%d gold" % gold)
	return ", ".join(parts) if not parts.is_empty() else "nothing"


## Of the bags within reach, the one the player looks at.
static func meant_by(who: Node3D) -> LootBag:
	var best: LootBag
	var least := INF
	for b: Node3D in who.get_tree().get_nodes_in_group("loot_bags"):
		if b.global_position.distance_to(who.global_position) <= reach_of(who):
			var c := AimedAt.cost(who, b.global_position, 0.8)
			if c < least:
				least = c
				best = b as LootBag
	return best


## How far someone can be and still take it: you lean down from the saddle.
static func reach_of(taker: Node) -> float:
	var look: Variant = taker.get("look") if taker else null
	return PICKUP_RANGE + (1.4 if look != null and look.get("seated") == true else 0.0)


## Hands everything to `taker`. Returns false if they're too far or dead.
func take(taker: Node3D) -> bool:
	if _leaving or taker == null or Combat.is_dead(taker) or taker.global_position.distance_to(global_position) > reach_of(taker):
		return false
	# A full pack takes what it can and leaves the rest lying. Your own pack
	# always goes back on your shoulder, whole.
	var left: Array = []
	if Combat.is_local_player(taker) and not dropped_by_local_player:
		left = _leave_what_does_not_fit()
		if items.is_empty() and gold <= 0 and not left.is_empty():
			items = left
			Combat.events.notice.emit("Your pack is full (%d of %d spaces). Drop something, or have %s sew you a bigger one." % [
					PlayerData.bag.size(), PlayerData.bag_capacity, PlayerData.Outfitting.keeper_text("pack")])
			return false
	if dropped_by_local_player and Combat.is_local_player(taker):
		PlayerData.already_earned(gold)   # your own purse back is not new income
	PlayerData.getting_back = dropped_by_local_player and Combat.is_local_player(taker)
	var first := find != &"" and Combat.is_local_player(taker) and not PlayerData.first_find \
			and items.any(func(it: Dictionary) -> bool: return StringName(str(it.get("id", ""))) == find)
	if first:
		GearFinds.taken(find)
	Combat.give_loot(taker, items, gold)
	PlayerData.getting_back = false
	var taker_name := Combat.display_name_of(taker)
	if dropped_by_local_player and not Combat.is_local_player(taker) and (not items.is_empty() or gold > 0):
		FallenPack.forget(fallen_id, false)      # written together with the grudge
		fallen_id = ""
		Combat.add_grudge(taker_name, items, gold, {"who": Combat.person_of(taker)})
		holds_yours.append(taker_name)
		Combat.events.notice.emit("%s took your pack. Find them at the outpost and challenge them to win it back." % taker_name)
	elif Combat.is_local_player(taker):
		LootFeed.took(items, gold, find if first and not Notices.in_fight() else &"")
		if owner_name == Combat.display_name_of(taker):
			Combat.events.notice.emit("You have your pack back.")
		Combat.got_back(holds_yours)
		holds_yours = []
	if not holds_yours.is_empty():
		taker.set_meta(Combat.HOLDS, Combat.holds_yours(taker) + holds_yours)
	Combat.events.loot_taken.emit(self, taker)
	items = left
	gold = 0
	if not left.is_empty():
		Combat.events.notice.emit("Your pack is full. You leave %d thing%s here." % [left.size(), "" if left.size() == 1 else "s"])
		return true
	if fallen_id != "":
		FallenPack.forget(fallen_id)
		fallen_id = ""
	_vanish()
	return true


## Splits off and returns the items the player has no space for.
func _leave_what_does_not_fit() -> Array:
	var fits: Array = []
	var left: Array = []
	var room := PlayerData.bag_capacity - PlayerData.bag.size()
	var stacked := {}      # new stacks that already have a space from this pile
	# What beats your own goes in first.
	var better := func(it: Dictionary) -> bool: return GearCompare.beats_worn(StringName(str(it.get("id", ""))))
	for it: Dictionary in items.filter(better) + items.filter(func(i: Dictionary) -> bool: return not better.call(i)):
		var id := StringName(str(it.get("id", "loot")))
		var kind: String = PlayerData.item(id).kind
		var need := int(it.get("count", 1))
		if kind == "quest" or (kind in PlayerData.STACKING and (stacked.has(id) or PlayerData.count_of(id) > 0)):
			need = 0
		elif kind in PlayerData.STACKING:
			need = 1
			stacked[id] = true
		if need <= room:
			room -= need
			fits.append(it)
		else:
			stacked.erase(id)
			left.append(it)
	items = fits
	return left


## Taken: out of every list at once, then the light flares up and is gone.
func _vanish() -> void:
	_leaving = true
	remove_from_group("loot_bags")
	remove_from_group("fallen_packs")
	if not is_inside_tree():
		queue_free()
		return
	if _motes:
		_motes.emitting = false
	var from := _fade
	var tw := create_tween().set_parallel(true)
	tw.tween_method(_apply_fade, from, 0.0, 0.45).set_ease(Tween.EASE_IN)
	if _core:
		tw.tween_property(_core, "scale", Vector3.ONE * 1.8, 0.45).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		tw.tween_property(_core, "position:y", _core.position.y + 0.9, 0.45).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	if _spin:
		tw.tween_property(_spin, "scale", Vector3.ONE * 0.01, 0.4)
	tw.chain().tween_callback(queue_free)


func _apply_fade(f: float) -> void:
	for g in _geoms:
		if is_instance_valid(g):
			g.set_instance_shader_parameter("fade", f)
	if _light:
		_light.light_energy = _light_energy * f
	if _halo:
		_halo.modulate.a = f
		# The ring opens outward as it fades in.
		var w := _halo_size * lerpf(0.4, 1.0, smoothstep(0.0, 1.0, f))
		_halo.size = Vector3(w, _halo.size.y, w)


## Gold for ordinary finds; blue, violet or amber when something rare is inside,
## green when it is a plain thing but better than what you wear.
func _tint_for_contents() -> Color:
	if find != &"":
		_rank = UiTheme.RANK.get(PlayerData.item(find).rarity, 0)
		_better = GearCompare.beats_worn(find)
		return RARITY_TINT.get(PlayerData.item(find).rarity, RARITY_TINT.uncommon)
	const ORDER := ["common", "uncommon", "rare", "epic", "legendary"]
	var best := -1
	for it in items:
		var id := StringName(str((it as Dictionary).get("id", "")))
		if id == &"":
			continue
		var r := ORDER.find(str(PlayerData.item(id).get("rarity", "common")))
		best = maxi(best, r)
	_rank = maxi(best, 0)
	_better = items.any(func(it: Dictionary) -> bool: return GearCompare.beats_worn(StringName(str(it.get("id", "")))))
	if best >= 2:
		return RARITY_TINT[ORDER[best]]
	if _better:
		return RARITY_TINT.uncommon
	return GOLD


# --- looks -------------------------------------------------------------------

static func _shared() -> Dictionary:
	if not _res.is_empty():
		return _res
	var beam := QuadMesh.new()
	beam.size = Vector2(1.0, 3.4)
	var beacon := QuadMesh.new()
	beacon.size = Vector2(1.2, 34.0)
	for m: QuadMesh in [beam, beacon]:   # the card turns to the eye: never cull it by its edge
		m.custom_aabb = AABB(Vector3(-m.size.x, -m.size.y * 0.5, -m.size.x), Vector3(m.size.x * 2.0, m.size.y, m.size.x * 2.0))
	var quad := QuadMesh.new()
	quad.size = Vector2(1.2, 1.2)
	var mote := QuadMesh.new()
	mote.size = Vector2(1, 1)
	var beam_mat := ShaderMaterial.new()
	beam_mat.shader = BEAM_SHADER
	beam_mat.render_priority = 1      # after a lake, whose middle may be nearer than the light
	var haze_mat := ShaderMaterial.new()
	haze_mat.shader = BEAM_SHADER
	haze_mat.render_priority = 1
	haze_mat.set_shader_parameter("energy", 0.4)
	haze_mat.set_shader_parameter("streak_speed", 0.3)
	var beacon_mat := ShaderMaterial.new()
	beacon_mat.shader = BEAM_SHADER
	beacon_mat.render_priority = 1
	beacon_mat.set_shader_parameter("energy", 0.9)
	beacon_mat.set_shader_parameter("streak_speed", 0.25)
	beacon_mat.set_shader_parameter("sway", 0.0)
	var core_mat := ShaderMaterial.new()
	core_mat.shader = SPARK_SHADER
	core_mat.set_shader_parameter("rays", 1.0)
	core_mat.set_shader_parameter("energy", 1.5)
	core_mat.set_shader_parameter("bob", 0.06)
	core_mat.render_priority = 1
	var mote_mat := ShaderMaterial.new()
	mote_mat.shader = SPARK_SHADER
	mote_mat.set_shader_parameter("core", 0.25)
	mote_mat.set_shader_parameter("energy", 3.0)
	mote.material = mote_mat
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.38
	pm.direction = Vector3.UP
	pm.spread = 22.0
	pm.initial_velocity_min = 0.25
	pm.initial_velocity_max = 0.7
	pm.gravity = Vector3(0, 0.35, 0)
	pm.damping_min = 0.1
	pm.damping_max = 0.3
	pm.scale_min = 0.05
	pm.scale_max = 0.13
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.6
	pm.turbulence_noise_scale = 2.2
	pm.turbulence_influence_min = 0.05
	pm.turbulence_influence_max = 0.12
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.18, 0.7, 1.0])
	ramp.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0.7), Color(1, 1, 1, 0)])
	var rt := GradientTexture1D.new()
	rt.gradient = ramp
	pm.color_ramp = rt
	_res = {"beam": beam, "beacon": beacon, "quad": quad, "mote": mote, "halo_tex": _halo_texture(false), "halo_glow": _halo_texture(true),
		"beam_mat": beam_mat, "haze_mat": haze_mat, "beacon_mat": beacon_mat, "core_mat": core_mat, "pm": pm}
	return _res


func _fx(mesh: Mesh, mat: Material, pos: Vector3, far := VIEW_RANGE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.layers = OWN_LAYER
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	if far > 0.0:
		mi.visibility_range_end = far
		mi.visibility_range_end_margin = 12.0
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	add_child(mi)
	_geoms.append(mi)
	return mi


## The soft pool of light on the ground: a Decal, so it lies on slopes and
## bumps instead of a flat card that sinks into the dirt on one side.
func _add_halo(width: float) -> void:
	_halo_size = width
	_halo = Decal.new()
	_halo.name = "Halo"
	_halo.cull_mask = 0xFFFFF & ~OWN_LAYER   # the ground only: it used to paint itself on the beam and the pack
	_halo.normal_fade = 0.45
	_halo.texture_albedo = _shared().halo_tex
	_halo.texture_emission = _shared().halo_glow
	_halo.emission_energy = 1.6
	_halo.albedo_mix = 0.35
	_halo.modulate = Color(tint, 0.0)
	# Tall enough for a steep slope under a 3.6 m pool; fades keep bodies clean.
	_halo.size = Vector3(width, 3.0, width)
	_halo.upper_fade = 0.25
	_halo.lower_fade = 0.25
	_halo.distance_fade_enabled = true
	_halo.distance_fade_begin = VIEW_RANGE - 12.0
	_halo.distance_fade_length = 12.0
	add_child(_halo)


## The halo's picture, drawn once: an inner glow, a thin ring and a circle of
## rune dashes (what loot_halo.gdshader drew on the old flat card).
## glow: the emission picture (brightness in the colour, no alpha).
static func _halo_texture(glow: bool) -> ImageTexture:
	const N := 128
	var img := Image.create(N, N, false, Image.FORMAT_RGBA8)
	for y in N:
		for x in N:
			var p := Vector2((x + 0.5) / N * 2.0 - 1.0, (y + 0.5) / N * 2.0 - 1.0)
			var r := p.length()
			var rr := 0.78
			var pool := exp(-r * r * 5.0) * 0.55
			var ring := exp(-pow((r - rr) * 26.0, 2.0)) * 0.8
			var seg := fposmod(atan2(p.y, p.x) / TAU * 18.0, 1.0)
			var on := smoothstep(0.1, 0.2, seg) * (1.0 - smoothstep(0.55, 0.65, seg))
			var dashes := on * exp(-pow((r - rr - 0.11) * 40.0, 2.0)) * 0.7
			var a := clampf((pool + ring + dashes) * (1.0 - smoothstep(0.92, 1.0, r)), 0.0, 1.0)
			img.set_pixel(x, y, Color(a, a, a, 1.0) if glow else Color(1, 1, 1, a))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _add_motes(at: Vector3, amount: int, far: float) -> void:
	var r := _shared()
	_motes = GPUParticles3D.new()
	_motes.amount = amount
	_motes.lifetime = 2.4
	_motes.preprocess = 0.0
	_motes.emitting = false
	_motes.process_material = r.pm
	_motes.draw_pass_1 = r.mote
	_motes.position = at
	_motes.layers = OWN_LAYER
	_motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_motes.visibility_aabb = AABB(Vector3(-1.5, -0.5, -1.5), Vector3(3, 5, 3))
	_motes.visibility_range_end = far
	add_child(_motes)
	_geoms.append(_motes)


func _add_light(at: Vector3, rng: float, energy: float, fade_from: float) -> void:
	_light = OmniLight3D.new()
	_light.light_color = tint
	_light.omni_range = rng
	_light.omni_attenuation = 1.4
	_light_energy = energy
	_light.light_energy = 0.0
	_light.shadow_enabled = false
	_light.light_specular = 0.3
	_light.distance_fade_enabled = true
	_light.distance_fade_begin = fade_from
	_light.distance_fade_length = 12.0
	_light.position = at
	add_child(_light)


func _build_light() -> void:
	var r := _shared()
	var rare := tint != GOLD
	_add_halo(2.4)
	var beam := _fx(r.beam, r.beam_mat, Vector3(0, core_height + 1.45, 0))
	var haze := _fx(r.beam, r.haze_mat, Vector3(0, core_height + 0.9, 0))
	haze.scale = Vector3(1.9, 0.62, 1.9)   # a wide soft glow around the column
	beam.set_instance_shader_parameter("pips", _rank + (10.0 if _better else 0.0))
	if rare:
		beam.scale = Vector3(1.1, TALLER[_rank], 1.1)
		beam.position.y = core_height - 0.25 + 1.7 * TALLER[_rank]
	if find != &"":      # stands out over the grass and over every other light
		beam.scale = Vector3(1.5, FIND_TALL, 1.5)
		beam.position.y = core_height - 0.25 + 1.7 * FIND_TALL
	_core = _fx(r.quad, r.core_mat, Vector3(0, core_height, 0))
	_core.sorting_offset = 0.5
	_add_motes(Vector3(0, core_height, 0), 26 if find != &"" else 16 if rare else 12, 45.0)
	_add_light(Vector3(0, core_height + 0.4, 0), 6.5 if find != &"" else 4.5, 2.4 if find != &"" else 1.6 if rare else 1.2, 30.0)


func _build_fallen() -> void:
	var r := _shared()
	# The pack itself: your satchel, the crimson cloak rolled on top of it, and
	# your staff planted beside it with a lantern of soul-light hung from the top.
	var rim := {"outline": true, "rim_color": FallenPack.SOUL, "rim_strength": 0.25, "rim_sun_bias": 0.0, "specular_strength": 0.1}
	var pack := Node3D.new()
	pack.rotation.y = randf() * TAU
	pack.set_meta(&"yaw", pack.rotation.y)
	_pack = pack
	pack.scale = Vector3.ONE * 1.2
	add_child(pack)
	ChestModels.make(pack, "satchel", 7)
	var wood := ArtStyle.toon(Color(0.3, 0.2, 0.13), {"outline": true})
	var iron := ArtStyle.toon(Color(0.2, 0.19, 0.2), {"outline": true})
	var cloth := ArtStyle.toon(ArtStyle.PALETTE.crimson.darkened(0.35), rim)
	var strap := ArtStyle.toon(Color(0.24, 0.15, 0.09), {"outline": true})
	const HOOK := Vector3(0.5, 1.6, 0.0)
	var parts := [
		# mesh, position, rotation, scale, material
		[_capsule(0.115, 0.72), Vector3(0.0, 0.1, 0.36), Vector3(0, 0.15, PI * 0.5), Vector3.ONE, cloth],
		[_cyl(0.122, 0.035), Vector3(-0.17, 0.1, 0.385), Vector3(0, 0.15, PI * 0.5), Vector3.ONE, strap],
		[_cyl(0.122, 0.035), Vector3(0.17, 0.1, 0.335), Vector3(0, 0.15, PI * 0.5), Vector3.ONE, strap],
		[_cyl(0.022, 1.95), Vector3(0.62, 0.85, 0.0), Vector3(0.03, 0, 0.05), Vector3.ONE, wood],
		[_cyl(0.034, 0.12), Vector3(0.6, 1.3, 0.01), Vector3(0.03, 0, 0.05), Vector3.ONE, strap],
		[_cyl(0.011, 0.16), Vector3(0.52, 1.7, 0.01), Vector3(0, 0, PI * 0.5), Vector3.ONE, iron],
		[_cyl(0.075, 0.02), HOOK - Vector3(0, 0.12, 0), Vector3.ZERO, Vector3.ONE, iron],
		[_cyl(0.055, 0.035), HOOK + Vector3(0, 0.03, 0), Vector3.ZERO, Vector3.ONE, iron],
		[_cyl(0.008, 0.08), HOOK + Vector3(0, 0.075, 0), Vector3.ZERO, Vector3.ONE, iron],
		[_sphere(0.05), HOOK - Vector3(0, 0.05, 0), Vector3.ZERO, Vector3(1, 1.2, 1), ArtStyle.glow(FallenPack.SOUL, 2.0)],
	]
	for k in 4:
		var bar := Vector3(0.062, 0, 0).rotated(Vector3.UP, TAU * k / 4.0 + 0.4)
		parts.append([_cyl(0.007, 0.15), HOOK + bar - Vector3(0, 0.045, 0), Vector3.ZERO, Vector3.ONE, iron])
	for e in parts:
		var mi := MeshInstance3D.new()
		mi.mesh = e[0]
		mi.position = e[1]
		mi.rotation = e[2]
		mi.scale = e[3]
		mi.material_override = e[4]
		pack.add_child(mi)
	for vi: VisualInstance3D in pack.find_children("*", "VisualInstance3D", true, false):
		vi.layers = OWN_LAYER
	# Three rune shards turning slowly around it.
	_spin = Node3D.new()
	_spin.position.y = 0.55
	add_child(_spin)
	var shard_mesh := PrismMesh.new()
	shard_mesh.size = Vector3(0.1, 0.26, 0.05)
	var shard_mat := ArtStyle.glow(FallenPack.SOUL, 4.0)
	for i in 3:
		var sh := MeshInstance3D.new()
		sh.mesh = shard_mesh
		sh.layers = OWN_LAYER
		sh.material_override = shard_mat
		var a := TAU * i / 3.0
		sh.position = Vector3(cos(a) * 0.75, 0.12 * sin(a * 2.0), sin(a) * 0.75)
		sh.rotation.y = -a
		sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_spin.add_child(sh)
	# Light: a wide pool, a small soul flame above the pack, motes and a tall
	# beacon that stays visible from anywhere nearby.
	_add_halo(3.6)
	# The soul flame sits in the lantern.
	_lamp = HOOK - Vector3(0, 0.05, 0)
	var lamp := pack.transform * _lamp
	core_height = lamp.y
	_core = _fx(r.quad, r.core_mat, lamp, 0.0)
	_core.sorting_offset = 0.5
	_core_size = 0.55
	_fx(r.beacon, r.beacon_mat, Vector3(0, 17.2, 0), 0.0)
	_add_motes(Vector3(0, 0.5, 0), 18, 70.0)
	_add_light(Vector3(0, 1.2, 0), 6.0, 1.8, 120.0)


static func _capsule(r: float, h: float) -> CapsuleMesh:
	var m := CapsuleMesh.new()
	m.radius = r
	m.height = h
	return m


static func _sphere(r: float) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	return m


static func _cyl(r: float, h: float) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = r
	m.bottom_radius = r
	m.height = h
	return m


static func _box(size: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = size
	return m
