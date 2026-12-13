class_name SetSummaryScreen
extends Control
## Quota report shown after a Set: the Quota bar sealed met or short, then the coupons,
## Famine tiles, norm line, family fates and landlord-seat costs are counted in. Figures
## follow ShownFigures, so hidden ones read "None reported".

## Quota bar size; leaves room at the right inside the sheet's padding for the met seal,
## which overhangs the bar.
const BAR: Vector2 = Vector2(900, 54)
## Font size of the bar's count at the standard text size.
const BAR_TEXT_SIZE: int = 30
## Width in pixels of the met seal.
const SEAL_WIDTH: float = 150.0
## Width in pixels of the overfulfilled seal, wider for its longer word.
const OVER_WIDTH: float = 176.0
## Gap in pixels between the overfulfilled seal and the met seal, whose band extends past
## its ring when tilted.
const OVER_GAP: float = 30.0
## Ink of the overfulfilled seal; deeper gold than the bar so it reads on paper.
const OVER_INK: Color = Color("a8791a")
## Delay in seconds before the bar starts to fill.
const START: float = 0.2
## Duration in seconds of the bar fill.
const FILL: float = 0.7
## Seconds between the lines that follow the bar; also each line's fade-in duration.
const BEAT: float = 0.18
## Font size of a family's fate line at the standard text size.
const FATE_SIZE: int = 22
## Font size of the report's other lines at the standard text size.
const LINE_SIZE: int = 26

## Pieces revealed once the bar is sealed: the tiles, then the result lines.
var after: Array[Control] = []
var _bar: QuotaBar = QuotaBar.new()
var _met: bool = false
var _over: InkSeal = InkSeal.new()
var _steps: int = 0
## Coupons that The Bookkeeper paid at this Quota's end.
var _kept: int = 0
## Fate lines for families the Quota's end took; faded in last, without a pulse.
var _quiet: Array[Control] = []
var _fate_texts: PackedStringArray = []
var _seat_texts: PackedStringArray = []
var _next: Button
## The report's sheet; the tutorial's slip never covers its frame.
var _paper: Control = null
## The run as it was when the page opened, used to decide how figures show.
var _state: RunView = null
## What the Quota's close paid and cost.
var _closing: QuotaClosing
var _norm_text: String = ""


## Builds the report and starts the bar filling; call once.
func open(app: App) -> void:
	var controller: RunController = app.controller
	var state: RunView = controller.run
	_met = state.set_progress() >= controller.figures.target()
	_state = state
	_closing = QuotaClosing.new(controller.set_events())
	var sheet: VBoxContainer = SheetPad.over_board(self, SheetPad.BOARD_WIDTH)
	_paper = ScreenKit.card_panel(sheet)
	var verdict: Control = ScreenKit.header(
		tr("set.type.%d" % state.set_type()),
		tr("summary.met" if ShownFigures.reads_met(_met) else "summary.missed")
	)
	sheet.add_child(verdict)
	sheet.add_child(_seal_room(_quota_bar(controller, state)))
	for piece: Control in _results(controller, state):
		sheet.add_child(piece)
		after.append(piece)
	for fate: Label in _fates(controller):
		sheet.add_child(fate)
		_quiet.append(fate)
	_next = _way_on(app)
	sheet.add_child(_next)
	UiMotion.stamp(verdict)
	_next.grab_focus()
	_bar.filled.connect(_on_filled)
	if UiMotion.reduced():
		_bar.fill_to(state.set_progress(), 0.0)
		return
	for piece: Control in after + _quiet:
		piece.modulate.a = 0.0
	_bar.fill_to(state.set_progress(), FILL, START)


