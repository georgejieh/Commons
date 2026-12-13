extends GdUnitTestSuite
## Wang's slip in the state store and the black market, at every text size and window size.
## It stays on screen and clear of shop fixtures and the lit target, keeps its corner between a
## step and its follow-up, sits inside or off an open sheet, and avoids short last lines.

const SETTINGS: Array[String] = ["content_note_seen", "reduced_motion", TextSize.SETTING]
## Screens that hold the shops.
const SHOPS: Array[String] = [ScreenId.STORE, ScreenId.BLACK_MARKET]
## Longest any wait may take, in milliseconds.
const WAIT_MSEC: int = 30000

static var _save_path: String = TestFolder.of("test_tutorial_store_slip") + "run.json"

var _app: App = null
var _was_size: Vector2i
var _saved: Dictionary[String, Variant] = {}
## Top left corner of the slip for each line shown off the table, and the page it was on.
var _corners: Dictionary[String, Vector2] = {}
var _pages: Dictionary[String, String] = {}
## Lines already checked, keyed "page key".
var _seen: Dictionary[String, bool] = {}
## Count of lines checked while a sheet was open.
var _over_sheets: int = 0
var _problems: PackedStringArray = []


func before_test() -> void:
	_was_size = get_tree().root.size
	for key: String in SETTINGS:
		_saved[key] = Settings.value(key)
	Settings.set_value("content_note_seen", true)
	Settings.set_value("reduced_motion", false)
	Saves.use_run_path(_save_path)
	Saves.run_service().delete()
	Saves.profile_service().delete()


func after_test() -> void:
	if _app != null and is_instance_valid(_app):
		_app.free()
	get_tree().root.size = _was_size
	for key: String in _saved:
		Settings.set_value(key, _saved[key])
	Saves.run_service().delete()
	Saves.profile_service().delete()


func test_the_slip_keeps_off_the_shops_things_and_its_corner() -> void:
	var seen: int = 0
	for level: int in TextSize.count():
		for screen: Vector2i in ClipCheck.SIZES:
			Settings.set_value(TextSize.SETTING, level)
			get_tree().root.size = screen
			await _walk("size %d %s" % [level, screen])
			seen += _corners.size()
			_check_corners("size %d %s" % [level, screen])
	assert_array(_problems).override_failure_message("\n".join(_problems)).is_empty()
	assert_int(seen).is_greater(TextSize.count() * ClipCheck.SIZES.size() * 3)
	# Three sheets: the claim sheet, the Rules booklet and the Quota's report.
	assert_int(_over_sheets).is_greater_equal(TextSize.count() * ClipCheck.SIZES.size() * 3)


## Plays the arrival with the keys a player would press, checking the slip at every line
## shown in a shop.
func _walk(context: String) -> void:
	if _app != null and is_instance_valid(_app):
		_app.free()
	_app = AppKit.make(self)
	await await_idle_frame()
	_app.arrival.start()
	_corners.clear()
	_pages.clear()
	_seen.clear()
	var deadline: int = Time.get_ticks_msec() + WAIT_MSEC * 4
	while _app.arrival.is_running() and Time.get_ticks_msec() < deadline:
		var director: TutorialDirector = _app.arrival.director
		var key: String = director.line_key()
		var page: String = _app.switcher.current_id()
		if not key.is_empty() and not _seen.has("%s %s" % [page, key]):
			_seen["%s %s" % [page, key]] = true
			await await_idle_frame()
			await await_idle_frame()
			if page != ScreenId.TABLE:
				await _settled()
			_check("%s %s" % [context, key], key)
		if director.phase() == TutorialDirector.Phase.PROMPT:
			await _answer(director.step())
		elif director.is_held():
			director.release()
		var table: TableScreen = _app.switcher.current() as TableScreen
		if table != null:
			table.skip_events()
		await await_idle_frame()
	assert_bool(_app.arrival.is_running()).override_failure_message(context).is_false()


