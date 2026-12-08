class_name TableTutorial
extends RefCounted
## The table's part in the arrival (ADR 0026): it reports where the run stands once the
## table's events have played and the cards on top of the trick have landed, and tells
## the arrival when a new deal begins, so a follow-up waits for the villagers' answer it
## speaks of. It puts a play step's cards up as chosen with the cursor on the first,
## tells the arrival when the rules card closes, and names what the arrival lights and
## where its slip stands: in the player's eye line, in the board's top lane between the
## seats, clear of the seats, the cards in play, the hand, the prompt, the ledger and
## the bar.

## The highest the slip's top may stand, level with the seats' tops under the rack
## (`DeskTop.seat_top`, ADR 0046).
const HOME_TOP: float = 146.0
## The gap the slip keeps from a seat, a sheet and the prompt it stands beside, in pixels.
const HOME_GAP: float = 16.0
## The longest a report waits for a play's cards to land, in milliseconds, so a flight
## that never ends cannot hold the arrival.
const LANDING_WAIT_MSEC: int = 3000
## No report waits to be sent.
const NO_REPORT: int = -2
## How much wider the slip is tried at a time where its lane asks.
const LANE_STEP: float = 8.0

## The bar whose Menu's corner the arrival's Skip stands beside; set by the table.
var hud: TableHud = null
## Wang's seat, which the slip stands under while the claim sheet is up; set by the table.
var seat: SeatPanel = null

var _app: App
var _actions: ActionBar
var _hand: HandModel
var _hand_view: HandView
var _need_panel: NeedPanel
var _cheat_sheet: CheatSheet
var _pause: PauseMenu
var _dressing: DreadDressing
## The step whose cards were last put up, so a player's own change is kept.
var _picked_for: int = -1
var _pile: TrickPile
## What the run waits on, held until the top play has landed, or NO_REPORT; and until when.
var _report: int = NO_REPORT
var _report_by: int = 0
## Where the top play's cards stood on the frame before, to see that they have stopped.
var _pose: Array[Transform2D] = []
## The slip's width in the top lane, and the type size it was found for.
var _lane: float = TutorialSlip.WIDTH
var _lane_for_px: int = 0


## Gives the tutorial guide the app, the action bar, the hand, the need panel, the rules card, the
## menu and the dressing it points at and keeps clear of.
func setup(
	app: App,
	actions: ActionBar,
	hand_view: HandView,
	need_panel: NeedPanel,
	cheat_sheet: CheatSheet,
	pause: PauseMenu,
	dressing: DreadDressing
) -> void:
	_app = app
	_dressing = dressing
	_actions = actions
	_hand = app.hand
	_hand_view = hand_view
	_need_panel = need_panel
	_cheat_sheet = cheat_sheet
	_pause = pause
	var director: TutorialDirector = app.arrival.director
	if director == null:
		return
	director.changed.connect(_on_changed)
	cheat_sheet.visibility_changed.connect(_on_sheet)


## The trick and the event queue the table plays the run's answers on.
func watch(pile: TrickPile, player: EventPlayer) -> void:
	_pile = pile
	player.played.connect(_on_played)


## The table's events have all played: the run waits on awaiting. It is reported once the
## top play's cards have landed.
func settled(awaiting: int) -> void:
	if _app.arrival.director == null:
		return
	_report = awaiting
	_report_by = Time.get_ticks_msec() + LANDING_WAIT_MSEC
	_pose.clear()
	_report_when_landed()


func _report_when_landed() -> void:
	if _report == NO_REPORT:
		return
	if not _landed() and Time.get_ticks_msec() < _report_by and _pile.is_inside_tree():
		_pile.get_tree().process_frame.connect(_report_when_landed, CONNECT_ONE_SHOT)
		return
	var awaiting: int = _report
	_report = NO_REPORT
	var director: TutorialDirector = _app.arrival.director
	# The table may have given way to another screen, which reports for itself.
	if director != null and _pile.is_visible_in_tree():
		director.ready(ScreenId.TABLE, awaiting)


## True when the trick is empty, or every card of the play on top has landed and stood
## still since the frame before, so a sweep that starts this frame is seen moving.
func _landed() -> bool:
	var views: Array[CardView] = _pile.top_views()
	if views.is_empty():
		return true
	var rest: Vector2 = Vector2.ONE * TrickPile.PLAY_SCALE
	var pose: Array[Transform2D] = []
	var resting: bool = true
	for view: CardView in views:
		pose.append(view.get_transform())
		resting = resting and view.scale.is_equal_approx(rest)
	var still: bool = pose == _pose
	_pose = pose
	return resting and still


