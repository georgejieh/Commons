class_name DeckSheet
extends Control
## Sheet over the page showing the communal deck and the private plot's cards with a legend
## of the run's marks. It opens read-only from the shops and the table, or in choosing mode for
## a DeckChoice, where the player picks a card and confirms. While open it keeps focus and keys.

## Sent each time the sheet closes, however it was closed.
signal closed
## The choice was made on the card `card_id`; the page shows what it did.
signal chosen(card_id: int)

## Scene the card coming into the deck is shown with, the same face the table draws.
const CARD_SCENE: PackedScene = preload("res://ui/cards/card_view.tscn")

## Veil over the page behind the sheet.
const DIM: Color = Color(0.05, 0.03, 0.02, 0.6)
## Gap between the sheet's paper and the screen's edge, in pixels.
const MARGIN: float = 24.0
## Padding inside the sheet's paper, in pixels.
const PADDING: int = 28
## Gap between the parts of the sheet's column, in pixels.
const SPACING: int = 10
## Size of the status line at standard text.
const RULE_SIZE: int = 20
## Size of the legend's entries at standard text.
const LEGEND_SIZE: int = 18
## Legend key for the stamp marking a card as the player's, shown beside the enhancements.
const STAMP: String = "stamp"

## The key to the marks on the cards.
var legend: HBoxContainer = HBoxContainer.new()
## The scroll the deck's cards sit in.
var scroll: ScrollContainer = ScrollContainer.new()
## The sheet's heading.
var title_label: Label = ScreenKit.styled("", CommonsTheme.TITLE)
var _controller: RunController = null
var _choice: DeckChoice = null
var _board: DeckBoard = DeckBoard.new()
var _paper: PanelContainer = PanelContainer.new()
var _eyebrow: Label = ScreenKit.eyebrow("")
var _status: Label = ScreenKit.label("", RULE_SIZE)
var _confirm: Button = ScreenKit.button("", CommonsTheme.PRIMARY)
var _back: Button = ScreenKit.button("", CommonsTheme.SECONDARY)
var _slip: DetailSlip = DetailSlip.new()
## The card coming into the deck, shown beside the heading while an exchange is chosen.
var _incoming: CardView = null


func _ready() -> void:
	visible = false
	z_index = ScreenKit.LAYER_SHEET
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(Scrim.new(DIM))
	_paper.add_theme_stylebox_override("panel", ScreenKit.paper_style(PADDING))
	_paper.theme = ScreenKit.ink_theme()
	add_child(_paper)
	_paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "top"]:
		_paper.set("offset_" + side, MARGIN)
	for side: String in ["right", "bottom"]:
		_paper.set("offset_" + side, -MARGIN)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", SPACING)
	_paper.add_child(column)
	var titles: VBoxContainer = VBoxContainer.new()
	titles.add_theme_constant_override("separation", 0)
	titles.add_child(_eyebrow)
	titles.add_child(title_label)
	# A card's slip keeps clear of the heading, as it does of the rank names.
	title_label.add_to_group(SlipPlacer.KEEP_CLEAR)
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	legend.add_theme_constant_override("separation", 18)
	legend.size_flags_vertical = Control.SIZE_SHRINK_END
	_incoming = CARD_SCENE.instantiate()
	_incoming.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_incoming.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	column.add_child(ScreenKit.row([_incoming, titles, legend]))
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.add_child(_board)
	column.add_child(scroll)
	ScrollFade.over(scroll)
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# A slip under the last row of cards would cover the status line.
	_status.add_to_group(SlipPlacer.KEEP_CLEAR)
	var buttons: HBoxContainer = ScreenKit.row([_confirm, _back])
	column.add_child(ScreenKit.row([_status, buttons]))
	_back.pressed.connect(close)
	_confirm.pressed.connect(_on_confirm)
	_board.cursor_moved.connect(_on_cursor)
	_board.picked_card.connect(_on_picked)
	add_child(_slip)
	# The sheet covers the page, so its slip keeps clear of the sheet's buttons and names.
	_slip.within = self
	resized.connect(_fit)


## Sets the run controller the sheet reads the deck from, and prepares the card board.
func setup(controller: RunController) -> void:
	_controller = controller
	_board.prepare()