func _answer(step: TutorialStep) -> void:
	var asked_index: int = _app.arrival.director.index()
	var page: String = _app.switcher.current_id()
	match step.action:
		TutorialStep.Action.BID_PASS, TutorialStep.Action.PASS:
			await TestInput.tap_key(self, KEY_SPACE)
		TutorialStep.Action.BUTTON:
			if step.button == "rules":
				await TestInput.tap_key(self, KEY_R)
				await TestWait.until(
					self,
					func() -> bool: return _app.arrival.layer.slip().line() == tr(step.then_key),
					"the line by the open Rules"
				)
				await TestInput.tap_key(self, KEY_ESCAPE)
				return
			# The layer focuses what the step lights once it shows; with motion on, a page may
			# still be transitioning in.
			await await_idle_frame()
			await await_idle_frame()
			if page == step.screen:
				await TestWait.until(
					self, _focus_on.bind(step.button), "the focus on %s" % step.button
				)
			# A shop ignores presses while a purchase animation is playing.
			var store: StoreScreen = _app.switcher.current() as StoreScreen
			if store != null:
				await TestWait.until(
					self, func() -> bool: return not store.is_issuing(), "the sale"
				)
			await TestInput.tap_key(self, KEY_ENTER)
		_:
			await TestInput.tap_key(self, KEY_ENTER)
	await TestWait.until(
		self,
		func() -> bool:
			var director: TutorialDirector = _app.arrival.director
			return (
				director == null
				or director.index() != asked_index
				or director.phase() != TutorialDirector.Phase.PROMPT
				or _app.switcher.current_id() != page
			),
		"step %d taken" % asked_index
	)


## Waits until the slip and the lit area stop moving: a called card tips toward the hand
## when the step focuses it.
func _settled() -> void:
	var layer: TutorialLayer = _app.arrival.layer
	var read_rects: Callable = func() -> Array[Rect2]:
		return [layer.slip().get_global_rect(), layer.glow().lit_area()]
	await TestWait.still(self, read_rects, "the slip and its light at rest")


## True while the focus is on the control the step names, or inside it.
func _focus_on(key: String) -> bool:
	var guide: Object = _app.switcher.current()
	var target: Control = _app.arrival.layer.begin_button() if key == "begin" else null
	if target == null and guide != null and guide.has_method("tutorial_target"):
		target = guide.call("tutorial_target", key)
	var focus_owner: Control = get_viewport().gui_get_focus_owner()
	if target == null or focus_owner == null:
		return false
	return focus_owner == target or target.is_ancestor_of(focus_owner)


## Checks the slip: inside or off every open sheet; off the table, records its corner; in a
## shop, also on screen and clear of the lit area and each named shop fixture.
func _check(context: String, key: String) -> void:
	var store: StoreScreen = _app.switcher.current() as StoreScreen
	var slip: TutorialSlip = _app.arrival.layer.slip()
	if not slip.is_visible_in_tree():
		return
	var rect: Rect2 = slip.get_global_rect()
	_check_sheets(context, rect)
	_check_last_line(context, slip)
	if _app.switcher.current_id() == ScreenId.TABLE:
		return
	_corners[key] = rect.position
	_pages[key] = _app.switcher.current_id()
	if store == null:
		return
	var screen: Rect2 = get_tree().root.get_visible_rect().grow(ClipCheck.SLACK)
	if not screen.encloses(rect):
		_problems.append("%s: %s off the screen" % [context, rect])
	var lit: Rect2 = _app.arrival.layer.glow().lit_area()
	var kept: Dictionary[String, Rect2] = _kept(store)
	if lit.has_area():
		kept["what it lights"] = lit
	for named: String in kept:
		var overlap: Rect2 = rect.intersection(kept[named])
		if overlap.size.x > ClipCheck.SLACK and overlap.size.y > ClipCheck.SLACK:
			_problems.append("%s: %s over %s %s" % [context, rect, named, kept[named]])


