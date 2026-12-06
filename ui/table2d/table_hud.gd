class_name TableHud
extends Control
## The rack along the desk's far edge (ADR 0046), where the run's figures stand: the desk
## calendar, its leaf lettered with where you are in the run; the Quota, Famine and
## Denunciation gauges, each a paper strip in a brass holder with its name and its bar
## inked on it, the grain sack by Famine and the suggestion box by Denunciation; the coupon
## booklet with the coupons held; and the office keys on their hook, which open the menu.
## It reads the run through its view and never changes it. Each figure shows as
## ShownFigures says (ADR 0022): a dark meter is "None reported" in place of its bar and
## never pulses, a dark norm hides the Quota's target, and at the stage past the last
## every figure reads as a success.

## The ink of the Denunciation meter's bar.
const ZEAL: Color = Color("c8341e")
## The size of "None reported" where a meter's bar would be.
const NONE_SIZE: int = 18
## The status line's type at Standard; fitted down, never under Standard, to its leaf.
const STATUS_SIZE: int = 26
## The coupons' type at Standard.
const COUPONS_SIZE: int = 26
## The Quota count's type on its bar at Standard.
const QUOTA_SIZE: int = 20
## The key of the Quota's bar among the bars, beside the two meters' keys.
const QUOTA: String = "quota"
## The Menu's words at Standard, and every quiet corner control's.
const MENU_SIZE: int = 18
## The corner a quiet control keeps on a screen with no rack, as the arrival's Skip: its
## margin from the screen's side, in pixels.
const SIDE: int = 32
## The same corner's margin from the screen's top, in pixels.
const TOP: int = 14

## Where you are in the run, on the calendar's leaf.
var status: Label = Label.new()
## The coupons held, on the booklet's cover.
var coupons: Label = Label.new()
## The Quota as a bar that fills as work points reach you, sealed when met.
var quota: QuotaBar = QuotaBar.new()
## The Famine meter's bar.
var famine: ProgressBar = ProgressBar.new()
## The Denunciation meter's bar.
var denunciation: ProgressBar = ProgressBar.new()
## The keys on their hook: they open the pause menu.
var menu: PropButton = PropButton.new(
	RoomParts.KEYS, RoomParts.KEYS_SWUNG, PropButton.Opens.ON_HOVER, false, true
)
## Room kept left of Menu for another quiet control, as the arrival's Skip; none at rest.
var corner_room: Control = Control.new()
## The rack's loose things that answer a touch, by name, for tests and the walks.
var toys: Dictionary[String, DeskToy] = {}

var _desk: DeskTop = TableDesk.DESK
var _target: float = 1.0
## The width the corner's room was last given.
var _corner_wide: float = 0.0
## Each meter's bar and the words shown in its place while it is not shown as it is.
var _bars: Dictionary[String, ProgressBar] = {}
var _none: Dictionary[String, Label] = {}
## The run as the last show_state() read it, or null before it.
var _state: RunView = null
## Where each bar is heading: the Quota's progress and both meters.
var _goals: Dictionary[String, float] = {
	QUOTA: 0.0, RunCorrections.FAMINE: 0.0, RunCorrections.DENUNCIATION: 0.0
}
var _tweens: Dictionary[String, Tween] = {}
var _row: RackRow = RackRow.new()
## The quiet corner Menu holds, at the screen's top right, with room left of it.
var _corner: HBoxContainer = HBoxContainer.new()
var _calendar: PanelContainer = RoomKit.panel(
	RoomParts.CALENDAR, RoomShadow.Kind.STANDS, TableDesk.DESK.calendar_leaf
)
var _booklet: CouponBooklet = CouponBooklet.new(coupons)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row.widest = roundi(_desk.rack_gap)
	_row.alignment = BoxContainer.ALIGNMENT_BEGIN
	_row.position = _desk.rack.position
	_row.size = _desk.rack.size
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_row)
	_lay_calendar()
	_row.add_child(_gauge(QUOTA, quota))
	_lay_meter(RunCorrections.FAMINE, famine, ScreenKit.GRAIN_BAR, RoomParts.SACK)
	_lay_meter(RunCorrections.DENUNCIATION, denunciation, ZEAL, RoomParts.SUGGESTION_BOX)
	coupons.add_theme_font_size_override("font_size", TextSize.px(COUPONS_SIZE))
	coupons.add_theme_font_override("font", ScreenKit.DISPLAY_BOLD)
	_stand(_booklet)
	toys["calendar"] = DeskToy.make(_calendar, ThingMotion.Kind.LEAF)
	toys["booklet"] = DeskToy.make(_booklet, ThingMotion.Kind.RIFFLE)
	var spare: Control = Control.new()
	spare.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spare.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row.add_child(spare)
	_corner.add_theme_constant_override("separation", roundi(_desk.rack_gap))
	_corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_corner)
	corner_room.mouse_filter = Control.MOUSE_FILTER_IGNORE
	corner_room.visible = false
	_corner.add_child(corner_room)
	_lay_menu()
	_corner.resized.connect(_pin_corner)
	resized.connect(_pin_corner)
	_pin_corner()


