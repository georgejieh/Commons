extends GdUnitTestSuite
## The words of the store's room (ADR 0034, ADR 0044): what is printed in a frame, on a
## clipboard or on a label grows with the text size as far as its own paper has room, keeps
## clear of the paper's border, and reads on its ground at every corruption stage. The
## things in the cubbyholes fill them where there is width, and cost the words nothing.

const SEED: int = 4242
## The least contrast words have against the ground they are printed on.
const READS: float = 4.5
## The stages the grounds are read at: clean, the first decayed, and the one past the last.
const STAGES: Array[int] = [0, 6, 10]
## The share of a ground's stretching middle that words stand in, across and down.
const WORDS: Vector2 = Vector2(0.85, 0.6)
## Clear between a label's words and its brass, and the brass's own width, in pixels.
const CLEAR: float = 14.0
const BRASS: float = 6.0
## Clear between a tag's words and its right edge, in pixels.
const TAG_CLEAR: float = 12.0
## The least a thing in a cubbyhole stands at Standard, in pixels.
const FILLS: float = 64.0
## How far in from the rail's head plate's ends its rivets reach, and the least clear
## between them and the words, in pixels.
const RIVET: float = 16.0
const RIVET_CLEAR: float = 8.0
## The least gap before "None yet" on the head plate, plainly wider than a word space.
const NONE_GAP: float = 14.0
## The least air between the deck's cards in their rack and the rack's boards, in pixels.
const RACK_AIR: float = 8.0
## Clear between a print's words and its frame's inner edge at each side, in pixels.
const PRINT_CLEAR: float = 10.0

var _app: App
var _was_size: Vector2i


func before_test() -> void:
	_was_size = get_tree().root.size
	AppKit.fresh_saves(self)
	_app = AppKit.make(self)
	_app.new_run(SEED)
	var driver: ControllerScript = ControllerScript.new()
	driver.play_to(self, _app.controller, RunController.AWAIT_SET_OVER)
	_app.controller.finish_set()
	_app.controller.run_loop().state.coupons = 60
	_app.controller.reseal_book()


func after_test() -> void:
	Settings.set_value(TextSize.SETTING, 0)
	ArtStages.stage_override = -1
	get_tree().root.size = _was_size
	Saves.run_service().delete()


func _open(screen_id: String = ScreenId.STORE) -> StoreScreen:
	var store: StoreScreen = _app.show_screen(screen_id, true)
	for _frame: int in 3:
		await await_idle_frame()
	return store


## With a fresh store the rules and the Rate lines stand larger than Standard at Large and
## at Largest, and no smaller than it takes to stand in their paper; a row of stall cards
## reads at one size, the least any of them fits at.
func test_rules_and_rate_lines_grow_as_far_as_their_paper_has_room() -> void:
	for level: int in [1, 2]:
		Settings.set_value(TextSize.SETTING, level)
		for screen_size: Vector2i in ClipCheck.SIZES:
			get_tree().root.size = screen_size
			var store: StoreScreen = await _open()
			var where: String = "%s text %d" % [screen_size, level]
			# Each card fits its rules once it has its width, and the row then takes the least.
			var read: Callable = func() -> Array[int]:
				var pitches: Array[int] = []
				for card: Node in store.cadres.row.get_children():
					var printed: Control = card.find_child(StoreCard.RULES, true, false)
					if printed != null:
						pitches.append(printed.get_theme_font_size("normal_font_size"))
				return pitches
			await TestWait.still(self, read, "the stall's rules at rest")
			var sizes: Array[int] = []
			for card: Node in store.cadres.row.get_children():
				_check_rules(card, where)
				var rules: Control = card.find_child(StoreCard.RULES, true, false)
				if rules != null:
					sizes.append(rules.get_theme_font_size("normal_font_size"))
			# One line pitch across the row of stall cards.
			assert_int(sizes.max()).override_failure_message("%s %s" % [where, sizes]).is_equal(
				sizes.min()
			)
			for paper: DirectivePaper in store.directives.papers():
				await _check_rates(store.directives, paper, where)