## The Quota bar at the run's target, with the overfulfilled seal placed beside the met seal.
func _quota_bar(controller: RunController, state: RunView) -> QuotaBar:
	_bar.setup(BAR, SEAL_WIDTH, BAR_TEXT_SIZE)
	_bar.show_as(QuotaBar.mode_for(state))
	_bar.set_target(controller.figures.target())
	_bar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_steps = controller.figures.over_steps() if _met else 0
	_over.prepare(tr("summary.over"), OVER_INK, OVER_WIDTH)
	var met_left: float = BAR.x - SEAL_WIDTH * 0.6
	_over.position = Vector2(met_left - OVER_WIDTH - OVER_GAP, (BAR.y - OVER_WIDTH) / 2.0)
	_bar.add_child(_over)
	return _bar


## Result pieces: the coupons and Famine tiles, the consequence line, what The Bookkeeper
## kept, the norm line and the cost of an empty landlord's seat.
func _results(controller: RunController, state: RunView) -> Array[Control]:
	_kept = _closing.bookkeeper_paid
	var paid: int = (
		_kept + (controller.figures.quota_reward() + controller.figures.over_bonus() if _met else 0)
	)
	var famine_cost: int = _closing.famine_rise
	var tiles: Array[Control] = [
		_figure(
			tr("summary.coupons_label"),
			RunCorrections.COUPONS,
			state.coupons() - paid,
			state.coupons()
		),
		_figure(
			tr("summary.famine_label"),
			RunCorrections.FAMINE,
			state.famine() - famine_cost,
			state.famine()
		),
	]
	# The tiles share the sheet's width.
	for tile: Control in tiles:
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var pieces: Array[Control] = [
		ScreenKit.row(tiles, 20), _consequence(controller, state.famine())
	]
	if _kept > 0 and not _met:
		var paid_line: String = Strings.count("summary.cadre_paid", _kept)
		pieces.append(_line(paid_line.format({"cadre": _bookkeeper(controller)}), ScreenKit.INK))
	var norm_label: Label = _norm_line(controller, state)
	if norm_label != null:
		pieces.append(norm_label)
	for seat_line: Label in _seat_lines(controller, state.seatless_sets()):
		pieces.append(seat_line)
	return pieces


## Button to the store, or to the Year summary after the run's last Set.
func _way_on(app: App) -> Button:
	var controller: RunController = app.controller
	var text_key: String = "summary.to_year" if controller.is_last_set() else "summary.to_store"
	# The tutorial's text says "Press Continue", so the button is labelled that way.
	if app.arrival.is_running():
		text_key = "summary.continue"
	var next: Button = ScreenKit.button(tr(text_key), CommonsTheme.PRIMARY)
	next.pressed.connect(
		func() -> void:
			if not app.arrival.attempt("continue"):
				return
			controller.finish_set()
			app.show_screen(app.screen_for(controller.awaiting()), true)
	)
	return next


## Wraps `quota_bar` in a margin as tall as the wider seal's overhang, so the figures below
## never cover a seal.
func _seal_room(quota_bar: QuotaBar) -> MarginContainer:
	var margin_box: MarginContainer = MarginContainer.new()
	var overhang: int = ceili((maxf(OVER_WIDTH, SEAL_WIDTH) - BAR.y) / 2.0)
	margin_box.add_theme_constant_override("margin_bottom", overhang)
	margin_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin_box.add_child(quota_bar)
	return margin_box


## Line on how far the Quota was beaten and the norm's response: raised (by how much, and
## to what) for a step or more, otherwise unchanged. Null if the norm is hidden or the
## Quota was missed or only just met.
func _norm_line(controller: RunController, state: RunView) -> Label:
	if not _met or not ShownFigures.is_true(state, RunCorrections.NORM):
		return null
	var target: float = controller.figures.target()
	if not target > 0.0:
		return null
	var over_percent: int = floori((state.set_progress() - target) * 100.0 / target)
	if over_percent <= 0:
		return null
	var values: Dictionary[String, Variant] = {
		"over": over_percent,
		"added": controller.figures.norm_added_percent(),
		"total": controller.figures.norm_percent(),
	}
	var key: String = "summary.norm_raised" if _steps > 0 else "summary.norm_kept"
	_norm_text = tr(key).format(values)
	var line: Label = _line(_norm_text, ScreenKit.RED if _steps > 0 else ScreenKit.INK)
	# Two sentences; wrap inside the paper rather than widen the sheet.
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return line


