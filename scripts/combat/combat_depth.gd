class_name CombatDepth
extends RefCounted
## The second layer of fighting: what makes a fight readable and lets skill
## beat numbers. Combat.deal_damage() calls modify() before the defender's
## block/parry/dodge and after_hit() once damage has landed.
##
##  - Weak points: every monster is weak to some damage types and shrugs off
##    others (WEAKNESS, or "weak"/"resist" arrays in its MobCatalog entry).
##    Weak hits do +50% (+35% on bosses) and break stance faster. What you've
##    learned about a species is kept in the bestiary (SaveGame.extra) and
##    shown under its health bar.
##  - Stance and Exposed: breaking a foe's poise or parrying them leaves them
##    Exposed for a moment (gold ring over their head). The next hit on an
##    Exposed foe is a Riposte: double damage (x2.5 for heavies), always crits.
##  - Flanking: hits from behind do +30% and break stance harder. Companions
##    and skirmishers circle for it.
##  - Perfect dodge: rolling through a blow at the last instant gives Focus
##    (a breath of slow time, stamina back, +30% on your next hit).
##  - Feint: press block during your own heavy windup to cancel it (people
##    who read your windup will flinch for nothing). Costs a little stamina.
##  - Mercy: beaten adventurers beyond the Wall may beg. Spare them (Y) for a
##    ransom and a name for mercy, or finish them and be known as ruthless.

const WEAK_MULT := 1.5
const WEAK_MULT_BOSS := 1.35
const RESIST_MULT := 0.6
const RESIST_MULT_BOSS := 0.7
const FLANK_MULT := 1.3
const FLANK_MULT_BOSS := 1.2
const FLANK_ANGLE := 115.0          # degrees off the target's facing that count as behind
const RIPOSTE_MULT := 2.0
const RIPOSTE_MULT_HEAVY := 2.5
const RIPOSTE_MULT_RANGED := 1.5
const EXPOSED_MOB_SEC := 1.6
const EXPOSED_BOSS_SEC := 1.2
const EXPOSED_PERSON_SEC := 1.1
const FOCUS_SEC := 1.6
const FOCUS_MULT := 1.3
const PERFECT_DODGE_SEC := 0.15     # into the roll: dodges this early are perfect
const FEINT_STAMINA := 8.0
const MERCY_SEC := 14.0             # how long a beaten adventurer waits on their knees

## Per species: [weak types], [resisted types]. Unknown species fall back on
## their home region (see _region_affinity) so new monsters get sensible ones.
const WEAKNESS := {
	&"thornback_boar": [["pierce", "fire"], ["blunt"]],
	&"mossling": [["fire", "slash"], ["blunt", "nature"]],
	&"hollow_stalker": [["fire", "blunt"], ["shadow"]],
	&"gloomweaver": [["fire"], ["shadow", "poison"]],
	&"rimeclaw": [["fire"], ["frost"]],
	&"frostwisp": [["fire", "pierce"], ["frost", "slash"]],
	&"dune_stinger": [["blunt", "frost"], ["fire", "pierce"]],
	&"sunscar_vulture": [["pierce"], ["fire"]],
	&"bog_lurker": [["fire"], ["blunt", "poison"]],
	&"mire_serpent": [["frost", "slash"], ["poison"]],
	&"cinder_imp": [["frost"], ["fire"]],
	&"slag_golem": [["frost", "blunt"], ["fire", "slash", "pierce"]],
	&"shardling": [["blunt"], ["magic", "slash"]],
	&"prism_wisp": [["shadow", "blunt"], ["magic"]],
	&"stonehorn_ram": [["pierce"], ["blunt"]],
	&"crag_sentinel": [["blunt", "magic"], ["slash", "pierce"]],
	&"briar_hound": [["fire"], ["nature"]],
	&"sporecap": [["fire", "slash"], ["poison", "nature"]],
	&"glacier_wyrm": [["fire"], ["frost"]],
	&"sand_basilisk": [["frost", "pierce"], ["fire"]],
	&"fen_strider": [["fire", "blunt"], ["poison"]],
	&"magma_hound": [["frost"], ["fire"]],
	&"shardhorn_stag": [["blunt"], ["magic"]],
	&"crag_gryphon": [["pierce"], ["blunt"]],
	&"revenant": [["blunt", "fire"], ["pierce", "shadow"]],
	&"revenant_archer": [["blunt", "fire"], ["pierce", "shadow"]],
	&"rootwarden": [["fire"], ["nature", "pierce"]],
	&"ashmaw": [["frost"], ["fire"]],
	&"hrimgar": [["fire"], ["frost"]],
	&"hollow_king": [["fire", "blunt"], ["shadow"]],
	&"varkhul": [["frost"], ["fire", "slash"]],
	&"glasswarden": [["blunt"], ["magic", "slash"]],
	&"old_gnasher": [["pierce"], ["blunt"]],
	&"sandmaw": [["frost"], ["fire"]],
	&"bog_mother": [["fire"], ["poison", "blunt"]],
}