func _check_rules(card: Node, where: String) -> void:
	var rules: KeywordText = card.find_children("*", "KeywordText", true, false)[0]
	var px: int = rules.get_theme_font_size("normal_font_size")
	assert_int(px).override_failure_message(where + " rules").is_greater(StoreCard.RULE_SIZE)
	var room: float = StoreCard.rules_room(card.get_child(0) as VBoxContainer)
	assert_float(float(rules.get_content_height())).is_less_equal(room + ClipCheck.SLACK)
	# The row reads at one size, the least any card fits at: only that card is full.
	if px == TextSize.px(StoreCard.RULE_SIZE) or int(rules.get_meta(StoreCard.OWN_SIZE)) > px:
		return
	rules.add_theme_font_size_override("normal_font_size", px + 1)
	assert_float(float(rules.get_content_height())).override_failure_message(where).is_greater(room)
	rules.add_theme_font_size_override("normal_font_size", px)


func _check_rates(row: DirectiveRow, paper: DirectivePaper, where: String) -> void:
	var px: int = paper.lines[0].get_theme_font_size("font_size")
	assert_int(px).override_failure_message(where + " rates").is_greater(DirectivePaper.LINE_SIZE)
	if px == TextSize.px(DirectivePaper.LINE_SIZE):
		return
	for line: Label in paper.lines:
		line.add_theme_font_size_override("font_size", px + 1)
	await await_idle_frame()
	var need: Vector2 = row.get_combined_minimum_size()
	var room: Vector2 = row.room_for_papers()
	var over: bool = need.x > room.x or need.y > room.y
	assert_bool(over).override_failure_message(where + " rates could be larger").is_true()


func test_labels_and_tags_keep_their_words_clear_of_their_border() -> void:
	for level: int in TextSize.count():
		Settings.set_value(TextSize.SETTING, level)
		for screen_id: String in [ScreenId.STORE, ScreenId.BLACK_MARKET]:
			var store: StoreScreen = await _open(screen_id)
			for button: Node in store.find_children("*", "Button", true, false):
				var where: String = "%s text %d %s" % [screen_id, level, (button as Button).text]
				if button is PropButton:
					var clear: float = (button as PropButton).words_clear()
					assert_float(clear).override_failure_message(where).is_greater_equal(
						CLEAR + BRASS
					)
				elif (button as Button).get_theme_stylebox("normal") is RoomBox:
					var box: StyleBox = (button as Button).get_theme_stylebox("normal")
					(
						assert_float(box.content_margin_right)
						. override_failure_message(where)
						. is_greater_equal(TAG_CLEAR)
					)


## Spare width goes to each cubbyhole by what it needs: none takes a much larger share than
## another.
func test_the_shelf_shares_its_spare_width_by_need() -> void:
	for screen_id: String in [ScreenId.STORE, ScreenId.BLACK_MARKET]:
		var store: StoreScreen = await _open(screen_id)
		var shares: Array[float] = []
		for button: Node in store.shelf.row.find_children("*", "Button", true, false):
			if button is PropButton:
				var prop: PropButton = button
				shares.append(prop.size.x / prop.get_combined_minimum_size().x)
		var least: float = shares.min()
		var most: float = shares.max()
		assert_float(most / least).override_failure_message(screen_id).is_less(1.1)


func test_things_fill_their_cubbyholes_and_cost_the_words_nothing() -> void:
	for level: int in TextSize.count():
		Settings.set_value(TextSize.SETTING, level)
		for screen_size: Vector2i in ClipCheck.SIZES:
			get_tree().root.size = screen_size
			for screen_id: String in [ScreenId.STORE, ScreenId.BLACK_MARKET]:
				var store: StoreScreen = await _open(screen_id)
				_check_things(store, level, "%s %s text %d" % [screen_id, screen_size, level])


