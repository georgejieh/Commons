extends GdUnitTestSuite
## The arrival's Skip under the pause menu (fix 15b): while a menu is up, at the table or
## on a page of the arrival away from it, Skip lies under the menu's dim with the rest of
## the screen, takes no click, key or pad focus, and the step's light and slip are not
## shown; after Resume, Skip stands where it stood and the step is the one it was.

const SETTINGS: Array[String] = ["content_note_seen", "reduced_motion"]
## The longest any wait may take, in milliseconds.
const WAIT_MSEC: int = 20000
## How far Skip may stand from where it stood, in pixels: Menu's keys, which it keeps its
## gap from, come to rest within a pixel of where they were after their swing.
const SLACK: float = 1.0
## How many times Tab is pressed looking for Skip.
const TABS: int = 30

static var _save_path: String = TestFolder.of("test_tutorial_pause") + "run.json"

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
	for key: String in _saved:
		Settings.set_value(key, _saved[key])
	Saves.run_service().delete()
	Saves.profile_service().delete()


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


func _frames(count: int) -> void:
	for _frame: int in count:
		await await_idle_frame()


## The canvas layer an item is drawn on: its nearest CanvasLayer's, or the viewport's 0.
func _layer_of(item: CanvasItem) -> int:
	var at: Node = item
	while at != null:
		if at is CanvasLayer:
			return (at as CanvasLayer).layer
		at = at.get_parent()
	return 0


func _click(control: Control) -> void:
	var at: Vector2 = get_tree().root.get_final_transform() * control.get_global_rect().get_center()
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	Input.parse_input_event(motion)
	for down: bool in [true, false]:
		var click: InputEventMouseButton = InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		click.position = at
		click.global_position = at
		click.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		Input.parse_input_event(click)
	Input.flush_buffered_events()
	await await_idle_frame()


## With menu up: Skip is drawn under it, on a lower canvas layer, cannot be focused by Tab
## or pressed by the hand, and the slip and the step's light are not shown.
func _check_covered(menu: PauseMenu, where: String) -> void:
	var layer: TutorialLayer = _app.arrival.layer
	var skip: Button = layer.skip_button()
	# The menu stands on a canvas layer of its own, over the layer Skip is drawn on.
	assert_int(_layer_of(skip)).override_failure_message(where).is_less(_layer_of(menu))
	assert_int(skip.focus_mode).override_failure_message(where).is_equal(Control.FOCUS_NONE)
	assert_int(skip.mouse_filter).override_failure_message(where).is_equal(
		Control.MOUSE_FILTER_IGNORE
	)
	for _tab: int in TABS:
		var tab: InputEventAction = InputEventAction.new()
		tab.action = "ui_focus_next"
		tab.pressed = true
		Input.parse_input_event(tab)
		Input.flush_buffered_events()
		await await_idle_frame()
		assert_bool(skip.has_focus()).override_failure_message(where + " tabbed").is_false()
	await _click(skip)
	assert_bool(layer.confirm().is_asking()).override_failure_message(where).is_false()
	assert_bool(layer.slip().visible).override_failure_message(where).is_false()
	assert_array(layer.glow().lit()).override_failure_message(where).is_empty()


## After Resume, Skip takes the hand and the focus again where it stood, and the step is
## the one it was.
func _check_back(was_at: Rect2, step: int, where: String) -> void:
	# The hand leaves Skip, so its lift on hover does not move its box.
	var away: InputEventMouseMotion = InputEventMouseMotion.new()
	away.position = get_tree().root.get_final_transform() * Vector2(960.0, 560.0)
	away.global_position = away.position
	Input.parse_input_event(away)
	Input.flush_buffered_events()
	var layer: TutorialLayer = _app.arrival.layer
	var skip: Button = layer.skip_button()
	# Menu's keys swing when pressed, and Skip keeps its gap from them: once they rest.
	await TestWait.still(self, skip.get_global_rect, "Skip to rest")
	assert_bool(skip.is_visible_in_tree()).override_failure_message(where).is_true()
	assert_int(skip.focus_mode).override_failure_message(where).is_equal(Control.FOCUS_ALL)
	assert_int(skip.mouse_filter).override_failure_message(where).is_equal(
		Control.MOUSE_FILTER_STOP
	)
	var now: Rect2 = skip.get_global_rect()
	var moved: float = maxf(
		now.position.distance_to(was_at.position), now.end.distance_to(was_at.end)
	)
	(
		assert_bool(moved <= SLACK)
		. override_failure_message("%s: %s was %s" % [where, skip.get_global_rect(), was_at])
		. is_true()
	)
	assert_int(_app.arrival.director.index()).override_failure_message(where).is_equal(step)
	var says: bool = _app.switcher.current_id() == _app.arrival.director.screen()
	assert_bool(layer.slip().visible).override_failure_message(where).is_equal(says)


func test_skip_lies_under_the_menu_at_the_table() -> void:
	_app = AppKit.make(self)
	await await_idle_frame()
	_app.arrival.start()
	await _until_prompt()
	var table: TableScreen = _app.switcher.current() as TableScreen
	assert_object(table).is_not_null()
	await _frames(3)
	var skip: Button = _app.arrival.layer.skip_button()
	await TestWait.still(self, skip.get_global_rect, "Skip to rest")
	var was_at: Rect2 = skip.get_global_rect()
	var step: int = _app.arrival.director.index()
	table.hud.menu.pressed.emit()
	await _frames(3)
	assert_bool(table.pause.visible).is_true()
	await _check_covered(table.pause, "at the table")
	table.pause.close()
	await _check_back(was_at, step, "at the table")


func test_skip_lies_under_the_menu_away_from_the_table() -> void:
	_app = AppKit.make(self)
	await await_idle_frame()
	_app.arrival.start()
	await _until_prompt()
	_app.show_screen(ScreenId.STORE, true)
	await _frames(3)
	var skip: Button = _app.arrival.layer.skip_button()
	var was_at: Rect2 = skip.get_global_rect()
	var step: int = _app.arrival.director.index()
	_app.menu.open()
	await _frames(3)
	await _check_covered(_app.menu, "in the store")
	_app.menu.close()
	await _check_back(was_at, step, "in the store")
