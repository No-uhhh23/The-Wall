class_name PipelineStore
extends RefCounted
## Keeps the graphics card's store of drawing programs (pipelines) usable from one start to the next.
##
## Godot 4.8 keeps them in user://vulkan/pipelines.*.cache and reads it once, as the game starts. While
## programs are still being made it saves that file now and then, and such a file can come out longer than
## its header says (RenderingDeviceDriverVulkan::pipeline_cache_serialize keeps the buffer at the size it
## asked for, but the driver may hand back less). The game's last save, on a normal quit, is whole. If the
## game ends any other way (a crash, ended from outside, our own tests) the file stays broken, the next start
## throws it all away ("Invalid Vulkan pipelines cache header") and makes every program again: the long
## stops of a first start, after a start that was no first one. Seen on Noah's PC, Dec 30: 99,024,577 bytes
## after a header saying 98,844,389, from a test that ended itself.
##
## A file of that kind is whole again once cut to its header's length (its checksum only covers that much).
## So: at each start a small helper (PowerShell, no window) waits for the game to end and then cuts the file
## where needed. Windows and Vulkan only; nothing else is touched.

const HEADER := 48   # sizeof(PipelineCacheHeader) in 4.8: magic, data_size, data_hash, ids, uuid, abi (padded)


static func guard() -> void:
	if OS.get_name() != "Windows" or DisplayServer.get_name() == "headless":
		return
	if RenderingServer.get_current_rendering_driver_name() != "vulkan":
		return
	var dir := OS.get_user_data_dir().path_join("vulkan")
	if not DirAccess.dir_exists_absolute(dir):
		return
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".cache") and not f.ends_with(".editor.cache"):
			var bad := whole(dir.path_join(f))
			if bad != "":
				print("[pipeline store] %s was %s when this start read it, so its programs are made again" % [f, bad])
	var ps := ("$p=%d; try { Wait-Process -Id $p -ErrorAction SilentlyContinue } catch {}; " % OS.get_process_id()) + \
		("Get-ChildItem -LiteralPath '%s' -Filter *.cache | Where-Object { $_.Name -notlike '*.editor.cache' } | ForEach-Object { try { " % dir.replace("'", "''")) + \
		"$s=[IO.File]::Open($_.FullName,'Open','ReadWrite','None'); $b=New-Object byte[] 8; " + \
		("if ($s.Read($b,0,8) -eq 8) { $n=[int64][BitConverter]::ToUInt32($b,4)+%d; if ($s.Length -gt $n) { $s.SetLength($n) } }; $s.Close() } catch {} }" % HEADER)
	OS.create_process("powershell.exe", ["-NoProfile", "-NonInteractive", "-WindowStyle", "Hidden", "-Command", ps])


## "" when the file is whole, else what is wrong with it (for the log).
static func whole(path: String) -> String:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return ""
	var length := f.get_length()
	if length <= HEADER:
		return "empty"
	f.get_32()
	var size := f.get_32()
	if length > HEADER + size:
		return "%d bytes too long" % (length - HEADER - size)
	if length < HEADER + size:
		return "%d bytes short" % (HEADER + size - length)
	return ""