## Menu holds the quiet corner every screen keeps, SIDE from the right edge and TOP from
## the top, and the rack's row ends a gap short of it.
func _pin_corner() -> void:
	_corner.size = _corner.get_combined_minimum_size()
	var wide: float = size.x if size.x > 0.0 else get_viewport_rect().size.x
	var right: float = wide - SIDE
	_corner.position = Vector2(right - _corner.size.x, TOP)
	_row.room = _corner.position.x - _desk.rack_gap - _desk.rack.position.x


func _lay_calendar() -> void:
	status.add_theme_color_override("font_color", ScreenKit.INK)
	status.add_theme_font_size_override("font_size", TextSize.px(STATUS_SIZE))
	status.add_theme_font_override("font", ScreenKit.DISPLAY_BOLD)
	status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status.clip_text = true
	status.resized.connect(_fit_status)
	_calendar.custom_minimum_size.y = _desk.calendar_tall
	_calendar.add_child(status)
	_stand(_calendar)


func _lay_menu() -> void:
	menu.text = tr("pause.open")
	menu.tooltip_text = tr("pause.open_tip")
	menu.set_thing_tall(_desk.keys_tall)
	RoomKit.set_words([menu] as Array[Control], MENU_SIZE)
	menu.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_corner.add_child(menu)


## Stands a thing on the rack, its foot on the rack's front edge.
func _stand(thing: Control) -> void:
	thing.size_flags_vertical = Control.SIZE_SHRINK_END
	_row.add_child(thing)


## Where the run stands and the coupons held. The bars move through sync() and the
## events that change them, so they fill when the points arrive, not before.
func show_state(state: RunView, rounds: int) -> void:
	var at_round: int = mini(state.round_index() + 1, rounds)
	status.text = RunPlace.line(state.year(), state.set_type(), at_round, rounds)
	_booklet.spent_to(state.coupons())
	coupons.text = ShownFigures.coupons(state.coupons(), "table.coupons")
	_fit_coupons(Strings.count("table.coupons", state.coupons()))
	_fit_calendar(rounds)
	_state = state
	quota.show_as(QuotaBar.mode_for(state))
	for meter: String in _bars:
		var shown: bool = ShownFigures.is_true(state, meter)
		_bars[meter].visible = shown
		_none[meter].visible = not shown
		if not shown:
			_fit_none(_none[meter])


## The calendar is as wide as its leaf needs for the longest place the run can show at
## Standard, any Year, Set and round, so it never changes width and the rack keeps its
## room at every text size.
func _fit_calendar(rounds: int) -> void:
	var widest: float = 0.0
	for line: String in RunPlace.lines(rounds):
		var words: Vector2 = ScreenKit.DISPLAY_BOLD.get_string_size(
			line, HORIZONTAL_ALIGNMENT_LEFT, -1, STATUS_SIZE
		)
		widest = maxf(widest, words.x)
	var leaf: Vector4 = _desk.calendar_leaf
	_calendar.custom_minimum_size.x = ceilf(widest) + leaf.x + leaf.z
	_fit_status()


