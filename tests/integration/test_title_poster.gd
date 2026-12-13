extends GdUnitTestSuite
## The title's poster at every text size and both window sizes: boards hang on their post with
## their words on clear wood and off every face, and the painting, boards and the grounds under
## the words follow the corruption stage. The banner lettering is covered by test_title_name.gd.

const SEED: int = 5311
const PAGE: TitlePage = TitlePoster.PAGE
## Largest allowed difference, in pixels, between two gaps that should match.
const EVEN: float = 1.5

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


## Creates a profile with a saved run and the tutorial done, which gives the fullest title.
func _full() -> void:
	_app.new_run(SEED)
	ProfileSeen.mark(Saves.profile_service(), ProfileSeen.TUTORIAL)


## Every combination of text size and window size, as [level, screen_size] pairs.
func _each() -> Array[Array]:
	var pairs: Array[Array] = []
	for level: int in TextSize.count():
		for screen_size: Vector2i in ClipCheck.SIZES:
			pairs.append([level, screen_size])
	return pairs


func _at(pair: Array) -> String:
	Settings.set_value(TextSize.SETTING, int(pair[0]))
	get_tree().root.size = pair[1]
	return "text size %d at %s" % [pair[0], pair[1]]


## Each board hangs by its nails on the post; boards are the same size, do not overlap, and
## stay on screen within the margin and off every face. Their words sit on clear wood, clear
## of the nails and points, at the size the text size asks. Word centring is covered by
## test_title_board_true.gd.
func test_the_boards_hang_on_the_post_with_their_words_in_clear_wood() -> void:
	_full()
	for pair: Array in _each():
		var context: String = _at(pair)
		var title: TitleScreen = await _show()
		var poster: TitlePoster = title.poster()
		var post: float = poster.on_screen(PAGE.post_top).x
		var screen: Rect2 = get_tree().root.get_visible_rect().grow(ClipCheck.SLACK)
		var boards: Array[SignBoard] = title.boards()
		assert_int(boards.size()).is_equal(7)
		for index: int in boards.size():
			var board: SignBoard = boards[index]
			var message: String = "%s: %s" % [context, board.text]
			var box: Rect2 = board.get_global_rect()
			assert_bool(screen.encloses(box)).override_failure_message(message).is_true()
			assert_float(box.end.x).override_failure_message(message).is_less_equal(
				screen.end.x - ClipCheck.SLACK - PAGE.plank_margin + EVEN
			)
			assert_vector(board.size).override_failure_message(message).is_equal(boards[0].size)
			var nails: float = box.position.x + board.nail_at(box.size.y)
			assert_float(absf(nails - post)).override_failure_message(message).is_less(EVEN)
			assert_int(board.get_theme_font_size("font_size")).is_equal(
				TextSize.px(PAGE.plank_text)
			)
			var font: Font = board.get_theme_font("font")
			var px: int = board.get_theme_font_size("font_size")
			# The words are on the board's clear wood, leaving at least the margin the page
			# asks for.
			var wood: Rect2 = board.clear_wood()
			var ink: Rect2 = board.words_ink()
			assert_bool(wood.encloses(ink)).override_failure_message(message).is_true()
			var spare: float = wood.size.x - ink.size.x
			assert_float(spare).override_failure_message(message).is_greater_equal(
				PAGE.plank_inset.x + PAGE.plank_inset.y - 2.0
			)
			assert_float(box.size.y).is_greater_equal(font.get_height(px))
			if index > 0:
				# The gap between boards fits a lit board's glow and leaves room for a board's
				# point to lift while still clear of the next.
				var gap: float = box.position.y - boards[index - 1].get_global_rect().end.y
				var glow: float = RoomKit.ROOM.glow_reach * PAGE.plank_glow
				assert_float(gap).override_failure_message(message).is_greater_equal(glow)
				var reach: float = box.size.x - board.nail_at(box.size.y)
				var tip_up: float = reach * sin(deg_to_rad(PAGE.plank_swing))
				assert_float(gap - tip_up).override_failure_message(message).is_greater_equal(4.0)
			for face: Rect2 in PAGE.faces:
				var on_face: bool = box.intersects(poster.box_on_screen(face))
				assert_bool(on_face).override_failure_message(message).is_false()
		# The first board hangs below the post's top, and none reaches the cloth.
		var top: float = poster.on_screen(PAGE.post_top).y
		assert_float(boards[0].get_global_rect().position.y).is_greater(top)
		var cloth: Rect2 = title.cloth().get_global_rect()
		assert_float(boards[0].get_global_rect().position.x).is_greater(cloth.end.x)
		for face: Rect2 in PAGE.faces:
			var outline: PackedVector2Array = title.cloth().outline_on_screen()
			var shown: Rect2 = poster.box_on_screen(face)
			for point: Vector2 in outline:
				assert_bool(shown.has_point(point)).override_failure_message(context).is_false()


## The painting and boards follow the art stage: the poster changes at stages 4 and 7, the
## boards at 6, and the lettering does not change.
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


## The surfaces the page letters on stay readable in every painting: the cloth, at rest and
## lit, is light enough for ink on the worst patch its words cross, and under the banner's
## lettering there is only red cloth.
func test_the_paintings_keep_their_grounds_calm_under_the_words() -> void:
	var corner: Vector2 = PAGE.cloth[0]
	for point: Vector2 in PAGE.cloth:
		corner = corner.min(point)
	for stage: int in [0, 4, 7]:
		var painting: Image = ArtStages.picture(ScreenKit.ART.title_poster, stage).get_image()
		ArtStages.stage_override = stage
		var lit: Image = RoomKit.art(RoomParts.CLOTH_GLOW).get_image()
		var worst_cloth: float = INF
		var worst_lit: float = INF
		for x: int in range(-110, 111, 10):
			for y: int in range(-28, 29, 7):
				var off: Vector2 = Vector2(x, y)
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
				var message: String = "stage %d banner at %d, %d: %s" % [stage, x, drop, ground]
				# Nothing crosses the banner's cloth, so it is red there.
				var red: bool = ground.r > ground.g * 1.5 and ground.r > ground.b * 1.5
				assert_bool(red).override_failure_message(message).is_true()


## Under their words the boards are plain wood at both stages: ink is readable on all but a
## speck of the ground the largest words can take.
func test_the_boards_keep_calm_wood_under_their_words() -> void:
	for stage: int in [0, 9]:
		ArtStages.stage_override = stage
		for plank: String in RoomParts.PLANKS:
			var wood: Image = RoomKit.art(plank).get_image()
			var band: Rect2i = PlankWood.words_ground(plank, PAGE)
			var dim: int = 0
			for x: int in range(band.position.x, band.end.x):
				for y: int in range(band.position.y, band.end.y):
					if Contrast.ratio(ScreenKit.INK, wood.get_pixel(x, y)) < Contrast.READS:
						dim += 1
			var share: float = float(dim) / band.get_area()
			var message: String = (
				"stage %d %s: %.2f%% of its ground too dark" % [stage, plank, share * 100.0]
			)
			assert_float(share).override_failure_message(message).is_less(0.002)


## Average colour of a 5x5 patch of a painting around `origin`, so one speck is not taken as
## the ground.
func _patch(painting: Image, origin: Vector2i) -> Color:
	var sum: Color = Color(0, 0, 0, 0)
	for x: int in range(-2, 3):
		for y: int in range(-2, 3):
			sum += painting.get_pixelv(origin + Vector2i(x, y))
	return Color(sum.r / 25.0, sum.g / 25.0, sum.b / 25.0, 1.0)