const TYPE_NAMES := {
	"slash": "Slash", "blunt": "Blunt", "pierce": "Pierce", "magic": "Arcane",
	"fire": "Fire", "frost": "Frost", "shadow": "Shadow", "nature": "Nature", "poison": "Poison",
}

## Fight barks for adventurers with no lines of their own (rivals).
const BARKS := {
	"taunt": ["Your pack's heavier than it looks.", "Should've stayed behind the Wall.", "Nothing personal.", "I'll make this quick."],
	"parry": ["Too slow!", "Ha! Again?", "Readable.", "Not like that."],
	"guard_break": ["Your guard's gone!", "Open!", "Got you now."],
	"low": ["That stings...", "Not yet...", "Lucky cut."],
	"flee": ["Keep it! It's not worth dying for!", "I'm out!", "Another day, then."],
	"beg": ["Mercy! Take what you want!", "Enough, enough! I yield!", "Please. I've a family back at the outpost."],
	"spared": ["I won't forget this.", "You're better than the stories.", "Thank you. Truly."],
	"riposte": ["Now!", "There!"],
	"kill": ["Down you go.", "Next."],
	"feint": ["Flinched!", "Made you look."],
}

static var _bark_t := {}   # node instance id -> msec of last bark


# --- weak points -------------------------------------------------------------

static func species_of(node: Node) -> StringName:
	if node == null or not is_instance_valid(node):
		return &""
	var id = node.get("mob_id")
	if id != null:
		return StringName(str(id))
	var d = node.get("def")
	if d is Dictionary and d.has("id"):
		return StringName(str(d.id))
	return &""


## [weak types, resisted types] for anything (people: none).
static func affinities(node: Node) -> Array:
	if node == null or not is_instance_valid(node) or not node.has_method("collision_size"):
		return [[], []]
	var d = node.get("def")
	if d is Dictionary and (d.has("weak") or d.has("resist")):
		return [Array(d.get("weak", [])), Array(d.get("resist", []))]
	var sp := species_of(node)
	if WEAKNESS.has(sp):
		return WEAKNESS[sp]
	return _region_affinity(d if d is Dictionary else {}, (node.get("flying") == true))


static func _region_affinity(d: Dictionary, flying: bool) -> Array:
	var weak: Array = []
	var res: Array = []
	var biomes: Array = d.get("biomes", [])
	var b := int(biomes[0]) if biomes.size() > 0 else -1
	match b:
		0, 1:
			weak = ["fire"]; res = ["nature"]
		2:
			weak = ["fire"]; res = ["frost"]
		3, 5:
			weak = ["frost"]; res = ["fire"]
		4:
			weak = ["fire"]; res = ["poison"]
		6:
			weak = ["blunt"]; res = ["magic"]
		7:
			weak = ["pierce"]; res = ["blunt"]
		_:
			weak = ["blunt"]; res = ["shadow"]   # castle dead
	if flying and not weak.has("pierce"):
		weak.append("pierce")
	return [weak, res]


## Damage multiplier for a hit of `type` on `node`: 1.0, weak or resisted.
static func type_mult(node: Node, type: String) -> float:
	var aff := affinities(node)
	var boss: bool = (node.get("is_boss") == true) if node else false
	if (aff[0] as Array).has(type):
		return WEAK_MULT_BOSS if boss else WEAK_MULT
	if (aff[1] as Array).has(type):
		return RESIST_MULT_BOSS if boss else RESIST_MULT
	return 1.0


