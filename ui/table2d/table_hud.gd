class_name TableHud
extends Control
## The rack along the desk's far edge showing the run's figures: calendar, Quota, Famine and
## Denunciation gauges, coupon booklet and Menu button, spaced by RackRow. A meter change plays
## when the table reopens (MeterMemory). It reads the run and never changes it.

## Font size of the status line at Standard text size; it shrinks to fit its leaf but
## never below Standard.
const STATUS_SIZE: int = 26
## Font size of the coupons label at Standard text size.
const COUPONS_SIZE: int = 26
## Font size of the Quota count on its bar at Standard text size.
const QUOTA_SIZE: int = 20
## Key of the Quota bar, alongside the two meters' keys.
const QUOTA: String = "quota"
## Font size of the Menu label and other corner controls at Standard text size.
const MENU_SIZE: int = 18

## Label with the player's place in the run, on the calendar leaf.
var status: Label = Label.new()
## Label with the coupons held, on the booklet cover.
var coupons: Label = Label.new()
## The Quota bar; it fills as work points arrive and is sealed when met.
var quota: QuotaBar = QuotaBar.new()
## The Famine meter's bar.
var famine: MeterStrip = MeterStrip.new(TableDesk.DESK.meter_inks[0], RunDefaults.METERS.famine)
## The Denunciation meter's bar.
var denunciation: MeterStrip = MeterStrip.new(
	TableDesk.DESK.meter_inks[1], RunDefaults.METERS.denunciation
)
## The Menu button (a plate with keys on a hook beside it); opens the pause menu.
var menu: PropButton = PropButton.new(
	RoomParts.KEYS, RoomParts.KEYS_SWUNG, PropButton.Opens.ON_HOVER, false, false
)
## Rack props that react to a click, by name. Used by tests and the playtest walks.
var toys: Dictionary[String, DeskToy] = {}

var _desk: DeskTop = TableDesk.DESK
var _target: float = 1.0
## Width reserved left of Menu's keys, such as for the arrival's Skip; 0 for none.
var _corner_wide: float = 0.0
## Each meter on the rack, by name.
var _meters: Dictionary[String, RackMeter] = {}
## The run as last read by show_state() or sync(); null before either.
var _state: RunView = null
## True once the first sync has brought the meters up to the run's values.
var _caught_up: bool = false
## Target value of each bar: the Quota's progress and both meters.
var _goals: Dictionary[String, float] = {
	QUOTA: 0.0, RunCorrections.FAMINE: 0.0, RunCorrections.DENUNCIATION: 0.0
}
var _tweens: Dictionary[String, Tween] = {}
var _row: RackRow = RackRow.new()
var _calendar: PanelContainer = RoomKit.panel(
	RoomParts.CALENDAR, RoomShadow.Kind.STANDS, Vector4.ZERO
)
var _booklet: CouponBooklet = CouponBooklet.new(coupons)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row.widest = _desk.rack_gap
	_row.line = RackLine.rail_line()
	_row.position = Vector2(_desk.rack.position.x, 0.0)
	_row.size = Vector2(_desk.rack.size.x, 2.0 * _row.line)
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_row)
	_lay_calendar()
	var quota_plate: PanelContainer = _gauge()
	var plate_extra: float = RackGauge.room_of(quota_plate).x
	_row.add_child(quota_plate)
	_row.gives = quota
	_row.gives_full = _desk.quota_bar.x + plate_extra
	_row.gives_least = _desk.quota_least + plate_extra
	_lay_meter(RunCorrections.FAMINE, famine, RoomParts.SACK)
	_lay_meter(RunCorrections.DENUNCIATION, denunciation, RoomParts.SUGGESTION_BOX)
	coupons.add_theme_font_size_override("font_size", TextSize.px(COUPONS_SIZE))
	coupons.add_theme_font_override("font", ScreenKit.DISPLAY_BOLD)
	_row.add_child(_booklet)
	toys["calendar"] = DeskToy.make(_calendar, ThingMotion.Kind.LEAF)
	toys["booklet"] = DeskToy.make(_booklet, ThingMotion.Kind.RIFFLE)
	_lay_menu()
	menu.minimum_size_changed.connect(_pin_corner)
	_pin_corner()


