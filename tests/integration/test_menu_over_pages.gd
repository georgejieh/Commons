extends GdUnitTestSuite
## The menu is one behaviour on every page that opens it (fix 23: in the store its sheet
## stood in the window's top left corner with no dim, the app's menu 0 px square). On each
## page, at Largest text in the small window and at 1080, the sheet's middle is the
## viewport's within a pixel and the dim covers the whole viewport, on a canvas layer over
## every layer of the page; nothing under it takes a click or keeps its hover, a word's slip
## that was up is put away, and Escape closes it with the focus back where it was.

const SEED: int = 4242
## The pages away from the table where Escape opens the app's menu.
const PAGES: Array[String] = [
	ScreenId.SET_INTRO, ScreenId.SET_SUMMARY, ScreenId.STORE, ScreenId.YEAR_SUMMARY
]
## How far the sheet's middle may stand from the viewport's, in pixels.
const NEAR: float = 1.0

var _app: App
var _was_size: Vector2i


func before_test() -> void:
	_was_size = get_tree().root.size
	Settings.set_value("reduced_motion", true)
	Settings.set_value(TextSize.SETTING, TextSize.count() - 1)
	AppKit.fresh_saves(self)
	_app = AppKit.make(self)
	_app.new_run(SEED)
	var driver: ControllerScript = ControllerScript.new()
	driver.play_to(self, _app.controller, RunController.AWAIT_SET_OVER)
	_app.controller.finish_set()


func after_test() -> void:
	KeywordTips.put_away()
	Settings.set_value(TextSize.SETTING, 0)
	Settings.set_value("reduced_motion", false)
	get_tree().root.size = _was_size
	Saves.run_service().delete()
	Saves.profile_service().delete()


func _show(screen_id: String) -> Control:
	var shown: Control = _app.show_screen(screen_id, true)
	for _frame: int in 3:
		await await_idle_frame()
	return shown


## Escape opens the app's menu on each page away from the table, in both windows.
func test_the_menu_stands_in_the_middle_over_every_page() -> void:
	var clicked: Dictionary[String, bool] = {}
	for screen_size: Vector2i in [ClipCheck.SIZES[1], ClipCheck.SIZES[0]]:
		get_tree().root.size = screen_size
		for screen_id: String in PAGES:
			var page: Control = await _show(screen_id)
			await TestInput.tap_key(self, KEY_ESCAPE)
			var where: String = "%s at %s" % [screen_id, screen_size]
			assert_bool(_app.menu_is_open()).override_failure_message(where).is_true()
			_check_stands(_app.menu, where)
			if await _check_nothing_under(_app.menu, page, where):
				clicked[screen_id] = true
			await TestInput.tap_key(self, KEY_ESCAPE)
			assert_bool(_app.menu_is_open()).override_failure_message(where).is_false()
	# Every page had a button out from under the sheet in one window or the other.
	assert_array(clicked.keys()).contains_exactly_in_any_order(PAGES)


## The table's own menu, with its Deck, stands and covers as the app's does.
func test_the_tables_menu_stands_the_same() -> void:
	_app.new_run(SEED)
	for screen_size: Vector2i in [ClipCheck.SIZES[1], ClipCheck.SIZES[0]]:
		get_tree().root.size = screen_size
		var table: TableScreen = await _show(ScreenId.TABLE)
		table.skip_events()
		await TestInput.tap_key(self, KEY_ESCAPE)
		var where: String = "the table at %s" % screen_size
		assert_bool(table.pause.visible).override_failure_message(where).is_true()
		_check_stands(table.pause, where)
		var clicked: bool = await _check_nothing_under(table.pause, table, where)
		assert_bool(clicked).override_failure_message(where + ": no button beside").is_true()
		await TestInput.tap_key(self, KEY_ESCAPE)
		assert_bool(table.pause.visible).override_failure_message(where).is_false()


## Escape gives the focus back to what had it, and the hover of what the pointer rests on
## goes while the menu is up.
func test_the_focus_comes_back_and_the_hover_goes() -> void:
	get_tree().root.size = ClipCheck.SIZES[1]
	var store: StoreScreen = await _show(ScreenId.STORE)
	var door: BaseButton = store.shelf.door
	door.grab_focus()
	await TestInput.point_at(self, door)
	assert_bool(door.is_hovered()).is_true()
	await TestInput.tap_key(self, KEY_ESCAPE)
	assert_bool(door.is_hovered()).is_false()
	assert_bool(_app.menu.is_ancestor_of(get_viewport().gui_get_focus_owner())).is_true()
	await TestInput.tap_key(self, KEY_ESCAPE)
	assert_object(get_viewport().gui_get_focus_owner()).is_same(door)


