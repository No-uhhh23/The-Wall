extends Resource
## One finished weapon design: see WeaponBuilder and tests/weapons_bake.gd.

@export var source := ""                 # WeaponBuilder.source_stamp() when baked
@export var length := 1.0                # grip to tip, metres
@export var meshes: Dictionary = {}      # material key -> ArrayMesh
@export var marks: Dictionary = {}       # marker name -> Transform3D
@export var rune_spot: Dictionary = {}
@export var params: Dictionary = {}      # material key -> shader parameters
@export var grain := Vector3.UP
