extends GdUnitTestSuite
## The words on the title's cloth: ink-only lettering laid over the cloth in every state,
## large, clear of the cloth's edge and hands, and readable at every stage at rest and lit
## (with the lit cloth's weave showing through). The lit picture itself is covered by
## test_title_cloth_lit.gd.

const PAGE: TitlePage = TitlePoster.PAGE
## Minimum distance, in painting pixels, from the lettering to the cloth's edge (about half a
## stroke) and to a hand holding the cloth.
const CLEAR: float = 8.0
const OFF_HANDS: float = 16.0
## Largest allowed shift, in painting pixels, of the letter bodies' foot from its position at
## the first stage, and the longest allowed paint run below the letters.
const PLACED: int = 3
const RUN_MOST: int = 26
## Minimum share of the cloth covered by lettering ink, so the words are visible at a glance.
const FOUND: float = 0.15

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
	Settings.set_value("reduced_motion", false)
	get_tree().root.size = _was_size
	Saves.run_service().delete()
	Saves.profile_service().delete()


func _show() -> TitleScreen:
	var title: TitleScreen = _app.show_screen(ScreenId.TITLE, true)
	await await_idle_frame()
	await await_idle_frame()
	return title


## At every painting stage the lettering is an ink-only picture cut to the cloth and large on
## it, and where the ink is strong it has the minimum text contrast against the cloth, at
## rest and lit.
func test_the_lettering_is_ink_that_reads_in_every_state() -> void:
	var box: Rect2 = ClothArt.box()
	var files: Dictionary[int, String] = {}
	for stage: int in [0, 3, 4, 6, 7, 9]:
		ArtStages.stage_override = stage
		var lettering: Texture2D = RoomKit.art(RoomParts.CLOTH_WORDS)
		files[stage] = lettering.resource_path
		assert_vector(lettering.get_size()).is_equal(box.size)
	assert_str(files[0]).is_equal("res://data/ui/atlas/title/ui_title_cloth_words_s0.tres")
	assert_str(files[3]).is_equal(files[0])
	assert_str(files[4]).is_equal("res://data/ui/atlas/title/ui_title_cloth_words_s4.tres")
	assert_str(files[6]).is_equal(files[4])
	assert_str(files[7]).is_equal("res://data/ui/atlas/title/ui_title_cloth_words.tres")
	assert_str(files[9]).is_equal(files[7])
	for stage: int in [0, 4, 7]:
		var grounds: Dictionary[String, Image] = ClothArt.grounds(stage)
		var words: Image = RoomKit.art(RoomParts.CLOTH_WORDS).get_image()
		var through: Image = RoomKit.art(RoomParts.CLOTH_WORDS_LIT).get_image()
		var image_width: int = words.get_width()
		var image_height: int = words.get_height()
		for x: int in image_width:
			assert_float(words.get_pixel(x, 0).a + words.get_pixel(x, image_height - 1).a).is_equal(
				0.0
			)
		var strong: Array[Vector2i] = []
		var cloth: int = 0
		for x: int in range(0, image_width, 2):
			for y: int in range(0, image_height, 2):
				var point: Vector2 = box.position + Vector2(x, y)
				cloth += 1 if Geometry2D.is_point_in_polygon(point, PAGE.cloth) else 0
				if words.get_pixel(x, y).a >= 0.6:
					strong.append(Vector2i(x, y))
		var share: float = float(strong.size()) / cloth
		var found: String = "stage %d: ink on %.1f%% of the cloth" % [stage, share * 100.0]
		assert_float(share).override_failure_message(found).is_greater(FOUND)
		for state: String in grounds:
			var held: Array[float] = []
			for point: Vector2i in strong:
				var ground: Color = grounds[state].get_pixelv(point)
				# Lit, the ink is the lettering with the weave showing through, drawn darker
				# and laid on twice.
				var lit: bool = state != "rest"
				var ink: Color = (through if lit else words).get_pixelv(point)
				var dark: float = PAGE.cloth_lit_ink.x if lit else 1.0
				var laid: Color = Color(ink.r * dark, ink.g * dark, ink.b * dark, 1.0)
				var inked: Color = ground.lerp(laid, ink.a)
				if lit:
					inked = inked.lerp(laid, ink.a * PAGE.cloth_lit_ink.y)
				held.append(Contrast.ratio(ground, inked))
			held.sort()
			var middle: float = held[int(held.size() * 0.5)]
			var message: String = (
				"stage %d %s: %.1f to 1 in the middle of its ink" % [stage, state, middle]
			)
			assert_float(middle).override_failure_message(message).is_greater_equal(Contrast.READS)


