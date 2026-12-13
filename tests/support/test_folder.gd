class_name TestFolder
extends RefCounted
## Per-suite folders for files a test writes, under a root owned by this run,
## user://tests/<process id>/. This keeps simultaneous runs from sharing files.
## TestFolderHook removes the roots.

const ROOT: String = "user://tests"


## Returns the folder for `suite`, ending in a slash, creating it if missing.
static func of(suite: String) -> String:
	var folder: String = run_root().path_join(suite) + "/"
	DirAccess.make_dir_recursive_absolute(folder)
	return folder


## Returns this run's root folder.
static func run_root() -> String:
	return ROOT.path_join(str(OS.get_process_id()))
