class_name MobTelegraphs
extends Node
## Paints where a monster's attack will land while it winds up, so every big
## blow can be read and answered: a shape on the ground (Decal, follows the
## terrain) that fills as the windup runs out, then flashes as it strikes.
##
##   ivory, plain line     ordinary blow: block it, parry it on the flash, or step out
##   gold, double line     heavy blow (staggers or knocks you flying): parry or roll
##   crimson, barbed line  perilous, can't be blocked or parried: roll out. A crimson "!"
##                         stands over the monster's head until it strikes.
## The line alone says which it is, so nobody has to tell the colours apart.
##
## Shapes: melee = a wedge of the attack's reach and arc, slam = a disc,
## breath = a long cone, projectiles = a lane toward their target.
## PlayerCombatInput adds one of these to the local player; it watches the
## mobs within RANGE. Reads Mob's public attack state (state, _attack,
## _attack_t, _attack_struck), so the monsters themselves are untouched.

const RANGE := 48.0
const ATTACK_STATE := 4   # Mob.State.ATTACK

const COL_NORMAL := Color(1.0, 0.94, 0.82)
const COL_HEAVY := Color(1.0, 0.72, 0.25)
const COL_PERIL := Color(0.95, 0.12, 0.16)
enum Line { PLAIN, DOUBLE, BARBED }

## Off in the Settings later if anyone wants a purist mode.
static var enabled := true

var player: Node3D
var _live := {}            # mob instance id -> {mob, fill: Decal, rim: Decal, attack: Dictionary}
static var _tex_cache := {}          # key -> ImageTexture; its picture is in the texture's "img" meta
static var _lock := Mutex.new()      # a worker paints most of them ahead (_paint_ahead)
static var _painting := false


func _ready() -> void:
	if player == null:
		var p := get_parent()
		while p and not (p is Node3D):
			p = p.get_parent()
		player = p as Node3D
	process_priority = 60
	if not _painting:
		_painting = true             # once a game; nobody waits for it, a missing one is painted on the spot
		WorkerThreadPool.add_task(_paint_ahead, false, "telegraphs: paint")


## Every shape and colour a monster in the catalogue can ask for, but those cut to the size of
## one boss's blow. Painted on the spot each cost 8 to 10 ms in the middle of a fight.
static func _paint_ahead() -> void:
	for line: int in Line.values():
		_disc_tex(line)
		_lane_tex(line)
	for id: StringName in MobCatalog.ids():
		var def := MobCatalog.get_def(id)
		for a: Dictionary in def.attacks:
			var tex: Texture2D
			var line := _line_of(a)
			match String(a.get("kind", "melee")):
				"slam", "leap", "ring":
					tex = _disc_tex(line)
				"line", "projectile", "volley":
					tex = _lane_tex(line)
				"summon", "blink", "burrow", "rain", "halo", "spokes", "gust":
					continue
				"beam", "breath", _:
					tex = _wedge_tex(float(a.get("arc", 90.0)), line)
			_glow_tex(tex, _kind_color(a))


static func _have(key: String) -> Texture2D:
	_lock.lock()
	var tex: Texture2D = _tex_cache.get(key)
	_lock.unlock()
	return tex


## Two may have painted the same at once: the first one counts.
static func _keep(key: String, img: Image) -> Texture2D:
	var tex := ImageTexture.create_from_image(img)
	tex.set_meta("img", img)
	_lock.lock()
	tex = _tex_cache.get_or_add(key, tex)
	_lock.unlock()
	return tex


func _physics_process(_delta: float) -> void:
	if player == null or not player.is_inside_tree():
		return
	var seen := {}
	if enabled:
		for m in get_tree().get_nodes_in_group("mobs"):
			if not (m is Node3D) or not is_instance_valid(m):
				continue
			var mob := m as Node3D
			if mob.global_position.distance_to(player.global_position) > RANGE:
				continue
			var a = mob.get("_attack")
			var st = mob.get("state")
			if st == null or int(st) != ATTACK_STATE or not (a is Dictionary) or (a as Dictionary).is_empty():
				continue
			var id := mob.get_instance_id()
			if (mob.get("_attack_struck") == true):
				# Struck: flash once and let go.
				if _live.has(id) and not _live[id].get("flashed", false):
					_flash(_live[id])
				if _live.has(id):
					seen[id] = true
				continue
			seen[id] = true
			if not _live.has(id) or _live[id].attack != a:
				if _live.has(id):
					_drop(_live[id])
				_live[id] = _make(mob, a)
			_update(_live[id])
	for id in _live.keys():
		if not seen.has(id):
			var e: Dictionary = _live[id]
			if not e.get("flashed", false):
				_drop(e)
			_live.erase(id)


