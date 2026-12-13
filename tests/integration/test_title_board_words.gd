extends GdUnitTestSuite
## The words on the title's boards: drawn by the board in its wood, one size larger than the
## game's buttons and cut into the wood. They keep a 7:1 contrast against the wood at every
## stage, lit, at rest and held down; as corruption grows the cut deepens but the words do not
## fade. Word placement is covered by test_title_board_true.gd.

const PAGE: TitlePage = TitlePoster.PAGE
## Minimum contrast ratio of the words against the wood through the middle of a stroke.
const READS_FAR: float = 7.0
## Largest share of a board's clear wood that may be too dark to read a stroke on, such as a
## knot or a split.
const TOO_DARK: float = 0.005
## Largest depth of a cut's lip beyond a stroke, in pixels at Standard size; deeper would blur
## the letters.
const LIP_MOST: float = 2.5

var _app: App
var _was_size: Vector2i


func before_test() -> void:
	_was_size = get_tree().root.size
	get_tree().root.size = ClipCheck.SIZES[0]
	Settings.set_value("reduced_motion", true)
	AppKit.fresh_saves(self)
	_app = AppKit.make(self)


func after_test() -> void:
	ArtStages.stage_override = -1
	Settings.set_value(TextSize.SETTING, 0)
	Settings.set_value("reduced_motion", false)
	get_tree().root.size = _was_size
	Saves.run_service().delete()
	Saves.profile_service().delete()


func _show(stage: int = 0) -> TitleScreen:
	ArtStages.stage_override = stage
	var title: TitleScreen = _app.show_screen(ScreenId.TITLE, true)
	await await_idle_frame()
	await await_idle_frame()
	return title


## A board draws its words itself while the button's own text stays invisible. The words are
## one size larger than the game's buttons at every text size and stay inside the clear wood.
func test_the_boards_words_are_the_strings_type_a_step_larger() -> void:
	assert_int(PAGE.plank_text).is_greater(CommonsTheme.STYLE.button_size)
	for level: int in TextSize.count():
		Settings.set_value(TextSize.SETTING, level)
		for screen_size: Vector2i in ClipCheck.SIZES:
			get_tree().root.size = screen_size
			var title: TitleScreen = await _show()
			for board: SignBoard in title.boards():
				var context: String = "text size %d at %s: %s" % [level, screen_size, board.text]
				assert_str(board.text).is_not_empty()
				assert_int(board.get_theme_font_size("font_size")).is_equal(
					TextSize.px(PAGE.plank_text)
				)
				for state: String in ["font_color", "font_hover_color", "font_pressed_color"]:
					assert_float(board.get_theme_color(state).a).is_equal(0.0)
				var kept: bool = board.clear_wood().encloses(board.words_ink())
				assert_bool(kept).override_failure_message(context).is_true()
				var tall: float = board.get_theme_font("font").get_height(
					board.get_theme_font_size("font_size")
				)
				assert_float(tall).override_failure_message(context).is_less_equal(board.size.y)


## Every board draws its words cut into the wood: a shadowed wall darker than the words and
## a lit edge lighter than the wood.
func test_the_words_are_cut_into_the_wood() -> void:
	var title: TitleScreen = await _show()
	for board: SignBoard in title.boards():
		assert_array(board.inks()).is_equal(
			[PAGE.words_ink, PAGE.carve_shadow, PAGE.carve_catch] as Array[Color]
		)
		assert_float(board.deep()).is_greater(0.5)
	assert_float(PAGE.carve_shadow.get_luminance()).is_less(PAGE.words_ink.get_luminance())
	assert_float(PAGE.carve_catch.get_luminance()).is_greater(0.7)


## On every board's clear wood at every stage the words keep a contrast of at least 7:1, at
## rest and lit; on a held board, whose wood is darkened, they still meet the reading minimum.
func test_the_words_stand_off_the_wood_at_every_stage_and_in_every_state() -> void:
	assert_float(PAGE.words_ink.a).is_greater_equal(0.95)
	var lit: Color = Color(SignBoard.LIT, SignBoard.LIT, SignBoard.LIT)
	var held: Color = Color.WHITE.darkened(CommonsTheme.PRESS_DARKEN)
	for stage: int in [0, 4, 7]:
		ArtStages.stage_override = stage
		for plank: String in RoomParts.PLANKS:
			var wood: Image = RoomKit.art(plank).get_image()
			var band: Rect2i = PlankWood.words_ground(plank, PAGE)
			var rest: Array[float] = []
			var lit_up: Array[float] = []
			var held_down: Array[float] = []
			for x: int in range(band.position.x, band.end.x, 2):
				for y: int in range(band.position.y, band.end.y, 2):
					var ground: Color = wood.get_pixel(x, y)
					rest.append(_reads(ground, Color.WHITE))
					lit_up.append(_reads(ground, lit))
					held_down.append(_reads(ground * held, Color.WHITE))
			# Use the darkest tenth of the wood, ignoring knots and splits.
			var message: String = (
				"stage %d %s: %.1f to 1 at rest, %.1f lit, %.1f held down, on its darker wood"
				% [stage, plank, _tenth(rest), _tenth(lit_up), _tenth(held_down)]
			)
			assert_float(_tenth(rest)).override_failure_message(message).is_greater_equal(READS_FAR)
			assert_float(_tenth(lit_up)).override_failure_message(message).is_greater_equal(
				READS_FAR
			)
			assert_float(_tenth(held_down)).override_failure_message(message).is_greater_equal(
				Contrast.READS
			)
			# Almost none of the wood is so dark that a stroke would be lost.
			var lost: int = (
				rest.filter(func(ratio: float) -> bool: return ratio < Contrast.READS).size()
			)
			var share: float = float(lost) / rest.size()
			var split: String = (
				"stage %d %s: %.2f%% of its wood too dark" % [stage, plank, share * 100.0]
			)
			assert_float(share).override_failure_message(split).is_less(TOO_DARK)


## Corruption deepens the cut but never changes the words' colour: at each later stage the
## cut's lip stands out further, though never enough to blur the letters.
func test_the_cut_goes_deeper_and_the_words_stay_as_dark() -> void:
	var deep: Array[float] = []
	for stage: int in [0, 4, 9]:
		var title: TitleScreen = await _show(stage)
		var board: SignBoard = title.boards()[0]
		assert_object(board.inks()[0]).is_equal(PAGE.words_ink)
		deep.append(board.deep())
	var message: String = "%s px deep at stages 0, 4 and 9" % [deep]
	assert_float(deep[0]).override_failure_message(message).is_greater(0.5)
	assert_float(deep[1]).override_failure_message(message).is_greater(deep[0] + 0.2)
	assert_float(deep[2]).override_failure_message(message).is_greater(deep[1] + 0.2)
	assert_float(deep[2]).override_failure_message(message).is_less_equal(LIP_MOST)


## Contrast ratio between the wood and the words laid over it at their own opacity, both
## shown through the tint `seen`.
func _reads(ground: Color, seen: Color) -> float:
	var ink: Color = PAGE.words_ink
	var laid: Color = ground.lerp(Color(ink, 1.0), ink.a)
	return Contrast.ratio(Color(laid * seen, 1.0), Color(ground * seen, 1.0))


## The value below which the lowest tenth of `values` lies.
func _tenth(values: Array[float]) -> float:
	var sorted: Array[float] = values.duplicate()
	sorted.sort()
	return sorted[int(sorted.size() * 0.1)]