## At every stage the lettering keeps at least half a stroke from the cloth's edge and well
## clear of every hand holding the cloth.
func test_the_lettering_stands_clear_of_the_edge_and_the_hands() -> void:
	var box: Rect2 = ClothArt.box()
	for stage: int in [0, 4, 7]:
		ArtStages.stage_override = stage
		var words: Image = RoomKit.art(RoomParts.CLOTH_WORDS).get_image()
		var least: float = INF
		var hands: float = INF
		for x: int in range(0, words.get_width(), 2):
			for y: int in range(0, words.get_height(), 2):
				if words.get_pixel(x, y).a < 0.3:
					continue
				var point: Vector2 = box.position + Vector2(x, y)
				for held: Vector2 in PAGE.cloth_held:
					hands = minf(hands, point.distance_to(held))
				for index: int in PAGE.cloth.size():
					var next: Vector2 = PAGE.cloth[(index + 1) % PAGE.cloth.size()]
					var near: Vector2 = Geometry2D.get_closest_point_to_segment(
						point, PAGE.cloth[index], next
					)
					least = minf(least, point.distance_to(near))
		var message: String = (
			"stage %d: %.1f px from the edge, %.1f from a hand" % [stage, least, hands]
		)
		assert_float(least).override_failure_message(message).is_greater_equal(CLEAR)
		assert_float(hands).override_failure_message(message).is_greater_equal(OFF_HANDS)


## The lettering is laid exactly over the cloth and its lit picture and ignores the pointer.
## Lit, its ink is drawn darker and laid twice; at rest, as painted. The button's own text
## is transparent but still names it.
func test_the_lettering_lies_on_the_cloth() -> void:
	for screen_size: Vector2i in ClipCheck.SIZES:
		get_tree().root.size = screen_size
		var title: TitleScreen = await _show()
		var cloth: ClothButton = title.cloth()
		var inked: Control = cloth.inked()
		assert_object(cloth.lettering()).is_same(RoomKit.art(RoomParts.CLOTH_WORDS))
		assert_int(inked.mouse_filter).is_equal(Control.MOUSE_FILTER_IGNORE)
		assert_vector(cloth.ink_now()).is_equal(PAGE.cloth_lit_ink)
		title.boards()[0].grab_focus()
		await await_idle_frame()
		assert_vector(cloth.ink_now()).is_equal(Vector2(1.0, 0.0))
		cloth.grab_focus()
		assert_float(PAGE.cloth_lit_ink.x).is_less(1.0)
		assert_float(PAGE.cloth_lit_ink.y).is_greater(0.0)
		var inked_rect: Rect2 = inked.get_global_rect()
		var expected_rect: Rect2 = title.poster().box_on_screen(ClothArt.box())
		assert_float(inked_rect.position.distance_to(expected_rect.position)).is_less(0.05)
		assert_float(inked_rect.end.distance_to(expected_rect.end)).is_less(0.05)
		assert_int(inked.get_index()).is_greater(0)
		assert_float(cloth.get_theme_color("font_color").a).is_equal(0.0)
		assert_float(cloth.get_theme_color("font_focus_color").a).is_equal(0.0)
		assert_str(cloth.text).is_equal(tr("title.new_run"))


