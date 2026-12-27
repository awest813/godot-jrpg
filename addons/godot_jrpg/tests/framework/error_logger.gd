## Collects engine and script errors, so a test fails when the code it runs raises one.
class_name TestErrorLogger extends Logger

var mutex := Mutex.new()
var errors: PackedStringArray = []

func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
	if error_type == Logger.ERROR_TYPE_WARNING:
		return
	mutex.lock()
	errors.append("%s (%s:%d in %s)" % [rationale if rationale else code, file, line, function])
	mutex.unlock()

## Returns the errors collected so far and clears them.
func take_errors() -> PackedStringArray:
	mutex.lock()
	var result := errors.duplicate()
	errors.clear()
	mutex.unlock()
	return result
