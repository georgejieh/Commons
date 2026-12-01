extends GdUnitTestSuite
## The words on the title's cloth (ADR 0045): lettering brushed with the cloth, ink alone
## laid over it in every state. It is on the cloth, large, clear of its edge, its hands and
## its woven borders, and read on it at every stage, at rest and under both of its lit
## pictures, with the lit cloth's weave drawn through it; the cloth still answers the hand.
## The lit pictures themselves are test_title_cloth_lit.gd's.

const PAGE: TitlePage = TitlePoster.PAGE
const RAYS: int = 0
const GLOW: int = 1
## The least the lettering keeps clear of the cloth's edge, about half a stroke of it, of
## a hand that holds the cloth, and of the lit cloth's woven borders, in the painting's
## pixels.
const CLEAR: float = 8.0
const OFF_HANDS: float = 16.0
const OFF_BORDERS: float = 16.0
## A lit cloth this dark, down a column of it, is one of its woven borders.
const BORDER: float = 0.55
## The least share of the cloth the lettering's ink covers: words found at a glance.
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
	TitleScreen.light_override = -1
	ArtStages.stage_override = -1
	Settings.set_value("reduced_motion", false)
	get_tree().root.size = _was_size
	Saves.run_service().delete()
	Saves.profile_service().delete()


func _show(light: int) -> TitleScreen:
	TitleScreen.light_override = light
	var title: TitleScreen = _app.show_screen(ScreenId.TITLE, true)
	await await_idle_frame()
	await await_idle_frame()
	return title


## The lettering is a picture of ink alone at every stage the painting has, cut to the
## cloth and large on it, and where its ink is strong it stands off the cloth under it as
## words must, at rest and under both lit pictures.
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
		var wide: int = words.get_width()
		var tall: int = words.get_height()
		for x: int in wide:
			assert_float(words.get_pixel(x, 0).a + words.get_pixel(x, tall - 1).a).is_equal(0.0)
		var strong: Array[Vector2i] = []
		var cloth: int = 0
		for x: int in range(0, wide, 2):
			for y: int in range(0, tall, 2):
				var at: Vector2 = box.position + Vector2(x, y)
				cloth += 1 if Geometry2D.is_point_in_polygon(at, PAGE.cloth) else 0
				if words.get_pixel(x, y).a >= 0.6:
					strong.append(Vector2i(x, y))
		var share: float = float(strong.size()) / cloth
		var found: String = "stage %d: ink on %.1f%% of the cloth" % [stage, share * 100.0]
		assert_float(share).override_failure_message(found).is_greater(FOUND)
		for state: String in grounds:
			var held: Array[float] = []
			for at: Vector2i in strong:
				var ground: Color = grounds[state].get_pixelv(at)
				# Lit, the ink is drawn darker and laid a second time, and under the glow
				# it is the lettering with the weave through it.
				var lit: bool = state != "rest"
				var woven: bool = state == RoomParts.CLOTH_GLOW
				var ink: Color = (through if woven else words).get_pixelv(at)
				var dark: float = PAGE.cloth_lit_ink.x if lit else 1.0
				var laid: Color = Color(ink.r * dark, ink.g * dark, ink.b * dark, 1.0)
				var inked: Color = ground.lerp(laid, ink.a)
				if lit:
					inked = inked.lerp(laid, ink.a * PAGE.cloth_lit_ink.y)
				held.append(Contrast.ratio(ground, inked))
			held.sort()
			var middle: float = held[int(held.size() * 0.5)]
			var said: String = (
				"stage %d %s: %.1f to 1 in the middle of its ink" % [stage, state, middle]
			)
			assert_float(middle).override_failure_message(said).is_greater_equal(Contrast.READS)


