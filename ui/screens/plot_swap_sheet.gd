class_name PlotSwapSheet
extends Control
## Sheet at the foot of the table for the private-plot swap. It shows the hand and the plot
## as cards; the player pairs a hand card with a plot card by clicking or dragging, and each
## pair has an Undo button. Nothing at the table plays while it is open, and it takes every
## key except Cancel, which opens the table's menu.

## Colour that dims the table; light enough that the seats still show.
const DIM: Color = Color(0.05, 0.03, 0.02, 0.5)
## Gap between the paper and the left, right and bottom screen edges, in pixels.
const MARGIN: float = 24.0
## Inner padding of the paper, in pixels.
const PADDING: int = 28
## Gap between the sheet's rows, in pixels.
const SPACING: int = 12
## Font size of the rule, the traded pairs and the status line.
const RULE_SIZE: int = 20
## Font size of the swaps-left count in the header.
const COUNT_SIZE: int = 40
## Font size of the line about the seat that kept a card.
const SEAT_SIZE: int = 22

## Label showing the swaps left, in the header.
var count: Label = ScreenKit.label("", COUNT_SIZE)
## Label showing a refusal or what the chosen swaps will do.
var status: Label = ScreenKit.label("", RULE_SIZE)
var _app: App
var _pool: CardPool
var _board: SwapBoard = SwapBoard.new()
var _paper: PanelContainer = PanelContainer.new()
var _seat: Label = ScreenKit.label("", SEAT_SIZE)
var _pairs: VBoxContainer = VBoxContainer.new()
var _swap: Button = ScreenKit.button("", CommonsTheme.PRIMARY)
var _keep: Button = ScreenKit.button("", CommonsTheme.SECONDARY)
var _undo: Array[Button] = []
## True while the latest refusal message should stay visible.
var _refused_now: bool = false


func _ready() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim: ColorRect = ColorRect.new()
	dim.color = DIM
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	_paper.add_theme_stylebox_override("panel", ScreenKit.paper_style(PADDING))
	_paper.theme = ScreenKit.ink_theme()
	add_child(_paper)
	_paper.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_paper.offset_left = MARGIN
	_paper.offset_right = -MARGIN
	_paper.offset_bottom = -MARGIN
	_paper.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", SPACING)
	_paper.add_child(column)
	column.add_child(_header())
	var rule: Label = ScreenKit.label(tr("plot.rule"), RULE_SIZE)
	column.add_child(rule)
	column.add_child(_seat)
	column.add_child(_board)
	column.add_child(_footer())
	_board.changed.connect(_refresh)
	_board.refused.connect(_on_refused)
	_swap.text = tr("plot.swap")
	_swap.pressed.connect(_confirm)
	_keep.text = tr("plot.keep")
	_keep.pressed.connect(_decline)


func _header() -> Control:
	var titles: Control = ScreenKit.header(tr("plot.eyebrow"), tr("plot.title"))
	var headline: Label = titles.get_child(1) as Label
	headline.theme_type_variation = CommonsTheme.TITLE
	var counter: VBoxContainer = VBoxContainer.new()
	counter.add_theme_constant_override("separation", 0)
	var caption: Label = ScreenKit.eyebrow(tr("plot.left"))
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	counter.add_child(caption)
	count.autowrap_mode = TextServer.AUTOWRAP_OFF
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	counter.add_child(count)
	var row: HBoxContainer = ScreenKit.row([titles, counter])
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return row


func _footer() -> Control:
	_pairs.add_theme_constant_override("separation", 4)
	var notes: VBoxContainer = VBoxContainer.new()
	notes.add_theme_constant_override("separation", 4)
	notes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	notes.add_child(_pairs)
	notes.add_child(status)
	var buttons: HBoxContainer = ScreenKit.row([_swap, _keep])
	buttons.size_flags_vertical = Control.SIZE_SHRINK_END
	return ScreenKit.row([notes, buttons])


## Gives the sheet the `app` and the table's card `pool`; call once, before it opens.
func setup(app: App, pool: CardPool) -> void:
	_app = app
	_pool = pool


## True while the sheet is showing.
func is_open() -> bool:
	return visible


## The card board, for tests.
func board() -> SwapBoard:
	return _board


## The Swap button, which sends the pairs, for tests.
func swap_button() -> Button:
	return _swap


## The Keep hand button, which answers with no pairs, for tests.
func keep_button() -> Button:
	return _keep


## The Undo buttons, one per pair in order, for tests.
func undo_buttons() -> Array[Button]:
	return _undo.duplicate()


## The paper panel, for layout tests.
func paper() -> Control:
	return _paper


