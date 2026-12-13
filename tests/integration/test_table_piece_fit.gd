extends GdUnitTestSuite
## Fit of single table pieces at every text size: seat width and landlord tag, the action
## column's foot and width, and the Rules booklet's pages.

const SEED: int = 4301
const SCREENS_AT: Array[Vector2i] = [Vector2i(1920, 1080), Vector2i(1280, 800)]

var _app: App
var _was_size: Vector2i


func before_test() -> void:
	_was_size = get_tree().root.size
	AppKit.fresh_saves(self)
	_app = AppKit.make(self)
	_app.new_run(SEED)
	Settings.set_value("reduced_motion", true)


func after_test() -> void:
	Settings.set_value(TextSize.SETTING, 0)
	Settings.set_value("reduced_motion", false)
	get_tree().root.size = _was_size
	Saves.run_service().delete()


func test_a_seat_keeps_its_width_and_its_tag_clear_of_its_name() -> void:
	var problems: PackedStringArray = []
	var base: int = CommonsTheme.STYLE.eyebrow_size
	for level: int in TextSize.count():
		Settings.set_value(TextSize.SETTING, level)
		var panel: SeatPanel = auto_free(SeatPanel.new())
		_app.add_child(panel)
		panel.position = Vector2(80, 112)
		panel.size = Vector2(TableDesk.DESK.seat_width, 0)
		panel.setup(2, TableWorstCase.longest_surname(_app.controller))
		panel.set_role(true, false)
		var role: Label = panel.role
		panel.set_bid(TableWorstCase.widest(role, TableWorstCase.role_lines(), true))
		panel.set_count(2)
		var speech: Label = panel.speech_line
		panel.say(TableWorstCase.widest(speech, TableWorstCase.speech_lines()))
		await await_idle_frame()
		await await_idle_frame()
		var context: String = "size %d" % level
		var banner_label: Label = panel.banner
		var name_label: Label = panel.name_label
		var tag: Rect2 = banner_label.get_global_rect()
		var name_rect: Rect2 = name_label.get_global_rect()
		if tag.intersects(name_rect):
			problems.append("%s: tag %s meets name %s" % [context, tag, name_rect])
		var banner: Label = panel.banner
		var tag_size: int = banner.get_theme_font_size("font_size")
		if tag_size < base or tag_size > TextSize.px(base):
			problems.append("%s: tag set at %d" % [context, tag_size])
		if not panel.get_global_rect().encloses(tag):
			problems.append("%s: tag %s off its seat" % [context, tag])
		if absf(panel.size.x - TableDesk.DESK.seat_width) > ClipCheck.SLACK:
			problems.append("%s: seat %.0f wide" % [context, panel.size.x])
			var pieces: Array[Control] = [
				panel.name_label,
				panel.count_row,
				panel.role,
				panel.speech_line,
				panel.info,
				panel.row
			]
			for piece: Control in pieces:
				problems.append("  %s min %s" % [piece, piece.get_combined_minimum_size()])
		ClipCheck.check(panel, context, problems)
		panel.queue_free()
	assert_array(problems).override_failure_message("\n".join(problems)).is_empty()


## At Standard text size the tag keeps its natural board width and font size.
func test_the_tag_is_unchanged_at_standard() -> void:
	var panel: SeatPanel = auto_free(SeatPanel.new())
	_app.add_child(panel)
	panel.setup(2, TableWorstCase.longest_surname(_app.controller))
	panel.set_role(true, false)
	await await_idle_frame()
	var banner: Label = panel.banner
	var base: int = CommonsTheme.STYLE.eyebrow_size
	assert_int(banner.get_theme_font_size("font_size")).is_equal(base)
	var font: Font = banner.get_theme_font("font")
	var word: float = font.get_string_size(banner.text, HORIZONTAL_ALIGNMENT_LEFT, -1, base).x
	var desk: DeskTop = TableDesk.DESK
	var room: float = desk.placard_words.size.x / desk.placard_board.size.x
	var natural: float = maxf(desk.placard_width, ceilf(word / room))
	assert_float(panel.placard.board_width()).is_equal_approx(natural, 1.0)