## Where you are grows with the text size only while it fits its leaf (ADR 0034).
func _fit_status() -> void:
	var font: Font = ScreenKit.DISPLAY_BOLD
	var room: float = status.size.x
	var fits: Callable = func(font_size: int) -> bool:
		var line: Vector2 = font.get_string_size(
			status.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size
		)
		return line.x <= room
	status.add_theme_font_size_override("font_size", TextSize.fit(STATUS_SIZE, STATUS_SIZE, fits))


## Fits the coupons' words, as the stage past the last shows them, down, never under
## Standard, to the width the count itself would take, so the rack keeps its room at every
## text size (ADR 0034).
func _fit_coupons(counted: String) -> void:
	var font: Font = ScreenKit.DISPLAY_BOLD
	var room: float = (
		font.get_string_size(counted, HORIZONTAL_ALIGNMENT_LEFT, -1, TextSize.px(COUPONS_SIZE)).x
	)
	var fits: Callable = func(font_size: int) -> bool:
		var line: Vector2 = font.get_string_size(
			coupons.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size
		)
		return line.x <= room
	coupons.add_theme_font_size_override(
		"font_size", TextSize.fit(COUPONS_SIZE, COUPONS_SIZE, fits)
	)


## Fits the words shown where a meter's bar would be down, never under Standard, to the
## bar's width, so the rack keeps its room at every text size (ADR 0034).
func _fit_none(none: Label) -> void:
	var font: Font = none.get_theme_font("font")
	var fits: Callable = func(font_size: int) -> bool:
		var line: Vector2 = font.get_string_size(
			none.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size
		)
		return line.x <= _desk.meter_bar.x
	none.add_theme_font_size_override("font_size", TextSize.fit(NONE_SIZE, NONE_SIZE, fits))


## True while a meter is shown as it is, so its changes may be signalled.
func shows_meter(meter: String) -> bool:
	return not _bars.has(meter) or _bars[meter].visible


## The Set's end as the call-out writes it under its word: the work points against the
## target as the bar shows them, or "" when the target is shown as it is.
func end_line(progress: float, target: float) -> String:
	if _state == null or QuotaBar.mode_for(_state) == QuotaBar.Shown.AS_IS:
		return ""
	return ShownFigures.quota(_state, progress, target)


## Puts every bar where the run says it is, at once, unless it is already heading there.
func sync(state: RunView, target: float) -> void:
	if not is_equal_approx(_target, maxf(target, 1.0)):
		_target = maxf(target, 1.0)
		quota.set_target(_target)
	_move(QUOTA, state.set_progress(), false)
	_move(RunCorrections.FAMINE, state.famine(), false)
	_move(RunCorrections.DENUNCIATION, state.denunciation(), false)


## A new Quota: the bar empties and takes its target.
func start_quota(target: float) -> void:
	_target = maxf(target, 1.0)
	quota.set_target(_target)
	_goals[QUOTA] = -1.0
	_move(QUOTA, 0.0, false)


## Work points reached the player: the Quota bar fills by amount after a delay, the
## time the number takes to fly over.
func add_progress(amount: float, delay: float = 0.0) -> void:
	_move(QUOTA, _goals[QUOTA] + amount, true, delay)


## A meter moved by delta.
func nudge_meter(meter: String, delta: float) -> void:
	if _goals.has(meter) and meter != QUOTA:
		# A meter not shown as it is moves without a sign (ADR 0022).
		_move(meter, _goals[meter] + delta, shows_meter(meter))


## Where the Quota bar sits on screen, its middle.
func progress_center() -> Vector2:
	return quota.global_position + quota.size / 2.0


## Where a bar is heading, for tests.
func goal(bar: String) -> float:
	return _goals[bar]


## True once the Quota is met and sealed, for tests.
func is_met() -> bool:
	return quota.is_met()


func _move(bar: String, value: float, animate: bool, delay: float = 0.0) -> void:
	if is_equal_approx(_goals[bar], value):
		return
	var from: float = maxf(_goals[bar], 0.0)
	_goals[bar] = value
	UiMotion.end(_tweens.get(bar))
	if not animate or UiMotion.reduced():
		_show(value, bar)
		return
	var tween: Tween = create_tween()
	_tweens[bar] = tween
	tween.tween_interval(delay)
	tween.tween_callback(_swell.bind(bar))
	var fill: MethodTweener = tween.tween_method(_show.bind(bar), from, value, _desk.fill_time)
	fill.set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)