## Opens on the run's current hand and plot, when the run is waiting on the swap.
func open() -> void:
	var controller: RunController = _app.controller
	if visible or controller.awaiting() != RunController.AWAIT_SWAP:
		return
	var reader: KeptSeat = KeptSeat.of(controller.set_events())
	var names: Dictionary[int, String] = {0: tr("ledger.you")}
	for seat: int in [1, 2]:
		names[seat] = _app.seat_name(seat)
	_seat.text = reader.line(names) if reader.kept() else ""
	_seat.visible = reader.kept()
	status.text = ""
	visible = true
	# Draws over the table; the table's menu still comes to the front when opened.
	move_to_front()
	_board.show_cards(
		controller.table.player_cards(),
		controller.run.plot(),
		controller.table.swap_limit(),
		_pool,
		_app.hand,
		controller.table.wild_ranks()
	)
	_refresh()
	_board.grab_focus()
	var pieces: Array[Control] = [_paper]
	UiMotion.enter(pieces)
	# Offers a one-time tip the first time the swap appears.
	TipSlip.offer(self, _app, ["tip.plot"] as Array[String])


func _refresh() -> void:
	var trade: PlotTrade = _board.trade
	count.text = tr("plot.left.count").format({"left": trade.left(), "limit": trade.limit})
	_swap.disabled = trade.pairs() == 0
	if not _refused_now:
		status.text = ""
	_refused_now = false
	status.visible = not status.text.is_empty()
	ScreenKit.clear(_pairs)
	_undo.clear()
	if trade.pairs() == 0:
		_pairs.add_child(ScreenKit.label(tr("plot.how"), RULE_SIZE))
	for index: int in trade.pairs():
		var line: Label = ScreenKit.label(_pair_text(trade, index), RULE_SIZE)
		var undo: Button = ScreenKit.button(tr("plot.undo"), CommonsTheme.GHOST)
		undo.custom_minimum_size = Vector2.ZERO
		undo.pressed.connect(_board.undo.bind(index))
		_undo.append(undo)
		var row: HBoxContainer = ScreenKit.row([undo, line])
		line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_pairs.add_child(row)
	_link_focus()
	# A pressed Undo button is removed with its row, so focus returns to the cards.
	if visible and get_viewport().gui_get_focus_owner() == null:
		_board.grab_focus()


## Text for a pair, such as "1. 9 of Spades in, 3 of Hearts sits out".
func _pair_text(trade: PlotTrade, index: int) -> String:
	var brought: String = CardName.of(_board.card_of(trade.plot_ids[index]))
	var set_aside: String = CardName.of(_board.card_of(trade.hand_ids[index]))
	var text: String = tr("plot.pair").format({"in": brought, "out": set_aside})
	return "%d. %s" % [index + 1, text]


# Shows why a pick was refused and pulses the count.
func _on_refused() -> void:
	_refused_now = true
	status.text = tr("plot.none_left")
	UiMotion.pulse(count)


# Links focus so it stays on the sheet: the board above, the Undo, Swap and Keep buttons below.
func _link_focus() -> void:
	var row: Array[Control] = []
	for undo: Button in _undo:
		row.append(undo)
	row.append_array([_swap, _keep] as Array[Control])
	for index: int in row.size():
		var control: Control = row[index]
		var left: Control = row[maxi(0, index - 1)]
		var right: Control = row[mini(row.size() - 1, index + 1)]
		control.focus_neighbor_left = control.get_path_to(left)
		control.focus_neighbor_right = control.get_path_to(right)
		control.focus_neighbor_top = control.get_path_to(_board)
		control.focus_neighbor_bottom = control.get_path_to(control)
	var first_button: Control = _keep if _swap.disabled else _swap
	_board.focus_neighbor_bottom = _board.get_path_to(first_button)
	_board.focus_neighbor_top = _board.get_path_to(_board)
	_board.focus_neighbor_left = _board.get_path_to(_board)
	_board.focus_neighbor_right = _board.get_path_to(_board)


func _confirm() -> void:
	var trade: PlotTrade = _board.trade
	_close(trade.hand_ids.duplicate(), trade.plot_ids.duplicate())


func _decline() -> void:
	var no_ids: Array[int] = []
	_close(no_ids, no_ids)


# Hides the sheet, returns the cards to the pool and answers the swap with the given pairs.
func _close(hand_ids: Array[int], plot_ids: Array[int]) -> void:
	visible = false
	_board.clear()
	if _app.controller.awaiting() == RunController.AWAIT_SWAP:
		_app.controller.swap(hand_ids, plot_ids)


func _unhandled_input(event: InputEvent) -> void:
	if not visible or event.is_action_pressed("ui_cancel"):
		return
	if event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion:
		get_viewport().set_input_as_handled()
