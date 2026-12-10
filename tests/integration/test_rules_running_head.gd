extends GdUnitTestSuite
## The Rules booklet names its parts in a running head printed on its left page (fix 16),
## not on tabs: the line stands inside the left page's margins, a paragraph's gap over the
## part's first lines, at every text size in both windows, its names unclipped and at
## their size; the open part's name is the one marked on every spread; each name turns to
## its part, and the keys reach the names in the order they read; nothing of the booklet
## lies outside its cover. The booklet is cut round at its outer corners.

## How far a measured edge may stray, in pixels.
const SLACK: float = 0.5

var _app: App
var _was_size: Vector2i


func before_test() -> void:
	_was_size = get_tree().root.size
	AppKit.fresh_saves(self)
	Settings.set_value("reduced_motion", true)
	_app = AppKit.make(self)
	_app.new_run(4301)


func after_test() -> void:
	Settings.set_value(TextSize.SETTING, 0)
	Settings.set_value("reduced_motion", false)
	get_tree().root.size = _was_size
	Saves.run_service().delete()


func _open_booklet() -> CheatSheet:
	var table: TableScreen = _app.show_screen(ScreenId.TABLE, true)
	await await_idle_frame()
	table.skip_events()
	await await_idle_frame()
	var booklet: CheatSheet = table.cheat_sheet
	booklet.toggle(_app.controller)
	for _frame: int in 3:
		await await_idle_frame()
	return booklet


func test_the_running_head_stands_inside_the_left_page_at_every_size() -> void:
	var problems: PackedStringArray = []
	for level: int in TextSize.count():
		for screen: Vector2i in ClipCheck.SIZES:
			Settings.set_value(TextSize.SETTING, level)
			get_tree().root.size = screen
			var booklet: CheatSheet = await _open_booklet()
			for spread: int in booklet.spreads():
				booklet.turn_to(spread)
				await await_idle_frame()
				var where: String = "size %d at %s, spread %d" % [level, screen, spread]
				_check(booklet, where, problems)
	assert_array(problems).override_failure_message("\n".join(problems)).is_empty()


func _check(booklet: CheatSheet, where: String, problems: PackedStringArray) -> void:
	var desk: DeskTop = TableDesk.DESK
	var book: Rect2 = booklet.sheet_rect()
	var margin: Vector4 = desk.page_margin
	var measure: float = book.size.x / 2.0 - margin.x - margin.z
	var inner: Rect2 = Rect2(book.position + Vector2(margin.x, margin.y), Vector2(measure, 0.0))
	inner.size.y = book.size.y - margin.y - margin.w
	var cover: Rect2 = book.grow(desk.cover)
	var head: RunningHead = booklet.running_head()
	var foot: float = -INF
	for part: Control in head.get_children():
		var box: Rect2 = part.get_global_rect()
		var named: String = "%s: '%s' %s" % [where, part.get("text"), box]
		if not inner.grow(SLACK).encloses(box):
			problems.append(named + " is outside the left page's margins " + str(inner))
		if not cover.encloses(box):
			problems.append(named + " lies outside the cover")
		if part.size.x + SLACK < part.get_combined_minimum_size().x:
			problems.append(named + " is clipped")
		foot = maxf(foot, box.end.y)
	for name_button: Button in head.names():
		if name_button.get_theme_font_size("font_size") < TextSize.px(CheatSheet.SMALL_SIZE):
			problems.append("%s: '%s' is drawn smaller" % [where, name_button.text])
	var left: Control = booklet.pages()[0]
	var first: float = (left.get_child(0) as Control).get_global_rect().position.y
	if first + SLACK < foot + desk.paragraph:
		problems.append(
			"%s: the page's lines start at %.1f, under the head's foot %.1f" % [where, first, foot]
		)
	for page: Control in booklet.pages():
		if not cover.encloses(page.get_global_rect()):
			problems.append(
				"%s: a page %s lies outside the cover" % [where, page.get_global_rect()]
			)


## The part each spread belongs to: the last whose first spread is not after it.
func _part_of(booklet: CheatSheet, spread: int) -> int:
	var head: RunningHead = booklet.running_head()
	var found: int = 0
	for part: int in head.names().size():
		booklet.show_part(part)
		if booklet.shown() <= spread:
			found = part
	return found