## How many telegraphs are showing (tests).
func live_count() -> int:
	return _live.size()


static func _kind_color(a: Dictionary) -> Color:
	if a.get("unblockable", false):
		return COL_PERIL
	if a.get("stagger", false) or float(a.get("knockback", 3.0)) >= 7.0 or String(a.get("kind", "melee")) in ["slam", "breath", "leap", "line", "spokes", "halo", "beam"]:
		return COL_HEAVY
	return COL_NORMAL


static func _line_of(a: Dictionary) -> Line:
	var col := _kind_color(a)
	return Line.BARBED if col == COL_PERIL else (Line.DOUBLE if col == COL_HEAVY else Line.PLAIN)


func _make(mob: Node3D, a: Dictionary) -> Dictionary:
	var kind := "line" if a.has("rush") else String(a.get("kind", "melee"))     # a charge runs down a lane
	var cs: Vector2 = mob.call("collision_size") if mob.has_method("collision_size") else Vector2(0.5, 1.8)
	var size := float(mob.get("def").get("size", 1.0)) if mob.get("def") is Dictionary else 1.0
	var e := {"mob": mob, "attack": a, "kind": kind, "flashed": false}
	if kind in ["summon", "blink", "burrow", "rain", "gust"]:   # rain and wind mark their own ground (boss_fight_hazards.gd)
		if a.get("unblockable", false):
			e.mark = _peril_mark(mob, cs)
		return e   # nothing lands where it stands: the follow-up is telegraphed
	if kind in ["palm", "fists", "sweep", "cry"]:               # a giant's hands bring their own mark (scripts/bosses/colossus/)
		if a.get("unblockable", false):
			CombatSounds.play("perilous", mob.global_position + Vector3(0, 6.0, 0))
		return e
	var col := _kind_color(a)
	var line := _line_of(a)
	var parent := mob.get_parent() as Node3D
	if parent == null:
		return e
	var radius := 2.0
	var tex: Texture2D
	var center_off := 0.0     # metres in front of the mob
	var lane_len := 0.0
	match kind:
		"slam", "leap":
			radius = float(a.get("radius", 3.0))
			center_off = float(a.get("offset", 1.5))
			tex = _disc_tex(line)
		"line":
			lane_len = float(a.runs) if a.has("rush") else float(a.get("range", 10.0)) + cs.x
			radius = lane_len * 0.5
			center_off = lane_len * 0.5
			tex = _lane_tex(line)
		"breath":
			radius = float(a.get("range", 6.0)) * size / 3.0 + float(a.get("range", 6.0)) * 0.7
			tex = _wedge_tex(float(a.get("arc", 40.0)), line)
		"halo":
			radius = float(a.radius)
			tex = _halo_tex(float(a.inner) / radius, line)
		"spokes":
			radius = float(a.range) + cs.x
			tex = _spokes_tex(int(a.spokes), float(a.radius) / radius, line)
		"ring":
			radius = cs.x + 2.5
			tex = _disc_tex(line)
		"beam":
			radius = float(a.range) + cs.x * 0.6
			tex = _wedge_tex(float(a.arc), line)
		"projectile", "volley":
			var t = mob.get("target")
			var d := 18.0
			if t is Node3D and is_instance_valid(t):
				d = (t as Node3D).global_position.distance_to(mob.global_position)
			lane_len = clampf(d + 2.0, 4.0, 36.0)
			radius = lane_len * 0.5
			center_off = lane_len * 0.5
			tex = _lane_tex(line)
		_:
			radius = float(a.get("range", 2.2)) + cs.x * 0.6 + float(a.get("lunge", 0.0)) * 0.6
			tex = _wedge_tex(float(a.get("arc", 90.0)), line)
	# Shallow box: paints the ground (slopes within ~1 m), not the bodies on it.
	var depth := 1.8
	var rim := Decal.new()
	rim.name = "TelegraphRim"
	rim.texture_albedo = tex
	rim.modulate = Color(col, 0.54 if col == COL_NORMAL else 0.55)
	light_up(rim)
	var fill := rim.duplicate() as Decal
	fill.name = "TelegraphFill"
	fill.modulate = Color(col, 0.5 if col == COL_NORMAL else 0.75)
	light_up(fill)
	parent.add_child(rim)
	parent.add_child(fill)
	if kind in ["projectile", "volley"]:
		rim.size = Vector3(1.4, depth, lane_len)
	elif kind == "line":
		rim.size = Vector3(float(a.get("beside", a.get("radius", 1.3))) * 2.0, depth, lane_len)
	else:
		rim.size = Vector3(radius * 2.0, depth, radius * 2.0)
	fill.size = rim.size * Vector3(0.02, 1, 0.02) if not kind in ["projectile", "volley", "line"] else rim.size * Vector3(1, 1, 0.02)
	e.rim = rim
	e.fill = fill
	e.radius = radius
	e.center_off = center_off
	e.lane = lane_len
	_place(e)
	if a.get("unblockable", false):
		e.mark = _peril_mark(mob, cs)
		CombatSounds.play("perilous", mob.global_position + Vector3(0, cs.y, 0))
	return e


