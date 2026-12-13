class_name EnvelopeOverlay
extends Control
## An envelope opened over the shop page: its papers slide out into a row (EnvelopeOpening),
## clicking one keeps it and the others fall away, and Take Nothing discards all. EnvelopeDetail
## explains the hovered paper. Cancel moves focus to Take Nothing; a second cancel confirms it.
## The overlay frees itself after closing.

## Emitted when the envelope has been answered and the overlay is gone.
signal closed

## Gap between papers in the row, in pixels.
const GAP: int = 20
## Gap between the parts of the column, in pixels.
const ROW_GAP: int = 10
## Padding that keeps the heading inside the paper's printed border, which ends 17 px in.
const HEADING_PADDING: int = 22
## Seconds the kept paper takes to lift.
const KEEP_TIME: float = 0.2
## Seconds the seal stays on the kept paper before the overlay fades.
const SEAL_HOLD: float = 0.9
## Seconds between Rate ticks for an issued Directive.
const TICK_STAGGER: float = 0.12
## Seconds the overlay takes to fade as it closes.
const CLOSE_TIME: float = 0.22
## Distance the kept paper rises, in pixels.
const KEEP_RISE: float = 26.0
## Scale the kept paper grows to while lifting.
const KEEP_SCALE: float = 1.06
## Seal width as a share of the kept item's width.
const SEAL_SHARE: float = 0.62
## Share of the seal's width that overhangs the kept item's right edge.
const SEAL_OVERHANG: float = 0.5
## Font size of the instruction under the envelope's name.
const ASK_SIZE: int = 18
## Minimum gap between the column and the top and bottom of the screen.
const EDGE: float = 16.0

## Explains the paper hovered or focused.
var detail: EnvelopeDetail = EnvelopeDetail.new()
var _controller: RunController
var _shelf: EnvelopeShelf
var _dim: Scrim = Scrim.new()
var _figure: EnvelopeFigure = EnvelopeFigure.new()
var _column: VBoxContainer = VBoxContainer.new()
var _row: HBoxContainer = HBoxContainer.new()
var _papers: Array[ChoicePaper] = []
var _nothing: Button = ScreenKit.button("", CommonsTheme.GHOST)
## True after a first cancel, while Take Nothing asks for a second.
var _confirming: bool = false
var _pointed_title: String = ""
## Instruction label under the envelope's name; also shows the one reason when none of the
## papers can be kept.
var _ask: Label = ScreenKit.label("", ASK_SIZE)
var _refused: String = ""
var _seal: InkSeal = InkSeal.new()
var _opening: EnvelopeOpening = EnvelopeOpening.new()
var _busy: bool = true
var _blocks: Dictionary[String, Control] = {}
## Keeps a deck card through the page's deck sheet.
var _exchange: EnvelopeExchange


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = ScreenKit.LAYER_ENVELOPE


## Opens `shelf`'s envelope over the page, starting from the screen rect `offer_rect`.
## Without `animate`, or with reduced motion, the papers are laid out at once. Deck cards
## are kept through `sheet`.
func open(
	controller: RunController,
	shelf: EnvelopeShelf,
	offer_rect: Rect2,
	animate: bool,
	sheet: DeckSheet
) -> void:
	_controller = controller
	_shelf = shelf
	var refocus: Callable = func(index: int) -> void: _papers[index].keep.grab_focus()
	_exchange = EnvelopeExchange.new(sheet, _act_out, refocus)
	add_child(_dim)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.offset_top = EDGE
	center.offset_bottom = -EDGE
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	_column.add_theme_constant_override("separation", ROW_GAP)
	_column.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(_column)
	_column.add_child(_heading())
	_row.add_theme_constant_override("separation", GAP)
	_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_column.add_child(_row)
	_fill_row()
	# Always in the tree so it is freed with the overlay; when hidden it takes no space.
	_column.add_child(detail)
	detail.visible = EnvelopeDetail.needed(_shelf)
	if detail.visible:
		_blocks["detail"] = detail
	_nothing.text = tr("envelope.nothing")
	_nothing.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_nothing.pressed.connect(_take_nothing)
	_nothing.focus_entered.connect(_point.bind(-1))
	_column.add_child(_nothing)
	_blocks["row"] = _row
	_blocks["button"] = _nothing
	_figure.wrapping = shelf.wrapping(shelf.opened_id())
	_figure.visible = false
	add_child(_figure)
	_seal.z_index = ScreenKit.LAYER_LIFTED
	add_child(_seal)
	_wire_focus()
	if animate and not UiMotion.reduced():
		_opening.play(self, _dim, _figure, _column, _papers, offer_rect, _settle)
	else:
		_settle()


## The papers in order, for tests.
func papers() -> Array[ChoicePaper]:
	return _papers.duplicate()


## The Take Nothing button, for tests.
func nothing_button() -> Button:
	return _nothing


## True while the opening, keeping or falling animation plays.
func is_busy() -> bool:
	return _busy


## Text of the instruction under the envelope's name, for tests.
func asked() -> String:
	return _ask.text


## True while Take Nothing is asking for a second cancel.
func asks_to_confirm() -> bool:
	return _confirming