static func bestiary() -> Dictionary:
	if not SaveGame.extra.has("bestiary") or not SaveGame.extra["bestiary"] is Dictionary:
		SaveGame.extra["bestiary"] = {}
	return SaveGame.extra["bestiary"]


## The local player found out how `type` works on this species.
static func learn(node: Node, type: String, mult: float) -> bool:
	var sp := String(species_of(node))
	if sp == "" or type == "":
		return false
	var b := bestiary()
	var e: Dictionary = b.get(sp, {})
	var kind := "weak" if mult > 1.0 else ("resist" if mult < 1.0 else "plain")
	if e.get(type, "") == kind:
		return false
	e[type] = kind
	b[sp] = e
	return kind != "plain"


## "Weak: Fire, Pierce   Resists: Frost" from what you've learned so far.
static func known_line(node: Node) -> String:
	var sp := String(species_of(node))
	if sp == "":
		return ""
	var e: Dictionary = bestiary().get(sp, {})
	var weak: Array = []
	var res: Array = []
	for t in e:
		if e[t] == "weak":
			weak.append(TYPE_NAMES.get(t, t))
		elif e[t] == "resist":
			res.append(TYPE_NAMES.get(t, t))
	var parts: Array = []
	if weak.size() > 0:
		parts.append("Weak: " + ", ".join(weak))
	if res.size() > 0:
		parts.append("Resists: " + ", ".join(res))
	return "   ".join(parts)


# --- facing, stance and exposure ---------------------------------------------

static func facing_of(node: Node3D) -> Vector3:
	var c := Combat.combatant_of(node)
	if c:
		return c.forward()
	var f := -node.global_basis.z
	f.y = 0.0
	return f.normalized() if f.length_squared() > 0.0001 else Vector3.FORWARD


## True when `attacker` stands behind `target`.
static func is_behind(attacker: Node, target: Node) -> bool:
	if not (attacker is Node3D) or not (target is Node3D):
		return false
	var to: Vector3 = (attacker as Node3D).global_position - (target as Node3D).global_position
	to.y = 0.0
	if to.length() < 0.2:
		return false
	return rad_to_deg(facing_of(target as Node3D).angle_to(to.normalized())) > FLANK_ANGLE


## Stance (poise) left, 0..1, for people and monsters.
static func stance_ratio(node: Node) -> float:
	var c := Combat.combatant_of(node)
	if c:
		return clampf(c.poise / maxf(c.max_poise, 1.0), 0.0, 1.0)
	var p = node.get("_poise") if node else null
	var d = node.get("def") if node else null
	if p != null and d is Dictionary:
		return clampf(float(p) / maxf(float(d.get("poise", 20.0)), 1.0), 0.0, 1.0)
	return 1.0


static func expose(node: Node, seconds: float) -> void:
	if node == null or not is_instance_valid(node) or Combat.is_dead(node):
		return
	node.set_meta("exposed_until", Combat.now_msec() + int(seconds * 1000.0))
	if node is Node3D and (node as Node3D).is_inside_tree():
		_exposed_mark(node as Node3D, seconds)


static func is_exposed(node: Node) -> bool:
	return node != null and is_instance_valid(node) and node.has_meta("exposed_until") \
			and Combat.now_msec() < int(node.get_meta("exposed_until"))


static func clear_exposed(node: Node) -> void:
	if node and is_instance_valid(node) and node.has_meta("exposed_until"):
		node.remove_meta("exposed_until")
		var m := node.get_node_or_null("ExposedMark")
		if m:
			m.queue_free()


## Seconds until a winding-up attacker strikes (INF when it isn't winding up).
static func time_to_strike(node: Node) -> float:
	if node == null or not is_instance_valid(node):
		return INF
	var c := Combat.combatant_of(node)
	if c:
		return c.time_to_strike()
	var st = node.get("state")
	var a = node.get("_attack")
	if st == null or int(st) != 4 or not (a is Dictionary) or (a as Dictionary).is_empty() or (node.get("_attack_struck") == true):
		return INF
	return maxf(float(a.get("windup", 0.4)) - float(node.get("_attack_t")), 0.0)


