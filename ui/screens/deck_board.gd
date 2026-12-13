class_name DeckBoard
extends Control
## The deck sheet's cards: every deck card as its real face, grouped by rank and followed by
## the private plot's cards, laid out by DeckFit. One cursor moves along the cards; when
## picking, a press lifts the card under it, and plot cards cannot be picked.

## Sent with the id of the card the cursor moved onto, so the sheet names it in the slip.
signal cursor_moved(card_id: int)
## Sent with the id of the card a press picked, which the board has lifted.
signal picked_card(card_id: int)

## The card id when no card is picked or under the cursor.
const NONE: int = -1
## Distance a picked card lifts at full scale, in pixels. Each group keeps this much space
## between its name and its cards so a lifted card never covers the name.
const LIFT: float = 22.0
## Size of the rank names above the groups and of the plot's name.
const NAME_SIZE: int = 18

## True while a press picks a card, as the desks need; false on the read-only sheet.
var picking: bool = false
## The id of the card the player picked, or NONE; the board lifts it.
var picked: int = NONE

## The groups' name labels, one over each group.
var names: Array[Label] = []
var _pool: CardPool = null
var _views: Dictionary[int, CardView] = {}
var _cards: Dictionary[int, CardInstance] = {}
## Card IDs in cursor order, and the group each is in.
var _order: Array[int] = []
var _group_of: Dictionary[int, int] = {}
var _groups: Array[Array] = []
var _fit: DeckFit = null
var _cursor: int = 0
## Whether keys or a pad are in use, so the cursor shows (InputDevice).
var _keys: bool = false


func _ready() -> void:
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_PASS
	focus_entered.connect(_mark)
	focus_exited.connect(_mark)


## Creates the card views once, from the board's own pool, so opening the sheet instances none.
func prepare() -> void:
	if _pool != null:
		return
	_pool = CardPool.new()
	_pool.fill(self)


## Shows the deck cards grouped by rank, then the plot's cards, fitted to `room`.
func show_cards(deck: Array[CardInstance], plot: Array[CardInstance], room: Vector2) -> void:
	clear()
	prepare()
	_groups.clear()
	var plain_counts: PackedByteArray = Deck.new().rank_counts()
	for rank: int in Ranks.COUNT:
		var group: Array[CardInstance] = []
		for card: CardInstance in deck:
			if card.base_rank() == rank:
				group.append(card)
		_groups.append(group)
		var rank_name: String = tr(CardView.RANK_KEYS[rank])
		if group.size() != plain_counts[rank]:
			rank_name = tr("deck.rank_count").format({"rank": rank_name, "count": group.size()})
		names.append(_name(rank_name))
	if not plot.is_empty():
		_groups.append(plot.duplicate())
		names.append(_name(tr("deck.plot")))
	for index: int in _groups.size():
		for card: CardInstance in _groups[index]:
			var view: CardView = _pool.acquire()
			view.bind(card)
			view.mouse_filter = Control.MOUSE_FILTER_STOP
			view.hovered.connect(_on_hovered)
			view.pressed.connect(_on_pressed)
			_views[card.id()] = view
			_cards[card.id()] = card
			_order.append(card.id())
			_group_of[card.id()] = index
	lay_out(room)


## Returns every view to the pool and removes the name labels.
func clear() -> void:
	for view: CardView in _views.values():
		view.hovered.disconnect(_on_hovered)
		view.pressed.disconnect(_on_pressed)
		_pool.release(view)
	_views.clear()
	_cards.clear()
	_order.clear()
	_group_of.clear()
	for label: Label in names:
		remove_child(label)
		label.queue_free()
	names.clear()
	picked = NONE
	_cursor = 0


## Fits the groups to `room` again, as when the text size or the window changes.
func lay_out(room: Vector2) -> void:
	if _groups.is_empty():
		return
	var name_height: float = names[0].get_combined_minimum_size().y + 4.0
	var counts: Array[int] = []
	for group: Array in _groups:
		counts.append(group.size())
	_fit = DeckFit.fit(counts, room, name_height + LIFT)
	for index: int in _groups.size():
		var group_origin: Vector2 = _fit.places[index]
		names[index].position = group_origin
		names[index].size = names[index].get_combined_minimum_size()
		var cards: Array = _groups[index]
		for place: int in cards.size():
			var card: CardInstance = cards[place]
			var view: CardView = _views[card.id()]
			# Scale from the corner so the card stays in the place the fit gave it and its foot
			# stays above the next row's names.
			view.pivot_offset = Vector2.ZERO
			view.scale = Vector2.ONE * _fit.scale
			view.position = Vector2(group_origin.x + place * _fit.steps[index], _rest_y(card.id()))
			view.z_index = 0
			move_child(view, -1)
	custom_minimum_size = _fit.size
	_mark()


