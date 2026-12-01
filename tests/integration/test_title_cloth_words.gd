extends GdUnitTestSuite
## The words on the title's cloth (ADR 0045), made either way the page can make them:
## lettered by brush with the cloth, ink alone laid over it in every state, or the game's
## own type hung on the cloth's line in brushed ink. Either way they are on the cloth,
## large, and read on it at every stage, at rest and under both of its lit pictures, and
## the cloth still answers the hand. The glowing lit picture has no rays: it is lighter in
## its middle than at its ends.

const PAGE: TitlePage = TitlePoster.PAGE
const TYPED: int = 0
const LETTERED: int = 1
const RAYS: int = 0
const GLOW: int = 1
## What large words must reach against their ground (36 px tall or more).
const LARGE: float = 3.0
## The least the lettering keeps clear of the cloth's edge, about half a stroke of it, and
## of a hand that holds the cloth, in the painting's pixels.
const CLEAR: float = 8.0
const OFF_HANDS: float = 16.0
## A lit cloth this dark, while the cloth is still light, is one of its woven borders.
const BORDER: float = 0.45
## How far under the cloth beside it a woven stripe's lightness dips, at the least.
const STRIPE: float = 0.06
## The least share of the cloth the lettering's ink covers: words found at a glance.
const FOUND: float = 0.15
## How far two edges that should meet may differ, in pixels.
const EVEN: float = 1.0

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
	TitleScreen.light_override = -1
	ArtStages.stage_override = -1
	Settings.set_value("reduced_motion", false)
	get_tree().root.size = _was_size
	Saves.run_service().delete()
	Saves.profile_service().delete()


func _show(words: int, light: int) -> TitleScreen:
	TitleScreen.words_override = words
	TitleScreen.light_override = light
	var title: TitleScreen = _app.show_screen(ScreenId.TITLE, true)
	await await_idle_frame()
	await await_idle_frame()
	return title


## The box that holds the cloth's outline on its painting.
func _cloth_box() -> Rect2:
	var box: Rect2 = Rect2(PAGE.cloth[0], Vector2.ZERO)
	for point: Vector2 in PAGE.cloth:
		box = box.expand(point)
	return box


## The cloth as it is painted at a stage, in each of its states: at rest, and under each
## lit picture.
func _grounds(stage: int) -> Dictionary[String, Image]:
	ArtStages.stage_override = stage
	var box: Rect2i = Rect2i(_cloth_box())
	var rest: Image = ArtStages.picture(ScreenKit.ART.title_poster, stage).get_image()
	rest = rest.get_region(box)
	rest.convert(Image.FORMAT_RGBA8)
	var made: Dictionary[String, Image] = {"rest": rest}
	for part: String in [RoomParts.CLOTH_LIT, RoomParts.CLOTH_GLOW]:
		var lit: Image = RoomKit.art(part).get_image()
		lit.convert(Image.FORMAT_RGBA8)
		var over: Image = rest.duplicate()
		over.blend_rect(lit, Rect2i(Vector2i.ZERO, lit.get_size()), Vector2i.ZERO)
		made[part] = over
	return made


