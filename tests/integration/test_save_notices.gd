extends GdUnitTestSuite
## What the first read of the run save and the profile found reaches the player once, on
## the title, before anything is opened (ADR 0037). A run restored from its backup is said
## and continues; a run neither save of which can be read, or one a newer version wrote,
## is said, offers no Continue and stays on disk as it was. A Continue that finds the save
## gone bad since the title offered it says so in the same way. A family's history
## restored from its backup, or not loaded, damaged or from a newer version, is said in
## its own words, the title goes on with what loaded, and a damaged one is kept. Two
## notices are said one after the other.

const SEED: int = 7713

var _was_seen: bool
var _app: App = null


func before_test() -> void:
	_was_seen = bool(Settings.value(App.CONTENT_NOTE_SEEN))
	Settings.set_value(App.CONTENT_NOTE_SEEN, true)
	AppKit.fresh_saves(self)


func after_test() -> void:
	Settings.set_value(App.CONTENT_NOTE_SEEN, _was_seen)
	for path: String in _files():
		DirAccess.remove_absolute(path)
		DirAccess.remove_absolute(path + SaveService.NEWER_SUFFIX)
		DirAccess.remove_absolute(path + SaveService.UNREADABLE_SUFFIX)
	Saves.run_service().delete()
	Saves.profile_service().delete()


func _files() -> Array[String]:
	var runs: SaveService = Saves.run_service()
	var profile: SaveService = Saves.profile_service()
	return [runs.path(), runs.backup_path(), profile.path(), profile.backup_path()]


## A finished full run saved twice, so a backup stands behind the save.
func _save_run() -> void:
	var state: RunState = RunState.new(SEED)
	state.identity.id = RunIdentity.make_id(SEED, 5)
	state.identity.kind = RunIdentity.Kind.FULL
	state.identity.generation = 1
	state.phase = RunFlow.State.RUN_END
	state.year = 8
	Roster.start(state, RunDefaults.VILLAGE, [])
	var record: RunRecord = RunRecord.new()
	record.mark(state)
	assert_int(Saves.run_service().save(record.to_dict())).is_equal(OK)
	assert_int(Saves.run_service().save(record.to_dict())).is_equal(OK)


## A profile that has seen the arrival, written twice, so the app opens on the title as
## on any later launch and a backup stands behind it.
func _save_profile() -> void:
	assert_int(ProfileSeen.mark(Saves.profile_service(), ProfileSeen.TUTORIAL)).is_equal(OK)
	var data: ProfileData = Profile.read(Saves.profile_service())
	assert_int(Profile.write(Saves.profile_service(), data)).is_equal(OK)


func _open() -> TitleScreen:
	_app = AppKit.make(self)
	await await_idle_frame()
	await await_idle_frame()
	assert_str(_app.switcher.current_id()).is_equal(ScreenId.TITLE)
	return _app.switcher.current()


## Waits for the title pressed on to be left down its road (ADR 0045) and another screen,
## or the title built again, to be served.
func _left(title: TitleScreen) -> void:
	var gone: Callable = func() -> bool: return _app.switcher.current() != title
	await TestWait.until(self, gone, "the title to be left")


## The notice the title shows over its page, or null.
func _notice() -> SessionNotice:
	for child: Node in _app.switcher.current().get_children():
		if child is SessionNotice and not child.is_queued_for_deletion():
			return child
	return null


func _texts(notice: SessionNotice) -> Array[String]:
	var texts: Array[String] = []
	for label: Node in notice.find_children("*", "Label", true, false):
		texts.append((label as Label).text)
	return texts


## Asserts the notice on the title reads title_key over body_key, with OK focused, and
## takes it away with Enter.
func _assert_said(title_key: String, body_key: String) -> void:
	var notice: SessionNotice = _notice()
	assert_object(notice).override_failure_message("the title said nothing").is_not_null()
	if notice == null:
		return
	assert_array(_texts(notice)).contains([tr(title_key), tr(body_key)])
	assert_object(get_viewport().gui_get_focus_owner()).is_same(notice.buttons()[0])
	await TestInput.tap_key(self, KEY_ENTER)
	assert_bool(is_instance_valid(notice)).is_false()


func _has_button(title: TitleScreen, key: String) -> bool:
	for node: Node in title.find_children("*", "Button", true, false):
		if (node as Button).text == tr(key):
			return true
	return false


## Shows the title again: what was said once is not said again.
func _assert_said_once() -> TitleScreen:
	var title: TitleScreen = _app.show_screen(ScreenId.TITLE, true)
	await await_idle_frame()
	assert_object(_notice()).override_failure_message("said twice").is_null()
	return title


func test_a_run_restored_from_its_backup_is_said_once_and_continues() -> void:
	_save_profile()
	_save_run()
	SaveDamage.cut(Saves.run_service().path())
	var title: TitleScreen = await _open()
	await _assert_said("session.run_read.restored", SaveService.RESTORED_KEY)
	assert_bool(_has_button(title, "title.continue")).is_true()
	title = await _assert_said_once()
	TestInput.press(self, title, tr("title.continue"))
	await _left(title)
	assert_str(_app.switcher.current_id()).is_equal(ScreenId.ENDING)