## Positions Menu's plate per RackLine.menu_plate() with its keys beside it, and sizes the
## rack row to end at the keys, leaving room for Skip when requested.
func _pin_corner() -> void:
	menu.size = menu.get_combined_minimum_size()
	var plate: Rect2 = menu.plate_rect()
	var paint_end: float = RackLine.plate_paint(plate).end.x
	menu.position = Vector2(
		RackLine.menu_end() - paint_end, RackLine.rail_line() - plate.get_center().y
	)
	_row.tail = _skip_paint().size.x if _corner_wide > 0.0 else 0.0
	_row.room = _keys_left() - _desk.rack.position.x


## Returns the screen x position where the keys' paint starts at rest.
func _keys_left() -> float:
	var keys: Rect2 = ArtSilhouette.in_rect(menu.rest_face(), menu.thing_rect())
	return menu.position.x + keys.position.x


func _lay_calendar() -> void:
	status.add_theme_color_override("font_color", ScreenKit.INK)
	status.add_theme_font_size_override("font_size", TextSize.px(STATUS_SIZE))
	status.add_theme_font_override("font", ScreenKit.DISPLAY_BOLD)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.clip_text = true
	status.resized.connect(_fit_status)
	_calendar.custom_minimum_size.y = _desk.calendar_tall
	_calendar.add_child(status)
	_row.add_child(_calendar)


func _lay_menu() -> void:
	menu.text = tr("pause.open")
	menu.tooltip_text = tr("pause.open_tip")
	menu.set_thing_tall(_desk.keys_tall)
	RoomKit.set_words([menu] as Array[Control], MENU_SIZE)
	menu.plate_least = RackLine.plate_size(menu.get_theme_font("font"))
	add_child(menu)


## Shows the run's place and the coupons held. The bars change only through sync() and the
## events that move them, so they fill when points arrive.
func show_state(state: RunView, rounds: int) -> void:
	var at_round: int = mini(state.round_index() + 1, rounds)
	status.text = RunPlace.line(state.year(), state.set_type(), at_round, rounds)
	_booklet.spent_to(state.coupons())
	coupons.text = ShownFigures.coupons(state.coupons(), "table.coupons")
	_fit_coupons(Strings.count("table.coupons", state.coupons()))
	_fit_calendar(rounds)
	_state = state
	quota.show_as(QuotaBar.mode_for(state))
	for meter: String in _meters:
		_meters[meter].show_as(ShownFigures.is_true(state, meter))


## Sizes the calendar to fit the longest place line the run can show at Standard text size,
## plus calendar_pad each side, so its width never changes. The text is centred on the leaf
## with its capitals on the leaf's middle.
func _fit_calendar(rounds: int) -> void:
	var font: Font = ScreenKit.DISPLAY_BOLD
	var widest: float = 0.0
	for line: String in RunPlace.lines(rounds):
		var line_size: Vector2 = font.get_string_size(
			line, HORIZONTAL_ALIGNMENT_LEFT, -1, STATUS_SIZE
		)
		widest = maxf(widest, line_size.x)
	var leaf: Vector4 = _calendar_leaf()
	var pad: float = _desk.calendar_pad
	_calendar.custom_minimum_size.x = ceilf(widest + leaf.x + leaf.z + 2.0 * pad)
	var box: StyleBox = _calendar.get_theme_stylebox("panel")
	var cap_drop: float = WordBox.cap_drop(font, STATUS_SIZE)
	var caps: float = font.get_ascent(STATUS_SIZE) - cap_drop
	var room: float = _desk.calendar_tall - leaf.y - leaf.w
	box.content_margin_left = leaf.x + pad
	box.content_margin_right = leaf.z + pad
	box.content_margin_top = leaf.y + (room - caps) / 2.0 - cap_drop
	box.content_margin_bottom = (
		_desk.calendar_tall - box.content_margin_top - font.get_height(STATUS_SIZE)
	)
	_fit_status()


