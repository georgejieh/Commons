extends GdUnitTestSuite
## The deck sheet's group names stand clear of every card (ADR 0041): read-only and
## choosing for an exchange, with the card coming in beside the heading, at both screens
## and every text size, no card covers a rank's name, a joker's or the plot's, nor does a
## picked card where it lifts. The slip that names a card's marks keeps off the sheet's own
## words, which it does not explain.

const SEED: int = 4242

static var _save_path: String = TestFolder.of("test_deck_board_names") + "run.json"

var _app: App
var _was_size: Vector2i


func before_test() -> void:
	_was_size = get_tree().root.size
	Settings.set_value("reduced_motion", true)
	Saves.use_run_path(_save_path)
	Saves.run_service().delete()
	_app = AppKit.make(self)
	_app.new_run(SEED)
	var driver: ControllerScript = ControllerScript.new()
	driver.play_to(self, _app.controller, RunController.AWAIT_SET_OVER)
	_app.controller.finish_set()


func after_test() -> void:
	Settings.set_value(TextSize.SETTING, 0)
	Settings.set_value("reduced_motion", false)
	get_tree().root.size = _was_size
	Saves.run_service().delete()


func test_no_card_covers_a_group_name() -> void:
	for level: int in TextSize.count():
		Settings.set_value(TextSize.SETTING, level)
		for screen_size: Vector2i in ClipCheck.SIZES:
			get_tree().root.size = screen_size
			for choosing: bool in [false, true]:
				var store: StoreScreen = _app.show_screen(ScreenId.STORE, true)
				await await_idle_frame()
				var sheet: DeckSheet = store.deck
				if choosing:
					var card: CardInstance = _app.controller.store.deck_stall().card(0)
					var refuse: Callable = func(_out: int) -> String: return ""
					var act: Callable = func(_out: int) -> int: return RunController.OK
					sheet.open_choice(ExchangeChoice.new(card, "", refuse, act))
				else:
					sheet.open_deck()
				await await_idle_frame()
				await await_idle_frame()
				var where: String = "text %d %s choosing %s" % [level, screen_size, choosing]
				_check(sheet.board(), where)
				if choosing:
					var board: DeckBoard = sheet.board()
					board.press(board.card_ids()[0])
					await await_idle_frame()
					assert_int(board.picked).is_equal(board.card_ids()[0])
					_check(board, where + " with a card picked")
				sheet.close()


## Every fourth card pointed at on the read-only sheet, at both screens and every size.
func test_a_cards_slip_keeps_off_the_sheets_words() -> void:
	for level: int in TextSize.count():
		Settings.set_value(TextSize.SETTING, level)
		for screen_size: Vector2i in ClipCheck.SIZES:
			get_tree().root.size = screen_size
			var store: StoreScreen = _app.show_screen(ScreenId.STORE, true)
			await await_idle_frame()
			var sheet: DeckSheet = store.deck
			sheet.open_deck()
			await await_idle_frame()
			await await_idle_frame()
			var ids: Array[int] = sheet.board().card_ids()
			for index: int in range(0, ids.size(), 4):
				sheet.board().point_at(ids[index])
				await await_idle_frame()
				await await_idle_frame()
				var card: String = CardName.of(sheet.board().card_of(ids[index]))
				_check_words(sheet, "text %d %s %s" % [level, screen_size, card])
			sheet.close()


func _check_words(sheet: DeckSheet, where: String) -> void:
	var slip: Rect2 = sheet.slip().get_global_rect().grow(-ClipCheck.SLACK)
	assert_bool(sheet.slip().visible).override_failure_message(where).is_true()
	for node: Node in sheet.paper().find_children("*", "Label", true, false):
		var label: Label = node as Label
		if sheet.board().is_ancestor_of(label) or not label.is_visible_in_tree():
			continue
		if label.text.is_empty():
			continue
		var words: Rect2 = label.get_global_rect()
		(
			assert_bool(slip.intersects(words))
			. override_failure_message("%s: %s over '%s' %s" % [where, slip, label.text, words])
			. is_false()
		)


func _check(board: DeckBoard, where: String) -> void:
	var names: Array[Control] = []
	for node: Node in board.get_children():
		if node is Label and node.is_in_group(SlipPlacer.KEEP_CLEAR):
			names.append(node as Control)
	assert_int(names.size()).is_greater(0)
	for card_id: int in board.card_ids():
		var card: Rect2 = EnvelopeOverlay.shown_rect(board.view_of(card_id)).grow(-ClipCheck.SLACK)
		for shown: Control in names:
			var label: Label = shown as Label
			(
				assert_bool(card.intersects(shown.get_global_rect()))
				. override_failure_message(
					(
						"%s: %s %s covers %s %s"
						% [
							where,
							CardName.of(board.card_of(card_id)),
							card,
							label.text,
							shown.get_global_rect()
						]
					)
				)
				. is_false()
			)