## The norm line's text, or "" if there is none, for tests.
func norm_text() -> String:
	return _norm_text


func _bookkeeper(controller: RunController) -> String:
	return controller.texts.modifier_name(QuotaClosing.BOOKKEEPER)


## One line per household whose hunger changed band at this Quota's end and per family the
## end removed from the village (starved, deposed or sent for reeducation).
func _fates(controller: RunController) -> Array[Label]:
	var lines: Array[Label] = []
	for event: RunEvent in controller.set_events():
		var key: String = ""
		if event.type == RunEvent.Type.STARVED:
			key = "summary.starved"
		elif event.type == RunEvent.Type.DEPOSED:
			key = "summary.deposed"
		elif _reeducated(event):
			key = "summary.reeducated"
		elif event.type == RunEvent.Type.VILLAGER_HUNGER:
			key = controller.seats.hunger_line_key(event)
		if key.is_empty():
			continue
		var surname: String = tr(controller.seats.family_name_key(event.text))
		var text: String = tr(key).format({"name": surname})
		var line: Label = ScreenKit.label(text, FATE_SIZE, ScreenKit.INK)
		line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lines.append(line)
		_fate_texts.append(text)
	return lines


static func _reeducated(event: RunEvent) -> bool:
	var changed: bool = event.type == RunEvent.Type.ROSTER_CHANGED
	return changed and event.value == RosterEntry.Status.REEDUCATION


## Lines on the cost of leaving the landlord's seat to others: the Famine it added, or the
## warning on the last free Quota. Both come from the run's events; the run's last Quota
## has no next one to warn of.
func _seat_lines(controller: RunController, count: int) -> Array[Label]:
	var lines: Array[Label] = []
	for event: RunEvent in controller.set_events():
		if event.type != RunEvent.Type.STOOD_BY:
			continue
		if event.value == 0 and controller.is_last_set():
			continue
		var key: String = "summary.stood_by" if event.value > 0 else "summary.stood_by_last"
		if event.value > 0 and not ShownFigures.is_true(_state, RunCorrections.FAMINE):
			key = "summary.stood_by.unreported"
		var text: String = tr(key).format({"count": count, "rise": roundi(event.amount)})
		lines.append(_line(text, ScreenKit.RED if event.value > 0 else ScreenKit.INK))
		_seat_texts.append(text)
	return lines


## Landlord-seat cost lines, for tests.
func seat_lines() -> PackedStringArray:
	return _seat_texts


## Family fate lines, for tests.
func fate_lines() -> PackedStringArray:
	return _fate_texts


## The control the tutorial points at: the way on button for key "continue".
func tutorial_target(key: String) -> Control:
	return _next if key == "continue" else null


## True if the tutorial target for `key` lies on the report's paper; only "continue" does.
func tutorial_on_paper(key: String) -> bool:
	return key == "continue"


## Rects the tutorial's slip must avoid: every visible result piece, and the sheet's frame
## bands, so the slip is wholly inside the inner rule or wholly off the sheet.
func tutorial_avoid() -> Array[Rect2]:
	var avoid: Array[Rect2] = []
	for piece: Control in after + _quiet:
		if piece.is_visible_in_tree():
			avoid.append(piece.get_global_rect())
	for paper_rect: Rect2 in tutorial_sheets():
		avoid.append_array(SheetPad.frame_bands(paper_rect, tutorial_sheets()[paper_rect]))
	return avoid


## The report's sheet rect on screen, mapped to the rect inside its printed inner rule.
func tutorial_sheets() -> Dictionary[Rect2, Rect2]:
	return {_paper.get_global_rect(): SheetPad.inner_frame(_paper)}


## The overfulfilled seal, for tests.
func over_seal() -> InkSeal:
	return _over


