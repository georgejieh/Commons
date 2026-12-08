extends GdUnitTestSuite
## Wang's slip at the table stands in the player's eye line (ADR 0026, ADR 0046), on any
## monitor: in the board's top lane, its top the seat cards' top and its middle the
## board's centre line; while the claim sheet is up, beside it in the board's right
## margin under Wang's seat; while the Rules booklet is open, in the empty foot of its
## right page. It is on none of the cards in play, the hand, the controls and the prompt,
## the ledger, the bar along the top, the seats, the Campaign tray, an open sheet or what
## the step lights. "Got it" stands in the same place in the slip on every step; between
## a step and its follow-up the slip's top left corner stays put while the room round it
## is the same; and one light shows at a time, the thing's own glow or the light round an
## outline. Held at every line the table steps show, at 1920x1080, 1280x800 and a
## maximized larger window, at every text size; the larger window plays with the Hint
## turned off, which the arrival never asks for.

const SETTINGS: Array[String] = [
	"content_note_seen", "reduced_motion", TextSize.SETTING, HintSetting.SETTING
]
## A 1440p monitor's maximized window, under a taskbar.
const SIZES: Array[Vector2i] = [Vector2i(1920, 1080), Vector2i(1280, 800), Vector2i(2560, 1377)]
## The first step off the table: the Quota's report.
const LAST_TABLE_STEP: int = 17
const WAIT_MSEC: int = 60000

static var _save_path: String = TestFolder.of("test_tutorial_home") + "run.json"

var _app: App = null
var _saved: Dictionary[String, Variant] = {}
var _was_size: Vector2i
## Where "Got it" stood in the slip, once seen in a walk.
var _plate: Rect2 = Rect2()
## Where the slip stood at each line of a walk, with the room it stood in.
var _corners: Dictionary[String, Vector2] = {}
var _rooms: Dictionary[String, String] = {}


func before_test() -> void:
	_was_size = get_tree().root.size
	for key: String in SETTINGS:
		_saved[key] = Settings.value(key)
	Settings.set_value("content_note_seen", true)
	Settings.set_value("reduced_motion", true)
	Saves.use_run_path(_save_path)
	Saves.run_service().delete()
	Saves.profile_service().delete()


func after_test() -> void:
	get_tree().root.size = _was_size
	for key: String in _saved:
		Settings.set_value(key, _saved[key])
	Saves.run_service().delete()
	Saves.profile_service().delete()


func test_the_slip_stands_over_the_trick_at_every_size() -> void:
	for screen_size: Vector2i in SIZES:
		for level: int in TextSize.count():
			Settings.set_value(TextSize.SETTING, level)
			Settings.set_value(HintSetting.SETTING, screen_size != SIZES[-1])
			get_tree().root.size = screen_size
			await _walk("text size %d at %s" % [level, screen_size])


## Plays the table's steps, checking the slip at every line it shows there.
func _walk(where: String) -> void:
	if _app != null and is_instance_valid(_app):
		_app.free()
	_app = AppKit.make(self)
	await await_idle_frame()
	_app.arrival.start()
	_plate = Rect2()
	_corners.clear()
	_rooms.clear()
	var checked: Dictionary[String, bool] = {}
	var deadline: int = Time.get_ticks_msec() + WAIT_MSEC
	while Time.get_ticks_msec() < deadline:
		var director: TutorialDirector = _app.arrival.director
		if director == null or director.index() >= LAST_TABLE_STEP:
			break
		var table: TableScreen = _app.switcher.current() as TableScreen
		var key: String = director.line_key()
		if table != null and not key.is_empty() and not checked.has(key):
			# The layer stands the slip on its next frame.
			await await_idle_frame()
			await await_idle_frame()
			checked[key] = true
			_check(table, "%s %s" % [where, key])
		if director.phase() == TutorialDirector.Phase.PROMPT:
			await _answer(director.step(), where)
		elif director.is_held():
			director.release()
		elif table != null:
			table.skip_events()
		await await_idle_frame()
	assert_int(_app.arrival.director.index()).override_failure_message(where).is_equal(
		LAST_TABLE_STEP
	)
	assert_int(checked.size()).override_failure_message(where).is_greater_equal(
		LAST_TABLE_STEP * 2 - 2
	)
	_check_corners(where)
	_app.arrival.end()


