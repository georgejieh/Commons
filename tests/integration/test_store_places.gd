extends GdUnitTestSuite
## The state store's notes explaining a short counter hang where its Cadres are missing:
## rationing's on the first bare place, Short Supply's on the next, each on a slip under the
## place's nail and inside the place, at every text size and both screen shapes. The core
## always leaves at least as many bare places as notes, and the rail, with no note, needs no
## third row at Largest with every Reform in force.

const SEED: int = 4242
## Least distance between a slip's pin and the words under it, in pixels.
const UNDER_PIN: float = 10.0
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


func after_test() -> void:
	Settings.set_value(TextSize.SETTING, 0)
	get_tree().root.size = _was_size
	Saves.run_service().delete()


## Holds rationing and Short Supply as given, and lets the counter draw for them.
func _short(rationed: bool, short: int) -> void:
	var loop: RunLoop = _app.controller.run_loop()
	loop.state.rationed = rationed
	loop.visit.shop.short_cut = short
	loop.visit.shop.open()
	_app.controller.reseal_book()


func _open() -> StoreScreen:
	var store: StoreScreen = _app.show_screen(ScreenId.STORE, true)
	for _frame: int in 3:
		await await_idle_frame()
	return store


func test_every_note_has_a_bare_place_and_none_is_on_the_rail() -> void:
	for rationed: bool in [false, true]:
		for short: int in [0, 1]:
			_short(rationed, short)
			var store: StoreScreen = await _open()
			var notes: Array[String] = StoreNotes.shortages(_app.controller)
			var context: String = "rationed %s short %d" % [rationed, short]
			assert_int(notes.size()).override_failure_message(context).is_equal(
				int(rationed) + int(short > 0)
			)
			var noted: Array[String] = []
			for place: Node in store.cadres.row.get_children():
				if place is EmptyPlace and (place as EmptyPlace).word != null:
					noted.append((place as EmptyPlace).word.text)
			assert_array(noted).override_failure_message(context).is_equal(notes)
			for note: String in notes:
				var rail: Control = store.reform_stall.strip
				for label: Node in rail.find_children("*", "Label", true, false):
					(
						assert_str((label as Label).text)
						. override_failure_message(context)
						. is_not_equal(note)
					)


func test_a_note_hangs_inside_its_place_under_the_nail() -> void:
	_short(true, 1)
	for level: int in TextSize.count():
		Settings.set_value(TextSize.SETTING, level)
		for screen_size: Vector2i in ClipCheck.SIZES:
			get_tree().root.size = screen_size
			var store: StoreScreen = await _open()
			var context: String = "%s text %d" % [screen_size, level]
			for place: Node in store.cadres.row.get_children():
				if place is EmptyPlace and (place as EmptyPlace).word != null:
					var bare: Rect2 = (place as EmptyPlace).get_global_rect()
					var words: Rect2 = (place as EmptyPlace).word.get_global_rect()
					(
						assert_bool(bare.grow(-EmptyPlace.INSET).encloses(words))
						. override_failure_message("%s: %s out of %s" % [context, words, bare])
						. is_true()
					)
					var pin_foot: float = (
						bare.position.y + EmptyPlace.NAIL_DOWN + EmptyPlace.pin_half()
					)
					(
						assert_float(words.position.y - pin_foot)
						. override_failure_message(context + " under the pin")
						. is_greater_equal(UNDER_PIN)
					)


func test_the_rail_takes_two_rows_at_most_at_largest() -> void:
	var state: RunState = _app.controller.run_loop().state
	state.reforms.assign(REFORMS)
	_short(true, 1)
	Settings.set_value(TextSize.SETTING, TextSize.count() - 1)
	for screen_size: Vector2i in ClipCheck.SIZES:
		get_tree().root.size = screen_size
		var store: StoreScreen = await _open()
		var strip: ReformStrip = store.reform_stall.strip
		var rows: Array[float] = []
		for index: int in strip.held_count():
			var top: float = strip.tag(index).get_global_rect().position.y
			if not rows.any(func(row: float) -> bool: return absf(row - top) < 1.0):
				rows.append(top)
		assert_int(rows.size()).override_failure_message(str(screen_size)).is_less_equal(2)


