extends GdUnitTestSuite
## The store is a room (ADR 0044). What stands in the painting lines up with it at both
## window shapes: the board and what is for sale stand on the counter's top, the frames on
## the shelf, the door in the doorway. Each thing shows its open state while the hand or
## the focus is on it and its rest state after, and a spent label while it is off. The page
## is left by the door once, however it is pressed, and "No flashes" and reduced motion cut
## straight across. The words' grounds read at every corruption stage.

const SEED: int = 4242
## The least contrast words have against the ground they are printed on.
const READS: float = 4.5
## The stages the grounds are read at: clean, the first decayed, and the one past the last.
const STAGES: Array[int] = [0, 6, 10]
## The share of a ground's stretching middle that words stand in, across and down.
const WORDS: Vector2 = Vector2(0.85, 0.6)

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


func _check_lines(store: StoreScreen, where: String) -> void:
	var screen: Vector2 = store.size
	var counter: Vector2 = RoomBackdrop.counter(screen)
	var blocks: Dictionary[String, Control] = store.blocks()
	for standing: String in ["board", "shelf"]:
		var foot: float = blocks[standing].get_global_rect().end.y
		assert_float(foot).override_failure_message(where + " " + standing).is_between(
			counter.x, counter.y
		)
	var end: float = blocks["shelf"].get_global_rect().end.x
	assert_float(end).override_failure_message(where + " counter end").is_less_equal(
		RoomBackdrop.counter_end(screen)
	)
	var frames: float = blocks["counter"].get_global_rect().end.y
	var plank: float = blocks["buttons"].get_global_rect().position.y
	assert_float(frames).override_failure_message(where + " frames").is_equal_approx(plank, 1.0)
	var door: RoomDoor = store.shelf.door
	var doorway: Rect2 = RoomBackdrop.doorway(screen)
	(
		assert_vector(door.doorway_on_screen().position)
		. override_failure_message(where)
		. is_equal_approx(doorway.position, Vector2.ONE)
	)
	assert_vector(door.doorway_on_screen().size).override_failure_message(where).is_equal_approx(
		doorway.size, Vector2.ONE
	)
	var notice: Rect2 = door.notice_on_screen()
	(
		assert_bool(door.get_global_rect().grow(1.0).encloses(notice))
		. override_failure_message(where)
		. is_true()
	)
	(
		assert_bool(doorway.grow(8.0).encloses(notice))
		. override_failure_message(where + " notice")
		. is_true()
	)


## The painting is as wide as the screen, its foot at the screen's foot and its head at the
## screen's head, and only the bare wall gives: the counter is as tall at both shapes.
func test_a_taller_screen_has_more_wall_and_no_more_counter() -> void:
	var wide: Vector2 = Vector2(1920, 1080)
	var tall: Vector2 = Vector2(1920, 1200)
	var painting: Vector2 = ScreenKit.ART.store.get_size()
	var foot: Vector2 = Vector2(painting.x, painting.y)
	for screen: Vector2 in [wide, tall]:
		assert_vector(RoomBackdrop.on_screen(Vector2.ZERO, screen, painting)).is_equal(Vector2.ZERO)
		assert_vector(RoomBackdrop.on_screen(foot, screen, painting)).is_equal_approx(
			screen, Vector2.ONE
		)
	var counter: Vector2 = RoomBackdrop.counter(wide)
	var lower: Vector2 = RoomBackdrop.counter(tall)
	assert_float(wide.y - counter.x).is_equal_approx(tall.y - lower.x, 0.1)
	assert_float(wide.y - counter.y).is_equal_approx(tall.y - lower.y, 0.1)
	assert_float(RoomBackdrop.doorway(wide).position.y).is_equal_approx(
		RoomBackdrop.doorway(tall).position.y, 0.1
	)
	assert_float(RoomBackdrop.doorway(tall).size.y).is_equal_approx(
		RoomBackdrop.doorway(wide).size.y + 120.0, 0.1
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
		prop.mouse_entered.emit()
		assert_float(prop.openness()).override_failure_message(prop.text).is_equal(0.0)
	assert_bool(store.shelf.deck.shows_spent()).is_false()
	var buy: Button = store.cadres.row.get_child(0).find_children("*", "Button", true, false)[0]
	assert_bool(buy.disabled).is_true()
	(
		assert_bool((buy.get_theme_stylebox("disabled") as RoomBox).shows(RoomParts.TAG_SPENT))
		. is_true()
	)
	assert_bool((buy.get_theme_stylebox("normal") as RoomBox).shows(RoomParts.TAG)).is_true()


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


## The words' grounds at each stage: the tag and the spent tag, the label and the spent
## label, the sign, the frame and the clipboard, read pixel by pixel where words stand,
## and the booklet's patch.
func test_every_ground_reads_in_dark_ink_at_every_stage() -> void:
	var grounds: Array[String] = [
		RoomParts.TAG,
		RoomParts.LABEL,
		RoomParts.SIGN,
		RoomParts.FRAME,
		RoomParts.CLIPBOARD,
	]
	for stage: int in STAGES:
		ArtStages.stage_override = stage
		for part_name: String in grounds:
			_check_ground(part_name, ScreenKit.INK, "%s stage %d" % [part_name, stage])
		for part_name: String in [RoomParts.TAG_SPENT, RoomParts.LABEL_SPENT]:
			_check_ground(part_name, BuyTicket.OFF_INK, "%s stage %d" % [part_name, stage])
		var patch: float = _contrast(CouponBooklet.ground(), ScreenKit.INK)
		assert_float(patch).override_failure_message("booklet %d" % stage).is_greater_equal(READS)


## The mean of the worst tenth of the pixels words may stand on against ink: a speck under
## a letter does not stop it reading, and a blotch does.
func _check_ground(part_name: String, ink: Color, where: String) -> void:
	var image: Image = RoomKit.art(part_name).get_image()
	if image.is_compressed():
		image.decompress()
	var part: RoomPart = RoomKit.part(part_name)
	var extent: Vector2 = image.get_size()
	var inside: Rect2 = Rect2(Vector2(part.slice.x, maxf(part.slice.y, part.bleed.y)), Vector2.ZERO)
	inside.end = extent - Vector2(part.slice.z, maxf(part.slice.w, part.bleed.w))
	var clear: Vector2 = inside.size * (Vector2.ONE - WORDS) / 2.0
	inside = inside.grow_individual(-clear.x, -clear.y, -clear.x, -clear.y)
	var found: Array[float] = []
	for y: int in range(ceili(inside.position.y), floori(inside.end.y)):
		for x: int in range(ceili(inside.position.x), floori(inside.end.x)):
			var ground: Color = image.get_pixel(x, y)
			found.append(_contrast(ground, ground.lerp(Color(ink, 1.0), ink.a)))
	found.sort()
	var worst: Array[float] = found.slice(0, maxi(floori(found.size() / 10.0), 1))
	var total: float = 0.0
	for value: float in worst:
		total += value
	assert_float(total / worst.size()).override_failure_message(where).is_greater_equal(READS)


## The contrast ratio of two colours (WCAG 2.2).
func _contrast(first: Color, second: Color) -> float:
	var a: float = first.srgb_to_linear().get_luminance()
	var b: float = second.srgb_to_linear().get_luminance()
	return (maxf(a, b) + 0.05) / (minf(a, b) + 0.05)
