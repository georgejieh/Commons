extends GdUnitTestSuite
## The black market's cards for the private plot are drawn as the table draws a card, at
## a card's proportions, over Buy tickets wider than they are, on both screens at every
## text size, never squashed to the ticket's width, the tickets hanging plainly apart.

const SEED: int = 4301
## The least room between two plot cards' tickets, cords included, in pixels.
const TAG_GAP: float = 12.0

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


func test_the_black_markets_plot_cards_keep_a_cards_proportions() -> void:
	var driver: ControllerScript = ControllerScript.new()
	driver.play_to(self, _app.controller, RunController.AWAIT_SET_OVER)
	_app.controller.finish_set()
	for level: int in TextSize.count():
		Settings.set_value(TextSize.SETTING, level)
		for screen_size: Vector2i in ClipCheck.SIZES:
			get_tree().root.size = screen_size
			var market: StoreScreen = _app.show_screen(ScreenId.BLACK_MARKET, true)
			await await_idle_frame()
			await await_idle_frame()
			var goods: MarketGoods = market.goods
			for slot: int in 2:
				var view: CardView = goods.card_view(slot)
				assert_object(view).is_not_null()
				var shown: Vector2 = view.get_global_rect().size
				(
					assert_float(shown.x / shown.y)
					. override_failure_message("level %d %s: %s" % [level, screen_size, shown])
					. is_equal_approx(SwapFit.CARD.x / SwapFit.CARD.y, 0.01)
				)
			var first: Rect2 = _drawn(goods.card_button(0))
			var second: Rect2 = _drawn(goods.card_button(1))
			(
				assert_float(second.position.x - first.end.x)
				. override_failure_message(
					"level %d %s: %s %s" % [level, screen_size, first, second]
				)
				. is_greater_equal(TAG_GAP)
			)


## A plot card's Buy ticket is explained in the page's slip, as every piece on the counter
## is, with the card's name over the stall's rule, and carries no tooltip of its own.
func test_a_plot_cards_ticket_is_explained_in_the_slip() -> void:
	var driver: ControllerScript = ControllerScript.new()
	driver.play_to(self, _app.controller, RunController.AWAIT_SET_OVER)
	_app.controller.finish_set()
	var market: StoreScreen = _app.show_screen(ScreenId.BLACK_MARKET, true)
	await await_idle_frame()
	var goods: MarketGoods = market.goods
	var buy: Button = goods.card_button(0)
	assert_str(buy.tooltip_text).is_empty()
	buy.focus_entered.emit()
	assert_object(market.slip.anchor()).is_same(buy)
	assert_str(market.slip.shown_rule()).is_equal(tr("market.plot.tip"))
	buy.focus_exited.emit()
	assert_str(market.slip.shown_rule()).is_empty()


## Where a ticket is drawn on the screen, its cord included.
func _drawn(ticket: Button) -> Rect2:
	var tag: RoomBox = ticket.get_theme_stylebox("normal")
	return tag.drawn_rect(ticket.get_global_rect())