## The cloth is lit and shows its lit picture while focused, unlit when a board has focus,
## and pressing it starts a run.
func test_the_cloth_answers() -> void:
	var title: TitleScreen = await _show()
	var cloth: ClothButton = title.cloth()
	assert_bool(cloth.has_focus()).is_true()
	assert_float(cloth.lit_share()).is_equal(1.0)
	assert_object(cloth.lit_picture()).is_same(RoomKit.art(RoomParts.CLOTH_GLOW))
	title.boards()[0].grab_focus()
	await await_idle_frame()
	assert_float(cloth.lit_share()).is_equal(0.0)
	await TestInput.point_at(self, cloth)
	assert_bool(cloth.has_focus()).is_true()
	TestInput.press(self, title, tr("title.new_run"))
	await await_idle_frame()
	assert_str(_app.switcher.current_id()).is_equal(ScreenId.RUN_SETUP)


## Lit, the lettering shows the cloth's weave through it: the same ink, never more than the
## plain lettering, and thinner between the threads.
func test_the_lit_cloths_weave_is_drawn_through_its_lettering() -> void:
	for stage: int in [0, 4, 7]:
		ArtStages.stage_override = stage
		var plain: Image = RoomKit.art(RoomParts.CLOTH_WORDS).get_image()
		var through: Image = RoomKit.art(RoomParts.CLOTH_WORDS_LIT).get_image()
		assert_vector(through.get_size()).is_equal(plain.get_size())
		var strong: int = 0
		var thinner: int = 0
		for x: int in range(0, plain.get_width(), 2):
			for y: int in range(0, plain.get_height(), 2):
				var ink: Color = plain.get_pixel(x, y)
				var lit: Color = through.get_pixel(x, y)
				assert_float(lit.a).is_less_equal(ink.a + 0.004)
				if ink.a < 0.6:
					continue
				strong += 1
				thinner += 1 if lit.a < ink.a - 0.05 else 0
				assert_float(lit.r).is_equal_approx(ink.r, 0.004)
		var share: float = float(thinner) / strong
		var message: String = (
			"stage %d: thinner in %.1f%% of its strong ink" % [stage, share * 100.0]
		)
		assert_float(share).override_failure_message(message).is_between(0.05, 0.6)
	var title: TitleScreen = await _show()
	assert_object(title.cloth().lit_lettering()).is_same(RoomKit.art(RoomParts.CLOTH_WORDS_LIT))


## The lettering keeps its place from stage to stage: the letter bodies sit on the same line
## between the same two ends in every painting, so nothing jumps as the page worsens. Paint
## running below the letters at later stages is short and ends clear of the cloth's hem.
func test_the_lettering_keeps_its_place_at_every_stage() -> void:
	var bodies: Dictionary[int, Rect2i] = {}
	var runs: Dictionary[int, int] = {}
	for stage: int in [0, 4, 7]:
		ArtStages.stage_override = stage
		var words: Image = RoomKit.art(RoomParts.CLOTH_WORDS).get_image()
		bodies[stage] = LetterBodies.box(words)
		var lowest: int = 0
		for y: int in words.get_height():
			for x: int in range(0, words.get_width(), 2):
				if words.get_pixel(x, y).a > 0.5:
					lowest = y
					break
		runs[stage] = lowest - bodies[stage].end.y
	var message: String = "the letters' bodies: %s, and their runs under them: %s" % [bodies, runs]
	for stage: int in [4, 7]:
		var foot: int = absi(bodies[stage].end.y - bodies[0].end.y)
		var left: int = absi(bodies[stage].position.x - bodies[0].position.x)
		var right: int = absi(bodies[stage].end.x - bodies[0].end.x)
		assert_int(foot).override_failure_message(message).is_less_equal(PLACED)
		assert_int(maxi(left, right)).override_failure_message(message).is_less_equal(PLACED + 1)
		assert_int(runs[stage]).override_failure_message(message).is_between(1, RUN_MOST)
