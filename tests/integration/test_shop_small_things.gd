extends GdUnitTestSuite
## Small pieces of the shop at every text size and both window sizes: the empty Cadre board
## text, the size of "Not now" on a held Campaign, spacing under the Campaigns head,
## alignment of the counter's papers, and the baseline of "None yet".

const SEED: int = 4242

var _app: App
var _was_size: Vector2i


func before_test() -> void:
	_was_size = get_tree().root.size
	AppKit.fresh_saves(self)
	_app = AppKit.make(self)
	_app.new_run(SEED)
	var driver: ControllerScript = ControllerScript.new()
	driver.play_to(self, _app.controller, RunController.AWAIT_SET_OVER)
	_app.controller.finish_set()
	_loop().state.coupons = 60
	_app.controller.reseal_book()


func after_test() -> void:
	Settings.set_value(TextSize.SETTING, 0)
	get_tree().root.size = _was_size
	Saves.run_service().delete()


func _loop() -> RunLoop:
	return _app.controller.run_loop()


func _open(screen_id: String) -> StoreScreen:
	var store: StoreScreen = _app.show_screen(screen_id, true)
	await await_idle_frame()
	await await_idle_frame()
	return store


func test_an_empty_board_says_what_goes_there() -> void:
	_loop().state.inventory.cadres.clear()
	var store: StoreScreen = await _open(ScreenId.STORE)
	var board: NoticeBoard = store.board
	assert_bool(board.shows_empty_line()).is_true()
	assert_str(board.empty_line).is_equal(tr("store.shelf.empty"))
	_loop().state.inventory.cadres.assign(["canteen"])
	store = await _open(ScreenId.STORE)
	board = store.board
	assert_bool(board.shows_empty_line()).is_false()


func test_the_pieces_read_at_every_size() -> void:
	# Neither Campaign can be used here, so each leaflet reads "Not now".
	_loop().state.inventory.consumables.assign(["mutual_aid", "overfulfillment"])
	for level: int in TextSize.count():
		Settings.set_value(TextSize.SETTING, level)
		for screen_size: Vector2i in ClipCheck.SIZES:
			get_tree().root.size = screen_size
			for screen_id: String in [ScreenId.STORE, ScreenId.BLACK_MARKET]:
				var store: StoreScreen = await _open(screen_id)
				var context: String = "%s %s text %d" % [screen_id, screen_size, level]
				_check_tray(store, context)
				_check_counter(store, context)
				_check_strip(store, context)


func _check_tray(store: StoreScreen, context: String) -> void:
	var stall: CampaignStall = store.campaign_stall
	var tray: CampaignTray = stall.tray
	var head: Label = tray.head_label
	var first_leaflet: CampaignLeaflet = tray.leaflet(0)
	var gap: float = first_leaflet.get_global_rect().position.y - head.get_global_rect().end.y
	assert_float(gap).override_failure_message(context + " head on leaflet").is_greater_equal(
		CampaignTray.HEAD_CLEAR - ClipCheck.SLACK
	)
	assert_bool(first_leaflet.says_not_now()).override_failure_message(context).is_true()
	var status: Label = first_leaflet.status
	assert_int(status.get_theme_font_size("font_size")).is_greater_equal(16)


func _check_counter(store: StoreScreen, context: String) -> void:
	var papers: Array[CounterPanel] = []
	var offers: Array[CounterPanel] = [
		store.campaign_stall.panel(0), store.reform_stall.panel(0), store.envelope_stall.panel(0)
	]
	for panel: CounterPanel in offers:
		if panel != null:
			papers.append(panel)
	assert_int(papers.size()).override_failure_message(context).is_greater_equal(2)
	var first_paper: Rect2 = papers[0].get_global_rect()
	for panel: CounterPanel in papers:
		var rect: Rect2 = panel.get_global_rect()
		(
			assert_bool(
				(
					absf(rect.position.y - first_paper.position.y) < ClipCheck.SLACK
					and absf(rect.size.y - first_paper.size.y) < ClipCheck.SLACK
				)
			)
			. override_failure_message("%s: %s against %s" % [context, rect, first_paper])
			. is_true()
		)


func _check_strip(store: StoreScreen, context: String) -> void:
	var stall: ReformStall = store.reform_stall
	var head: Label = stall.strip.heading
	var none_label: Label = stall.strip.none_line
	if not none_label.is_visible_in_tree():
		return
	var head_at: float = head.get_global_rect().position.y + _baseline(head)
	var none_at: float = none_label.get_global_rect().position.y + _baseline(none_label)
	assert_float(absf(head_at - none_at)).override_failure_message(context + " baseline").is_less(
		1.5
	)


## Baseline of a label's text relative to the label, for centred text below any top margin.
func _baseline(label: Label) -> float:
	var font: Font = label.get_theme_font("font")
	var px: int = label.get_theme_font_size("font_size")
	var top: float = label.get_theme_stylebox("normal").content_margin_top
	var bottom: float = label.get_theme_stylebox("normal").content_margin_bottom
	var room: float = label.size.y - maxf(top, 0.0) - maxf(bottom, 0.0)
	var ascent: float = font.get_ascent(px)
	return maxf(top, 0.0) + (room - ascent - font.get_descent(px)) / 2.0 + ascent