## A seat that gains and loses the landlord role before the stamp finishes (as a resume
## replays it) shows no tag afterwards.
func test_a_tag_stamped_and_lost_at_once_stays_off() -> void:
	Settings.set_value("reduced_motion", false)
	var panel: SeatPanel = auto_free(SeatPanel.new())
	_app.add_child(panel)
	panel.setup(1, TableWorstCase.longest_surname(_app.controller))
	# Start as a peasant, as the table does, so taking the landlord role is stamped.
	panel.set_role(false, false)
	panel.set_role(true, false)
	panel.set_role(false, false)
	# Timed: the tag must stay off for as long as its stamp would have taken.
	await get_tree().create_timer(UiMotion.PRESETS.stamp_time + 0.2).timeout
	var banner: Control = panel.placard
	assert_float(banner.modulate.a).is_equal(0.0)
	panel.set_role(true, false)
	var stamped: Callable = func() -> bool:
		return banner.modulate.a == 1.0 and banner.scale == Vector2.ONE
	await TestWait.until(self, stamped, "the tag to be stamped")


func test_the_action_column_keeps_its_foot_and_width() -> void:
	var problems: PackedStringArray = []
	for level: int in TextSize.count():
		Settings.set_value(TextSize.SETTING, level)
		for screen: Vector2i in SCREENS_AT:
			get_tree().root.size = screen
			var table: TableScreen = _app.show_screen(ScreenId.TABLE, true)
			await await_idle_frame()
			var actions: ActionBar = table.actions
			for bidding: bool in [false, true]:
				actions.show_bidding(bidding)
				var prompts: Array[String] = PromptLines.every(_app.controller, bidding)
				actions.say("")
				actions.say(TableWorstCase.tallest(actions.reading, prompts))
				await await_idle_frame()
				await await_idle_frame()
				var context: String = "size %d on %s, bidding %s" % [level, screen, bidding]
				_check_column(actions, context, problems)
	assert_array(problems).override_failure_message("\n".join(problems)).is_empty()


func _check_column(actions: ActionBar, context: String, problems: PackedStringArray) -> void:
	var column: Rect2 = actions.get_global_rect()
	var held_rect: Rect2 = actions.held()
	if absf(column.end.y - held_rect.end.y) > ClipCheck.SLACK:
		problems.append("%s: column foot at %.0f" % [context, column.end.y])
	if (
		absf(column.position.x - held_rect.position.x) > ClipCheck.SLACK
		or column.size.x > held_rect.size.x + ClipCheck.SLACK
	):
		problems.append("%s: column %s wider than %s" % [context, column, held_rect])
		for child: Node in actions.find_children("*", "Control", true, false):
			var part: Control = child as Control
			if part.is_visible_in_tree():
				problems.append("  %s min %s" % [part.name, part.get_combined_minimum_size()])
	for button: Button in actions.find_children("*", "Button", true, false):
		if (
			button.is_visible_in_tree()
			and not column.grow(ClipCheck.SLACK).encloses(button.get_global_rect())
		):
			problems.append("%s: %s outside the column" % [context, button.text])
	ClipCheck.check(actions, context, problems)


## The Rules booklet fits on screen at every text size and both screen sizes, with each
## page's lines inside the page; a part that is too long gets an extra spread.
func test_the_rules_booklet_fits_its_pages() -> void:
	var problems: PackedStringArray = []
	for level: int in TextSize.count():
		Settings.set_value(TextSize.SETTING, level)
		for screen: Vector2i in SCREENS_AT:
			get_tree().root.size = screen
			var table: TableScreen = _app.show_screen(ScreenId.TABLE, true)
			await await_idle_frame()
			var sheet: CheatSheet = table.cheat_sheet
			sheet.toggle(_app.controller)
			await await_idle_frame()
			await await_idle_frame()
			var context: String = "size %d on %s" % [level, screen]
			var book: Rect2 = sheet.sheet_rect()
			if not table.get_viewport_rect().encloses(book):
				problems.append("%s: booklet %s off screen" % [context, book])
			if sheet.spreads() < CheatSheet.PARTS.size():
				problems.append("%s: %d spreads" % [context, sheet.spreads()])
			var foot: float = book.end.y - TableDesk.DESK.page_margin.w + ClipCheck.SLACK
			for spread: int in sheet.spreads():
				sheet.turn_to(spread)
				await await_idle_frame()
				for page: Control in sheet.pages():
					if page.get_global_rect().end.y > foot:
						var end: float = page.get_global_rect().end.y
						problems.append("%s: spread %d runs to %.0f" % [context, spread, end])
			sheet.toggle(_app.controller)
	assert_array(problems).override_failure_message("\n".join(problems)).is_empty()
