extends GdUnitTestSuite
## Compiles every SceneTree tool in tools/ without autoloads, as `godot --script` does. A
## tool that names a class using Settings or Strings fails there, though tests (which have
## autoloads) never see it. Such a tool must reach the node as Object or Node instead.

## The first line of a script run with --script.
const SCRIPT_TOOL: String = "extends SceneTree"
## Text Godot prints for a script that does not compile, including a warning treated as an error.
const FAILURES: Array[String] = ["Compile Error", "Parse Error"]


## Returns every script under tools/ that extends SceneTree.
func _script_tools() -> PackedStringArray:
	var found: PackedStringArray = []
	for path: String in ToolFiles.under("res://tools", ["gd"]):
		if FileAccess.get_file_as_string(path).begins_with(SCRIPT_TOOL):
			found.append(path)
	return found


func test_script_tools_compile_without_autoloads() -> void:
	var project: String = ProjectSettings.globalize_path("res://")
	var tools: PackedStringArray = _script_tools()
	assert_int(tools.size()).is_greater(10)
	for tool_path: String in tools:
		var output: Array = []
		var arguments: PackedStringArray = [
			"--headless", "--path", project, "--check-only", "--script", tool_path
		]
		# OS.execute has no time limit of its own: tools/test.sh bounds the whole run.
		OS.execute(OS.get_executable_path(), arguments, output, true)
		var text: String = "\n".join(PackedStringArray(output))
		(
			assert_bool(FAILURES.any(func(failure: String) -> bool: return text.contains(failure)))
			. override_failure_message("%s does not compile on its own:\n%s" % [tool_path, text])
			. is_false()
		)
