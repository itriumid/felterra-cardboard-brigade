class_name ErrorCounter
extends Logger
## Counts what the engine complains about, so a check that ran into a script error can't pass.
## Errors can come from any thread, hence the lock.

var _lock := Mutex.new()
var _count := 0


func _log_error(_function: String, _file: String, _line: int, _code: String, _rationale: String,
		_editor_notify: bool, error_type: int, _backtraces: Array[ScriptBacktrace]) -> void:
	if error_type == ERROR_TYPE_WARNING:
		return
	_lock.lock()
	_count += 1
	_lock.unlock()


func count() -> int:
	_lock.lock()
	var found := _count
	_lock.unlock()
	return found
