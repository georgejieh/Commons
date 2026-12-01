extends GdUnitTestSuite
## The title cloth's lit pictures (ADR 0045), read as images at every stage the painting
## has. The rays are told from the cloth at rest by lightness and pattern. The glow has no
## rays: it is the same cloth with light in it, lighter than the cloth at rest with the
## painting's folds kept, its woven borders a shape found with no colour, and at the last
## stage its stains, its eye and its hands plain. Held down it stands under the cloth at
## rest. The tool that cuts them and the page agree on the cloth's outline.

const PAGE: TitlePage = TitlePoster.PAGE
## How far under the cloth beside it a woven stripe's lightness dips, at the least.
const STRIPE: float = 0.06
## How much lighter the lit cloth is than the cloth at rest, on the average, at the least.
const LIGHTER: float = 0.04
## How far a fold of the painting dips under the cloth beside it, at the least, to count
## as one, and how far the lit cloth dips at the painting's folds on the average.
const FOLD: float = 0.08
const FOLD_KEPT: float = 0.1
## How far the lightest tenth of the last stage's lit cloth stands from its darkest, across
## its middle: its eye and hands are plain.
const MARKED: float = 0.25
## How far under the cloth at rest the cloth held down stands, at the least: 15 grey levels.
const HELD_UNDER: float = 0.06
## How far the lit cloth's lightness stands from the cloth's at rest, on the average, and
## how far its lighter rays stand from its darker, each as a share of white: enough to
## find it in a copy with no colour.
const TOLD: float = 0.06
const RAYS: float = 0.15


func after_test() -> void:
	ArtStages.stage_override = -1


## The lit cloth is a picture painted for it at every stage the painting has, and it is
## told from the cloth at rest by lightness and pattern, never by colour alone: over the
## cloth its lightness moves by a good part of the scale, in broad rays lighter and darker
## than one another. The tool that cuts it and the page agree on the cloth's outline.
func test_the_lit_cloth_is_painted_for_every_stage_and_told_by_lightness() -> void:
	var box: Rect2 = Rect2(PAGE.cloth[0], Vector2.ZERO)
	for point: Vector2 in PAGE.cloth:
		box = box.expand(point)
	var files: Dictionary[int, String] = {}
	for stage: int in [0, 3, 4, 6, 7, 9]:
		ArtStages.stage_override = stage
		var lit: Texture2D = RoomKit.art(RoomParts.CLOTH_LIT)
		files[stage] = lit.resource_path
		var painted: Image = lit.get_image()
		var rest: Image = ArtStages.picture(ScreenKit.ART.title_poster, stage).get_image()
		var moved: float = 0.0
		var lights: Array[float] = []
		for x: int in range(0, painted.get_width(), 3):
			for y: int in range(0, painted.get_height(), 3):
				var shown: Color = painted.get_pixel(x, y)
				if shown.a < 0.99:
					continue
				var was: Color = rest.get_pixelv(Vector2i(box.position) + Vector2i(x, y))
				moved += absf(shown.get_luminance() - was.get_luminance())
				lights.append(shown.get_luminance())
		lights.sort()
		var said: String = "stage %d" % stage
		assert_int(lights.size()).override_failure_message(said).is_greater(5000)
		assert_float(moved / lights.size()).override_failure_message(said).is_greater(TOLD)
		var rays: float = lights[int(lights.size() * 0.9)] - lights[int(lights.size() * 0.1)]
		assert_float(rays).override_failure_message(said).is_greater(RAYS)
	assert_str(files[0]).is_equal("res://data/ui/atlas/title/ui_title_cloth_lit_s0.tres")
	assert_str(files[3]).is_equal(files[0])
	assert_str(files[4]).is_equal("res://data/ui/atlas/title/ui_title_cloth_lit_s4.tres")
	assert_str(files[6]).is_equal(files[4])
	assert_str(files[7]).is_equal("res://data/ui/atlas/title/ui_title_cloth_lit.tres")
	assert_str(files[9]).is_equal(files[7])
	var data: Dictionary = JSON.parse_string(
		FileAccess.get_file_as_string("res://tools/title_parts.json")
	)
	var cut: Array = data["paintings"]["cloth_lit"]["outline"]
	assert_int(cut.size()).is_equal(PAGE.cloth.size())
	for index: int in cut.size():
		assert_vector(Vector2(cut[index][0], cut[index][1])).is_equal(PAGE.cloth[index])