## Checks that a slip line of more than two words, when it wraps, ends on two words or more
## and no line ends on a word of one or two letters, as the label lays it out.
func _check_last_line(context: String, slip: TutorialSlip) -> void:
	if slip.line().split(" ", false).size() <= 2:
		return
	var label: Label = slip.find_children("*", "Label", false, false)[0] as Label
	var paragraph: TextParagraph = TextParagraph.new()
	paragraph.width = label.size.x
	paragraph.break_flags = (
		TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	)
	var px: int = label.get_theme_font_size("font_size")
	paragraph.add_string(label.text, label.get_theme_font("font"), px)
	var lines: int = paragraph.get_line_count()
	if lines != label.get_line_count():
		_problems.append(
			"%s: laid in %d lines, the label %d" % [context, lines, label.get_line_count()]
		)
	var line_range: Vector2i = paragraph.get_line_range(lines - 1)
	var last_line: String = label.text.substr(line_range.x, line_range.y - line_range.x)
	if lines > 1 and last_line.replace(WordBox.NO_BREAK, " ").split(" ", false).size() < 2:
		_problems.append("%s: its last line is one word, %s" % [context, last_line])
	for index: int in lines - 1:
		line_range = paragraph.get_line_range(index)
		var line_text: String = label.text.substr(line_range.x, line_range.y - line_range.x)
		var words: PackedStringArray = line_text.replace(WordBox.NO_BREAK, " ").split(" ", false)
		if not words.is_empty() and WordBox.is_short(words[words.size() - 1]):
			_problems.append("%s: line %d ends on a short word, %s" % [context, index, line_text])


## Checks that the slip at `rect` lies inside each open sheet's inner rule or off the sheet.
func _check_sheets(context: String, rect: Rect2) -> void:
	var guide: Object = _app.switcher.current()
	if guide is TableScreen:
		guide = (guide as TableScreen).tutorial
	if guide == null or not guide.has_method("tutorial_sheets"):
		return
	var sheets: Dictionary[Rect2, Rect2] = guide.call("tutorial_sheets")
	for sheet: Rect2 in sheets:
		_over_sheets += 1
		var inside: bool = sheets[sheet].grow(ClipCheck.SLACK).encloses(rect)
		var overlap: Rect2 = rect.intersection(sheet)
		var off: bool = overlap.size.x <= ClipCheck.SLACK or overlap.size.y <= ClipCheck.SLACK
		if not (inside or off):
			_problems.append(
				"%s: %s over the frame of %s, inside %s" % [context, rect, sheet, sheets[sheet]]
			)


## Returns the rect of each visible plate, notice, stall, board and door of the shop, by name.
func _kept(store: StoreScreen) -> Dictionary[String, Rect2]:
	var blocks: Dictionary[String, Control] = store.blocks()
	var named: Dictionary[String, Control] = {
		"sign": blocks["heading"],
		"booklet": blocks["coupons"],
		"rail and its notices": blocks["notes"].get_parent() as Control,
		"shelf plates": store.shelf.row,
		"Deck": store.shelf.deck,
		"door": store.shelf.door,
		"board": blocks["board"],
		"counter": blocks["shelf"],
		"plot or Directives": blocks["side"],
	}
	if store.shelf.curtain != null:
		named["Black market"] = store.shelf.curtain
	var index: int = 0
	for child: Node in store.cadres.row.get_children():
		index += 1
		if not child is EmptyPlace:
			named["Cadre %d" % index] = child as Control
		for notice: Node in child.get_children() if child is EmptyPlace else []:
			named["notice in place %d" % index] = notice as Control
	var kept: Dictionary[String, Rect2] = {"door's notice": store.shelf.door.notice_on_screen()}
	for label: String in named:
		var control: Control = named[label]
		if (
			control != null
			and control.is_visible_in_tree()
			and control.get_global_rect().has_area()
		):
			kept[label] = control.get_global_rect()
	return kept


## Checks that a step and its follow-up shown on one page share a top left corner, and so do
## a follow-up and the next step's line.
func _check_corners(context: String) -> void:
	var steps: Array[TutorialStep] = RunTutorial.SCRIPT.steps
	for index: int in steps.size() * 2 - 1:
		var step: TutorialStep = steps[floori(index / 2.0)]
		var is_follow_up: bool = index % 2 == 1
		var first_key: String = step.then_key if is_follow_up else step.prompt_key
		var second_key: String = (
			steps[floori(index / 2.0) + 1].prompt_key if is_follow_up else step.then_key
		)
		if (
			not (_corners.has(first_key) and _corners.has(second_key))
			or _pages[first_key] != _pages[second_key]
		):
			continue
		var drift: float = _corners[first_key].distance_to(_corners[second_key])
		if drift > ClipCheck.SLACK:
			_problems.append(
				(
					"%s: %s at %s, %s at %s"
					% [context, first_key, _corners[first_key], second_key, _corners[second_key]]
				)
			)