func _check_things(store: StoreScreen, level: int, where: String) -> void:
	var tall: float = store.shelf.size.y
	assert_float(tall).override_failure_message(where).is_less_equal(
		RoomKit.ROOM.shelf_height.y + ClipCheck.SLACK
	)
	for button: Node in store.shelf.row.find_children("*", "Button", true, false):
		if not button is PropButton:
			continue
		var prop: PropButton = button
		if level == 0:
			assert_float(prop.thing_tall()).override_failure_message(where).is_greater_equal(FILLS)
		var full: bool = prop.get_theme_font_size("font_size") == TextSize.px(PropButton.WORDS_SIZE)
		var least: bool = prop.thing_tall() <= RoomKit.ROOM.prop_height.x
		assert_bool(full or least).override_failure_message(where + " " + prop.text).is_true()


func test_every_upgrade_has_a_thing_in_its_cubbyhole() -> void:
	var market: StoreScreen = await _open(ScreenId.BLACK_MARKET)
	for ticket: Node in market.goods.upgrades.get_children():
		assert_float((ticket as PropButton).thing_shape()).is_greater(0.0)


## The papers drawn in code are of one colour, the painted papers' cream, at stage 0 and at
## the worst of the wear.
func test_drawn_papers_are_the_painted_cream() -> void:
	for stage: int in STAGES:
		ArtStages.stage_override = stage
		var ground: Color = RoomKit.paper()
		assert_bool(ground.r > ground.g and ground.g > ground.b).is_true()
		var painted: Image = RoomKit.art(RoomParts.LABEL).get_image()
		if painted.is_compressed():
			painted.decompress()
		@warning_ignore("integer_division")
		var middle: Color = painted.get_pixel(painted.get_width() / 2, painted.get_height() / 2)
		var apart: float = (
			Vector3(ground.r - middle.r, ground.g - middle.g, ground.b - middle.b).length()
		)
		assert_float(apart).override_failure_message("stage %d" % stage).is_less(0.16)


## The words' grounds at each stage: the tag and the spent tag, the label and the spent
## label, the sign, the frame and the clipboard, read pixel by pixel where words stand,
## and the booklet's patch.
func test_every_ground_reads_in_dark_ink_at_every_stage() -> void:
	var grounds: Array[String] = [
		RoomParts.TAG,
		RoomParts.LABEL,
		RoomParts.SIGN,
		RoomParts.FRAME,
		RoomParts.CLIPBOARD,
	]
	for stage: int in STAGES:
		ArtStages.stage_override = stage
		for part_name: String in grounds:
			_check_ground(part_name, ScreenKit.INK, "%s stage %d" % [part_name, stage])
		for part_name: String in [RoomParts.TAG_SPENT, RoomParts.LABEL_SPENT]:
			_check_ground(part_name, BuyTicket.OFF_INK, "%s stage %d" % [part_name, stage])
		var patch: float = Contrast.ratio(RoomKit.paper(), ScreenKit.INK)
		assert_float(patch).override_failure_message("booklet %d" % stage).is_greater_equal(READS)


## The mean of the worst tenth of the pixels words may stand on against ink: a speck under
## a letter does not stop it reading, and a blotch does.
func _check_ground(part_name: String, ink: Color, where: String) -> void:
	var image: Image = RoomKit.art(part_name).get_image()
	if image.is_compressed():
		image.decompress()
	var part: RoomPart = RoomKit.part(part_name)
	var extent: Vector2 = image.get_size()
	var inside: Rect2 = Rect2(Vector2(part.slice.x, maxf(part.slice.y, part.bleed.y)), Vector2.ZERO)
	inside.end = extent - Vector2(part.slice.z, maxf(part.slice.w, part.bleed.w))
	var clear: Vector2 = inside.size * (Vector2.ONE - WORDS) / 2.0
	inside = inside.grow_individual(-clear.x, -clear.y, -clear.x, -clear.y)
	var found: Array[float] = []
	for y: int in range(ceili(inside.position.y), floori(inside.end.y)):
		for x: int in range(ceili(inside.position.x), floori(inside.end.x)):
			var ground: Color = image.get_pixel(x, y)
			found.append(Contrast.ratio(ground, ground.lerp(Color(ink, 1.0), ink.a)))
	found.sort()
	var worst: Array[float] = found.slice(0, maxi(floori(found.size() / 10.0), 1))
	var total: float = 0.0
	for value: float in worst:
		total += value
	assert_float(total / worst.size()).override_failure_message(where).is_greater_equal(READS)


