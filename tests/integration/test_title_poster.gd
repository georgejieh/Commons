extends GdUnitTestSuite
## The title's poster (ADR 0044) at every text size and both windows: the name and the line
## under it stand in the banner's calm and hang as it sags, the cloth's words stand in its
## calm and lean with it, the boards hang on their post with their words in clear wood and
## off every face, and the painting, the boards and the grounds under the words are the
## corruption stage's.

const SEED: int = 5311
const PAGE: TitlePage = TitlePoster.PAGE
## How far two gaps that should match may differ, in pixels.
const EVEN: float = 1.5
## The least room between the name's ink and the line under it, as a share of the line's
## size.
const LINE_ROOM: float = 0.6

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


## A profile with a run saved and the arrival behind it: the fullest title.
func _full() -> void:
	_app.new_run(SEED)
	ProfileSeen.mark(Saves.profile_service(), ProfileSeen.TUTORIAL)


## Every text size at every window, as "level size".
func _each() -> Array[Array]:
	var made: Array[Array] = []
	for level: int in TextSize.count():
		for screen_size: Vector2i in ClipCheck.SIZES:
			made.append([level, screen_size])
	return made


func _at(pair: Array) -> String:
	Settings.set_value(TextSize.SETTING, int(pair[0]))
	get_tree().root.size = pair[1]
	return "text size %d at %s" % [pair[0], pair[1]]


## The name and the line under it stand inside the banner's cloth, clear of its rope and of
## its gold band with a little more room under their feet, and clear of each other,
## wherever the cloth sags.
func test_the_lettering_stands_in_the_banners_calm_at_every_size() -> void:
	for pair: Array in _each():
		var where: String = _at(pair)
		var title: TitleScreen = await _show()
		var poster: TitlePoster = title.poster()
		var top: Vector3 = poster.line_on_screen(PAGE.banner_top)
		var foot: Vector3 = poster.line_on_screen(PAGE.banner_foot)
		var word: TitleWord = title.word()
		var line: BannerLine = title.line()
		var least: int = PAGE.line_size
		assert_int(line.px).override_failure_message(where).is_between(least, TextSize.px(least))
		assert_float(line.size.x).override_failure_message(where).is_less_equal(
			(
				poster.on_screen(Vector2(PAGE.banner_span.y, 0.0)).x
				- poster.on_screen(Vector2(PAGE.banner_span.x, 0.0)).x
			)
		)
		# Every letter of the name is clear under the rope by its own head, a capital's or
		# a small letter's, and the line's two ends are clear over the gold band.
		for letter: int in word.text.length():
			var x: float = word.letter_middle(letter)
			var head: float = word.position.y + word.on_line(x).x - word.reach_over(letter)
			var over: float = head - Sag.y(top, word.position.x + x)
			var said: String = "%s: %.1f over %s" % [where, over, word.text[letter]]
			assert_float(over).override_failure_message(said).is_greater_equal(PAGE.banner_clear)
		for share: float in [0.0, 0.5, 1.0]:
			var at_line: float = line.position.x + line.size.x * share
			var line_y: float = line.position.y + line.on_line(line.size.x * share).x
			var under: float = Sag.y(foot, at_line) - line_y - line.ink_height() / 2.0
			var said: String = "%s at %.1f: %.1f under" % [where, share, under]
			assert_float(under).override_failure_message(said).is_greater_equal(PAGE.banner_clear)
		# At the banner's middle the lettering stands over the middle of the cloth by as
		# much as the page asks, a capital's head counted, and the line clear of the name.
		var across: float = word.position.x + word.size.x / 2.0
		var name_y: float = word.position.y + word.on_line(word.size.x / 2.0).x
		var under_y: float = line.position.y + line.on_line(line.size.x / 2.0).x
		var above: float = name_y - word.ink_height() / 2.0 - Sag.y(top, across)
		var below: float = Sag.y(foot, across) - under_y - line.ink_height() / 2.0
		var more: float = below - above
		assert_float(more).override_failure_message(where).is_greater(0.0)
		assert_float(absf(more - 2.0 * PAGE.banner_rise)).override_failure_message(where).is_less(
			EVEN
		)
		var between: float = under_y - line.ink_height() / 2.0 - name_y - word.ink_height() / 2.0
		assert_float(between).override_failure_message(where).is_equal_approx(PAGE.line_gap, 0.5)
		# The larger the line is set, the more room it wants under the name: both are
		# heavy type edged in ink, and at less they read as touching.
		var room: String = "%s: %.1f px under the name, line %d px" % [where, between, line.px]
		assert_float(between).override_failure_message(room).is_greater_equal(LINE_ROOM * line.px)
		assert_int(line.px).override_failure_message(where).is_equal(TextSize.px(least))
		assert_float(absf(across - line.position.x - line.size.x / 2.0)).is_less(EVEN)