## The seal shown on the kept paper, for tests.
func seal() -> InkSeal:
	return _seal


## The envelope figure, for tests.
func figure() -> EnvelopeFigure:
	return _figure


## Title of the hovered paper, as shown in the detail panel.
func shown_title() -> String:
	return _pointed_title


## The overlay's main controls by name; they must fit the screen without overlapping.
func blocks() -> Dictionary[String, Control]:
	return _blocks.duplicate()


func _heading() -> Control:
	var sheet: PanelContainer = PanelContainer.new()
	sheet.add_theme_stylebox_override("panel", ScreenKit.paper_style(HEADING_PADDING))
	sheet.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var lines: VBoxContainer = VBoxContainer.new()
	lines.add_theme_constant_override("separation", 0)
	lines.add_child(ScreenKit.eyebrow(tr("envelope.eyebrow")))
	var title: Label = ScreenKit.styled(
		_shelf.envelope_name(_shelf.opened_id()), CommonsTheme.TITLE
	)
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	lines.add_child(title)
	_refused = EnvelopeDetail.shared_refusal(_shelf)
	_ask.text = tr("envelope.choose")
	if not _refused.is_empty():
		_ask.text = tr("envelope.refused.all").format({"why": tr(_refused)})
	_ask.autowrap_mode = TextServer.AUTOWRAP_OFF
	lines.add_child(_ask)
	sheet.add_child(lines)
	_blocks["heading"] = sheet
	return sheet


## Creates one paper per item, each in its own slot so it can move while the row stays put.
func _fill_row() -> void:
	var item_size: Vector2 = ChoicePaper.item_for(_shelf.count())
	var has_strips: bool = ChoicePaper.needs_strips(_shelf)
	for index: int in _shelf.count():
		var place: Control = Control.new()
		place.custom_minimum_size = ChoicePaper.size_for(item_size, has_strips)
		place.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_row.add_child(place)
		var paper: ChoicePaper = ChoicePaper.new()
		paper.setup(index, item_size, has_strips)
		# Added to the tree first: a card view can show a card only once it is in the tree.
		place.add_child(paper)
		var kind: int = _shelf.kind(index)
		if kind == EnvelopeShelf.KIND_DIRECTIVE:
			paper.show_directive(_controller, _shelf.item_id(index))
		elif kind == EnvelopeShelf.KIND_CAMPAIGN:
			paper.show_campaign(_controller, _shelf.item_id(index))
		else:
			paper.show_card(_controller, kind, _shelf.card(index))
		# A reason shared by every paper is shown once above the row; each paper shows a short one.
		var refusal: String = _shelf.refusal_key(index)
		if not refusal.is_empty() and not _refused.is_empty():
			refusal = "envelope.refused.short"
		paper.set_takeable(refusal.is_empty(), "" if refusal.is_empty() else tr(refusal))
		paper.pointed.connect(_point)
		paper.kept.connect(_keep)
		_papers.append(paper)


# Left and right move between papers, down goes to Take Nothing and up returns. Focus never
# leaves the overlay.
func _wire_focus() -> void:
	var keeps: Array[Button] = []
	for paper: ChoicePaper in _papers:
		keeps.append(paper.keep)
	for index: int in keeps.size():
		var keep: Button = keeps[index]
		var left: Button = keeps[maxi(index - 1, 0)]
		var right: Button = keeps[mini(index + 1, keeps.size() - 1)]
		keep.focus_neighbor_left = keep.get_path_to(left)
		keep.focus_neighbor_right = keep.get_path_to(right)
		keep.focus_neighbor_top = keep.get_path_to(keep)
		keep.focus_neighbor_bottom = keep.get_path_to(_nothing)
		keep.focus_previous = keep.get_path_to(left)
		keep.focus_next = keep.get_path_to(right if index + 1 < keeps.size() else _nothing)
	var back: Button = _nothing if keeps.is_empty() else keeps[0]
	for neighbour: String in ["focus_neighbor_left", "focus_neighbor_right"]:
		_nothing.set(neighbour, _nothing.get_path_to(_nothing))
	_nothing.focus_neighbor_bottom = _nothing.get_path_to(_nothing)
	_nothing.focus_neighbor_top = _nothing.get_path_to(back)
	_nothing.focus_next = _nothing.get_path_to(back)
	_nothing.focus_previous = _nothing.get_path_to(keeps[-1] if not keeps.is_empty() else back)


func _settle() -> void:
	_figure.visible = false
	_dim.modulate.a = 1.0
	_column.modulate.a = 1.0
	for paper: ChoicePaper in _papers:
		paper.position = Vector2.ZERO
		paper.scale = Vector2.ONE
		paper.rotation = 0.0
	_busy = false
	for paper: ChoicePaper in _papers:
		if paper.is_takeable():
			paper.keep.grab_focus()
			return
	# No paper can be kept: explain the first anyway so the detail panel is never blank, then
	# focus Take Nothing.
	if not _papers.is_empty():
		_point(0)
	_nothing.grab_focus()