## True while the sheet is showing; it keeps the focus and every key until it closes.
func is_open() -> bool:
	return visible


## The card board, for tests and the playtest.
func board() -> DeckBoard:
	return _board


## The ticket that confirms the choice, for tests and the playtest.
func confirm_button() -> Button:
	return _confirm


## The Back button, for tests and the playtest.
func back_button() -> Button:
	return _back


## The sheet's paper, for tests and the playtest.
func paper() -> Control:
	return _paper


## The slip that names the card under the cursor, for tests and the playtest.
func slip() -> DetailSlip:
	return _slip


## The status line beside the buttons, for tests: what picking the card does or why it cannot.
func status_text() -> String:
	return _status.text


## The card shown coming into the deck, for tests and the playtest.
func incoming_view() -> CardView:
	return _incoming


## Opens read-only on the deck as the run holds it now.
func open_deck() -> void:
	_choice = null
	_eyebrow.text = tr("deck.eyebrow")
	title_label.text = tr("deck.title")
	_open(false)


## Opens on the deck for the player to pick a card for `choice`: a desk's mark, or the card an
## exchange takes out.
func open_choice(choice: DeckChoice) -> void:
	_choice = choice
	_eyebrow.text = choice.eyebrow()
	title_label.text = choice.title()
	_open(true)


## Closes the sheet, hides the slip, clears the board and emits `closed`.
func close() -> void:
	if not visible:
		return
	visible = false
	_slip.hide_slip()
	_board.clear()
	closed.emit()


func _open(choosing: bool) -> void:
	visible = true
	move_to_front()
	_board.picking = choosing
	_confirm.visible = choosing
	_back.text = tr("deck.back" if choosing else "deck.close")
	var coming: CardInstance = null if _choice == null else _choice.incoming()
	_incoming.visible = coming != null
	if coming != null:
		_incoming.bind(coming)
	var deck: Array[CardInstance] = _controller.store.deck_cards()
	var plot: Array[CardInstance] = _controller.run.plot()
	_board.show_cards(deck, plot, _room())
	deck.append_array(plot)
	_show_legend(deck)
	_show_choice()
	_link_focus()
	_board.grab_focus()
	UiMotion.enter([_paper] as Array[Control])


## Returns the space the cards may take: the paper's inside, less the heading and the buttons.
func _room() -> Vector2:
	var inside: Vector2 = get_viewport_rect().size - Vector2.ONE * (MARGIN + PADDING) * 2.0
	var header: float = (
		title_label.get_combined_minimum_size().y + _eyebrow.get_combined_minimum_size().y
	)
	if _incoming.visible:
		header = maxf(header, _incoming.get_combined_minimum_size().y)
	var footer: float = _back.get_combined_minimum_size().y
	return Vector2(inside.x - 12.0, inside.y - header - footer - SPACING * 2.0)


func _fit() -> void:
	if visible:
		_board.lay_out(_room())


## Rebuilds the legend with one entry per mark the deck or plot holds: its drawn mark, name and
## card count, explained in the slip while hovered.
func _show_legend(cards: Array[CardInstance]) -> void:
	ScreenKit.clear(legend)
	var counts: Dictionary[String, int] = {}
	for card: CardInstance in cards:
		if card.owner_stamp() == Seats.PLAYER:
			counts[STAMP] = counts.get(STAMP, 0) + 1
		if CardMark.draws(card.enhancement_id()):
			counts[card.enhancement_id()] = counts.get(card.enhancement_id(), 0) + 1
	if counts.is_empty():
		var none_label: Label = ScreenKit.label(tr("deck.legend.none"), LEGEND_SIZE)
		none_label.autowrap_mode = TextServer.AUTOWRAP_OFF
		legend.add_child(none_label)
		return
	for mark: String in [STAMP] + CardInstance.ENHANCEMENTS:
		if counts.has(mark):
			legend.add_child(_legend_entry(mark, counts[mark]))


func _legend_entry(mark: String, count: int) -> Control:
	var kind: CardMark.Kind = CardMark.Kind.STAMP if mark == STAMP else CardMark.KINDS[mark]
	var mark_icon: CardMark = CardMark.new(kind)
	mark_icon.visible = true
	var words: Label = ScreenKit.label(
		tr("deck.legend.entry").format({"mark": mark_name(mark), "count": count}), LEGEND_SIZE
	)
	# A wrapping label in a row gets the width of one letter.
	words.autowrap_mode = TextServer.AUTOWRAP_OFF
	var entry: HBoxContainer = ScreenKit.row([mark_icon, words], 6)
	_slip.follow(entry, "", Keywords.meaning(mark))
	return entry


