extends GdUnitTestSuite
## The words on the title's boards (ADR 0045): the string's own type, a step larger than
## the game's buttons, drawn by the board in the wood, cut into it or burned into it as the
## page says. Reading comes first: through a stroke they are nearly solid and stand off
## the wood by 7 to 1 or more at every stage, lit and at rest, and still read while a board
## is held down. The page worsens round them: the cut or the burn goes deeper, and the
## words stay as dark and as crisp.

const PAGE: TitlePage = TitlePoster.PAGE
const BURNED: int = 0
const CARVED: int = 1
## What the words must reach against the wood through the middle of a stroke, and what
## they must still reach on a board held down.
const READS_FAR: float = 7.0
## The most of a board's clear wood that may be too dark to read a stroke on at all: a
## knot, a split.
const TOO_DARK: float = 0.005
## The most a cut's lip or a burn's singe may stand out from a stroke, in pixels at
## Standard: past that the letters' shapes would blur.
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
	TitleScreen.words_override = -1
	ArtStages.stage_override = -1
	Settings.set_value(TextSize.SETTING, 0)
	Settings.set_value("reduced_motion", false)
	get_tree().root.size = _was_size
	Saves.run_service().delete()
	Saves.profile_service().delete()


func _show(look: int = -1, stage: int = 0) -> TitleScreen:
	TitleScreen.words_override = look
	ArtStages.stage_override = stage
	var title: TitleScreen = _app.show_screen(ScreenId.TITLE, true)
	await await_idle_frame()
	await await_idle_frame()
	return title


## A board draws its words itself: the button's own are never seen, and still name it.
## They are a step larger than the game's buttons at every text size, and keep to the
## board's clear wood in both windows.
func test_the_boards_words_are_the_strings_type_a_step_larger() -> void:
	assert_int(PAGE.plank_text).is_greater(CommonsTheme.STYLE.button_size)
	for level: int in TextSize.count():
		Settings.set_value(TextSize.SETTING, level)
		for screen_size: Vector2i in ClipCheck.SIZES:
			get_tree().root.size = screen_size
			var title: TitleScreen = await _show()
			for board: SignBoard in title.boards():
				var where: String = "text size %d at %s: %s" % [level, screen_size, board.text]
				assert_str(board.text).is_not_empty()
				assert_int(board.get_theme_font_size("font_size")).is_equal(
					TextSize.px(PAGE.plank_text)
				)
				for state: String in ["font_color", "font_hover_color", "font_pressed_color"]:
					assert_float(board.get_theme_color(state).a).is_equal(0.0)
				var wood: Rect2 = board.clear_wood()
				var span: Vector2 = board.words_span()
				assert_float(span.x).override_failure_message(where).is_greater_equal(
					wood.position.x - 0.5
				)
				assert_float(span.y).override_failure_message(where).is_less_equal(wood.end.x + 0.5)
				var tall: float = board.get_theme_font("font").get_height(
					board.get_theme_font_size("font_size")
				)
				assert_float(tall).override_failure_message(where).is_less_equal(board.size.y)


## The page shows one look, the one its data names, and a tool or a test can force the
## other: cut into the wood, with a shadowed wall and a lit one, or burned into it, with
## a singe. Either way the words' own colour is the same.
func test_the_words_are_cut_or_burned_as_the_page_says() -> void:
	var own: TitleScreen = await _show()
	assert_bool(own.boards()[0].carved()).is_equal(PAGE.words_carved)
	var cut: TitleScreen = await _show(CARVED)
	for board: SignBoard in cut.boards():
		assert_bool(board.carved()).is_true()
		assert_array(board.inks()).is_equal(
			[PAGE.words_ink, PAGE.carve_shadow, PAGE.carve_catch] as Array[Color]
		)
	var burned: TitleScreen = await _show(BURNED)
	for board: SignBoard in burned.boards():
		assert_bool(board.carved()).is_false()
		assert_object(board.inks()[0]).is_equal(PAGE.words_ink)
		assert_object(board.inks()[1]).is_equal(PAGE.burn_singe)
	# A cut's shadow is darker than the words and its catch lighter than the wood; a
	# singe is a brown between the two.
	assert_float(PAGE.carve_shadow.get_luminance()).is_less(PAGE.words_ink.get_luminance())
	assert_float(PAGE.carve_catch.get_luminance()).is_greater(0.7)
	assert_float(PAGE.burn_singe.get_luminance()).is_between(PAGE.words_ink.get_luminance(), 0.3)


