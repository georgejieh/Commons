class_name ScriptCheck
extends RefCounted
## Finds project scripts that do not compile. Tests load only the scripts they use and
## exports do not type-check, so nothing else catches these.

const SKIPPED_FOLDERS: PackedStringArray = [
	"res://.godot",
	"res://.claude",
	"res://.git",
	"res://addons",
	"res://build",
	"res://reports",
	"res://tests/fixtures",
]


## Returns every script under `root`, skipping add-ons and deliberately broken fixtures.
static func scripts_under(root: String) -> PackedStringArray:
	return ToolFiles.under(root, ["gd"], SKIPPED_FOLDERS)


## Returns true when the script at `path` loads and compiles.
static func compiles(path: String) -> bool:
	var resource: Resource = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_REUSE)
	var script: GDScript = resource as GDScript
	return script != null and script.can_instantiate()
