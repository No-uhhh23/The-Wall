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
## So: while the game is played (never behind a loading screen), the main thread looks every 2 s (trim()), and a file that is too long and
## has kept its length since the last look is cut to size there. Only a kill within those seconds slips
## through. (Until Jan 2 a hidden PowerShell did it after the game ended; on the PC it often could not be
## started at all, and virus scanners dislike games that start PowerShell.) Windows and Vulkan only.

const MAGIC := 869   # 868 + VK_PIPELINE_CACHE_HEADER_VERSION_ONE: anything else is not Godot's store, never cut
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
				print("[pipeline store] %s is %s; it is cut to size while the game runs" % [f, bad])
	_dir = dir


static var _dir := ""          # set by guard(): trim() does nothing elsewhere
static var _seen := {}          # file -> its length at the last look


## On MainWatch's thread every 2 s, and once more at closing after that thread has stopped. Cuts a store that is too long once it has kept the same
## length for a whole look (the engine is not writing it); a save that begins meanwhile first
## empties the file, which the next look sees as short and leaves alone.
static func trim() -> void:
	if _dir == "":
		return
	for name in DirAccess.get_files_at(_dir):
		if not name.ends_with(".cache") or name.ends_with(".editor.cache"):
			continue
		var p := _dir.path_join(name)
		var f := FileAccess.open(p, FileAccess.READ_WRITE)
		if f == null:
			continue
		var length := f.get_length()
		if length > HEADER and f.get_32() == MAGIC:
			var want := HEADER + f.get_32()
			if length > want and _seen.get(p, -1) == length and f.get_length() == length and f.resize(want) == OK:
				print("[pipeline store] %s cut from %d to %d bytes" % [name, length, want])
				length = want
		f.close()
		_seen[p] = length


## "" when the file is whole, else what is wrong with it (for the log).
static func whole(path: String) -> String:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return ""
	var length := f.get_length()
	if length <= HEADER:
		return "empty"
	if f.get_32() != MAGIC:
		return "not a Godot 4.8 store"
	var size := f.get_32()
	if length > HEADER + size:
		return "%d bytes too long" % (length - HEADER - size)
	if length < HEADER + size:
		return "%d bytes short" % (HEADER + size - length)
	return ""


## True while the game is writing the store: the file is still shorter than its header says.
static func being_written() -> bool:
	var dir := OS.get_user_data_dir().path_join("vulkan")
	if not DirAccess.dir_exists_absolute(dir):
		return false
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".cache") and not f.ends_with(".editor.cache") and whole(dir.path_join(f)).ends_with("short"):
			return true
	return false
