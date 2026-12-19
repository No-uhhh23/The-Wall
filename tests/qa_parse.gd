extends SceneTree
## Headless: loads every script, scene and resource in the project and lists
## what does not load, with file and line. Shaders are not compiled headless.
##   Godot --headless --path . --script res://tests/qa_parse.gd [-- --only=scripts/bosses]
## Exit code 1 if anything is broken. Run it first: it is the cheapest check.

const SKIP := ["res://.godot", "res://addons", "res://econ_tmp"]
const EXTS := ["gd", "tscn", "tres", "gdshader"]

## Collects engine errors so each can be shown under the file that raised it.
class Catcher extends Logger:
	var lock := Mutex.new()
	var lines: Array[String] = []

	func _log_error(_function: String, file: String, line: int, code: String, rationale: String,
			_editor_notify: bool, error_type: int, _backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_WARNING:
			return
		lock.lock()
		lines.append("%s:%d %s" % [file, line, rationale if rationale != "" else code])
		lock.unlock()

	func take() -> Array[String]:
		lock.lock()
		var out := lines
		lines = []
		lock.unlock()
		return out


var only := ""


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.substr(7)
	# deferred, so the autoloads exist by the time scripts that name them compile
	_run.call_deferred()


func _run() -> void:
	var catcher := Catcher.new()
	OS.add_logger(catcher)
	var files: Array[String] = []
	_collect("res://", files)
	var bad := 0
	var seen := {}
	for path in files:
		if only != "" and not path.contains(only):
			continue
		var res: Resource = load(path)
		var errors := catcher.take()
		var broken := res == null
		if res is GDScript and not (res as GDScript).can_instantiate() and not (res as GDScript).is_abstract():
			broken = true
		if res is PackedScene and not (res as PackedScene).can_instantiate():
			broken = true
		if not broken and errors.is_empty():
			continue
		bad += 1
		print("FAIL ", path)
		for e in errors:
			if not seen.has(e):
				seen[e] = true
				print("     ", e.left(220))
	OS.remove_logger(catcher)
	print("qa_parse: %d files, %d broken" % [files.size(), bad])
	quit(1 if bad > 0 else 0)


func _collect(dir: String, out: Array[String]) -> void:
	if dir.trim_suffix("/") in SKIP:
		return
	for f in DirAccess.get_files_at(dir):
		if f.get_extension() in EXTS:
			out.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		if not d.begins_with("."):
			_collect(dir.path_join(d), out)
