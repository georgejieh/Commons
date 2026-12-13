class_name FileWatchKit
extends RefCounted
## Shared setup for the file-detector suites: a run save and profile in the suite's folder,
## controllers whose detector reports are collected in `lines`, and one valid command per
## step of a run.

const SEED: int = 7207
const START_TIME: int = 1_763_300_000
## A walk stops after this many commands, so a failing test ends.
const MAX_COMMANDS: int = 600
## A walk also resumes from the save every this many commands, besides at each new
## stopping point.
const CONTINUE_EVERY: int = 17
## Result code for a refused or impossible command.
const REFUSED: int = -1

var saves: SaveService
var profile: SaveService
## Every line the detectors logged.
var lines: PackedStringArray = []
var driver: ControllerScript = ControllerScript.new()


func _init(dir: String) -> void:
	saves = SaveService.for_run(dir + "run.json")
	profile = Profile.service(dir + "profile.json")


func reset() -> void:
	saves.delete()
	profile.delete()
	lines.clear()


## Returns a controller with unlimited search, so a seed plays the same each time. Its
## detectors act when `acting` is true. The caller frees it.
func controller(acting: bool) -> RunController:
	var run: RunController = RunController.new()
	run.live_search = false
	run.file_watch.release = acting
	run.file_watch.report = func(line: String) -> void: lines.append(line)
	return run


static func full(seed_value: int = SEED) -> RunRequest:
	return RunRequest.new(RunRequest.FULL, seed_value, START_TIME)


static func loop_of(run: RunController) -> RunLoop:
	return run.run_loop()


## Gives one valid command for whatever the run awaits. Returns false at the run's end or
## when the command is refused.
func one_command(run: RunController) -> bool:
	var awaiting: int = run.awaiting()
	if awaiting == RunController.AWAIT_RUN_OVER:
		return false
	if awaiting == RunController.AWAIT_STORE:
		return _shop(run) == RunController.OK
	return _answer(run, awaiting) == RunController.OK


func _answer(run: RunController, awaiting: int) -> int:
	match awaiting:
		RunController.AWAIT_NEED:
			return run.declare_need(run.figures.base_need())
		RunController.AWAIT_SWAP:
			var none: Array[int] = []
			return run.swap(none, none)
		RunController.AWAIT_SET_OVER:
			return run.finish_set()
		RunController.AWAIT_REEDUCATION:
			return run.leave_reeducation()
	return RunController.OK if driver.act(run) else REFUSED


## Buys the first affordable Cadre, or leaves the store.
func _shop(run: RunController) -> int:
	for slot: int in run.store.store_stock().size():
		if run.store.can_buy(slot):
			return run.buy(slot)
	return run.leave_store()


func entries() -> Array[FileEntry]:
	return Profile.read(profile).file


## Returns the number of BOOKS_CORRECTED events in the Quota's log.
static func corrections(run: RunController) -> int:
	var count: int = 0
	for event: RunEvent in run.set_events():
		if event.type == RunEvent.Type.BOOKS_CORRECTED:
			count += 1
	return count


static func has_books_command(run: RunController) -> bool:
	for command: Dictionary in loop_of(run).record.commands:
		if command["type"] == "books":
			return true
	return false


func ledger_path() -> String:
	return BaitLedger.path_for(saves.path())


static func write_text(path: String, text: String) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


## Rewrites a save file after `change` edits its parsed JSON, seal included.
static func edit(path: String, change: Callable) -> void:
	var save: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	change.call(save)
	write_text(path, JSON.stringify(save, "", true, true))


static func state_text(run: RunController) -> String:
	return JSON.stringify(run.state_copy().to_dict(), "", true, true)


static func entry(key: String) -> FileEntry:
	var file_entry: FileEntry = FileEntry.new()
	file_entry.detector = FileEntry.BOOK
	file_entry.run_id = "1-2"
	file_entry.figures["coupons"] = 50.0
	file_entry.key = key
	return file_entry
