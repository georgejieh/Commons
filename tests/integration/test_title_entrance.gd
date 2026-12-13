extends GdUnitTestSuite
## The title's entrance: the poster appears, the name prints letter by letter, then the cloth
## and boards fade in, finishing in about a second and a half with every control live from the
## first frame. With reduced motion everything appears at once.

## Time in seconds by which the whole page must have arrived.
const WHOLE_BY: float = 1.6
## Allowed lateness of a headless frame, in seconds.
const SLACK: float = 0.3

var _app: App
var _was_motion: bool
var _was_size: Vector2i


func before_test() -> void:
	_was_size = get_tree().root.size
	_was_motion = bool(Settings.value("reduced_motion"))
	Settings.set_value("reduced_motion", false)
	AppKit.fresh_saves(self)
	_app = AppKit.make(self)


func after_test() -> void:
	get_tree().root.size = _was_size
	Settings.set_value("reduced_motion", _was_motion)
	Saves.run_service().delete()
	Saves.profile_service().delete()


func test_the_title_arrives_in_order_and_is_whole_in_time() -> void:
	var presets: MotionPresets = UiMotion.PRESETS
	var title: TitleScreen = _app.show_screen(ScreenId.TITLE, true)
	var word: TitleWord = title.word()
	var cloth: ClothButton = title.cloth()
	var boards: Array[SignBoard] = title.boards()
	var last: int = word.letter_count() - 1
	# Nothing is visible yet, but the cloth that starts a run already has focus.
	assert_float(cloth.modulate.a).is_equal(0.0)
	assert_float(boards[0].modulate.a).is_equal(0.0)
	assert_float(boards[-1].modulate.a).is_equal(0.0)
	assert_float(word.landed(0)).is_equal(0.0)
	assert_float(title.poster().scale.x).is_greater(1.0)
	assert_bool(cloth.has_focus()).is_true()
	assert_float(title.arrives_in()).is_greater(1.0)
	assert_float(title.arrives_in()).is_less_equal(WHOLE_BY)
	# Part way through, the first letter is landing, the last letter has not landed and the
	# boards have not started.
	# Timed: the check needs the page partway through its entrance.
	await await_millis(int((presets.title_start + presets.title_stagger + 0.25) * 1000.0))
	assert_float(word.landed(0)).is_greater(0.0)
	assert_float(word.landed(last)).is_less(1.0)
	assert_float(boards[-1].modulate.a).is_equal(0.0)
	var pieces: Array[Control] = [cloth]
	pieces.append_array(boards)
	var whole: Callable = func() -> bool:
		var shown: bool = pieces.all(func(piece: Control) -> bool: return piece.modulate.a >= 0.99)
		return word.is_printed() and shown and title.poster().scale.is_equal_approx(Vector2.ONE)
	var within: float = maxf(title.arrives_in(), presets.settle_time) + SLACK
	await TestWait.until(self, whole, "the whole page to arrive", within)
	# The entrance only fades pieces in; none is scaled.
	for piece: Control in pieces:
		assert_vector(piece.scale).is_equal(Vector2.ONE)


## However many boards the post holds, the page arrives within the same time.
func test_the_fullest_post_arrives_in_time() -> void:
	_app.new_run(4411)
	ProfileSeen.mark(Saves.profile_service(), ProfileSeen.TUTORIAL)
	var title: TitleScreen = _app.show_screen(ScreenId.TITLE, true)
	assert_int(title.boards().size()).is_equal(7)
	assert_float(title.arrives_in()).is_less_equal(WHOLE_BY)


func test_reduced_motion_prints_the_title_at_once() -> void:
	Settings.set_value("reduced_motion", true)
	var title: TitleScreen = _app.show_screen(ScreenId.TITLE, true)
	assert_bool(title.word().is_printed()).is_true()
	assert_float(title.arrives_in()).is_equal(0.0)
	assert_float(title.cloth().modulate.a).is_equal(1.0)
	assert_float(title.boards()[-1].modulate.a).is_equal(1.0)
	assert_vector(title.poster().scale).is_equal(Vector2.ONE)


## With motion on, every piece ends at the same position it has with reduced motion.
func test_the_arrival_ends_where_reduced_motion_stands() -> void:
	Settings.set_value("reduced_motion", true)
	var still: TitleScreen = _app.show_screen(ScreenId.TITLE, true)
	await await_idle_frame()
	var places: Array[Rect2] = [still.word().get_global_rect(), still.cloth().get_global_rect()]
	for board: SignBoard in still.boards():
		places.append(board.get_global_rect())
	Settings.set_value("reduced_motion", false)
	var title: TitleScreen = _app.show_screen(ScreenId.TITLE, true)
	var settled: Callable = func() -> bool:
		return title.word().is_printed() and title.poster().scale == Vector2.ONE
	await TestWait.until(self, settled, "the poster to settle")
	var moved: Array[Rect2] = [title.word().get_global_rect(), title.cloth().get_global_rect()]
	for board: SignBoard in title.boards():
		moved.append(board.get_global_rect())
	for index: int in places.size():
		var message: String = "piece %d: %s, at rest %s" % [index, moved[index], places[index]]
		var same: bool = moved[index].is_equal_approx(places[index])
		assert_bool(same).override_failure_message(message).is_true()