## The glowing cloth has the sun behind it and no rays. At every stage it is lighter than
## the cloth at rest, as a lit board is lighter than a board at rest, and it is found with
## no colour: its lightness stands off the cloth's at rest on the average, and a look
## across it crosses the dark stripes of its woven borders, a shape the cloth at rest
## does not have.
func test_the_glowing_cloth_is_lighter_than_at_rest_and_shows_its_borders() -> void:
	for stage: int in [0, 4, 7]:
		var grounds: Dictionary[String, Image] = ClothArt.grounds(stage)
		var glow: Image = grounds[RoomParts.CLOTH_GLOW]
		var rest: Image = grounds["rest"]
		# Where the lit picture is whole: inside the cloth's own ink outline.
		var whole: Image = RoomKit.art(RoomParts.CLOTH_GLOW).get_image()
		var moved: float = 0.0
		var lit_sum: float = 0.0
		var rest_sum: float = 0.0
		var seen: int = 0
		for x: int in range(0, glow.get_width(), 3):
			for y: int in range(0, glow.get_height(), 3):
				if whole.get_pixel(x, y).a < 0.99:
					continue
				var lit: float = glow.get_pixel(x, y).get_luminance()
				var was: float = rest.get_pixel(x, y).get_luminance()
				moved += absf(lit - was)
				lit_sum += lit
				rest_sum += was
				seen += 1
		var said: String = (
			"stage %d: lit %.2f, rest %.2f, %.2f apart"
			% [stage, lit_sum / seen, rest_sum / seen, moved / seen]
		)
		assert_float(lit_sum / seen).override_failure_message(said).is_greater_equal(
			rest_sum / seen + LIGHTER
		)
		assert_float(moved / seen).override_failure_message(said).is_greater(0.09)
		# Held down, the lit picture is darkened to stand under the cloth at rest.
		var held: float = lit_sum / seen * (1.0 - PAGE.cloth_press)
		var pressed: String = "stage %d: held %.2f, rest %.2f" % [stage, held, rest_sum / seen]
		assert_float(held).override_failure_message(pressed).is_less(rest_sum / seen - HELD_UNDER)
		var stripes: int = _stripes(glow)
		var plain: int = _stripes(rest)
		var woven: String = "stage %d: %d stripes across, %d at rest" % [stage, stripes, plain]
		assert_int(stripes).override_failure_message(woven).is_greater_equal(2)
		assert_int(stripes - plain).override_failure_message(woven).is_greater_equal(2)


## The lit cloth is the same cloth with light in it. Where the painting has a fold, a
## crease or a stain, darker than the cloth beside it, the lit cloth has it too. And from
## the last stage it is not bleached clean: across its middle, where its eye looks out and
## hands press against it, its lightness ranges widely, as the first stage's does not.
func test_the_lit_cloth_keeps_the_paintings_folds_and_the_last_stages_marks() -> void:
	var spread: Dictionary[int, float] = {}
	for stage: int in [0, 4, 7]:
		var grounds: Dictionary[String, Image] = ClothArt.grounds(stage)
		var glow: Image = grounds[RoomParts.CLOTH_GLOW]
		var rest: Image = grounds["rest"]
		var whole: Image = RoomKit.art(RoomParts.CLOTH_GLOW).get_image()
		var dip: float = 0.0
		var folds: int = 0
		var lights: Array[float] = []
		for x: int in range(8, glow.get_width() - 8, 3):
			for y: int in range(8, glow.get_height() - 8, 3):
				if whole.get_pixel(x, y).a < 0.99:
					continue
				var lit: float = glow.get_pixel(x, y).get_luminance()
				if x > 80 and x < glow.get_width() - 80:
					lights.append(lit)
				var beside: Rect2i = Rect2i(x - 6, y - 6, 13, 13)
				if rest.get_pixel(x, y).get_luminance() > ClothArt.light(rest, beside) - FOLD:
					continue
				folds += 1
				dip += ClothArt.light(glow, beside) - lit
		var said: String = (
			"stage %d: %d fold points, %.3f under the cloth beside them"
			% [stage, folds, dip / maxi(folds, 1)]
		)
		assert_int(folds).override_failure_message(said).is_greater(100)
		assert_float(dip / folds).override_failure_message(said).is_greater_equal(FOLD_KEPT)
		lights.sort()
		spread[stage] = lights[int(lights.size() * 0.9)] - lights[int(lights.size() * 0.1)]
	var marks: String = "middle's range of lightness: %s" % [spread]
	assert_float(spread[7]).override_failure_message(marks).is_greater_equal(MARKED)
	assert_float(spread[7]).override_failure_message(marks).is_greater(spread[0] * 2.0)


## How many dark stripes a look across the middle of a cloth crosses: dips in its
## lightness at least STRIPE under the lighter cloth on both sides of them.
func _stripes(cloth: Image) -> int:
	var found: int = 0
	var high: float = 0.0
	var low: float = INF
	for x: int in range(20, cloth.get_width() - 20, 4):
		var light: float = ClothArt.light(cloth, Rect2i(x, 70, 4, 50))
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
