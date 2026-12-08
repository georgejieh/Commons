extends GdUnitTestSuite
## The state store with the fullest board the game allows, staged as the walk's
## store_room_full frame is (FullStore), at every text size on both windows (fix 14). What
## stands on the counter ends at the doorway's jamb: the fourteenth render's envelope
## reached 1802 and its easel 1812 at Largest, the jamb at about 1755, because the row's
## least width ran past the room the column gave it. Every cubbyhole's group stands
## centred between its posts by paint.

const SEED: int = 4242

var _app: App
var _was_size: Vector2i


func before_test() -> void:
	_was_size = get_tree().root.size
	AppKit.fresh_saves(self)
	Settings.set_value("reduced_motion", true)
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


## The full store at a text size on a window, once it is at rest.
func _open(level: int, screen: Vector2i) -> StoreScreen:
	Settings.set_value(TextSize.SETTING, level)
	get_tree().root.size = screen
	FullStore.stage(_app)
	var store: StoreScreen = _app.show_screen(ScreenId.STORE, true)
	var laid: Callable = func() -> Array[Rect2]:
		var rects: Array[Rect2] = []
		for block: Control in store.blocks().values():
			rects.append(block.get_global_rect())
		return rects
	await TestWait.still(self, laid, "the store at rest")
	await await_idle_frame()
	return store


## Every paper on the counter and its stand or easel end at or left of the doorway's
## jamb, the cork ends clear of the first stand, and the cork's things keep
## NoticeBoard.LEAST_GAP between them, none over the next.
func test_the_counter_ends_at_the_jamb_with_a_full_board() -> void:
	for level: int in TextSize.count():
		for screen: Vector2i in ClipCheck.SIZES:
			var store: StoreScreen = await _open(level, screen)
			var where: String = "text %d %s" % [level, screen]
			var jamb: float = RoomBackdrop.doorway(store.size).position.x
			var first: float = INF
			for node: Node in get_tree().get_nodes_in_group(CounterPanel.ROW):
				var panel: CounterPanel = node as CounterPanel
				if not (panel.is_visible_in_tree() and store.is_ancestor_of(panel)):
					continue
				var paint: Rect2 = FullStore.counter_paint(panel)
				first = minf(first, paint.position.x)
				(
					assert_float(paint.end.x)
					. override_failure_message(
						"%s: paint to %.1f, the jamb at %.1f" % [where, paint.end.x, jamb]
					)
					. is_less_equal(jamb)
				)
			var cork: Rect2 = store.blocks()["board"].get_global_rect()
			(
				assert_float(cork.end.x)
				. override_failure_message(
					"%s: cork to %.1f, a stand at %.1f" % [where, cork.end.x, first]
				)
				. is_less_equal(first)
			)
			var things: Array[Rect2] = []
			for card: Control in store.board.cards:
				things.append(card.get_global_rect())
			var tray: CampaignTray = store.campaign_stall.tray
			for slot: int in tray.campaign_count():
				things.append(tray.leaflet(slot).get_global_rect())
			for index: int in range(1, things.size()):
				var gap: float = things[index].position.x - things[index - 1].end.x
				(
					assert_float(gap)
					. override_failure_message(
						(
							"%s: %.1f between %s and %s"
							% [where, gap, things[index - 1], things[index]]
						)
					)
					. is_greater_equal(NoticeBoard.LEAST_GAP - 0.5)
				)


## Every cubbyhole's group stands centred between its posts by paint (ShelfCheck), the
## cards for the deck and their tags as one group.
func test_the_shelf_stands_centred_between_its_posts() -> void:
	for level: int in TextSize.count():
		for screen: Vector2i in ClipCheck.SIZES:
			var store: StoreScreen = await _open(level, screen)
			ShelfCheck.check(self, store, "text %d %s" % [level, screen])