## Returns the painted leaf's inset from the control's edges, in pixels, as (left, top,
## right, bottom), with the sprite drawn at the calendar's height.
func _calendar_leaf() -> Vector4:
	var part: RoomPart = RoomKit.part(RoomParts.CALENDAR)
	var art: Texture2D = RoomKit.art(RoomParts.CALENDAR)
	var draw_scale: float = _desk.calendar_tall / (art.get_height() - part.bleed.y - part.bleed.w)
	return (_desk.calendar_plate - part.bleed) * draw_scale


## Fits the status text to its leaf: it grows with the text size only while it fits.
func _fit_status() -> void:
	var font: Font = ScreenKit.DISPLAY_BOLD
	var room: float = status.size.x
	var fits: Callable = func(font_size: int) -> bool:
		var text_size: Vector2 = font.get_string_size(
			status.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size
		)
		return text_size.x <= room
	status.add_theme_font_size_override("font_size", TextSize.fit(STATUS_SIZE, STATUS_SIZE, fits))


## Shrinks the coupons text, never below Standard, to the width the count `counted` would
## take, so the rack keeps its width at every text size.
func _fit_coupons(counted: String) -> void:
	var font: Font = ScreenKit.DISPLAY_BOLD
	var room: float = (
		font.get_string_size(counted, HORIZONTAL_ALIGNMENT_LEFT, -1, TextSize.px(COUPONS_SIZE)).x
	)
	var fits: Callable = func(font_size: int) -> bool:
		var text_size: Vector2 = font.get_string_size(
			coupons.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size
		)
		return text_size.x <= room
	coupons.add_theme_font_size_override(
		"font_size", TextSize.fit(COUPONS_SIZE, COUPONS_SIZE, fits)
	)


## Returns the rack's row. Used by tests.
func rack() -> RackRow:
	return _row


## Returns true while `meter` shows its real value, so its changes may be signalled.
func shows_meter(meter: String) -> bool:
	return not _meters.has(meter) or _meters[meter].bar.visible


## Returns the ticket showing how far `meter` moved. Used by tests.
func ticket(meter: String) -> MeterTicket:
	return _meters[meter].ticket


## Returns the Set-end text for the call-out: the work points against the target as the bar
## shows them, or "" when the target is shown unchanged.
func end_line(progress: float, target: float) -> String:
	if _state == null or QuotaBar.mode_for(_state) == QuotaBar.Shown.AS_IS:
		return ""
	return ShownFigures.quota(_state, progress, target)


## Moves every bar to the run's value at once, unless already heading there. The first sync
## instead plays a meter change made while the table was away.
func sync(state: RunView, target: float) -> void:
	_state = state
	if not is_equal_approx(_target, maxf(target, 1.0)):
		_target = maxf(target, 1.0)
		quota.set_target(_target)
	_move(QUOTA, state.set_progress(), false)
	var meters: Dictionary[String, float] = {
		RunCorrections.FAMINE: state.famine(), RunCorrections.DENUNCIATION: state.denunciation()
	}
	for meter: String in meters:
		if _caught_up:
			_move(meter, meters[meter], false)
		else:
			_catch_up(state, meter, meters[meter])
	_caught_up = true


## If the table last showed `meter` at a different value in this run, starts it there and
## fills to `value` after the table's entrance, showing the change. With no previous value, or
## a meter not shown as is, sets `value` at once.
func _catch_up(state: RunView, meter: String, value: float) -> void:
	var last_shown: float = MeterMemory.last(state, meter)
	if (
		is_nan(last_shown)
		or is_equal_approx(last_shown, value)
		or not ShownFigures.is_true(state, meter)
	):
		_move(meter, value, false)
		MeterMemory.note(state, meter, value)
		return
	_goals[meter] = last_shown
	_show(last_shown, meter)
	_move(meter, value, true, _desk.catch_up_after)


## Starts a new Quota: empties the bar and sets its target.
func start_quota(target: float) -> void:
	_target = maxf(target, 1.0)
	quota.set_target(_target)
	_goals[QUOTA] = -1.0
	_move(QUOTA, 0.0, false)


