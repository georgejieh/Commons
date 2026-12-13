extends GdUnitTestSuite
## The tutorial's Skip under the pause menu: while a menu is up, at the table or on another
## page, Skip is drawn under the menu's dim, takes no click, key or pad focus, and the step's
## light and slip are hidden. After Resume, Skip is back in place and the step is unchanged.

const SETTINGS: Array[String] = ["content_note_seen", "reduced_motion"]
## Longest any wait may take, in milliseconds.
const WAIT_MSEC: int = 20000
## Largest allowed movement of Skip between before and after the menu, in pixels; Menu's
## keys, which Skip keeps its gap from, come to rest within a pixel of where they were.
const SLACK: float = 1.0
## Number of Tab presses made while looking for Skip.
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


## Canvas layer an item is drawn on: its nearest CanvasLayer's, or the viewport's layer 0.
func _layer_of(item: CanvasItem) -> int:
	var node: Node = item
	while node != null:
		if node is CanvasLayer:
			return (node as CanvasLayer).layer
		node = node.get_parent()
	return 0


func _click(control: Control) -> void:
	var center: Vector2 = (
		get_tree().root.get_final_transform() * control.get_global_rect().get_center()
	)
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.position = center
	motion.global_position = center
	Input.parse_input_event(motion)
	for down: bool in [true, false]:
		var click: InputEventMouseButton = InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		click.position = center
		click.global_position = center
		click.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		Input.parse_input_event(click)
	Input.flush_buffered_events()
	await await_idle_frame()


## With menu up: Skip is drawn under it, on a lower canvas layer, cannot be focused by Tab
## or pressed by the hand, and the slip and the step's light are not shown.
func _check_covered(menu: PauseMenu, context: String) -> void:
	var layer: TutorialLayer = _app.arrival.layer
	var skip: Button = layer.skip_button()
	# The menu is on its own canvas layer, above the layer Skip is drawn on.
	assert_int(_layer_of(skip)).override_failure_message(context).is_less(_layer_of(menu))
	assert_int(skip.focus_mode).override_failure_message(context).is_equal(Control.FOCUS_NONE)
	assert_int(skip.mouse_filter).override_failure_message(context).is_equal(
		Control.MOUSE_FILTER_IGNORE
	)
	for _tab: int in TABS:
		var tab: InputEventAction = InputEventAction.new()
		tab.action = "ui_focus_next"
		tab.pressed = true
		Input.parse_input_event(tab)
		Input.flush_buffered_events()
		await await_idle_frame()
		assert_bool(skip.has_focus()).override_failure_message(context + " tabbed").is_false()
	await _click(skip)
	assert_bool(layer.confirm().is_asking()).override_failure_message(context).is_false()
	assert_bool(layer.slip().visible).override_failure_message(context).is_false()
	assert_array(layer.glow().lit()).override_failure_message(context).is_empty()


## After Resume, Skip accepts the mouse and focus again at its previous position (`was_at`)
## and the step is unchanged.
func _check_back(rect_before: Rect2, step: int, context: String) -> void:
	# Move the pointer off Skip so its hover lift does not shift its box.
	var away: InputEventMouseMotion = InputEventMouseMotion.new()
	away.position = get_tree().root.get_final_transform() * Vector2(960.0, 560.0)
	away.global_position = away.position
	Input.parse_input_event(away)
	Input.flush_buffered_events()
	var layer: TutorialLayer = _app.arrival.layer
	var skip: Button = layer.skip_button()
	# Menu's keys swing when pressed and Skip keeps its gap from them, so wait for them to rest.
	await TestWait.still(self, skip.get_global_rect, "Skip to rest")
	assert_bool(skip.is_visible_in_tree()).override_failure_message(context).is_true()
	assert_int(skip.focus_mode).override_failure_message(context).is_equal(Control.FOCUS_ALL)
	assert_int(skip.mouse_filter).override_failure_message(context).is_equal(
		Control.MOUSE_FILTER_STOP
	)
	var current_rect: Rect2 = skip.get_global_rect()
	var moved: float = maxf(
		current_rect.position.distance_to(rect_before.position),
		current_rect.end.distance_to(rect_before.end)
	)
	(
		assert_bool(moved <= SLACK)
		. override_failure_message("%s: %s was %s" % [context, skip.get_global_rect(), rect_before])
		. is_true()
	)
	assert_int(_app.arrival.director.index()).override_failure_message(context).is_equal(step)
	var says: bool = _app.switcher.current_id() == _app.arrival.director.screen()
	assert_bool(layer.slip().visible).override_failure_message(context).is_equal(says)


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
	var rect_before: Rect2 = skip.get_global_rect()
	var step: int = _app.arrival.director.index()
	table.hud.menu.pressed.emit()
	await _frames(3)
	assert_bool(table.pause.visible).is_true()
	await _check_covered(table.pause, "at the table")
	table.pause.close()
	await _check_back(rect_before, step, "at the table")


func test_skip_lies_under_the_menu_away_from_the_table() -> void:
	_app = AppKit.make(self)
	await await_idle_frame()
	_app.arrival.start()
	await _until_prompt()
	_app.show_screen(ScreenId.STORE, true)
	await _frames(3)
	var skip: Button = _app.arrival.layer.skip_button()
	var rect_before: Rect2 = skip.get_global_rect()
	var step: int = _app.arrival.director.index()
	_app.menu.open()
	await _frames(3)
	await _check_covered(_app.menu, "in the store")
	_app.menu.close()
	await _check_back(rect_before, step, "in the store")