## A new deal ends the answer to the last action: what came before it has been shown.
func _on_played(event: RunEvent) -> void:
	var director: TutorialDirector = _app.arrival.director
	if director != null and event.type == RunEvent.Type.DEALT:
		director.answered()


## True where what the step asks for lies on cream paper: Declare, on the claim sheet.
func tutorial_on_paper(key: String) -> bool:
	return key == "declare"


## What the step asks for, each thing lit by itself. A play step's cards are put up as
## chosen, so what is left to press is Play; a card the player has put down again is lit
## in its place.
func tutorial_rects(key: String) -> Array[Rect2]:
	var rects: Array[Rect2] = []
	if key != "cards":
		rects.append(tutorial_rect(key))
		return rects
	for card_id: int in _app.arrival.director.cards():
		if not _hand.is_selected(card_id):
			rects.append(_hand_view.card_rect(card_id))
	if rects.is_empty():
		rects.append(_visible_rect(_actions.play))
	return rects


## Stands the slip at its home at the table, whatever the step, and returns true. In the
## board's top lane its top is the seat cards' top and its middle the board's centre
## line, so a follow-up's plate grows it down and never moves it. While the claim sheet is
## up it stands beside the sheet in the board's right margin, under Wang's seat and over
## the prompt, as wide as that room; while the Rules booklet is open, in the empty foot of
## its right page. It covers no seat, no sheet's words and no control. Where the booklet's
## page leaves no room it returns false, and the arrival stands it by the step's target.
func tutorial_place(slip: TutorialSlip) -> bool:
	if _cheat_sheet.visible:
		return _place_on_page(slip)
	if _need_panel.visible:
		var room: Rect2 = _beside_sheet()
		slip.set_width(minf(TutorialSlip.WIDTH, room.size.x))
		slip.set_most_tall(room.size.y)
		slip.global_position = room.position
		return true
	var wide: float = _lane_width(slip)
	slip.set_width(wide)
	slip.set_most_tall(TableDesk.pile_rect().position.y - HOME_TOP)
	slip.global_position = Vector2(TableDesk.centre_x() - wide / 2.0, HOME_TOP)
	return true


## The slip's width in the board's top lane at the text size chosen now: its usual width,
## or as much wider, up to the room between the seat cards less their gap, as keeps every
## line the table steps say clear of the trick with "Got it" under it. One width for every
## step at a size, so the slip never moves its corner between a step and its follow-up.
func _lane_width(slip: TutorialSlip) -> float:
	var px: int = TextSize.px(TutorialSlip.TEXT_SIZE)
	if _lane_for_px == px:
		return _lane
	_lane_for_px = px
	var lines: Array[String] = []
	var director: TutorialDirector = _app.arrival.director
	if director != null:
		for key: String in director.line_keys(ScreenId.TABLE):
			lines.append(tr(key))
	var room: float = TableDesk.pile_rect().position.y - HOME_TOP
	var seats: float = TableDesk.seat_rect(Seats.RIGHT).position.x
	var most: float = seats - TableDesk.seat_rect(Seats.LEFT).end.x - HOME_GAP * 2.0
	# A line is over while it stands past the trick and more width would make it shorter.
	var over: Callable = func(line: String) -> bool:
		var tall: float = slip.tall_for(line, _lane, true)
		return tall > room and slip.tall_for(line, most, true) < tall
	_lane = TutorialSlip.WIDTH
	while _lane < most and lines.any(over):
		_lane = minf(_lane + LANE_STEP, most)
	return _lane


## The board's margin right of the claim sheet: from the sheet's edge to the board's right
## line, from under Wang's seat down to the prompt's slip. The arrival's deals have no
## rules in force, whose slip would stand under the seat.
func _beside_sheet() -> Rect2:
	var sheet: Rect2 = _need_panel.get_global_rect()
	var top: float = seat.get_global_rect().end.y if seat != null else HOME_TOP
	var left: float = sheet.end.x + HOME_GAP
	var foot: float = _actions.slip_rect().position.y - HOME_GAP
	return Rect2(left, top + HOME_GAP, TableDesk.right_line() - left, foot - top - HOME_GAP)


## Stands the slip in the empty foot of the open booklet's right page, its corner on the
## page's, as wide as the page's words at most; false where the page has no room for it.
func _place_on_page(slip: TutorialSlip) -> bool:
	var room: Rect2 = _cheat_sheet.free_foot()
	if room.size.x <= 0.0:
		return false
	slip.set_width(minf(TutorialSlip.WIDTH, room.size.x))
	slip.set_most_tall(room.size.y)
	slip.reset_size()
	if slip.size.y > room.size.y:
		return false
	slip.global_position = room.end - slip.size
	return true


