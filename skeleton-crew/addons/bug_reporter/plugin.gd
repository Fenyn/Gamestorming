@tool
extends EditorPlugin

const AUTOLOAD_NAME: String = "BugReporter"
const AUTOLOAD_PATH: String = "res://addons/bug_reporter/bug_reporter.tscn"


func _get_plugin_name() -> String:
	return "Bug Reporter"


func _enable_plugin() -> void:
	add_autoload_singleton(AUTOLOAD_NAME, AUTOLOAD_PATH)


func _disable_plugin() -> void:
	remove_autoload_singleton(AUTOLOAD_NAME)