func _place(e: Dictionary) -> void:
	var mob: Node3D = e.mob
	if not is_instance_valid(mob) or not e.has("rim"):
		return
	var fwd := -mob.global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length_squared() > 0.0001 else Vector3.FORWARD
	if e.kind in ["projectile", "volley"]:
		var t = mob.get("target")
		if t is Node3D and is_instance_valid(t):
			var to: Vector3 = (t as Node3D).global_position - mob.global_position
			to.y = 0.0
			if to.length() > 0.3:
				fwd = to.normalized()
	var ground := mob.global_position
	if (mob.get("flying") == true):
		ground = Combat._ground_below(mob)
	var center: Vector3 = ground + fwd * float(e.center_off)
	var yaw := atan2(-fwd.x, -fwd.z)
	for d: Decal in [e.rim, e.fill]:
		if is_instance_valid(d):
			d.global_position = center
			d.global_rotation = Vector3(0, yaw, 0)


func _update(e: Dictionary) -> void:
	if not e.has("rim") or not is_instance_valid(e.mob) or not is_instance_valid(e.rim) or not is_instance_valid(e.fill):
		return      # the mob or the land it stood on has just been freed
	var mob: Node3D = e.mob
	var a: Dictionary = e.attack
	var w := maxf(float(a.get("windup", 0.4)), 0.05)
	var k := clampf(float(mob.get("_attack_t")) / w, 0.0, 1.0)
	_place(e)
	var rim: Decal = e.rim
	var fill: Decal = e.fill
	if e.kind in ["projectile", "volley", "line"]:
		fill.size = Vector3(rim.size.x, rim.size.y, maxf(rim.size.z * k, 0.05))
		# Grow from the mob outward: shift the fill's centre back toward it.
		var back := fill.global_basis.z
		fill.global_position = rim.global_position + back * (rim.size.z - fill.size.z) * 0.5
	else:
		var s := maxf(k, 0.02)
		fill.size = Vector3(rim.size.x * s, rim.size.y, rim.size.z * s)
	# The last fifth of the windup pulses: that's the moment to parry or roll.
	if k > 0.8:
		var pulse := 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.04)
		fill.modulate.a = lerpf(e.get("base_a", fill.modulate.a), 1.0, pulse)
		glow(fill)
	else:
		e["base_a"] = fill.modulate.a


