class_name GameLog
extends RefCounted
## The game's few lines in the engine log: at start, when a run starts, resumes or ends, and
## when a save or load fails, falls back to its backup or meets a newer save. No line holds
## a family name, player input or a path beyond a file name. Every line starts with PREFIX.

## Start of every line the game adds to the log.
const PREFIX: String = "Commons: "
## Project setting holding the game's version.
const VERSION_SETTING: String = "application/config/version"
## Start of the start line, which marks a log as the game's and not a tool's.
const STARTED: String = PREFIX + "version "
## End of the line for a load that fell back to its backup.
const FELL_BACK: String = "fell back to its backup"


## Logs the build, system, renderer and screen size.
static func started() -> void:
	var version: String = str(ProjectSettings.get_setting(VERSION_SETTING, ""))
	var screen: Vector2i = DisplayServer.screen_get_size()
	_line(
		(
			"version %s, %s build, %s, %s renderer, screen %dx%d"
			% [
				version if not version.is_empty() else "unnumbered",
				"release" if FileMode.release_build() else "development",
				OS.get_name(),
				RenderingServer.get_current_rendering_method(),
				screen.x,
				screen.y,
			]
		)
	)


## Logs a run of `kind` ("full" or "demo") starting from `seed_value`.
static func run_started(kind: String, seed_value: int) -> void:
	_line(
		"%s run started, seed %d, save schema %d" % [kind, seed_value, SaveService.SCHEMA_VERSION]
	)


## Logs a run resumed from its save, with its seed.
static func run_resumed(seed_value: int) -> void:
	_line("run resumed, seed %d, save schema %d" % [seed_value, SaveService.SCHEMA_VERSION])


## Logs a run ending; `outcome` is "finished" or "abandoned".
static func run_ended(seed_value: int, outcome: String) -> void:
	_line("run %s, seed %d" % [outcome, seed_value])


## Logs a failed write of the file, with the engine's error.
static func save_failed(file_path: String, error: Error) -> void:
	_line("save of %s failed: %s" % [file_path.get_file(), error_string(error)])


## Logs a load that used the backup because the save was unreadable.
static func load_fell_back(file_path: String) -> void:
	_line("load of %s %s" % [file_path.get_file(), FELL_BACK])


## Logs a load where neither the file nor its backup could be read.
static func load_failed(file_path: String) -> void:
	_line("load of %s failed: neither it nor its backup reads" % file_path.get_file())


## Logs that the file is a save from a newer version, which is left untouched.
static func load_found_newer(file_path: String) -> void:
	_line("load of %s found a save from a newer version, which is kept" % file_path.get_file())


## Logs that an unreadable save file was moved aside instead of being overwritten or
## deleted.
static func save_kept_unreadable(file_path: String, aside_path: String) -> void:
	_line(
		(
			"%s could not be read and was moved aside to %s"
			% [file_path.get_file(), aside_path.get_file()]
		)
	)


## Logs that a newer version's save was moved aside before this build wrote to its path.
static func save_set_aside(file_path: String, aside_path: String) -> void:
	_line(
		(
			"%s is from a newer version and was moved aside to %s"
			% [file_path.get_file(), aside_path.get_file()]
		)
	)


## Logs that the last session did not close and its files were copied to `folder`.
static func crash_kept(folder: String) -> void:
	_line("the last session did not close; its files were copied to %s" % folder.get_file())


static func _line(text: String) -> void:
	print(PREFIX + text)
