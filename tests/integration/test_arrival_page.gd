extends GdUnitTestSuite
## Arrival page before the arrival, at every text size and window shape: the register shows
## the family's name sealed on its line, the tray is put away, Wang's slip lies in its place
## centred on the desk's centre line with Sit in focused, and Skip stands where it stands at
## the table during the arrival. The cup, the stamp and the folded notice lie still, with no
## labels, and take no input.

const SETTINGS: Array[String] = ["content_note_seen", "reduced_motion"]

static var _save_path: String = TestFolder.of("test_arrival_page") + "run.json"

var _was_size: Vector2i
var _saved: Dictionary[String, Variant] = {}


func before_test() -> void:
	_was_size = get_tree().root.size
	for key: String in SETTINGS:
		_saved[key] = Settings.value(key)
	Settings.set_value("content_note_seen", true)
	Settings.set_value("reduced_motion", true)
	Saves.use_run_path(_save_path)
	Saves.run_service().delete()
	Saves.profile_service().delete()


func after_test() -> void:
	get_tree().root.size = _was_size
	Settings.set_value(TextSize.SETTING, 0)
	for key: String in _saved:
		Settings.set_value(key, _saved[key])
	Saves.run_service().delete()
	Saves.profile_service().delete()


func test_the_page_lies_on_the_register_desk() -> void:
	for level: int in TextSize.count():
		for screen: Vector2i in ClipCheck.SIZES:
			Settings.set_value(TextSize.SETTING, level)
			get_tree().root.size = screen
			var app: App = AppKit.make(self)
			await await_idle_frame()
			await TestInput.tap_key(self, KEY_ENTER)
			for _frame: int in 3:
				await await_idle_frame()
			var page: ArrivalScreen = app.switcher.current() as ArrivalScreen
			assert_object(page).is_not_null()
			_check(page, app.arrival.surname, "text %d at %s" % [level, screen])
			app.free()


func _check(page: ArrivalScreen, surname: String, where: String) -> void:
	var desk: ArrivalDesk = page.desk()
	assert_str(desk.book.field.text).override_failure_message(where).is_equal(surname)
	assert_bool(desk.book.sealed).override_failure_message(where).is_true()
	assert_bool(desk.tray.visible).override_failure_message(where).is_false()
	assert_object(page.get_viewport().gui_get_focus_owner()).is_same(page.sit_in_button())
	assert_str(page.slip().line()).override_failure_message(where).is_equal(page.text())
	var slip: Rect2 = page.slip().get_global_rect()
	var tray: Rect2 = desk.tray.painted()
	tray.position += desk.tray.global_position
	var off: float = absf(slip.get_center().x - TableDesk.centre_x())
	assert_float(off).override_failure_message("%s slip %s" % [where, slip]).is_less_equal(
		ClipCheck.SLACK
	)
	var in_place: bool = tray.has_point(slip.get_center())
	(
		assert_bool(in_place)
		. override_failure_message("%s slip %s, tray %s" % [where, slip, tray])
		. is_true()
	)
	var book: Rect2 = desk.book.painted()
	book.position += desk.book.global_position
	(
		assert_bool(slip.intersects(book))
		. override_failure_message("%s slip %s on the book %s" % [where, slip, book])
		. is_false()
	)
	assert_bool(TableDesk.DESK.glass.encloses(slip)).override_failure_message(where).is_true()
	var skip: Button = page.skip_button()
	var font: Font = skip.get_theme_font("font")
	var kept: Rect2 = RackLine.arrival_skip(skip.size, font)
	var at: Vector2 = skip.get_global_rect().position
	assert_vector(at).override_failure_message("%s skip %s" % [where, at]).is_equal_approx(
		kept.position, Vector2.ONE * ClipCheck.SLACK
	)
	for prop: PropButton in desk.props():
		assert_bool(prop.visible).override_failure_message(where).is_false()
		var still: TextureRect = desk.still_of(prop)
		assert_bool(still.is_visible_in_tree()).override_failure_message(where).is_true()
		assert_int(still.mouse_filter).is_equal(Control.MOUSE_FILTER_IGNORE)
	assert_bool(desk.book.field.editable).override_failure_message(where).is_false()