## True while `node` winds up something that can't be blocked: roll away.
static func is_perilous(node: Node) -> bool:
	if node == null or not is_instance_valid(node):
		return false
	var a = node.get("_attack")
	return a is Dictionary and bool((a as Dictionary).get("unblockable", false)) and time_to_strike(node) < INF


static func grant_focus(node: Node) -> void:
	node.set_meta("focus_until", Combat.now_msec() + int(FOCUS_SEC * 1000.0))


static func has_focus(node: Node) -> bool:
	return node != null and is_instance_valid(node) and node.has_meta("focus_until") \
			and Combat.now_msec() < int(node.get_meta("focus_until"))


# --- the hooks Combat.deal_damage calls --------------------------------------

## Before the defender's guard. Multiplies `amount` and tags `info`
## (weak / resisted / flank / riposte / focused).
static func modify(attacker: Node, target: Node, amount: float, info: Dictionary) -> float:
	if info.get("dot", false) or info.get("true_damage", false):
		return amount
	var dmg := amount
	var type := str(info.get("type", ""))
	# Weak points (monsters only).
	if target and target.has_method("collision_size") and type != "":
		var tm := type_mult(target, type)
		if tm != 1.0:
			dmg *= tm
			info["poise"] = float(info.get("poise", amount)) * (1.6 if tm > 1.0 else 0.6)
			info["weak" if tm > 1.0 else "resisted"] = true
		if Combat.is_local_player(attacker) and learn(target, type, tm):
			Combat.events.notice.emit("%s: %s %s." % [Combat.display_name_of(target), TYPE_NAMES.get(type, type),
					"cuts deep" if tm > 1.0 else "barely bites"])
	# Shields, guards and wards on monsters (Mob.incoming_damage_mult).
	if target and target.has_method("incoming_damage_mult"):
		dmg *= float(target.call("incoming_damage_mult", attacker, info))
	# Riposte: the foe is off balance.
	if is_exposed(target) and Combat.faction_of(attacker) != &"monster":
		var heavy := bool(info.get("heavy", false))
		var ranged := bool(info.get("projectile", false))
		dmg *= RIPOSTE_MULT_RANGED if ranged else (RIPOSTE_MULT_HEAVY if heavy else RIPOSTE_MULT)
		info["riposte"] = true
		info["crit"] = true
		info["unblockable"] = true
		info["hitstop"] = 0.14
		info["kick"] = 1.4
		clear_exposed(target)
	elif is_behind(attacker, target) and not info.get("projectile", false):
		var boss: bool = (target.get("is_boss") == true)
		dmg *= FLANK_MULT_BOSS if boss else FLANK_MULT
		info["poise"] = float(info.get("poise", amount)) * 1.6
		info["flank"] = true
	# Focus from a perfect dodge.
	if has_focus(attacker) and Combat.faction_of(attacker) != &"monster":
		dmg *= FOCUS_MULT
		info["focused"] = true
		attacker.remove_meta("focus_until")
	return dmg


## Remember a monster's state before the hit, to spot a stance break after.
static func before_take(target: Node) -> int:
	var st = target.get("state") if target else null
	return int(st) if st != null else -1


## After the damage landed (or was parried): stance breaks and parries leave
## people and monsters Exposed.
static func after_hit(attacker: Node, target: Node, dealt: float, info: Dictionary, state_before: int) -> void:
	if info.get("parried", false) and attacker and is_instance_valid(attacker) and not Combat.is_dead(attacker):
		var boss: bool = (attacker.get("is_boss") == true)
		var secs := EXPOSED_PERSON_SEC if Combat.combatant_of(attacker) else (EXPOSED_BOSS_SEC if boss else EXPOSED_MOB_SEC)
		expose(attacker, secs)
		info["exposed_attacker"] = true
		bark(target, "parry")
		return
	if dealt <= 0.0 or Combat.is_dead(target) or info.get("riposte", false) or info.get("dot", false):
		return
	var c := Combat.combatant_of(target)
	if c:
		if info.get("guard_broken", false) or (c.state == Combatant.State.STAGGER and info.get("poise_broken", false)):
			expose(target, EXPOSED_PERSON_SEC)
			info["exposed"] = true
			if info.get("guard_broken", false):
				bark(attacker, "guard_break")
		return
	# Monsters: Mob.State.STAGGER is 5.
	var st = target.get("state")
	if st != null and int(st) == 5 and state_before != 5:
		var boss: bool = (target.get("is_boss") == true)
		# A boss whose poise breaks (boss_fight.gd) is open for as long as it is down.
		var down := maxf(float(target.get("_state_t")), EXPOSED_BOSS_SEC) if target.get("fight") != null else EXPOSED_BOSS_SEC
		expose(target, down if boss else EXPOSED_MOB_SEC)
		info["exposed"] = true