## Reading comes first. Through a stroke the words are nearly solid, so on every board's
## clear wood at every stage they stand off it by 7 to 1 or more, as they do lit; and on
## a board held down, whose wood is darkened, they still read.
func test_the_words_stand_off_the_wood_at_every_stage_and_in_every_state() -> void:
	assert_float(PAGE.words_ink.a).is_greater_equal(0.95)
	var lit: Color = Color(SignBoard.LIT, SignBoard.LIT, SignBoard.LIT)
	var held: Color = Color.WHITE.darkened(CommonsTheme.PRESS_DARKEN)
	for stage: int in [0, 4, 7]:
		ArtStages.stage_override = stage
		for plank: String in RoomParts.PLANKS:
			var wood: Image = RoomKit.art(plank).get_image()
			var tall: float = wood.get_height() - 4.0
			var band: Rect2i = Rect2i(
				int(2.0 + PAGE.plank_blunt * tall),
				int(2.0 + tall * 0.125),
				int(wood.get_width() - 4.0 - (PAGE.plank_blunt + PAGE.plank_point) * tall),
				int(tall * 0.75)
			)
			var rest: Array[float] = []
			var lit_up: Array[float] = []
			var held_down: Array[float] = []
			for x: int in range(band.position.x, band.end.x, 2):
				for y: int in range(band.position.y, band.end.y, 2):
					var ground: Color = wood.get_pixel(x, y)
					rest.append(_reads(ground, Color.WHITE))
					lit_up.append(_reads(ground, lit))
					held_down.append(_reads(ground * held, Color.WHITE))
			# The wood's darker tenth: its plain grain at its darkest, past a knot or a split.
			var said: String = (
				"stage %d %s: %.1f to 1 at rest, %.1f lit, %.1f held down, on its darker wood"
				% [stage, plank, _tenth(rest), _tenth(lit_up), _tenth(held_down)]
			)
			assert_float(_tenth(rest)).override_failure_message(said).is_greater_equal(READS_FAR)
			assert_float(_tenth(lit_up)).override_failure_message(said).is_greater_equal(READS_FAR)
			assert_float(_tenth(held_down)).override_failure_message(said).is_greater_equal(
				Contrast.READS
			)
			# And hardly any of it is so dark, a split or a scorch, that a stroke would be lost.
			var lost: int = (
				rest.filter(func(ratio: float) -> bool: return ratio < Contrast.READS).size()
			)
			var share: float = float(lost) / rest.size()
			var split: String = (
				"stage %d %s: %.2f%% of its wood too dark" % [stage, plank, share * 100.0]
			)
			assert_float(share).override_failure_message(split).is_less(TOO_DARK)


## Corruption shows in the wood and in the cut or the burn going deeper, never in the
## words: at each later stage the lip of a cut or the singe of a burn stands further out,
## never so far that the letters blur, and the words' own colour does not change.
func test_the_cut_and_the_burn_go_deeper_and_the_words_stay_as_dark() -> void:
	for look: int in [CARVED, BURNED]:
		var deep: Array[float] = []
		for stage: int in [0, 4, 9]:
			var title: TitleScreen = await _show(look, stage)
			var board: SignBoard = title.boards()[0]
			assert_object(board.inks()[0]).is_equal(PAGE.words_ink)
			deep.append(board.deep())
		var said: String = "look %d: %s px deep at stages 0, 4 and 9" % [look, deep]
		assert_float(deep[0]).override_failure_message(said).is_greater(0.5)
		assert_float(deep[1]).override_failure_message(said).is_greater(deep[0] + 0.2)
		assert_float(deep[2]).override_failure_message(said).is_greater(deep[1] + 0.2)
		assert_float(deep[2]).override_failure_message(said).is_less_equal(LIP_MOST)


## How far the words stand off a board's wood where the wood is drawn in a board's ink:
## the words laid over it at their own strength, both seen in that ink.
func _reads(ground: Color, seen: Color) -> float:
	var ink: Color = PAGE.words_ink
	var laid: Color = ground.lerp(Color(ink, 1.0), ink.a)
	return Contrast.ratio(Color(laid * seen, 1.0), Color(ground * seen, 1.0))


## The value a tenth of a list lies under.
func _tenth(values: Array[float]) -> float:
	var sorted: Array[float] = values.duplicate()
	sorted.sort()
	return sorted[int(sorted.size() * 0.1)]
