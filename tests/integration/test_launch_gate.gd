extends GdUnitTestSuite
## LaunchGate at startup: no session file opens the app at once; a stale file copies the last
## session's saves and log into a crash folder first; a live file shows the "already open"
## notice until the player chooses or the file goes stale. Tests never have a gate.

const APP: String = "res://ui/main.tscn"
const PARAMS: SessionParams = preload("res://data/session/session_params.tres")
const SAVE_NAMES: Array[String] = ["run.json", "run.json.bak", "profile.json", "private_ledger.txt"]
## The live log, the last session's dated copy, and a newer dated copy left by a tool run.
const LOGS: Array[String] = [
	"commons.log", "commons2026-11-01T09.00.00.log", "commons2026-11-02T09.00.00.log"
]
const ENGINE_LINE: String = "Godot Engine v4.7.2.stable.official"

static var _folder: String = TestFolder.of("test_launch_gate")

var _params: SessionParams
var _file: SessionFile
var _keep: CrashKeep
var _opened: Array[String] = []


func before_test() -> void:
	_clear(_folder)
	for folder: String in ["saves", "logs", "crashes"]:
		DirAccess.make_dir_recursive_absolute(_folder.path_join(folder))
	# A short beat lets a self-closing notice close within the test.
	_params = PARAMS.duplicate()
	_params.beat_seconds = 0.05
	_file = SessionFile.new(_params, _folder.path_join("session.json"))
	var saves: Array[String] = []
	for save_name: String in SAVE_NAMES:
		saves.append(_folder.path_join("saves").path_join(save_name))
		_write(saves.back(), "the %s as the last session left it" % save_name)
	var game_log: String = "%s\n%sunnumbered, development build\n" % [ENGINE_LINE, GameLog.STARTED]
	_write(_folder.path_join("logs").path_join(LOGS[0]), game_log)
	_write(_folder.path_join("logs").path_join(LOGS[1]), game_log)
	_write(_folder.path_join("logs").path_join(LOGS[2]), "%s\nA tool's run.\n" % ENGINE_LINE)
	var log_path: String = _folder.path_join("logs").path_join(LOGS[0])
	_keep = CrashKeep.new(saves, _folder.path_join("crashes"), log_path)
	_opened.clear()


func after_test() -> void:
	_clear(_folder)


func _clear(folder: String) -> void:
	if not DirAccess.dir_exists_absolute(folder):
		return
	for file: String in DirAccess.get_directories_at(folder):
		_clear(folder.path_join(file))
	for file: String in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file))
	DirAccess.remove_absolute(folder)


func _write(path: String, text: String) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


## Writes a session file as another running copy would, last updated at `beat`.
func _other_copy(beat: float) -> void:
	var other: SessionFile = SessionFile.new(_params, _file.path())
	other.begin(beat)


func _gate() -> LaunchGate:
	var gate: LaunchGate = LaunchGate.new(_params, _file, _keep)
	gate.opened.connect(func(kept: String) -> void: _opened.append(kept))
	add_child(gate)
	return auto_free(gate)


func test_no_file_opens_at_once_and_the_gate_keeps_the_file_until_it_goes() -> void:
	var gate: LaunchGate = _gate()
	assert_array(_opened).is_equal([""])
	assert_object(gate.notice()).is_null()
	assert_bool(_file.is_mine()).is_true()
	var current_time: float = Time.get_unix_time_from_system()
	assert_int(_file.look(current_time)).is_equal(SessionFile.Found.LIVE)
	assert_array(_keep.folders()).is_empty()
	remove_child(gate)
	assert_bool(FileAccess.file_exists(_file.path())).is_false()


## The copies exist before the app is told to open and match the originals.
func test_a_stale_file_keeps_the_saves_and_the_last_log_before_anything_opens() -> void:
	_other_copy(Time.get_unix_time_from_system() - _params.stale_after() - 1.0)
	var seen_at_open: Array[PackedStringArray] = []
	var gate: LaunchGate = LaunchGate.new(_params, _file, _keep)
	gate.opened.connect(
		func(folder: String) -> void:
			_opened.append(folder)
			seen_at_open.append(DirAccess.get_files_at(folder))
	)
	add_child(gate)
	auto_free(gate)
	assert_int(_opened.size()).is_equal(1)
	var kept: String = _opened[0]
	assert_str(kept.get_base_dir()).is_equal(_folder.path_join("crashes"))
	var expected: Array[String] = SAVE_NAMES.duplicate()
	# The game's own last log, not the newer one left by a tool run.
	expected.append(LOGS[1])
	assert_array(Array(seen_at_open[0])).contains_exactly_in_any_order(expected)
	for save_name: String in SAVE_NAMES:
		var copy: String = FileAccess.get_file_as_string(kept.path_join(save_name))
		assert_str(copy).is_equal("the %s as the last session left it" % save_name)
	# The originals are untouched and the session file now belongs to this copy.
	for save_name: String in SAVE_NAMES:
		(
			assert_bool(FileAccess.file_exists(_folder.path_join("saves").path_join(save_name)))
			. is_true()
		)
	assert_bool(_file.is_mine()).is_true()