func test_typed_words_hang_on_the_cloths_line() -> void:
	for screen_size: Vector2i in ClipCheck.SIZES:
		get_tree().root.size = screen_size
		var title: TitleScreen = await _show(TYPED, RAYS)
		var cloth: ClothButton = title.cloth()
		var type: ClothType = cloth.written() as ClothType
		var where: String = str(screen_size)
		assert_object(type).override_failure_message(where).is_not_null()
		assert_str(type.text).is_equal(tr("title.new_run"))
		assert_int(type.px).is_equal(PAGE.cloth_size)
		# The button's own words are never drawn: the cloth's are the type's.
		assert_str(cloth.text).is_equal(tr("title.new_run"))
		assert_float(cloth.get_theme_color("font_color").a).is_equal(0.0)
		assert_float(cloth.get_theme_color("font_focus_color").a).is_equal(0.0)
		var line: Vector3 = title.poster().line_on_screen(PAGE.cloth_line)
		var outline: PackedVector2Array = cloth.outline_on_screen()
		var reach: float = ScreenKit.CAPITALS * type.px / 2.0 + 8.0
		for share: float in [0.0, 0.25, 0.5, 0.75, 1.0]:
			var across: float = type.size.x * share
			var stands: Vector2 = type.on_line(across)
			var at: Vector2 = type.get_global_transform() * Vector2(across, stands.x)
			var said: String = "%s at %.2f: %s" % [where, share, at]
			assert_float(at.y).override_failure_message(said).is_equal_approx(
				Sag.y(line, at.x), EVEN
			)
			assert_float(stands.y).is_equal_approx(Sag.lean(line, at.x), 0.001)
			# The cloth is all round the letter, over its head and under its foot.
			for off: float in [-reach, reach]:
				var edge: Vector2 = at + Vector2(0.0, off)
				(
					assert_bool(Geometry2D.is_point_in_polygon(edge, outline))
					. override_failure_message(said)
					. is_true()
				)
		# It falls from left to right as the cloth's top does, and sags: it leans down
		# at its start and less, or back, at its end.
		assert_float(type.on_line(0.0).y).is_greater(0.02)
		assert_float(type.on_line(type.size.x).y).is_less(type.on_line(0.0).y - 0.05)
		var middle: float = (type.get_global_transform() * (type.size / 2.0)).x
		assert_float(middle).is_equal_approx(title.poster().on_screen(PAGE.cloth_middle).x, EVEN)


## The type's ink is brushed, not flat: a soot brown the cloth shows through, drier and
## browner as the village spoils, and still read as large words on every ground it meets.
func test_typed_ink_is_brushed_and_reads_on_every_ground() -> void:
	var dry: Dictionary[int, float] = {}
	for stage: int in [0, 9]:
		ArtStages.stage_override = stage
		var title: TitleScreen = await _show(TYPED, RAYS)
		var brushed: ShaderMaterial = title.cloth().written().material as ShaderMaterial
		assert_object(brushed.shader).is_same(ClothType.SHADER)
		var ink: Color = brushed.get_shader_parameter("ink")
		assert_float(ink.a).is_between(0.8, 0.95)
		assert_float(ink.r).is_greater(ink.b)
		assert_float(ink.get_luminance()).is_between(0.05, 0.2)
		dry[stage] = brushed.get_shader_parameter("dry")
	assert_float(dry[0]).is_equal_approx(PAGE.cloth_dry.x, 0.001)
	assert_float(dry[9]).is_equal_approx(PAGE.cloth_dry.y, 0.001)
	var box: Rect2 = _cloth_box()
	var middle: Vector2i = Vector2i(PAGE.cloth_middle - box.position)
	for stage: int in [0, 4, 7]:
		var grounds: Dictionary[String, Image] = _grounds(stage)
		for state: String in grounds:
			var dim: int = 0
			var seen: int = 0
			for x: int in range(middle.x - 105, middle.x + 106, 3):
				for y: int in range(middle.y - 26, middle.y + 27, 3):
					var ground: Color = grounds[state].get_pixel(x, y)
					var inked: Color = ground.lerp(Color(PAGE.cloth_ink, 1.0), PAGE.cloth_ink.a)
					seen += 1
					if Contrast.ratio(ground, inked) < LARGE:
						dim += 1
			var said: String = "stage %d %s: %d of %d too near the ink" % [stage, state, dim, seen]
			assert_float(float(dim) / seen).override_failure_message(said).is_less(0.03)


## The lettering is a picture of ink alone at every stage the painting has, cut to the
## cloth, large on it and clear of its edge, and where its ink is strong it stands off the
## cloth under it as large words must, at rest and under both lit pictures.
func test_lettered_words_are_ink_that_reads_in_every_state() -> void:
	var box: Rect2 = _cloth_box()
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
		var grounds: Dictionary[String, Image] = _grounds(stage)
		var words: Image = RoomKit.art(RoomParts.CLOTH_WORDS).get_image()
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
				var ink: Color = words.get_pixelv(at)
				# Lit, the ink is drawn darker and laid a second time.
				var lit: bool = state != "rest"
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


