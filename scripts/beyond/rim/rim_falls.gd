extends Node3D
## The rivers that go over the rim of the world.

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const FALL_WIDTH := 104.0

var land: BeyondRimLand
var gen: BeyondWorldGen
var rim: BeyondRim


func setup(on: BeyondRimLand) -> void:
	land = on
	gen = on.gen
	rim = on.rim
	_make_falls()


## Every river that leaves a lake over the rim: sheets of water falling free.
func _make_falls() -> void:
	const STEPS := 26
	for f in rim.lips.size() / 4:
		var lip := Vector2(rim.lips[f * 4], rim.lips[f * 4 + 1])
		var way := Vector2(rim.lips[f * 4 + 2], rim.lips[f * 4 + 3])
		var root := Node3D.new()
		root.name = "Fall_%d" % f
		root.position = Vector3(lip.x, 0, lip.y)
		root.rotation.y = atan2(way.x, way.y)      # its +Z looks out
		add_child(root)
		for layer in 3:
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			var speed := 13.0 + layer * 2.6
			var wide := FALL_WIDTH * (1.0 - layer * 0.09)
			for k in STEPS + 1:
				var t := 8.4 * k / STEPS
				for side in 9:
					var u := side / 8.0
					var bow := sin(u * PI) * 5.0
					var z := -22.0 + t * speed + bow * minf(t, 1.0)
					var y := 0.12 + layer * 0.06 - 4.9 * pow(maxf(t - 1.3, 0.0), 2.0)
					st.set_uv(Vector2(u, float(k) / STEPS))
					st.set_normal(Vector3(0, 0.3, 1).normalized())
					st.add_vertex(Vector3((u - 0.5) * wide * (1.0 + t * 0.03), y, z))
			for k in STEPS:
				for side in 8:
					var a := k * 9 + side
					for q: int in [a, a + 1, a + 9, a + 1, a + 10, a + 9]:
						st.add_index(q)
			var mi := MeshInstance3D.new()
			mi.name = "Sheet_%d" % layer
			mi.mesh = st.commit()
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var m := ShaderMaterial.new()
			m.shader = load("res://art/shaders/rim_fall.gdshader")
			m.set_shader_parameter("noise_tex", BeyondTerrainTex.noise_texture())
			m.set_shader_parameter("shift", layer * 0.37 + f * 0.13)
			m.set_shader_parameter("body", 0.92 - layer * 0.3)
			mi.material_override = m
			root.add_child(mi)
