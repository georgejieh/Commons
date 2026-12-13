extends GdUnitTestSuite
## The store as a room: what is painted lines up with the layout at both window shapes (the
## board and goods on the counter's top, frames on the shelf, the door in the doorway). Each
## item shows its open state while hovered or focused and its rest state after, and a spent
## label while off. The page is left by the door once however it is pressed, and "No flashes"
## and reduced motion cut straight across. A place with no Cadre is bare wall.

const SEED: int = 4242
## Least gap between the door's notice and the screen's right edge, in pixels.
const NOTICE_EDGE: float = 12.0

const REFORMS: Array[String] = [
	"supply_cooperative",
	"work_point_reform",
	"enlarged_committee",
	"grain_reserve",
	"couriers_bag",
	"unplanned_economy",
]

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
	_coupons(60)


func after_test() -> void:
	Settings.set_value(TextSize.SETTING, 0)
	Settings.set_value("reduced_motion", false)
	Settings.set_value(DreadLayers.NO_FLASH_SETTING, false)
	ArtStages.stage_override = -1
	get_tree().root.size = _was_size
	Saves.run_service().delete()


func _coupons(count: int) -> void:
	_app.controller.run_loop().state.coupons = count
	_app.controller.reseal_book()


func _open(screen_id: String = ScreenId.STORE) -> StoreScreen:
	var store: StoreScreen = _app.show_screen(screen_id, true)
	await await_idle_frame()
	await await_idle_frame()
	return store


func test_what_stands_in_the_room_lines_up_with_the_painting() -> void:
	for level: int in TextSize.count():
		Settings.set_value(TextSize.SETTING, level)
		for screen_size: Vector2i in ClipCheck.SIZES:
			get_tree().root.size = screen_size
			for screen_id: String in [ScreenId.STORE, ScreenId.BLACK_MARKET]:
				var store: StoreScreen = await _open(screen_id)
				_check_lines(store, "%s %s text %d" % [screen_id, screen_size, level])


func _check_lines(store: StoreScreen, context: String) -> void:
	var screen: Vector2 = store.size
	var counter: Vector2 = RoomBackdrop.counter(screen)
	var blocks: Dictionary[String, Control] = store.blocks()
	for standing: String in ["board", "shelf"]:
		var foot: float = blocks[standing].get_global_rect().end.y
		assert_float(foot).override_failure_message(context + " " + standing).is_between(
			counter.x, counter.y
		)
	var end: float = blocks["shelf"].get_global_rect().end.x
	assert_float(end).override_failure_message(context + " counter end").is_less_equal(
		RoomBackdrop.doorway(screen).position.x
	)
	var frames: float = blocks["counter"].get_global_rect().end.y
	var plank: float = blocks["buttons"].get_global_rect().position.y
	assert_float(frames).override_failure_message(context + " frames").is_equal_approx(plank, 1.0)
	var door: RoomDoor = store.shelf.door
	var doorway: Rect2 = RoomBackdrop.doorway(screen)
	(
		assert_vector(door.doorway_on_screen().position)
		. override_failure_message(context)
		. is_equal_approx(doorway.position, Vector2.ONE)
	)
	assert_vector(door.doorway_on_screen().size).override_failure_message(context).is_equal_approx(
		doorway.size, Vector2.ONE
	)
	var notice: Rect2 = door.notice_on_screen()
	(
		assert_bool(door.get_global_rect().grow(1.0).encloses(notice))
		. override_failure_message(context)
		. is_true()
	)
	(
		assert_bool(doorway.grow(8.0).encloses(notice))
		. override_failure_message(context + " notice")
		. is_true()
	)
	(
		assert_float(screen.x - notice.end.x)
		. override_failure_message(context + " notice at the edge")
		. is_greater_equal(NOTICE_EDGE)
	)


## The notice, its edge and its words are drawn over the door's leaf and the leaf's edge.
func test_the_notice_is_over_the_leafs_edge() -> void:
	var store: StoreScreen = await _open()
	var door: RoomDoor = store.shelf.door
	assert_int(door.leaf_layer.get_index()).is_less(door.notice_layer.get_index())
	for layer: Control in [door.leaf_layer, door.notice_layer]:
		# Both under the button's own words, which the engine draws with the button.
		assert_bool(layer.show_behind_parent).is_true()
		assert_int(layer.z_index).is_equal(0)


