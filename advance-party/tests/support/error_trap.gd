extends Logger
## Collects every error and script error the engine logs while tests run. Warnings are ignored.

var _lock: Mutex = Mutex.new()
var _seen: Array[String] = []


func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
	if error_type == ERROR_TYPE_WARNING:
		return
	var text: String = rationale if rationale != "" else code
	if text == "":
		text = "%s (%s:%d)" % [function, file, line]
	_lock.lock()
	_seen.append(text)
	_lock.unlock()


## The errors logged since the last call, oldest first.
func take() -> Array[String]:
	_lock.lock()
	var out: Array[String] = _seen.duplicate()
	_seen.clear()
	_lock.unlock()
	return out