func _show(value: float, bar: String) -> void:
	if bar == RunCorrections.FAMINE:
		famine.value = value
	elif bar == RunCorrections.DENUNCIATION:
		denunciation.value = value
	else:
		quota.show_value(value)


func _swell(bar: String) -> void:
	var moved: Control = quota
	if bar == RunCorrections.FAMINE:
		moved = famine
	elif bar == RunCorrections.DENUNCIATION:
		moved = denunciation
	UiMotion.pulse(_holder(moved))


## The brass holder a bar's strip stands in.
static func _holder(bar: Control) -> Control:
	var holder: Node = bar
	while holder != null and not holder is PanelContainer:
		holder = holder.get_parent()
	return holder as Control if holder != null else bar


## A gauge: a paper strip in a brass holder, the bar's name over it in ink.
func _gauge(meter: String, bar: Control) -> PanelContainer:
	var holder: PanelContainer = RoomKit.panel(
		RoomParts.LABEL, RoomShadow.Kind.STANDS, RoomKit.ROOM.label_inset
	)
	holder.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var lines: VBoxContainer = VBoxContainer.new()
	lines.add_theme_constant_override("separation", 0)
	var key: String = "keyword.quota.name" if meter == QUOTA else "meter." + meter
	var label: Label = ScreenKit.eyebrow(tr(key))
	label.add_theme_color_override("font_color", ScreenKit.INK)
	lines.add_child(label)
	if bar == quota:
		quota.setup(_desk.quota_bar, _desk.seal_width, QUOTA_SIZE)
	lines.add_child(bar)
	holder.add_child(lines)
	return holder


func _lay_meter(meter: String, bar: ProgressBar, color: Color, thing: String) -> void:
	var standing: TextureRect = RoomKit.thing(thing, _desk.meter_thing)
	_stand(standing)
	var sack: bool = meter == RunCorrections.FAMINE
	var toy: DeskToy = DeskToy.make(
		standing, ThingMotion.Kind.SQUEEZE if sack else ThingMotion.Kind.RATTLE
	)
	toy.strength = DeskToy.meter_strength.bind(bar, sack)
	toys[meter] = toy
	bar.custom_minimum_size = _desk.meter_bar
	bar.show_percentage = false
	var ground: StyleBoxFlat = StyleBoxFlat.new()
	ground.bg_color = _desk.bar_ground
	ground.border_color = _desk.bar_rule
	ground.set_border_width_all(1)
	bar.add_theme_stylebox_override("background", ground)
	bar.max_value = 100
	var fill: StyleBoxFlat = StyleBoxFlat.new()
	fill.bg_color = color
	bar.add_theme_stylebox_override("fill", fill)
	var holder: PanelContainer = _gauge(meter, bar)
	# The same width as the bar, so the strip keeps its size when the words replace it.
	var none: Label = Label.new()
	none.text = ShownFigures.none_reported()
	none.custom_minimum_size = Vector2(_desk.meter_bar.x, 0)
	none.add_theme_color_override("font_color", ScreenKit.INK)
	none.add_theme_font_size_override("font_size", TextSize.px(NONE_SIZE))
	none.visible = false
	holder.get_child(0).add_child(none)
	_bars[meter] = bar
	_none[meter] = none
	_row.add_child(holder)


## Keeps room as wide as wide on the rack just left of Menu, for a quiet control the rack
## does not own, as the arrival's Skip; none at 0. Returns where that room is on screen,
## at Menu's height and level; it settles once the rack has been laid out again.
func keep_corner(wide: float) -> Rect2:
	if not is_equal_approx(wide, _corner_wide):
		_corner_wide = wide
		corner_room.custom_minimum_size = Vector2(wide, 0.0)
		corner_room.visible = wide > 0.0
	var at: Vector2 = Vector2(
		menu.global_position.x - _desk.rack_gap - wide, menu.global_position.y
	)
	return Rect2(at, Vector2(wide, menu.size.y))
