extends GdUnitTestSuite
## What the register's things do: a refused village name marks its family's entry and is not
## sealed, the lot cup keeps its stick drawn until the name changes another way, the stamp
## seals the name before the page moves on, and the folded notice opens the content note over
## the desk, which takes no focus while it is open.

const SETTINGS: Array[String] = ["content_note_seen", "reduced_motion"]

static var _save_path: String = TestFolder.of("test_register_page") + "run.json"

var _app: App = null
var _saved: Dictionary[String, Variant] = {}


func before_test() -> void:
	for key: String in SETTINGS:
		_saved[key] = Settings.value(key)
	Settings.set_value("content_note_seen", true)
	Settings.set_value("reduced_motion", true)
	Saves.use_run_path(_save_path)
	Saves.run_service().delete()
	Saves.profile_service().delete()


func after_test() -> void:
	if _app != null and is_instance_valid(_app):
		_app.free()
	for key: String in _saved:
		Settings.set_value(key, _saved[key])
	Saves.run_service().delete()
	Saves.profile_service().delete()


func _launch() -> App:
	if _app != null and is_instance_valid(_app):
		_app.free()
	_app = AppKit.make(self)
	await await_idle_frame()
	return _app


func _page() -> SurnameScreen:
	return _app.switcher.current() as SurnameScreen


## A refused village name gets no seal mark; its family's entry is marked with a heavier rule
## and a cross, and the mark goes when the name changes.
func test_a_village_name_marks_its_family_and_is_not_sealed() -> void:
	await _launch()
	var page: SurnameScreen = _page()
	var book: RegisterBook = page.desk().book
	page.field().text = "Li"
	page.confirm_button().pressed.emit()
	var families: Array[FamilyDef] = RunDefaults.VILLAGE.families
	var holder: int = -1
	for index: int in families.size():
		if tr(families[index].name_key) == "Li":
			holder = index
	assert_int(book.refused).is_equal(holder)
	assert_bool(book.sealed).is_false()
	page.seals()[0].pressed.emit()
	assert_int(book.refused).is_equal(-1)
	assert_str(page.note()).is_empty()


## The lot cup shows its drawn stick after a draw, until the name changes another way.
func test_the_cup_keeps_its_stick_drawn_until_the_name_changes() -> void:
	await _launch()
	var page: SurnameScreen = _page()
	var cup: PropButton = page.random_button() as PropButton
	assert_bool(cup.shows_open()).is_false()
	cup.pressed.emit()
	assert_bool(cup.shows_open()).is_true()
	var raised: Array[NameSeal] = page.seals().filter(
		func(seal: NameSeal) -> bool: return seal.picked
	)
	assert_int(raised.size()).is_equal(1)
	assert_str(raised[0].surname).is_equal(page.field().text)
	page.seals()[3].pressed.emit()
	assert_bool(cup.shows_open()).is_false()


## With motion on, the stamp leaves its pad for the line and comes down on the seal's place,
## the seal shows as it lifts, and the page moves on once the stamp is back.
func test_the_stamp_is_carried_to_the_line_before_the_page_moves_on() -> void:
	Settings.set_value("reduced_motion", false)
	await _launch()
	var page: SurnameScreen = _page()
	var desk: ArrivalDesk = page.desk()
	page.confirm()
	assert_bool(desk.carry.is_carrying()).is_true()
	assert_bool(desk.stamp.thing_away).is_true()
	assert_bool(desk.book.sealed).is_false()
	page.confirm()
	await await_signal_on(desk.carry, "struck", [], 3000)
	assert_bool(desk.book.sealed).is_false()
	var mark: Rect2 = desk.book.name_mark()
	mark.position += desk.book.global_position
	var foot: Rect2 = desk.carry.stamp_rect()
	foot.position += desk.carry.global_position
	assert_bool(foot.intersects(mark)).is_true()
	await await_signal_on(desk.carry, "lifted", [], 3000)
	assert_bool(desk.book.sealed).is_true()
	assert_str(_app.switcher.current_id()).is_equal(ScreenId.SURNAME)
	await await_signal_on(desk.carry, "returned", [], 3000)
	assert_str(_app.switcher.current_id()).is_equal(ScreenId.ARRIVAL)


## The folded notice opens the content note over the desk, which then takes no focus; Continue
## puts it back and gives the focus to the folded notice.
func test_the_folded_notice_opens_the_note_again() -> void:
	await _launch()
	var page: SurnameScreen = _page()
	page.note_button().pressed.emit()
	var notice: NoticeSheet = page.desk().notice
	assert_bool(notice.visible).is_true()
	assert_object(get_viewport().gui_get_focus_owner()).is_same(notice.go_on)
	for seal: NameSeal in page.seals():
		assert_int(seal.focus_mode).is_equal(Control.FOCUS_NONE)
	await _pad(JOY_BUTTON_DPAD_UP)
	assert_object(get_viewport().gui_get_focus_owner()).is_same(notice.go_on)
	notice.go_on.pressed.emit()
	assert_bool(notice.visible).is_false()
	assert_object(get_viewport().gui_get_focus_owner()).is_same(page.note_button())
	assert_str(_app.switcher.current_id()).is_equal(ScreenId.SURNAME)


func _pad(button: JoyButton) -> void:
	for down: bool in [true, false]:
		var press: InputEventJoypadButton = InputEventJoypadButton.new()
		press.button_index = button
		press.pressed = down
		Input.parse_input_event(press)
		Input.flush_buffered_events()
	await await_idle_frame()
	await await_idle_frame()