## The black market's warning is on a slip as wide as its words, at every text size and both
## screen shapes.
func test_the_warning_is_as_wide_as_its_words() -> void:
	for level: int in TextSize.count():
		Settings.set_value(TextSize.SETTING, level)
		for screen_size: Vector2i in ClipCheck.SIZES:
			get_tree().root.size = screen_size
			var market: StoreScreen = _app.show_screen(ScreenId.BLACK_MARKET, true)
			for _frame: int in 3:
				await await_idle_frame()
			var header: Node = market.reform_stall.strip.get_parent()
			var warning: KeywordText = header.find_children("*", "KeywordText", true, false)[0]
			var context: String = "%s text %d" % [screen_size, level]
			assert_float(warning.size.x).override_failure_message(context).is_less_equal(
				warning.get_content_width() + 1.0
			)
			var screen: Rect2 = get_tree().root.get_visible_rect().grow(ClipCheck.SLACK)
			(
				assert_bool(screen.encloses(warning.get_global_rect()))
				. override_failure_message(context)
				. is_true()
			)


## In both shops the rail's head starts the line its Reforms' slips hang on, and in the black
## market its notes hang on a line above it, at every text size and both shapes.
func test_the_rails_head_starts_the_line_of_its_slips() -> void:
	var state: RunState = _app.controller.run_loop().state
	state.reforms.assign(REFORMS.slice(0, 1))
	_app.controller.reseal_book()
	for level: int in TextSize.count():
		Settings.set_value(TextSize.SETTING, level)
		for screen_size: Vector2i in ClipCheck.SIZES:
			get_tree().root.size = screen_size
			for screen_id: String in [ScreenId.STORE, ScreenId.BLACK_MARKET]:
				var store: StoreScreen = _app.show_screen(screen_id, true)
				for _frame: int in 3:
					await await_idle_frame()
				var strip: ReformStrip = store.reform_stall.strip
				var plate: Rect2 = (
					(strip.heading.get_parent().get_parent() as Control).get_global_rect()
				)
				var context: String = "%s %s text %d" % [screen_id, screen_size, level]
				assert_float(plate.position.x).override_failure_message(context).is_equal_approx(
					strip.get_global_rect().position.x, 1.0
				)
				var slip: Rect2 = strip.tag(0).get_global_rect()
				assert_float(slip.position.y).override_failure_message(context).is_equal_approx(
					plate.position.y, 1.0
				)


## The rail's head has 4.5:1 contrast on its plate in the black market's dark, on the most
## worn paper.
func test_the_rails_head_reads_in_the_dark() -> void:
	var night: Color = RoomKit.ROOM.night
	var strip: ReformStrip = auto_free(ReformStrip.new())
	var ink: Color = strip.heading.get_theme_color("font_color") * night
	var ground: Color = RoomKit.ROOM.paper_worn * night
	assert_float(Contrast.ratio(Color(ink, 1.0), Color(ground, 1.0))).is_greater_equal(
		Contrast.READS
	)


## The black market's notes stay on the screen when Resentment is no longer reported, with
## their longest text: what does not fit the first line hangs from a second, at every text
## size and both shapes.
func test_the_markets_notes_stay_on_the_screen_unreported() -> void:
	for level: int in TextSize.count():
		Settings.set_value(TextSize.SETTING, level)
		for screen_size: Vector2i in ClipCheck.SIZES:
			get_tree().root.size = screen_size
			var store: StoreScreen = _app.show_screen(ScreenId.BLACK_MARKET, true)
			store.resentment.text = ShownFigures.none_reported()
			for _frame: int in 3:
				await await_idle_frame()
			var screen: Rect2 = get_tree().root.get_visible_rect().grow(ClipCheck.SLACK)
			var slip: Rect2 = store.resentment.get_global_rect()
			(
				assert_bool(screen.encloses(slip))
				. override_failure_message(
					"%s text %d: %s off %s" % [screen_size, level, slip, screen]
				)
				. is_true()
			)
