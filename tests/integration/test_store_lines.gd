extends GdUnitTestSuite
## The store's lines (fix 6 of the table desk), at every text size on both windows: the
## coupon booklet's label in the middle of its cover's face with its words centred, at
## one, two and three digits; and the head row's sign, booklet and rail's first line on
## one centre line, the sign's middle, in both shops.

const SEED: int = 4242
## Coupons with one, two and three digits.
const COUNTS: Array[int] = [4, 22, 333]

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


## The store at a text size on a window, with coupons held, once its head row is at rest.
func _open(
	level: int, screen: Vector2i, coupons: int, screen_id: String = ScreenId.STORE
) -> StoreScreen:
	Settings.set_value(TextSize.SETTING, level)
	get_tree().root.size = screen
	_app.controller.run_loop().state.coupons = coupons
	_app.controller.reseal_book()
	var store: StoreScreen = _app.show_screen(screen_id, true)
	var laid: Callable = func() -> Array[Rect2]:
		var rects: Array[Rect2] = []
		for block: Control in store.blocks().values():
			rects.append(block.get_global_rect())
		return rects
	await TestWait.still(self, laid, "the store at rest")
	return store


func test_the_booklets_label_is_centred_on_its_face() -> void:
	for level: int in TextSize.count():
		for screen: Vector2i in ClipCheck.SIZES:
			for coupons: int in COUNTS:
				var store: StoreScreen = await _open(level, screen, coupons)
				var where: String = "text %d %s %d coupons" % [level, screen, coupons]
				BookletCheck.check(self, store.blocks()["coupons"], where)


## The sign hangs by its chains from the top and is the tallest, so the booklet's cover and
## the rail's first line (the Reforms plate; in the black market its notes' first slip)
## come to its middle, unless what hangs under them would end below the sign's foot: then
## it ends there.
func test_the_head_row_is_on_one_centre_line() -> void:
	for level: int in TextSize.count():
		for screen: Vector2i in ClipCheck.SIZES:
			for screen_id: String in [ScreenId.STORE, ScreenId.BLACK_MARKET]:
				var store: StoreScreen = await _open(level, screen, COUNTS[1], screen_id)
				var blocks: Dictionary[String, Control] = store.blocks()
				var sign_box: Rect2 = blocks["heading"].get_global_rect()
				var booklet: CouponBooklet = blocks["coupons"]
				var rail: ReformStrip = store.reform_stall.strip
				var first: Control = rail.plate()
				var whole: Control = rail
				if store.market:
					whole = rail.get_parent()
					first = whole.get_child(0).get_child(0)
				var where: String = "%s text %d %s" % [screen_id, level, screen]
				var pieces: Dictionary[Control, Control] = {booklet.cover(): booklet, first: whole}
				for piece: Control in pieces:
					var box: Rect2 = piece.get_global_rect()
					var hung: Rect2 = pieces[piece].get_global_rect()
					var top: float = clampf(
						sign_box.get_center().y - box.size.y / 2.0,
						sign_box.position.y,
						maxf(sign_box.end.y - hung.size.y, sign_box.position.y)
					)
					(
						assert_float(box.position.y)
						. override_failure_message(
							"%s: %s at %s, sign %s" % [where, piece, box, sign_box]
						)
						. is_equal_approx(top, 1.0)
					)