## Fills the Quota bar by `amount` after `delay`, the time the number takes to fly over.
func add_progress(amount: float, delay: float = 0.0) -> void:
	_move(QUOTA, _goals[QUOTA] + amount, true, delay)


## Moves `meter` by `delta`.
func nudge_meter(meter: String, delta: float) -> void:
	if _goals.has(meter) and meter != QUOTA:
		# A meter not shown as it is moves without showing its change.
		_move(meter, _goals[meter] + delta, shows_meter(meter))


## Returns the screen position of the Quota bar's centre.
func progress_center() -> Vector2:
	return quota.global_position + quota.size / 2.0


## Returns the value `bar` is heading to. Used by tests.
func goal(bar: String) -> float:
	return _goals[bar]


## Returns true once the Quota is met and sealed. Used by tests.
func is_met() -> bool:
	return quota.is_met()


func _move(bar: String, value: float, animate: bool, delay: float = 0.0) -> void:
	if is_equal_approx(_goals[bar], value):
		return
	var from: float = maxf(_goals[bar], 0.0)
	_goals[bar] = value
	if bar != QUOTA and _state != null:
		MeterMemory.note(_state, bar, value)
	UiMotion.end(_tweens.get(bar))
	if not animate or UiMotion.reduced():
		_show(value, bar)
		if animate:
			_say(bar, value - from)
		return
	var tween: Tween = create_tween()
	_tweens[bar] = tween
	tween.tween_interval(delay)
	tween.tween_callback(_swell.bind(bar, value - from))
	var fill: MethodTweener = tween.tween_method(_show.bind(bar), from, value, _desk.fill_time)
	fill.set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)


func _show(value: float, bar: String) -> void:
	if bar == RunCorrections.FAMINE:
		famine.value = value
	elif bar == RunCorrections.DENUNCIATION:
		denunciation.value = value
	else:
		quota.show_value(value)


func _swell(bar: String, change: float) -> void:
	var moved_bar: Control = quota
	if _meters.has(bar):
		moved_bar = _meters[bar].bar
	UiMotion.pulse(_holder(moved_bar))
	_say(bar, change)


## Shows `change`, rounded to a whole point, on the meter's ticket as it starts to move.
func _say(bar: String, change: float) -> void:
	if _meters.has(bar) and roundi(change) != 0:
		_meters[bar].say(roundi(change), _goals[bar])


## Returns the brass holder containing the bar.
static func _holder(bar: Control) -> Control:
	var holder: Node = bar
	while holder != null and not holder is PanelContainer:
		holder = holder.get_parent()
	return holder as Control if holder != null else bar


## Builds the Quota's gauge: a paper strip in a brass holder with its name over the bar.
func _gauge() -> PanelContainer:
	var holder: PanelContainer = RackGauge.plate(tr("keyword.quota.name"), quota)
	quota.setup(RackGauge.bar_size(holder, _desk.quota_bar), _desk.seal_width, QUOTA_SIZE)
	return holder


## Adds a meter's prop and gauge to the rack, with its ticket over it.
func _lay_meter(meter: String, bar: MeterStrip, thing: String) -> void:
	_meters[meter] = RackMeter.new(meter, bar, thing, _row, self)
	toys[meter] = _meters[meter].toy


## Reserves `room_width` in the rack's row before Menu's keys for a corner control the rack
## does not own, such as the arrival's Skip; 0 for none. Returns the screen rect of that
## control's plate, as tall as Menu's plate and on the rack's line.
func keep_corner(room_width: float) -> Rect2:
	if not is_equal_approx(room_width, _corner_wide):
		_corner_wide = room_width
		_pin_corner()
	var plate: Rect2 = menu.plate_rect()
	var x: float = _row.position.x + _row.tail_at - _skip_paint().position.x
	var plate_pos: Vector2 = Vector2(x, menu.position.y + plate.position.y)
	return Rect2(global_position + plate_pos, Vector2(room_width, plate.size.y))


## Returns the kept plate's paint rect in its own box, as tall as Menu's.
func _skip_paint() -> Rect2:
	return RackLine.plate_paint(Rect2(0.0, 0.0, _corner_wide, menu.plate_rect().size.y))