## Shows the name and rules of paper `index`, and why it cannot be kept if it cannot.
func _point(index: int) -> void:
	for paper: ChoicePaper in _papers:
		paper.set_cursor(paper.index == index)
	if index < 0:
		return
	_ask_confirm(false)
	var paper: ChoicePaper = _papers[index]
	_pointed_title = paper.title
	var rule: String = paper.rule
	if not paper.is_takeable() and _refused.is_empty():
		rule += "\n\n" + paper.caption()
	detail.explain(paper.title, rule)


func _input(event: InputEvent) -> void:
	if _opening.is_playing():
		# This input only ends the animation; a second input makes a choice.
		if EnvelopeOpening.ends(event):
			get_viewport().set_input_as_handled()
			_opening.stop()
			_settle()
		return
	if not event.is_action_pressed("ui_cancel") or _exchange.is_open():
		return
	get_viewport().set_input_as_handled()
	if _busy:
		return
	if _nothing.has_focus() and asks_to_confirm():
		_take_nothing()
		return
	_nothing.grab_focus()
	_ask_confirm(true)


func _ask_confirm(confirming: bool) -> void:
	_confirming = confirming
	_nothing.text = tr("envelope.nothing.confirm" if confirming else "envelope.nothing")


# Keeps paper `index`: sends the pick now, or after the deck sheet names the card it
# replaces, then plays the animation.
func _keep(index: int) -> void:
	if _busy or not _papers[index].is_takeable() or _exchange.is_open():
		return
	if _shelf.is_deck_card(index):
		_exchange.ask(_controller, _shelf, index)
		return
	var is_directive: bool = _shelf.kind(index) == EnvelopeShelf.KIND_DIRECTIVE
	var issued_id: String = _shelf.item_id(index) if is_directive else ""
	var before: Array[int] = []
	if is_directive:
		before = DirectiveSheet.rates(_controller, issued_id)
	if _controller.envelope_pick(index) == RunController.OK:
		_act_out(index, issued_id, before)


# Lifts the kept paper under its seal while the others fall, then closes the overlay. An
# issued Directive's Rates tick up from `before`.
func _act_out(index: int, issued_id: String = "", before: Array[int] = []) -> void:
	var paper: ChoicePaper = _papers[index]
	var is_directive: bool = not issued_id.is_empty()
	Audio.play(AudioEvents.STORE_BUY)
	if UiMotion.reduced():
		_finish()
		return
	_busy = true
	var others: Array[ChoicePaper] = _papers.filter(
		func(other: ChoicePaper) -> bool: return other != paper
	)
	EnvelopeOpening.fall(others)
	# Take Nothing is disabled once a paper is kept and fades out.
	_nothing.disabled = true
	_nothing.create_tween().tween_property(_nothing, "modulate:a", 0.0, KEEP_TIME)
	paper.z_index = ScreenKit.LAYER_LIFTED
	var seal_text: String = tr("directive.issued" if is_directive else "envelope.kept")
	var tween: Tween = create_tween()
	tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(paper, "position:y", -KEEP_RISE, KEEP_TIME)
	tween.parallel().tween_property(paper, "scale", Vector2.ONE * KEEP_SCALE, KEEP_TIME)
	tween.tween_callback(_press_seal.bind(paper, seal_text))
	if is_directive:
		DirectiveSheet.tick(tween, _controller, issued_id, paper.lines, before, TICK_STAGGER)
		tween.tween_interval(UiMotion.PRESETS.count_time)
	tween.tween_interval(SEAL_HOLD)
	tween.tween_property(self, "modulate:a", 0.0, CLOSE_TIME)
	tween.tween_callback(_finish)


## Screen rect of `control` including its scale, which get_global_rect omits.
static func shown_rect(control: Control) -> Rect2:
	var screen_transform: Transform2D = control.get_global_transform()
	return Rect2(screen_transform.origin, control.size * screen_transform.get_scale())


# Places the seal at the bottom right of the kept item, half off the paper, so the name,
# mark and caption stay visible.
func _press_seal(paper: ChoicePaper, seal_text: String) -> void:
	var item_rect: Rect2 = shown_rect(paper.item)
	var seal_width: float = item_rect.size.x * SEAL_SHARE
	_seal.prepare(seal_text, ScreenKit.RED, seal_width)
	var seal_centre: Vector2 = (
		item_rect.end - Vector2(seal_width * (0.5 - SEAL_OVERHANG), seal_width * 0.5)
	)
	_seal.position = seal_centre - global_position - _seal.size / 2.0
	_seal.press()


func _take_nothing() -> void:
	if _busy:
		return
	if _controller.envelope_pick(RunController.TAKE_NOTHING) != RunController.OK:
		return
	if UiMotion.reduced():
		_finish()
		return
	_busy = true
	EnvelopeOpening.fall(_papers)
	var tween: Tween = create_tween()
	tween.tween_interval(EnvelopeOpening.FALL_TIME + EnvelopeOpening.FAN_STAGGER * _papers.size())
	tween.tween_property(self, "modulate:a", 0.0, CLOSE_TIME)
	tween.tween_callback(_finish)


func _finish() -> void:
	_busy = true
	closed.emit()
	queue_free()