func test_only_the_newest_crash_folders_stay() -> void:
	for day: int in range(1, 8):
		var crash_folder: String = _folder.path_join("crashes").path_join(
			"2026-10-0%dT08.00.00" % day
		)
		DirAccess.make_dir_recursive_absolute(crash_folder)
		_write(crash_folder.path_join("run.json"), "old")
	var kept: String = _keep.preserve("2026-11-24T10.00.00", _params.crash_folders_kept)
	var folders: Array[String] = _keep.folders()
	assert_int(folders.size()).is_equal(_params.crash_folders_kept)
	assert_str(folders.back()).is_equal(kept)
	assert_str(folders[0].get_file()).is_equal("2026-10-04T08.00.00")


func test_a_live_file_shows_the_notice_and_opens_nothing_until_the_player_chooses() -> void:
	# The other copy keeps beating through the test: its beat is far ahead of the clock.
	_other_copy(Time.get_unix_time_from_system() + 3600.0)
	var text_before: String = FileAccess.get_file_as_string(_file.path())
	var gate: LaunchGate = _gate()
	await await_idle_frame()
	var notice: SessionNotice = gate.notice()
	assert_object(notice).is_not_null()
	assert_array(_opened).is_empty()
	assert_bool(_file.is_mine()).is_false()
	# Timed: the launch needs real time to show that it does not proceed.
	await await_millis(200)
	assert_array(_opened).is_empty()
	assert_str(FileAccess.get_file_as_string(_file.path())).is_equal(text_before)
	var buttons: Array[Button] = notice.buttons()
	assert_str(buttons[0].text).is_equal(tr("session.open.quit"))
	assert_str(buttons[1].text).is_equal(tr("session.open.anyway"))
	assert_object(get_viewport().gui_get_focus_owner()).is_same(buttons[0])
	await TestInput.tap_key(self, KEY_RIGHT)
	assert_object(get_viewport().gui_get_focus_owner()).is_same(buttons[1])
	await TestInput.tap_pad(self, JOY_BUTTON_A)
	assert_array(_opened).is_equal([""])
	assert_object(gate.notice()).is_null()
	assert_bool(_file.is_mine()).is_true()
	assert_array(_keep.folders()).is_empty()


## When the other copy stops beating, the notice closes within a few beats and the launch
## proceeds as after an unclean exit.
func test_the_notice_closes_itself_when_the_file_goes_stale() -> void:
	_other_copy(Time.get_unix_time_from_system())
	var gate: LaunchGate = _gate()
	await await_idle_frame()
	assert_object(gate.notice()).is_not_null()
	var within: float = _params.stale_after() + 3.0 * _params.beat_seconds
	var gone: Callable = func() -> bool: return gate.notice() == null
	await TestWait.until(self, gone, "the notice to close itself", within)
	assert_int(_opened.size()).is_equal(1)
	assert_array(Array(DirAccess.get_files_at(_opened[0]))).contains(["run.json"])
	assert_bool(_file.is_mine()).is_true()


## An app built by a test has no gate and leaves the game's session file as it was.
func test_a_test_never_has_a_gate_or_touches_the_session_file() -> void:
	var session_path: String = SessionFile.PATH
	var text_before: String = (
		FileAccess.get_file_as_string(session_path) if FileAccess.file_exists(session_path) else ""
	)
	var existed: bool = FileAccess.file_exists(session_path)
	var app: App = auto_free((load(APP) as PackedScene).instantiate())
	Saves.use_run_path(_folder.path_join("app/run.json"))
	add_child(app)
	await await_idle_frame()
	assert_bool(LaunchGate.guards(app)).is_false()
	for child: Node in app.get_children():
		assert_bool(child is LaunchGate).is_false()
	assert_bool(FileAccess.file_exists(session_path)).is_equal(existed)
	if existed:
		assert_str(FileAccess.get_file_as_string(session_path)).is_equal(text_before)
	Saves.run_service().delete()
	Saves.profile_service().delete()


## Quitting from the notice frees the app and its gate without opening the app, leaving no
## orphan nodes.
func test_quit_from_the_notice_leaves_nothing_of_the_app() -> void:
	_other_copy(Time.get_unix_time_from_system() + 3600.0)
	var text_before: String = FileAccess.get_file_as_string(_file.path())
	var orphans_before: float = Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	# The app as it stands behind its gate: built but not opened.
	var app: App = (load(APP) as PackedScene).instantiate()
	var gate: LaunchGate = LaunchGate.new(_params, _file, _keep)
	var quit: Array[bool] = []
	gate.leave = func() -> void: quit.append(true)
	gate.opened.connect(func(kept: String) -> void: _opened.append(kept))
	add_child(gate)
	await await_idle_frame()
	await TestInput.tap_key(self, KEY_ENTER)
	assert_array(quit).is_equal([true])
	assert_array(_opened).is_empty()
	# Quitting the tree frees both.
	gate.free()
	app.free()
	await await_idle_frame()
	var orphans_after: float = Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	assert_float(orphans_after).is_equal(orphans_before)
	assert_str(FileAccess.get_file_as_string(_file.path())).is_equal(text_before)


## With only tool logs beside the live one, no log is kept, but the saves still are.
func test_a_tools_log_is_never_kept_as_the_games() -> void:
	DirAccess.remove_absolute(_folder.path_join("logs").path_join(LOGS[1]))
	var kept: String = _keep.preserve("2026-11-24T10.00.00", _params.crash_folders_kept)
	var expected: Array[String] = SAVE_NAMES.duplicate()
	assert_array(Array(DirAccess.get_files_at(kept))).contains_exactly_in_any_order(expected)
