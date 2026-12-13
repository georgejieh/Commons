class_name ToolFiles
extends RefCounted
## File helpers shared by the tools: write a report, save a PNG, list files under a folder.
## Writes return an Error so a tool that could not write its report can exit 1.


## Writes `text` to `path`, creating its folder first. Returns OK, or the error, which is
## also printed to stderr.
static func write(path: String, text: String) -> Error:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	var error: Error = FileAccess.get_open_error() if file == null else OK
	if file != null and not file.store_string(text):
		error = ERR_FILE_CANT_WRITE
	if error != OK:
		printerr("Can't write %s: %s" % [path, error_string(error)])
	return error


## Saves `image` as a PNG at `path` (res://, user:// or absolute), creating its folder first.
## Returns OK, or the error, which is also printed to stderr.
static func save_png(image: Image, path: String) -> Error:
	var target: String = ProjectSettings.globalize_path(path)
	DirAccess.make_dir_recursive_absolute(target.get_base_dir())
	var error: Error = image.save_png(target)
	if error != OK:
		printerr("Can't save %s: %s" % [path, error_string(error)])
	return error


## Returns every file under `root`, recursively, each folder's files before its subfolders'.
## `extensions` filters by extension (empty means all); folders in `skipped` are not entered.
static func under(
	root: String, extensions: PackedStringArray = [], skipped: PackedStringArray = []
) -> PackedStringArray:
	var files: PackedStringArray = []
	if skipped.has(root):
		return files
	for file: String in DirAccess.get_files_at(root):
		if extensions.is_empty() or extensions.has(file.get_extension()):
			files.append(root.path_join(file))
	for directory: String in DirAccess.get_directories_at(root):
		files.append_array(under(root.path_join(directory), extensions, skipped))
	return files
