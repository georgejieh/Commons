extends GdUnitTestSuite
## The arrival's Skip stands in the quiet corner the table's Menu keeps (ADR 0026): the
## Menu's size of words, its margins from the screen's top and right edge, and at the table,
## where the Menu holds that corner, just left of it on its row, at every text size and at
## both window shapes. It overlaps nothing on the bar.

const SETTINGS: Array[String] = ["content_note_seen", "reduced_motion"]
## The longest any wait may take, in milliseconds.
const WAIT_MSEC: int = 20000
## How far a measured edge may stray, in pixels.
const SLACK: float = 1.0

static var _save_path: String = TestFolder.of("test_tutorial_skip") + "run.json"

var _app: App = null
## The Menu's margins from the screen's right edge and top, as measured at the table.
var _corner: Vector2 = Vector2.ZERO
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


func test_skip_keeps_the_menus_corner() -> void:
	for level: int in TextSize.count():
		for screen: Vector2i in ClipCheck.SIZES:
			Settings.set_value(TextSize.SETTING, level)
			get_tree().root.size = screen
			var where: String = "text %d at %s" % [level, screen]
			_app = AppKit.make(self)
			await await_idle_frame()
			_app.arrival.start()
			await _until_prompt()
			await _check_at_the_table(where)
			_app.show_screen(ScreenId.STORE, true)
			for _frame: int in 3:
				await await_idle_frame()
			_check_in_the_corner(where + " in the store")
			_app.arrival.skip()
			_app.free()
			_app = null
			Saves.profile_service().delete()
			Saves.run_service().delete()


func _check_at_the_table(where: String) -> void:
	var table: TableScreen = _app.switcher.current() as TableScreen
	assert_object(table).override_failure_message(where).is_not_null()
	for _frame: int in 3:
		await await_idle_frame()
	var skip: Button = _app.arrival.layer.skip_button()
	var menu: Button = table.hud.menu
	var at: Rect2 = skip.get_global_rect()
	var beside: Rect2 = menu.get_global_rect()
	var said: String = "%s: Skip %s, Menu %s" % [where, at, beside]
	assert_float(at.position.y).override_failure_message(said).is_equal_approx(
		beside.position.y, SLACK
	)
	assert_float(at.size.y).override_failure_message(said).is_equal_approx(beside.size.y, SLACK)
	var gap: int = (menu.get_parent() as Control).get_theme_constant("separation")
	assert_float(beside.position.x - at.end.x).override_failure_message(said).is_equal_approx(
		gap, SLACK
	)
	var screen: Vector2 = get_tree().root.get_visible_rect().size
	_corner = Vector2(screen.x - beside.end.x, beside.position.y)
	assert_int(skip.get_theme_font_size("font_size")).is_equal(
		menu.get_theme_font_size("font_size")
	)
	for label: Control in [table.hud.coupons, table.hud.status] as Array[Control]:
		var other: Rect2 = label.get_global_rect()
		assert_bool(other.intersects(at)).override_failure_message(said).is_false()


func _check_in_the_corner(where: String) -> void:
	var skip: Button = _app.arrival.layer.skip_button()
	var at: Rect2 = skip.get_global_rect()
	var screen: Vector2 = get_tree().root.get_visible_rect().size
	var said: String = "%s: Skip %s on %s" % [where, at, screen]
	assert_float(screen.x - at.end.x).override_failure_message(said).is_equal_approx(
		_corner.x, SLACK
	)
	assert_float(at.position.y).override_failure_message(said).is_equal_approx(_corner.y, SLACK)


## Hurries the table and the follow-ups until a prompt shows.
func _until_prompt() -> void:
	var deadline: int = Time.get_ticks_msec() + WAIT_MSEC
	while Time.get_ticks_msec() < deadline:
		var director: TutorialDirector = _app.arrival.director
		if director == null or director.phase() == TutorialDirector.Phase.PROMPT:
			break
		if director.is_held():
			director.release()
		var table: TableScreen = _app.switcher.current() as TableScreen
		if table != null:
			table.skip_events()
		await await_idle_frame()
