class_name CrashKeep
extends RefCounted
## After an unclean exit, copies the run save, its backup, the profile, the private ledger
## and the previous session's log into a new folder under user://crashes/, before anything
## is loaded or written. Only the newest folders are kept.

## Folder in which the crash folders are made.
const ROOT: String = "user://crashes"
## Project setting holding the engine's live log path.
const LOG_PATH_SETTING: String = "debug/file_logging/log_path"
## Number of lines of a log searched for the start line, which is past the engine's own
## first lines.
const START_LINES: int = 40

var _files: Array[String]
var _root: String
var _log_path: String


## `files` are the paths to copy; `log_path` is the engine's live log, beside which its
## dated copies are found.
func _init(
	files: Array[String],
	root: String = ROOT,
	log_path: String = str(ProjectSettings.get_setting(LOG_PATH_SETTING))
) -> void:
	_files = files
	_root = root
	_log_path = log_path


## Paths of the game's save files: run save, backup, profile and the run's companions.
static func saves(run: SaveService, profile: SaveService) -> Array[String]:
	var found: Array[String] = [run.path(), run.backup_path(), profile.path()]
	found.append_array(run.companions)
	return found


## Copies the existing files into a new folder named `stamp`, deletes the oldest folders
## beyond `kept`, and returns the new folder's path.
func preserve(stamp: String, kept: int) -> String:
	var folder: String = _root.path_join(stamp)
	DirAccess.make_dir_recursive_absolute(folder)
	var copied: Array[String] = _files.duplicate()
	var last_log: String = _last_log()
	if not last_log.is_empty():
		copied.append(last_log)
	for source: String in copied:
		if FileAccess.file_exists(source):
			DirAccess.copy_absolute(source, folder.path_join(source.get_file()))
	_prune(kept)
	return folder


## Paths of the crash folders, oldest first.
func folders() -> Array[String]:
	var found: Array[String] = []
	for folder_name: String in DirAccess.get_directories_at(_root):
		found.append(_root.path_join(folder_name))
	found.sort()
	return found


## A folder name for the current time, which sorts chronologically.
static func stamp_now() -> String:
	return Time.get_datetime_string_from_system().replace(":", ".")


## Path of the newest dated copy of the engine's log that the game itself wrote, or "".
## Dated copies are named after the live log plus a time and share its extension. Copies
## written by tools or tests share the same log file, so those without the game's start line
## are skipped. Times sort as text.
func _last_log() -> String:
	var folder: String = _log_path.get_base_dir()
	var base: String = _log_path.get_file().get_basename()
	var extension: String = _log_path.get_extension()
	var dated: Array[String] = []
	for file_name: String in DirAccess.get_files_at(folder):
		if file_name == _log_path.get_file() or not file_name.begins_with(base):
			continue
		if file_name.get_extension() == extension:
			dated.append(file_name)
	dated.sort()
	dated.reverse()
	for file_name: String in dated:
		if _is_the_games(folder.path_join(file_name)):
			return folder.path_join(file_name)
	return ""


## True when the log's first lines contain the game's start line.
static func _is_the_games(log_path: String) -> bool:
	var file: FileAccess = FileAccess.open(log_path, FileAccess.READ)
	if file == null:
		return false
	for _line: int in START_LINES:
		if file.eof_reached():
			break
		if file.get_line().begins_with(GameLog.STARTED):
			return true
	return false


func _prune(kept: int) -> void:
	var found: Array[String] = folders()
	for index: int in maxi(found.size() - kept, 0):
		for file_name: String in DirAccess.get_files_at(found[index]):
			DirAccess.remove_absolute(found[index].path_join(file_name))
		DirAccess.remove_absolute(found[index])
