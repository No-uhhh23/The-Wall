extends Resource
## The bodies of one kind of flower in Lily's garden (tools/garden/flora.py), as
## saved by tools/garden/bake_flora.gd: VARIANTS plants in three grades of detail.

const VARIANTS := 3
const GRADES := 3

@export var meshes: Array[ArrayMesh] = []       # variant * GRADES + grade


func body(variant: int, grade: int) -> ArrayMesh:
	return meshes[(variant % VARIANTS) * GRADES + grade]
