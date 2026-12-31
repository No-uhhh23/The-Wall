extends RefCounted
## The motions cloth is checked in: shared by cloth_test.gd and cloth_shots.gd.

const ADV := "res://scenes/characters/adventurer.tscn"
## motion: [frames before the first look, frames between looks, weapon]
const MOTIONS := {
	"idle": [60, 12, ""], "walk": [50, 4, ""], "run": [60, 3, ""], "stop": [60, 5, ""], "strafe": [45, 4, "arming_sword"],
	"back": [45, 4, "arming_sword"], "turn": [40, 5, ""], "jump": [40, 6, ""], "roll": [8, 5, "arming_sword"],
	"combo": [30, 5, "arming_sword"], "heavy": [26, 5, "highland_claymore"], "spear": [30, 5, "boar_spear"],
	"ride": [40, 6, ""], "crouch": [40, 6, ""], "carry": [60, 3, "highland_claymore"], "carry_bow": [60, 3, "yew_longbow"],
}


static func world(root: Node) -> Node3D:
	var w := Node3D.new()
	root.add_child(w)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	body.add_child(shape)
	w.add_child(body)
	return w


## who: "set:class:sex"; "garb" is the class's own clothes, "folk_gown" and the like work clothes.
static func person(w: Node3D, who: String, motion: String) -> Adventurer:
	var p := who.split(":")
	var a: Adventurer = load(ADV).instantiate()
	a.display_name = "Lily" if p[0] == "lily" else ""
	a.class_id = p[1] if p.size() > 1 else "metal"
	a.sex = p[2] if p.size() > 2 else "male"
	w.add_child(a)
	a.get_node("NameLabel").visible = false
	var brain := a.get_node_or_null("NpcCombatBrain")
	if brain:
		brain.set_physics_process(false)
		brain.set_process(false)
	var eq := Equipment.of(a)
	if p[0].begins_with("folk_"):
		a.look.set_cloak_visible(false)
		a.look.set_garb(p[0], Color(0.25, 0.36, 0.56))
	elif not p[0] in ["garb", "lily", "bare"]:
		for s in CharacterLook.GARB_SLOTS:
			eq.equip("%s_%s" % [p[0], s])
	if MOTIONS[motion][2] != "":
		eq.equip(MOTIONS[motion][2])
	eq.set_drawn(not motion.begins_with("carry"))
	return a


## Before frame f (0 = the first, MOTIONS[m][0] = the first look).
static func drive(a: Adventurer, motion: String, f: int) -> void:
	var c := Combat.combatant_of(a)
	var start: int = MOTIONS[motion][0]
	if f == 0:
		match motion:
			"walk", "jump":
				a.move_intent = Vector3(0, 0, -0.5 if motion == "walk" else -1.0)
			"run", "stop", "turn", "carry", "carry_bow":
				a.move_intent = Vector3(0, 0, -1)
				a.wants_sprint = true
			"strafe", "back":
				c.lock_target = _mark(a, Vector3(0, 0, -60))
				a.move_intent = Vector3(1, 0, 0) if motion == "strafe" else Vector3(0, 0, 1)
			"roll":
				a.move_intent = Vector3(0, 0, -1)
			"combo", "heavy", "spear":
				c.lock_target = _mark(a, Vector3(0, 0, -9))
			"ride":
				a.move_intent = Vector3(0, 0, -1)
				a.wants_sprint = true
	if motion == "ride" and a.look:
		a.look.seated = true
		a.look.seat_height = 0.55
	if motion == "crouch" and a.look:
		a.look._land = 0.8      # a deep landing, held
	if f == start:
		match motion:
			"stop":
				a.move_intent = Vector3.ZERO
			"turn":
				a.move_intent = Vector3(1, 0, 0.8).normalized()
			"jump":
				a.wants_jump = true
			"roll":
				c.want_dodge = true
			"heavy":
				c.want_heavy = true
	if motion in ["combo", "spear"] and f >= start and (f - start) % 18 == 0:
		c.want_light = true


static func _mark(a: Node3D, off: Vector3) -> Node3D:
	var d := Node3D.new()
	a.get_parent().add_child(d)
	d.global_position = a.global_position + off
	return d