## The lettering stands clear of the cloth's edge by half a stroke or more, and well clear
## of every hand that holds the cloth, at every stage; and while the lit cloth is still
## light, at the first stages, off the dark woven borders at its two ends.
func test_the_lettering_stands_clear_of_the_cloths_edge_and_the_hands() -> void:
	var box: Rect2 = _cloth_box()
	for stage: int in [0, 4, 7]:
		var glow: Image = _grounds(stage)[RoomParts.CLOTH_GLOW]
		var words: Image = RoomKit.art(RoomParts.CLOTH_WORDS).get_image()
		var least: float = INF
		var hands: float = INF
		var strong: int = 0
		var on_border: int = 0
		for x: int in range(0, words.get_width(), 2):
			for y: int in range(0, words.get_height(), 2):
				if words.get_pixel(x, y).a < 0.3:
					continue
				if words.get_pixel(x, y).a >= 0.6:
					strong += 1
					on_border += 1 if glow.get_pixel(x, y).get_luminance() < BORDER else 0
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
		if stage < 7:
			var share: float = float(on_border) / strong
			var over: String = "stage %d: %.1f%% of its ink over a border" % [stage, share * 100.0]
			assert_float(share).override_failure_message(over).is_less(0.015)


## Lettered, the words are a picture laid exactly over the cloth, under the pointer's
## reach to the cloth itself, with the lit picture under them.
func test_lettered_words_lie_on_the_cloth() -> void:
	for screen_size: Vector2i in ClipCheck.SIZES:
		get_tree().root.size = screen_size
		var title: TitleScreen = await _show(LETTERED, GLOW)
		var cloth: ClothButton = title.cloth()
		var painted: Control = cloth.written()
		assert_object(cloth.lettering()).is_same(RoomKit.art(RoomParts.CLOTH_WORDS))
		assert_int(painted.mouse_filter).is_equal(Control.MOUSE_FILTER_IGNORE)
		# Lit, its ink is drawn darker and laid a second time; at rest, as it was painted.
		assert_vector(cloth.ink_now()).is_equal(PAGE.cloth_lit_ink)
		title.boards()[0].grab_focus()
		await await_idle_frame()
		assert_vector(cloth.ink_now()).is_equal(Vector2(1.0, 0.0))
		cloth.grab_focus()
		assert_float(PAGE.cloth_lit_ink.x).is_less(1.0)
		assert_float(PAGE.cloth_lit_ink.y).is_greater(0.0)
		var lies: Rect2 = painted.get_global_rect()
		var wanted: Rect2 = title.poster().box_on_screen(_cloth_box())
		assert_float(lies.position.distance_to(wanted.position)).is_less(0.05)
		assert_float(lies.end.distance_to(wanted.end)).is_less(0.05)
		assert_int(painted.get_index()).is_greater(0)
		assert_float(cloth.get_theme_color("font_color").a).is_equal(0.0)
		assert_str(cloth.text).is_equal(tr("title.new_run"))


## However its words are made and whichever picture it shows lit, the cloth answers: lit
## with the focus, unlit when a board has it, and a press on it starts a run.
func test_the_cloth_answers_either_way() -> void:
	var pictures: Dictionary[int, String] = {RAYS: RoomParts.CLOTH_LIT, GLOW: RoomParts.CLOTH_GLOW}
	for words: int in [TYPED, LETTERED]:
		for light: int in [RAYS, GLOW]:
			var title: TitleScreen = await _show(words, light)
			var cloth: ClothButton = title.cloth()
			var said: String = "words %d, light %d" % [words, light]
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
	# With nothing forced the page makes them as its data says.
	var own: TitleScreen = await _show(-1, -1)
	assert_bool(own.cloth().lettering() != null).is_equal(PAGE.cloth_lettered)
	var glows: String = RoomParts.CLOTH_GLOW if PAGE.cloth_glows else RoomParts.CLOTH_LIT
	assert_object(own.cloth().lit_picture()).is_same(RoomKit.art(glows))