func _flash(e: Dictionary) -> void:
	e["flashed"] = true
	_unmark(e)
	if not e.has("rim"):
		return
	var rim: Decal = e.rim
	var fill: Decal = e.fill
	if not is_instance_valid(fill):
		return
	fill.size = rim.size
	fill.modulate = Color(fill.modulate.lightened(0.4), 1.0)
	var tw := fill.create_tween()
	tw.tween_property(fill, "modulate:a", 0.0, 0.22)
	tw.parallel().tween_property(rim, "modulate:a", 0.0, 0.22)
	tw.parallel().tween_property(fill, "emission_energy", 0.0, 0.22).from(1.4)
	tw.parallel().tween_property(rim, "emission_energy", 0.0, 0.22)
	tw.tween_callback(func() -> void:
		if is_instance_valid(rim):
			rim.queue_free()
		if is_instance_valid(fill):
			fill.queue_free())


## It has struck, or never will: the "!" goes.
func _unmark(e: Dictionary) -> void:
	var l: Variant = e.get("mark")
	if is_instance_valid(l):
		var tw := (l as Label3D).create_tween()
		tw.tween_property(l, "modulate:a", 0.0, 0.18)
		tw.parallel().tween_property(l, "outline_modulate:a", 0.0, 0.18)
		for rim: Node in (l as Node).get_children():
			tw.parallel().tween_property(rim, "modulate:a", 0.0, 0.18)
			tw.parallel().tween_property(rim, "outline_modulate:a", 0.0, 0.18)
		tw.tween_callback((l as Label3D).queue_free)
	e.erase("mark")


func _drop(e: Dictionary) -> void:
	_unmark(e)
	for key in ["rim", "fill"]:
		if e.has(key) and is_instance_valid(e[key]):
			(e[key] as Node).queue_free()


func _exit_tree() -> void:
	for id in _live:
		_drop(_live[id])
	_live.clear()


static var _bold: FontVariation


static func _stroke(l: Label3D, big: float, outline: int, col: Color, edge: Color, order: int) -> void:
	if _bold == null:
		_bold = FontVariation.new()
		_bold.base_font = ThemeDB.fallback_font
		_bold.variation_embolden = 1.1
	l.text = "!"
	l.font = _bold
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.font_size = 120
	l.pixel_size = 0.006 * big
	l.modulate = col
	l.outline_size = outline
	l.outline_modulate = edge
	l.render_priority = order
	l.outline_render_priority = order - 1