func test_the_open_parts_name_is_marked_on_every_spread() -> void:
	var booklet: CheatSheet = await _open_booklet()
	var head: RunningHead = booklet.running_head()
	for spread: int in booklet.spreads():
		var part: int = _part_of(booklet, spread)
		booklet.turn_to(spread)
		await await_idle_frame()
		assert_int(head.open_part()).override_failure_message("spread %d" % spread).is_equal(part)
		for index: int in head.names().size():
			var ink: Color = head.names()[index].get_theme_color("font_color")
			var want: Color = ScreenKit.INK if index == part else ScreenKit.FAINT_INK
			assert_bool(ink.is_equal_approx(want)).is_true()
	# Turning by the corners moves the mark to the last part.
	booklet.turn_to(0)
	for _turn: int in booklet.spreads():
		booklet.corners()[1].pressed.emit()
		await await_idle_frame()
	assert_int(head.open_part()).is_equal(head.names().size() - 1)


## The open part is the most marked of the three, in grayscale too (fix 17): its rule runs
## its word's whole width at 2 px in the page's full ink, where each link's underline is
## 1 px in the faint ink, at every text size and on every spread.
func test_the_open_parts_rule_runs_its_word_at_twice_a_links_weight() -> void:
	var checked: int = 0
	for level: int in TextSize.count():
		Settings.set_value(TextSize.SETTING, level)
		var booklet: CheatSheet = await _open_booklet()
		var head: RunningHead = booklet.running_head()
		for spread: int in booklet.spreads():
			booklet.turn_to(spread)
			await await_idle_frame()
			var part: int = head.open_part()
			for index: int in head.names().size():
				_check_rule(head, index, index == part, "size %d spread %d" % [level, spread])
				checked += 1
		booklet.toggle(_app.controller)
		await await_idle_frame()
	assert_int(checked).is_greater_equal(TextSize.count() * 3)


func _check_rule(head: RunningHead, index: int, open: bool, where: String) -> void:
	var name_button: Button = head.names()[index]
	var font: Font = name_button.get_theme_font("font")
	var px: int = name_button.get_theme_font_size("font_size")
	var words: float = font.get_string_size(name_button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var rule: Rect2 = head.rule_box(index)
	var said: String = (
		"%s %s: rule %s under %.1f px of words" % [where, name_button.text, rule, words]
	)
	assert_float(rule.size.x).override_failure_message(said).is_equal_approx(words, SLACK)
	var left: float = name_button.position.x + (name_button.size.x - words) / 2.0
	assert_float(rule.position.x).override_failure_message(said).is_equal_approx(left, SLACK)
	assert_float(rule.size.y).override_failure_message(said).is_equal(2.0 if open else 1.0)
	assert_float(rule.position.y).override_failure_message(said).is_greater(name_button.position.y)
	assert_float(rule.end.y).override_failure_message(said).is_less_equal(
		name_button.get_rect().end.y
	)
	var want: Color = ScreenKit.INK if open else ScreenKit.FAINT_INK
	var ink: Color = head.rule_ink(index)
	var worn: float = inverse_lerp(BowlGrime.BASE_WEAR, 1.0, BowlGrime.wear())
	(
		assert_bool(ink.is_equal_approx(BowlGrime.faded(want, worn)))
		. override_failure_message("%s: ink %s" % [said, ink])
		. is_true()
	)
	if open:
		assert_float(ink.get_luminance()).is_less(ScreenKit.FAINT_INK.get_luminance())


func test_each_name_turns_to_its_part_in_the_order_it_reads() -> void:
	var booklet: CheatSheet = await _open_booklet()
	var head: RunningHead = booklet.running_head()
	var names: Array[Button] = head.names()
	for part: int in range(names.size() - 1, -1, -1):
		TestInput.press(self, booklet, tr(CheatSheet.PARTS[part]).to_upper())
		await await_idle_frame()
		assert_int(head.open_part()).is_equal(part)
		assert_int(booklet.shown()).is_equal(_first_spread(booklet, part))
	# The keys and the pad reach the names one after another, as they read.
	for index: int in names.size() - 1:
		assert_int(names[index].focus_mode).is_equal(Control.FOCUS_ALL)
		assert_object(names[index].find_next_valid_focus()).is_same(names[index + 1])


func _first_spread(booklet: CheatSheet, part: int) -> int:
	var was: int = booklet.shown()
	booklet.show_part(part)
	var first: int = booklet.shown()
	booklet.turn_to(was)
	return first


func test_the_booklet_is_cut_round_at_its_outer_corners() -> void:
	var rect: Rect2 = Rect2(0, 0, 400, 300)
	var outline: PackedVector2Array = PaperCut.rounded(rect, [0.0, 9.0, 11.0, 0.0])
	# The spine's corners stay square; the outer ones leave their corner bare.
	assert_bool(outline.has(rect.position)).is_true()
	assert_bool(outline.has(Vector2(rect.end.x, 0.0))).is_false()
	assert_bool(outline.has(rect.end)).is_false()
	assert_bool(outline.has(Vector2(0.0, rect.end.y))).is_true()