## The bar and its count, for tests.
func bar() -> QuotaBar:
	return _bar


## The word on the overfulfilled seal, or "" while it is hidden. For tests.
func over_seal_word() -> String:
	return _over.word() if _over.visible else ""


## Called when the bar is full: seals a missed Quota in black or an overfulfilled one in
## gold, then fades in the results.
func _on_filled() -> void:
	if not _met:
		_bar.seal_short()
	if UiMotion.reduced():
		if _steps > 0:
			_over.press()
		return
	var tween: Tween = create_tween()
	if _steps > 0:
		tween.tween_interval(BEAT)
		tween.tween_callback(_over.press)
	for piece: Control in after:
		tween.tween_interval(BEAT)
		tween.tween_property(piece, "modulate:a", 1.0, BEAT)
		tween.parallel().tween_callback(UiMotion.pulse.bind(piece))
	for piece: Control in _quiet:
		tween.tween_interval(BEAT)
		tween.tween_property(piece, "modulate:a", 1.0, BEAT * 2.0)


## Tile for a figure: its number counting from `old_value` to `new_value`, or its words
## while the true figure is hidden.
func _figure(caption: String, figure: String, old_value: int, new_value: int) -> Control:
	var words: String = ShownFigures.tile_text(_state, figure)
	var ink: Color = ScreenKit.COUPON if figure == RunCorrections.COUPONS else ScreenKit.RED
	if words.is_empty():
		return _stat(caption, old_value, new_value, ink)
	var tile: VBoxContainer = ScreenKit.card(Vector2(240, 0))
	tile.add_child(ScreenKit.eyebrow(caption))
	tile.add_child(ScreenKit.styled(words, CommonsTheme.TITLE))
	return ScreenKit.card_panel(tile)


## Tile whose number counts from `old_value` to `new_value`, in `ink` when it changed.
func _stat(caption: String, old_value: int, new_value: int, ink: Color) -> Control:
	var tile: VBoxContainer = ScreenKit.card(Vector2(240, 0))
	tile.add_child(ScreenKit.eyebrow(caption))
	var number: Label = ScreenKit.styled(str(old_value), CommonsTheme.TITLE)
	if old_value != new_value:
		number.add_theme_color_override("font_color", ink)
	tile.add_child(number)
	var format_count: Callable = func(value: float) -> String: return str(roundi(value))
	if UiMotion.reduced() or old_value == new_value:
		number.text = str(new_value)
	else:
		var tween: Tween = number.create_tween()
		tween.tween_interval(START + FILL + BEAT * 2.0)
		tween.tween_callback(
			UiMotion.count.bind(number, float(old_value), float(new_value), format_count)
		)
	return ScreenKit.card_panel(tile)


## Line on what the result means: the coupons paid with bonuses, or the Famine cost and
## its effect.
func _consequence(controller: RunController, famine: int) -> Label:
	if not _met and ShownFigures.all_success():
		return _line(tr("summary.fulfilled"), ScreenKit.INK)
	if _met:
		var paid: int = controller.figures.quota_reward() + controller.figures.over_bonus() + _kept
		if _kept > 0:
			var words: Dictionary[String, Variant] = {
				"count": paid, "kept": _kept, "cadre": _bookkeeper(controller)
			}
			return _line(tr("summary.paid_with").format(words), ScreenKit.INK)
		return _line(Strings.count("summary.paid", paid), ScreenKit.INK)
	var text: String = tr("summary.cost").format({"rise": _closing.famine_rise, "famine": famine})
	if not ShownFigures.is_true(_state, RunCorrections.FAMINE):
		text = tr("summary.famine").format({"value": ShownFigures.none_reported()})
	return _line(text, ScreenKit.RED)


func _line(text: String, ink: Color) -> Label:
	var line: Label = ScreenKit.styled(text, CommonsTheme.TITLE)
	line.add_theme_font_size_override("font_size", TextSize.px(LINE_SIZE))
	line.add_theme_color_override("font_color", ink)
	return line