## Returns the scale the cards are drawn at, for tests.
func card_scale() -> float:
	return _fit.scale if _fit != null else 1.0


## Returns the face drawn for `card_id`, or null for a card not on the board.
func view_of(card_id: int) -> CardView:
	return _views.get(card_id)


## Returns the card behind `card_id`, or null for one not on the board.
func card_of(card_id: int) -> CardInstance:
	return _cards.get(card_id)


## Returns the card ids in cursor order: the groups' cards in rank order, then the plot's.
func card_ids() -> Array[int]:
	return _order.duplicate()


## Returns the id of the card under the cursor, or NONE when there is none.
func cursor_card() -> int:
	return _order[_cursor] if _cursor < _order.size() else NONE


## True for a plot card, which the desks never mark.
func is_plot(card_id: int) -> bool:
	return _cards.has(card_id) and _cards[card_id].origin() == CardInstance.Origin.PLOT


## Moves the cursor to `card_id`, as a hover or key does.
func point_at(card_id: int) -> void:
	var order_index: int = _order.find(card_id)
	if order_index < 0:
		return
	_cursor = order_index
	_mark()
	cursor_moved.emit(card_id)


## Presses `card_id` as a click or the accept key does.
func press(card_id: int) -> void:
	point_at(card_id)
	if not picking or is_plot(card_id):
		return
	picked = card_id
	_mark()
	picked_card.emit(card_id)


func _name(text: String) -> Label:
	var label: Label = ScreenKit.eyebrow(text)
	label.add_theme_font_size_override("font_size", TextSize.px(NAME_SIZE))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_to_group(SlipPlacer.KEEP_CLEAR)
	add_child(label)
	return label


## Lifts the picked card with the selection's red edge. While the board has focus and keys or
## a pad are in use, the cursor's card also rises a little and glows.
func _mark() -> void:
	if _fit == null:
		return
	for index: int in _order.size():
		var card_id: int = _order[index]
		var view: CardView = _views[card_id]
		var lifted: bool = card_id == picked
		var cursor: bool = _keys and has_focus() and index == _cursor
		view.set_marked(lifted, false, cursor)
		var rise: float = (LIFT if lifted else 0.0) + (CardView.CURSOR_LIFT if cursor else 0.0)
		view.position.y = _rest_y(card_id) - rise * _fit.scale
		view.z_index = ScreenKit.LAYER_LIFTED if lifted else 0


func _rest_y(card_id: int) -> float:
	var name_height: float = names[0].get_combined_minimum_size().y + 4.0
	return _fit.places[_group_of[card_id]].y + name_height + LIFT * _fit.scale


func _on_hovered(card_id: int) -> void:
	point_at(card_id)


func _on_pressed(card_id: int) -> void:
	grab_focus()
	press(card_id)


func _input(event: InputEvent) -> void:
	var keys: bool = InputDevice.keys_after(event, _keys)
	if keys != _keys:
		_keys = keys
		_mark()


func _gui_input(event: InputEvent) -> void:
	if _order.is_empty():
		return
	var step: int = KeyBindings.cursor_step(event)
	if step != 0:
		_step(step)
		accept_event()
		return
	for action: String in ["ui_up", "ui_down"]:
		if event.is_action_pressed(action, true) and _step_row(-1 if action == "ui_up" else 1):
			accept_event()
			return
	if KeyBindings.is_pick(event):
		press(cursor_card())
		accept_event()


func _step(delta: int) -> void:
	point_at(_order[clampi(_cursor + delta, 0, _order.size() - 1)])


## Moves the cursor to the first card of a group one row up or down, in `delta` direction. It
## prefers the same column, the last group of a shorter last row, or the nearest group with a
## card past empty ones. Returns false when no row that way has a card, so focus can leave for
## the buttons.
func _step_row(delta: int) -> bool:
	var columns: int = _fit.columns
	var group_index: int = _group_of[cursor_card()]
	var rows: int = ceili(_groups.size() / float(columns))
	var row: int = floori(group_index / float(columns)) + delta
	while row >= 0 and row < rows:
		var aimed: int = mini(row * columns + group_index % columns, _groups.size() - 1)
		for group: int in _nearest_in_row(aimed, row):
			var cards: Array = _groups[group]
			if not cards.is_empty():
				var card: CardInstance = cards[0]
				point_at(card.id())
				return true
		row += delta
	return false


## Returns the groups of `row`: the `aimed` one first, then outward from it.
func _nearest_in_row(aimed: int, row: int) -> Array[int]:
	var first: int = row * _fit.columns
	var last: int = mini(first + _fit.columns, _groups.size()) - 1
	var order: Array[int] = [aimed]
	for reach: int in range(1, _fit.columns):
		for group: int in [aimed - reach, aimed + reach]:
			if group >= first and group <= last:
				order.append(group)
	return order
