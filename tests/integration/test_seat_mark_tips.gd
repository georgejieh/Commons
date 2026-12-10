extends GdUnitTestSuite
## The tips of a household's marks on its seat card (ADR 0048): each on the table's own
## slip, wrapped at the width every tip keeps (UiStyle.tip_width), standing under its card
## and off the rail, in the longest words of its kind, at every text size in both windows.

const SEED: int = 7731

var _app: App
var _was_size: Vector2i


func before_test() -> void:
	_was_size = get_tree().root.size
	AppKit.fresh_saves(self)
	_app = AppKit.make(self)
	_app.new_run(SEED, true)


func after_test() -> void:
	Settings.set_value(TextSize.SETTING, 0)
	get_tree().root.size = _was_size
	Saves.run_service().delete()


func _frames(count: int) -> void:
	for _frame: int in count:
		await await_idle_frame()


func _table() -> TableScreen:
	var table: TableScreen = _app.show_screen(ScreenId.TABLE, true)
	await _frames(3)
	table.skip_events()
	return table


## Each mark's tip, in the longest words of its kind, on the table's own slip as a Cadre's
## is: wrapped at the width every tip keeps, standing on the screen under its card, off the
## card it speaks for and off the rail over the desk, at every text size in both windows.
func test_each_marks_tip_wraps_on_the_tables_slip_under_its_card() -> void:
	var placer: TipPlacer = auto_free(TipPlacer.new())
	add_child(placer)
	assert_int(tr("seat.mark.starving").length()).is_greater(tr("seat.mark.hungry").length())
	for level: int in TextSize.count():
		for screen: Vector2i in ClipCheck.SIZES:
			Settings.set_value(TextSize.SETTING, level)
			get_tree().root.size = screen
			var table: TableScreen = await _table()
			TableWorstCase.fill(_app, table, {})
			var checked: int = 0
			for watch: VillagerStates.Watch in [
				VillagerStates.Watch.WATCHED, VillagerStates.Watch.MARKED
			]:
				for seat: int in table.seats:
					var panel: SeatPanel = table.seats[seat]
					panel.marks.show_marks(VillagerStates.Hunger.STARVING, watch, false)
					await _frames(2)
					for mark: SlipTip in [panel.marks.ration, panel.marks.slip, panel.marks.stamp]:
						if mark.is_visible_in_tree():
							var where: String = "size %d %s seat %d" % [level, screen, seat]
							_check_tip(placer, panel, mark, "%s %s" % [where, mark.tooltip_text])
							checked += 1
			assert_int(checked).is_equal(8)


func _check_tip(placer: TipPlacer, panel: SeatPanel, mark: SlipTip, where: String) -> void:
	var tip: Control = mark.tip()
	assert_object(tip).override_failure_message(where).is_not_null()
	var popup: PopupPanel = PopupPanel.new()
	popup.theme_type_variation = TipPlacer.VARIATION
	popup.add_child(tip)
	mark.add_child(popup)
	var wide: float = tip.get_combined_minimum_size().x
	(
		assert_float(wide)
		. override_failure_message("%s: the tip runs %d px wide" % [where, wide])
		. is_less_equal(Keywords.slip_width() + 1.0)
	)
	popup.size = Vector2i(tip.get_combined_minimum_size().ceil()) + Vector2i(16, 16)
	placer.settle(popup)
	var rect: Rect2 = Rect2(Vector2(popup.position), Vector2(popup.size))
	var screen: Rect2 = get_tree().root.get_visible_rect()
	var card: Rect2 = panel.card.get_global_rect()
	(
		assert_bool(screen.encloses(rect))
		. override_failure_message("%s: tip %s off the screen" % [where, rect])
		. is_true()
	)
	(
		assert_bool(rect.grow(-ClipCheck.SLACK).intersects(card))
		. override_failure_message("%s: tip %s on its card %s" % [where, rect, card])
		. is_false()
	)
	(
		assert_float(rect.position.y)
		. override_failure_message("%s: tip %s on the rail" % [where, rect])
		. is_greater_equal(TableDesk.DESK.glass.position.y)
	)
	popup.queue_free()
