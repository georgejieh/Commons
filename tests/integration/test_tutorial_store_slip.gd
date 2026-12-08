extends GdUnitTestSuite
## Wang's slip in the state store and the black market (ADR 0026, ADR 0046), at every text
## size on both windows: on every line it says there it is clear of every shelf plate,
## notice, stall, board and door, as of what the step lights, and on the screen; and on
## any page but the table, which has homes of its own, a step and its follow-up share a top
## left corner, and so do a follow-up and the step after it (fix 10: the Quota's report
## moved it 5 px between them). It plays with motion on, as a player does, so a card the
## step calls tips toward the hand (fix 11: the store's step moved 23 px off its follow-up's
## corner as the card tipped). On every line said over an open sheet, on any page, the slip
## lies wholly inside the sheet's inner rule or wholly off the sheet (fix 11: the Quota's
## report held the corner it was first placed at, over the sheet's frame). On every page no
## line of more than two words, step or follow-up, ends on a laid line of one word (fix 12:
## "more." stood alone under the tutor's tenth step), nor any laid line on a word of one or
## two letters (fix 14: lines ended on "so", "I" and "me").

const SETTINGS: Array[String] = ["content_note_seen", "reduced_motion", TextSize.SETTING]
## The pages the shops' lines are said on.
const SHOPS: Array[String] = [ScreenId.STORE, ScreenId.BLACK_MARKET]
## The longest any wait may take, in milliseconds.
const WAIT_MSEC: int = 30000

static var _save_path: String = TestFolder.of("test_tutorial_store_slip") + "run.json"

var _app: App = null
var _was_size: Vector2i
var _saved: Dictionary[String, Variant] = {}
## Where the slip stood at each line said off the table, and on which page.
var _corners: Dictionary[String, Vector2] = {}
var _pages: Dictionary[String, String] = {}
## The lines seen on each page, as "page key".
var _seen: Dictionary[String, bool] = {}
## How many lines were said over an open sheet.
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
	# The claim sheet, the Rules booklet and the Quota's report, at every size.
	assert_int(_over_sheets).is_greater_equal(TextSize.count() * ClipCheck.SIZES.size() * 3)


## Plays the arrival with the keys a player would press, checking the slip at every line
## it says in a shop.
func _walk(where: String) -> void:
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
			_check("%s %s" % [where, key], key)
		if director.phase() == TutorialDirector.Phase.PROMPT:
			await _answer(director.step())
		elif director.is_held():
			director.release()
		var table: TableScreen = _app.switcher.current() as TableScreen
		if table != null:
			table.skip_events()
		await await_idle_frame()
	assert_bool(_app.arrival.is_running()).override_failure_message(where).is_false()


func _answer(step: TutorialStep) -> void:
	var asked: int = _app.arrival.director.index()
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
			# The layer puts the focus on what the step lights once it shows, or on the way to
			# the step's page; with motion on, a page may still be coming in.
			await await_idle_frame()
			await await_idle_frame()
			if page == step.screen:
				await TestWait.until(
					self, _focus_on.bind(step.button), "the focus on %s" % step.button
				)
			# A shop takes no press while a purchase is still being acted out.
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
				or director.index() != asked
				or director.phase() != TutorialDirector.Phase.PROMPT
				or _app.switcher.current_id() != page
			),
		"step %d taken" % asked
	)


## Waits until the slip and what the step lights have come to rest: a called card tips
## toward the hand as the step gives it the focus.
func _settled() -> void:
	var layer: TutorialLayer = _app.arrival.layer
	var read: Callable = func() -> Array[Rect2]:
		return [layer.slip().get_global_rect(), layer.glow().lit_area()]
	await TestWait.still(self, read, "the slip and its light at rest")


## True while the focus is on the control the step names, or in it.
func _focus_on(key: String) -> bool:
	var guide: Object = _app.switcher.current()
	var target: Control = _app.arrival.layer.begin_button() if key == "begin" else null
	if target == null and guide != null and guide.has_method("tutorial_target"):
		target = guide.call("tutorial_target", key)
	var owner_now: Control = get_viewport().gui_get_focus_owner()
	if target == null or owner_now == null:
		return false
	return owner_now == target or target.is_ancestor_of(owner_now)