## At the stage past the last the household's true figures hang from the booklet's foot,
## and end over the frames on the shelf at every text size on both screens.
func test_the_true_figures_end_over_the_shelf() -> void:
	ArtStages.stage_override = ArtStages.FILED_STAGE
	for level: int in TextSize.count():
		Settings.set_value(TextSize.SETTING, level)
		for screen_size: Vector2i in ClipCheck.SIZES:
			get_tree().root.size = screen_size
			for screen_id: String in [ScreenId.STORE, ScreenId.BLACK_MARKET]:
				var store: StoreScreen = await _open(screen_id)
				var books: Rect2 = store.books.get_global_rect()
				var frames: Rect2 = store.blocks()["counter"].get_global_rect()
				var where: String = "%s %s text %d" % [screen_id, screen_size, level]
				assert_bool(store.books.visible).override_failure_message(where).is_true()
				(
					assert_float(books.end.y)
					. override_failure_message("%s: %s over %s" % [where, books, frames])
					. is_less_equal(frames.position.y + ClipCheck.SLACK)
				)


## The sign carries the shop's name alone, in the middle of its plank across and inside its
## inset, in both shops at every text size and both screen shapes.
func test_the_signs_words_are_centred_in_its_plank() -> void:
	var inset: Vector4 = RoomKit.ROOM.sign_inset
	for level: int in TextSize.count():
		Settings.set_value(TextSize.SETTING, level)
		for screen_size: Vector2i in ClipCheck.SIZES:
			get_tree().root.size = screen_size
			for screen_id: String in [ScreenId.STORE, ScreenId.BLACK_MARKET]:
				var store: StoreScreen = await _open(screen_id)
				var heading: Control = store.blocks()["heading"]
				var plank: Rect2 = heading.get_global_rect()
				var inside: Rect2 = plank.grow_individual(-inset.x, -inset.y, -inset.z, -inset.w)
				var where: String = "%s %s text %d" % [screen_id, screen_size, level]
				var words: Rect2 = _printed(heading.get_child(0) as Label)
				(
					assert_float(words.get_center().x)
					. override_failure_message("%s: %s in %s" % [where, words, plank])
					. is_equal_approx(plank.get_center().x, 1.0)
				)
				(
					assert_bool(inside.grow(ClipCheck.SLACK).encloses(words))
					. override_failure_message("%s: %s out of %s" % [where, words, inside])
					. is_true()
				)


## Where a one-line label's words are printed on the screen.
func _printed(label: Label) -> Rect2:
	var font: Font = label.get_theme_font("font")
	var px: int = label.get_theme_font_size("font_size")
	var wide: float = font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var box: Rect2 = label.get_global_rect()
	var shares: Dictionary[HorizontalAlignment, float] = {
		HORIZONTAL_ALIGNMENT_LEFT: 0.0,
		HORIZONTAL_ALIGNMENT_CENTER: 0.5,
		HORIZONTAL_ALIGNMENT_RIGHT: 1.0,
	}
	var left: float = box.position.x + (box.size.x - wide) * shares[label.horizontal_alignment]
	return Rect2(left, box.position.y, wide, box.size.y)