## Returns the name of the mark `mark`, as the legend and slips show it.
static func mark_name(mark: String) -> String:
	return TranslationServer.translate("keyword.%s.name" % mark)


## Returns the names of the marks `card` carries: its enhancement's, then the player's stamp.
static func marks(card: CardInstance) -> PackedStringArray:
	var names: PackedStringArray = []
	if CardMark.draws(card.enhancement_id()):
		names.append(mark_name(card.enhancement_id()))
	if card.owner_stamp() == Seats.PLAYER:
		names.append(mark_name(STAMP))
	return names


## Returns the marks `card` carries as text, with keywords the slip explains.
static func marks_text(card: CardInstance) -> String:
	var names: PackedStringArray = marks(card)
	if names.is_empty():
		return TranslationServer.translate("deck.marks.none")
	return TranslationServer.translate("deck.marks").format({"marks": ", ".join(names)})


func _on_cursor(card_id: int) -> void:
	var view: CardView = _board.view_of(card_id)
	var card: CardInstance = _board.card_of(card_id)
	if view == null or card == null:
		return
	var title: String = CardName.of(card)
	var rule: String = marks_text(card)
	if _board.is_plot(card_id):
		title = tr("deck.plot_card").format({"card": title})
	elif _controller.store.replaced(card_id) != null:
		var replaced_name: String = CardName.of(_controller.store.replaced(card_id))
		rule = tr("deck.exchanged").format({"marks": rule, "card": replaced_name})
	_slip.show_for(view, title, rule)


func _on_picked(_card_id: int) -> void:
	_show_choice()
	_link_focus()


## Updates the status line and confirm ticket. In choosing mode it shows what the choice would
## do to the picked card, or why it cannot. Read-only, it shows how many cards the state store
## has exchanged.
func _show_choice() -> void:
	if _choice == null:
		var exchange_count: int = _controller.store.exchanged_count()
		_status.text = tr("deck.how")
		if exchange_count > 0:
			_status.text += " " + tr("deck.exchanges").format({"count": exchange_count})
		return
	_confirm.text = _choice.confirm_text()
	var picked: int = _board.picked
	if picked == DeckBoard.NONE:
		_status.text = _choice.how()
		_confirm.disabled = true
		return
	var card: CardInstance = _board.card_of(picked)
	var refusal: String = _choice.refusal(card)
	_confirm.disabled = not refusal.is_empty()
	_status.text = refusal if not refusal.is_empty() else _choice.change(card)


func _on_confirm() -> void:
	var picked: int = _board.picked
	if _choice == null or picked == DeckBoard.NONE:
		return
	if not _choice.commit(_controller, picked):
		_show_choice()
		return
	# Emitted before closed, so anything waiting on the choice knows it was made.
	chosen.emit(picked)
	close()


## Keeps focus on the sheet: the cards above, the buttons in a row under them.
func _link_focus() -> void:
	var row: Array[Control] = [_back]
	if _confirm.visible and not _confirm.disabled:
		row.push_front(_confirm)
	for index: int in row.size():
		var control: Control = row[index]
		control.focus_neighbor_left = control.get_path_to(row[maxi(0, index - 1)])
		control.focus_neighbor_right = control.get_path_to(row[mini(row.size() - 1, index + 1)])
		control.focus_neighbor_top = control.get_path_to(_board)
		control.focus_neighbor_bottom = control.get_path_to(control)
	_board.focus_neighbor_bottom = _board.get_path_to(row[0])
	for side: String in ["top", "left", "right"]:
		_board.set("focus_neighbor_" + side, _board.get_path_to(_board))
	_confirm.focus_next = _confirm.get_path_to(_back)
	_back.focus_next = _back.get_path_to(_board)
	_board.focus_next = _board.get_path_to(row[0])


## Cancel closes the sheet; every other key stays with it.
func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
	elif (
		event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion
	):
		get_viewport().set_input_as_handled()
