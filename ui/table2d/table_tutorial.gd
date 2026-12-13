class_name TableTutorial
extends RefCounted
## The table's side of the first-launch tutorial. It reports the run's state once the table's
## events have played and the top play's cards have landed, tells the tutorial when a new deal
## begins, selects a play step's cards, and says which controls to light and where to put the
## tutorial slip, clear of the seats, the cards in play, the hand, the prompt and the bar.

## The highest the slip's top may be: level with the tops of the seat panels.
const HOME_TOP: float = 146.0
## Gap the slip keeps from a seat, a sheet and the prompt, in pixels.
const HOME_GAP: float = 16.0
## The longest a report waits for a play's cards to land, in milliseconds, so a stuck
## animation cannot block the tutorial.
const LANDING_WAIT_MSEC: int = 3000
## Marks that no report is pending.
const NO_REPORT: int = -2
## Width increment, in pixels, when widening the slip to fit its lane.
const LANE_STEP: float = 8.0

## The bar whose Menu corner the tutorial's Skip button sits beside; set by the table.
var hud: TableHud = null
## Wang's seat, under which the slip sits while the claim sheet is open; set by the table.
var seat: SeatPanel = null

var _app: App
var _actions: ActionBar
var _hand: HandModel
var _hand_view: HandView
var _need_panel: NeedPanel
var _cheat_sheet: CheatSheet
var _pause: PauseMenu
var _dressing: DreadDressing
## Index of the step whose cards were last selected, so the player's own changes are kept.
var _picked_for: int = -1
var _pile: TrickPile
## What the run waits on, held until the top play has landed, or NO_REPORT; and the deadline.
var _report: int = NO_REPORT
var _report_by: int = 0
## Transforms of the top play's cards on the previous frame, to detect that they stopped.
var _pose: Array[Transform2D] = []
## The slip's width in the top lane, and the text size in pixels it was computed for.
var _lane: float = TutorialSlip.WIDTH
var _lane_for_px: int = 0


## Gives the guide the app and the table parts it points at and keeps clear of.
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


## Sets the trick pile and the event player whose plays the guide follows.
func watch(pile: TrickPile, player: EventPlayer) -> void:
	_pile = pile
	player.played.connect(_on_played)


## Reports that the run waits on `awaiting`, once the top play's cards have landed.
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
	# Another screen may have replaced the table; it reports for itself.
	if director != null and _pile.is_visible_in_tree():
		director.ready(ScreenId.TABLE, awaiting)


## True when the trick is empty, or every card of the top play is at rest scale and did not
## move since the previous frame.
func _landed() -> bool:
	var views: Array[CardView] = _pile.top_views()
	if views.is_empty():
		return true
	var rest_scale: Vector2 = Vector2.ONE * TrickPile.PLAY_SCALE
	var pose: Array[Transform2D] = []
	var is_resting: bool = true
	for view: CardView in views:
		pose.append(view.get_transform())
		is_resting = is_resting and view.scale.is_equal_approx(rest_scale)
	var is_still: bool = pose == _pose
	_pose = pose
	return is_resting and is_still


## A new deal means the answer to the last action has been shown.
func _on_played(event: RunEvent) -> void:
	var director: TutorialDirector = _app.arrival.director
	if director != null and event.type == RunEvent.Type.DEALT:
		director.answered()


## True when the control a step names is on the cream claim sheet (only Declare).
func tutorial_on_paper(key: String) -> bool:
	return key == "declare"


## Rectangles to light for a step, one per target. A play step's cards start selected, so
## Play is the target; a card the player has deselected is lit instead.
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


## Positions the slip at the table. By default it sits in the top lane, its top level with
## the seat panels and centred on the board, so longer text grows it downward only. With
## the claim sheet open it sits in the right margin beside the sheet, under Wang's seat and
## above the prompt; with the Rules booklet open, in the empty foot of its right page. It
## covers no seat, sheet text or control. Returns false when the booklet page has no room,
## and the tutorial then places the slip by the step's target.
func tutorial_place(slip: TutorialSlip) -> bool:
	if _cheat_sheet.visible:
		return _place_on_page(slip)
	if _need_panel.visible:
		var room: Rect2 = _beside_sheet()
		slip.set_width(minf(TutorialSlip.WIDTH, room.size.x))
		slip.set_most_tall(room.size.y)
		slip.global_position = room.position
		return true
	var lane_width: float = _lane_width(slip)
	slip.set_width(lane_width)
	slip.set_most_tall(TableDesk.pile_rect().position.y - HOME_TOP)
	slip.global_position = Vector2(TableDesk.centre_x() - lane_width / 2.0, HOME_TOP)
	return true


