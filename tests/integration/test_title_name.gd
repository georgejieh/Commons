extends GdUnitTestSuite
## The lettering on the title's banner (ADR 0045). The game's name is brushed on it in
## gold, paint alone laid over the banner where the painting has its cloth, at every stage
## the painting has, cut between its letters so it can be pressed letter by letter, and it
## stands off the red as a large shape must. The line under it is the string's own type,
## printed in a pale ink with a thin edge in the banner's shadow colour; it hangs under
## the name's feet, clear over the banner's gold band, at every text size and both windows.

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
## The least the line under the name stands clear of the banner's gold band, in pixels,
## at every text size.
const OVER_BAND: float = 15.0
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


## The name lies where the painting has the banner's cloth, and the line hangs under the
## line its feet stand on by the page's gap, about the banner's middle, as large as the
## text size asks, inside the cloth's calm and clear over its gold band. Only where the
## text is so large that the band would be crowded does it hang nearer the name, by no
## more than the band's room asks and never nearer than the page's least gap.
func test_the_name_lies_on_the_banner_and_the_line_hangs_under_it() -> void:
	for level: int in TextSize.count():
		Settings.set_value(TextSize.SETTING, level)
		for screen_size: Vector2i in ClipCheck.SIZES:
			get_tree().root.size = screen_size
			var where: String = "text size %d at %s" % [level, screen_size]
			var title: TitleScreen = await _show()
			var poster: TitlePoster = title.poster()
			var word: TitleWord = title.word()
			var line: BannerLine = title.line()
			var lies: Rect2 = word.get_global_rect()
			var wanted: Rect2 = poster.box_on_screen(PAGE.name_box)
			assert_float(lies.position.distance_to(wanted.position)).is_less(0.05)
			assert_float(lies.end.distance_to(wanted.end)).is_less(0.05)
			assert_int(line.px).override_failure_message(where).is_equal(
				TextSize.px(PAGE.line_size)
			)
			var left: float = poster.on_screen(Vector2(PAGE.banner_span.x, 0.0)).x
			var right: float = poster.on_screen(Vector2(PAGE.banner_span.y, 0.0)).x
			assert_float(line.size.x).override_failure_message(where).is_less_equal(right - left)
			var middle: float = line.position.x + line.size.x / 2.0
			assert_float(absf(middle - (left + right) / 2.0)).is_less(EVEN)
			var under: Vector3 = poster.line_on_screen(PAGE.name_foot)
			var foot: Vector3 = poster.line_on_screen(PAGE.banner_foot)
			var least: float = INF
			var nearest: float = INF
			for share: float in [0.0, 0.5, 1.0]:
				var x: float = line.position.x + line.size.x * share
				var line_y: float = line.position.y + line.on_line(line.size.x * share).x
				var gap: float = line_y - line.ink_height() / 2.0 - Sag.y(under, x)
				var clear: float = Sag.y(foot, x) - line_y - line.ink_height() / 2.0
				var said: String = (
					"%s at %.1f: %.1f under the name, %.1f over the band"
					% [where, share, gap, clear]
				)
				assert_float(gap).override_failure_message(said).is_between(
					PAGE.line_gap_least - 0.5, PAGE.line_gap + 0.5
				)
				assert_float(clear).override_failure_message(said).is_greater_equal(
					maxf(PAGE.banner_clear, OVER_BAND) - 0.5
				)
				least = minf(least, clear)
				nearest = minf(nearest, gap)
			var why: String = (
				"%s: %.1f under the name with %.1f over the band" % [where, nearest, least]
			)
			var needed: bool = least <= PAGE.banner_clear + 1.0
			(
				assert_bool(nearest >= PAGE.line_gap - 0.5 or needed)
				. override_failure_message(why)
				. is_true()
			)
			if level == 0:
				assert_float(nearest).override_failure_message(why).is_equal_approx(
					PAGE.line_gap, 0.5
				)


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


## The line under the name is printed, not stuck on: a pale ink laid a little thin, so
## the cloth's grain shows through, with a thin edge in the dark red of the banner's own
## shadow, and no paper or white round it. Under it the banner is red at every stage. An
## ink laid thin does not reach 4.5 to 1 on the bright red of the first stages, so the edge
## is what it is read against, by 4.5 to 1 or more; at the last stage the middle of it
## reads on the cloth alone.
func test_the_line_is_printed_ink_with_an_edge_in_the_banners_shadow() -> void:
	var title: TitleScreen = await _show()
	var line: BannerLine = title.line()
	var ink: Color = line.inks()[0]
	var edge: Color = line.inks()[1]
	assert_float(ink.a).is_between(0.85, 0.97)
	assert_float(edge.get_luminance()).is_less(0.15)
	assert_bool(edge.r > edge.g * 3.0 and edge.r > edge.b * 3.0).is_true()
	assert_float(line.edge_width()).is_between(1.0, 2.5)
	var drop: float = (PAGE.line_gap + line.ink_height() / 2.0) / title.poster().zoom()
	for stage: int in [0, 4, 7]:
		var banner: Image = ArtStages.picture(ScreenKit.ART.title_poster, stage).get_image()
		var alone: Array[float] = []
		var edged: float = INF
		for x: int in range(int(PAGE.banner_span.x) + 40, int(PAGE.banner_span.y) - 40, 10):
			for off: float in [-8.0, 0.0, 8.0]:
				var at: Vector2i = Vector2i(x, int(Sag.y(PAGE.name_foot, x) + drop + off))
				var ground: Color = banner.get_pixelv(at)
				var said: String = "stage %d banner at %s: %s" % [stage, at, ground]
				var red: bool = ground.r > ground.g * 1.5 and ground.r > ground.b * 1.5
				assert_bool(red).override_failure_message(said).is_true()
				var printed: Color = ground.lerp(Color(ink, 1.0), ink.a)
				alone.append(Contrast.ratio(printed, ground))
				edged = minf(edged, Contrast.ratio(printed, edge))
		alone.sort()
		var middle: float = alone[int(alone.size() * 0.5)]
		var read: String = (
			"stage %d: %.2f to 1 on the cloth, %.2f on its edge" % [stage, middle, edged]
		)
		assert_float(edged).override_failure_message(read).is_greater_equal(Contrast.READS)
		if stage >= 7:
			assert_float(middle).override_failure_message(read).is_greater_equal(Contrast.READS)
