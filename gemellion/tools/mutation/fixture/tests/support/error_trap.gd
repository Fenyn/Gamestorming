extends Logger

var _mutex: Mutex = Mutex.new()
var _errors: Array[String] = []


func _log_error(function: String, file: String, line: int, code: String, rationale: String, editor_notify: bool, error_type: int, script_backtraces: Array[ScriptBacktrace]) -> void:
	if error_type == ERROR_TYPE_WARNING:
		return
	var text: String = rationale if rationale != "" else code
	if text == "":
		text = "%s (%s:%d)" % [function, file, line]
	_mutex.lock()
	_errors.append(text)
	_mutex.unlock()


func take() -> Array[String]:
	_mutex.lock()
	var out: Array[String] = _errors.duplicate()
	_errors.clear()
	_mutex.unlock()
	return out
