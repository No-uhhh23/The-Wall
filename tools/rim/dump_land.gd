extends SceneTree
## Hands tools/rim/bake_rim.py what it needs of the two squares:
##   godot --headless --path . --script res://tools/rim/dump_land.gd -- <folder>
## biome.bin    their regions
## relief.bin   the hills every region would have at every spot of the rim's window, one layer a
##              region, so that the new land rolls and breaks like the old
## About 45 s.

const X0 := -5632
const Z0 := -7680
const W := 704
const H := 640
const STEP := 16.0

var gen := BeyondWorldGen.new()
var rows: Array = []
var lock := Mutex.new()


func _init() -> void:
	var dir := OS.get_cmdline_user_args()[0]
	rows.resize(H)
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(_row, H, -1, true, "relief"))
	var f := FileAccess.open(dir.path_join("relief.bin"), FileAccess.WRITE)
	for r: PackedFloat32Array in rows:      # row by row, twelve regions to a spot
		f.store_buffer(r.to_byte_array())
	f.close()
	gen.generate()
	f = FileAccess.open(dir.path_join("biome.bin"), FileAccess.WRITE)
	f.store_buffer(gen.biome)
	f.close()
	OS.kill(OS.get_process_id())


func _row(zi: int) -> void:
	var out := PackedFloat32Array()
	out.resize(W * BeyondWorldGen.BIOMES)
	var z := Z0 + zi * STEP + 6.0
	for xi in W:
		var x := X0 + xi * STEP + 6.0
		if gen.rim.inside_by(x, z) < -60.0:
			continue
		var wx := x + gen._n_warp.get_noise_2d(x, z) * 160.0
		var wz := z + gen._n_warp.get_noise_2d(x + 5200.0, z - 3100.0) * 160.0
		var base := gen._n_base.get_noise_2d(wx, wz) * 1.4
		var ridge := clampf((gen._n_ridge.get_noise_2d(wx, wz) + 1.0) * 0.5, 0.0, 1.0)
		var mask := clampf(gen._n_mask.get_noise_2d(wx, wz) * 1.6 + 0.5, 0.0, 1.0)
		var hills := gen._n_hills.get_noise_2d(wx, wz)
		var ease_out := smoothstep(-0.05, 0.25, gen._n_gentle.get_noise_2d(x, z))
		var scarp := smoothstep(0.17 - 0.05 * ease_out, 0.215 + 0.11 * ease_out, gen._n_cliff.get_noise_2d(x, z))
		for b in BeyondWorldGen.BIOMES:
			var h := gen._biome_height(b, x, z, base, ridge, mask, 0.0, hills)
			if b != BeyondWorldGen.Biome.MIREFEN and b != BeyondWorldGen.Biome.SALTMIRROR:
				h += scarp * 30.0
			out[xi * BeyondWorldGen.BIOMES + b] = h
	lock.lock()
	rows[zi] = out
	lock.unlock()