# --- voices ------------------------------------------------------------------

## A short shout from an adventurer (people from the outpost use their voice).
static func bark(node: Node, event: String, force := false) -> void:
	if node == null or not is_instance_valid(node) or not (node is Node3D) or Combat.is_local_player(node):
		return
	if Combat.faction_of(node) != &"player" or Combat.is_dead(node) or not (node as Node3D).is_inside_tree():
		return
	var id := node.get_instance_id()
	var now := Combat.now_msec()
	if not force and now - int(_bark_t.get(id, -100000)) < 4500:
		return
	_bark_t[id] = now
	var lines: Array = BARKS.get(event, [])
	if lines.is_empty():
		return
	var line: String = lines.pick_random()
	PeopleHud.bubble(node as Node3D, line, 2.4)
	if node.has_meta("people_key"):
		var people := node.get_tree().root.get_node_or_null("People")
		if people and people.get("voice") and DisplayServer.get_name() != "headless":
			var player := _local_player(node.get_tree())
			people.voice.say_at(PeopleRoster.display(String(node.get_meta("people_key"))), line, node as Node3D, player)


static func _local_player(tree: SceneTree) -> Node3D:
	for p in tree.get_nodes_in_group("players"):
		if Combat.is_local_player(p):
			return p
	return null


# --- the exposed mark ----------------------------------------------------------

static var _mark_tex: Texture2D

## A gold broken-crown star over the head (billboard, seen from anywhere).
static func _exposed_mark(node: Node3D, seconds: float) -> void:
	var old := node.get_node_or_null("ExposedMark")
	if old:
		old.free()
	if _mark_tex == null:
		_mark_tex = _make_mark_tex()
	var top := Combat.hit_span_of(node).y
	var s := Sprite3D.new()
	s.name = "ExposedMark"
	s.texture = _mark_tex
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.no_depth_test = true
	s.shaded = false
	s.render_priority = 3
	s.pixel_size = clampf(Combat.hit_radius_of(node) * 1.4, 0.55, 2.2) / 96.0
	s.modulate = Color(1.0, 0.74, 0.22)
	node.add_child(s)
	s.position = Vector3(0, top + 0.95, 0)
	s.scale = Vector3.ONE * 1.9
	var tw := s.create_tween()
	tw.tween_property(s, "scale", Vector3.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(s, "modulate:a", 0.55, seconds * 0.5).set_trans(Tween.TRANS_SINE)
	tw.tween_property(s, "modulate:a", 1.0, seconds * 0.35 - 0.14)
	tw.tween_property(s, "scale", Vector3.ONE * 0.01, 0.12)
	tw.tween_callback(s.queue_free)


static func _make_mark_tex() -> Texture2D:
	var n := 96
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var p := Vector2(x + 0.5, y + 0.5) / (n * 0.5) - Vector2.ONE
			var r := p.length()
			var ang := atan2(p.y, p.x)
			# Four-point star...
			var star := pow(absf(cos(ang * 2.0)), 6.0) * 0.95 + 0.12
			var a := 1.0 - smoothstep(star - 0.06, star, r)
			# ...inside a ring broken at four places.
			var ring := 1.0 - smoothstep(0.0, 0.05, absf(r - 0.78))
			ring *= smoothstep(0.1, 0.25, absf(sin(ang * 2.0 + PI * 0.25)))
			a = maxf(a, ring)
			var c := Color(1, 1, 1, a)
			# Ink outline so it reads on bright skies.
			var edge := maxf(1.0 - smoothstep(star, star + 0.08, r), 1.0 - smoothstep(0.05, 0.1, absf(r - 0.78)) * 1.0)
			if a < 0.5 and edge > 0.5:
				c = Color(0.12, 0.07, 0.1, 0.85 * edge)
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)
