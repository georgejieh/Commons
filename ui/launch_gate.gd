class_name LaunchGate
extends Control
## Startup check for a real launch: reads the session file to detect an unclean exit or
## another running copy. Afterwards it rewrites the file every beat and removes it on exit.
## A stale file copies the last session's saves and log to user://crashes/; a live file shows a
## notice offering Quit or Open anyway.

## Emitted when the app should open. `kept` is where the last session's files were
## copied, or empty.
signal opened(kept: String)

## Session timings: how often the file is written and when it counts as stale.
const PARAMS: SessionParams = preload("res://data/session/session_params.tres")

## Called when Quit is chosen on the notice; defaults to quitting the tree. Tests set
## another.
var leave: Callable = Callable()

var _params: SessionParams
var _file: SessionFile
var _keep: CrashKeep
var _timer: Timer = Timer.new()
var _notice: SessionNotice = null


## Tests pass their own parameters and files; the game uses the defaults.
func _init(
	params: SessionParams = PARAMS, file: SessionFile = null, keep: CrashKeep = null
) -> void:
	_params = params
	_file = file if file != null else SessionFile.new(params)
	if keep == null:
		keep = CrashKeep.new(CrashKeep.saves(Saves.run_service(), Saves.profile_service()))
	_keep = keep


## True for the app the engine launched as the main scene, with no tool script running
## the tree.
static func guards(app: Node) -> bool:
	return SavePaths.normal_launch(app.get_tree()) and app.get_tree().current_scene == app


## The most seconds the "already open" notice can stay after the other copy has stopped:
## the stale time plus one beat.
static func wait_seconds(params: SessionParams) -> int:
	return ceili(params.stale_after() + params.beat_seconds)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_timer.wait_time = _params.beat_seconds
	_timer.timeout.connect(_on_beat)
	add_child(_timer)
	GameLog.started()
	match _file.look(_now()):
		SessionFile.Found.LIVE:
			_show_notice()
		SessionFile.Found.STALE:
			_open_after_crash()
		_:
			_open("")


## Removes the session file when the game closes.
func _exit_tree() -> void:
	_file.end()


## The "already open" notice while it shows, else null.
func notice() -> SessionNotice:
	return _notice


func _show_notice() -> void:
	if not leave.is_valid():
		leave = get_tree().quit
	_notice = SessionNotice.already_open(wait_seconds(_params), leave, _open_anyway)
	add_child(_notice)
	_timer.start()


func _open_anyway() -> void:
	_close_notice()
	_open("")


func _close_notice() -> void:
	_notice.close()
	_notice = null


## While the notice shows, each beat re-reads the file; once the app is open, it writes it.
func _on_beat() -> void:
	if _notice == null:
		_file.beat(_now())
		return
	var found: SessionFile.Found = _file.look(_now())
	if found == SessionFile.Found.LIVE:
		return
	_close_notice()
	if found == SessionFile.Found.STALE:
		_open_after_crash()
	else:
		_open("")


func _open_after_crash() -> void:
	var folder: String = _keep.preserve(CrashKeep.stamp_now(), _params.crash_folders_kept)
	GameLog.crash_kept(folder)
	_open(folder)


func _open(crash_folder: String) -> void:
	_file.begin(_now())
	_timer.start()
	opened.emit(crash_folder)


func _now() -> float:
	return Time.get_unix_time_from_system()
