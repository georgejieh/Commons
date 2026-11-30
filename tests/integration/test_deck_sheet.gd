extends GdUnitTestSuite
## The deck sheet (ADR 0041): from either shop's Deck button and the table's, it lays out
## all 54 deck cards as real faces in rank order, a rank to a group, and the plot's cards
## after them, each with its marks, and a legend of the marks the run holds. It fits the
## screen at 1920x1080 and 1280x800 at every text size without scrolling at Standard,
## keeps the focus while open, names a card's marks in the slip beside it, and closes on
## Cancel. At the table it opens from the menu, and nothing plays while it is open.

const SEED: int = 4242
const MODEL_CARD: int = 0
const STAMPED_CARD: int = 9
const SURPLUS_CARD: int = 53

var _app: App
var _was_size: Vector2i


func before_test() -> void:
	_was_size = get_tree().root.size
	AppKit.fresh_saves(self)
	_app = AppKit.make(self)
	_app.new_run(SEED)


func after_test() -> void:
	Settings.set_value(TextSize.SETTING, 0)
	get_tree().root.size = _was_size
	Saves.run_service().delete()


func _loop() -> RunLoop:
	return _app.controller.run_loop()


func _to_the_store() -> StoreScreen:
	var driver: ControllerScript = ControllerScript.new()
	driver.play_to(self, _app.controller, RunController.AWAIT_SET_OVER)
	_app.controller.finish_set()
	var state: RunState = _loop().state
	CardMarks.enhance(state, Deck.new().card(MODEL_CARD), CardInstance.MODEL)
	CardMarks.enhance(state, Deck.new().card(SURPLUS_CARD), CardInstance.SURPLUS)
	CardMarks.stamp(state, Deck.new().card(STAMPED_CARD), RunLoop.PLAYER)
	_app.controller.reseal_book()
	return _app.show_screen(ScreenId.STORE, true)


func _deck_button(root: Node) -> Button:
	for node: Node in root.find_children("*", "Button", true, false):
		var button: Button = node as Button
		if button.text == tr("deck.open") and button.is_visible_in_tree():
			return button
	return null


func test_the_sheet_shows_every_deck_card_with_its_marks() -> void:
	var store: StoreScreen = _to_the_store()
	await await_idle_frame()
	_deck_button(store).pressed.emit()
	await await_idle_frame()
	var sheet: DeckSheet = store.deck
	assert_bool(sheet.is_open()).is_true()
	var board: DeckBoard = sheet.board()
	var plot: int = _app.controller.state_copy().inventory.plot.size()
	assert_int(board.card_ids().size()).is_equal(Deck.SIZE + plot)
	assert_str(board.view_of(MODEL_CARD).shown_enhancement()).is_equal(CardInstance.MODEL)
	assert_str(board.view_of(SURPLUS_CARD).shown_enhancement()).is_equal(CardInstance.SURPLUS)
	assert_bool(board.view_of(STAMPED_CARD).shows_stamp()).is_true()
	# In rank order: every card of a rank before any card of a higher one.
	var last: int = -1
	for card_id: int in board.card_ids().slice(0, Deck.SIZE):
		var rank: int = board.card_of(card_id).base_rank()
		assert_int(rank).is_greater_equal(last)
		last = rank
	# The legend names at least the stamp, Model and Surplus.
	var legend: HBoxContainer = sheet.legend
	assert_int(legend.get_child_count()).is_greater_equal(3)
	# Each on one line: a wrapping label here is one letter wide.
	for words: Node in legend.find_children("*", "Label", true, false):
		assert_int((words as Label).get_line_count()).is_equal(1)
	# A hover names the card's marks in the slip beside it.
	board.point_at(MODEL_CARD)
	assert_str(sheet.slip().shown_rule()).is_equal(DeckSheet.marks_text(board.card_of(MODEL_CARD)))
	assert_bool(sheet.slip().shown_rule().contains(tr("keyword.model.name"))).is_true()


func test_the_sheet_fits_both_screens_at_every_text_size() -> void:
	var store: StoreScreen = _to_the_store()
	await await_idle_frame()
	var sheet: DeckSheet = store.deck
	for level: int in TextSize.count():
		Settings.set_value(TextSize.SETTING, level)
		for screen_size: Vector2i in ClipCheck.SIZES:
			get_tree().root.size = screen_size
			await await_idle_frame()
			sheet.open_deck()
			await await_idle_frame()
			await await_idle_frame()
			var label: String = "text %d at %s" % [level, screen_size]
			var screen: Rect2 = get_tree().root.get_visible_rect().grow(ClipCheck.SLACK)
			(
				assert_bool(screen.encloses(sheet.paper().get_global_rect()))
				. override_failure_message(label)
				. is_true()
			)
			var scroll: ScrollContainer = sheet.scroll
			var board: DeckBoard = sheet.board()
			if level == 0:
				# At Standard the cards fit without scrolling.
				(
					assert_float(board.custom_minimum_size.y)
					. override_failure_message(label)
					. is_less_equal(scroll.size.y + ClipCheck.SLACK)
				)
			assert_float(board.card_scale()).is_greater_equal(DeckFit.LEAST_SCALE - 0.001)
			assert_float(board.custom_minimum_size.x).override_failure_message(label).is_less_equal(
				scroll.size.x + ClipCheck.SLACK
			)
			sheet.close()


