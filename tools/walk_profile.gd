class_name WalkProfile
extends RefCounted
## Chooses the folder where a tool that plays a run keeps its saves and settings, under
## SavePaths.SANDBOX (user://tools/BASE/), so no tool touches the player's files. Tools run
## at the same time need separate folders: --profile NAME selects user://tools/BASE_NAME/.

const FLAG: String = "profile"
const RUN_FILE: String = "run.json"


## Returns the folder for a tool whose default folder is user://tools/`base`/, with a
## trailing slash. The `--profile` option adds a suffix.
static func folder(base: String, options: ToolOptions) -> String:
	var name: String = options.text(FLAG)
	var leaf: String = base if name.is_empty() else "%s_%s" % [base, name.validate_filename()]
	return SavePaths.SANDBOX.path_join(leaf) + "/"


## Points the Saves autoload at a run save and profile in the tool's folder and returns the
## folder. For a tool that plays a run in the app.
static func keep_run(root: Node, base: String, options: ToolOptions) -> String:
	var kept: String = folder(base, options)
	root.get_node("Saves").call("use_run_path", kept + RUN_FILE)
	return kept