## The name leans as the cloth does: uphill at its left end and downhill at its right.
func test_the_name_hangs_as_the_banner_sags() -> void:
	var title: TitleScreen = await _show()
	var word: TitleWord = title.word()
	assert_float(word.on_line(0.0).y).is_greater(0.02)
	assert_float(word.on_line(word.size.x).y).is_less(-0.01)
	assert_float(word.on_line(0.0).x).is_less(word.on_line(word.size.x / 2.0).x - 10.0)
	assert_bool(title.get_global_rect().encloses(word.get_global_rect())).is_true()
	var face: Font = ScreenKit.DISPLAY_BOLD
	var type: Vector2 = face.get_string_size(word.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, word.px)
	assert_int(word.px).is_equal(PAGE.name_size)
	assert_float(word.size.x).is_greater_equal(type.x)


## The cloth's words stand on the middle of its calm and lean as it does, with the cloth
## all round them.
func test_the_cloths_words_stand_in_its_calm_and_lean_with_it() -> void:
	for pair: Array in _each():
		var where: String = _at(pair)
		var title: TitleScreen = await _show()
		var cloth: ClothButton = title.cloth()
		var calm: Vector2 = title.poster().on_screen(PAGE.cloth_middle)
		var font: Font = cloth.get_theme_font("font")
		var px: int = cloth.get_theme_font_size("font_size")
		assert_int(px).is_equal(PAGE.cloth_size)
		assert_float(cloth.rotation_degrees).is_equal_approx(PAGE.cloth_lean, 0.001)
		var words: Vector2 = Vector2(
			font.get_string_size(cloth.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x,
			ScreenKit.CAPITALS * px
		)
		var content: Rect2 = Rect2(Vector2.ZERO, cloth.size)
		var style: StyleBox = cloth.get_theme_stylebox("normal")
		content = content.grow_individual(
			-style.content_margin_left,
			-style.content_margin_top,
			-style.content_margin_right,
			-style.content_margin_bottom
		)
		var middle: Vector2 = cloth.get_global_transform() * content.get_center()
		var off: String = "%s: words at %s, calm at %s" % [where, middle, calm]
		assert_float(middle.distance_to(calm)).override_failure_message(off).is_less(EVEN)
		# The words' corners, leaning, are on the cloth with room to spare.
		var outline: PackedVector2Array = cloth.outline_on_screen()
		var spare: float = 16.0
		for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			var reach: Vector2 = (words / 2.0 + Vector2(spare, spare)) * corner
			var point: Vector2 = calm + reach.rotated(cloth.rotation)
			(
				assert_bool(Geometry2D.is_point_in_polygon(point, outline))
				. override_failure_message("%s: %s off the cloth" % [where, point])
				. is_true()
			)


## Each board hangs by its nails on the post, the boards alike in size and clear of one
## another, every one on the screen, inside its margin and off every face, and the boards'
## words in one column on the middle of their bodies, clear of the nails and the points, at
## the size the text size asks.
func test_the_boards_hang_on_the_post_with_their_words_in_clear_wood() -> void:
	_full()
	for pair: Array in _each():
		var where: String = _at(pair)
		var title: TitleScreen = await _show()
		var poster: TitlePoster = title.poster()
		var post: float = poster.on_screen(PAGE.post_top).x
		var screen: Rect2 = get_tree().root.get_visible_rect().grow(ClipCheck.SLACK)
		var boards: Array[SignBoard] = title.boards()
		assert_int(boards.size()).is_equal(7)
		var centred: int = 0
		for index: int in boards.size():
			var board: SignBoard = boards[index]
			var said: String = "%s: %s" % [where, board.text]
			var box: Rect2 = board.get_global_rect()
			assert_bool(screen.encloses(box)).override_failure_message(said).is_true()
			assert_float(box.end.x).override_failure_message(said).is_less_equal(
				screen.end.x - ClipCheck.SLACK - PAGE.plank_margin + EVEN
			)
			assert_vector(board.size).override_failure_message(said).is_equal(boards[0].size)
			var nails: float = box.position.x + board.nail_at(box.size.y)
			assert_float(absf(nails - post)).override_failure_message(said).is_less(EVEN)
			assert_int(board.get_theme_font_size("font_size")).is_equal(
				TextSize.px(CommonsTheme.STYLE.button_size)
			)
			var font: Font = board.get_theme_font("font")
			var px: int = board.get_theme_font_size("font_size")
			var wide: float = (
				font.get_string_size(board.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x
			)
			var wood: Rect2 = board.clear_wood()
			var style: StyleBox = board.get_theme_stylebox("normal")
			# The words stand where the button sets them: in the post's one column, which
			# is the middle of the boards' body wherever the screen has the room.
			var span: Vector2 = board.words_span()
			var set_at: float = style.content_margin_left + board.size.x
			set_at = (set_at - style.content_margin_right) / 2.0
			assert_float((span.x + span.y) / 2.0).is_equal_approx(set_at, 0.01)
			assert_float(span.y - span.x).is_equal_approx(wide, 0.01)
			var first: Vector2 = boards[0].words_span()
			var column: String = (
				"%s: %.1f px off the column" % [said, (span.x + span.y - first.x - first.y) / 2.0]
			)
			assert_float(span.x + span.y).override_failure_message(column).is_equal_approx(
				first.x + first.y, 0.02
			)
			var off_middle: float = (span.x + span.y) / 2.0 - wood.end.x / 2.0
			var placed: String = "%s: %.1f px off the body's middle" % [said, off_middle]
			assert_float(off_middle).override_failure_message(placed).is_greater_equal(-0.01)
			centred += 1 if absf(off_middle) < 0.01 else 0
			var lead: float = span.x - wood.position.x
			var tail: float = wood.end.x - span.y
			assert_float(lead).override_failure_message(said).is_greater_equal(
				PAGE.plank_inset.x - 0.01
			)
			assert_float(tail).override_failure_message(said).is_greater_equal(
				PAGE.plank_inset.y - 0.01
			)
			# The words stand a little over the board's middle, their capitals in it.
			var lift: float = (style.content_margin_bottom - style.content_margin_top) / 2.0
			assert_float(lift).is_equal_approx(PAGE.plank_rise * box.size.y, 0.01)
			var baseline: float = box.size.y / 2.0 - lift
			baseline += (font.get_ascent(px) - font.get_descent(px)) / 2.0
			var over_caps: float = baseline - ScreenKit.CAPITALS * px
			var under_caps: float = box.size.y - baseline
			assert_float(under_caps).override_failure_message(said).is_greater_equal(
				over_caps - 1.0
			)
			assert_float(box.size.y).is_greater_equal(font.get_height(px))
			if index > 0:
				# Between two boards there is room for a lit board's glow, and for a
				# board's point to lift under the hand and still stand clear.
				var gap: float = box.position.y - boards[index - 1].get_global_rect().end.y
				var glow: float = RoomKit.ROOM.glow_reach * PAGE.plank_glow
				assert_float(gap).override_failure_message(said).is_greater_equal(glow)
				var reach: float = box.size.x - board.nail_at(box.size.y)
				var tip_up: float = reach * sin(deg_to_rad(PAGE.plank_swing))
				assert_float(gap - tip_up).override_failure_message(said).is_greater_equal(4.0)
			for face: Rect2 in PAGE.faces:
				var on_face: bool = box.intersects(poster.box_on_screen(face))
				assert_bool(on_face).override_failure_message(said).is_false()
		# The column is the middle of the boards' body, unless the boards already reach
		# the screen's margin and can be no longer.
		var at_margin: bool = (
			boards[0].get_global_rect().end.x
			> get_tree().root.get_visible_rect().end.x - PAGE.plank_margin - EVEN
		)
		if not at_margin:
			assert_int(centred).override_failure_message(where).is_equal(boards.size())
		# The first board hangs under the post's top, and none reaches the cloth.
		var top: float = poster.on_screen(PAGE.post_top).y
		assert_float(boards[0].get_global_rect().position.y).is_greater(top)
		var cloth: Rect2 = title.cloth().get_global_rect()
		assert_float(boards[0].get_global_rect().position.x).is_greater(cloth.end.x)
		for face: Rect2 in PAGE.faces:
			var outline: PackedVector2Array = title.cloth().outline_on_screen()
			var shown: Rect2 = poster.box_on_screen(face)
			for point: Vector2 in outline:
				assert_bool(shown.has_point(point)).override_failure_message(where).is_false()


## The painting and the boards are the art stage's: the poster changes at stages 4 and 7,
## the boards at 6, and the lettering does not move.
func test_the_painting_and_the_boards_are_the_stages() -> void:
	var paintings: Dictionary[int, String] = {}
	var planks: Dictionary[int, String] = {}
	var cards: Dictionary[int, String] = {}
	var hung: Dictionary[int, Rect2] = {}
	for stage: int in [0, 3, 4, 6, 7, 9]:
		ArtStages.stage_override = stage
		var title: TitleScreen = await _show()
		paintings[stage] = title.poster().art.resource_path
		planks[stage] = RoomKit.art(RoomParts.PLANKS[0]).resource_path
		cards[stage] = RoomKit.art(RoomParts.FILE_CARD).resource_path
		hung[stage] = title.word().get_global_rect()
		assert_vector(title.poster().art.get_size()).is_equal(Vector2(1672, 941))
	assert_str(paintings[0]).is_equal("res://art/backdrops/stages/title_poster_s0.png")
	assert_str(paintings[3]).is_equal(paintings[0])
	assert_str(paintings[4]).is_equal("res://art/backdrops/stages/title_poster_s4.png")
	assert_str(paintings[6]).is_equal(paintings[4])
	assert_str(paintings[7]).is_equal("res://art/backdrops/title_poster.png")
	assert_str(paintings[9]).is_equal(paintings[7])
	assert_str(planks[0]).is_equal("res://data/ui/atlas/title/ui_title_plank_1_s0.tres")
	assert_str(planks[4]).is_equal(planks[0])
	assert_str(planks[6]).is_equal("res://data/ui/atlas/title/ui_title_plank_1.tres")
	assert_str(planks[9]).is_equal(planks[6])
	assert_str(cards[0]).is_equal("res://data/ui/atlas/title/ui_title_file_card_s0.tres")
	assert_str(cards[4]).is_equal(cards[0])
	assert_str(cards[6]).is_equal("res://data/ui/atlas/title/ui_title_file_card.tres")
	assert_str(cards[9]).is_equal(cards[6])
	assert_bool(hung[9] == hung[0]).is_true()


## What the page letters on stays readable on every painting: the cloth's calm, at rest
## and lit, is light enough for ink on the worst patch its words cross, and under the
## banner's lettering there is nothing but red cloth, which the letters' ink or their
## gold stands off.
func test_the_paintings_keep_their_grounds_calm_under_the_words() -> void:
	var corner: Vector2 = PAGE.cloth[0]
	for point: Vector2 in PAGE.cloth:
		corner = corner.min(point)
	for stage: int in [0, 4, 7]:
		var painting: Image = ArtStages.picture(ScreenKit.ART.title_poster, stage).get_image()
		ArtStages.stage_override = stage
		var lit: Image = RoomKit.art(RoomParts.CLOTH_LIT).get_image()
		var worst_cloth: float = INF
		var worst_lit: float = INF
		for x: int in range(-110, 111, 10):
			for y: int in range(-28, 29, 7):
				var off: Vector2 = Vector2(x, y).rotated(deg_to_rad(PAGE.cloth_lean))
				var ground: Color = _patch(painting, Vector2i(PAGE.cloth_middle + off))
				worst_cloth = minf(worst_cloth, Contrast.ratio(ScreenKit.INK, ground))
				var shining: Color = _patch(lit, Vector2i(PAGE.cloth_middle + off - corner))
				worst_lit = minf(worst_lit, Contrast.ratio(ScreenKit.INK, shining))
		var cloth: String = "stage %d cloth" % stage
		assert_float(worst_cloth).override_failure_message(cloth).is_greater_equal(Contrast.READS)
		var lit_cloth: String = "stage %d lit cloth: %.2f" % [stage, worst_lit]
		assert_float(worst_lit).override_failure_message(lit_cloth).is_greater_equal(Contrast.READS)
		var middle: Vector3 = (PAGE.banner_top + PAGE.banner_foot) / 2.0
		for x: int in range(int(PAGE.banner_span.x) + 40, int(PAGE.banner_span.y) - 40, 12):
			for drop: int in [-60, -30, 0, 30, 60]:
				var ground: Color = _patch(painting, Vector2i(x, int(Sag.y(middle, x)) + drop))
				var said: String = "stage %d banner at %d, %d: %s" % [stage, x, drop, ground]
				# No ray, hand or cloud crosses the banner's cloth: it is red there.
				var red: bool = ground.r > ground.g * 1.5 and ground.r > ground.b * 1.5
				assert_bool(red).override_failure_message(said).is_true()
				# A letter is gold inside a wide line of ink: one of the two stands off the
				# cloth as a large shape must, however bright or dark the red has gone.
				var off: float = maxf(
					Contrast.ratio(ScreenKit.GOLD, ground), Contrast.ratio(ScreenKit.INK, ground)
				)
				assert_float(off).override_failure_message(said).is_greater_equal(3.0)
		assert_float(Contrast.ratio(ScreenKit.GOLD, ScreenKit.INK)).is_greater_equal(Contrast.READS)
		assert_float(Contrast.ratio(ScreenKit.PAPER, ScreenKit.INK)).is_greater_equal(
			Contrast.READS
		)


## Under their words the boards are calm wood at both of their stages: ink reads on all
## but a speck of the ground the largest words can take.
func test_the_boards_keep_calm_wood_under_their_words() -> void:
	for stage: int in [0, 9]:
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
			var dim: int = 0
			for x: int in range(band.position.x, band.end.x):
				for y: int in range(band.position.y, band.end.y):
					if Contrast.ratio(ScreenKit.INK, wood.get_pixel(x, y)) < Contrast.READS:
						dim += 1
			var share: float = float(dim) / band.get_area()
			var said: String = (
				"stage %d %s: %.2f%% of its ground too dark" % [stage, plank, share * 100.0]
			)
			assert_float(share).override_failure_message(said).is_less(0.002)


## The middle colour of a small patch of a painting, so one speck of print is not the ground.
func _patch(painting: Image, at: Vector2i) -> Color:
	var sum: Color = Color(0, 0, 0, 0)
	for x: int in range(-2, 3):
		for y: int in range(-2, 3):
			sum += painting.get_pixelv(at + Vector2i(x, y))
	return Color(sum.r / 25.0, sum.g / 25.0, sum.b / 25.0, 1.0)