## The rail's first line is at one height whatever hangs from it, right of the booklet, and a
## second line hangs under it.
func test_the_rail_stays_where_it_is_whatever_hangs_from_it() -> void:
	for level: int in TextSize.count():
		Settings.set_value(TextSize.SETTING, level)
		for screen_id: String in [ScreenId.STORE, ScreenId.BLACK_MARKET]:
			var context: String = "%s text %d" % [screen_id, level]
			_hold([])
			var bare: StoreScreen = await _open(screen_id)
			var first: Rect2 = bare.reform_stall.strip.get_global_rect()
			_hold(REFORMS)
			var full: StoreScreen = await _open(screen_id)
			var second: Rect2 = full.reform_stall.strip.get_global_rect()
			assert_float(second.position.y).override_failure_message(context).is_equal_approx(
				first.position.y, 0.5
			)
			var booklet: Rect2 = full.blocks()["coupons"].get_global_rect()
			var end: float = second.position.x - ReformStrip.RAIL_END
			assert_float(end).override_failure_message(context + " booklet").is_greater(
				booklet.end.x
			)


func _hold(reforms: Array[String]) -> void:
	var state: RunState = _app.controller.run_loop().state
	state.reforms.assign(reforms)
	_app.controller.reseal_book()


## The Directives keep their column whatever the counter holds, and a place with no Cadre is
## bare wall that nothing lands on: when sold, it says so on a slip.
func test_the_side_keeps_its_column_and_empty_places_are_bare_wall() -> void:
	var loop: RunLoop = _app.controller.run_loop()
	var stock: Array[String] = loop.visit.shop.stock().duplicate()
	var store: StoreScreen = await _open()
	var column: float = store.directives.get_global_rect().position.x
	var two: Array[String] = stock.slice(0, 2)
	loop.visit.shop.stock_with(two, loop.visit.shop.directive_stock())
	store = await _open()
	_check_places(store, [false, false, true], column)
	var sold: Array[String] = ["", stock[1]]
	loop.visit.shop.stock_with(sold, loop.visit.shop.directive_stock())
	store = await _open()
	_check_places(store, [true, false, true], column)
	var place: EmptyPlace = store.cadres.row.get_child(0)
	assert_str(place.word.text).is_equal(tr("store.sold"))
	assert_object((store.cadres.row.get_child(2) as EmptyPlace).word).is_null()
	assert_object(store.tutorial_target("buy")).is_same(store.cadres.row.get_child(1))
	var no_cadres: Array[String] = []
	loop.visit.market.stock_with(no_cadres, loop.visit.market.directive_stock())
	var market: StoreScreen = await _open(ScreenId.BLACK_MARKET)
	assert_int(market.cadres.row.get_child_count()).is_equal(CadreCounter.PLACES)
	assert_object(market.cadres.first_card()).is_null()
	assert_bool(_shows(market.cadres.row, tr("market.empty"))).is_true()


func _check_places(store: StoreScreen, bare: Array[bool], column: float) -> void:
	assert_int(store.cadres.row.get_child_count()).is_equal(CadreCounter.PLACES)
	for index: int in bare.size():
		var place: Control = store.cadres.row.get_child(index)
		assert_bool(place is EmptyPlace).override_failure_message(str(index)).is_equal(bare[index])
		if bare[index]:
			assert_int(place.focus_mode).is_equal(Control.FOCUS_NONE)
			assert_array(place.find_children("*", "Button", true, false)).is_empty()
	assert_float(store.directives.get_global_rect().position.x).is_equal_approx(column, 0.5)


func _shows(root: Node, words: String) -> bool:
	for label: Node in root.find_children("*", "Label", true, false):
		if (label as Label).text == words:
			return true
	return false


## The painting is as wide as the screen, with its foot and head at the screen's foot and
## head, and only the bare wall gives: the counter is as tall at both shapes.
func test_a_taller_screen_has_more_wall_and_no_more_counter() -> void:
	var wide_screen: Vector2 = Vector2(1920, 1080)
	var tall: Vector2 = Vector2(1920, 1200)
	var painting: Vector2 = ScreenKit.ART.store.get_size()
	var foot: Vector2 = Vector2(painting.x, painting.y)
	for screen: Vector2 in [wide_screen, tall]:
		assert_vector(RoomBackdrop.on_screen(Vector2.ZERO, screen, painting)).is_equal(Vector2.ZERO)
		assert_vector(RoomBackdrop.on_screen(foot, screen, painting)).is_equal_approx(
			screen, Vector2.ONE
		)
	var counter: Vector2 = RoomBackdrop.counter(wide_screen)
	var lower: Vector2 = RoomBackdrop.counter(tall)
	assert_float(wide_screen.y - counter.x).is_equal_approx(tall.y - lower.x, 0.1)
	assert_float(wide_screen.y - counter.y).is_equal_approx(tall.y - lower.y, 0.1)
	assert_float(RoomBackdrop.doorway(wide_screen).position.y).is_equal_approx(
		RoomBackdrop.doorway(tall).position.y, 0.1
	)
	assert_float(RoomBackdrop.doorway(tall).size.y).is_equal_approx(
		RoomBackdrop.doorway(wide_screen).size.y + 120.0, 0.1
	)