## A word's slip that was up when the menu opened is put away.
func test_a_words_slip_is_put_away() -> void:
	get_tree().root.size = ClipCheck.SIZES[1]
	var store: StoreScreen = await _show(ScreenId.STORE)
	var text: KeywordText = auto_free(KeywordText.new())
	text.custom_minimum_size = Vector2(500, 0)
	store.add_child(text)
	text.position = Vector2(200, 200)
	text.set_rule("Your plays gain 1 Zeal.")
	var tips: KeywordTips = KeywordTips.of(self)
	text.meta_hover_started.emit("zeal")
	tips.tick(KeywordTips.DELAY + 0.01, Vector2(300, 210))
	await await_idle_frame()
	assert_array(tips.slips()).is_not_empty()
	await TestInput.tap_key(self, KEY_ESCAPE)
	assert_array(tips.slips()).is_empty()


## The sheet's middle is the viewport's, the dim is the viewport, the menu wears the app's
## theme, and its layer is over every layer but the screens' wipe, the film pass and the
## books' notice.
func _check_stands(menu: PauseMenu, where: String) -> void:
	assert_object(menu.theme).override_failure_message(where).is_same(_app.theme)
	var view: Rect2 = get_tree().root.get_visible_rect()
	var sheet: Rect2 = (menu.main.get_child(0) as Control).get_global_rect()
	var off: float = sheet.get_center().distance_to(view.get_center())
	(
		assert_float(off)
		. override_failure_message("%s: sheet %s in %s" % [where, sheet, view])
		. is_less_equal(NEAR)
	)
	var dim: ColorRect = menu.get_child(0) as ColorRect
	assert_object(dim).override_failure_message(where).is_not_null()
	var covers: Rect2 = dim.get_global_rect()
	var covered: bool = covers.is_equal_approx(view) and dim.is_visible_in_tree()
	assert_bool(covered).override_failure_message("%s: dim %s" % [where, covers]).is_true()
	assert_object(dim.color).is_equal(PauseMenu.DIM)
	var own: CanvasLayer = menu.get_parent() as CanvasLayer
	assert_object(own).override_failure_message(where).is_not_null()
	var over_it: Array[int] = [PostProcess.LAYER, PostProcess.LAYER - 1, BooksNotice.LAYER]
	for node: Node in get_tree().root.find_children("*", "CanvasLayer", true, false):
		var layer: CanvasLayer = node as CanvasLayer
		# The app's own menu, shut while the table's is up, stands on the same layer.
		if layer == own or over_it.has(layer.layer) or _holds_menu(layer):
			continue
		(
			assert_int(layer.layer)
			. override_failure_message("%s: %s at %d" % [where, layer.get_path(), layer.layer])
			. is_less(own.layer)
		)


## A real click on a shown button of the page, at a point of it the sheet does not cover,
## presses nothing, and the menu stays. Returns false when the sheet covers every button.
func _check_nothing_under(menu: PauseMenu, page: Control, where: String) -> bool:
	var sheet: Rect2 = (menu.main.get_child(0) as Control).get_global_rect()
	for node: Node in page.find_children("*", "BaseButton", true, false):
		var button: BaseButton = node as BaseButton
		if not button.is_visible_in_tree() or button.disabled:
			continue
		var rect: Rect2 = button.get_global_rect().grow(-4.0)
		var points: Array[Vector2] = [rect.get_center(), rect.position, rect.end]
		points.append(Vector2(rect.end.x, rect.position.y))
		points.append(Vector2(rect.position.x, rect.end.y))
		for at: Vector2 in points:
			if not sheet.has_point(at):
				await _check_click(menu, button, at, where)
				return true
	return false


## Clicks button at the point at, under the menu's dim, and holds that it was not pressed.
func _check_click(menu: PauseMenu, button: BaseButton, at: Vector2, where: String) -> void:
	var pressed: Array[bool] = [false]
	var on_press: Callable = func() -> void: pressed[0] = true
	button.pressed.connect(on_press)
	await _click(at)
	button.pressed.disconnect(on_press)
	var says: String = "%s: %s took the click" % [where, button.get_path()]
	assert_bool(pressed[0]).override_failure_message(says).is_false()
	assert_bool(menu.visible).override_failure_message(where + ": the click shut it").is_true()


func _click(at_canvas: Vector2) -> void:
	var at: Vector2 = get_tree().root.get_final_transform() * at_canvas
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
	await await_idle_frame()


func _holds_menu(layer: CanvasLayer) -> bool:
	return layer.get_child_count() > 0 and layer.get_child(0) is PauseMenu
