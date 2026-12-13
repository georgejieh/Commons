extends GdUnitTestSuite
## The title cloth's lit picture, checked as an image at every painting stage. It is the cloth
## at rest with light added: lighter overall, following the same light and dark areas and
## folds, and showing the stains, eye and hands at the last stage. Held down it is darker than
## the cloth at rest. The cutting tool and the page agree on the cloth's outline.

const PAGE: TitlePage = TitlePoster.PAGE
## Minimum correlation between the lit cloth's lightness and the cloth at rest, point for
## point, so the lit picture is that cloth and not another. PLAIN is the same minimum before
## the last stage, where the light must add no stripe, border or pattern of its own.
const SAME: float = 0.7
const PLAIN: float = 0.9
## Minimum average amount by which the lit cloth is lighter than the cloth at rest.
const LIGHTER: float = 0.04
## Minimum dip below the surrounding cloth for a painted point to count as a fold, and the
## minimum average dip the lit cloth keeps at those folds.
const FOLD: float = 0.08
const FOLD_KEPT: float = 0.1
## Minimum spread between the lightest and darkest tenths of the last stage's lit cloth across
## its middle, which shows its eye and hands.
const MARKED: float = 0.25
## Minimum amount by which the held cloth is darker than the cloth at rest (15 grey levels).
const HELD_UNDER: float = 0.06
## Minimum and maximum lightness of the held cloth as a share of the lit cloth.
const HELD_SHARE: Vector2 = Vector2(0.66, 0.74)
## Minimum step down from red to green and from green to blue in the press colour, which
## makes it a warm brown.
const WARM: float = 0.1
## Minimum average lightness difference between the lit cloth and the cloth at rest, as a
## share of white; enough to tell them apart in grayscale.
const TOLD: float = 0.09


func after_test() -> void:
	ArtStages.stage_override = -1


## The lit cloth has its own picture at every painting stage, and the cutting tool and the
## page agree on the cloth's outline.
func test_the_lit_cloth_is_painted_for_every_stage() -> void:
	var files: Dictionary[int, String] = {}
	for stage: int in [0, 3, 4, 6, 7, 9]:
		ArtStages.stage_override = stage
		var lit: Texture2D = RoomKit.art(RoomParts.CLOTH_GLOW)
		files[stage] = lit.resource_path
		assert_vector(lit.get_size()).is_equal(ClothArt.box().size)
	assert_str(files[0]).is_equal("res://data/ui/atlas/title/ui_title_cloth_glow_s0.tres")
	assert_str(files[3]).is_equal(files[0])
	assert_str(files[4]).is_equal("res://data/ui/atlas/title/ui_title_cloth_glow_s4.tres")
	assert_str(files[6]).is_equal(files[4])
	assert_str(files[7]).is_equal("res://data/ui/atlas/title/ui_title_cloth_glow.tres")
	assert_str(files[9]).is_equal(files[7])
	var data: Dictionary = JSON.parse_string(
		FileAccess.get_file_as_string("res://tools/title_parts.json")
	)
	var cut: Array = data["paintings"]["cloth_glow"]["outline"]
	assert_int(cut.size()).is_equal(PAGE.cloth.size())
	for index: int in cut.size():
		assert_vector(Vector2(cut[index][0], cut[index][1])).is_equal(PAGE.cloth[index])


## At every stage the lit cloth is lighter than the cloth at rest and the difference shows
## in grayscale. It is the same cloth, lit: it is lighter and darker where the rest cloth is,
## and before the last stage adds nothing else, such as a woven border or stripe. Held down,
## it is darker than the rest cloth and shifted warm.
func test_the_lit_cloth_is_lighter_than_at_rest_and_is_the_same_cloth() -> void:
	for stage: int in [0, 4, 7]:
		var grounds: Dictionary[String, Image] = ClothArt.grounds(stage)
		var glow: Image = grounds[RoomParts.CLOTH_GLOW]
		var rest: Image = grounds["rest"]
		# Only pixels where the lit picture is fully opaque, inside the cloth's ink outline.
		var whole: Image = RoomKit.art(RoomParts.CLOTH_GLOW).get_image()
		var moved: float = 0.0
		var lit_sum: float = 0.0
		var rest_sum: float = 0.0
		var seen: int = 0
		var held_sum: float = 0.0
		var lits: PackedFloat32Array = []
		var rests: PackedFloat32Array = []
		for x: int in range(0, glow.get_width(), 3):
			for y: int in range(0, glow.get_height(), 3):
				if whole.get_pixel(x, y).a < 0.99:
					continue
				var lit: float = glow.get_pixel(x, y).get_luminance()
				var rest_luminance: float = rest.get_pixel(x, y).get_luminance()
				moved += absf(lit - rest_luminance)
				lit_sum += lit
				rest_sum += rest_luminance
				held_sum += (glow.get_pixel(x, y) * PAGE.cloth_press).get_luminance()
				seen += 1
				lits.append(lit)
				rests.append(rest_luminance)
		var message: String = (
			"stage %d: lit %.2f, rest %.2f, %.2f apart"
			% [stage, lit_sum / seen, rest_sum / seen, moved / seen]
		)
		assert_float(lit_sum / seen).override_failure_message(message).is_greater_equal(
			rest_sum / seen + LIGHTER
		)
		assert_float(moved / seen).override_failure_message(message).is_greater(TOLD)
		# Held down, the lit picture is darker than the cloth at rest (about three tenths
		# below the lit cloth) and darkened warm, toward brown; a grey would turn it green.
		var held: float = held_sum / seen
		var pressed: String = (
			"stage %d: held %.2f, rest %.2f, lit %.2f"
			% [stage, held, rest_sum / seen, lit_sum / seen]
		)
		assert_float(held).override_failure_message(pressed).is_less(rest_sum / seen - HELD_UNDER)
		assert_float(held / (lit_sum / seen)).override_failure_message(pressed).is_between(
			HELD_SHARE.x, HELD_SHARE.y
		)
		var press: Color = PAGE.cloth_press
		assert_float(press.r - press.g).is_greater_equal(WARM)
		assert_float(press.g - press.b).is_greater_equal(WARM)
		var follows: float = ClothArt.follows(lits, rests)
		var same: String = (
			"stage %d: the lit cloth follows the cloth at rest by %.2f" % [stage, follows]
		)
		assert_float(follows).override_failure_message(same).is_greater_equal(
			SAME if stage >= 7 else PLAIN
		)


## The lit cloth keeps the painting's folds, creases and stains that are darker than the
## cloth beside them. From the last stage it is not bleached clean: across its middle, where
## the eye and hands show, its lightness ranges widely, unlike the first stage.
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
		var message: String = (
			"stage %d: %d fold points, %.3f under the cloth beside them"
			% [stage, folds, dip / maxi(folds, 1)]
		)
		assert_int(folds).override_failure_message(message).is_greater(100)
		assert_float(dip / folds).override_failure_message(message).is_greater_equal(FOLD_KEPT)
		lights.sort()
		spread[stage] = lights[int(lights.size() * 0.9)] - lights[int(lights.size() * 0.1)]
	var marks: String = "middle's range of lightness: %s" % [spread]
	assert_float(spread[7]).override_failure_message(marks).is_greater_equal(MARKED)
	assert_float(spread[7]).override_failure_message(marks).is_greater(spread[0] * 2.0)