func test_each_thing_opens_to_the_hand_and_the_focus_and_comes_back() -> void:
	Settings.set_value("reduced_motion", true)
	var store: StoreScreen = await _open()
	var shelf: StoreShelf = store.shelf
	var elsewhere: Control = (
		store.cadres.row.get_child(0).find_children("*", "Button", true, false)[0]
	)
	for prop: PropButton in [shelf.curtain, shelf.deck, store.desk_stall.ticket]:
		assert_bool(prop.shows_open()).override_failure_message(prop.text).is_false()
		prop.mouse_entered.emit()
		assert_float(prop.openness()).override_failure_message(prop.text).is_equal(1.0)
		prop.mouse_exited.emit()
		assert_float(prop.openness()).override_failure_message(prop.text).is_equal(0.0)
		prop.grab_focus()
		assert_float(prop.openness()).override_failure_message(prop.text).is_equal(1.0)
		elsewhere.grab_focus()
		assert_float(prop.openness()).override_failure_message(prop.text).is_equal(0.0)
	var door: RoomDoor = shelf.door
	assert_float(door.openness()).is_equal(0.0)
	door.mouse_entered.emit()
	assert_float(door.openness()).is_equal(1.0)
	door.mouse_exited.emit()
	assert_float(door.openness()).is_equal(0.0)
	door.grab_focus()
	assert_float(door.openness()).is_equal(1.0)


## A frame tips toward the hand and lies back; a clipboard swings on its nail and comes to
## rest upright; neither moves under reduced motion.
func test_a_frame_tips_and_a_clipboard_swings_and_both_come_to_rest() -> void:
	var store: StoreScreen = await _open()
	var frame: Control = store.cadres.row.get_child(0)
	var board: Control = store.directives.find_children("*", "PanelContainer", false, false)[0]
	frame.mouse_entered.emit()
	board.mouse_entered.emit()
	var tipped: Callable = func() -> bool:
		return is_equal_approx(frame.scale.x, RoomKit.ROOM.tip_scale)
	await TestWait.until(self, tipped, "the frame to tip")
	var swung: Callable = func() -> bool: return absf(board.rotation) > 0.0
	await TestWait.until(self, swung, "the clipboard to swing")
	frame.mouse_exited.emit()
	var rested: Callable = func() -> bool:
		return is_equal_approx(frame.scale.x, 1.0) and is_zero_approx(board.rotation)
	await TestWait.until(self, rested, "both to come to rest")
	Settings.set_value("reduced_motion", true)
	frame.mouse_entered.emit()
	board.mouse_entered.emit()
	await await_idle_frame()
	await await_idle_frame()
	assert_float(frame.scale.x).is_equal(1.0)
	assert_float(board.rotation).is_equal(0.0)


func test_the_bell_goes_down_only_while_it_is_pressed() -> void:
	Settings.set_value("reduced_motion", true)
	var store: StoreScreen = await _open()
	var bell: PropButton = store.shelf.reroll
	bell.mouse_entered.emit()
	bell.grab_focus()
	assert_float(bell.openness()).is_equal(0.0)
	bell.button_down.emit()
	assert_float(bell.openness()).is_equal(1.0)
	bell.button_up.emit()
	assert_float(bell.openness()).is_equal(0.0)


func test_a_thing_that_is_off_shows_a_spent_label_and_stays_shut() -> void:
	Settings.set_value("reduced_motion", true)
	_coupons(0)
	var store: StoreScreen = await _open()
	for prop: PropButton in [store.shelf.reroll, store.desk_stall.ticket]:
		assert_bool(prop.shows_spent()).override_failure_message(prop.text).is_true()
		await TestInput.point_at(self, prop)
		assert_float(prop.openness()).override_failure_message(prop.text).is_equal(0.0)
	assert_bool(store.shelf.deck.shows_spent()).is_false()
	var buy: Button = store.cadres.row.get_child(0).find_children("*", "Button", true, false)[0]
	assert_bool(buy.disabled).is_true()
	(
		assert_bool((buy.get_theme_stylebox("disabled") as RoomBox).shows(RoomParts.TAG_SPENT))
		. is_true()
	)
	assert_bool((buy.get_theme_stylebox("normal") as RoomBox).shows(RoomParts.TAG)).is_true()


