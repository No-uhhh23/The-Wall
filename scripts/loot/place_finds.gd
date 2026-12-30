class_name PlaceFinds
extends RefCounted
## Every place someone may explore beyond the Wall holds something (Noah,
## Dec 22), and never quite the same: one chest, satchel or strongbox worth the
## walk, a few small things lying about, at least one of them tucked away.
##
##   await PlaceFinds.fill(place)                    # finds its own nooks
##   await PlaceFinds.fill(place, [[Vector3(2, 0, 1), 90.0, "main"], ...])
##   await PlaceFinds.fill(place, [], {"tier": 4, "small": 3, "radius": 20.0})
##
## Works on any Node3D in the scene, at any time (places built only when the
## player comes near call it then). Spots are [position in the place's own
## space, yaw in degrees, "main" / "small" / "hidden"]; a place may carry them
## in its "finds" meta instead. A fourth entry names the kinds that suit that
## very spot. What there is changes from day to day, and what
## was taken comes back the next game day (LootCache's rules).
##
## tests/place_finds_test.gd walks every place and fails if one is empty.

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
## Groups whose members must never be empty.
const GROUPS := ["beyond_pois", "beyond_landmarks", "beyond_wonders"]

## Chance of each chest tier for the main find. (LootTables.CACHE has what is in them.)
const TIERS := [[0.50, 1], [0.92, 2], [0.99, 3], [1.0, 4]]
## What suits a kind of place, small finds first in plain sight, then hidden.
const SUITS := {
	"watchtower": [["bedroll", "quiver", "jar", "pack"], ["stone", "purse", "strongbox"]],
	"fort_ruin": [["pack", "quiver", "skull", "purse"], ["strongbox", "stone", "boots"]],
	"shrine": [["bowl", "scrolls", "skull"], ["stone", "bowl", "purse"]],
	"camp": [["sack", "bottles", "quiver", "boots", "pack"], ["purse", "strongbox", "bedroll"]],
	"farmstead": [["sack", "jar", "bottles", "boots"], ["jar", "stone", "strongbox"]],
	"lumber_camp": [["pack", "boots", "sack", "bottles"], ["jar", "purse", "bedroll"]],
	"cairns": [["bowl", "scrolls", "pack"], ["stone", "stone", "purse"]],
	"dig_site": [["ore", "ore", "sack", "bottles"], ["ore", "strongbox", "stone"]],
	"stilt_hut": [["bottles", "jar", "sack", "scrolls"], ["purse", "jar", "strongbox"]],
}
const ANY := [["purse", "pack", "book", "bowl", "skull", "scrolls", "jar", "bedroll", "sack", "bottles"], ["stone", "strongbox", "purse", "book", "skull", "boots"]]


## Fills every place the land has when it is loaded.
static func attach(beyond: Node) -> void:
	if beyond == null or "--no-loot" in OS.get_cmdline_user_args():
		return
	await beyond.get_tree().physics_frame      # so rays meet what was just built
	for group: String in GROUPS.slice(0, 2):   # a wonder fills itself once it stands (Wonders._make)
		for place in beyond.get_tree().get_nodes_in_group(group):
			if is_instance_valid(place) and place is Node3D and place.is_inside_tree():
				await fill(place)


static func fill(place: Node3D, spots: Array = [], opts := {}) -> void:
	if place.has_meta("finds_made") or place.has_meta("nothing_to_find") or "--no-loot" in OS.get_cmdline_user_args():
		return
	if not place.is_inside_tree():             # left while it was still being built
		return
	place.set_meta("finds_made", true)
	var kind := String(opts.get("kind", place.get_meta("poi_kind", "")))
	var here := place.global_position
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([int(here.x), int(here.z), LootCache._today()])
	var theme := String(opts.get("theme", ""))
	if theme == "":
		theme = LootTables.theme_of_region(LootTables.region_at(place))
	if spots.is_empty():
		spots = place.get_meta("finds", [])
	if spots.is_empty():
		# castles and sites have their own chest already
		var chest := bool(opts.get("main", not has_chest(place)))
		await Pace.rest("finds: looked for a chest")
		if not is_instance_valid(place) or not place.is_inside_tree():
			return
		spots = await nooks(place, float(opts.get("radius", place.get_meta("poi_radius", 24.0))), int(opts.get("small", 3)) + int(chest), chest)
		await Pace.rest("finds: nooks")
		if not is_instance_valid(place) or not place.is_inside_tree():
			return
	var suits: Array = SUITS.get(kind, ANY)
	var used := []
	for s: Array in spots:
		var role := String(s[2])
		var at := place.global_transform * (s[0] as Vector3)
		var yaw := place.global_rotation.y + deg_to_rad(float(s[1]))
		if role == "main":
			var r := rng.randf()
			var tier := int(opts.get("tier", 0))
			for t: Array in TIERS:
				if tier == 0 and r <= float(t[0]):
					tier = t[1]
			var c := LootCache.spawn(place, at, theme, tier)
			c.may_bite = true
			c.settle_from = 1.0
			c.global_rotation.y = yaw
		else:
			var pool: Array = (s[3] if s.size() > 3 and s[3] is Array else suits[1] if role == "hidden" else suits[0]).filter(func(k: String) -> bool: return not k in used)
			var f := PlaceFind.new()
			var any: Array = s[3] if s.size() > 3 and s[3] is Array else ANY[0]
			f.kind = pool[rng.randi() % pool.size()] if not pool.is_empty() else any[rng.randi() % any.size()]
			used.append(f.kind)
			f.theme = theme
			f.hidden = role == "hidden"
			f.name = "Find_" + f.kind
			f.position = s[0]
			f.rotation.y = deg_to_rad(float(s[1]))
			_settle(place, f)
			place.add_child(f)
		if opts.get("gently", false):          # while somebody plays: one a frame
			await place.get_tree().process_frame
			if not is_instance_valid(place) or not place.is_inside_tree():
				return
		else:
			await Pace.rest("finds: one find")   # a chest or a find makes its model as it arrives (LootCache.spawn does it at once behind a screen)
			if not is_instance_valid(place) or not place.is_inside_tree():
				return
	await Pace.next("finds: %s" % place.name)