## A crimson "!" over the monster's head: this one can't be blocked.
func _peril_mark(mob: Node3D, cs: Vector2) -> Label3D:
	var l := Label3D.new()
	var big := clampf(cs.y / 1.9, 1.0, 2.4)      # a tall one's is as easy to see against it as a wolf's
	_stroke(l, big, 22, COL_PERIL.lightened(0.15), Color(0.08, 0.02, 0.04), 0)
	var rim := Label3D.new()      # pale outside the dark: it stands out before a dark monster and a bright sky
	_stroke(rim, big, 44, Color(1.0, 0.95, 0.86), Color(1.0, 0.95, 0.86), -2)
	l.add_child(rim)
	mob.add_child(l)
	l.position = Vector3(0, (cs.y * 0.5 if (mob.get("flying") == true) else cs.y) + 0.45 + 0.45 * big, 0)
	l.scale = Vector3.ONE * 2.2
	var tw := l.create_tween()
	tw.tween_property(l, "scale", Vector3.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return l


## Makes a warning read on any ground, at any hour: its line glows by itself
## (red sand, night), its rim is edged in black (snow), and it stays off the
## bodies that stand in it.
static func light_up(d: Decal) -> void:
	d.albedo_mix = 1.0
	d.upper_fade = 0.4
	d.lower_fade = 0.4
	d.normal_fade = 0.45
	d.texture_emission = _glow_tex(d.texture_albedo, d.modulate)
	glow(d)


## The glow follows the decal's alpha.
static func glow(d: Decal) -> void:
	d.emission_energy = d.modulate.a * (0.55 + 0.35 * WorldTime.night_amount())


static func _glow_tex(shape: Texture2D, col: Color) -> Texture2D:
	var key := "%d %s" % [shape.get_instance_id(), col.to_html(false)]
	var tex := _have(key)
	if tex == null:
		# not shape.get_image(): that asks the graphics card for it, and waits
		var img := (shape.get_meta("img") as Image).duplicate() as Image
		for y in img.get_height():
			for x in img.get_width():
				var p := img.get_pixel(x, y)
				var hot := smoothstep(0.8, 1.0, p.a) * p.r
				var c := col.lerp(Color.WHITE, 0.45 * hot) * (p.a * p.a * p.r)
				# a thin pale thread just inside the line: red ground hides red
				var thread := smoothstep(0.42, 0.62, p.a) * (1.0 - smoothstep(0.72, 0.95, p.a)) * p.r
				c = c.lerp(Color(1.0, 0.9, 0.78), 0.85 * thread)
				img.set_pixel(x, y, Color(c.r, c.g, c.b, 1.0))
		tex = _keep(key, img)
	return tex


# --- textures (made once, white; the decal's modulate colours them) ----------
# Every shape is told as distances: how far inside its line a point lies, and how far along it.

## The line at `inside` (0 on the edge, in halves of the picture) and `along` it: x how strong, y 1 bright to 0 black.
## DOUBLE: a second line within the first. BARBED: teeth that point into the ground it takes. The gap between the
## two lines and the teeth's flanks are black: red on grass is no lighter than the grass.
static func _edge(line: int, inside: float, along: float) -> Vector2:
	if line == Line.DOUBLE:
		var a := maxf(1.0 - smoothstep(0.055, 0.08, inside), smoothstep(0.12, 0.14, inside) * (1.0 - smoothstep(0.18, 0.20, inside)))
		var gap := smoothstep(0.055, 0.08, inside) * (1.0 - smoothstep(0.12, 0.14, inside))
		return Vector2(maxf(a, 0.75 * gap), 1.0 - gap)
	if line == Line.BARBED:
		var tooth := 1.0 - absf(fposmod(along, 1.0) * 2.0 - 1.0)      # 1 at its point
		var past := inside - (0.05 + 0.20 * tooth)
		var flank := smoothstep(-0.03, 0.0, past) * (1.0 - smoothstep(0.035, 0.06, past))
		return Vector2(maxf(1.0 - smoothstep(-0.025, 0.015, past), 0.85 * flank), 1.0 - flank)
	# PLAIN: dark outside its one line, so that ivory shows on snow
	return Vector2(1.0 - smoothstep(0.10, 0.15, inside), smoothstep(0.045, 0.06, inside))


## The line over the ground it takes. A plain mark is laid on stronger for its line's sake, so its ground is fainter.
static func _over(ground: float, line: int, strong: float) -> float:
	return lerpf(ground * (0.7 if line == Line.PLAIN else 1.0), 1.0, strong)


const TOOTH := 0.21            # along the line, in halves of the picture


static func _wedge_tex(arc_deg: float, line := Line.PLAIN) -> Texture2D:
	var arc := clampf(roundf(arc_deg / 10.0) * 10.0, 10.0, 360.0)
	var key := "wedge_%d_%d" % [int(arc), line]
	var tex := _have(key)
	if tex:
		return tex
	var n := 128
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var half := deg_to_rad(arc) * 0.5
	var teeth := maxf(roundf(half * 2.0 / TOOTH), 2.0) / (half * 2.0)
	for y in n:
		for x in n:
			# Centre of the image = the monster; up in the image (-Z) = forward.
			var p := Vector2(x + 0.5 - n * 0.5, y + 0.5 - n * 0.5) / (n * 0.5)
			var r := p.length()
			var turn := atan2(p.x, -p.y)
			var ang := absf(turn)
			var a := 0.0
			var ink := 1.0 - smoothstep(0.955, 0.965, r)      # a black edge outside the bright line
			if r <= 1.0 and ang <= half:
				var edge := _edge(line, 1.0 - r, (turn + half) * teeth)            # bright outer rim
				var edge_r := edge.x
				ink *= edge.y
				var edge_a := smoothstep(half - 0.12, half, ang) if arc < 359.0 else 0.0
				a = _over(0.32, line, maxf(edge_r, edge_a))
				a *= 1.0 - smoothstep(0.985, 1.0, r)
				a *= smoothstep(0.0, 0.12, r)                     # clear under the monster's feet
			img.set_pixel(x, y, Color(ink, ink, ink, a))
	return _keep(key, img)


static func _disc_tex(line := Line.PLAIN) -> Texture2D:
	var key := "disc_%d" % line
	var tex := _have(key)
	if tex:
		return tex
	var n := 256      # the widest marks there are, seen from close by
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var p := Vector2(x + 0.5, y + 0.5) / (n * 0.5) - Vector2.ONE
			var r := p.length()
			var a := 0.0
			var ink := 1.0 - smoothstep(0.955, 0.965, r)
			if r <= 1.0:
				var edge := _edge(line, 1.0 - r, atan2(p.x, -p.y) * 24.0 / TAU)
				a = _over(0.3, line, edge.x)
				ink *= edge.y
				a *= 1.0 - smoothstep(0.985, 1.0, r)
				# Faint inner ring at half radius: reads as a target.
				a = maxf(a, 0.55 * (1.0 - smoothstep(0.0, 0.03, absf(r - 0.5))))
			img.set_pixel(x, y, Color(ink, ink, ink, a))
	return _keep(key, img)


## A ring with a clear middle: the safe spot is inside it.
static func _halo_tex(inner: float, line := Line.PLAIN) -> Texture2D:
	return _plot("halo_%d_%d" % [int(inner * 20.0), line], func(p: Vector2) -> Vector2:
		var r := p.length()
		if r > 1.0 or r < inner:
			return Vector2.ZERO
		var edge := _edge(line, 1.0 - r, atan2(p.x, -p.y) * 24.0 / TAU)
		return Vector2(_over(0.32, line, maxf(edge.x, 1.0 - smoothstep(inner + 0.02, inner + 0.08, r))), edge.y))


## Lanes running out from the middle, the first one straight ahead.
static func _spokes_tex(n: int, half: float, line := Line.PLAIN) -> Texture2D:
	return _plot("spokes_%d_%d_%d" % [n, int(half * 50.0), line], func(p: Vector2) -> Vector2:
		var r := p.length()
		if r > 1.0 or r < 0.08:
			return Vector2.ZERO
		var step := TAU / n
		var off := absf(wrapf(atan2(p.x, -p.y), -PI, PI))
		off = absf(fposmod(off + step * 0.5, step) - step * 0.5)
		var d := r * sin(minf(off, PI * 0.5))
		if d > half:
			return Vector2.ZERO
		# as wide as a lane is, its line keeps the same share of it
		var edge := _edge(line, (half - d) / half * 0.45, r / (half * 1.6))
		return Vector2(_over(0.35, line, edge.x), edge.y))


## 128 px texture from a function of the point (-1..1, up = forward) -> alpha, brightness.
static func _plot(key: String, f: Callable) -> Texture2D:
	var tex := _have(key)
	if tex == null:
		var n := 128
		var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
		for y in n:
			for x in n:
				var c: Vector2 = f.call(Vector2(x + 0.5, y + 0.5) / (n * 0.5) - Vector2.ONE)
				img.set_pixel(x, y, Color(c.y, c.y, c.y, c.x))
		tex = _keep(key, img)
	return tex


static func _lane_tex(line := Line.PLAIN) -> Texture2D:
	var key := "lane_%d" % line
	var tex := _have(key)
	if tex:
		return tex
	var w := 32 if line == Line.PLAIN else 64
	var h := 128
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			var u := absf((x + 0.5) / w * 2.0 - 1.0)
			var v := (y + 0.5) / h
			var edge := _edge(line, maxf(0.95 - u, 0.0) * 0.45, v * 14.0)
			var a := 0.25 + 0.75 * edge.x
			a *= 1.0 - smoothstep(0.95, 1.0, u)
			# Chevrons pointing along the lane.
			var chev := fposmod(v * 8.0 + u * 0.6, 1.0)
			a = maxf(a, 0.5 * (1.0 - smoothstep(0.0, 0.12, absf(chev - 0.5))) * (1.0 - u))
			a *= smoothstep(0.0, 0.04, v) * (1.0 - smoothstep(0.96, 1.0, v))
			img.set_pixel(x, y, Color(edge.y, edge.y, edge.y, a))
	return _keep(key, img)
