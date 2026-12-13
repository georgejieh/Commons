class_name TableColumns
extends RefCounted
## Lays out the table's two side columns under the seats so nothing overlaps. Each column
## gives way in a fixed order until its contents fit.
## Left: drop the brigade notice, then shrink the seat's intel and speech text, then the
## tray's lift room. Right: drop the roster, then the slip's rule names, then shrink rule
## text, then the seat's intel text.

## Gap between a seat's bottom and the piece below it, and above the action column.
const GAP: float = 8.0
## Gap between the seat's bottom and the tray.
const TRAY_GAP: float = 4.0
## Gap between the tray and the notice, and between the notice and the strip.
const NOTICE_GAP: float = 12.0

## Number of column layouts run so far. Used by tests.
var refits: int = 0

var _left: SeatPanel
var _right: SeatPanel
var _tray: CampaignTray
var _dressing: DreadDressing
var _strip: DebuffStrip
var _actions: ActionBar
## Top of the action column at its tallest, measured once the table is laid out.
var _floor: float = -1.0
## True while a second layout is queued for the end of the frame.
var _again: bool = false
## True while a column is being laid out, so signals it triggers cannot start another.
var _fitting: bool = false


## Sets the seats, tray, dressing, rules slip and action bar to lay out. The right column
## is laid out when the slip is shown; the left when the tray changes or refreshes.
func setup(
	seats: Dictionary[int, SeatPanel],
	tray: CampaignTray,
	dressing: DreadDressing,
	strip: DebuffStrip,
	actions: ActionBar
) -> void:
	_left = seats[Seats.LEFT]
	_right = seats[Seats.RIGHT]
	_tray = tray
	_dressing = dressing
	_strip = strip
	_actions = actions
	strip.shown.connect(fit_right)
	tray.changed.connect(fit_left)
	# The held leaflets can change without the tray's own state changing.
	tray.refreshed.connect(fit_left)


## Lays both columns out now and again once the frame's layout has settled, because a
## seat's lines reach their final size only then. Calls made during a layout are ignored.
func fit() -> void:
	fit_left()
	fit_right()
	if not _again:
		_again = true
		_fit_again.call_deferred()


func _fit_again() -> void:
	_again = false
	if is_instance_valid(_left) and _left.is_inside_tree():
		fit_left()
		fit_right()


## Lays out the left column: the seat, the tray and the notice, top to bottom.
func fit_left() -> void:
	if _fitting:
		return
	_fitting = true
	refits += 1
	_left.put_away_intel(false)
	_left.fit_intel(TextSize.px(SeatPanel.INTEL_SIZE))
	_fit_words(TextSize.px(SeatSpeech.SIZE))
	_tray.keep_lift_room(true)
	if not _tray.visible:
		_dressing.take_down_notice(false)
	elif not _fit_tray() and _tray.armed_slot() >= 0 and _left.has_intel():
		# Last resort: hide the seat's intel until the Campaign is used or put down.
		_left.put_away_intel(true)
		_fit_words(TextSize.px(SeatSpeech.SIZE))
		_fit_tray()
	_fitting = false


## Shrinks the left column step by step until the tray fits. Returns false if even the last
## step leaves it too tall.
func _fit_tray() -> bool:
	var intel_px: int = _left.intel_size()
	var least_px: int = TextSize.least(SeatPanel.INTEL_SIZE)
	var words_px: int = _left.speech_line.type_size()
	var lift_kept: bool = true
	while true:
		# The leaflets sit NOTICE_GAP above the notice when the seat leaves room, and keep
		# that position when one is armed so arming does not move them.
		var notice_limit: float = _dressing.notice_top() - NOTICE_GAP
		var top: float = maxf(_tray_top(), notice_limit - _tray.resting_height())
		var tray_height: float = _tray.standing_height(false)
		if top + tray_height <= notice_limit:
			_settle_tray(top, false)
			return true
		if top + tray_height <= DreadDressing.notice_at().end.y:
			_settle_tray(top, true)
			return true
		if intel_px > least_px and _left.has_intel():
			intel_px -= 1
			_left.fit_intel(intel_px)
		elif words_px > TextSize.least(SeatSpeech.SIZE):
			words_px -= 1
			_fit_words(words_px)
		elif lift_kept and _tray.armed_slot() < 0:
			lift_kept = false
			_tray.keep_lift_room(false)
		else:
			_settle_tray(top, true)
			return false
	return false


## Sets the left seat's maximum speech font size, which sets the room reserved for it.
func _fit_words(px: int) -> void:
	_left.speech_line.fit_type(px)


## Lays out the right column: the seat, the rules slip and the roster, top to bottom.
func fit_right() -> void:
	if _fitting:
		return
	_fitting = true
	refits += 1
	_right.fit_intel(TextSize.px(SeatPanel.INTEL_SIZE))
	_place_strip()
	_strip.allow_count = false
	_strip.refit()
	var intel_px: int = _right.intel_size()
	var least_px: int = TextSize.least(SeatPanel.INTEL_SIZE)
	while _right.has_intel() and not _strip.fits() and intel_px > least_px:
		intel_px -= 1
		_right.fit_intel(intel_px)
		_place_strip()
		_strip.refit()
	if not _strip.fits():
		_strip.allow_count = true
		_strip.refit()
	# Keep the roster clear of the slip's space even when no rule is in force yet.
	var strip_height: float = maxf(_strip.standing(), _strip.size.y)
	_dressing.hang_roster(_strip_top() + strip_height + GAP, floor_top() - GAP)
	_fitting = false


## Returns the top of the action column with the prompt box over its tallest row (playing or
## bidding), never higher than at Standard text size. Also limited to the top of a lifted
## hand card, because the slip overlaps the hand's right end.
func floor_top() -> float:
	if _floor < 0.0:
		var column_height: float = 0.0
		for bidding: bool in [false, true]:
			column_height = maxf(column_height, _actions.tallest(bidding))
		var lifted_top: float = TableDesk.DESK.hand.position.y - HandView.LIFT
		_floor = minf(_actions.held().end.y - column_height, lifted_top)
	return _floor


## Returns the vertical room available for the slip below the right seat.
func _strip_room() -> float:
	return floor_top() - GAP - _strip_top()


func _place_strip() -> void:
	_strip.position.y = _strip_top()
	_strip.room = _strip_room()


func _strip_top() -> float:
	return _right.position.y + _right.get_combined_minimum_size().y + GAP


func _tray_top() -> float:
	return maxf(
		TableCampaigns.TRAY_TOP, _left.position.y + _left.get_combined_minimum_size().y + TRAY_GAP
	)


func _settle_tray(top: float, notice_down: bool) -> void:
	_tray.position.y = top
	_tray.show_heading(false)
	_dressing.take_down_notice(notice_down)