## An item that goes off while the page is open shows its spent label at once and shuts even
## with focus; when back on, it shows its own label and opens again.
func test_a_thing_that_goes_off_on_the_open_page_shows_it_at_once() -> void:
	Settings.set_value("reduced_motion", true)
	var store: StoreScreen = await _open()
	var pad: PropButton = store.desk_stall.ticket
	pad.grab_focus()
	assert_float(pad.openness()).is_equal(1.0)
	for off: bool in [true, false]:
		_coupons(0 if off else 60)
		store.refresh()
		var drawn: Callable = func() -> bool: return pad.shows_spent() == off
		await TestWait.until(self, drawn, "the pad's label to show it is %s" % off)
		assert_bool(store.shelf.reroll.shows_spent()).is_equal(off)
		assert_float(pad.openness()).is_equal(0.0 if off else 1.0)


func test_the_door_is_the_way_on_and_takes_the_focus_first() -> void:
	var store: StoreScreen = await _open()
	assert_object(get_viewport().gui_get_focus_owner()).is_same(store.shelf.door)
	assert_str(store.shelf.door.text).is_equal(tr("store.leave"))
	assert_bool(store.shelf.door.shows_open()).is_true()


func test_the_run_leaves_on_the_press_and_the_page_leaves_once() -> void:
	var store: StoreScreen = await _open()
	var served: Array[Node] = []
	_app.get_node("Screens").child_entered_tree.connect(
		func(screen: Node) -> void: served.append(screen)
	)
	store.shelf.door.pressed.emit()
	assert_int(_app.controller.awaiting()).is_not_equal(RunController.AWAIT_STORE)
	assert_str(_app.switcher.current_id()).is_equal(ScreenId.STORE)
	store.shelf.door.pressed.emit()
	var left: Callable = func() -> bool: return _app.switcher.current_id() == ScreenId.SET_INTRO
	await TestWait.until(self, left, "the Set intro")
	await await_idle_frame()
	assert_int(served.size()).is_equal(1)


func test_a_press_while_leaving_ends_it_at_once() -> void:
	var store: StoreScreen = await _open()
	store.shelf.door.pressed.emit()
	assert_str(_app.switcher.current_id()).is_equal(ScreenId.STORE)
	await TestInput.tap_key(self, KEY_SPACE)
	assert_str(_app.switcher.current_id()).is_equal(ScreenId.SET_INTRO)


func test_no_flashes_and_reduced_motion_cut_straight_across() -> void:
	for setting: String in [DreadLayers.NO_FLASH_SETTING, "reduced_motion"]:
		Settings.set_value(setting, true)
		var store: StoreScreen = await _open()
		store.shelf.curtain.pressed.emit()
		(
			assert_str(_app.switcher.current_id())
			. override_failure_message(setting + " curtain")
			. is_equal(ScreenId.BLACK_MARKET)
		)
		assert_array(store.find_children("*", "RoomLeaving", true, false)).is_empty()
		Settings.set_value(setting, false)
	Settings.set_value(DreadLayers.NO_FLASH_SETTING, true)
	var last: StoreScreen = await _open()
	last.shelf.door.pressed.emit()
	assert_str(_app.switcher.current_id()).is_equal(ScreenId.SET_INTRO)


## One leaf falls for a purchase, whatever it cost, and none for a sale or under reduced
## motion.
func test_one_coupon_leaf_falls_for_each_purchase() -> void:
	var store: StoreScreen = await _open()
	var booklet: CouponBooklet = store.blocks()["coupons"]
	assert_int(booklet.leaves_falling()).is_equal(0)
	var buy: Button = store.cadres.row.get_child(0).find_children("*", "Button", true, false)[0]
	buy.pressed.emit()
	await await_idle_frame()
	assert_int(booklet.leaves_falling()).is_equal(1)
	var fallen: Callable = func() -> bool: return booklet.leaves_falling() == 0
	await TestWait.until(self, fallen, "the leaf to fall")
	Settings.set_value("reduced_motion", true)
	store.shelf.reroll.pressed.emit()
	await await_idle_frame()
	assert_int(booklet.leaves_falling()).is_equal(0)