## The slip's width in the top lane at the current text size: the usual width, or wider (up
## to the room between the seat panels less gaps) so that every table step line fits above
## the trick. One width serves all steps at a size, so the slip's corner never moves.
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
	var right_seat_left: float = TableDesk.seat_rect(Seats.RIGHT).position.x
	var max_width: float = right_seat_left - TableDesk.seat_rect(Seats.LEFT).end.x - HOME_GAP * 2.0
	# A line is too tall when it reaches the trick and more width would shorten it.
	var is_too_tall: Callable = func(line: String) -> bool:
		var height: float = slip.tall_for(line, _lane, true)
		return height > room and slip.tall_for(line, max_width, true) < height
	_lane = TutorialSlip.WIDTH
	while _lane < max_width and lines.any(is_too_tall):
		_lane = minf(_lane + LANE_STEP, max_width)
	return _lane


## The margin right of the claim sheet: from the sheet's edge to the board's right line, and
## from under Wang's seat down to the prompt's slip.
func _beside_sheet() -> Rect2:
	var sheet: Rect2 = _need_panel.get_global_rect()
	var top: float = seat.get_global_rect().end.y if seat != null else HOME_TOP
	var left: float = sheet.end.x + HOME_GAP
	var foot: float = _actions.slip_rect().position.y - HOME_GAP
	return Rect2(left, top + HOME_GAP, TableDesk.right_line() - left, foot - top - HOME_GAP)


## Places the slip in the empty foot of the open booklet's right page, aligned to the page's
## corner and no wider than the page's text; false when it does not fit.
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


## Screen rectangle of the table element a step names by `key`, or an empty rect when it is
## not on screen.
func tutorial_rect(key: String) -> Rect2:
	match key:
		"cards":
			var rect: Rect2 = Rect2()
			for card_id: int in _app.arrival.director.cards():
				var card: Rect2 = _hand_view.card_rect(card_id)
				rect = card if not rect.has_area() else rect.merge(card)
			return rect
	return _visible_rect(_control(key))


## The control a step focuses by `key`: Play for the "cards" step, else the control named;
## null when there is none or it is not visible.
func tutorial_target(key: String) -> Control:
	var control: Control = _actions.play if key == "cards" else _control(key)
	return control if control != null and control.is_visible_in_tree() else null


# Returns null for a key that names no control.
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


## Rectangles the slip must not cover: the player's hand (unless the rules card covers it)
## and the brigade notice on the wall.
func tutorial_avoid() -> Array[Rect2]:
	var avoid: Array[Rect2] = []
	if not _cheat_sheet.visible:
		avoid.append(_hand_view.get_global_rect())
	if _dressing.notice_rect().has_area():
		avoid.append(_dressing.notice_rect())
	return avoid


## The open sheets (claim sheet, Rules booklet), each mapped to its inner area inside the
## printed rule.
func tutorial_sheets() -> Dictionary[Rect2, Rect2]:
	var sheets: Dictionary[Rect2, Rect2] = {}
	if _need_panel.visible:
		var claim: Rect2 = _need_panel.get_global_rect()
		sheets[claim] = claim.grow(-NeedPanel.INNER_RULE)
	if _cheat_sheet.visible:
		var booklet: Rect2 = _cheat_sheet.sheet_rect()
		sheets[booklet] = booklet.grow(-SheetPad.RULE)
	return sheets


## Controls the step lights with their own glow: the cards still to select, or the control
## to press. A sheet's button has no glow, so the tutorial outlines it instead.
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


## The dim colour of the desk while a sheet is open, which also covers Menu and the
## tutorial's Skip button; transparent otherwise.
func tutorial_dim() -> Color:
	return CheatSheet.DIM if _cheat_sheet.visible else Color(CheatSheet.DIM, 0.0)


## Rectangle for the tutorial's Skip button of size `extent`, placed beside Menu on the bar.
func tutorial_skip(extent: Vector2) -> Rect2:
	return hud.keep_corner(extent.x)


## True while the pause menu covers the table.
func tutorial_hidden() -> bool:
	return _pause.visible


func _visible_rect(control: Control) -> Rect2:
	if control == null or not control.is_visible_in_tree():
		return Rect2()
	return control.get_global_rect()


## Selects a play step's cards once per step and points the cursor at the first.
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