## The glowing cloth has the sun's light in its middle and no rays: at every stage it is
## lighter in its middle than at its two ends, which are well darker than the cloth at
## rest, and it is found with no colour: its lightness stands off the cloth's at rest on
## the average, its woven borders are darker than anything the cloth at rest holds, and a
## look across it crosses their stripes, a shape the cloth at rest does not have.
func test_the_glowing_cloth_is_lighter_in_its_middle_than_at_its_ends() -> void:
	for stage: int in [0, 4, 7]:
		var grounds: Dictionary[String, Image] = _grounds(stage)
		var glow: Image = grounds[RoomParts.CLOTH_GLOW]
		var rest: Image = grounds["rest"]
		var wide: int = glow.get_width()
		var middle: Rect2i = Rect2i(int(wide * 0.5) - 90, 40, 180, 110)
		var ends: Array[Rect2i] = [Rect2i(30, 40, 80, 110), Rect2i(wide - 130, 40, 80, 110)]
		var lit_middle: float = _light(glow, middle)
		var lit_ends: float = (_light(glow, ends[0]) + _light(glow, ends[1])) / 2.0
		var rest_ends: float = (_light(rest, ends[0]) + _light(rest, ends[1])) / 2.0
		var said: String = (
			"stage %d: middle %.2f (rest %.2f), ends %.2f (rest %.2f)"
			% [stage, lit_middle, _light(rest, middle), lit_ends, rest_ends]
		)
		assert_float(lit_ends).override_failure_message(said).is_less(rest_ends - 0.1)
		assert_float(lit_middle - lit_ends).override_failure_message(said).is_greater(0.2)
		var moved: float = 0.0
		var lit_lights: Array[float] = []
		var rest_lights: Array[float] = []
		# Where the lit picture is whole: inside the cloth's own ink outline.
		var whole: Image = RoomKit.art(RoomParts.CLOTH_GLOW).get_image()
		for x: int in range(0, wide, 3):
			for y: int in range(0, glow.get_height(), 3):
				if whole.get_pixel(x, y).a < 0.99:
					continue
				var lit: float = glow.get_pixel(x, y).get_luminance()
				var was: float = rest.get_pixel(x, y).get_luminance()
				moved += absf(lit - was)
				lit_lights.append(lit)
				rest_lights.append(was)
		lit_lights.sort()
		rest_lights.sort()
		var apart: float = moved / lit_lights.size()
		var darkest: float = lit_lights[int(lit_lights.size() * 0.05)]
		var rest_darkest: float = rest_lights[int(rest_lights.size() * 0.05)]
		var found: String = (
			"stage %d: %.2f apart, darkest %.2f (rest %.2f)" % [stage, apart, darkest, rest_darkest]
		)
		assert_float(apart).override_failure_message(found).is_greater(0.1)
		assert_float(darkest).override_failure_message(found).is_less(rest_darkest - 0.15)
		var stripes: int = _stripes(glow)
		var plain: int = _stripes(rest)
		var woven: String = "stage %d: %d stripes across, %d at rest" % [stage, stripes, plain]
		assert_int(stripes).override_failure_message(woven).is_greater_equal(3)
		assert_int(stripes - plain).override_failure_message(woven).is_greater_equal(2)


## How many dark stripes a look across the middle of a cloth crosses: dips in its
## lightness at least STRIPE under the lighter cloth on both sides of them.
func _stripes(cloth: Image) -> int:
	var found: int = 0
	var high: float = 0.0
	var low: float = INF
	for x: int in range(20, cloth.get_width() - 20, 4):
		var light: float = _light(cloth, Rect2i(x, 70, 4, 50))
		if is_inf(low):
			high = maxf(high, light)
			if high - light >= STRIPE:
				low = light
		else:
			low = minf(low, light)
			if light - low >= STRIPE:
				found += 1
				high = light
				low = INF
	return found


## How light a box of a picture is on the average, from 0 to 1.
func _light(picture: Image, box: Rect2i) -> float:
	var sum: float = 0.0
	var seen: int = 0
	for x: int in range(box.position.x, box.end.x, 3):
		for y: int in range(box.position.y, box.end.y, 3):
			sum += picture.get_pixel(x, y).get_luminance()
			seen += 1
	return sum / seen
