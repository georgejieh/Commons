extends GdUnitTestSuite
## The Rules booklet's index tabs are the leaves' own (fix 15b): fore-edge tabs down the
## right page's edge, one under another in the parts' order, each touching the page's edge
## and lying over no page; the open one's paper is the page's own and no line is drawn at
## its join; their words run level on at most two lines, off the pages; and at every text
## size in both windows they stay inside the screen by the margin the book keeps over its
## cover and clear of the Close plate. They turn to their parts, and turning by a corner
## moves the open tab. The booklet is cut round at its outer corners.

## How far a measured edge may stray, in pixels.
const SLACK: float = 0.5
## How near in each channel the open tab's paper is to the page's beside its edge.
const SAME_PAPER: float = 0.03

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


func test_the_tabs_stand_down_the_fore_edge_at_every_size() -> void:
	var problems: PackedStringArray = []
	for level: int in TextSize.count():
		for screen: Vector2i in ClipCheck.SIZES:
			Settings.set_value(TextSize.SETTING, level)
			get_tree().root.size = screen
			var booklet: CheatSheet = await _open_booklet()
			_check(booklet, "size %d at %s" % [level, screen], problems)
	assert_array(problems).override_failure_message("\n".join(problems)).is_empty()


func _check(booklet: CheatSheet, where: String, problems: PackedStringArray) -> void:
	var book: Rect2 = booklet.sheet_rect()
	var desk: DeskTop = TableDesk.DESK
	var margin: float = desk.spread.position.y - desk.cover
	var screen: Rect2 = booklet.get_global_rect()
	var close: Rect2 = booklet.close_button().get_global_rect()
	var tabs: Array[Button] = booklet.tabs()
	var last_foot: float = -INF
	if book.position.x - desk.cover < screen.position.x - SLACK:
		problems.append("%s: the book is not whole (%s)" % [where, book])
	for index: int in tabs.size():
		var tab: Rect2 = tabs[index].get_global_rect()
		var named: String = "%s: tab %s %s" % [where, tabs[index].text, tab]
		if absf(tab.position.x - book.end.x) > SLACK:
			problems.append(named + " does not touch the right page's edge at %.1f" % book.end.x)
		if tab.position.y < last_foot:
			problems.append(named + " is not under the tab before it")
		last_foot = tab.end.y
		if tab.end.x > screen.end.x - margin + SLACK or tab.end.y > book.end.y:
			problems.append(named + " is past the screen's margin %.0f or the page's foot" % margin)
		if tab.intersects(close):
			problems.append(named + " lies over Close " + str(close))
		if tabs[index].rotation != 0.0:
			problems.append(named + " is turned")
		var lines: int = _lines(tabs[index])
		if lines > 2:
			problems.append(named + " takes %d lines" % lines)


## How many lines a tab's words take at its width.
func _lines(tab: Button) -> int:
	var font: Font = tab.get_theme_font("font")
	var px: int = tab.get_theme_font_size("font_size")
	var room: float = tab.size.x - TableDesk.DESK.tab_pad.x * 2.0
	var paragraph: TextParagraph = TextParagraph.new()
	paragraph.add_string(tab.text, font, px)
	paragraph.width = room
	paragraph.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND
	return paragraph.get_line_count()


func test_the_open_tab_is_the_pages_own_paper_with_no_line_at_its_join() -> void:
	var booklet: CheatSheet = await _open_booklet()
	var page_end: float = booklet.sheet_rect().size.x
	var tabs: Array[Button] = booklet.tabs()
	for part: int in tabs.size():
		booklet.show_part(part)
		await await_idle_frame()
		assert_bool(tabs[part].button_pressed).is_true()
		var open: Rect2 = IndexTab.paper_rect(tabs[part], true)
		# The open tab's paper runs over the page's rim, so it starts inside the page.
		assert_float(open.position.x).is_less(page_end)
		# Its edge line leaves the page's edge at the tab's top and comes back at its foot,
		# and runs nowhere along the join between.
		var edge: PackedVector2Array = IndexTab.open_edge(open, page_end)
		for at: int in range(1, edge.size() - 1):
			assert_float(edge[at].x).override_failure_message("joined at %s" % edge[at]).is_greater(
				page_end + SLACK
			)
		# Its paper is the page's beside the join: the page's pixels there are its paper art's
		# own, its border drawn a pixel for a pixel.
		var art: Image = ScreenKit.paper_style(0).texture.get_image()
		var wide: int = art.get_width()
		var join: Color = Color(0, 0, 0)
		var count: int = 0
		for y: int in range(int(art.get_height() / 3.0), int(art.get_height() * 2.0 / 3.0)):
			join += art.get_pixel(wide - roundi(TableDesk.DESK.tab_join) - 1, y)
			count += 1
		join = join / float(count)
		var fill: Color = IndexTab.page_paper()
		for channel: int in 3:
			assert_float(absf(fill[channel] - join[channel])).is_less(SAME_PAPER)
		# The closed tabs are a shade darker and shorter, their inner ends under the page.
		for other: int in tabs.size():
			if other != part:
				var closed: Rect2 = IndexTab.paper_rect(tabs[other], false)
				assert_float(closed.end.x).is_less(open.end.x)
				assert_float(closed.position.x).is_less(open.position.x)


func test_the_corners_move_the_open_tab() -> void:
	var booklet: CheatSheet = await _open_booklet()
	var tabs: Array[Button] = booklet.tabs()
	assert_bool(tabs[0].button_pressed).is_true()
	for _turn: int in booklet.spreads():
		booklet.corners()[1].pressed.emit()
		await await_idle_frame()
	assert_bool(tabs[tabs.size() - 1].button_pressed).is_true()
	assert_bool(tabs[0].button_pressed).is_false()
	TestInput.press(self, booklet, tr("rules.round.title"))
	await await_idle_frame()
	assert_bool(tabs[1].button_pressed).is_true()


func test_the_booklet_is_cut_round_at_its_outer_corners() -> void:
	var rect: Rect2 = Rect2(0, 0, 400, 300)
	var outline: PackedVector2Array = PaperCut.rounded(rect, [0.0, 9.0, 11.0, 0.0])
	# The spine's corners stay square; the outer ones leave their corner bare.
	assert_bool(outline.has(rect.position)).is_true()
	assert_bool(outline.has(Vector2(rect.end.x, 0.0))).is_false()
	assert_bool(outline.has(rect.end)).is_false()
	assert_bool(outline.has(Vector2(0.0, rect.end.y))).is_true()
