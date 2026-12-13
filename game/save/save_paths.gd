class_name SavePaths
extends RefCounted
## Locates the player's files. Only the game itself uses the real paths; a tree run by a
## script (tools, playtests, tests) keeps its default files under SANDBOX, so the player's
## saves and settings are never touched. A path a tool or test names itself is used as is.

## Folder where a script-run tree keeps its default files.
const SANDBOX: String = "user://tools"


## True when the game itself runs: the scene tree has no tool script attached.
static func normal_launch(tree: SceneTree) -> bool:
	return tree != null and tree.get_script() == null


## The path to use for the default `path`: unchanged when `normal`, else under SANDBOX.
static func of(path: String, normal: bool) -> String:
	return path if normal else SANDBOX.path_join(path.trim_prefix("user://"))