func test_a_run_neither_save_of_which_reads_is_said_once_and_kept() -> void:
	_save_profile()
	_save_run()
	SaveDamage.cut(Saves.run_service().path())
	SaveDamage.cut(Saves.run_service().backup_path())
	var title: TitleScreen = await _open()
	await _assert_said("session.run_read.lost", SaveService.UNREADABLE_KEY)
	assert_bool(_has_button(title, "title.continue")).is_false()
	await _assert_said_once()
	assert_bool(FileAccess.file_exists(Saves.run_service().path())).is_true()
	assert_bool(FileAccess.file_exists(Saves.run_service().backup_path())).is_true()


func test_a_run_a_newer_version_wrote_is_said_once_and_kept() -> void:
	_save_profile()
	var text: String = SaveDamage.newer(Saves.run_service().path())
	var title: TitleScreen = await _open()
	await _assert_said("session.run_read.lost", SaveService.NEWER_KEY)
	assert_bool(_has_button(title, "title.continue")).is_false()
	await _assert_said_once()
	assert_str(FileAccess.get_file_as_string(Saves.run_service().path())).is_equal(text)


func test_a_continue_that_finds_the_save_gone_bad_says_so() -> void:
	_save_profile()
	_save_run()
	var title: TitleScreen = await _open()
	assert_object(_notice()).is_null()
	SaveDamage.cut(Saves.run_service().path())
	SaveDamage.cut(Saves.run_service().backup_path())
	TestInput.press(self, title, tr("title.continue"))
	await _left(title)
	await await_idle_frame()
	assert_str(_app.switcher.current_id()).is_equal(ScreenId.TITLE)
	assert_bool(_app.controller.has_run()).is_false()
	await _assert_said("session.run_read.lost", SaveService.UNREADABLE_KEY)
	assert_bool(_has_button(_app.switcher.current(), "title.continue")).is_false()


func test_a_history_restored_from_its_backup_is_said_once() -> void:
	_save_profile()
	SaveDamage.cut(Saves.profile_service().path())
	await _open()
	await _assert_said("session.profile_read.restored", "session.profile_read.restored_body")
	await _assert_said_once()
	assert_bool(ProfileSeen.has(Saves.profile_service(), ProfileSeen.TUTORIAL)).is_true()


func test_a_history_a_newer_version_wrote_over_a_good_backup_is_said_once() -> void:
	_save_profile()
	var text: String = SaveDamage.newer(Saves.profile_service().path())
	await _open()
	await _assert_said("session.profile_read.restored", "session.profile_read.newer_restored")
	await _assert_said_once()
	assert_bool(ProfileSeen.has(Saves.profile_service(), ProfileSeen.TUTORIAL)).is_true()
	assert_str(FileAccess.get_file_as_string(Saves.profile_service().path())).is_equal(text)


func test_a_history_only_a_newer_version_can_read_is_said_once_and_kept() -> void:
	var text: String = SaveDamage.newer(Saves.profile_service().path())
	await _open()
	await _assert_said("session.profile_read.lost", "session.profile_read.newer")
	await _assert_said_once()
	assert_str(FileAccess.get_file_as_string(Saves.profile_service().path())).is_equal(text)


## Neither save of the history reads: the title says so, and the writes that follow keep
## both files beside the new history as they were.
func test_a_history_neither_save_of_which_reads_is_said_once_and_kept() -> void:
	_save_profile()
	var service: SaveService = Saves.profile_service()
	SaveDamage.cut(service.path())
	SaveDamage.cut(service.backup_path())
	var main_text: String = FileAccess.get_file_as_string(service.path())
	var backup_text: String = FileAccess.get_file_as_string(service.backup_path())
	await _open()
	await _assert_said("session.profile_read.lost", "session.profile_read.unreadable")
	await _assert_said_once()
	assert_int(ProfileSeen.mark(service, ProfileSeen.TIPS[0])).is_equal(OK)
	assert_int(ProfileSeen.mark(service, ProfileSeen.TIPS[1])).is_equal(OK)
	var unreadable: String = SaveService.UNREADABLE_SUFFIX
	assert_str(FileAccess.get_file_as_string(service.path() + unreadable)).is_equal(main_text)
	var kept: String = FileAccess.get_file_as_string(service.backup_path() + unreadable)
	assert_str(kept).is_equal(backup_text)


func test_the_run_and_the_history_are_said_one_after_the_other() -> void:
	_save_profile()
	_save_run()
	SaveDamage.cut(Saves.run_service().path())
	SaveDamage.cut(Saves.profile_service().path())
	var title: TitleScreen = await _open()
	await _assert_said("session.run_read.restored", SaveService.RESTORED_KEY)
	await _assert_said("session.profile_read.restored", "session.profile_read.restored_body")
	assert_object(_notice()).is_null()
	var new_run: Button = null
	for node: Node in title.find_children("*", "Button", true, false):
		if (node as Button).text == tr("title.new_run"):
			new_run = node
	assert_object(get_viewport().gui_get_focus_owner()).is_same(new_run)
