class_name BeyondHouse
extends TownBuilding
## A TownBuilding that goes up while somebody plays: its walls, its furniture and
## its doors are drawn on a worker, not in the frame. The town's own houses are
## built behind the loading screen, in pieces of up to 110 ms; the seven of the
## Unfallen held the game up that long whenever it was first neared (Jan 1).
## The house that comes out is the same.
##
##     var made := await BeyondHouse.put_up(parent, spec)     # as TownBuilding.build(); empty if the player has left

var _solids: Array = []


static func put_up(parent: Node3D, s: Dictionary) -> Dictionary:
	var h := BeyondHouse.new()
	var stood := parent.is_inside_tree()
	var made: Dictionary = await h._build(parent, s)
	if not is_instance_valid(h.node) or stood and not h.node.is_inside_tree():
		return {}      # the player left the land meanwhile
	await h._doors()
	return made


# On a worker Pace.rest() gives no frames away, so all of each runs in one go there.

func _shell() -> void:
	await Pace.on_worker(_draw_shell, "house: drawn")


func _draw_shell() -> void:
	await super._shell()


func _interior() -> void:
	await Pace.on_worker(_draw_interior, "house: furnished")


func _draw_interior() -> void:
	await super._interior()


## They are hung last, by what stood in the rooms now (the mesh forgets it).
func _hang_doors() -> void:
	for s: Array in tm._shapes:
		s[0] = TownMesh.real_shape(s[0])      # a worker only notes them down; a door looks for solid boxes
	_solids = tm._shapes.duplicate()


func _doors() -> void:
	var house := node
	var shelf := Node3D.new()
	shelf.name = house.name      # a door's wear is rolled from it
	node = shelf
	tm._shapes = _solids
	TownMats.get_mat("door")      # no material is made on a worker
	await Pace.on_worker(_draw_doors, "house: doors")
	node = house
	_solids = []
	for d in shelf.get_children():
		shelf.remove_child(d)
		if is_instance_valid(house):
			house.add_child(d)
		else:
			d.queue_free()
	shelf.free()
	await Pace.rest("house: doors hung")


func _draw_doors() -> void:
	super._hang_doors()
