class_name Reads
extends RefCounted
## Files read on the engine's own threads. Ask here instead of ResourceLoader.load_threaded_request():
## closing the game while such a read is on its way never ends (on Vulkan, for good), so
## LoadingScreen.quit_safely() waits until under_way() is false. So does a Thread that some
## _exit_tree() waits for: name it to watch().

static var _asked := {}
static var _threads: Array[WeakRef] = []
static var _lock := Mutex.new()


static func ask(path: String, type_hint := "", use_sub_threads := false) -> Error:
	_lock.lock()
	_asked[path] = true
	_lock.unlock()
	return ResourceLoader.load_threaded_request(path, type_hint, use_sub_threads)


static func watch(thread: Thread) -> void:
	_threads = _threads.filter(func(w: WeakRef) -> bool: return w.get_ref() != null)
	_threads.append(weakref(thread))


static func under_way() -> bool:
	if _threads.any(func(w: WeakRef) -> bool: return w.get_ref() != null and w.get_ref().is_alive()):
		return true
	_lock.lock()
	var on := _asked.keys().any(func(p: String) -> bool:
		return ResourceLoader.load_threaded_get_status(p) == ResourceLoader.THREAD_LOAD_IN_PROGRESS)
	_lock.unlock()
	return on
