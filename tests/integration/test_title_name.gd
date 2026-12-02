extends GdUnitTestSuite
## The lettering on the title's banner (ADR 0045). The game's name is brushed on it in
## gold, paint alone laid over the banner where the painting has its cloth, at every stage
## the painting has, cut between its letters so it can be pressed letter by letter, and it
## stands off the red as a large shape must. It sits in the middle of the banner's cloth,
## in the same place at every stage, and nothing is lettered under it.

const SEED: int = 5311
const PAGE: TitlePage = TitlePoster.PAGE
## How far two edges that should meet may differ, in pixels.
const EVEN: float = 1.5
## What a large shape must reach against its ground.
const LARGE: float = 3.0
## The yellowest the name's gold may be, as a hue from 0 to 1: toward the orange gold of
## the banner's fringe beside it (0.10), as far as a large shape's 3 to 1 on the red lets
## it go. The fringe's own gold is 2.6 to 1 there.
const GOLD_WARM: float = 0.125
## How far the cloth over the name's letters may differ from the cloth under them, on
## the average, in the painting's pixels: it sits in the middle.
const MIDDLE: float = 8.0
## The least cloth between the name's paint, runs and all, and the banner's top cord and
## its gold band.
const OFF_BAND: float = 24.0
## How far the box of the letters' bodies may differ from one stage to another, in pixels.
const SAME: int = 2
## The most paint a cut between two letters may cross, as a share of the picture's height,
## and how far under the line the name's feet stand on its paint may run, in the
## painting's pixels.
const CUT: float = 0.1
const RUNS: float = 12.0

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


func _show() -> TitleScreen:
	var title: TitleScreen = _app.show_screen(ScreenId.TITLE, true)
	await await_idle_frame()
	await await_idle_frame()
	return title


## The name lies where the painting has the banner's cloth, at every text size and both
## windows.
func test_the_name_lies_on_the_banner() -> void:
	for level: int in TextSize.count():
		Settings.set_value(TextSize.SETTING, level)
		for screen_size: Vector2i in ClipCheck.SIZES:
			get_tree().root.size = screen_size
			var title: TitleScreen = await _show()
			var lies: Rect2 = title.word().get_global_rect()
			var wanted: Rect2 = title.poster().box_on_screen(PAGE.name_box)
			assert_float(lies.position.distance_to(wanted.position)).is_less(0.05)
			assert_float(lies.end.distance_to(wanted.end)).is_less(0.05)


## The name sits in the middle of the banner's cloth, between its top cord and its gold
## band: as much cloth over its letters as under them. It is in the same place at every
## stage, the bodies of its letters where they are at the first, and the paint that runs
## from them at later stages ends well clear of the band.
func test_the_name_sits_in_the_middle_of_the_cloth_at_every_stage() -> void:
	var bodies: Dictionary[int, Rect2i] = {}
	for stage: int in [0, 4, 7]:
		ArtStages.stage_override = stage
		var paint: Image = RoomKit.art(RoomParts.NAME).get_image()
		var over: Array[float] = []
		var under: Array[float] = []
		for x: int in paint.get_width():
			var top: int = -1
			var foot: int = -1
			var inked: int = 0
			for y: int in paint.get_height():
				if paint.get_pixel(x, y).a > 0.5:
					top = y if top < 0 else top
					foot = y
					inked += 1
			if inked < 20:
				continue
			var at: Vector2 = PAGE.name_box.position + Vector2(x, 0.0)
			over.append(at.y + top - Sag.y(PAGE.banner_top, at.x))
			under.append(Sag.y(PAGE.banner_foot, at.x) - (at.y + foot))
		var mean_over: float = _mean(over)
		var mean_under: float = _mean(under)
		var said: String = (
			"stage %d: %.1f px of cloth over the name (least %.1f), %.1f under (least %.1f)"
			% [stage, mean_over, over.min(), mean_under, under.min()]
		)
		assert_float(absf(mean_over - mean_under)).override_failure_message(said).is_less(MIDDLE)
		assert_float(over.min()).override_failure_message(said).is_greater_equal(OFF_BAND)
		assert_float(under.min()).override_failure_message(said).is_greater_equal(OFF_BAND)
		bodies[stage] = LetterBodies.box(paint)
	var placed: String = "the letters' bodies at each stage: %s" % [bodies]
	for stage: int in [4, 7]:
		var moved: Vector2i = (bodies[stage].position - bodies[0].position).abs()
		var grown: Vector2i = (bodies[stage].end - bodies[0].end).abs()
		assert_int(maxi(moved.x, moved.y)).override_failure_message(placed).is_less_equal(SAME)
		assert_int(maxi(grown.x, grown.y)).override_failure_message(placed).is_less_equal(SAME)