## Where the slip stands: wholly inside or wholly off every sheet open; off the table, its
## corner; in a shop, on screen, clear of what the step lights and of every plate, notice,
## stall, board and door there, each named.
func _check(where: String, key: String) -> void:
	var store: StoreScreen = _app.switcher.current() as StoreScreen
	var slip: TutorialSlip = _app.arrival.layer.slip()
	if not slip.is_visible_in_tree():
		return
	var rect: Rect2 = slip.get_global_rect()
	_check_sheets(where, rect)
	_check_last_line(where, slip)
	if _app.switcher.current_id() == ScreenId.TABLE:
		return
	_corners[key] = rect.position
	_pages[key] = _app.switcher.current_id()
	if store == null:
		return
	var screen: Rect2 = get_tree().root.get_visible_rect().grow(ClipCheck.SLACK)
	if not screen.encloses(rect):
		_problems.append("%s: %s off the screen" % [where, rect])
	var lit: Rect2 = _app.arrival.layer.glow().lit_area()
	var kept: Dictionary[String, Rect2] = _kept(store)
	if lit.has_area():
		kept["what it lights"] = lit
	for named: String in kept:
		var shared: Rect2 = rect.intersection(kept[named])
		if shared.size.x > ClipCheck.SLACK and shared.size.y > ClipCheck.SLACK:
			_problems.append("%s: %s over %s %s" % [where, rect, named, kept[named]])


## The slip's line, if it has more than two words and wraps, ends on two words or more, as
## its label lays it.
func _check_last_line(where: String, slip: TutorialSlip) -> void:
	if slip.line().split(" ", false).size() <= 2:
		return
	var label: Label = slip.find_children("*", "Label", false, false)[0] as Label
	var laid: TextParagraph = TextParagraph.new()
	laid.width = label.size.x
	laid.break_flags = (
		TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	)
	var px: int = label.get_theme_font_size("font_size")
	laid.add_string(label.text, label.get_theme_font("font"), px)
	var lines: int = laid.get_line_count()
	if lines != label.get_line_count():
		_problems.append(
			"%s: laid in %d lines, the label %d" % [where, lines, label.get_line_count()]
		)
	var span: Vector2i = laid.get_line_range(lines - 1)
	var last: String = label.text.substr(span.x, span.y - span.x)
	if lines > 1 and last.replace(WordBox.NO_BREAK, " ").split(" ", false).size() < 2:
		_problems.append("%s: its last line is one word, %s" % [where, last])
	for index: int in lines - 1:
		span = laid.get_line_range(index)
		var said: String = label.text.substr(span.x, span.y - span.x)
		var words: PackedStringArray = said.replace(WordBox.NO_BREAK, " ").split(" ", false)
		if not words.is_empty() and WordBox.is_short(words[words.size() - 1]):
			_problems.append("%s: line %d ends on a short word, %s" % [where, index, said])


## The slip at rect lies wholly inside each open sheet's inner rule or wholly off it.
func _check_sheets(where: String, rect: Rect2) -> void:
	var guide: Object = _app.switcher.current()
	if guide is TableScreen:
		guide = (guide as TableScreen).tutorial
	if guide == null or not guide.has_method("tutorial_sheets"):
		return
	var sheets: Dictionary[Rect2, Rect2] = guide.call("tutorial_sheets")
	for paper: Rect2 in sheets:
		_over_sheets += 1
		var inside: bool = sheets[paper].grow(ClipCheck.SLACK).encloses(rect)
		var shared: Rect2 = rect.intersection(paper)
		var off: bool = shared.size.x <= ClipCheck.SLACK or shared.size.y <= ClipCheck.SLACK
		if not (inside or off):
			_problems.append(
				"%s: %s over the frame of %s, inside %s" % [where, rect, paper, sheets[paper]]
			)


## Every plate, notice, stall, board and door on the shop shown, by name.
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
		for hung: Node in child.get_children() if child is EmptyPlace else []:
			named["notice in place %d" % index] = hung as Control
	var kept: Dictionary[String, Rect2] = {"door's notice": store.shelf.door.notice_on_screen()}
	for each: String in named:
		var thing: Control = named[each]
		if thing != null and thing.is_visible_in_tree() and thing.get_global_rect().has_area():
			kept[each] = thing.get_global_rect()
	return kept


## A step and its follow-up said on one page share a top left corner, and so do a
## follow-up and the next step's line.
func _check_corners(where: String) -> void:
	var steps: Array[TutorialStep] = RunTutorial.SCRIPT.steps
	for index: int in steps.size() * 2 - 1:
		var step: TutorialStep = steps[floori(index / 2.0)]
		var onward: bool = index % 2 == 1
		var asks: String = step.then_key if onward else step.prompt_key
		var then: String = steps[floori(index / 2.0) + 1].prompt_key if onward else step.then_key
		if not (_corners.has(asks) and _corners.has(then)) or _pages[asks] != _pages[then]:
			continue
		var moved: float = _corners[asks].distance_to(_corners[then])
		if moved > ClipCheck.SLACK:
			_problems.append(
				"%s: %s at %s, %s at %s" % [where, asks, _corners[asks], then, _corners[then]]
			)
