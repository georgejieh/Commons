extends GdUnitTestSuite
## The strip showing the player's role hides while a card of the hand is chosen and returns
## when none is: at once under reduced motion, else by the end of the selection animation.
## While hidden, no raised card and no tick of a 17 or 20 card hand meets any shown piece of
## the left column, at every text size in both windows.

var _app: App


func before_test() -> void:
	AppKit.fresh_saves(self)
	_app = AppKit.make(self)
	_app.new_run(3)


func after_test() -> void:
	Settings.set_value(TextSize.SETTING, 0)
	Settings.set_value("reduced_motion", false)
	Saves.run_service().delete()


func _table() -> TableScreen:
	_app.controller.run_loop().state.inventory.consumables.assign(["mutual_aid"])
	var table: TableScreen = _app.show_screen(ScreenId.TABLE, true)
	await await_idle_frame()
	table.skip_events()
	table.campaigns.refresh()
	for _frame: int in 3:
		await await_idle_frame()
	return table


func _first_id() -> int:
	return _app.hand.cards()[0].id()


func test_a_chosen_card_stands_the_strip_down_at_once_under_reduced_motion() -> void:
	Settings.set_value("reduced_motion", true)
	var table: TableScreen = await _table()
	var strip: Control = table.desk.you_strip
	assert_bool(strip.visible).is_true()
	_app.hand.select_only([_first_id()] as Array[int])
	assert_bool(strip.visible).is_false()
	_app.hand.clear()
	assert_bool(strip.visible).is_true()
	assert_float(strip.modulate.a).is_equal(1.0)


func test_a_chosen_card_stands_the_strip_down_by_the_choosings_pace() -> void:
	Settings.set_value("reduced_motion", false)
	var table: TableScreen = await _table()
	var strip: Control = table.desk.you_strip
	var rest: float = strip.position.y
	_app.hand.select_only([_first_id()] as Array[int])
	# While leaving, it still shows and takes no click.
	assert_bool(strip.visible).is_true()
	assert_int(strip.mouse_filter).is_equal(Control.MOUSE_FILTER_IGNORE)
	var gone: Callable = func() -> bool: return not strip.visible
	await TestWait.until(self, gone, "the strip to stand down")
	assert_bool(strip.visible).is_false()
	assert_float(strip.position.y).is_equal_approx(rest + TableDesk.DESK.you_stand_down, 0.01)
	_app.hand.clear()
	assert_bool(strip.visible).is_true()
	var back: Callable = func() -> bool:
		return is_equal_approx(strip.modulate.a, 1.0) and absf(strip.position.y - rest) < 0.01
	await TestWait.until(self, back, "the strip to come back")
	assert_float(strip.modulate.a).is_equal_approx(1.0, 0.001)
	assert_float(strip.position.y).is_equal_approx(rest, 0.01)


func test_no_raised_card_or_tick_meets_the_left_column() -> void:
	Settings.set_value("reduced_motion", true)
	var previous_size: Vector2i = get_tree().root.size
	var rise: float = HandView.LIFT + HandView.ARMED_LIFT + CardView.CURSOR_LIFT
	for level: int in TextSize.count():
		Settings.set_value(TextSize.SETTING, level)
		for screen: Vector2i in ClipCheck.SIZES:
			get_tree().root.size = screen
			var table: TableScreen = await _table()
			_app.hand.select_only([_first_id()] as Array[int])
			await await_idle_frame()
			var pieces: Array[Rect2] = _left_column(table)
			var card: CardView = table.hand_view.views()[0]
			card.tick.visible = true
			for count: int in [17, TableWorstCase.MOST_CARDS]:
				for index: int in count:
					var slot: Vector3 = HandView.fan_slot(index, count, table.hand_view.size.x)
					card.position = Vector2(slot.x - card.size.x / 2.0, slot.y - rise)
					card.rotation = slot.z
					var raised: Array[Rect2] = [
						TableWorstCase.drawn(card), TableWorstCase.drawn(card.tick)
					]
					for drawn: Rect2 in raised:
						for piece: Rect2 in pieces:
							var message: String = (
								"size %d %s card %d of %d: %s on %s"
								% [level, screen, index, count, drawn, piece]
							)
							var meet: bool = piece.has_area() and drawn.intersects(piece)
							assert_bool(meet).override_failure_message(message).is_false()
			_app.hand.clear()
	get_tree().root.size = previous_size


## Each piece of the left column that shows.
func _left_column(table: TableScreen) -> Array[Rect2]:
	var boxes: Array[Rect2] = [
		table.seats[Seats.LEFT].get_global_rect(), table.dressing.notice_rect()
	]
	var tray: CampaignTray = table.campaigns.tray
	for slot: int in tray.campaign_count():
		boxes.append(tray.leaflet(slot).get_global_rect())
	var strip: Control = table.desk.you_strip
	if strip.is_visible_in_tree():
		boxes.append(strip.get_global_rect())
	return boxes