## The name is a picture at every stage the painting has, the size of its box on the
## painting, which the tool that cuts it shares. It is cut between its letters: one box a
## letter, each cut where little paint crosses. Its feet stand on the page's line, and the
## paint that runs from them at later stages hangs only a little under it.
func test_the_name_is_painted_for_every_stage_and_cut_between_its_letters() -> void:
	var title: TitleScreen = await _show()
	var word: TitleWord = title.word()
	assert_str(word.text).is_equal(tr("game.title"))
	assert_str(word.accessibility_name).is_equal(tr("game.title"))
	assert_int(word.letter_count()).is_equal(word.text.length())
	assert_object(word.picture()).is_same(RoomKit.art(RoomParts.NAME))
	for letter: int in word.letter_count():
		assert_float(word.letter_box(letter).size.x).is_greater(word.size.x * 0.05)
		if letter > 0:
			assert_float(word.letter_box(letter).position.x).is_equal_approx(
				word.letter_box(letter - 1).end.x, 0.01
			)
	var data: Dictionary = JSON.parse_string(
		FileAccess.get_file_as_string("res://tools/title_parts.json")
	)
	var corner: Vector2 = Vector2(INF, INF)
	var far: Vector2 = Vector2(-INF, -INF)
	for point: Array in data["paintings"]["name"]["outline"]:
		corner = corner.min(Vector2(point[0], point[1]))
		far = far.max(Vector2(point[0], point[1]))
	assert_vector(corner).is_equal(PAGE.name_box.position)
	assert_vector(far - corner).is_equal(PAGE.name_box.size)
	var files: Dictionary[int, String] = {}
	for stage: int in [0, 3, 4, 6, 7, 9]:
		ArtStages.stage_override = stage
		var art: Texture2D = RoomKit.art(RoomParts.NAME)
		files[stage] = art.resource_path
		assert_vector(art.get_size()).is_equal(PAGE.name_box.size)
		var paint: Image = art.get_image()
		for cut: float in PAGE.name_letters:
			var crossed: int = 0
			for y: int in paint.get_height():
				crossed += 1 if paint.get_pixel(int(cut * paint.get_width()), y).a > 0.5 else 0
			var said: String = "stage %d: %d px of paint at the cut at %.3f" % [stage, crossed, cut]
			assert_float(float(crossed)).override_failure_message(said).is_less_equal(
				CUT * paint.get_height()
			)
		var runs: float = -INF
		for x: int in range(0, paint.get_width(), 6):
			for y: int in range(paint.get_height() - 1, -1, -1):
				if paint.get_pixel(x, y).a > 0.5:
					var at: Vector2 = PAGE.name_box.position + Vector2(x, y)
					runs = maxf(runs, at.y - Sag.y(PAGE.name_foot, at.x))
					break
		var feet: String = "stage %d: paint %.1f px under the name's foot" % [stage, runs]
		assert_float(runs).override_failure_message(feet).is_between(-6.0, RUNS)
	assert_str(files[0]).is_equal("res://data/ui/atlas/title/ui_title_name_s0.tres")
	assert_str(files[3]).is_equal(files[0])
	assert_str(files[4]).is_equal("res://data/ui/atlas/title/ui_title_name_s4.tres")
	assert_str(files[6]).is_equal(files[4])
	assert_str(files[7]).is_equal("res://data/ui/atlas/title/ui_title_name.tres")
	assert_str(files[9]).is_equal(files[7])


## The name's gold stands off the banner under it as a large shape must, at every stage,
## and is a warm gold, toward the fringe's, not a yellow. It is never clean and worsens:
## at each later painting less of its gold is left.
func test_the_names_gold_stands_off_the_banner_and_wears_away() -> void:
	var left: Dictionary[int, int] = {}
	for stage: int in [0, 4, 7]:
		ArtStages.stage_override = stage
		var paint: Image = RoomKit.art(RoomParts.NAME).get_image()
		var banner: Image = ArtStages.picture(ScreenKit.ART.title_poster, stage).get_image()
		var held: Array[float] = []
		var hues: Array[float] = []
		for x: int in range(0, paint.get_width(), 2):
			for y: int in range(0, paint.get_height(), 2):
				var laid: Color = paint.get_pixel(x, y)
				var ground: Color = banner.get_pixelv(
					Vector2i(PAGE.name_box.position) + Vector2i(x, y)
				)
				# The gold, and not the shadow beside it: paint lighter than its ground.
				if laid.a < 0.8 or laid.get_luminance() < ground.get_luminance() + 0.15:
					continue
				held.append(Contrast.ratio(ground, ground.lerp(Color(laid, 1.0), laid.a)))
				hues.append(laid.h)
		held.sort()
		hues.sort()
		var hue: float = hues[int(hues.size() * 0.5)]
		var warm: String = "stage %d: the gold's hue is %.3f" % [stage, hue]
		assert_float(hue).override_failure_message(warm).is_less_equal(GOLD_WARM)
		left[stage] = held.size()
		var middle: float = held[int(held.size() * 0.5)]
		var said: String = "stage %d: gold %.2f to 1 on the banner" % [stage, middle]
		assert_float(middle).override_failure_message(said).is_greater_equal(LARGE)
	var worn: String = "gold left at each stage: %s" % [left]
	assert_int(left[4]).override_failure_message(worn).is_less(left[0])
	assert_int(left[7]).override_failure_message(worn).is_less(left[4])


func _mean(values: Array[float]) -> float:
	var sum: float = 0.0
	for value: float in values:
		sum += value
	return sum / values.size()