## Between a step and its follow-up the slip's top left corner stays put, wherever the
## room round it is the same: the claim sheet coming up between them moves it aside.
func _check_corners(where: String) -> void:
	var paired: int = 0
	for step: TutorialStep in RunTutorial.SCRIPT.steps:
		var asks: String = step.prompt_key
		var then: String = step.then_key
		if not (_corners.has(asks) and _corners.has(then)) or _rooms[asks] != _rooms[then]:
			continue
		paired += 1
		var at: String = "%s %s to %s: %s, %s" % [where, asks, then, _corners[asks], _corners[then]]
		var moved: float = _corners[asks].distance_to(_corners[then])
		assert_float(moved).override_failure_message(at).is_less_equal(ClipCheck.SLACK)
	assert_int(paired).override_failure_message(where).is_greater(floori(LAST_TABLE_STEP / 2.0))


func _check(table: TableScreen, where: String) -> void:
	var slip: TutorialSlip = _app.arrival.layer.slip()
	assert_bool(slip.is_visible_in_tree()).override_failure_message(where).is_true()
	var rect: Rect2 = slip.get_global_rect()
	var screen: Rect2 = get_tree().root.get_visible_rect().grow(ClipCheck.SLACK)
	assert_bool(screen.encloses(rect)).override_failure_message("%s %s" % [where, rect]).is_true()
	_check_light(table, where)
	if slip.go_on.visible:
		_check_plate(slip, where)
	_check_padding(slip, where)
	var rules: CheatSheet = table.cheat_sheet
	if rules.visible:
		return
	var at: String = "%s: slip %s" % [where, rect]
	var need: NeedPanel = table.need_panel
	var key: String = _app.arrival.director.line_key()
	_corners[key] = rect.position
	_rooms[key] = "sheet" if need.visible else "lane"
	if need.visible:
		# Beside the sheet by its gap, under Wang's seat by the same.
		var sheet: Rect2 = need.get_global_rect()
		var gap: float = TableTutorial.HOME_GAP - ClipCheck.SLACK
		assert_float(rect.position.x - sheet.end.x).override_failure_message(at).is_greater_equal(
			gap
		)
		var seat: Rect2 = table.seats[Seats.RIGHT].get_global_rect()
		assert_float(rect.position.y - seat.end.y).override_failure_message(at).is_greater_equal(
			gap
		)
		assert_float(rect.end.x).override_failure_message(at).is_less_equal(
			TableDesk.right_line() + ClipCheck.SLACK
		)
	else:
		assert_float(rect.get_center().x).override_failure_message(at).is_equal_approx(
			TableDesk.centre_x(), ClipCheck.SLACK
		)
		assert_float(rect.position.y).override_failure_message(at).is_equal_approx(
			TableTutorial.HOME_TOP, ClipCheck.SLACK
		)
	var kept: Dictionary[String, Rect2] = _kept(table)
	for piece: String in kept:
		var over: Rect2 = kept[piece]
		var clear: bool = not rect.intersects(over)
		assert_bool(clear).override_failure_message("%s on %s %s" % [at, piece, over]).is_true()


## "Got it" stands in one place in the slip on every step, and inside it by the paper's
## inset.
func _check_plate(slip: TutorialSlip, where: String) -> void:
	var plate: Rect2 = slip.plate_rect()
	(
		assert_bool(Rect2(Vector2.ZERO, slip.size).encloses(plate))
		. override_failure_message("%s plate %s in %s" % [where, plate, slip.size])
		. is_true()
	)
	if not _plate.has_area():
		_plate = plate
	var moved: float = maxf(
		plate.position.distance_to(_plate.position), plate.end.distance_to(_plate.end)
	)
	assert_float(moved).override_failure_message("%s plate %s" % [where, plate]).is_less_equal(
		ClipCheck.SLACK
	)


## The slip's paper stands one padding round its face at the left and the top and under
## its lowest thing, measured from its torn paint where it falls beside them, within a
## pixel (fix 10: 18 at the left, 20 over the face and 16 under the plate).
func _check_padding(slip: TutorialSlip, where: String) -> void:
	var paper: RoomBox = RoomBox.new(RoomParts.SCRAP, RoomShadow.Kind.NONE)
	var whole: Rect2 = Rect2(Vector2.ZERO, slip.size)
	var face: Rect2 = slip.face_rect()
	var lowest: Rect2 = face
	for thing: Rect2 in [slip.words_rect(), slip.plate_rect() if slip.go_on.visible else face]:
		if thing.end.y > lowest.end.y:
			lowest = thing
	var left: float = (
		face.position.x - paper.paint_in(whole, SIDE_LEFT, face.position.y, face.end.y)
	)
	var top: float = face.position.y - paper.paint_in(whole, SIDE_TOP, face.position.x, face.end.x)
	var foot: float = (
		whole.end.y
		- lowest.end.y
		- paper.paint_in(whole, SIDE_BOTTOM, lowest.position.x, lowest.end.x)
	)
	var seen: String = "%s: padding left %.1f, top %.1f, foot %.1f" % [where, left, top, foot]
	var spread: float = maxf(maxf(left, top), foot) - minf(minf(left, top), foot)
	assert_float(spread).override_failure_message(seen).is_less_equal(ClipCheck.SLACK)