## The rail's head plate keeps its words clear of its rivets, and "None yet" stands apart
## from the heading, in both shops at every text size and both screen shapes.
func test_the_rails_plate_keeps_its_words_off_its_rivets() -> void:
	for level: int in TextSize.count():
		Settings.set_value(TextSize.SETTING, level)
		for screen_size: Vector2i in ClipCheck.SIZES:
			get_tree().root.size = screen_size
			for screen_id: String in [ScreenId.STORE, ScreenId.BLACK_MARKET]:
				var store: StoreScreen = await _open(screen_id)
				var strip: ReformStrip = store.reform_stall.strip
				var where: String = "%s %s text %d" % [screen_id, screen_size, level]
				var plate: Rect2 = (
					(strip.heading.get_parent().get_parent() as Control).get_global_rect()
				)
				var head: Rect2 = _printed(strip.heading)
				var none: Rect2 = _printed(strip.none_line)
				var clear: float = minf(
					head.position.x - plate.position.x, plate.end.x - none.end.x
				)
				(
					assert_float(clear - RIVET)
					. override_failure_message("%s: %s %s in %s" % [where, head, none, plate])
					. is_greater_equal(RIVET_CLEAR)
				)
				(
					assert_float(none.position.x - head.end.x)
					. override_failure_message(where)
					. is_greater_equal(NONE_GAP)
				)


## The deck's cards stand in their cubbyhole with air over them, at every text size and
## both screen shapes. How clear of its posts they stand is read by paint (ShelfCheck,
## test_store_lines): since fix 14 the group stands centred between the posts by paint, so
## its boxes keep less than RACK_AIR from the right board while its paint keeps as much
## from each post.
func test_the_racks_cards_keep_clear_of_its_boards() -> void:
	var boards: Vector4 = RoomKit.ROOM.cubby_inset
	for level: int in TextSize.count():
		Settings.set_value(TextSize.SETTING, level)
		for screen_size: Vector2i in ClipCheck.SIZES:
			get_tree().root.size = screen_size
			var store: StoreScreen = await _open()
			var strip: HBoxContainer = store.deck_goods.strip
			var hole: Rect2 = (strip.get_parent() as Control).get_global_rect()
			var inner: Rect2 = hole.grow_individual(-boards.x, -boards.y, -boards.z, -boards.w)
			var where: String = "%s text %d" % [screen_size, level]
			for item: Node in strip.get_children():
				var stands: Rect2 = (item as Control).get_global_rect()
				var air: float = stands.position.y - inner.position.y
				(
					assert_float(air)
					. override_failure_message("%s: %s in %s" % [where, stands, inner])
					. is_greater_equal(RACK_AIR)
				)


## A print's name and rules keep clear of its frame's inner edge at both sides, in both
## shops at every text size and both screen shapes, while the picture fills the frame.
func test_a_prints_words_keep_clear_of_its_frame() -> void:
	for level: int in TextSize.count():
		Settings.set_value(TextSize.SETTING, level)
		for screen_size: Vector2i in ClipCheck.SIZES:
			get_tree().root.size = screen_size
			for screen_id: String in [ScreenId.STORE, ScreenId.BLACK_MARKET]:
				var store: StoreScreen = await _open(screen_id)
				var where: String = "%s %s text %d" % [screen_id, screen_size, level]
				for card: Node in store.cadres.row.get_children():
					if not card is EmptyPlace:
						_check_print(card as Control, where)


func _check_print(card: Control, where: String) -> void:
	var paper: Rect2 = card.get_global_rect().grow(-RoomKit.ROOM.frame_inset)
	var rules: Control = card.find_child(StoreCard.RULES, true, false)
	for words: Control in [rules, rules.get_parent().get_child(0) as Control]:
		var box: StyleBox = words.get_theme_stylebox("normal")
		var printed: Rect2 = words.get_global_rect().grow_individual(
			-box.content_margin_left, 0.0, -box.content_margin_right, 0.0
		)
		var clear: float = minf(printed.position.x - paper.position.x, paper.end.x - printed.end.x)
		assert_float(clear).override_failure_message(where).is_greater_equal(PRINT_CLEAR)