## The lettering stands clear of the cloth's edge by half a stroke or more, well clear of
## every hand that holds the cloth, and clear of the woven borders the lit cloth shows at
## its two ends, at every stage.
func test_the_lettering_stands_clear_of_the_edge_the_hands_and_the_borders() -> void:
	var box: Rect2 = ClothArt.box()
	for stage: int in [0, 4, 7]:
		var glow: Image = ClothArt.grounds(stage)[RoomParts.CLOTH_GLOW]
		var words: Image = RoomKit.art(RoomParts.CLOTH_WORDS).get_image()
		var least: float = INF
		var hands: float = INF
		var span: Vector2 = Vector2(INF, -INF)
		for x: int in range(0, words.get_width(), 2):
			for y: int in range(0, words.get_height(), 2):
				if words.get_pixel(x, y).a < 0.3:
					continue
				span = Vector2(minf(span.x, x), maxf(span.y, x))
				var at: Vector2 = box.position + Vector2(x, y)
				for held: Vector2 in PAGE.cloth_held:
					hands = minf(hands, at.distance_to(held))
				for index: int in PAGE.cloth.size():
					var next: Vector2 = PAGE.cloth[(index + 1) % PAGE.cloth.size()]
					var near: Vector2 = Geometry2D.get_closest_point_to_segment(
						at, PAGE.cloth[index], next
					)
					least = minf(least, at.distance_to(near))
		var said: String = (
			"stage %d: %.1f px from the edge, %.1f from a hand" % [stage, least, hands]
		)
		assert_float(least).override_failure_message(said).is_greater_equal(CLEAR)
		assert_float(hands).override_failure_message(said).is_greater_equal(OFF_HANDS)
		# The borders: the dark columns nearest the letters at each end of the cloth.
		var middle: int = int(glow.get_width() * 0.5)
		var left: float = -INF
		var right: float = INF
		for x: int in range(8, glow.get_width() - 8):
			if ClothArt.light(glow, Rect2i(x, 60, 1, 70)) >= BORDER:
				continue
			if x < middle:
				left = maxf(left, x)
			else:
				right = minf(right, x)
		var off: String = (
			"stage %d: letters %d to %d, borders to %d and from %d"
			% [stage, span.x, span.y, left, right]
		)
		assert_bool(is_finite(left) and is_finite(right)).override_failure_message(off).is_true()
		assert_float(span.x - left).override_failure_message(off).is_greater_equal(OFF_BORDERS)
		assert_float(right - span.y).override_failure_message(off).is_greater_equal(OFF_BORDERS)


## The lettering is laid exactly over the cloth, over its lit picture, and never takes
## the pointer. Lit, its ink is drawn darker and laid a second time; at rest, as painted.
## The button's own words are never drawn, and still name it.
func test_the_lettering_lies_on_the_cloth() -> void:
	for screen_size: Vector2i in ClipCheck.SIZES:
		get_tree().root.size = screen_size
		var title: TitleScreen = await _show(GLOW)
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
		var lies: Rect2 = inked.get_global_rect()
		var wanted: Rect2 = title.poster().box_on_screen(ClothArt.box())
		assert_float(lies.position.distance_to(wanted.position)).is_less(0.05)
		assert_float(lies.end.distance_to(wanted.end)).is_less(0.05)
		assert_int(inked.get_index()).is_greater(0)
		assert_float(cloth.get_theme_color("font_color").a).is_equal(0.0)
		assert_float(cloth.get_theme_color("font_focus_color").a).is_equal(0.0)
		assert_str(cloth.text).is_equal(tr("title.new_run"))


## Whichever picture it shows lit, the cloth answers: lit with the focus, unlit when a
## board has it, and a press on it starts a run. With nothing forced it shows the page's.
func test_the_cloth_answers_under_either_lit_picture() -> void:
	var pictures: Dictionary[int, String] = {RAYS: RoomParts.CLOTH_LIT, GLOW: RoomParts.CLOTH_GLOW}
	for light: int in [RAYS, GLOW]:
		var title: TitleScreen = await _show(light)
		var cloth: ClothButton = title.cloth()
		var said: String = "light %d" % light
		assert_bool(cloth.has_focus()).override_failure_message(said).is_true()
		assert_float(cloth.lit_share()).override_failure_message(said).is_equal(1.0)
		assert_object(cloth.lit_picture()).is_same(RoomKit.art(pictures[light]))
		title.boards()[0].grab_focus()
		await await_idle_frame()
		assert_float(cloth.lit_share()).override_failure_message(said).is_equal(0.0)
		await TestInput.point_at(self, cloth)
		assert_bool(cloth.has_focus()).override_failure_message(said).is_true()
		TestInput.press(self, title, tr("title.new_run"))
		await await_idle_frame()
		assert_str(_app.switcher.current_id()).override_failure_message(said).is_equal(
			ScreenId.RUN_SETUP
		)
	var own: TitleScreen = await _show(-1)
	var glows: String = RoomParts.CLOTH_GLOW if PAGE.cloth_glows else RoomParts.CLOTH_LIT
	assert_object(own.cloth().lit_picture()).is_same(RoomKit.art(glows))


## Lit by the glow, the lettering shown has the cloth's weave drawn through it: the same
## ink, never more of it than the lettering has, and thinner between the threads. Under
## the rays, which have no weave, it is the lettering as painted.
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
		var said: String = "stage %d: thinner in %.1f%% of its strong ink" % [stage, share * 100.0]
		assert_float(share).override_failure_message(said).is_between(0.05, 0.6)
	var glows: TitleScreen = await _show(GLOW)
	assert_object(glows.cloth().lit_lettering()).is_same(RoomKit.art(RoomParts.CLOTH_WORDS_LIT))
	var rays: TitleScreen = await _show(RAYS)
	assert_object(rays.cloth().lit_lettering()).is_same(RoomKit.art(RoomParts.CLOTH_WORDS))