func test_the_sheet_keeps_the_focus_and_cancel_closes_it() -> void:
	var store: StoreScreen = _to_the_store()
	await await_idle_frame()
	var sheet: DeckSheet = store.deck
	sheet.open_deck()
	await await_idle_frame()
	assert_object(get_viewport().gui_get_focus_owner()).is_same(sheet.board())
	var first: int = sheet.board().cursor_card()
	await _tap("ui_right")
	assert_int(sheet.board().cursor_card()).is_not_equal(first)
	await _tap("ui_down")
	var focused: Control = get_viewport().gui_get_focus_owner()
	assert_bool(focused == sheet.board() or sheet.is_ancestor_of(focused)).is_true()
	await _tap("ui_cancel")
	assert_bool(sheet.is_open()).is_false()


## Presses and lets go of an action, so no later test finds it held.
func _tap(action: String) -> void:
	for pressed: bool in [true, false]:
		var event: InputEventAction = InputEventAction.new()
		event.action = action
		event.pressed = pressed
		Input.parse_input_event(event)
		await await_idle_frame()


func test_the_table_opens_it_from_its_menu_and_waits() -> void:
	var table: TableScreen = _app.show_screen(ScreenId.TABLE, true)
	await await_idle_frame()
	var menu: PauseMenu = table.pause
	table.hud.menu.pressed.emit()
	var deck: Button = _deck_button(menu)
	assert_object(deck).is_not_null()
	deck.pressed.emit()
	await await_idle_frame()
	var sheet: DeckSheet = table.deck
	assert_bool(sheet.is_open()).is_true()
	assert_bool(menu.visible).is_false()
	var player: EventPlayer = table.player
	assert_bool(player.is_processing()).is_false()
	sheet.close()
	assert_bool(player.is_processing()).is_true()


## At Largest, at both screen shapes, the slip for any card keeps off the sheet's heading's
## words.
func test_a_cards_slip_keeps_off_the_heading_at_largest() -> void:
	var store: StoreScreen = _to_the_store()
	await await_idle_frame()
	var sheet: DeckSheet = store.deck
	Settings.set_value(TextSize.SETTING, TextSize.count() - 1)
	for screen_size: Vector2i in ClipCheck.SIZES:
		get_tree().root.size = screen_size
		await await_idle_frame()
		sheet.open_deck()
		await await_idle_frame()
		await await_idle_frame()
		var title: Label = sheet.title_label
		var px: int = title.get_theme_font_size("font_size")
		var words: Vector2 = title.get_theme_font("font").get_string_size(
			title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px
		)
		var heading: Rect2 = Rect2(title.global_position, Vector2(words.x, title.size.y))
		heading = heading.grow(-ClipCheck.SLACK)
		var board: DeckBoard = sheet.board()
		for card_id: int in board.card_ids():
			board.point_at(card_id)
			var slip: Rect2 = sheet.slip().get_global_rect()
			(
				assert_bool(slip.intersects(heading))
				. override_failure_message(
					"%s card %d: %s on %s" % [screen_size, card_id, slip, heading]
				)
				. is_false()
			)
		sheet.close()


## The keys' cursor on the sheet is the table's own: its card rises a little and glows, and
## draws no bar; with the mouse in use nothing marks a card.
func test_the_cursor_shows_on_the_sheet_for_keys_only() -> void:
	var store: StoreScreen = _to_the_store()
	await await_idle_frame()
	var sheet: DeckSheet = store.deck
	sheet.open_deck()
	await await_idle_frame()
	var board: DeckBoard = sheet.board()
	board.grab_focus()
	var press: InputEventKey = InputEventKey.new()
	press.keycode = KEY_RIGHT
	press.physical_keycode = KEY_RIGHT
	press.pressed = true
	Input.parse_input_event(press)
	var release: InputEventKey = press.duplicate()
	release.pressed = false
	Input.parse_input_event(release)
	Input.flush_buffered_events()
	await await_idle_frame()
	var view: CardView = board.view_of(board.cursor_card())
	assert_bool(view.has_cursor()).is_true()
	assert_array(view.find_children("*", "ColorRect", false, false)).is_empty()
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	Input.parse_input_event(motion)
	Input.flush_buffered_events()
	await await_idle_frame()
	assert_bool(view.has_cursor()).is_false()
	sheet.close()