## The screen rectangle of the table piece a tutorial step names by key, or none when it is not on
## screen.
func tutorial_rect(key: String) -> Rect2:
	match key:
		"cards":
			var rect: Rect2 = Rect2()
			for card_id: int in _app.arrival.director.cards():
				var card: Rect2 = _hand_view.card_rect(card_id)
				rect = card if not rect.has_area() else rect.merge(card)
			return rect
	return _visible_rect(_control(key))


## The control a step calls by key, which takes the focus as the step starts: Play for the
## cards to play, or the control named; null for none, or none in view.
func tutorial_target(key: String) -> Control:
	var control: Control = _actions.play if key == "cards" else _control(key)
	return control if control != null and control.is_visible_in_tree() else null


## The control key names, shown or not; null for a key that names none.
func _control(key: String) -> Button:
	var buttons: Dictionary[String, Button] = {
		"pass": _actions.pass_turn,
		"decline": _actions.decline,
		"call": _actions.call_landlord,
		"rules": _actions.rules,
		"rules_close": _cheat_sheet.close_button(),
		"declare": _need_panel.declare_button(),
	}
	return buttons.get(key, null)


## The player's hand, which the slip never covers, unless the rules card covers it, and
## the brigade notice on the wall.
func tutorial_avoid() -> Array[Rect2]:
	var avoid: Array[Rect2] = []
	if not _cheat_sheet.visible:
		avoid.append(_hand_view.get_global_rect())
	if _dressing.notice_rect().has_area():
		avoid.append(_dressing.notice_rect())
	return avoid


## The table's sheets open now on screen, each keyed to the room inside its printed inner
## rule: the claim sheet, and the Rules booklet open on its pages.
func tutorial_sheets() -> Dictionary[Rect2, Rect2]:
	var sheets: Dictionary[Rect2, Rect2] = {}
	if _need_panel.visible:
		var claim: Rect2 = _need_panel.get_global_rect()
		sheets[claim] = claim.grow(-NeedPanel.INNER_RULE)
	if _cheat_sheet.visible:
		var booklet: Rect2 = _cheat_sheet.sheet_rect()
		sheets[booklet] = booklet.grow(-SheetPad.RULE)
	return sheets


## The things the step lights by their own glows: the cards still to be put up, or the
## control to press. A sheet's button has no glow of its own, and the arrival lights it
## by its outline.
func tutorial_things(key: String) -> Array[Control]:
	var things: Array[Control] = []
	if key == "cards":
		for view: CardView in _hand_view.views():
			if (
				view.card_id in _app.arrival.director.cards()
				and not _hand.is_selected(view.card_id)
			):
				things.append(view)
		if things.is_empty() and _actions.play.is_visible_in_tree():
			things.append(_actions.play)
		return things
	var button: Button = _control(key)
	if button != null and button.is_visible_in_tree():
		things.append(button)
	return things


## How dark the table's own sheet lays the desk now, over Menu: the arrival's Skip, its
## twin, dims as far and cannot be pressed. Clear while no sheet is open.
func tutorial_dim() -> Color:
	return CheatSheet.DIM if _cheat_sheet.visible else Color(CheatSheet.DIM, 0.0)


## Where the arrival's Skip stands here: on the rack, one gap left of Menu's keys, its
## plate Menu's twin; elsewhere it stands where Menu's plate does here.
func tutorial_skip(extent: Vector2) -> Rect2:
	return hud.keep_corner(extent.x)


## True while the table's menu is open over everything.
func tutorial_hidden() -> bool:
	return _pause.visible


func _visible_rect(control: Control) -> Rect2:
	if control == null or not control.is_visible_in_tree():
		return Rect2()
	return control.get_global_rect()


## A play step's cards go up as chosen, once, with the cursor on the first of them.
func _on_changed() -> void:
	var director: TutorialDirector = _app.arrival.director
	if director == null or director.cards().is_empty() or _picked_for == director.index():
		return
	_picked_for = director.index()
	var ids: Array[int] = []
	ids.assign(Array(director.cards()))
	_hand.select_only(ids)
	_hand_view.point_cursor(ids[0])


func _on_sheet() -> void:
	var director: TutorialDirector = _app.arrival.director
	if director != null and not _cheat_sheet.visible:
		director.note("rules_close")