## One light at a time, on what the step names: the things' own glows called, or the
## light round an outline, never both; and the slip on neither.
func _check_light(table: TableScreen, where: String) -> void:
	var layer: TutorialLayer = _app.arrival.layer
	var called: Array[Rect2] = []
	for found: Node in table.find_children("*", "RoomGlow", true, false):
		if (found as RoomGlow).is_called():
			called.append((found as RoomGlow).thing.get_global_rect())
	var lit: Array[Rect2] = layer.glow().lit()
	var framed: bool = layer.glow().framed and not lit.is_empty()
	var at: String = "%s light: called %s, framed %s" % [where, called, framed]
	assert_bool(framed and not called.is_empty()).override_failure_message(at).is_false()
	var slip: Rect2 = layer.slip().get_global_rect()
	for thing: Rect2 in called + lit:
		assert_bool(slip.intersects(thing)).override_failure_message(at).is_false()


## Everything the slip must keep clear of at the table, by name.
func _kept(table: TableScreen) -> Dictionary[String, Rect2]:
	var kept: Dictionary[String, Rect2] = {}
	var pile: TrickPile = table.pile
	# The claim sheet lies over the trick's place once a round is over; any card still on
	# the trick then is kept clear of.
	if not table.need_panel.visible:
		kept["trick"] = pile.get_global_rect()
	for card: CardView in pile.top_views():
		kept["card in play %d" % card.card_id] = card.get_global_rect()
	var hand: Control = table.hand_view
	kept["hand"] = hand.get_global_rect()
	kept["controls"] = table.actions.things_rect()
	kept["prompt"] = table.actions.slip_rect()
	var ledger: Control = table.ledger
	kept["ledger"] = (ledger.get_parent() as Control).get_global_rect()
	var hud: Control = table.hud
	kept["bar"] = hud.get_global_rect()
	var seats: Dictionary[int, SeatPanel] = table.seats
	for seat: int in seats:
		kept["seat %d" % seat] = seats[seat].get_global_rect()
	var campaigns: TableCampaigns = table.campaigns
	if campaigns.tray.visible:
		kept["campaigns"] = campaigns.tray.get_global_rect()
	if table.need_panel.visible:
		kept["claim sheet"] = table.need_panel.get_global_rect()
	return kept


func _answer(step: TutorialStep, where: String) -> void:
	match step.action:
		TutorialStep.Action.BID_PASS, TutorialStep.Action.PASS:
			await TestInput.tap_key(self, KEY_SPACE)
		TutorialStep.Action.BID_CALL, TutorialStep.Action.PLAY, TutorialStep.Action.NEED:
			await TestInput.tap_key(self, KEY_ENTER)
		TutorialStep.Action.BUTTON:
			await TestInput.tap_key(self, KEY_R)
			var table: TableScreen = _app.switcher.current() as TableScreen
			var slip: TutorialSlip = _app.arrival.layer.slip()
			var then: String = tr(step.then_key)
			await TestWait.until(
				self, func() -> bool: return slip.line() == then, "the line by the open Rules"
			)
			await await_idle_frame()
			await await_idle_frame()
			_check_on_page(table, "%s rules open" % where)
			await TestInput.tap_key(self, KEY_ESCAPE)


## While the Rules booklet is open the slip stands in its right page's empty foot: on no
## word of the booklet and not on Close, which it lights. Skip dims with Menu there and
## cannot be pressed.
func _check_on_page(table: TableScreen, where: String) -> void:
	var slip: Rect2 = _app.arrival.layer.slip().get_global_rect()
	var foot: Rect2 = table.cheat_sheet.free_foot().grow(ClipCheck.SLACK)
	(
		assert_bool(foot.encloses(slip))
		. override_failure_message("%s: slip %s in %s" % [where, slip, foot])
		. is_true()
	)
	var close: Rect2 = table.cheat_sheet.close_button().get_global_rect()
	assert_bool(slip.intersects(close)).override_failure_message(where).is_false()
	_check_light(table, where)
	var skip: Button = _app.arrival.layer.skip_button()
	assert_float(skip.modulate.v).override_failure_message(where).is_less(0.5)
	assert_int(skip.mouse_filter).override_failure_message(where).is_equal(
		Control.MOUSE_FILTER_IGNORE
	)
