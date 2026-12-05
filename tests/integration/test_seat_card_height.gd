extends GdUnitTestSuite
## A seat's card is as tall as what it holds (ADR 0046): with or without the landlord's
## placard, with or without "Last card", at every text size on both windows, it settles at
## once, grows by no more than the placard's overflow and 40 px, and leaves no blank band
## between its last row and its red rule wider than its own foot padding allows.

## The most a card may grow for the placard.
const MOST_GROWN: float = 40.0
## The widest blank band between a card's last row and its rule: the card's own foot
## padding at Standard is 14 px, so 2 px over it.
const MOST_BLANK: float = 16.0

var _app: App
var _was_size: Vector2i


func before_test() -> void:
	_was_size = get_tree().root.size
	AppKit.fresh_saves(self)
	Settings.set_value("reduced_motion", true)
	_app = AppKit.make(self)
	_app.new_run(3)


func after_test() -> void:
	Settings.set_value(TextSize.SETTING, 0)
	Settings.set_value("reduced_motion", false)
	get_tree().root.size = _was_size
	Saves.run_service().delete()


func _frames(count: int) -> void:
	for _frame: int in count:
		await await_idle_frame()


## The foot of the card's last row: the placard's foot while it hangs, else the foot of
## its lowest line of words.
func _last_row(panel: SeatPanel) -> float:
	var lowest: float = 0.0
	for found: Node in panel.card.find_children("*", "Label", true, false):
		var label: Label = found as Label
		if label.is_visible_in_tree() and label.modulate.a > 0.01 and not label.text.is_empty():
			lowest = maxf(lowest, label.get_global_rect().end.y)
	if panel.placard.modulate.a > 0.5:
		lowest = maxf(lowest, panel.placard.get_global_rect().end.y)
	return lowest


func test_a_seat_card_is_as_tall_as_what_it_holds() -> void:
	for level: int in TextSize.count():
		for screen: Vector2i in ClipCheck.SIZES:
			Settings.set_value(TextSize.SETTING, level)
			get_tree().root.size = screen
			var table: TableScreen = _app.show_screen(ScreenId.TABLE, true)
			await _frames(3)
			table.skip_events()
			for seat: int in table.seats:
				var panel: SeatPanel = table.seats[seat]
				for count: int in [17, 1]:
					panel.set_role(false, false)
					panel.set_count(count)
					await _frames(3)
					var bare: float = panel.card.size.y
					var where: String = "size %d %s seat %d count %d" % [level, screen, seat, count]
					_check_band(panel, where + " bare")
					panel.set_role(true, false)
					await _frames(3)
					var settled: float = panel.card.size.y
					await _frames(10)
					assert_float(panel.card.size.y).override_failure_message(where).is_equal(
						settled
					)
					var grown: float = settled - bare
					assert_float(grown).override_failure_message(where).is_less_equal(MOST_GROWN)
					_check_band(panel, where + " placard")


func _check_band(panel: SeatPanel, where: String) -> void:
	var rule: float = panel.card.get_global_rect().end.y - TableDesk.DESK.card_rule.w
	var blank: float = rule - _last_row(panel)
	(
		assert_float(blank)
		. override_failure_message("%s: %.1f px blank" % [where, blank])
		. is_less_equal(MOST_BLANK)
	)