static func has_chest(place: Node3D) -> bool:
	for c in place.get_tree().get_nodes_in_group("loot_caches"):
		if (c as Node3D).global_position.distance_to(place.global_position) < 60.0:
			return true
	return false


static func _settle(place: Node3D, f: Node3D) -> void:
	var p := place.global_transform * f.position
	var hit := _ray(place, p + Vector3.UP * 0.9, p + Vector3.DOWN * 5.0)
	if not hit.is_empty() and (hit.normal as Vector3).y > 0.5:
		f.position = place.global_transform.affine_inverse() * (hit.position as Vector3)


static func _inside(place: Node3D, at: Vector3) -> bool:
	var q := PhysicsPointQueryParameters3D.new()
	q.position = at + Vector3.UP * 0.5
	q.collision_mask = 1
	return not place.get_world_3d().direct_space_state.intersect_point(q, 1).is_empty()


static func _ray(place: Node3D, from: Vector3, to: Vector3) -> Dictionary:
	return place.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to))


## Good places to leave things in a place nobody marked up: level ground a
## person can reach, best with something at its back. The first is for the chest.
static func nooks(place: Node3D, radius: float, count: int, chest := true) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([int(place.global_position.x), int(place.global_position.z), 77])
	var gen = place.get_tree().current_scene.get("gen") if place.get_tree().current_scene else null
	var found := []
	var inv := place.global_transform.affine_inverse()
	for k in 70:
		if k % 5 == 4:              # up to nine rays a spot
			await Pace.rest("finds: nooks")
			if not is_instance_valid(place) or not place.is_inside_tree():
				return []
		var a := k * 2.39996 + rng.randf() * 0.4
		var r := radius * sqrt((k + 1.0) / 70.0)
		var p := place.global_position + Vector3(cos(a) * r, 0, sin(a) * r)
		var ground := float(gen.height_at(p.x, p.z)) if gen else p.y
		var base := maxf(place.global_position.y, ground)
		var hit := _ray(place, Vector3(p.x, base + 2.2, p.z), Vector3(p.x, minf(place.global_position.y, ground) - 4.0, p.z))
		var y := ground
		if not hit.is_empty() and float(hit.position.y) > ground - 0.3:
			if (hit.normal as Vector3).y < 0.86:
				continue
			y = hit.position.y
		if gen and y < 0.4:
			continue        # under water
		var at := Vector3(p.x, y, p.z)
		if _inside(place, at):      # a ray that starts within a column does not see it
			continue
		var score := rng.randf() * 0.5
		var back := 0.0
		var blocked := 0
		for d in 8:
			var way := Vector3.FORWARD.rotated(Vector3.UP, d * TAU / 8.0)
			var side := _ray(place, at + Vector3.UP * 0.5, at + Vector3.UP * 0.5 + way * 1.5)
			if side.is_empty():
				continue
			blocked += 1
			var gap := at.distance_to(side.position) if (side.position as Vector3).distance_to(at) > 0.0 else 0.0
			if gap < 0.55:
				blocked += 5       # half inside something
			back = atan2(-way.x, -way.z)
		if blocked > 5:
			continue
		score += 1.0 if blocked > 0 else 0.0
		found.append([score, at, back if blocked > 0 else rng.randf() * TAU])
	found.sort_custom(func(p: Array, q: Array) -> bool: return p[0] > q[0])
	var out := []
	var apart := maxf(radius * 0.35, 3.0)
	while out.size() < count and apart > 0.8:
		for f: Array in found:
			if out.size() >= count:
				break
			if out.all(func(o: Array) -> bool: return (o[3] as Vector3).distance_to(f[1]) > apart):
				var role := "main" if chest and out.is_empty() else ("hidden" if out.size() == count - 1 else "small")
				out.append([inv * (f[1] as Vector3), rad_to_deg(float(f[2]) - place.global_rotation.y), role, f[1]])
		apart *= 0.6
	if out.is_empty():      # built up all over (the Giant's Stair): on top of it, not inside
		var o := place.global_position
		var top := _ray(place, o + Vector3.UP * 60.0, o + Vector3.DOWN * 4.0)
		var p: Vector3 = top.position if not top.is_empty() else o
		out.append([inv * p, 0.0, "main" if chest else "small", p])
	return out


## What there is to find at a place, for the test and for maps: every chest and
## find within `radius` of it that still lies there or was taken today.
static func at_place(place: Node3D, radius := 60.0) -> Array:
	var out := []
	for g: String in ["loot_caches", "place_finds"]:
		for n: Node3D in place.get_tree().get_nodes_in_group(g):
			if place.is_ancestor_of(n) or n.global_position.distance_to(place.global_position) < radius:
				out.append(n)
	return out
