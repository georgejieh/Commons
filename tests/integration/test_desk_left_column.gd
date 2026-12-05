extends GdUnitTestSuite
## The left column keeps its pieces apart (ADR 0046): the seat, the Campaign leaflet, the
## brigade notice and the strip that says what the player is, at every text size on both
## windows, with the seat holding the landlord's placard.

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
	var table: TableScreen = _app.show_screen(ScreenId.TABLE, true)
	await await_idle_frame()
	table.skip_events()
	await await_idle_frame()
	await await_idle_frame()
	return table


## The table with a Campaign held, so its leaflet lies in the left column.
func _table_with_campaign() -> TableScreen:
	_app.controller.run_loop().state.inventory.consumables.assign(["mutual_aid"])
	var table: TableScreen = await _table()
	table.campaigns.refresh()
	for _frame: int in 3:
		await await_idle_frame()
	return table


## With a Campaign held, the left seat the landlord and the strip saying the most it
## does, nothing in the left column lies on another piece, at every text size on both
## windows, frame after frame.
func test_the_left_column_keeps_its_pieces_apart() -> void:
	Settings.set_value("reduced_motion", true)
	var was: Vector2i = get_tree().root.size
	for level: int in TextSize.count():
		Settings.set_value(TextSize.SETTING, level)
		for screen: Vector2i in ClipCheck.SIZES:
			get_tree().root.size = screen
			var table: TableScreen = await _table_with_campaign()
			table.seats[Seats.LEFT].set_role(true, false)
			var you: Label = table.you
			you.text = TableWorstCase.widest(you, TableWorstCase.texts_of("table.you."))
			for _frame: int in 10:
				await await_idle_frame()
			var pieces: Dictionary[String, Rect2] = {
				"seat": table.seats[Seats.LEFT].get_global_rect(),
				"leaflet": table.campaigns.tray.leaflet(0).get_global_rect(),
				"notice": table.dressing.notice_rect(),
				"strip": table.desk.you_strip.get_global_rect(),
			}
			var names: Array[String] = pieces.keys()
			for first: int in names.size():
				for second: int in range(first + 1, names.size()):
					var a: Rect2 = pieces[names[first]]
					var b: Rect2 = pieces[names[second]]
					var seen: String = (
						"size %d %s: %s %s on %s %s"
						% [level, screen, names[first], a, names[second], b]
					)
					var meet: bool = a.has_area() and b.has_area() and a.intersects(b)
					assert_bool(meet).override_failure_message(seen).is_false()
	get_tree().root.size = was
