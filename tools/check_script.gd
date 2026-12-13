extends SceneTree
## Exits 1 if the script named by --check does not compile, 2 without --check. Tests run it
## in a separate process so a broken script cannot fail the test run itself.

const USAGE: String = "check_script.gd -- --check PATH"


func _initialize() -> void:
	var options: ToolOptions = ToolOptions.new(USAGE)
	if options.text("check").is_empty():
		options.refuse("Needs --check PATH.")
	if options.failed():
		quit(2)
		return
	quit(0 if ScriptCheck.compiles(options.text("check")) else 1)
